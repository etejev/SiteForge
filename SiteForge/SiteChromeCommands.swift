import Foundation

// MARK: - Site header and footer mode changes (ADR-0165, OD-165 D2/D8/D9/D11)
//
// Each edit is ONE `.batch` of existing commands (insertPage, insertNode,
// removeNode, setProperty, removeProperty, removePage, removeGuide), so undo,
// redo, coalescing boundaries, persisted history (schema 4) and snapshots work
// unchanged. The batch is validated once, at the end, by the command kernel.

enum SiteChromeEdit: Equatable, Sendable {
    /// "Make this the site header…": the source page's own section MOVES into
    /// the site chrome graph with the same identities; `apply` pages switch to
    /// Site (an own copy there is replaced, as Use site header). `replace`
    /// confirms replacing an existing site header (D9).
    case makeSite(PageFlowRole, from: PageID, apply: [PageID], replace: Bool)
    /// This page only / None → Site (D8: an own copy is removed; refused while
    /// something else points into it).
    case useSite(PageFlowRole, PageID)
    /// Site → This page only: an independent copy with fresh identities.
    case detach(PageFlowRole, PageID)
    /// Site or This page only → None.
    case setNone(PageFlowRole, PageID)
    /// Delete the site header (D11): every page using it loses it, or keeps an
    /// independent copy.
    case removeSite(PageFlowRole, keepCopies: Bool)

    var role: PageFlowRole {
        switch self {
        case .makeSite(let role, _, _, _), .useSite(let role, _), .detach(let role, _),
             .setNone(let role, _), .removeSite(let role, _): role
        }
    }

    /// Transaction name for the Undo menu and the announcement.
    var title: String {
        let noun = role == .footer ? "Footer" : "Header"
        switch self {
        case .makeSite: return "Make Site \(noun)"
        case .useSite: return "Use Site \(noun)"
        case .detach: return "Detach Site \(noun)"
        case .setNone: return "No \(noun) on This Page"
        case .removeSite(_, let keepCopies): return keepCopies ? "Delete Site \(noun), Keep Copies" : "Delete Site \(noun)"
        }
    }
}

enum SiteChromeEditError: Error, Equatable, LocalizedError, Sendable {
    case stale
    case cancelled
    case unsupportedRole
    case notAWebsitePage
    case noOwnSection(PageFlowRole)
    case siteExists(PageFlowRole, usedOn: Int)
    case noSite(PageFlowRole)
    case alreadySite(PageFlowRole)
    case notUsingSite(PageFlowRole)
    case alreadyNone(PageFlowRole)
    case inboundReferences(PageFlowRole, names: [String])
    case sharedContentRule(String)
    case invalidGraph(String)
    case capacity

    var errorDescription: String? {
        switch self {
        case .stale: "The page or project changed. Try again. Nothing changed."
        case .cancelled: "Cancelled. Nothing changed."
        case .unsupportedRole: "Only a Header or a Footer can be shared. Nothing changed."
        case .notAWebsitePage: "Choose a website page. Component originals and the site header itself have no Site setting. Nothing changed."
        case .noOwnSection(let role): "This page has no \(CanonicalSiteChrome.roleNoun(role)) of its own to share. Nothing changed."
        case .siteExists(let role, let count):
            "The site already has a \(CanonicalSiteChrome.roleNoun(role)), used on \(count) \(count == 1 ? "page" : "pages"). Confirm Replace to use this one instead. Nothing changed."
        case .noSite(let role): "The site has no shared \(CanonicalSiteChrome.roleNoun(role)) yet. Use Make this the site \(CanonicalSiteChrome.roleNoun(role))… first. Nothing changed."
        case .alreadySite(let role): "This page already uses the site \(CanonicalSiteChrome.roleNoun(role)). Nothing changed."
        case .notUsingSite(let role): "This page does not use the site \(CanonicalSiteChrome.roleNoun(role)). Nothing changed."
        case .alreadyNone(let role): "This page has no \(CanonicalSiteChrome.roleNoun(role)). Nothing changed."
        case .inboundReferences(let role, let names):
            "Other objects point into this page's \(CanonicalSiteChrome.roleNoun(role)): \(names.joined(separator: ", ")). Change those links or interactions first. Nothing changed."
        case .sharedContentRule(let reason): "\(reason) Nothing changed."
        case .invalidGraph(let reason): "This change would make the project invalid: \(reason) Nothing changed."
        case .capacity: "This change exceeds the project's object limit. Nothing changed."
        }
    }
}

struct PreparedSiteChromeEdit: Sendable {
    let command: DocumentCommand
    let title: String
    /// Pages whose header/footer mode or content changes (for announcements).
    let affectedPageIDs: [PageID]
}

struct SiteChromeCommandRegistry {
    static let maximumApplyPages = 1_000
    static let maximumReferenceNames = 5

    func prepare(_ edit: SiteChromeEdit, document: CanonicalDocument,
                 revision: UInt64? = nil, cancelled: Bool = false) throws -> PreparedSiteChromeEdit {
        guard !cancelled else { throw SiteChromeEditError.cancelled }
        guard revision == nil || revision == document.revision, document.revision < UInt64.max - 1 else {
            throw SiteChromeEditError.stale
        }
        let role = edit.role
        guard role == .header || role == .footer, let key = CanonicalSiteChrome.key(for: role) else {
            throw SiteChromeEditError.unsupportedRole
        }
        var commands: [DocumentCommand] = []
        var affected: [PageID] = []
        switch edit {
        case .makeSite(_, let sourceID, let apply, let replace):
            guard apply.count <= Self.maximumApplyPages, Set(apply).count == apply.count else { throw SiteChromeEditError.capacity }
            let source = try websitePage(sourceID, in: document)
            guard let sourceRootID = CanonicalSiteChrome.ownNode(role, in: source),
                  let pageRoot = CanonicalSiteChrome.root(of: source) else { throw SiteChromeEditError.noOwnSection(role) }
            if CanonicalSiteChrome.siteRoot(role, in: document) != nil, !replace {
                throw SiteChromeEditError.siteExists(role, usedOn: CanonicalSiteChrome.usage(document)[role]?.count ?? 0)
            }
            try refuseInboundReferences(into: sourceRootID, on: source, role: role, document: document)
            let moved = CanonicalSiteChrome.subtreeIDs(sourceRootID, in: source)
            try refuseSharedContentBreaks(moved, page: source, document: document)
            commands += removeSubtree(sourceRootID, page: source)
            let movedSet = Set(moved)
            if let graph = CanonicalSiteChrome.graph(in: document), let graphRoot = CanonicalSiteChrome.root(of: graph) {
                var remaining = graphRoot.childIDs
                if let old = CanonicalSiteChrome.ownNode(role, in: graph) {
                    commands += removeSubtree(old, page: graph)
                    remaining.removeAll { $0 == old }
                }
                let nodes = source.nodes.filter { movedSet.contains($0.id) }.map { node -> DocumentNode in
                    guard node.id == sourceRootID else { return node }
                    var copy = node
                    copy.parent = .node(graphRoot.id)
                    return copy
                }
                commands += try insertSubtree(nodes, rootID: sourceRootID, pageID: graph.id,
                                              index: role == .header ? 0 : remaining.count)
            } else {
                let graphID = PageID(), graphRootID = NodeID()
                let nodes = source.nodes.filter { movedSet.contains($0.id) }.map { node -> DocumentNode in
                    guard node.id == sourceRootID else { return node }
                    var copy = node
                    copy.parent = .node(graphRootID)
                    return copy
                }
                let graphRoot = DocumentNode(id: graphRootID, kind: .frame, name: "Root", parent: .page(graphID),
                                             childIDs: [sourceRootID])
                let graph = DocumentPage(id: graphID, name: CanonicalSiteChrome.graphName, route: PageRoute(rawValue: ""),
                                         role: .siteChrome, provenance: .authored,
                                         rootNodeIDs: [graphRootID], nodes: [graphRoot] + nodes)
                commands.append(.insertPage(.init(page: graph, index: document.pages.count)))
            }
            commands.append(setSite(role, rootID: pageRoot.id, pageID: source.id))
            affected.append(source.id)
            for pageID in apply where pageID != source.id {
                let page = try websitePage(pageID, in: document)
                guard let root = CanonicalSiteChrome.root(of: page) else { throw SiteChromeEditError.notAWebsitePage }
                if CanonicalSiteChrome.usesSite(role, page: page) { continue }
                if let own = CanonicalSiteChrome.ownNode(role, in: page) {
                    try refuseInboundReferences(into: own, on: page, role: role, document: document)
                    commands += removeSubtree(own, page: page)
                }
                commands.append(setSite(role, rootID: root.id, pageID: page.id))
                affected.append(page.id)
            }
            // D9: pages that used the replaced site header follow the new one.
            let followers = (CanonicalSiteChrome.usage(document)[role] ?? []).filter { !affected.contains($0) }
            affected += followers

        case .useSite(_, let pageID):
            let page = try websitePage(pageID, in: document)
            guard CanonicalSiteChrome.siteRoot(role, in: document) != nil else { throw SiteChromeEditError.noSite(role) }
            guard !CanonicalSiteChrome.usesSite(role, page: page) else { throw SiteChromeEditError.alreadySite(role) }
            guard let root = CanonicalSiteChrome.root(of: page) else { throw SiteChromeEditError.notAWebsitePage }
            if let own = CanonicalSiteChrome.ownNode(role, in: page) {
                try refuseInboundReferences(into: own, on: page, role: role, document: document)
                commands += removeSubtree(own, page: page)
            }
            commands.append(setSite(role, rootID: root.id, pageID: page.id))
            affected.append(page.id)

        case .detach(_, let pageID):
            let page = try websitePage(pageID, in: document)
            guard CanonicalSiteChrome.mode(role, page: page, document: document) == .site,
                  let property = siteProperty(key, page: page) else { throw SiteChromeEditError.notUsingSite(role) }
            commands.append(.removeProperty(.init(pageID: page.id, nodeID: property.rootID, propertyID: property.id)))
            commands += try copyCommands(role, to: page, document: document)
            affected.append(page.id)

        case .setNone(_, let pageID):
            let page = try websitePage(pageID, in: document)
            switch CanonicalSiteChrome.mode(role, page: page, document: document) {
            case .site:
                guard let property = siteProperty(key, page: page) else { throw SiteChromeEditError.stale }
                commands.append(.removeProperty(.init(pageID: page.id, nodeID: property.rootID, propertyID: property.id)))
            case .thisPageOnly(let own):
                commands += removeSubtree(own, page: page)
            case .none:
                // A damaged dangling key is cleared, too.
                guard let property = siteProperty(key, page: page) else { throw SiteChromeEditError.alreadyNone(role) }
                commands.append(.removeProperty(.init(pageID: page.id, nodeID: property.rootID, propertyID: property.id)))
            }
            affected.append(page.id)

        case .removeSite(_, let keepCopies):
            guard let graph = CanonicalSiteChrome.graph(in: document),
                  let siteRootID = CanonicalSiteChrome.ownNode(role, in: graph) else { throw SiteChromeEditError.noSite(role) }
            for pageID in CanonicalSiteChrome.usage(document)[role] ?? [] {
                let page = try websitePage(pageID, in: document)
                guard let property = siteProperty(key, page: page) else { throw SiteChromeEditError.stale }
                commands.append(.removeProperty(.init(pageID: page.id, nodeID: property.rootID, propertyID: property.id)))
                if keepCopies { commands += try copyCommands(role, to: page, document: document) }
                affected.append(page.id)
            }
            let otherRole: PageFlowRole = role == .header ? .footer : .header
            if CanonicalSiteChrome.ownNode(otherRole, in: graph) == nil {
                commands += document.guides.filter { $0.pageID == graph.id }.map {
                    DocumentCommand.removeGuide(RemoveGuideCommand(guideID: $0.id))
                }
                commands.append(.removePage(.init(pageID: graph.id)))
            } else {
                commands += removeSubtree(siteRootID, page: graph)
            }
        }
        guard !commands.isEmpty else { throw SiteChromeEditError.stale }
        let addedNodes = commands.reduce(0) { count, command in
            if case .insertNode = command { return count + 1 }
            if case .removeNode = command { return count - 1 }  // leaf removals (removeSubtree); review R3-F06
            if case .insertPage(let value) = command { return count + value.page.nodes.count }
            return count
        }
        guard document.pages.reduce(0, { $0 + $1.nodes.count }) + addedNodes <= InsertionPolicy.maximumNodeCount else {
            throw SiteChromeEditError.capacity
        }
        let batch = DocumentCommand.batch(commands)
        let availability = CommandRegistry().availability(for: batch, in: document)
        guard availability.isEnabled else {
            throw SiteChromeEditError.invalidGraph(availability.disabledReason ?? "The change could not be validated.")
        }
        return .init(command: batch, title: edit.title, affectedPageIDs: affected)
    }

    // MARK: Helpers

    private func websitePage(_ id: PageID, in document: CanonicalDocument) throws -> DocumentPage {
        guard let page = document.pages.first(where: { $0.id == id }) else { throw SiteChromeEditError.stale }
        guard page.role.isWebsiteRoute, CanonicalSiteChrome.root(of: page)?.kind == .frame else {
            throw SiteChromeEditError.notAWebsitePage
        }
        return page
    }

    private func setSite(_ role: PageFlowRole, rootID: NodeID, pageID: PageID) -> DocumentCommand {
        // `role` is header or footer here, so the property always exists.
        let property = CanonicalSiteChrome.siteModeProperty(role)
            ?? NodeProperty(key: PropertyKey(rawValue: CanonicalSiteChrome.headerKey), value: .string(CanonicalSiteChrome.siteValue))
        return .setProperty(.init(pageID: pageID, nodeID: rootID, property: property))
    }

    private func siteProperty(_ key: String, page: DocumentPage) -> (rootID: NodeID, id: PropertyID)? {
        guard let root = CanonicalSiteChrome.root(of: page), let property = root.insertionProperty(key) else { return nil }
        return (root.id, property.id)
    }

    /// Children before parents, so every `removeNode` removes a leaf.
    func removeSubtree(_ rootID: NodeID, page: DocumentPage) -> [DocumentCommand] {
        CanonicalSiteChrome.subtreeIDs(rootID, in: page).reversed().map {
            DocumentCommand.removeNode(RemoveNodeCommand(pageID: page.id, nodeID: $0))
        }
    }

    /// Parents before children, each child at its final index (as Copy Header/Footer does).
    func insertSubtree(_ nodes: [DocumentNode], rootID: NodeID, pageID: PageID, index: Int) throws -> [DocumentCommand] {
        let byID = Dictionary(nodes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var commands: [DocumentCommand] = []
        var pending: [(NodeID, Int)] = [(rootID, index)]
        while let (id, position) = pending.popLast() {
            guard var node = byID[id] else { throw SiteChromeEditError.invalidGraph("A shared object is missing.") }
            pending.append(contentsOf: node.childIDs.enumerated().reversed().map { ($0.element, $0.offset) })
            node.childIDs = []
            commands.append(.insertNode(.init(pageID: pageID, node: node, index: position)))
        }
        return commands
    }

    /// An independent This-page-only copy of the site section (fresh identities).
    private func copyCommands(_ role: PageFlowRole, to page: DocumentPage, document: CanonicalDocument) throws -> [DocumentCommand] {
        guard let graph = CanonicalSiteChrome.graph(in: document),
              let siteRootID = CanonicalSiteChrome.ownNode(role, in: graph),
              let pageRoot = CanonicalSiteChrome.root(of: page) else { throw SiteChromeEditError.noSite(role) }
        let included = Set(CanonicalSiteChrome.subtreeIDs(siteRootID, in: graph))
        let clone = try CanonicalPageGraphClone.prepare(page: graph, included: included, destinationPageID: page.id,
                                                        destinationParent: pageRoot.id, preservePageLinks: true)
        guard let copiedRoot = clone.nodeIDs[siteRootID] else { throw SiteChromeEditError.invalidGraph("A shared object is missing.") }
        return try insertSubtree(clone.nodes, rootID: copiedRoot, pageID: page.id,
                                 index: role == .header ? 0 : pageRoot.childIDs.count)
    }

    /// D8: anything outside the subtree that names one of its objects (section
    /// links, interactions, component actions, chrome references) blocks the
    /// change; the user retargets it first. Names are layer names, not content.
    private func refuseInboundReferences(into rootID: NodeID, on page: DocumentPage, role: PageFlowRole,
                                         document: CanonicalDocument) throws {
        let inside = Set(CanonicalSiteChrome.subtreeIDs(rootID, in: page))
        let tokens = Set(inside.map(\.description))
        var names: [String] = []
        for candidate in document.pages {
            for node in candidate.nodes where !inside.contains(node.id) {
                let refers = node.properties.contains { property in
                    guard case .string(let raw) = property.value else { return false }
                    return Self.uuidTokens(raw).contains { tokens.contains($0) }
                }
                if refers { names.append(node.name) }
                if names.count >= Self.maximumReferenceNames { break }
            }
            if names.count >= Self.maximumReferenceNames { break }
        }
        guard names.isEmpty else { throw SiteChromeEditError.inboundReferences(role, names: names) }
    }

    /// Shared content cannot use page variables or target objects outside itself.
    private func refuseSharedContentBreaks(_ moved: [NodeID], page: DocumentPage, document: CanonicalDocument) throws {
        let movedSet = Set(moved)
        let byID = Dictionary(page.nodes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for id in moved {
            guard let node = byID[id] else { continue }
            if node.properties.contains(where: { $0.key.rawValue.hasPrefix(CanonicalPageState.prefix) }) {
                throw SiteChromeEditError.sharedContentRule("“\(node.name)” uses a page variable, which belongs to one page.")
            }
            guard let events = try? CanonicalEventGraph.resolve(node) else { continue }
            for action in events.interactions.flatMap(\.actions) {
                if action.kind.usesVariable {
                    throw SiteChromeEditError.sharedContentRule("“\(node.name)” sets a page variable, which belongs to one page.")
                }
                if let target = action.target, !movedSet.contains(target),
                   document.pages.contains(where: { candidate in candidate.nodes.contains { $0.id == target } }) {
                    throw SiteChromeEditError.sharedContentRule("“\(node.name)” has an interaction that targets an object outside the shared section.")
                }
            }
        }
    }

    /// Lowercased UUID strings inside a property value (plain IDs, JSON, lists).
    static func uuidTokens(_ text: String) -> [String] {
        var result: [String] = [], token = ""
        for character in text {
            if character.isHexDigit || character == "-" { token.append(character); continue }
            if token.count == 36, UUID(uuidString: token) != nil { result.append(token.lowercased()) }
            token = ""
        }
        if token.count == 36, UUID(uuidString: token) != nil { result.append(token.lowercased()) }
        return result
    }
}

/// "Same as this one" for the promote sheet and the one-time hint (D2):
/// equal structure, names, property keys, values and origins, ignoring the
/// identities a copy renews (objects, fill layers, stops, options, fluid
/// values). Identities shared by copies (pages, images, media, tokens, other
/// objects) must be equal.
enum SiteChromeComparison {
    static func matches(_ lhs: NodeID, on lhsPageID: PageID, _ rhs: NodeID, on rhsPageID: PageID,
                        in document: CanonicalDocument) -> Bool {
        guard let lhsPage = document.pages.first(where: { $0.id == lhsPageID }),
              let rhsPage = document.pages.first(where: { $0.id == rhsPageID }) else { return false }
        let lhsIDs = CanonicalSiteChrome.subtreeIDs(lhs, in: lhsPage), rhsIDs = CanonicalSiteChrome.subtreeIDs(rhs, in: rhsPage)
        guard !lhsIDs.isEmpty, lhsIDs.count == rhsIDs.count else { return false }
        let compared = Set(lhsIDs).union(rhsIDs)
        var external = Set(document.pages.map(\.id.description))
        external.formUnion(document.pages.flatMap(\.nodes).map(\.id).filter { !compared.contains($0) }.map(\.description))
        external.formUnion(document.imageAssets.map(\.id.description))
        external.formUnion(document.mediaAssets.map(\.id.description))
        external.formUnion(document.colorTokens.map(\.id.description))
        return normalized(lhsIDs, page: lhsPage, external: external) == normalized(rhsIDs, page: rhsPage, external: external)
    }

    static func normalized(_ ids: [NodeID], page: DocumentPage, external: Set<String>) -> [String] {
        let byID = Dictionary(page.nodes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var numbering: [String: Int] = [:]
        var lines: [String] = []
        for id in ids {
            guard let node = byID[id] else { return [] }
            var line = normalize(id.description, &numbering, external: external)
            line += "|\(node.kind.rawValue)|\(node.name)|\(node.childIDs.map { normalize($0.description, &numbering, external: external) }.joined(separator: ","))"
            lines.append(line)
            for property in node.properties {
                let value: String
                switch property.value {
                case .string(let raw): value = "s:" + normalize(raw, &numbering, external: external)
                case .number(let number): value = "n:\(number)"
                case .boolean(let flag): value = "b:\(flag)"
                }
                lines.append("  " + normalize(property.key.rawValue, &numbering, external: external) + "=" + value + "|\(property.origin.rawValue)")
            }
        }
        return lines
    }

    /// Replaces every non-external UUID with its first-appearance number.
    private static func normalize(_ text: String, _ numbering: inout [String: Int], external: Set<String>) -> String {
        var output = "", token = ""
        func flush() {
            if token.count == 36, UUID(uuidString: token) != nil {
                let key = token.lowercased()
                if external.contains(key) { output += key }
                else {
                    let number = numbering[key] ?? numbering.count
                    numbering[key] = number
                    output += "#\(number)"
                }
            } else {
                output += token
            }
            token = ""
        }
        for character in text {
            if character.isHexDigit || character == "-" { token.append(character) }
            else { flush(); output.append(character) }
        }
        flush()
        return output
    }
}
