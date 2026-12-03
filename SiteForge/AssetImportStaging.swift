import Foundation
import SwiftUI

// OD-130 (ADR-0170), SF-0309: File > Import Assets… stages images, SVG, fonts,
// video, audio and captions from chosen files and folders, shows what will
// happen to each, and commits the included ones as ONE undoable change. The
// existing per-kind importers do the reading and every refusal and limit rule
// is theirs (D8 A keeps those immediate imports). A staged plan is UI state:
// it is never persisted, and paths never enter canonical state or diagnostics.

enum AssetImportKind: String, CaseIterable, Sendable {
    case image, svg, font, video, audio, captions

    var title: String {
        switch self {
        case .image: "Image"
        case .svg: "SVG"
        case .font: "Font"
        case .video: "Video"
        case .audio: "Audio"
        case .captions: "Captions"
        }
    }

    var systemImage: String {
        switch self {
        case .image: "photo"
        case .svg: "square.on.circle"
        case .font: "textformat"
        case .video: "film"
        case .audio: "waveform"
        case .captions: "captions.bubble"
        }
    }

    init(_ media: MediaAssetKind) {
        switch media {
        case .video: self = .video
        case .audio: self = .audio
        case .captions: self = .captions
        }
    }
}

enum AssetImportStatus: Equatable, Sendable {
    case ready
    case duplicateInProject(String)
    case duplicateInBatch(String)
    case refused(String)
    case overCapacity(String)

    var text: String {
        switch self {
        case .ready: "Ready"
        case .duplicateInProject(let name): "Already in the project as \u{201C}\(name)\u{201D}; skipped"
        case .duplicateInBatch(let name): "Same file as \u{201C}\(name)\u{201D} in this import; skipped"
        case .refused(let reason): reason
        case .overCapacity(let reason): reason
        }
    }

    var diagnosticCategory: String {
        switch self {
        case .ready: "ready"
        case .duplicateInProject: "duplicate-in-project"
        case .duplicateInBatch: "duplicate-in-batch"
        case .refused: "refused"
        case .overCapacity: "over-capacity"
        }
    }
}

/// What the existing importer prepared: metadata, descriptor and bytes.
enum AssetImportPayload: Sendable {
    case image(PreparedImageImport)
    case font(PreparedFontImport)
    case media(PreparedMediaImport)

    var contentHash: String {
        switch self {
        case .image(let prepared): prepared.asset.contentHash
        case .font(let prepared): prepared.font.contentHash
        case .media(let prepared): prepared.media.contentHash
        }
    }

    var resource: StagedProjectResource {
        switch self {
        case .image(let prepared): StagedProjectResource(descriptor: prepared.descriptor, data: prepared.data)
        case .font(let prepared): StagedProjectResource(descriptor: prepared.descriptor, data: prepared.data)
        case .media(let prepared): StagedProjectResource(descriptor: prepared.descriptor, data: prepared.data)
        }
    }
}

struct AssetImportItem: Identifiable, Sendable {
    let id: UUID
    /// The file name only, never a path.
    let displayName: String
    /// nil when the file is not a kind SiteForge imports.
    let kind: AssetImportKind?
    let byteCount: Int
    /// The staging result before capacity is projected over the batch.
    let assessment: AssetImportStatus
    var include: Bool
    /// Kept for ready items only, so refused files hold no bytes.
    let payload: AssetImportPayload?
    /// D7 A: an image found in a chosen folder goes to the matching asset folder.
    let folderPath: String?
    /// Fonts only; starts with what the font file declares.
    var fontRights: FontEmbeddingRights?
    /// Value-free: the importer's failure category.
    let failureCategory: String?
}

/// What the project already holds, so capacity is projected over the batch.
struct AssetImportCapacity: Equatable, Sendable {
    var images: Int
    var fonts: Int
    var media: Int
    var resources: Int
    var resourceBytes: Int

    init(images: Int, fonts: Int, media: Int, resources: Int, resourceBytes: Int) {
        self.images = images
        self.fonts = fonts
        self.media = media
        self.resources = resources
        self.resourceBytes = resourceBytes
    }

    init(document: CanonicalDocument, package: ProjectPackage) {
        let descriptors = (try? ProjectResourceIndex.decode(from: package))?.resources ?? []
        self.init(images: document.imageAssets.count, fonts: document.fontAssets.count, media: document.mediaAssets.count,
                  resources: descriptors.count, resourceBytes: descriptors.reduce(0) { $0 + $1.byteCount })
    }
}

enum AssetImportError: Error, Equatable, LocalizedError, Sendable {
    case stale
    case nothingToImport
    case unavailable
    case refused(String)

    var errorDescription: String? {
        switch self {
        case .stale: "The project changed while you were reviewing. Review the import again. Nothing changed."
        case .nothingToImport: "Nothing is selected to import. Nothing changed."
        case .unavailable: "Assets can't be imported right now. Close the component variant and wait until saving or opening finishes, then try again. Nothing changed."
        case .refused(let reason): "The assets were not imported: \(reason) Nothing changed."
        }
    }

    var diagnosticCategory: String {
        switch self {
        case .stale: "stale"
        case .nothingToImport: "nothing-to-import"
        case .unavailable: "unavailable"
        case .refused: "refused"
        }
    }
}

/// One prepared commit: the command, every blob to stage with it, and what it adds.
struct AssetImportCommit: Sendable {
    let command: DocumentCommand
    let resources: [StagedProjectResource]
    let imageAssetIDs: [AssetID]
    let fontCount: Int
    let mediaCount: Int

    var importedCount: Int { imageAssetIDs.count + fontCount + mediaCount }

    /// R2-F7: the Undo/Redo name of the import ("Import 3 Assets").
    var undoLabel: String { importedCount == 1 ? "Import 1 Asset" : "Import \(importedCount) Assets" }
}

struct AssetImportPlan: Sendable {
    static let maximumFiles = 500
    static let maximumDepth = 8
    /// Prepared bytes held while reviewing; the rest waits for another batch.
    static let maximumBatchBytes = 256 * 1_024 * 1_024

    let documentID: DocumentID
    let revision: UInt64
    let capacity: AssetImportCapacity
    var items: [AssetImportItem]
    /// Files over the 500-file limit, symbolic links and packages.
    let skippedFileCount: Int

    /// Each item's status with the project limits applied to the included
    /// ready items in order (images 2,000, fonts 200, video/audio 500, all
    /// project files 2,000 and 2 GB).
    var statuses: [AssetImportStatus] { Self.resolve(items, capacity: capacity) }

    static func resolve(_ items: [AssetImportItem], capacity: AssetImportCapacity) -> [AssetImportStatus] {
        var used = capacity
        return items.map { item -> AssetImportStatus in
            guard item.assessment == .ready, item.include, let payload = item.payload else { return item.assessment }
            let bytes = payload.resource.data.count
            guard used.resources + 1 <= ProjectResourceIndex.maximumResourceCount,
                  used.resourceBytes + bytes <= ProjectResourceIndex.maximumTotalBytes else {
                return .overCapacity("The project can keep at most \(ProjectResourceIndex.maximumResourceCount) files (2 GB); not imported")
            }
            switch payload {
            case .image:
                guard used.images + 1 <= ImageAsset.maximumAssetCount else {
                    return .overCapacity("The project can keep at most \(ImageAsset.maximumAssetCount) images; not imported")
                }
                used.images += 1
            case .font:
                guard used.fonts + 1 <= FontAsset.maximumAssetCount else {
                    return .overCapacity("The project can keep at most \(FontAsset.maximumAssetCount) font faces; not imported")
                }
                used.fonts += 1
            case .media:
                guard used.media + 1 <= MediaAsset.maximumAssetCount else {
                    return .overCapacity("The project can keep at most \(MediaAsset.maximumAssetCount) video, audio and captions files; not imported")
                }
                used.media += 1
            }
            used.resources += 1
            used.resourceBytes += bytes
            return .ready
        }
    }

    var importableCount: Int {
        let statuses = self.statuses
        return items.indices.filter { items[$0].include && statuses[$0] == .ready }.count
    }

    /// "12 ready · 2 duplicates skipped · 1 refused"
    var summary: String {
        let statuses = self.statuses
        var ready = 0, excluded = 0, duplicates = 0, refused = 0, over = 0
        for (index, status) in statuses.enumerated() {
            switch status {
            case .ready: if items[index].include { ready += 1 } else { excluded += 1 }
            case .duplicateInProject, .duplicateInBatch: duplicates += 1
            case .refused: refused += 1
            case .overCapacity: over += 1
            }
        }
        var parts = ["\(ready) ready"]
        if excluded > 0 { parts.append("\(excluded) not selected") }
        if duplicates > 0 { parts.append("\(duplicates) duplicate\(duplicates == 1 ? "" : "s") skipped") }
        if refused > 0 { parts.append("\(refused) refused") }
        if over > 0 { parts.append("\(over) over the project limits") }
        if skippedFileCount > 0 { parts.append("\(skippedFileCount) not read") }
        return parts.joined(separator: " · ")
    }

    /// The one command for the included ready items, validated against the
    /// document it was staged for. Refused as stale when the document or its
    /// revision changed meanwhile.
    func commit(against document: CanonicalDocument) throws -> AssetImportCommit {
        guard document.id == documentID, document.revision == revision else { throw AssetImportError.stale }
        let statuses = self.statuses
        var commands: [DocumentCommand] = []
        var resources: [StagedProjectResource] = []
        var imageIDs: [AssetID] = []
        var fonts: [FontAsset] = []
        var media: [MediaAsset] = []
        for (index, item) in items.enumerated() where item.include && statuses[index] == .ready {
            guard let payload = item.payload else { continue }
            resources.append(payload.resource)
            switch payload {
            case .image(let prepared):
                var asset = prepared.asset
                if let folder = item.folderPath, let organization = try? AssetOrganization(folderPath: folder) {
                    asset.organization = organization
                }
                commands.append(.insertImageAsset(InsertImageAssetCommand(
                    asset: asset, index: document.imageAssets.count + imageIDs.count)))
                imageIDs.append(asset.id)
            case .font(let prepared):
                var font = prepared.font
                if let rights = item.fontRights { font.rights = rights }
                fonts.append(font)
            case .media(let prepared):
                media.append(prepared.media)
            }
        }
        if !fonts.isEmpty {
            commands.append(try FontAssetEditing.prepare(document.fontAssets + fonts, document: document))
        }
        if !media.isEmpty {
            commands.append(try MediaAssetEditing.prepare(document.mediaAssets + media, document: document))
        }
        guard !commands.isEmpty else { throw AssetImportError.nothingToImport }
        let command = commands.count == 1 ? commands[0] : DocumentCommand.batch(commands)
        let availability = CommandRegistry().availability(for: command, in: document)
        guard availability.isEnabled else {
            throw AssetImportError.refused(availability.disabledReason ?? "The project refused these assets.")
        }
        return AssetImportCommit(command: command, resources: resources, imageAssetIDs: imageIDs,
                                 fontCount: fonts.count, mediaCount: media.count)
    }
}

// MARK: - Files and folders

struct AssetImportSource: Equatable, Sendable {
    let url: URL
    let displayName: String
    let folderPath: String?
}

/// Expands chosen files and folders. Hidden files and packages are skipped,
/// symbolic links are not followed, folders are read 8 levels deep at most
/// and at most 500 files are taken. Files inside one folder are ordered by
/// their relative path, so the same folder always stages the same way.
enum AssetImportEnumerator {
    static func sources(from urls: [URL], checkpoint: () throws -> Void = {}) throws -> (sources: [AssetImportSource], skipped: Int) {
        var sources: [AssetImportSource] = []
        var skipped = 0
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey, .isRegularFileKey]
        func add(_ source: AssetImportSource) {
            if sources.count < AssetImportPlan.maximumFiles { sources.append(source) } else { skipped += 1 }
        }
        for url in urls {
            try checkpoint()
            let values = try? url.resourceValues(forKeys: Set(keys))
            if values?.isSymbolicLink == true || values?.isPackage == true {
                skipped += 1
                continue
            }
            guard values?.isDirectory == true else {
                add(AssetImportSource(url: url, displayName: url.lastPathComponent, folderPath: nil))
                continue
            }
            guard let enumerator = FileManager.default.enumerator(
                at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else {
                skipped += 1
                continue
            }
            var found: [(relative: [String], url: URL)] = []
            while let next = enumerator.nextObject() as? URL {
                try checkpoint()
                let item = try? next.resourceValues(forKeys: Set(keys))
                let relative = relativeComponents(of: next, under: url)
                if item?.isSymbolicLink == true { continue }
                if item?.isDirectory == true {
                    if item?.isPackage == true { skipped += 1; enumerator.skipDescendants() }
                    else if relative.count >= AssetImportPlan.maximumDepth { enumerator.skipDescendants() }
                    continue
                }
                guard item?.isRegularFile == true else { continue }
                found.append((relative, next))
            }
            found.sort {
                $0.relative.joined(separator: "/").utf8.lexicographicallyPrecedes($1.relative.joined(separator: "/").utf8)
            }
            for entry in found {
                let folders = [url.lastPathComponent] + entry.relative.dropLast()
                add(AssetImportSource(url: entry.url, displayName: entry.url.lastPathComponent, folderPath: folderPath(folders)))
            }
        }
        return (sources, skipped)
    }

    static func relativeComponents(of url: URL, under root: URL) -> [String] {
        let base = root.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        let full = url.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        guard full.count > base.count, Array(full.prefix(base.count)) == base else { return [url.lastPathComponent] }
        return Array(full.dropFirst(base.count))
    }

    /// The asset folder for an image found in a chosen folder: the chosen
    /// folder's name and its subfolders, at most 4 levels of 40 bytes each
    /// (AssetOrganization rules). nil when nothing valid remains.
    static func folderPath(_ segments: [String]) -> String? {
        // Review R2-F9: clean the precomposed form (the form AssetOrganization
        // validates), and drop only segments that still fail, not the folder.
        let cleaned = segments.compactMap { segment -> String? in
            var value = String(String.UnicodeScalarView(segment.precomposedStringWithCanonicalMapping.unicodeScalars.filter {
                !CharacterSet.controlCharacters.contains($0)
            }))
            value = value.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: "\\", with: "-")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            while value.utf8.count > 40 { value.removeLast() }
            value = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty, value != ".", value != "..",
                  (try? AssetOrganization.normalizedFolder(value)) != nil else { return nil }
            return value
        }
        guard !cleaned.isEmpty else { return nil }
        return try? AssetOrganization.normalizedFolder(cleaned.prefix(4).joined(separator: "/"))
    }
}

// MARK: - Staging (off the main actor)

enum AssetImportStager {
    static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "tif", "tiff", "heic", "heif", "svg"]
    static let fontExtensions: Set<String> = ["woff2", "ttf"]
    static let unsupportedMessage =
        "SiteForge can't import this kind of file. Choose images, WOFF2 or TrueType fonts, MP4 or WebM video, MP3, M4A, OGG or WAV audio, or WebVTT captions."
    static let batchLimitMessage =
        "This import already holds 256 MB of files; import this one in another batch"

    private enum Route { case image, font, media, unknown }

    /// Reads, checks and classifies every file with the existing importers,
    /// then marks duplicates in the project and within the batch. Cancellable
    /// between files; nothing touches the project.
    static func stage(
        _ urls: [URL],
        against document: CanonicalDocument,
        capacity: AssetImportCapacity,
        progress: @escaping @Sendable (Int, Int) async -> Void = { _, _ in }
    ) async throws -> AssetImportPlan {
        let access = urls.map { ($0, $0.startAccessingSecurityScopedResource()) }
        defer { for (url, granted) in access where granted { url.stopAccessingSecurityScopedResource() } }
        let expanded = try AssetImportEnumerator.sources(from: urls, checkpoint: { try Task.checkCancellation() })
        let imageWorker = ImageImportWorker()
        let fontWorker = FontImportWorker()
        let mediaWorker = MediaImportWorker()
        var items: [AssetImportItem] = []
        var hashes: [String: String] = [:]
        var faces: [String: String] = [:]
        var heldBytes = 0
        let total = expanded.sources.count
        for (offset, source) in expanded.sources.enumerated() {
            try Task.checkCancellation()
            await progress(offset, total)
            let size = (try? source.url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            if heldBytes + size > AssetImportPlan.maximumBatchBytes {
                items.append(item(source, kind: nil, bytes: size, status: .overCapacity(batchLimitMessage), category: "batch-limit"))
                continue
            }
            let prepared = await prepare(source.url, image: imageWorker, font: fontWorker, media: mediaWorker)
            guard case .success(let payload) = prepared.result else {
                if case .failure(let failure) = prepared.result {
                    items.append(item(source, kind: prepared.kind, bytes: size, status: .refused(failure.message),
                                      category: failure.category))
                }
                continue
            }
            let status = assess(payload, name: source.displayName, in: document, hashes: hashes, faces: faces)
            guard status == .ready else {
                items.append(item(source, kind: prepared.kind, bytes: size, status: status, category: status.diagnosticCategory))
                continue
            }
            hashes[payload.contentHash] = source.displayName
            if case .font(let font) = payload { faces[font.font.faceKey] = source.displayName }
            let bytes = payload.resource.data.count
            heldBytes += bytes
            var rights: FontEmbeddingRights?
            if case .font(let font) = payload { rights = font.font.rights }
            items.append(AssetImportItem(
                id: UUID(), displayName: source.displayName, kind: prepared.kind, byteCount: bytes, assessment: .ready,
                include: true, payload: payload,
                folderPath: prepared.kind == .image || prepared.kind == .svg ? source.folderPath : nil,
                fontRights: rights, failureCategory: nil
            ))
        }
        try Task.checkCancellation()
        await progress(total, total)
        return AssetImportPlan(documentID: document.id, revision: document.revision, capacity: capacity,
                               items: items, skippedFileCount: expanded.skipped)
    }

    private static func item(
        _ source: AssetImportSource, kind: AssetImportKind?, bytes: Int, status: AssetImportStatus, category: String
    ) -> AssetImportItem {
        AssetImportItem(id: UUID(), displayName: source.displayName, kind: kind, byteCount: bytes, assessment: status,
                        include: false, payload: nil, folderPath: nil, fontRights: nil, failureCategory: category)
    }

    /// Existing project content first, then earlier files of this batch.
    static func assess(
        _ payload: AssetImportPayload,
        name: String,
        in document: CanonicalDocument,
        hashes: [String: String],
        faces: [String: String]
    ) -> AssetImportStatus {
        switch payload {
        case .image(let prepared):
            if let existing = document.imageAssets.first(where: { $0.contentHash == prepared.asset.contentHash }) {
                return .duplicateInProject(existing.displayName)
            }
        case .font(let prepared):
            if let existing = document.fontAssets.first(where: { $0.contentHash == prepared.font.contentHash }) {
                return .duplicateInProject("\(existing.family) \(existing.weight) \(existing.style.rawValue)")
            }
            if document.fontAssets.contains(where: { $0.faceKey == prepared.font.faceKey }) {
                return .refused(FontImportError.duplicateFace.errorDescription ?? "The project already has this font face.")
            }
            if let other = faces[prepared.font.faceKey], hashes[prepared.font.contentHash] == nil {
                return .refused("Another file in this import, \u{201C}\(other)\u{201D}, has the same font family, weight and style.")
            }
        case .media(let prepared):
            if let existing = document.mediaAssets.first(where: { $0.contentHash == prepared.media.contentHash }) {
                return .duplicateInProject(existing.displayName)
            }
        }
        if let earlier = hashes[payload.contentHash] { return .duplicateInBatch(earlier) }
        return .ready
    }

    private struct Failure: Error, Sendable {
        let message: String
        let category: String
    }

    private struct Prepared: Sendable {
        let kind: AssetImportKind?
        let result: Result<AssetImportPayload, Failure>
    }

    private static func route(for url: URL) -> Route {
        let ext = url.pathExtension.lowercased()
        if imageExtensions.contains(ext) { return .image }
        if fontExtensions.contains(ext) { return .font }
        if ProjectMediaFormatSniffer.knownExtensions.contains(ext) { return .media }
        return .unknown
    }

    /// The existing workers decide; a file with an unknown extension is tried
    /// as a font, then as video/audio, then as an image (content sniffing).
    private static func prepare(
        _ url: URL, image: ImageImportWorker, font: FontImportWorker, media: MediaImportWorker
    ) async -> Prepared {
        switch route(for: url) {
        case .image: return await prepareImage(url, worker: image)
        case .font: return await prepareFont(url, worker: font)
        case .media: return await prepareMedia(url, worker: media)
        case .unknown:
            let asFont = await prepareFont(url, worker: font)
            if case .success = asFont.result { return asFont }
            let asMedia = await prepareMedia(url, worker: media)
            if case .success = asMedia.result { return asMedia }
            let asImage = await prepareImage(url, worker: image)
            if case .success = asImage.result { return asImage }
            return Prepared(kind: nil, result: .failure(Failure(message: unsupportedMessage, category: "unsupported-format")))
        }
    }

    private static func prepareImage(_ url: URL, worker: ImageImportWorker) async -> Prepared {
        do {
            let prepared = try await worker.prepare(url: url)
            return Prepared(kind: prepared.asset.format == .svg ? .svg : .image, result: .success(.image(prepared)))
        } catch let error as ImageImportError {
            return Prepared(kind: .image, result: .failure(Failure(message: error.errorDescription ?? unsupportedMessage,
                                                                   category: error.diagnosticCategory)))
        } catch {
            return Prepared(kind: .image, result: .failure(Failure(message: ImageImportError.ioFailure.errorDescription ?? "",
                                                                   category: "io-failure")))
        }
    }

    private static func prepareFont(_ url: URL, worker: FontImportWorker) async -> Prepared {
        do {
            let prepared = try await worker.prepare(url: url)
            return Prepared(kind: .font, result: .success(.font(prepared)))
        } catch let error as FontImportError {
            return Prepared(kind: .font, result: .failure(Failure(message: error.errorDescription ?? unsupportedMessage,
                                                                  category: error.diagnosticCategory)))
        } catch {
            return Prepared(kind: .font, result: .failure(Failure(message: FontImportError.ioFailure.errorDescription ?? "",
                                                                  category: "io-failure")))
        }
    }

    private static func prepareMedia(_ url: URL, worker: MediaImportWorker) async -> Prepared {
        do {
            let prepared = try await worker.prepare(url: url)
            return Prepared(kind: AssetImportKind(prepared.media.format.kind), result: .success(.media(prepared)))
        } catch let error as MediaImportError {
            return Prepared(kind: nil, result: .failure(Failure(message: error.errorDescription ?? unsupportedMessage,
                                                                category: error.diagnosticCategory)))
        } catch {
            return Prepared(kind: nil, result: .failure(Failure(message: MediaImportError.ioFailure.errorDescription ?? "",
                                                                category: "io-failure")))
        }
    }
}

// MARK: - Sheet request, result and model

/// The open Import Assets sheet (`WorkspaceShellState.assetImportRequest`).
struct AssetImportRequest: Identifiable {
    let id = UUID()
    let urls: [URL]
    /// Opens the files-and-folders panel again ("Add Files…"); nil hides it.
    let chooseMore: (@MainActor () -> [URL]?)?
    /// Called once after the import committed: select, refresh, announce.
    let didImport: (@MainActor (AssetImportCommitResult) -> Void)?

    init(
        urls: [URL],
        chooseMore: (@MainActor () -> [URL]?)? = nil,
        didImport: (@MainActor (AssetImportCommitResult) -> Void)? = nil
    ) {
        self.urls = urls
        self.chooseMore = chooseMore
        self.didImport = didImport
    }
}

struct AssetImportCommitResult: Equatable, Sendable {
    let importedCount: Int
    let imageCount: Int
    let fontCount: Int
    let mediaCount: Int
    let skippedCount: Int
    /// After commit the first imported image is selected in the Assets panel.
    let firstImageAssetID: AssetID?
    let announcement: String
}

/// SF-0309-008: counts and categories only (no names, paths or IDs).
struct AssetImportDiagnosticRecord: Equatable, Sendable {
    let requirementID: String
    let operation: String
    let itemCount: Int
    let importedCount: Int
    let countsByKind: [String: Int]
    let countsByStatus: [String: Int]
    let failureCategories: [String]
    let durationNanoseconds: UInt64
}

@MainActor
final class AssetImportStagingModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case staging(done: Int, total: Int)
        case ready
        case committing
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var plan: AssetImportPlan? = nil
    @Published private(set) var status = ""
    private(set) var urls: [URL] = []
    /// The URLs the current `plan` was staged from; restored when a re-review
    /// is stopped, so files added meanwhile can be added again (review R2-F3).
    private var stagedURLs: [URL] = []

    let lifecycle: DocumentLifecycleController
    private let announcer: AccessibilityAnnouncementPoster
    private var task: Task<Void, Never>? = nil
    private var generation = 0
    private(set) var diagnostics = BoundedDiagnosticBuffer<AssetImportDiagnosticRecord>()
    var diagnosticRecords: [AssetImportDiagnosticRecord] { diagnostics.snapshot() }

    init(lifecycle: DocumentLifecycleController, announcer: AccessibilityAnnouncementPoster = .native) {
        self.lifecycle = lifecycle
        self.announcer = announcer
    }

    var statuses: [AssetImportStatus] { plan?.statuses ?? [] }
    var importableCount: Int { plan?.importableCount ?? 0 }

    /// Adds files or folders and reviews the whole selection again.
    func stage(adding newURLs: [URL]) {
        let added = newURLs.filter { url in !urls.contains(url) }
        guard !added.isEmpty else { return }
        urls += added
        restage()
    }

    func setIncluded(_ id: UUID, _ included: Bool) {
        guard var plan, let index = plan.items.firstIndex(where: { $0.id == id }),
              plan.items[index].assessment == .ready else { return }
        plan.items[index].include = included
        self.plan = plan
    }

    func setRights(_ id: UUID, _ rights: FontEmbeddingRights) {
        guard var plan, let index = plan.items.firstIndex(where: { $0.id == id }),
              plan.items[index].fontRights != nil else { return }
        plan.items[index].fontRights = rights
        self.plan = plan
    }

    /// `announcing: false` when the caller posts its own message (the sheet's
    /// Cancel), so VoiceOver hears one announcement (review R2-F8).
    func cancel(announcing: Bool = true) {
        guard let running = task else { return }
        running.cancel()
        task = nil
        generation += 1
        if case .staging = phase {
            urls = plan == nil ? [] : stagedURLs
            phase = plan == nil ? .idle : .ready
            if announcing { post("Review cancelled. Nothing changed.") }
        }
    }

    /// Commits the included ready items as one undoable change; `available`
    /// is the workspace's lifecycle and variant-editing availability.
    @discardableResult
    func commit(available: Bool) -> AssetImportCommitResult? {
        guard let plan, phase == .ready else { return nil }
        guard available else {
            post(AssetImportError.unavailable.errorDescription ?? "")
            return nil
        }
        let started = ContinuousClock.now
        phase = .committing
        do {
            let prepared = try plan.commit(against: lifecycle.session.document)
            try lifecycle.installingProjectResources(prepared.resources) {
                _ = try lifecycle.session.execute(prepared.command, label: prepared.undoLabel)
            }
            let skipped = plan.items.count - prepared.importedCount
            var parts = ["Imported \(prepared.importedCount) asset\(prepared.importedCount == 1 ? "" : "s")"]
            if skipped > 0 { parts.append("\(skipped) not imported") }
            parts.append("choose Undo to remove them")
            let result = AssetImportCommitResult(
                importedCount: prepared.importedCount, imageCount: prepared.imageAssetIDs.count,
                fontCount: prepared.fontCount, mediaCount: prepared.mediaCount, skippedCount: skipped,
                firstImageAssetID: prepared.imageAssetIDs.first, announcement: parts.joined(separator: "; ") + "."
            )
            record("commit", plan: plan, imported: prepared.importedCount, failure: nil, started: started)
            phase = .idle
            status = result.announcement
            return result
        } catch {
            let message = (error as? AssetImportError)?.errorDescription
                ?? AssetImportError.refused(error.localizedDescription).errorDescription ?? ""
            record("commit", plan: plan, imported: 0,
                   failure: (error as? AssetImportError)?.diagnosticCategory ?? "command", started: started)
            phase = .ready
            post(message)
            return nil
        }
    }

    private func restage() {
        if let running = task { running.cancel() }
        generation += 1
        let requestGeneration = generation
        let document = lifecycle.session.document
        let capacity = AssetImportCapacity(document: document, package: lifecycle.staticBuildResourceSnapshot())
        let urls = self.urls
        let started = ContinuousClock.now
        phase = .staging(done: 0, total: 0)
        status = "Reviewing the chosen files…"
        task = Task { [weak self] in
            do {
                let plan = try await AssetImportStagingModel.stageOffMain(urls, document: document, capacity: capacity) {
                    [weak self] done, total in
                    await self?.noteProgress(done: done, total: total, generation: requestGeneration)
                }
                self?.finishStaging(plan, generation: requestGeneration, started: started)
            } catch is CancellationError {
                return
            } catch {
                self?.finishFailure(error.localizedDescription, generation: requestGeneration)
            }
        }
    }

    nonisolated private static func stageOffMain(
        _ urls: [URL], document: CanonicalDocument, capacity: AssetImportCapacity,
        progress: @escaping @Sendable (Int, Int) async -> Void
    ) async throws -> AssetImportPlan {
        let work = Task.detached(priority: .userInitiated) { () async throws -> AssetImportPlan in
            try await AssetImportStager.stage(urls, against: document, capacity: capacity, progress: progress)
        }
        return try await withTaskCancellationHandler {
            try await work.value
        } onCancel: {
            work.cancel()
        }
    }

    private func noteProgress(done: Int, total: Int, generation current: Int) {
        guard current == generation, case .staging = phase else { return }
        phase = .staging(done: done, total: total)
        status = total == 0 ? "Reviewing the chosen files…" : "Reviewing \(min(done + 1, total)) of \(total) files…"
    }

    private func finishStaging(_ plan: AssetImportPlan, generation current: Int, started: ContinuousClock.Instant) {
        guard current == generation else { return }
        task = nil
        self.plan = plan
        stagedURLs = urls
        phase = .ready
        record("stage", plan: plan, imported: 0, failure: nil, started: started)
        post(plan.items.isEmpty ? "No files to import were found. Nothing changed." : plan.summary)
    }

    private func finishFailure(_ message: String, generation current: Int) {
        guard current == generation else { return }
        task = nil
        phase = .failed(message)
        post(message)
    }

    private func record(_ operation: String, plan: AssetImportPlan, imported: Int, failure: String?,
                        started: ContinuousClock.Instant) {
        let statuses = plan.statuses
        var kinds: [String: Int] = [:]
        var outcomes: [String: Int] = [:]
        for (index, item) in plan.items.enumerated() {
            kinds[item.kind?.rawValue ?? "unknown", default: 0] += 1
            outcomes[statuses[index].diagnosticCategory, default: 0] += 1
        }
        let categories = Set(plan.items.compactMap(\.failureCategory) + (failure.map { [$0] } ?? [])).sorted()
        let elapsed = started.duration(to: .now).components
        let nanoseconds = UInt64(max(0, elapsed.seconds)) * 1_000_000_000
            + UInt64(max(0, elapsed.attoseconds / 1_000_000_000))
        diagnostics.append(AssetImportDiagnosticRecord(
            requirementID: "SF-0309-008", operation: operation, itemCount: plan.items.count, importedCount: imported,
            countsByKind: kinds, countsByStatus: outcomes, failureCategories: categories, durationNanoseconds: nanoseconds
        ))
    }

    private func post(_ message: String) {
        status = message
        announcer.post(message)
    }
}
