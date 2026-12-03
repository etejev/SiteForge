import Foundation

// OD-080 part A2 (E2 design, owner approval 2026-12-01 3:47 PM): a collection
// to a local CSV or JSON file, the mirror of `CollectionImport` (ADR-0073,
// ADR-0074). Pure and deterministic: the same collection, collections and
// assets always give the same bytes. No document change, no command, no
// stored path. The editor exports its current draft of one collection.

/// SF-1005-004: why an export file could not be written. Never names the path or values.
enum CollectionExportError: Error, Equatable, LocalizedError {
    case unwritable

    var category: String {
        switch self {
        case .unwritable: "unwritable"
        }
    }

    var errorDescription: String? {
        switch self {
        case .unwritable: "The file couldn't be saved there. Choose another place and try again. The project didn't change."
        }
    }
}

/// What one export produced. Counts only, never values.
struct CollectionExportResult: Equatable, Sendable {
    let data: Data
    let format: CollectionImportFormat
    let itemCount: Int
    let columnCount: Int
    /// Image values written by identity because another project image shares
    /// their file name, so Import would otherwise pick the other image.
    let imagesByIdentity: Int
    /// Image and reference values left empty because the image or item they
    /// point to no longer exists.
    let unresolvedValues: Int
    /// Columns that Import would not match to their own field by itself.
    let unmatchedColumns: Int
    /// Two field names differ only in capitalization, so Import refuses the file.
    let importRefusesHeader: Bool
    /// The draft differs from the applied collection.
    let includesUnappliedChanges: Bool

    /// Import reads at most 5 MB (`CollectionImportTable.maximumBytes`).
    var exceedsImportLimit: Bool { data.count > CollectionImportTable.maximumBytes }

    var summary: String {
        func plural(_ count: Int, _ one: String, _ many: String) -> String { "\(count) \(count == 1 ? one : many)" }
        var sentences = ["Exports \(plural(itemCount, "item", "items")) in \(plural(columnCount, "column", "columns"))."]
        if includesUnappliedChanges { sentences.append("Includes changes that aren't applied yet.") }
        if imagesByIdentity > 0 {
            sentences.append("\(plural(imagesByIdentity, "image is", "images are")) written by identity because another project image has the same file name.")
        }
        if unresolvedValues > 0 {
            sentences.append("\(plural(unresolvedValues, "value is", "values are")) left empty because the image or item it points to no longer exists.")
        }
        if importRefusesHeader {
            sentences.append("Two field names differ only in capitalization, so Import can't read this file until one is renamed.")
        } else if unmatchedColumns > 0 {
            sentences.append("\(plural(unmatchedColumns, "column needs", "columns need")) to be matched by hand when you import the file again.")
        }
        if itemCount == 0 { sentences.append("The collection has no items, so Import can't read this file back.") }
        if exceedsImportLimit { sentences.append("The file is larger than 5 MB, so Import can't read it back in one piece.") }
        return sentences.joined(separator: " ")
    }
}

/// OD-080 part A2: columns are `slug`, then every field's name (its key) in
/// field order, so `CollectionImport.suggestedMapping` matches every column
/// again by itself. Item status is not written (Import chooses it). Values are
/// written the way Import reads them: text and rich text as authored, numbers
/// with `SiteExpressionEngine.numberText`, dates as YYYY-MM-DD, images by
/// project file name (by identity when the name is shared), references by the
/// referenced item's address; an empty field is an empty CSV cell or a missing
/// JSON key. Items keep the collection's order.
enum CollectionExport {
    static let requirementID = "SF-1005-002"

    /// One cell before it is written: JSON writes numbers as numbers.
    enum Cell: Equatable, Sendable {
        case text(String)
        case number(String)

        var value: String {
            switch self {
            case .text(let text), .number(let text): text
            }
        }
    }

    /// The export as columns and rows of cells (nil = no value).
    struct Rows: Equatable, Sendable {
        let columns: [String]
        let rows: [[Cell?]]
        let imagesByIdentity: Int
        let unresolvedValues: Int

        /// The same rows as Import reads them, for checks and tests.
        var table: CollectionImportTable {
            CollectionImportTable(columns: columns, rows: rows.map { row in row.map { $0?.value } })
        }
    }

    static func suggestedFileName(for collection: ContentCollection, format: CollectionImportFormat) -> String {
        collection.slug + "." + format.rawValue
    }

    static func export(_ collection: ContentCollection, collections: [ContentCollection], assets: [ImageAsset],
                       format: CollectionImportFormat, includesUnappliedChanges: Bool = false) -> CollectionExportResult {
        let content = rows(collection, collections: collections, assets: assets)
        let data: Data
        switch format {
        case .csv: data = csv(content)
        case .json: data = json(content)
        }
        let check = importCheck(content.columns, collection: collection, format: format)
        return CollectionExportResult(data: data, format: format, itemCount: content.rows.count,
                                      columnCount: content.columns.count, imagesByIdentity: content.imagesByIdentity,
                                      unresolvedValues: content.unresolvedValues, unmatchedColumns: check.unmatched,
                                      importRefusesHeader: check.refusesHeader,
                                      includesUnappliedChanges: includesUnappliedChanges)
    }

    static func rows(_ collection: ContentCollection, collections: [ContentCollection], assets: [ImageAsset]) -> Rows {
        // The names Import resolves, earlier assets first (CollectionImport's Lookup).
        var assetsByName: [String: AssetID] = [:]
        for asset in assets {
            for name in [asset.originalFilename.lowercased(), asset.displayName.lowercased(), asset.id.description]
                where assetsByName[name] == nil {
                assetsByName[name] = asset.id
            }
        }
        var imageNames: [AssetID: (name: String, byIdentity: Bool)] = [:]
        for asset in assets where imageNames[asset.id] == nil {
            let candidates = [asset.originalFilename, asset.displayName]
            if let name = candidates.first(where: { candidate in
                let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
                return !trimmed.isEmpty && trimmed == candidate && assetsByName[candidate.lowercased()] == asset.id
            }) {
                imageNames[asset.id] = (name, false)
            } else {
                imageNames[asset.id] = (asset.id.description, true)
            }
        }
        var slugsByCollection: [CollectionID: [CollectionItemID: String]] = [:]
        for field in collection.fields where field.type == .reference {
            guard let targetID = field.referencedCollectionID, slugsByCollection[targetID] == nil,
                  let target = collections.first(where: { $0.id == targetID }) else { continue }
            var slugs: [CollectionItemID: String] = [:]
            for item in target.items where slugs[item.id] == nil { slugs[item.id] = item.slug }
            slugsByCollection[targetID] = slugs
        }
        var imagesByIdentity = 0, unresolved = 0
        var rows: [[Cell?]] = []
        rows.reserveCapacity(collection.items.count)
        for item in collection.items {
            var row: [Cell?] = [.text(item.slug)]
            row.reserveCapacity(collection.fields.count + 1)
            for field in collection.fields {
                guard let value = item.value(for: field.id) else {
                    row.append(nil)
                    continue
                }
                switch value {
                case .text(let text):
                    row.append(.text(text))
                case .number(let number):
                    row.append(.number(SiteExpressionEngine.numberText(number)))
                case .date(let date):
                    row.append(.text(date.iso))
                case .image(let asset):
                    if let entry = imageNames[asset] {
                        if entry.byIdentity { imagesByIdentity += 1 }
                        row.append(.text(entry.name))
                    } else {
                        unresolved += 1
                        row.append(nil)
                    }
                case .reference(let target):
                    if let targetID = field.referencedCollectionID, let slug = slugsByCollection[targetID]?[target] {
                        row.append(.text(slug))
                    } else {
                        unresolved += 1
                        row.append(nil)
                    }
                }
            }
            rows.append(row)
        }
        return Rows(columns: ["slug"] + collection.fields.map(\.key), rows: rows,
                    imagesByIdentity: imagesByIdentity, unresolvedValues: unresolved)
    }

    /// RFC 4180: comma separated, CRLF between records, a cell in double
    /// quotes when it holds a comma, quote, line break or leading or trailing
    /// space, `""` for a quote. An empty field is an empty cell. Import keeps
    /// line breaks inside a quoted cell as LF.
    static func csv(_ content: Rows) -> Data {
        var out = ""
        func append(_ cells: [String]) {
            out += cells.map(quoted).joined(separator: ",")
            out += "\r\n"
        }
        append(content.columns)
        for row in content.rows { append(row.map { $0?.value ?? "" }) }
        return Data(out.utf8)
    }

    /// A JSON array of objects, one per item, keys in column order, numbers
    /// as JSON numbers, other values as strings; a field without a value is
    /// left out. UTF-8 without a byte order mark.
    static func json(_ content: Rows) -> Data {
        var out = "["
        for (index, row) in content.rows.enumerated() {
            out += index == 0 ? "\n  {" : ",\n  {"
            var first = true
            for (column, cell) in zip(content.columns, row) {
                guard let cell else { continue }
                out += first ? "" : ", "
                first = false
                out += jsonString(column) + ": "
                switch cell {
                case .text(let text): out += jsonString(text)
                case .number(let number): out += number
                }
            }
            out += "}"
        }
        out += content.rows.isEmpty ? "]\n" : "\n]\n"
        return Data(out.utf8)
    }

    /// Blocking; the editor calls it off the main actor. Atomic: a failed
    /// write leaves an existing file unchanged.
    static func write(_ result: CollectionExportResult, to url: URL) throws {
        do { try result.data.write(to: url, options: [.atomic]) } catch { throw CollectionExportError.unwritable }
    }

    /// SF-1005-008: sanitized record of one export: identity and counts only.
    static func diagnostic(_ operation: String, collection: CollectionID, result: CollectionExportResult?,
                           error: CollectionExportError?, startedAt start: Date) -> CollectionEditDiagnostic {
        CollectionEditDiagnostic(requirementID: error == nil ? requirementID : "SF-1005-004", operation: operation,
            collectionIdentifiers: [collection.description],
            itemCount: result?.itemCount ?? 0,
            durationMilliseconds: max(0, Int(Date().timeIntervalSince(start) * 1_000)),
            failureCategory: error?.category ?? "none")
    }

    /// How Import would read these columns back: JSON columns are sorted by
    /// name on import, CSV columns keep their order.
    private static func importCheck(_ columns: [String], collection: ContentCollection,
                                    format: CollectionImportFormat) -> (unmatched: Int, refusesHeader: Bool) {
        let fieldIDs: [CollectionFieldID?] = [nil] + collection.fields.map { Optional($0.id) }
        let expected: [String: CollectionFieldID?] = Dictionary(zip(columns, fieldIDs), uniquingKeysWith: { first, _ in first })
        let ordered = format == .json ? columns.sorted() : columns
        let refusesHeader = Set(ordered.map { $0.lowercased() }).count != ordered.count
        let mapping = CollectionImport.suggestedMapping(CollectionImportTable(columns: ordered, rows: []), for: collection)
        var unmatched = 0
        for (position, name) in ordered.enumerated() {
            switch expected[name] {
            case .some(.none): if mapping.slugColumn != position { unmatched += 1 }
            case .some(.some(let field)): if mapping.fields[position] != field { unmatched += 1 }
            case .none: unmatched += 1
            }
        }
        return (unmatched, refusesHeader)
    }

    private static func quoted(_ cell: String) -> String {
        let needsQuotes = cell.unicodeScalars.contains { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }
            || cell.unicodeScalars.first.map(isSpace) == true || cell.unicodeScalars.last.map(isSpace) == true
        guard needsQuotes else { return cell }
        return "\"" + cell.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func isSpace(_ scalar: Unicode.Scalar) -> Bool {
        scalar.properties.isWhitespace
    }

    private static func jsonString(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            default:
                if scalar.value < 0x20 || scalar.value == 0x2028 || scalar.value == 0x2029 {
                    let hex = String(scalar.value, radix: 16, uppercase: true)
                    out += "\\u" + String(repeating: "0", count: max(0, 4 - hex.count)) + hex
                } else {
                    out.unicodeScalars.append(scalar)
                }
            }
        }
        return out + "\""
    }
}
