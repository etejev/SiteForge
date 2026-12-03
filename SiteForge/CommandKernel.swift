import Foundation

// SF-0303: authoring policy is stricter than historical decoding. Old page
// routes retain their intent; new edits use this one normalized static domain.
enum StaticPagePolicy {
    static func name(_ draft: String) throws -> String {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.utf8.count <= 256,
              value.rangeOfCharacter(from: .controlCharacters) == nil else {
            throw PageAuthoringError.invalidName
        }
        return value
    }

    static func route(_ draft: String) throws -> PageRoute {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let segments = value.dropFirst().split(separator: "/", omittingEmptySubsequences: false)
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-_")
        guard value.first == "/", value.utf8.count <= 1024, value != "/", value != "/404",
              !segments.isEmpty, segments.allSatisfy({ !$0.isEmpty && $0.unicodeScalars.allSatisfy(allowed.contains) }) else {
            throw PageAuthoringError.invalidRoute
        }
        return PageRoute(rawValue: value)
    }

    static func uniqueRoute(stem: String, in document: CanonicalDocument) -> String {
        let existing = Set(document.pages.map { $0.route.rawValue.lowercased() })
        var suffix = 1
        var candidate = stem
        while existing.contains(candidate) {
            suffix += 1
            candidate = "\(stem)-\(suffix)"
        }
        return candidate
    }

    static func duplicateName(_ source: String) throws -> String {
        var prefix = ""
        for character in source {
            let next = prefix + String(character)
            guard next.utf8.count <= 251 else { break }
            prefix = next
        }
        return try name((prefix.isEmpty ? "Page" : prefix) + " Copy")
    }
}

enum PageAuthoringError: Error, LocalizedError {
    case invalidName, invalidRoute, collision, protectedPage, stale, unavailable, cancelled, unchanged
    var errorDescription: String? {
        switch self {
        case .invalidName: "Enter a page name of 1–256 UTF-8 bytes without control characters."
        case .invalidRoute: "Use /about or /about/team with letters, digits, hyphens or underscores. / and /404 are protected."
        case .collision: "Another page already uses this route. Choose a unique path."
        case .protectedPage: "Home and Not Found cannot be deleted or assigned another route."
        case .stale: "The page context changed. Reopen this action and try again."
        case .unavailable: "Page editing is unavailable while the document is read-only or being replaced."
        case .cancelled: "Page edit cancelled. The document is unchanged."
        case .unchanged: "The page already has this value."
        }
    }
}

struct PageEditIdentity: Equatable {
    let documentID: DocumentID
    let revision: UInt64
    let pageID: PageID
}

/// R3-F05 (ADR-0165 / OD-165 D3): the New Page sheet's header and footer
/// choice. `.site` uses the site header and footer when the site has them
/// (otherwise the page is blank, as before); `.none` starts without them.
enum NewPageChrome: String, CaseIterable, Sendable {
    case site
    case none

    var title: String {
        switch self {
        case .site: "Site"
        case .none: "None"
        }
    }
}

enum PageEdit {
    case create(name: String, route: String, chrome: NewPageChrome = .site)
    case rename(String)
    case route(String)
    case duplicate
    case duplicateNamed(name: String, route: String)
    case delete
    case move(Int)

    var commandName: CommandName {
        switch self {
        case .create, .duplicate, .duplicateNamed: .insertPage
        case .rename: .renamePage
        case .route: .setPageRoute
        case .delete: .removePage
        case .move: .movePage
        }
    }
}

struct PreparedPageEdit {
    let command: DocumentCommand
    let selectedPageID: PageID
}

/// Shared by whole-page duplication and independent page-chrome copies.
/// Ownership and internal destinations are remapped; external references remain
/// explicit same-project references, never guesses based on names.
/// ADR-0165: how `CanonicalPageGraphClone` allocates identities. Editing
/// paths keep `.random` (independent copies). Site chrome output uses
/// `.deterministic`: each identity derives from the namespace (the published
/// page) and the source identity, so the same input always yields the same
/// clone and different pages never share an identity.
enum CloneIdentitySource: Equatable, Sendable {
    case random
    case deterministic(namespace: UUID)

    func identity(_ kind: String, _ source: String) -> UUID {
        switch self {
        case .random: UUID()
        case .deterministic(let namespace):
            DocumentPage.deterministicUUID(namespace: namespace, label: "site-chrome.\(kind).\(source)")
        }
    }
}

enum CanonicalPageGraphClone {
    struct Result { let nodes: [DocumentNode]; let nodeIDs: [NodeID: NodeID] }
    static func prepare(page: DocumentPage, included: Set<NodeID>? = nil,
                        destinationPageID: PageID, destinationParent: NodeID? = nil,
                        preservePageLinks: Bool = false, identity: CloneIdentitySource = .random) throws -> Result {
        let source = page.nodes.filter { included?.contains($0.id) ?? true }
        let ids = Dictionary(uniqueKeysWithValues: source.map { ($0.id, NodeID(identity.identity("node", $0.id.description))) })
        let nodes = try source.map { node -> DocumentNode in
            try Task.checkCancellation()
            let parent: NodeParent
            switch node.parent {
            case .page: parent = destinationParent.map(NodeParent.node) ?? .page(destinationPageID)
            case .node(let old):
                if let mapped = ids[old] { parent = .node(mapped) }
                else if let destinationParent { parent = .node(destinationParent) }
                else { throw PageAuthoringError.stale }
            }
            var layerIDs: [String: String] = [:], stopIDs: [String: [String: String]] = [:]
            if case .layers(let layers) = try CanonicalFillLayerCodec.decodeLayers(for: node) {
                for layer in layers {
                    layerIDs[layer.id.description] = FillLayerID(identity.identity("fill-layer", layer.id.description)).description
                    stopIDs[layer.id.description] = Dictionary(uniqueKeysWithValues: layer.stops.map { stop in
                        (stop.id.description, GradientStopID(identity.identity("gradient-stop", layer.id.description + "." + stop.id.description)).description)
                    })
                }
            }
            let targetNode = node.insertionStringProperty(CanonicalLinkTarget.namespace + "nodeID").flatMap(NodeID.init(uuidString:))
            let internalSection = targetNode.flatMap { ids[$0] } != nil
                && node.insertionStringProperty(CanonicalLinkTarget.namespace + "pageID") == page.id.description
            let properties = try node.properties.map { property -> NodeProperty in
                var key = property.key.rawValue, value = property.value
                if CanonicalPageChrome.referenceKeys.contains(key), case .string(let raw) = value {
                    guard let old = NodeID(uuidString: raw), let mapped = ids[old] else { throw PageAuthoringError.stale }
                    value = .string(mapped.description)
                } else if key == CanonicalLinkTarget.namespace + "pageID", value == .string(page.id.description),
                          !preservePageLinks || internalSection { value = .string(destinationPageID.description) }
                else if key == CanonicalLinkTarget.namespace + "nodeID", internalSection, let old = targetNode, let mapped = ids[old] {
                    value = .string(mapped.description)
                } else if key == CanonicalEventGraph.interactionsKey {
                    value = CanonicalEventGraph.remappingTargets(value, nodeMap: ids,
                        pageMap: preservePageLinks ? [:] : [page.id: destinationPageID],
                        freshIdentity: identity == .random)  // review R3-F03: deterministic output keeps interaction ids
                } else if CanonicalComponentAction.overrideID(key) != nil, case .string(let raw) = value,
                          let target = CanonicalComponentAction.decode(raw) {
                    switch target {
                    case .page(let id) where id == page.id && !preservePageLinks:
                        value = .string(CanonicalComponentAction.encode(.page(destinationPageID)))
                    case .section(let id, let nodeID) where id == page.id:
                        if let mapped = ids[nodeID] { value = .string(CanonicalComponentAction.encode(.section(pageID: destinationPageID, nodeID: mapped))) }
                    default: break
                    }
                } else if key == CanonicalFormField.optionsKey, case .string(let raw) = value {
                    value = .string(try CanonicalFormSelectOptions.remappingStableIDs(in: raw, newID: {
                        identity.identity("form-option", node.id.description + "." + $0.uuidString.lowercased())
                    }))
                } else if key.hasPrefix(CanonicalFluidValueCodec.namespace + "."), case .string(let raw) = value,
                          let target = FluidValueTarget(rawValue: String(key.dropFirst(CanonicalFluidValueCodec.namespace.count + 1))) {
                    value = .string(try CanonicalFluidValueCodec.remappingStableID(in: raw, target: target, newID: {
                        identity.identity("fluid-value", node.id.description + "." + $0.uuidString.lowercased())
                    }))
                }
                if key.hasPrefix(CanonicalFillLayerCodec.namespaceRoot + ".") {
                    var parts = key.split(separator: ".").map(String.init)
                    let oldLayer = parts.count > 4 ? parts[4] : ""
                    if key == CanonicalFillLayerCodec.orderKey, case .string(let raw) = value {
                        value = .string(raw.split(separator: ",").map { layerIDs[String($0)] ?? String($0) }.joined(separator: ","))
                    } else if key.hasSuffix(".stops"), case .string(let raw) = value {
                        value = .string(raw.split(separator: ",").map { stopIDs[oldLayer]?[String($0)] ?? String($0) }.joined(separator: ","))
                    }
                    if parts.count > 4 { parts[4] = layerIDs[oldLayer] ?? oldLayer }
                    if parts.count > 6, parts[5] == "stop" { parts[6] = stopIDs[oldLayer]?[parts[6]] ?? parts[6] }
                    key = parts.joined(separator: ".")
                }
                return .init(id: PropertyID(identity.identity("property", property.id.description)),
                             key: .init(rawValue: key), value: value, origin: property.origin)
            }
            guard let id = ids[node.id], node.childIDs.allSatisfy({ ids[$0] != nil }) else { throw PageAuthoringError.stale }
            return .init(id: id, kind: node.kind, name: node.name, parent: parent,
                childIDs: node.childIDs.compactMap { ids[$0] }, properties: properties)
        }
        return .init(nodes: nodes, nodeIDs: ids)
    }
}

enum PageChromeCopyError: String, Error, LocalizedError, Sendable {
    case stale, unavailable, missingSource, noTargets, noChanges, invalidGraph, dependency, cancelled, capacity
    var errorDescription: String? {
        switch self {
        case .stale: "The page, role, selection or document changed. Close this sheet and open Copy Header/Footer again. Nothing changed."
        case .unavailable: "Open a normal website page with a Header or Footer. Protected and component-definition pages cannot receive copies."
        case .missingSource: "The selected Header or Footer is missing. Choose an available role or restore it first."
        case .noTargets: "Select at least one eligible destination page."
        case .noChanges: "All selected roles already exist or destinations are ineligible. No content or Undo history changed."
        case .invalidGraph: "A chrome graph or destination is incompatible. Repair its ownership/references with the existing page controls, then retry. Nothing changed."
        case .dependency: "A referenced image, token, style, component or section is unavailable. Restore the original dependency before copying; no reference was guessed."
        case .cancelled: "Copy preparation cancelled. All pages and history are unchanged."
        case .capacity: "This copy exceeds the bounded page/node budget. Choose fewer destination pages."
        }
    }
}

struct PageChromeCopyTarget: Identifiable, Equatable, Sendable {
    let id: PageID
    let name: String
    let existingRoles: Set<PageFlowRole>
    let disabledReason: String?
}
struct PageChromeCopyRequest: Equatable, Sendable {
    let documentID: DocumentID
    let revision: UInt64
    let sourcePageID: PageID
    let sourceRoles: [PageFlowRole: NodeID]
    let roles: Set<PageFlowRole>
    let targetPageIDs: [PageID]
}
struct PageChromeCopySkip: Equatable, Sendable {
    let pageID: PageID
    let role: PageFlowRole
    let reason: String
}
struct PreparedPageChromeCopy: Sendable {
    let command: DocumentCommand
    let copiedPageIDs: [PageID]
    let copiedRoleIDs: [PageID: [NodeID]]
    let copiedRoleCount: Int
    let skipped: [PageChromeCopySkip]
}

/// Add-missing only. No existing subtree is deleted, merged or replaced, so
/// inbound references and destination body ownership remain intact.
struct PageChromeCopyRegistry {
    static let roles: [PageFlowRole] = [.header, .footer]
    static let maximumTargets = 100
    static let maximumSubtreeNodes = 10_000
    static let maximumDefinitions = 256
    static func sourceRoles(_ page: DocumentPage) -> [PageFlowRole: NodeID] {
        guard page.role.isWebsiteRoute, page.rootNodeIDs.count == 1,
              let root = page.nodes.first(where: { $0.id == page.rootNodeIDs[0] }) else { return [:] }
        var result: [PageFlowRole: NodeID] = [:]
        for role in roles {
            let matches = page.nodes.filter { $0.parent == .node(root.id) && CanonicalPageFlow.role($0) == role }
            if matches.count == 1 { result[role] = matches[0].id }
        }
        return result
    }
    static func targets(document: CanonicalDocument, sourcePageID: PageID) -> [PageChromeCopyTarget] {
        // ADR-0165: the site chrome graph is not a page; a role a page takes
        // from the site counts as existing (add-missing never replaces it).
        document.pages.filter { $0.id != sourcePageID && $0.role != .siteChrome }.map { page in
            let root = page.rootNodeIDs.first.flatMap { id in page.nodes.first { $0.id == id } }
            let reason: String?
            if page.role == .componentDefinition || page.role == .notFound { reason = "Protected/non-website destination" }
            else if page.rootNodeIDs.count != 1 || root?.kind != .frame { reason = "Requires one existing page root" }
            else if root?.selectionBooleanProperty("locked") == true || root?.selectionBooleanProperty("hidden") == true { reason = "Unlock and show the page root first" }
            else { reason = nil }
            let siteRoles = CanonicalSiteChrome.roles.filter { CanonicalSiteChrome.usesSite($0, page: page) }
            return .init(id: page.id, name: page.name, existingRoles: Set(sourceRoles(page).keys).union(siteRoles), disabledReason: reason)
        }
    }
    static func subtree(_ roots: [NodeID], page: DocumentPage) throws -> Set<NodeID> {
        let byID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
        var pending = Array(roots.reversed()), visited = Set<NodeID>()
        while let id = pending.popLast() {
            try Task.checkCancellation()
            guard visited.count < maximumSubtreeNodes,
                  visited.insert(id).inserted, let node = byID[id] else { throw PageChromeCopyError.invalidGraph }
            pending.append(contentsOf: node.childIDs.reversed())
        }
        return visited
    }
    /// Include component definition resources without materializing instances or
    /// changing their override identities. Existing dependency rules still own it.
    static func dependencyNodes(request: PageChromeCopyRequest, document: CanonicalDocument) throws -> [DocumentNode] {
        guard let page = document.pages.first(where: { $0.id == request.sourcePageID }) else { throw PageChromeCopyError.stale }
        let roots = roles.filter(request.roles.contains).compactMap { request.sourceRoles[$0] }
        let ids = try subtree(roots, page: page)
        var result = page.nodes.filter { ids.contains($0.id) }
        var visited = Set<PageID>(), pending = result.compactMap(CanonicalComponentReference.definitionID)
        while let id = pending.popLast() {
            try Task.checkCancellation()
            guard visited.insert(id).inserted else { continue }
            guard visited.count <= maximumDefinitions,
                  let definition = document.componentDefinitions.first(where: { $0.id == id }) else { throw PageChromeCopyError.dependency }
            result += definition.nodes
            pending += definition.nodes.compactMap(CanonicalComponentReference.definitionID)
        }
        for node in result where node.kind == .component {
            guard try !CanonicalComponentOverrides.requiresRecovery(instance: node, document: document) else { throw PageChromeCopyError.dependency }
        }
        guard result.count <= ResolvedGraphPolicy.maximumNodes else { throw PageChromeCopyError.capacity }
        return result
    }
    func prepare(_ request: PageChromeCopyRequest, document: CanonicalDocument,
                 availableImageIDs: Set<AssetID> = [], cancelled: Bool = false) throws -> PreparedPageChromeCopy {
        guard !cancelled else { throw PageChromeCopyError.cancelled }
        guard request.documentID == document.id, request.revision == document.revision, document.revision < UInt64.max - 1,
              let source = document.pages.first(where: { $0.id == request.sourcePageID }),
              request.sourceRoles == Self.sourceRoles(source) else { throw PageChromeCopyError.stale }
        guard source.role.isWebsiteRoute && source.role != .notFound else { throw PageChromeCopyError.unavailable }
        guard !request.roles.isEmpty, request.roles.isSubset(of: Set(Self.roles)),
              request.roles.allSatisfy({ request.sourceRoles[$0] != nil }) else { throw PageChromeCopyError.missingSource }
        guard !request.targetPageIDs.isEmpty else { throw PageChromeCopyError.noTargets }
        guard request.targetPageIDs.count <= Self.maximumTargets,
              Set(request.targetPageIDs).count == request.targetPageIDs.count else { throw PageChromeCopyError.capacity }
        let dependencies = try Self.dependencyNodes(request: request, document: document)
        let styles = try CanonicalReusableStyleIndex(document: document)
        for node in dependencies {
            for asset in CanonicalGraphReferences.assets(node) where !availableImageIDs.contains(asset) { throw PageChromeCopyError.dependency }
            for token in CanonicalGraphReferences.tokens(node) where !document.colorTokens.contains(where: { $0.id == token }) { throw PageChromeCopyError.dependency }
            for style in try CanonicalReusableStyleIndex.strictlyDecodedAppliedIDs(node) where styles.byID[style] == nil { throw PageChromeCopyError.dependency }
            if ["page", "section"].contains(node.insertionStringProperty(CanonicalLinkTarget.namespace + "kind") ?? "") {
                guard let raw = node.insertionStringProperty(CanonicalLinkTarget.namespace + "pageID"),
                      document.websitePages.contains(where: { $0.id.description == raw }) else { throw PageChromeCopyError.dependency }
            }
            if node.insertionStringProperty(CanonicalLinkTarget.namespace + "kind") == "section",
               let pageRaw = node.insertionStringProperty(CanonicalLinkTarget.namespace + "pageID"),
               let nodeRaw = node.insertionStringProperty(CanonicalLinkTarget.namespace + "nodeID") {
                guard document.pages.contains(where: { page in page.id.description == pageRaw && page.nodes.contains { $0.id.description == nodeRaw && $0.kind == .section } }) else { throw PageChromeCopyError.dependency }
            }
        }
        let rows = Dictionary(uniqueKeysWithValues: Self.targets(document: document, sourcePageID: source.id).map { ($0.id, $0) })
        var commands: [DocumentCommand] = [], copied: [PageID] = [], copiedIDs: [PageID: [NodeID]] = [:], skipped: [PageChromeCopySkip] = []
        var nodeCount = document.pages.reduce(0) { $0 + $1.nodes.count }
        for targetID in request.targetPageIDs {
            try Task.checkCancellation()
            guard let target = document.pages.first(where: { $0.id == targetID }) else { throw PageChromeCopyError.stale }
            let row = rows[targetID]
            let missing = Self.roles.filter { request.roles.contains($0) && row?.disabledReason == nil && targetID != source.id && row?.existingRoles.contains($0) == false }
            for role in Self.roles where request.roles.contains(role) && !missing.contains(role) {
                skipped.append(.init(pageID: targetID, role: role, reason: targetID == source.id ? "Source page stays unchanged" : row?.disabledReason ?? "Existing chrome kept; add-missing does not replace it"))
            }
            guard !missing.isEmpty, let rootID = target.rootNodeIDs.first,
                  let root = target.nodes.first(where: { $0.id == rootID }) else { continue }
            let roots = missing.compactMap { request.sourceRoles[$0] }
            let closure = try Self.subtree(roots, page: source)
            nodeCount += closure.count
            guard nodeCount <= InsertionPolicy.maximumNodeCount else { throw PageChromeCopyError.capacity }
            let clone = try CanonicalPageGraphClone.prepare(page: source, included: closure,
                destinationPageID: target.id, destinationParent: rootID, preservePageLinks: true)
            let byID = Dictionary(uniqueKeysWithValues: clone.nodes.map { ($0.id, $0) })
            var rootCount = root.childIDs.count
            for role in missing {
                guard let old = request.sourceRoles[role], let clonedRoot = clone.nodeIDs[old] else { throw PageChromeCopyError.invalidGraph }
                var pending: [(NodeID, Int)] = [(clonedRoot, role == .header ? 0 : rootCount)]
                rootCount += 1
                while let (id, index) = pending.popLast() {
                    guard var node = byID[id] else { throw PageChromeCopyError.invalidGraph }
                    pending.append(contentsOf: node.childIDs.enumerated().reversed().map { ($0.element, $0.offset) })
                    node.childIDs = []
                    commands.append(.insertNode(.init(pageID: target.id, node: node, index: index)))
                }
                copiedIDs[target.id, default: []].append(clonedRoot)
            }
            copied.append(target.id)
        }
        guard !commands.isEmpty else { throw PageChromeCopyError.noChanges }
        let batch = DocumentCommand.batch(commands)
        guard CommandRegistry().availability(for: batch, in: document).isEnabled else { throw PageChromeCopyError.invalidGraph }
        return .init(command: batch, copiedPageIDs: copied, copiedRoleIDs: copiedIDs,
            copiedRoleCount: copiedIDs.values.reduce(0) { $0 + $1.count }, skipped: skipped)
    }
}

struct PageCommandRegistry {
    func prepare(_ edit: PageEdit, identity: PageEditIdentity, in document: CanonicalDocument,
                 isAvailable: Bool, cancelled: Bool = false) throws -> PreparedPageEdit {
        guard !cancelled else { throw PageAuthoringError.cancelled }
        guard isAvailable else { throw PageAuthoringError.unavailable }
        guard identity.documentID == document.id, identity.revision == document.revision,
              document.revision < UInt64.max,
              let index = document.pageIndex(for: identity.pageID) else { throw PageAuthoringError.stale }
        let page = document.pages[index]
        func validatedRoute(_ draft: String) throws -> PageRoute {
            let route = try StaticPagePolicy.route(draft)
            guard !document.pages.contains(where: { $0.id != page.id && $0.route.rawValue.lowercased() == route.rawValue }) else {
                throw PageAuthoringError.collision
            }
            return route
        }
        switch edit {
        case .create(let name, let rawRoute, let chrome):
            let route = try StaticPagePolicy.route(rawRoute)
            guard !document.pages.contains(where: { $0.route.rawValue.lowercased() == route.rawValue }) else {
                throw PageAuthoringError.collision
            }
            var created = DocumentPage.minimum(name: try StaticPagePolicy.name(name), route: route.rawValue,
                                               role: .standard, provenance: .authored)
            // ADR-0165 (OD-165 D3): a new page uses the site header and footer
            // when the site has them; otherwise it stays blank, as before.
            // "None" (R3-F05) starts the page without them.
            for role in CanonicalSiteChrome.roles where chrome == .site && CanonicalSiteChrome.siteRoot(role, in: document) != nil {
                if let property = CanonicalSiteChrome.siteModeProperty(role) { created.nodes[0].properties.append(property) }
            }
            return .init(command: .insertPage(.init(page: created, index: document.pages.count)), selectedPageID: created.id)
        case .rename(let draft):
            let name = try StaticPagePolicy.name(draft)
            guard name != page.name else { throw PageAuthoringError.unchanged }
            return .init(command: .renamePage(.init(pageID: page.id, name: name)), selectedPageID: page.id)
        case .route(let draft):
            guard page.role == .standard else { throw PageAuthoringError.protectedPage }
            let route = try validatedRoute(draft)
            guard route != page.route else { throw PageAuthoringError.unchanged }
            return .init(command: .setPageRoute(.init(pageID: page.id, route: route)), selectedPageID: page.id)
        case .move(let destination):
            guard document.pages.indices.contains(destination) else { throw PageAuthoringError.stale }
            guard destination != index else { throw PageAuthoringError.unchanged }
            return .init(command: .movePage(.init(pageID: page.id, index: destination)), selectedPageID: page.id)
        case .delete:
            guard page.role == .standard else { throw PageAuthoringError.protectedPage }
            // Guides are page-owned canonical data; remove them in the same
            // transaction so inverse insertion restores their exact ordering.
            let guides = document.guides.filter { $0.pageID == page.id }
            let commands = guides.map { DocumentCommand.removeGuide(.init(guideID: $0.id)) }
                + [.removePage(.init(pageID: page.id))]
            let destination = document.pages.first { $0.id != page.id && $0.role != .siteChrome }?.id
            guard let destination else { throw PageAuthoringError.protectedPage }
            return .init(command: .batch(commands), selectedPageID: destination)
        case .duplicate, .duplicateNamed:
            guard page.role != .siteChrome else { throw PageAuthoringError.protectedPage }
            let copyName: String
            let copyRoute: String
            if case .duplicateNamed(let name, let route) = edit {
                copyName = try StaticPagePolicy.name(name)
                copyRoute = try StaticPagePolicy.route(route).rawValue
                guard !document.pages.contains(where: { $0.route.rawValue.lowercased() == copyRoute }) else {
                    throw PageAuthoringError.collision
                }
            } else {
                copyName = try StaticPagePolicy.duplicateName(page.name)
                copyRoute = StaticPagePolicy.uniqueRoute(stem: "/page-copy", in: document)
            }
            let newID = PageID()
            let cloned = try CanonicalPageGraphClone.prepare(page: page, destinationPageID: newID)
            let ids = cloned.nodeIDs, nodes = cloned.nodes
            let copy = DocumentPage(id: newID, name: copyName,
                route: .init(rawValue: copyRoute),
                role: .standard, provenance: .authored,
                rootNodeIDs: page.rootNodeIDs.map { ids[$0]! }, nodes: nodes)
            let guides = document.guides.filter { $0.pageID == page.id }.enumerated().map { offset, guide in
                DocumentCommand.insertGuide(.init(guide: .init(pageID: newID, axis: guide.axis,
                    position: guide.position, provenance: guide.provenance), index: document.guides.count + offset))
            }
            var commands = [DocumentCommand.insertPage(.init(page: copy, index: index + 1))] + guides
            // Page settings belong to the document, not DocumentPage. Keep
            // their authored intent atomic with the independent content copy.
            if var metadata = document.websiteMetadata,
               let original = metadata.pages.first(where: { $0.pageID == page.id }) {
                // SF-1107-005 (ADR-0145): the copy keeps the page's custom code too.
                metadata.pages.append(.init(pageID: newID, title: original.title,
                    description: original.description, allowsIndexing: original.allowsIndexing,
                    customCode: original.customCode))
                metadata.pages.sort { $0.pageID.description < $1.pageID.description }
                commands.append(.setWebsiteMetadata(.init(documentID: document.id, metadata: metadata)))
            }
            return .init(command: .batch(commands), selectedPageID: newID)
        }
    }

    func inboundLinkCount(to pageID: PageID, in document: CanonicalDocument) -> Int {
        document.pages.filter { $0.id != pageID }.flatMap(\.nodes).reduce(0) { count, node in
            let direct = node.insertionStringProperty(CanonicalLinkTarget.namespace + "pageID") == pageID.description ? 1 : 0
            let overrides = CanonicalComponentAction.overrides(on: node).values.filter {
                switch $0 {
                case .page(let id), .section(let id, _): return id == pageID
                case .none, .external: return false
                }
            }.count
            return count + direct + overrides
        }
    }
}

/// Lane C4 (owner decision 2026-12-01 3:14 PM EST): typed layer commands for
/// the layer context menu and the Inspector name field. Every prepared edit is
/// one `DocumentCommand`, so one `DocumentSession.execute` is one history entry.
/// Lock reuses the existing `locked` node property (set to true; Unlock removes
/// it); Rename writes `DocumentNode.name` through `DocumentCommand.renameNode`.
/// A page that uses the site header or footer edits it in place (ADR-0165 D4):
/// the prepared command then addresses the site chrome graph.
enum LayerEdit: Equatable, Sendable {
    case rename(NodeID, name: String)
    case setLocked([NodeID], locked: Bool)
}

enum LayerEditError: Error, Equatable, LocalizedError {
    case cancelled
    case missingPage
    case missingNode
    case noTargets
    case invalidName
    case unchangedName
    case unchangedLock(locked: Bool)
    case navigationLink
    case pageStructure
    case componentInstance
    case siteChromeGraphRoot
    case siteChromeElsewhere
    case mixedGraphs
    case rejected(String)

    var errorDescription: String? {
        switch self {
        case .cancelled: "The layer edit was cancelled. Nothing changed."
        case .missingPage: "The page is no longer available. Nothing changed."
        case .missingNode: "The layer no longer exists on this page. Nothing changed."
        case .noTargets: "Choose a layer first. Nothing changed."
        case .invalidName: "Enter a layer name of 1–256 UTF-8 bytes without control characters. Nothing changed."
        case .unchangedName: "The layer already has that name. Nothing changed."
        case .unchangedLock(let locked):
            locked ? "The layer is already locked. Nothing changed." : "The layer is already unlocked. Nothing changed."
        case .navigationLink:
            "This navigation link is managed by its Header or Footer. Edit links in the Header or Footer settings. Nothing changed."
        case .pageStructure: "The page structure can't be renamed or locked. Nothing changed."
        case .componentInstance: "A component instance uses its component's name. Rename the component instead. Nothing changed."
        case .siteChromeGraphRoot: "The site header and footer container can't be renamed or locked. Nothing changed."
        case .siteChromeElsewhere:
            "This object belongs to the shared site header or footer, which this page doesn't use. Edit it on a page that uses it. Nothing changed."
        case .mixedGraphs: "Lock or unlock objects of one page, or of the shared site header and footer, at a time. Nothing changed."
        case .rejected(let reason): reason.hasSuffix("Nothing changed.") ? reason : reason + " Nothing changed."
        }
    }
}

struct PreparedLayerEdit: Equatable {
    let command: DocumentCommand
    /// The page the command addresses: the requested page, or the site chrome
    /// graph when the object is shared site header/footer content.
    let pageID: PageID
    let title: String
    let announcement: String
    let nodeIDs: [NodeID]
}

struct LayerCommandRegistry {
    static let lockedKey = "locked"

    /// Builds the command and checks it against the kernel (one transaction).
    func prepare(_ edit: LayerEdit, pageID: PageID, in document: CanonicalDocument,
                 cancelled: Bool = false) throws -> PreparedLayerEdit {
        guard !cancelled else { throw LayerEditError.cancelled }
        let prepared = try Self.plan(edit, pageID: pageID, in: document)
        let availability = CommandRegistry().availability(for: prepared.command, in: document)
        if let reason = availability.disabledReason { throw LayerEditError.rejected(reason) }
        return prepared
    }

    /// Cheap refusal text for menus and fields (no document validation); nil
    /// when Rename can be offered for the object.
    static func renameRefusal(nodeID: NodeID, pageID: PageID, in document: CanonicalDocument) -> String? {
        do {
            let (page, node) = try target(nodeID, pageID: pageID, in: document)
            return renameRefusalError(node, on: page)?.errorDescription
        } catch {
            return (error as? LayerEditError)?.errorDescription ?? LayerEditError.missingNode.errorDescription
        }
    }

    /// Cheap refusal text for the Lock/Unlock menu item; nil when it can be offered.
    static func lockRefusal(nodeIDs: [NodeID], locked: Bool, pageID: PageID,
                            in document: CanonicalDocument) -> String? {
        do {
            _ = try plan(.setLocked(nodeIDs, locked: locked), pageID: pageID, in: document)
            return nil
        } catch {
            return (error as? LayerEditError)?.errorDescription ?? LayerEditError.missingNode.errorDescription
        }
    }

    /// The command without the kernel availability check (cheap; menus and tests).
    static func plan(_ edit: LayerEdit, pageID: PageID,
                     in document: CanonicalDocument) throws -> PreparedLayerEdit {
        switch edit {
        case .rename(let nodeID, name: let draft):
            let (page, node) = try target(nodeID, pageID: pageID, in: document)
            if let refusal = renameRefusalError(node, on: page) { throw refusal }
            let name: String
            do { name = try StaticPagePolicy.name(draft) } catch { throw LayerEditError.invalidName }
            guard name != node.name else { throw LayerEditError.unchangedName }
            let command = DocumentCommand.renameNode(RenameNodeCommand(pageID: page.id, nodeID: node.id, name: name))
            return PreparedLayerEdit(command: command, pageID: page.id, title: "Rename Layer",
                                     announcement: "Renamed \(node.name) to \(name)\(sharedSuffix(page, in: document)).",
                                     nodeIDs: [node.id])
        case .setLocked(let requested, locked: let locked):
            var seen = Set<NodeID>()
            let nodeIDs = requested.filter { seen.insert($0).inserted }
            guard !nodeIDs.isEmpty else { throw LayerEditError.noTargets }
            var commands: [DocumentCommand] = []
            var changed: [DocumentNode] = []
            var targetPage: DocumentPage?
            for nodeID in nodeIDs {
                let (page, node) = try target(nodeID, pageID: pageID, in: document)
                if let previous = targetPage, previous.id != page.id { throw LayerEditError.mixedGraphs }
                targetPage = page
                // Unlock stays available everywhere so a locked object can always be recovered.
                if locked, let refusal = commonRefusal(node, on: page) { throw refusal }
                let stored = node.properties.filter { $0.key.rawValue == lockedKey }
                if locked {
                    guard !node.selectionBooleanProperty(lockedKey) else { continue }
                    let property = NodeProperty(id: stored.first?.id ?? PropertyID(), key: PropertyKey(rawValue: lockedKey),
                                                value: .boolean(true), origin: .authored)
                    commands.append(.setProperty(SetPropertyCommand(pageID: page.id, nodeID: node.id, property: property)))
                } else {
                    guard node.selectionBooleanProperty(lockedKey) else { continue }
                    for property in stored {
                        commands.append(.removeProperty(RemovePropertyCommand(pageID: page.id, nodeID: node.id,
                                                                              propertyID: property.id)))
                    }
                }
                changed.append(node)
            }
            guard let page = targetPage, !commands.isEmpty else { throw LayerEditError.unchangedLock(locked: locked) }
            let command = commands.count == 1 ? commands[0] : DocumentCommand.batch(commands)
            let noun = changed.count == 1 ? changed[0].name : "\(changed.count) layers"
            let title = (locked ? "Lock " : "Unlock ") + (changed.count == 1 ? "Layer" : "Layers")
            return PreparedLayerEdit(command: command, pageID: page.id, title: title,
                                     announcement: "\(locked ? "Locked" : "Unlocked") \(noun)\(sharedSuffix(page, in: document)).",
                                     nodeIDs: changed.map(\.id))
        }
    }

    private static func target(_ nodeID: NodeID, pageID: PageID,
                               in document: CanonicalDocument) throws -> (DocumentPage, DocumentNode) {
        guard let page = document.pages.first(where: { $0.id == pageID }) else { throw LayerEditError.missingPage }
        if let node = page.nodes.first(where: { $0.id == nodeID }) { return (page, node) }
        guard let graph = CanonicalSiteChrome.graph(in: document), graph.id != page.id,
              let node = graph.nodes.first(where: { $0.id == nodeID }) else { throw LayerEditError.missingNode }
        // Review R3-F10: the graph root belongs to no role; name it instead of "elsewhere".
        if graph.rootNodeIDs.contains(nodeID) { throw LayerEditError.siteChromeGraphRoot }
        let role = CanonicalSiteChrome.roles.first { candidate in
            guard let root = CanonicalSiteChrome.siteRoot(candidate, in: document) else { return false }
            return CanonicalSiteChrome.subtreeIDs(root.id, in: graph).contains(nodeID)
        }
        guard let role, CanonicalSiteChrome.usesSite(role, page: page) else { throw LayerEditError.siteChromeElsewhere }
        return (graph, node)
    }

    private static func commonRefusal(_ node: DocumentNode, on page: DocumentPage) -> LayerEditError? {
        if page.role == .siteChrome, page.rootNodeIDs.contains(node.id) { return .siteChromeGraphRoot }
        // Same rule as the Layers "page structure" row (WorkspaceShellModel selection targets).
        if page.rootNodeIDs.contains(node.id), node.insertionGeometry == nil { return .pageStructure }
        if CanonicalPageFlow.isNavigationLink(node) { return .navigationLink }
        return nil
    }

    private static func renameRefusalError(_ node: DocumentNode, on page: DocumentPage) -> LayerEditError? {
        if let refusal = commonRefusal(node, on: page) { return refusal }
        // OD-034: Rename Component keeps every instance's name equal to the component's.
        if CanonicalComponentReference.definitionID(for: node) != nil { return .componentInstance }
        return nil
    }

    private static func sharedSuffix(_ page: DocumentPage, in document: CanonicalDocument) -> String {
        guard page.role == .siteChrome else { return "" }
        let count = Set(CanonicalSiteChrome.usage(document).values.flatMap { $0 }).count
        return " in the shared site header and footer, used on \(count) page\(count == 1 ? "" : "s")"
    }
}

enum CommandName: String, CaseIterable, Codable, Sendable {
    case insertPage = "document.page.insert"
    case removePage = "document.page.remove"
    case renamePage = "document.page.rename"
    case setPageRoute = "document.page.route.set"
    case movePage = "document.page.move"
    case insertNode = "document.node.insert"
    case removeNode = "document.node.remove"
    case moveNode = "document.node.move"
    case renameNode = "document.node.rename"
    case setProperty = "document.property.set"
    case removeProperty = "document.property.remove"
    case insertGuide = "document.guide.insert"
    case setGuidePosition = "document.guide.position.set"
    case removeGuide = "document.guide.remove"
    case insertImageAsset = "document.asset.image.insert"
    case updateImageAsset = "document.asset.image.update"
    case removeImageAsset = "document.asset.image.remove"
    case setColorTokens = "document.colorTokens.set"
    case setWebsiteMetadata = "document.websiteMetadata.set"
    case setProjectPreferences = "document.projectPreferences.set"
    case setCollections = "document.collections.set"
    case setFontAssets = "document.fontAssets.set"
    case setLocalization = "document.localization.set"
    case setMediaAssets = "document.mediaAssets.set"
    case batch = "document.batch"
    case undo = "history.undo"
    case redo = "history.redo"
}

struct CommandDescriptor: Equatable {
    let name: CommandName
    let title: String
    let mutatesDocument: Bool
}

enum CommandAvailability: Equatable {
    case enabled
    case disabled(reason: String)

    var isEnabled: Bool {
        self == .enabled
    }

    var disabledReason: String? {
        guard case .disabled(let reason) = self else { return nil }
        return reason
    }
}

struct InsertPageCommand: Codable, Equatable, Sendable {
    let page: DocumentPage
    let index: Int
}

struct RemovePageCommand: Codable, Equatable, Sendable {
    let pageID: PageID
}

struct RenamePageCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let name: String
}

/// Lane C4: renames one layer (`DocumentNode.name`); the inverse restores the previous name.
struct RenameNodeCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let nodeID: NodeID
    let name: String
}

struct SetPageRouteCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let route: PageRoute
}

/// The destination is the final index, after removal of the source page.
struct MovePageCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let index: Int
}

struct InsertNodeCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let node: DocumentNode
    let index: Int
    // Ownership order and canonical storage order are independent. An inverse
    // must restore both; historical commands omit this optional position.
    var storageIndex: Int? = nil
}

struct RemoveNodeCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let nodeID: NodeID
}

/// Moves an existing node without duplicating its identity or subtree. `index` is
/// interpreted against the destination collection before same-parent removal.
struct MoveNodeCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let nodeID: NodeID
    let destination: NodeParent
    let index: Int
}

struct SetPropertyCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let nodeID: NodeID
    let property: NodeProperty
    let insertionIndex: Int?

    init(
        pageID: PageID,
        nodeID: NodeID,
        property: NodeProperty,
        insertionIndex: Int? = nil
    ) {
        self.pageID = pageID
        self.nodeID = nodeID
        self.property = property
        self.insertionIndex = insertionIndex
    }
}

struct RemovePropertyCommand: Codable, Equatable, Sendable {
    let pageID: PageID
    let nodeID: NodeID
    let propertyID: PropertyID
}

struct InsertGuideCommand: Codable, Equatable, Sendable {
    let guide: AuthoredGuide
    let index: Int
}

struct SetGuidePositionCommand: Codable, Equatable, Sendable {
    let guideID: GuideID
    let position: Double
}

struct RemoveGuideCommand: Codable, Equatable, Sendable {
    let guideID: GuideID
}

struct InsertImageAssetCommand: Codable, Equatable, Sendable {
    let asset: ImageAsset
    let index: Int
}

struct UpdateImageAssetCommand: Codable, Equatable, Sendable {
    let asset: ImageAsset
}

struct RemoveImageAssetCommand: Codable, Equatable, Sendable {
    let assetID: AssetID
}

struct SetColorTokensCommand: Codable, Equatable, Sendable {
    let tokens: [LocalColorToken]
}

struct SetWebsiteMetadataCommand: Codable, Equatable, Sendable {
    let documentID: DocumentID
    let metadata: WebsiteMetadata?
    init(documentID: DocumentID, metadata: WebsiteMetadata?) {
        self.documentID = documentID; self.metadata = metadata
    }
    private enum CodingKeys: String, CodingKey, CaseIterable { case documentID, metadata }
    init(from decoder: Decoder) throws {
        try requireExactKeys(CodingKeys.self, in: decoder)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        documentID = try values.decode(DocumentID.self, forKey: .documentID)
        metadata = try values.decodeIfPresent(WebsiteMetadata.self, forKey: .metadata)
    }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(documentID, forKey: .documentID)
        try values.encode(metadata, forKey: .metadata)
    }
}

/// SF-0206-001/005: replaces the document's project-scoped preferences as one
/// transaction; `nil` means the project follows this Mac and SiteForge defaults.
struct SetProjectPreferencesCommand: Codable, Equatable, Sendable {
    let documentID: DocumentID
    let preferences: ProjectPreferences?
    init(documentID: DocumentID, preferences: ProjectPreferences?) {
        self.documentID = documentID; self.preferences = preferences
    }
    private enum CodingKeys: String, CodingKey, CaseIterable { case documentID, preferences }
    init(from decoder: Decoder) throws {
        try requireExactKeys(CodingKeys.self, in: decoder)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        documentID = try values.decode(DocumentID.self, forKey: .documentID)
        preferences = try values.decodeIfPresent(ProjectPreferences.self, forKey: .preferences)
    }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(documentID, forKey: .documentID)
        try values.encode(preferences, forKey: .preferences)
    }
}

/// OD-035 / SF-1001-005: replaces the document's collections as one
/// transaction; an empty list means the project has no collections.
struct SetCollectionsCommand: Codable, Equatable, Sendable {
    let documentID: DocumentID
    let collections: [ContentCollection]
    init(documentID: DocumentID, collections: [ContentCollection]) {
        self.documentID = documentID; self.collections = collections
    }
    private enum CodingKeys: String, CodingKey, CaseIterable { case documentID, collections }
    init(from decoder: Decoder) throws {
        try requireExactKeys(CodingKeys.self, in: decoder)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        documentID = try values.decode(DocumentID.self, forKey: .documentID)
        collections = try values.decode([ContentCollection].self, forKey: .collections)
    }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(documentID, forKey: .documentID)
        try values.encode(collections, forKey: .collections)
    }
}

/// OD-045 / SF-0805-005: replaces the project's font faces as one
/// transaction; an empty list means the project has no fonts. Resource bytes
/// are installed separately and stay in the project for Undo.
struct SetFontAssetsCommand: Codable, Equatable, Sendable {
    let documentID: DocumentID
    let fontAssets: [FontAsset]
    init(documentID: DocumentID, fontAssets: [FontAsset]) {
        self.documentID = documentID; self.fontAssets = fontAssets
    }
    private enum CodingKeys: String, CodingKey, CaseIterable { case documentID, fontAssets }
    init(from decoder: Decoder) throws {
        try requireExactKeys(CodingKeys.self, in: decoder)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        documentID = try values.decode(DocumentID.self, forKey: .documentID)
        fontAssets = try values.decode([FontAsset].self, forKey: .fontAssets)
    }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(documentID, forKey: .documentID)
        try values.encode(fontAssets, forKey: .fontAssets)
    }
}

/// OD-045 / SF-0803-005: replaces the project's video, audio and captions
/// files as one transaction; an empty list means the project has none.
/// Resource bytes are installed separately and stay in the project for Undo.
struct SetMediaAssetsCommand: Codable, Equatable, Sendable {
    let documentID: DocumentID
    let mediaAssets: [MediaAsset]
    init(documentID: DocumentID, mediaAssets: [MediaAsset]) {
        self.documentID = documentID; self.mediaAssets = mediaAssets
    }
    private enum CodingKeys: String, CodingKey, CaseIterable { case documentID, mediaAssets }
    init(from decoder: Decoder) throws {
        try requireExactKeys(CodingKeys.self, in: decoder)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        documentID = try values.decode(DocumentID.self, forKey: .documentID)
        mediaAssets = try values.decode([MediaAsset].self, forKey: .mediaAssets)
    }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(documentID, forKey: .documentID)
        try values.encode(mediaAssets, forKey: .mediaAssets)
    }
}

/// OD-038 / SF-1007-005: replaces the site's languages as one transaction;
/// `nil` means the site has one unnamed language (localization off).
struct SetLocalizationCommand: Codable, Equatable, Sendable {
    let documentID: DocumentID
    let localization: SiteLocalization?
    init(documentID: DocumentID, localization: SiteLocalization?) {
        self.documentID = documentID; self.localization = localization
    }
    private enum CodingKeys: String, CodingKey, CaseIterable { case documentID, localization }
    init(from decoder: Decoder) throws {
        try requireExactKeys(CodingKeys.self, in: decoder)
        let values = try decoder.container(keyedBy: CodingKeys.self)
        documentID = try values.decode(DocumentID.self, forKey: .documentID)
        localization = try values.decodeIfPresent(SiteLocalization.self, forKey: .localization)
    }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(documentID, forKey: .documentID)
        try values.encode(localization, forKey: .localization)
    }
}

indirect enum DocumentCommand: Codable, Equatable, Sendable {
    case insertPage(InsertPageCommand)
    case removePage(RemovePageCommand)
    case renamePage(RenamePageCommand)
    case setPageRoute(SetPageRouteCommand)
    case movePage(MovePageCommand)
    case insertNode(InsertNodeCommand)
    case removeNode(RemoveNodeCommand)
    case moveNode(MoveNodeCommand)
    case renameNode(RenameNodeCommand)
    case setProperty(SetPropertyCommand)
    case removeProperty(RemovePropertyCommand)
    case insertGuide(InsertGuideCommand)
    case setGuidePosition(SetGuidePositionCommand)
    case removeGuide(RemoveGuideCommand)
    case insertImageAsset(InsertImageAssetCommand)
    case updateImageAsset(UpdateImageAssetCommand)
    case removeImageAsset(RemoveImageAssetCommand)
    case setColorTokens(SetColorTokensCommand)
    case setWebsiteMetadata(SetWebsiteMetadataCommand)
    case setProjectPreferences(SetProjectPreferencesCommand)
    case setCollections(SetCollectionsCommand)
    case setFontAssets(SetFontAssetsCommand)
    case setLocalization(SetLocalizationCommand)
    case setMediaAssets(SetMediaAssetsCommand)
    case batch([DocumentCommand])

    var minimumPersistedHistorySchema: Int {
        switch self {
        case .setWebsiteMetadata: 3
        case .setProjectPreferences: 4
        case .setCollections: 4
        case .setFontAssets: 4
        case .setLocalization: 4
        case .setMediaAssets: 4
        case .batch(let commands): commands.map(\.minimumPersistedHistorySchema).max() ?? 1
        default: 1
        }
    }

    var name: CommandName {
        switch self {
        case .insertPage: .insertPage
        case .removePage: .removePage
        case .renamePage: .renamePage
        case .setPageRoute: .setPageRoute
        case .movePage: .movePage
        case .insertNode: .insertNode
        case .removeNode: .removeNode
        case .moveNode: .moveNode
        case .renameNode: .renameNode
        case .setProperty: .setProperty
        case .removeProperty: .removeProperty
        case .insertGuide: .insertGuide
        case .setGuidePosition: .setGuidePosition
        case .removeGuide: .removeGuide
        case .insertImageAsset: .insertImageAsset
        case .updateImageAsset: .updateImageAsset
        case .removeImageAsset: .removeImageAsset
        case .setColorTokens: .setColorTokens
        case .setWebsiteMetadata: .setWebsiteMetadata
        case .setProjectPreferences: .setProjectPreferences
        case .setCollections: .setCollections
        case .setFontAssets: .setFontAssets
        case .setLocalization: .setLocalization
        case .setMediaAssets: .setMediaAssets
        case .batch: .batch
        }
    }

    var targets: [CommandTarget] {
        return switch self {
        case .insertPage(let command):
            [command.page.id.commandTarget]
        case .removePage(let command):
            [command.pageID.commandTarget]
        case .renamePage(let command):
            [command.pageID.commandTarget]
        case .setPageRoute(let command):
            [command.pageID.commandTarget]
        case .movePage(let command):
            [command.pageID.commandTarget]
        case .insertNode(let command):
            [command.pageID.commandTarget, command.node.id.commandTarget]
        case .removeNode(let command):
            [command.pageID.commandTarget, command.nodeID.commandTarget]
        case .moveNode(let command):
            switch command.destination {
            case .page: [command.pageID.commandTarget, command.nodeID.commandTarget]
            case .node(let parentID): [command.pageID.commandTarget, command.nodeID.commandTarget, parentID.commandTarget]
            }
        case .renameNode(let command):
            [command.pageID.commandTarget, command.nodeID.commandTarget]
        case .setProperty(let command):
            [
                command.pageID.commandTarget,
                command.nodeID.commandTarget,
                command.property.id.commandTarget,
            ]
        case .removeProperty(let command):
            [
                command.pageID.commandTarget,
                command.nodeID.commandTarget,
                command.propertyID.commandTarget,
            ]
        case .insertGuide(let command):
            [command.guide.pageID.commandTarget, command.guide.id.commandTarget]
        case .setGuidePosition(let command):
            [command.guideID.commandTarget]
        case .removeGuide(let command):
            [command.guideID.commandTarget]
        case .insertImageAsset(let command):
            [command.asset.id.commandTarget]
        case .updateImageAsset(let command):
            [command.asset.id.commandTarget]
        case .removeImageAsset(let command):
            [command.assetID.commandTarget]
        case .setColorTokens(let command):
            command.tokens.map { CommandTarget(namespace: "color-token", rawValue: $0.id.rawValue) }
        case .setWebsiteMetadata(let command):
            [command.documentID.commandTarget] + (command.metadata?.pages.map { $0.pageID.commandTarget } ?? [])
        case .setProjectPreferences(let command):
            [command.documentID.commandTarget]
        case .setCollections(let command):
            [command.documentID.commandTarget] + command.collections.map { $0.id.commandTarget }
        case .setFontAssets(let command):
            [command.documentID.commandTarget] + command.fontAssets.map { $0.id.commandTarget }
        case .setLocalization(let command):
            [command.documentID.commandTarget] + (command.localization?.locales.map { $0.id.commandTarget } ?? [])
        case .setMediaAssets(let command):
            [command.documentID.commandTarget] + command.mediaAssets.map { $0.id.commandTarget }
        case .batch(let commands):
            commands.flatMap(\.targets)
        }
    }
}

struct CommandTarget: Codable, Hashable, Sendable {
    let namespace: String
    let rawValue: UUID
}

private extension StableIdentifier {
    var commandTarget: CommandTarget {
        CommandTarget(namespace: Domain.diagnosticNamespace, rawValue: rawValue)
    }
}

struct CommandCancellation: Sendable {
    let isCancelled: @Sendable () -> Bool

    static let never = CommandCancellation(isCancelled: { false })
}

enum CommandExecutionError: Error, Equatable, LocalizedError {
    case disabled(String)
    case cancelled
    case revisionExhausted
    case invalidResult(ModelValidationError)

    var errorDescription: String? {
        switch self {
        case .disabled(let reason): reason
        case .cancelled: "The command was cancelled before it committed."
        case .revisionExhausted: "The document revision cannot accept another transaction. Keep this file unchanged and open a compatible earlier project version."
        case .invalidResult(let error): "The command produced an invalid document: \(error.localizedDescription)"
        }
    }
}

struct CommandMutation: Equatable {
    let inverse: DocumentCommand
}

struct CommandRegistry {
    let descriptors: [CommandName: CommandDescriptor]

    init() {
        let values = [
            CommandDescriptor(name: .insertPage, title: "Insert Page", mutatesDocument: true),
            CommandDescriptor(name: .removePage, title: "Remove Page", mutatesDocument: true),
            CommandDescriptor(name: .renamePage, title: "Rename Page", mutatesDocument: true),
            CommandDescriptor(name: .setPageRoute, title: "Edit Page Route", mutatesDocument: true),
            CommandDescriptor(name: .movePage, title: "Move Page", mutatesDocument: true),
            CommandDescriptor(name: .insertNode, title: "Insert Node", mutatesDocument: true),
            CommandDescriptor(name: .removeNode, title: "Remove Node", mutatesDocument: true),
            CommandDescriptor(name: .moveNode, title: "Move Node", mutatesDocument: true),
            CommandDescriptor(name: .renameNode, title: "Rename Layer", mutatesDocument: true),
            CommandDescriptor(name: .setProperty, title: "Set Property", mutatesDocument: true),
            CommandDescriptor(name: .removeProperty, title: "Remove Property", mutatesDocument: true),
            CommandDescriptor(name: .insertGuide, title: "Add Guide", mutatesDocument: true),
            CommandDescriptor(name: .setGuidePosition, title: "Move Guide", mutatesDocument: true),
            CommandDescriptor(name: .removeGuide, title: "Remove Guide", mutatesDocument: true),
            CommandDescriptor(name: .insertImageAsset, title: "Import Image", mutatesDocument: true),
            CommandDescriptor(name: .updateImageAsset, title: "Edit Image Asset", mutatesDocument: true),
            CommandDescriptor(name: .removeImageAsset, title: "Delete Image Asset", mutatesDocument: true),
            CommandDescriptor(name: .setColorTokens, title: "Edit Color Tokens", mutatesDocument: true),
            CommandDescriptor(name: .setWebsiteMetadata, title: "Edit Website Settings", mutatesDocument: true),
            CommandDescriptor(name: .setProjectPreferences, title: "Edit Project Preferences", mutatesDocument: true),
            CommandDescriptor(name: .setCollections, title: "Edit Collections", mutatesDocument: true),
            CommandDescriptor(name: .setFontAssets, title: "Edit Fonts", mutatesDocument: true),
            CommandDescriptor(name: .setLocalization, title: "Edit Languages", mutatesDocument: true),
            CommandDescriptor(name: .setMediaAssets, title: "Edit Video and Audio", mutatesDocument: true),
            CommandDescriptor(name: .batch, title: "Grouped Edit", mutatesDocument: true),
            CommandDescriptor(name: .undo, title: "Undo", mutatesDocument: true),
            CommandDescriptor(name: .redo, title: "Redo", mutatesDocument: true),
        ]
        descriptors = Dictionary(uniqueKeysWithValues: values.map { ($0.name, $0) })
    }

    func descriptor(for name: CommandName) -> CommandDescriptor {
        // The exhaustive registry is constructed from every CommandName case.
        descriptors[name]!
    }

    func availability(for command: DocumentCommand, in document: CanonicalDocument) -> CommandAvailability {
        switch command {
        case .insertPage(let value):
            guard (0...document.pages.count).contains(value.index) else {
                return .disabled(reason: "The page insertion position is no longer valid.")
            }
            guard !document.pages.contains(where: { $0.id == value.page.id }) else {
                return .disabled(reason: "A page with this stable identifier already exists.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .removePage(let value):
            guard document.pageIndex(for: value.pageID) != nil else {
                return .disabled(reason: "The page no longer exists.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .renamePage(let value):
            guard document.pageIndex(for: value.pageID) != nil else {
                return .disabled(reason: "The page no longer exists.")
            }
            guard !value.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .disabled(reason: "Page names cannot be empty.")
            }
            return .enabled

        case .setPageRoute(let value):
            guard let page = document.pages.first(where: { $0.id == value.pageID }),
                  page.role == .standard else {
                return .disabled(reason: "Home and Not Found routes are protected.")
            }
            // Authoring normalization belongs to PageCommandRegistry. The
            // inverse must also restore valid historical route spellings.
            return validationAvailability(afterApplying: command, to: document)

        case .movePage(let value):
            guard document.pageIndex(for: value.pageID) != nil,
                  document.pages.indices.contains(value.index) else {
                return .disabled(reason: "The page or destination no longer exists.")
            }
            return .enabled

        case .insertNode(let value):
            guard let pageIndex = document.pageIndex(for: value.pageID) else {
                return .disabled(reason: "The owning page no longer exists.")
            }
            let page = document.pages[pageIndex]
            if let storageIndex = value.storageIndex, !(0...page.nodes.count).contains(storageIndex) {
                return .disabled(reason: "The node storage position is no longer valid.")
            }
            guard !document.pages.flatMap(\.nodes).contains(where: { $0.id == value.node.id }) else {
                return .disabled(reason: "A node with this stable identifier already exists.")
            }
            let childCount: Int
            switch value.node.parent {
            case .page(let pageID):
                guard pageID == value.pageID else {
                    return .disabled(reason: "The node must be owned by its target page.")
                }
                childCount = page.rootNodeIDs.count
            case .node(let parentID):
                guard let parent = page.nodes.first(where: { $0.id == parentID }) else {
                    return .disabled(reason: "The parent node no longer exists on this page.")
                }
                childCount = parent.childIDs.count
            }
            guard (0...childCount).contains(value.index) else {
                return .disabled(reason: "The node insertion position is no longer valid.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .removeNode(let value):
            guard let node = document.node(pageID: value.pageID, nodeID: value.nodeID) else {
                return .disabled(reason: "The node no longer exists on this page.")
            }
            guard node.childIDs.isEmpty else {
                return .disabled(reason: "Remove child nodes before removing their parent.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .moveNode(let value):
            guard let pageIndex = document.pageIndex(for: value.pageID),
                  let source = document.node(pageID: value.pageID, nodeID: value.nodeID) else {
                return .disabled(reason: "The moved node no longer exists on this page.")
            }
            let page = document.pages[pageIndex]
            let count: Int
            switch value.destination {
            case .page(let pageID):
                guard pageID == value.pageID else { return .disabled(reason: "A node cannot move across pages.") }
                count = page.rootNodeIDs.count
            case .node(let parentID):
                guard let parent = page.nodes.first(where: { $0.id == parentID }) else {
                    return .disabled(reason: "The destination container no longer exists on this page.")
                }
                guard parent.kind.acceptsAuthoredChildren else { return .disabled(reason: "Only authored containers accept nested nodes.") }
                guard parentID != source.id, !isDescendant(parentID, of: source.id, in: page) else {
                    return .disabled(reason: "A node cannot be moved into itself or its descendant.")
                }
                count = parent.childIDs.count
            }
            guard (0...count).contains(value.index) else { return .disabled(reason: "The destination insertion position is no longer valid.") }
            return validationAvailability(afterApplying: command, to: document)

        case .renameNode(let value):
            guard document.node(pageID: value.pageID, nodeID: value.nodeID) != nil else {
                return .disabled(reason: "The layer no longer exists on this page.")
            }
            guard !value.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .disabled(reason: "Layer names cannot be empty.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .setProperty(let value):
            guard let node = document.node(pageID: value.pageID, nodeID: value.nodeID) else {
                return .disabled(reason: "The property owner no longer exists on this page.")
            }
            if let conflicting = node.properties.first(where: {
                $0.key == value.property.key && $0.id != value.property.id
            }) {
                _ = conflicting
                return .disabled(reason: "This node already owns a different property with that key.")
            }
            guard !value.property.key.rawValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return .disabled(reason: "Property keys cannot be empty.")
            }
            if let insertionIndex = value.insertionIndex,
               !(0...node.properties.count).contains(insertionIndex) {
                return .disabled(reason: "The property insertion position is no longer valid.")
            }
            return .enabled

        case .removeProperty(let value):
            guard let node = document.node(pageID: value.pageID, nodeID: value.nodeID) else {
                return .disabled(reason: "The property owner no longer exists on this page.")
            }
            guard node.properties.contains(where: { $0.id == value.propertyID }) else {
                return .disabled(reason: "The property no longer exists.")
            }
            return .enabled

        case .insertGuide(let value):
            guard document.pages.contains(where: { $0.id == value.guide.pageID }) else {
                return .disabled(reason: "The guide's owning page no longer exists.")
            }
            guard !document.guides.contains(where: { $0.id == value.guide.id }) else {
                return .disabled(reason: "A guide with this stable identifier already exists.")
            }
            guard (0...document.guides.count).contains(value.index) else {
                return .disabled(reason: "The guide insertion position is no longer valid.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .setGuidePosition(let value):
            guard document.guides.contains(where: { $0.id == value.guideID }) else {
                return .disabled(reason: "The guide no longer exists.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .removeGuide(let value):
            guard document.guides.contains(where: { $0.id == value.guideID }) else {
                return .disabled(reason: "The guide no longer exists.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .insertImageAsset(let value):
            guard (0...document.imageAssets.count).contains(value.index) else {
                return .disabled(reason: "The asset insertion position is no longer valid.")
            }
            guard !document.imageAssets.contains(where: { $0.id == value.asset.id }) else {
                return .disabled(reason: "An image asset with this stable identity already exists.")
            }
            guard !document.imageAssets.contains(where: { $0.contentHash == value.asset.contentHash }) else {
                return .disabled(reason: "These image bytes are already imported.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .updateImageAsset(let value):
            guard document.imageAssets.contains(where: { $0.id == value.asset.id }) else {
                return .disabled(reason: "The image asset no longer exists.")
            }
            guard !document.imageAssets.contains(where: {
                $0.id != value.asset.id && $0.contentHash == value.asset.contentHash
            }) else {
                return .disabled(reason: "These image bytes already belong to another asset.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .removeImageAsset(let value):
            guard document.imageAssets.contains(where: { $0.id == value.assetID }) else {
                return .disabled(reason: "The image asset no longer exists.")
            }
            guard document.websiteMetadata?.faviconAssetID != value.assetID else {
                return .disabled(reason: "This image is the site favicon. Choose another favicon or remove it in Website Settings before deleting this asset.")
            }
            guard document.websiteMetadata?.socialImageAssetID != value.assetID else {
                return .disabled(reason: "This image is the site's social image. Choose another one or remove it in Website Settings before deleting this asset.")
            }
            guard !CanonicalCollections.usesAsset(value.assetID, in: document.collections) else {
                return .disabled(reason: "Collection items use this image. Change or clear those image fields in Collections before deleting this asset.")
            }
            // OD-038 (ADR-0081): a translated image keeps its asset in use.
            guard !CanonicalTranslations.usesAsset(value.assetID, in: document) else {
                return .disabled(reason: "A translation uses this image. Change or clear that translated image before deleting this asset.")
            }
            let reference = value.assetID.description
            guard !document.pages.flatMap(\.nodes).contains(where: {
                $0.insertionStringProperty(CanonicalImageStyle.namespace + "assetID") == reference
                    || $0.insertionStringProperty(CanonicalImageFill.assetKey) == reference
            }) else {
                return .disabled(reason: "Detach every Image or image fill using this asset before deleting it.")
            }
            return validationAvailability(afterApplying: command, to: document)

        case .setColorTokens(let value):
            guard value.tokens != document.colorTokens else { return .disabled(reason: "Color tokens are unchanged.") }
            return validationAvailability(afterApplying: command, to: document)

        case .setWebsiteMetadata(let value):
            guard value.documentID == document.id else { return .disabled(reason: "The site settings belong to another document.") }
            guard value.metadata != document.websiteMetadata else { return .disabled(reason: "Site settings are unchanged.") }
            return validationAvailability(afterApplying: command, to: document)

        case .setProjectPreferences(let value):
            guard value.documentID == document.id else { return .disabled(reason: "The project preferences belong to another document.") }
            guard value.preferences != document.projectPreferences else { return .disabled(reason: "Project preferences are unchanged.") }
            return validationAvailability(afterApplying: command, to: document)

        case .setCollections(let value):
            guard value.documentID == document.id else { return .disabled(reason: "The collections belong to another document.") }
            guard value.collections != document.collections else { return .disabled(reason: "Collections are unchanged.") }
            return validationAvailability(afterApplying: command, to: document)

        case .setFontAssets(let value):
            guard value.documentID == document.id else { return .disabled(reason: "The fonts belong to another document.") }
            guard value.fontAssets != document.fontAssets else { return .disabled(reason: "Fonts are unchanged.") }
            return validationAvailability(afterApplying: command, to: document)

        case .setLocalization(let value):
            guard value.documentID == document.id else { return .disabled(reason: "The languages belong to another document.") }
            guard value.localization != document.localization else { return .disabled(reason: "Languages are unchanged.") }
            return validationAvailability(afterApplying: command, to: document)

        case .setMediaAssets(let value):
            guard value.documentID == document.id else { return .disabled(reason: "The video and audio files belong to another document.") }
            guard value.mediaAssets != document.mediaAssets else { return .disabled(reason: "Video and audio files are unchanged.") }
            return validationAvailability(afterApplying: command, to: document)

        case .batch(let commands):
            guard !commands.isEmpty else {
                return .disabled(reason: "A grouped edit must contain at least one command.")
            }
            var draft = document
            do {
                for nestedCommand in commands {
                    _ = try mutate(nestedCommand, document: &draft, cancellation: .never)
                }
                try draft.validate()
            } catch let error as ModelValidationError {
                return .disabled(reason: error.localizedDescription)
            } catch let error as CommandExecutionError {
                return .disabled(reason: error.localizedDescription)
            } catch {
                return .disabled(reason: "The grouped edit could not be validated.")
            }
            return .enabled
        }
    }

    func historyAvailability(for name: CommandName, canUndo: Bool, canRedo: Bool) -> CommandAvailability {
        switch name {
        case .undo:
            canUndo ? .enabled : .disabled(reason: "There are no document changes to undo.")
        case .redo:
            canRedo ? .enabled : .disabled(reason: "There are no document changes to redo.")
        default:
            .disabled(reason: "This is not a history command.")
        }
    }

    func apply(
        _ command: DocumentCommand,
        to document: inout CanonicalDocument,
        cancellation: CommandCancellation = .never
    ) throws -> CommandMutation {
        let availability = availability(for: command, in: document)
        guard availability.isEnabled else {
            throw CommandExecutionError.disabled(
                availability.disabledReason ?? "The command is unavailable."
            )
        }
        return try mutate(command, document: &document, cancellation: cancellation)
    }

    private func validationAvailability(
        afterApplying command: DocumentCommand,
        to document: CanonicalDocument
    ) -> CommandAvailability {
        var draft = document
        do {
            _ = try mutate(command, document: &draft, cancellation: .never)
            try draft.validate()
            try CanonicalComponentText.validateTransition(from: document, to: draft)
            try CanonicalComponentVisibility.validateTransition(from: document, to: draft)
            try CanonicalComponentChoice.validateTransition(from: document, to: draft)
            try CanonicalComponentMedia.validateTransition(from: document, to: draft)
            try CanonicalComponentAction.validateTransition(from: document, to: draft)
            try CanonicalComponentSlot.validateTransition(from: document, to: draft)
            return .enabled
        } catch let error as ModelValidationError {
            return .disabled(reason: error.localizedDescription)
        } catch {
            return .disabled(reason: "The command would produce an invalid document.")
        }
    }

    private func mutate(
        _ command: DocumentCommand,
        document: inout CanonicalDocument,
        cancellation: CommandCancellation
    ) throws -> CommandMutation {
        guard !cancellation.isCancelled() else { throw CommandExecutionError.cancelled }

        switch command {
        case .insertPage(let value):
            document.pages.insert(value.page, at: value.index)
            return CommandMutation(inverse: .removePage(RemovePageCommand(pageID: value.page.id)))

        case .removePage(let value):
            guard let index = document.pageIndex(for: value.pageID) else {
                throw CommandExecutionError.disabled("The page no longer exists.")
            }
            let page = document.pages.remove(at: index)
            let previousMetadata = document.websiteMetadata
            if var metadata = previousMetadata {
                metadata.pages.removeAll { $0.pageID == page.id }
                document.websiteMetadata = metadata.isEmpty ? nil : metadata
            }
            let restorePage = DocumentCommand.insertPage(InsertPageCommand(page: page, index: index))
            if document.websiteMetadata != previousMetadata {
                return CommandMutation(inverse: .batch([restorePage,
                    .setWebsiteMetadata(.init(documentID: document.id, metadata: previousMetadata))]))
            }
            return CommandMutation(inverse: restorePage)

        case .renamePage(let value):
            guard let index = document.pageIndex(for: value.pageID) else {
                throw CommandExecutionError.disabled("The page no longer exists.")
            }
            let previousName = document.pages[index].name
            document.pages[index].name = value.name
            return CommandMutation(
                inverse: .renamePage(RenamePageCommand(pageID: value.pageID, name: previousName))
            )

        case .setPageRoute(let value):
            guard let index = document.pageIndex(for: value.pageID) else {
                throw CommandExecutionError.disabled("The page no longer exists.")
            }
            let previous = document.pages[index].route
            document.pages[index].route = value.route
            return CommandMutation(inverse: .setPageRoute(.init(pageID: value.pageID, route: previous)))

        case .movePage(let value):
            guard let index = document.pageIndex(for: value.pageID) else {
                throw CommandExecutionError.disabled("The page no longer exists.")
            }
            let page = document.pages.remove(at: index)
            document.pages.insert(page, at: value.index)
            return CommandMutation(inverse: .movePage(.init(pageID: value.pageID, index: index)))

        case .insertNode(let value):
            guard let pageIndex = document.pageIndex(for: value.pageID) else {
                throw CommandExecutionError.disabled("The owning page no longer exists.")
            }
            let storageIndex = value.storageIndex ?? document.pages[pageIndex].nodes.count
            guard (0...document.pages[pageIndex].nodes.count).contains(storageIndex) else {
                throw CommandExecutionError.disabled("The node storage position is no longer valid.")
            }
            document.pages[pageIndex].nodes.insert(value.node, at: storageIndex)
            switch value.node.parent {
            case .page:
                document.pages[pageIndex].rootNodeIDs.insert(value.node.id, at: value.index)
            case .node(let parentID):
                guard let parentIndex = document.pages[pageIndex].nodes.firstIndex(where: {
                    $0.id == parentID
                }) else {
                    throw CommandExecutionError.disabled("The parent node no longer exists.")
                }
                document.pages[pageIndex].nodes[parentIndex].childIDs.insert(value.node.id, at: value.index)
            }
            return CommandMutation(
                inverse: .removeNode(RemoveNodeCommand(pageID: value.pageID, nodeID: value.node.id))
            )

        case .removeNode(let value):
            guard let location = document.nodeLocation(pageID: value.pageID, nodeID: value.nodeID) else {
                throw CommandExecutionError.disabled("The node no longer exists.")
            }
            let node = document.pages[location.page].nodes[location.node]
            guard node.childIDs.isEmpty else {
                throw CommandExecutionError.disabled("Remove child nodes before removing their parent.")
            }
            let index: Int
            switch node.parent {
            case .page:
                guard let value = document.pages[location.page].rootNodeIDs.firstIndex(of: node.id) else {
                    throw CommandExecutionError.disabled("The page no longer owns this node.")
                }
                index = value
                document.pages[location.page].rootNodeIDs.remove(at: value)
            case .node(let parentID):
                guard let parentIndex = document.pages[location.page].nodes.firstIndex(where: { $0.id == parentID }),
                      let value = document.pages[location.page].nodes[parentIndex].childIDs.firstIndex(of: node.id) else {
                    throw CommandExecutionError.disabled("The parent no longer owns this node.")
                }
                index = value
                document.pages[location.page].nodes[parentIndex].childIDs.remove(at: value)
            }
            document.pages[location.page].nodes.remove(at: location.node)
            return CommandMutation(
                inverse: .insertNode(InsertNodeCommand(pageID: value.pageID, node: node, index: index, storageIndex: location.node))
            )

        case .moveNode(let value):
            guard let location = document.nodeLocation(pageID: value.pageID, nodeID: value.nodeID) else {
                throw CommandExecutionError.disabled("The moved node no longer exists.")
            }
            let sourceParent = document.pages[location.page].nodes[location.node].parent
            let sourceIndex = try removeNodeReference(value.nodeID, parent: sourceParent, from: &document.pages[location.page])
            var adjustedIndex = value.index
            if sourceParent == value.destination, sourceIndex < adjustedIndex { adjustedIndex -= 1 }
            try insertNodeReference(value.nodeID, parent: value.destination, at: adjustedIndex, into: &document.pages[location.page])
            document.pages[location.page].nodes[location.node].parent = value.destination
            // `MoveNodeCommand.index` is interpreted before removal. When the node
            // moved backwards within one collection, undo must compensate for its
            // current earlier position before restoring the original later index.
            let inverseIndex = sourceParent == value.destination && sourceIndex > value.index
                ? sourceIndex + 1
                : sourceIndex
            return CommandMutation(inverse: .moveNode(MoveNodeCommand(
                pageID: value.pageID, nodeID: value.nodeID, destination: sourceParent, index: inverseIndex
            )))

        case .renameNode(let value):
            guard let location = document.nodeLocation(pageID: value.pageID, nodeID: value.nodeID) else {
                throw CommandExecutionError.disabled("The layer no longer exists.")
            }
            let previousName = document.pages[location.page].nodes[location.node].name
            document.pages[location.page].nodes[location.node].name = value.name
            return CommandMutation(
                inverse: .renameNode(RenameNodeCommand(pageID: value.pageID, nodeID: value.nodeID, name: previousName))
            )

        case .setProperty(let value):
            guard let location = document.nodeLocation(pageID: value.pageID, nodeID: value.nodeID) else {
                throw CommandExecutionError.disabled("The property owner no longer exists.")
            }
            let properties = document.pages[location.page].nodes[location.node].properties
            if let propertyIndex = properties.firstIndex(where: { $0.id == value.property.id }) {
                let previous = properties[propertyIndex]
                document.pages[location.page].nodes[location.node].properties[propertyIndex] = value.property
                return CommandMutation(
                    inverse: .setProperty(
                        SetPropertyCommand(
                            pageID: value.pageID,
                            nodeID: value.nodeID,
                            property: previous
                        )
                    )
                )
            }
            let insertionIndex = value.insertionIndex ?? properties.count
            document.pages[location.page].nodes[location.node].properties.insert(
                value.property,
                at: insertionIndex
            )
            return CommandMutation(
                inverse: .removeProperty(
                    RemovePropertyCommand(
                        pageID: value.pageID,
                        nodeID: value.nodeID,
                        propertyID: value.property.id
                    )
                )
            )

        case .removeProperty(let value):
            guard let location = document.nodeLocation(pageID: value.pageID, nodeID: value.nodeID),
                  let propertyIndex = document.pages[location.page].nodes[location.node].properties.firstIndex(
                    where: { $0.id == value.propertyID }
                  ) else {
                throw CommandExecutionError.disabled("The property no longer exists.")
            }
            let property = document.pages[location.page].nodes[location.node].properties.remove(
                at: propertyIndex
            )
            return CommandMutation(
                inverse: .setProperty(
                    SetPropertyCommand(
                        pageID: value.pageID,
                        nodeID: value.nodeID,
                        property: property,
                        insertionIndex: propertyIndex
                    )
                )
            )

        case .insertGuide(let value):
            document.guides.insert(value.guide, at: value.index)
            return CommandMutation(
                inverse: .removeGuide(RemoveGuideCommand(guideID: value.guide.id))
            )

        case .setGuidePosition(let value):
            guard let index = document.guides.firstIndex(where: { $0.id == value.guideID }) else {
                throw CommandExecutionError.disabled("The guide no longer exists.")
            }
            let previous = document.guides[index].position
            document.guides[index].position = value.position
            return CommandMutation(
                inverse: .setGuidePosition(
                    SetGuidePositionCommand(guideID: value.guideID, position: previous)
                )
            )

        case .removeGuide(let value):
            guard let index = document.guides.firstIndex(where: { $0.id == value.guideID }) else {
                throw CommandExecutionError.disabled("The guide no longer exists.")
            }
            let guide = document.guides.remove(at: index)
            return CommandMutation(
                inverse: .insertGuide(InsertGuideCommand(guide: guide, index: index))
            )

        case .insertImageAsset(let value):
            document.imageAssets.insert(value.asset, at: value.index)
            return CommandMutation(inverse: .removeImageAsset(.init(assetID: value.asset.id)))

        case .updateImageAsset(let value):
            guard let index = document.imageAssets.firstIndex(where: { $0.id == value.asset.id }) else {
                throw CommandExecutionError.disabled("The image asset no longer exists.")
            }
            let previous = document.imageAssets[index]
            document.imageAssets[index] = value.asset
            return CommandMutation(inverse: .updateImageAsset(.init(asset: previous)))

        case .removeImageAsset(let value):
            guard let index = document.imageAssets.firstIndex(where: { $0.id == value.assetID }) else {
                throw CommandExecutionError.disabled("The image asset no longer exists.")
            }
            let asset = document.imageAssets.remove(at: index)
            return CommandMutation(inverse: .insertImageAsset(.init(asset: asset, index: index)))

        case .setColorTokens(let value):
            let previous = document.colorTokens
            document.colorTokens = value.tokens
            return CommandMutation(inverse: .setColorTokens(.init(tokens: previous)))

        case .setWebsiteMetadata(let value):
            guard value.documentID == document.id else { throw CommandExecutionError.disabled("The site settings belong to another document.") }
            let previous = document.websiteMetadata
            document.websiteMetadata = value.metadata
            return CommandMutation(inverse: .setWebsiteMetadata(.init(documentID: document.id, metadata: previous)))

        case .setProjectPreferences(let value):
            guard value.documentID == document.id else { throw CommandExecutionError.disabled("The project preferences belong to another document.") }
            let previous = document.projectPreferences
            document.projectPreferences = value.preferences
            return CommandMutation(inverse: .setProjectPreferences(.init(documentID: document.id, preferences: previous)))

        case .setCollections(let value):
            guard value.documentID == document.id else { throw CommandExecutionError.disabled("The collections belong to another document.") }
            let previous = document.collections
            document.collections = value.collections
            return CommandMutation(inverse: .setCollections(.init(documentID: document.id, collections: previous)))

        case .setFontAssets(let value):
            guard value.documentID == document.id else { throw CommandExecutionError.disabled("The fonts belong to another document.") }
            let previous = document.fontAssets
            document.fontAssets = value.fontAssets
            return CommandMutation(inverse: .setFontAssets(.init(documentID: document.id, fontAssets: previous)))

        case .setLocalization(let value):
            guard value.documentID == document.id else { throw CommandExecutionError.disabled("The languages belong to another document.") }
            let previous = document.localization
            document.localization = value.localization
            return CommandMutation(inverse: .setLocalization(.init(documentID: document.id, localization: previous)))

        case .setMediaAssets(let value):
            guard value.documentID == document.id else { throw CommandExecutionError.disabled("The video and audio files belong to another document.") }
            let previous = document.mediaAssets
            document.mediaAssets = value.mediaAssets
            return CommandMutation(inverse: .setMediaAssets(.init(documentID: document.id, mediaAssets: previous)))

        case .batch(let commands):
            var inverses: [DocumentCommand] = []
            for nestedCommand in commands {
                guard !cancellation.isCancelled() else { throw CommandExecutionError.cancelled }
                let mutation = try mutate(
                    nestedCommand,
                    document: &document,
                    cancellation: cancellation
                )
                inverses.append(mutation.inverse)
            }
            return CommandMutation(inverse: .batch(inverses.reversed()))
        }
    }

    private func isDescendant(_ candidate: NodeID, of ancestor: NodeID, in page: DocumentPage) -> Bool {
        guard let root = page.nodes.first(where: { $0.id == ancestor }) else { return false }
        var pending = root.childIDs
        var visited = Set<NodeID>()
        while let id = pending.popLast() {
            guard visited.insert(id).inserted else { return true }
            if id == candidate { return true }
            pending.append(contentsOf: page.nodes.first(where: { $0.id == id })?.childIDs ?? [])
        }
        return false
    }

    private func removeNodeReference(_ nodeID: NodeID, parent: NodeParent, from page: inout DocumentPage) throws -> Int {
        switch parent {
        case .page:
            guard let index = page.rootNodeIDs.firstIndex(of: nodeID) else { throw CommandExecutionError.disabled("The page no longer owns this node.") }
            page.rootNodeIDs.remove(at: index); return index
        case .node(let parentID):
            guard let parentIndex = page.nodes.firstIndex(where: { $0.id == parentID }),
                  let index = page.nodes[parentIndex].childIDs.firstIndex(of: nodeID) else { throw CommandExecutionError.disabled("The parent no longer owns this node.") }
            page.nodes[parentIndex].childIDs.remove(at: index); return index
        }
    }

    private func insertNodeReference(_ nodeID: NodeID, parent: NodeParent, at index: Int, into page: inout DocumentPage) throws {
        switch parent {
        case .page:
            guard (0...page.rootNodeIDs.count).contains(index) else { throw CommandExecutionError.disabled("The destination insertion position is no longer valid.") }
            page.rootNodeIDs.insert(nodeID, at: index)
        case .node(let parentID):
            guard let parentIndex = page.nodes.firstIndex(where: { $0.id == parentID }),
                  (0...page.nodes[parentIndex].childIDs.count).contains(index) else { throw CommandExecutionError.disabled("The destination insertion position is no longer valid.") }
            page.nodes[parentIndex].childIDs.insert(nodeID, at: index)
        }
    }
}

private extension CanonicalDocument {
    func pageIndex(for pageID: PageID) -> Int? {
        pages.firstIndex(where: { $0.id == pageID })
    }

    func node(pageID: PageID, nodeID: NodeID) -> DocumentNode? {
        guard let pageIndex = pageIndex(for: pageID) else { return nil }
        return pages[pageIndex].nodes.first(where: { $0.id == nodeID })
    }

    func nodeLocation(pageID: PageID, nodeID: NodeID) -> (page: Int, node: Int)? {
        guard let pageIndex = pageIndex(for: pageID),
              let nodeIndex = pages[pageIndex].nodes.firstIndex(where: { $0.id == nodeID }) else {
            return nil
        }
        return (pageIndex, nodeIndex)
    }
}

enum DiagnosticResult: String, Equatable {
    case success
    case failure
    case cancelled
}

enum DiagnosticFailureCategory: String, Equatable, Sendable {
    case validation
    case cancellation
    case modelInvariant
}

struct CommandDiagnosticRecord: Equatable, Sendable {
    let requirementIDs: [String]
    let commandName: CommandName
    let sanitizedIdentifiers: [String]
    let durationMilliseconds: Double
    let result: DiagnosticResult
    let failureCategory: DiagnosticFailureCategory?
}

final class CommandDiagnostics {
    private var buffer: BoundedDiagnosticBuffer<CommandDiagnosticRecord>

    init(capacity: Int = DiagnosticRetentionPolicy.defaultCapacity) {
        buffer = BoundedDiagnosticBuffer(capacity: capacity)
    }

    var records: [CommandDiagnosticRecord] { buffer.snapshot() }
    var droppedRecordCount: UInt64 { buffer.droppedRecordCount }

    func recordPagePreparationFailure(_ edit: PageEdit, pageID: PageID, durationMilliseconds: Double) {
        record(commandName: edit.commandName, targets: [pageID.commandTarget],
               durationMilliseconds: durationMilliseconds, result: .failure, failureCategory: .validation)
    }

    /// `slotOperation` adds SF-0903-008 for slot edits (`ComponentEdit.isSlotEdit`).
    func recordComponentOperation(pageID: PageID, nodeIDs: [NodeID], succeeded: Bool, durationMilliseconds: Double,
                                  slotOperation: Bool = false) {
        buffer.append(CommandDiagnosticRecord(requirementIDs: ["SF-0901-008", "SF-0902-008", "SF-0905-005", "SF-0905-008"]
                + (slotOperation ? ["SF-0903-008"] : []),
            commandName: .batch, sanitizedIdentifiers: ([pageID.commandTarget] + nodeIDs.map(\.commandTarget)).map(sanitize),
            durationMilliseconds: max(0, durationMilliseconds), result: succeeded ? .success : .failure,
            failureCategory: succeeded ? nil : .validation))
    }
    func recordComponentUsageNotesOperation(definitionID: PageID, command: CommandName,
                                           result: DiagnosticResult, durationMilliseconds: Double) {
        buffer.append(CommandDiagnosticRecord(requirementIDs: ["SF-0907-001", "SF-0907-002", "SF-0907-003", "SF-0907-004", "SF-0907-005", "SF-0907-006", "SF-0907-008"],
            commandName: command, sanitizedIdentifiers: [sanitize(definitionID.commandTarget)],
            durationMilliseconds: max(0, durationMilliseconds), result: result,
            failureCategory: result == .success ? nil : (result == .cancelled ? .cancellation : .validation)))
    }

    func recordPageStructureOperation(pageID: PageID, nodeIDs: [NodeID], succeeded: Bool, durationMilliseconds: Double) {
        buffer.append(CommandDiagnosticRecord(requirementIDs: ["SF-0501-008", "SF-0502-005", "SF-0806-008", "SF-0304-005"],
            commandName: .batch, sanitizedIdentifiers: ([pageID.commandTarget] + nodeIDs.map(\.commandTarget)).map(sanitize),
            durationMilliseconds: max(0, durationMilliseconds), result: succeeded ? .success : .failure,
            failureCategory: succeeded ? nil : .validation))
    }

    /// SF-0704-008: Clear Winning Value, by stable identity only (no values).
    func recordValueSourceOperation(pageID: PageID, nodeID: NodeID, succeeded: Bool, durationMilliseconds: Double) {
        buffer.append(CommandDiagnosticRecord(requirementIDs: ["SF-0704-002", "SF-0704-005", "SF-0704-008"],
            commandName: .batch, sanitizedIdentifiers: [pageID.commandTarget, nodeID.commandTarget].map(sanitize),
            durationMilliseconds: max(0, durationMilliseconds), result: succeeded ? .success : .failure,
            failureCategory: succeeded ? nil : .validation))
    }

    /// SF-0807-008: Use Another Asset Instead and Remove Unused Assets, by
    /// stable identity only (no names, file names or bytes).
    func recordAssetDependencyOperation(assetIDs: [AssetID], succeeded: Bool, durationMilliseconds: Double) {
        buffer.append(CommandDiagnosticRecord(requirementIDs: ["SF-0807-002", "SF-0807-004", "SF-0807-005", "SF-0807-008"],
            commandName: .batch, sanitizedIdentifiers: assetIDs.map(\.commandTarget).map(sanitize),
            durationMilliseconds: max(0, durationMilliseconds), result: succeeded ? .success : .failure,
            failureCategory: succeeded ? nil : .validation))
    }

    func recordSizingOperation(pageID: PageID?, nodeIDs: [NodeID], succeeded: Bool, durationMilliseconds: Double) {
        let targets = pageID.map { [$0.commandTarget] } ?? []
        buffer.append(CommandDiagnosticRecord(requirementIDs: ["SF-0505-003", "SF-0505-005", "SF-0601-005", "SF-0604-005"],
            commandName: .batch, sanitizedIdentifiers: (targets + nodeIDs.map(\.commandTarget)).map(sanitize),
            durationMilliseconds: max(0, durationMilliseconds), result: succeeded ? .success : .failure,
            failureCategory: succeeded ? nil : .validation))
    }

    fileprivate func record(
        commandName: CommandName,
        targets: [CommandTarget],
        durationMilliseconds: Double,
        result: DiagnosticResult,
        failureCategory: DiagnosticFailureCategory?
    ) {
        buffer.append(
            CommandDiagnosticRecord(
                requirementIDs: ["SF-0203-008", "SF-0306-008", "SF-1607-008"]
                    + ([CommandName.insertPage, .removePage, .renamePage, .setPageRoute, .movePage].contains(commandName)
                        ? ["SF-0303-008"] : []),
                commandName: commandName,
                sanitizedIdentifiers: targets.map(sanitize),
                durationMilliseconds: max(0, durationMilliseconds),
                result: result,
                failureCategory: failureCategory
            )
        )
    }

    private func sanitize(_ target: CommandTarget) -> String {
        DiagnosticStableIdentifier.sanitize(
            "\(target.namespace):\(target.rawValue)",
            domain: .command,
            kind: target.namespace
        )
    }
}

/// SF-0307-001/002: one row of the named history list, oldest first. Applied
/// rows are the undo side; the newest applied row is the current state.
struct HistoryListItem: Equatable, Identifiable, Sendable {
    let id: TransactionID
    let name: String
    let timestamp: ProjectTimestamp
    let isApplied: Bool
    let isCurrent: Bool
    /// False for the rows that saving drops once there are more than
    /// `PersistedHistoryStore.maximumEntryCount`: the oldest Undo rows first,
    /// then the farthest Redo rows (`PersistedHistoryStore.removingOldest`).
    /// The byte limit can drop more.
    let persistsOnSave: Bool
    let pageIDs: [PageID]
}

/// SF-0306-002: identifies edits that may merge into one undo step, for
/// example repeated keyboard nudges of the same selection. Not persisted.
struct TransactionCoalescingKey: Hashable, Sendable {
    let kind: String
    let identifiers: [String]
}

/// SF-0306-008 / SF-0307-008: one redacted record per merged undo step,
/// in-memory journal trim or history jump. Counts, durations and failure
/// categories only, never names, identifiers or content.
struct TransactionHistoryDiagnosticRecord: Equatable, Sendable {
    enum Operation: String, Equatable, Sendable {
        case coalesce
        case trim
        case jump
    }

    let requirementID: String
    let operation: Operation
    let stepCount: Int
    let durationNanoseconds: UInt64
    let failureCategory: String?
}

struct HistoryEntry: Codable, Equatable, Sendable {
    let id: TransactionID
    let parentRevision: UInt64
    let resultRevision: UInt64
    let commandName: CommandName
    let label: String
    let timestamp: ProjectTimestamp
    let affectedIdentifiers: [CommandTarget]
    let forward: DocumentCommand
    let inverse: DocumentCommand
}

@MainActor
final class DocumentSession: ObservableObject {
    static let requirementIDs: Set<String> = [
        "SF-0203-001", "SF-0203-004", "SF-0203-005", "SF-0203-006", "SF-0203-008",
        "SF-0302-001", "SF-0302-004", "SF-0302-005", "SF-0302-008",
        "SF-0303-001", "SF-0304-001", "SF-0304-004", "SF-0305-001",
        "SF-0306-001", "SF-0306-004", "SF-0306-005", "SF-0306-008",
        "SF-0307-001", "SF-0307-004", "SF-0307-005", "SF-0307-006", "SF-0307-008",
        "SF-1607-008", "SF-1702-001", "SF-1702-004", "SF-1702-008",
        "SF-1902-001", "SF-1902-004", "SF-1902-005", "SF-1902-006", "SF-1902-008",
    ]

    @Published private(set) var document: CanonicalDocument
    @Published private(set) var lastError: CommandExecutionError?
    private var undoStack: [HistoryEntry] = []
    private var redoStack: [HistoryEntry] = []
    private(set) var historyBoundaryRevision: UInt64
    /// SF-0306-002/004: undo steps merged by `executeCoalescing` and entries
    /// dropped by the bounded journal, for diagnostics and tests.
    private(set) var coalescedTransactionCount: UInt64 = 0
    private(set) var droppedTransactionCount: UInt64 = 0
    private var coalescing: (key: TransactionCoalescingKey, at: Date)?
    static let maximumUndoEntries = 1_000
    static let coalescingWindow: TimeInterval = 1.0
    static let maximumCoalescedCommands = 256
    private(set) var transactionDiagnostics = BoundedDiagnosticBuffer<TransactionHistoryDiagnosticRecord>()
    var transactionDiagnosticRecords: [TransactionHistoryDiagnosticRecord] { transactionDiagnostics.snapshot() }

    let registry: CommandRegistry
    let diagnostics: CommandDiagnostics
    /// OD-033: while a component variant is being edited, the workspace
    /// installs the one conversion point that stores edits as that variant's
    /// overrides and refuses structure edits. Only new commands pass through
    /// it; undo and redo replay commands that were already converted.
    var authoringTransform: ((DocumentCommand, CanonicalDocument) throws -> DocumentCommand)?

    /// OD-046 (ADR-0041): checks the result of each new command before it is
    /// committed (copies from shared component libraries are read-only). It
    /// throws `CommandExecutionError`. Undo and redo are not checked.
    var commitGuard: ((CanonicalDocument, CanonicalDocument) throws -> Void)?

    init(
        document: CanonicalDocument = CanonicalDocument(),
        registry: CommandRegistry = CommandRegistry(),
        diagnostics: CommandDiagnostics = CommandDiagnostics()
    ) {
        self.document = document
        self.registry = registry
        self.diagnostics = diagnostics
        historyBoundaryRevision = document.revision
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var nextUndoLabel: String? { undoStack.last.map { labelOverrides[$0.id] ?? $0.label } }
    var nextRedoLabel: String? { redoStack.last.map { labelOverrides[$0.id] ?? $0.label } }
    /// SF-0306-006: what the next Undo or Redo reverts, for accessibility
    /// values. A grouped step keeps its registry title first (UI tests and
    /// persisted history use it) and adds what it groups, for example
    /// "Grouped Edit: Move Node (3 changes)".
    var nextUndoDescription: String? { undoStack.last.map { historyDescription($0) } }
    var nextRedoDescription: String? { redoStack.last.map { historyDescription($0) } }

    private func historyDescription(_ entry: HistoryEntry) -> String {
        if let override = labelOverrides[entry.id] { return override }
        let name = transactionName(for: entry)
        return name == entry.label ? name : "\(entry.label): \(name)"
    }

    /// R2-F7: what a few grouped edits are called in Undo/Redo (e.g. "Import 3
    /// Assets"). Session-only on purpose: `HistoryEntry.label` stays the
    /// registry title persisted history validates, so after reopening the step
    /// is named by its registry title again.
    private var labelOverrides: [TransactionID: String] = [:]

    var undoAvailability: CommandAvailability {
        registry.historyAvailability(for: .undo, canUndo: canUndo, canRedo: canRedo)
    }

    var redoAvailability: CommandAvailability {
        registry.historyAvailability(for: .redo, canUndo: canUndo, canRedo: canRedo)
    }

    /// Establishes a validated lifecycle boundary. Persisted history is intentionally
    /// not imported until SF-FOUNDATION-006 defines its package representation.
    func establishBaseline(_ baseline: CanonicalDocument, boundaryRevision: UInt64? = nil) throws {
        try baseline.validate()
        document = baseline
        undoStack.removeAll()
        redoStack.removeAll()
        labelOverrides.removeAll()
        historyBoundaryRevision = boundaryRevision ?? baseline.revision
        lastError = nil
        coalescing = nil
    }

    /// `label` (R2-F7): an optional Undo/Redo name for this step (session-only,
    /// see `labelOverrides`); the stored entry keeps its registry title.
    @discardableResult
    func execute(
        _ command: DocumentCommand,
        cancellation: CommandCancellation = .never,
        label: String? = nil
    ) throws -> CanonicalDocument {
        coalescing = nil
        let parentRevision = document.revision
        let effective = try authoringTransform?(command, document) ?? command
        let mutation = try commit(effective, diagnosticName: effective.name, cancellation: cancellation,
                                  check: commitGuard)
        let entry = HistoryEntry(
            id: TransactionID(), parentRevision: parentRevision, resultRevision: document.revision,
            commandName: effective.name, label: registry.descriptor(for: effective.name).title,
            timestamp: ProjectTimestamp(date: Date()), affectedIdentifiers: effective.targets,
            forward: effective, inverse: mutation.inverse
        )
        undoStack.append(entry)
        if let label, !label.isEmpty { labelOverrides[entry.id] = label }
        trimUndoJournal()
        redoStack.removeAll()
        // Review R12-F12 / R14-F6: forget Undo names of steps no longer in the journal.
        if !labelOverrides.isEmpty {
            let live = Set(undoStack.map(\.id))
            labelOverrides = labelOverrides.filter { live.contains($0.key) }
        }
        return document
    }

    /// SF-0306-002/003: commits `command` as one transaction, merged into the
    /// previous one when that was committed with the same `key` at most
    /// `coalescingWindow` seconds earlier and nothing came between (undo, redo,
    /// another edit, a save, a new baseline). A merged entry is still exactly one
    /// revision whose forward and inverse are flat batches, so persisted
    /// history validates it, and one Undo returns to the state before the first
    /// merged edit. A failed command commits nothing and ends coalescing.
    @discardableResult
    func executeCoalescing(
        _ command: DocumentCommand,
        key: TransactionCoalescingKey,
        at now: Date = Date()
    ) throws -> CanonicalDocument {
        var mergeTarget: HistoryEntry?
        if let previous = undoStack.last, let active = coalescing, active.key == key, redoStack.isEmpty,
           previous.resultRevision == document.revision, previous.parentRevision >= historyBoundaryRevision,
           now >= active.at, now.timeIntervalSince(active.at) <= Self.coalescingWindow {
            mergeTarget = previous
        }
        coalescing = nil
        let start = DispatchTime.now().uptimeNanoseconds
        let parentRevision = document.revision
        let effective = try authoringTransform?(command, document) ?? command
        let mutation = try commit(effective, diagnosticName: effective.name, cancellation: .never,
                                  check: commitGuard)
        let steps = Self.flattenedCommands(effective)
        if let mergeTarget,
           Self.flattenedCommands(mergeTarget.forward).count + steps.count <= Self.maximumCoalescedCommands {
            let forward = DocumentCommand.batch(Self.flattenedCommands(mergeTarget.forward) + steps)
            let inverse = DocumentCommand.batch(
                Self.flattenedCommands(mutation.inverse) + Self.flattenedCommands(mergeTarget.inverse))
            undoStack[undoStack.count - 1] = HistoryEntry(
                id: TransactionID(), parentRevision: parentRevision, resultRevision: document.revision,
                commandName: forward.name, label: registry.descriptor(for: forward.name).title,
                timestamp: ProjectTimestamp(date: now), affectedIdentifiers: forward.targets,
                forward: forward, inverse: inverse
            )
            coalescedTransactionCount += 1
            recordTransactionDiagnostic(.coalesce, steps: Self.flattenedCommands(forward).count, start: start, failure: nil)
        } else {
            undoStack.append(HistoryEntry(
                id: TransactionID(), parentRevision: parentRevision, resultRevision: document.revision,
                commandName: effective.name, label: registry.descriptor(for: effective.name).title,
                timestamp: ProjectTimestamp(date: now), affectedIdentifiers: effective.targets,
                forward: effective, inverse: mutation.inverse
            ))
            trimUndoJournal()
        }
        redoStack.removeAll()
        coalescing = (key, now)
        return document
    }

    /// Ends any coalescing run, so the next edit starts a new undo step. The
    /// lifecycle calls this before it captures history for a save or autosave.
    func endCoalescing() {
        coalescing = nil
    }

    /// SF-0306-003: a non-content name for a history entry. A grouped batch
    /// made of one kind of change is named after that kind and its count;
    /// everything else uses the registry title that persisted history validates.
    func transactionName(for entry: HistoryEntry) -> String {
        let steps = Self.flattenedCommands(entry.forward)
        guard case .batch = entry.forward, let first = steps.first,
              steps.allSatisfy({ $0.name == first.name }) else {
            return entry.label
        }
        let title = registry.descriptor(for: first.name).title
        return steps.count == 1 ? title : "\(title) (\(steps.count) changes)"
    }

    /// SF-0307-002: applied entries oldest first, then the entries Redo would
    /// apply, nearest first.
    func historyList() -> [HistoryListItem] {
        let ordered: [(entry: HistoryEntry, applied: Bool)] = undoStack.map { (entry: $0, applied: true) }
            + redoStack.reversed().map { (entry: $0, applied: false) }
        // Mirrors `PersistedHistoryStore.removingOldest`: the oldest Undo
        // entries go first, then the farthest Redo entries (the list's tail).
        let excess = max(0, ordered.count - PersistedHistoryStore.maximumEntryCount)
        let droppedUndo = min(excess, undoStack.count)
        let keptEnd = ordered.count - (excess - droppedUndo)
        return ordered.enumerated().map { index, row in
            HistoryListItem(
                id: row.entry.id, name: transactionName(for: row.entry), timestamp: row.entry.timestamp,
                isApplied: row.applied, isCurrent: row.applied && index == undoStack.count - 1,
                persistsOnSave: index >= droppedUndo && index < keptEnd, pageIDs: Self.pageIDs(affectedBy: row.entry)
            )
        }
    }

    /// The pages the next Undo or Redo changes, for following them (SF-0307-005).
    var nextUndoPageIDs: [PageID] { undoStack.last.map { Self.pageIDs(affectedBy: $0) } ?? [] }
    var nextRedoPageIDs: [PageID] { redoStack.last.map { Self.pageIDs(affectedBy: $0) } ?? [] }

    static func pageIDs(affectedBy entry: HistoryEntry) -> [PageID] {
        var seen = Set<UUID>()
        return entry.affectedIdentifiers.compactMap { target in
            guard target.namespace == PageIdentifierDomain.diagnosticNamespace,
                  seen.insert(target.rawValue).inserted else { return nil }
            return PageID(target.rawValue)
        }
    }

    /// SF-0307-003: moves to the state right after entry `id` (nil: the oldest
    /// reachable state) one ordinary Undo or Redo at a time, so the history
    /// boundary and every validation still apply. If a step fails, the steps
    /// already taken are reversed and the error is thrown, leaving the content
    /// and both stacks as they were. Returns the number of steps taken.
    @discardableResult
    func jump(toStateAfter id: TransactionID?) throws -> Int {
        let start = DispatchTime.now().uptimeNanoseconds
        let target: Int
        if let id {
            if let index = undoStack.firstIndex(where: { $0.id == id }) {
                target = index + 1
            } else if let index = redoStack.firstIndex(where: { $0.id == id }) {
                target = undoStack.count + (redoStack.count - index)
            } else {
                recordTransactionDiagnostic(.jump, steps: 0, start: start, failure: "not-found")
                throw CommandExecutionError.disabled("This history step is no longer available.")
            }
        } else {
            target = 0
        }
        var undone = 0
        var redone = 0
        do {
            while undoStack.count > target { try undo(); undone += 1 }
            while undoStack.count < target { try redo(); redone += 1 }
        } catch {
            for _ in 0..<undone { try? redo() }
            for _ in 0..<redone { try? undo() }
            recordTransactionDiagnostic(.jump, steps: undone + redone, start: start,
                                        failure: Self.transactionFailureCategory(error))
            throw error
        }
        recordTransactionDiagnostic(.jump, steps: undone + redone, start: start, failure: nil)
        return undone + redone
    }

    private func recordTransactionDiagnostic(_ operation: TransactionHistoryDiagnosticRecord.Operation, steps: Int,
                                             start: UInt64, failure: String?) {
        transactionDiagnostics.append(TransactionHistoryDiagnosticRecord(
            requirementID: operation == .jump ? "SF-0307-008" : "SF-0306-008",
            operation: operation, stepCount: steps,
            durationNanoseconds: DispatchTime.now().uptimeNanoseconds - start, failureCategory: failure))
    }

    private static func transactionFailureCategory(_ error: Error) -> String {
        guard let error = error as? CommandExecutionError else { return "unexpected" }
        switch error {
        case .cancelled: return "cancelled"
        case .disabled: return "unavailable"
        case .revisionExhausted: return "revision-exhausted"
        case .invalidResult: return "invalid-result"
        }
    }

    static func flattenedCommands(_ command: DocumentCommand) -> [DocumentCommand] {
        if case .batch(let commands) = command { return commands.flatMap(flattenedCommands) }
        return [command]
    }

    /// SF-0306-004: the in-memory journal is bounded. The oldest entries are
    /// dropped first and the minimum boundary advances past them (ADR-0003
    /// retention), so Undo can never reach a state without its entry.
    private func trimUndoJournal() {
        let excess = undoStack.count - Self.maximumUndoEntries
        guard excess > 0 else { return }
        let start = DispatchTime.now().uptimeNanoseconds
        if let lastDropped = undoStack.prefix(excess).last {
            historyBoundaryRevision = max(historyBoundaryRevision, lastDropped.resultRevision)
        }
        undoStack.removeFirst(excess)
        droppedTransactionCount += UInt64(excess)
        recordTransactionDiagnostic(.trim, steps: excess, start: start, failure: nil)
    }

    func undo() throws {
        coalescing = nil
        guard let entry = undoStack.last else {
            throw CommandExecutionError.disabled(
                undoAvailability.disabledReason ?? "Undo is unavailable."
            )
        }
        _ = try commit(entry.inverse, diagnosticName: .undo, cancellation: .never)
        undoStack.removeLast()
        redoStack.append(entry)
    }

    func redo() throws {
        coalescing = nil
        guard let entry = redoStack.last else {
            throw CommandExecutionError.disabled(
                redoAvailability.disabledReason ?? "Redo is unavailable."
            )
        }
        _ = try commit(entry.forward, diagnosticName: .redo, cancellation: .never)
        redoStack.removeLast()
        undoStack.append(entry)
    }

    func historySnapshot() -> PersistedHistorySnapshot {
        PersistedHistorySnapshot(
            documentID: document.id,
            documentRevision: document.revision,
            boundaryRevision: historyBoundaryRevision,
            undoEntries: undoStack,
            redoEntries: redoStack
        )
    }

    func installValidatedHistory(_ snapshot: PersistedHistorySnapshot) throws {
        guard snapshot.documentID == document.id,
              snapshot.documentRevision == document.revision,
              snapshot.boundaryRevision <= document.revision else {
            throw PersistedHistoryError.documentMismatch
        }
        undoStack = snapshot.undoEntries
        redoStack = snapshot.redoEntries
        historyBoundaryRevision = snapshot.boundaryRevision
        lastError = nil
        coalescing = nil
        objectWillChange.send()
    }

    private func commit(
        _ command: DocumentCommand,
        diagnosticName: CommandName,
        cancellation: CommandCancellation,
        check: ((CanonicalDocument, CanonicalDocument) throws -> Void)? = nil
    ) throws -> CommandMutation {
        let start = DispatchTime.now().uptimeNanoseconds
        let committedDocument = document
        do {
            guard !cancellation.isCancelled() else { throw CommandExecutionError.cancelled }
            guard committedDocument.revision < UInt64.max - 1 else {
                throw CommandExecutionError.revisionExhausted
            }
            var draft = committedDocument
            let mutation = try registry.apply(command, to: &draft, cancellation: cancellation)
            guard !cancellation.isCancelled() else { throw CommandExecutionError.cancelled }
            let (nextRevision, overflow) = committedDocument.revision.addingReportingOverflow(1)
            guard !overflow, nextRevision < UInt64.max else {
                throw CommandExecutionError.revisionExhausted
            }
            draft.revision = nextRevision
            do {
                try draft.validate()
                try CanonicalComponentText.validateTransition(from: committedDocument, to: draft)
                try CanonicalComponentVisibility.validateTransition(from: committedDocument, to: draft)
                try CanonicalComponentChoice.validateTransition(from: committedDocument, to: draft)
                try CanonicalComponentMedia.validateTransition(from: committedDocument, to: draft)
                try CanonicalComponentAction.validateTransition(from: committedDocument, to: draft)
                try CanonicalComponentSlot.validateTransition(from: committedDocument, to: draft)
            } catch let error as ModelValidationError {
                throw CommandExecutionError.invalidResult(error)
            }
            try check?(committedDocument, draft)
            document = draft
            lastError = nil
            recordDiagnostic(
                name: diagnosticName,
                command: command,
                start: start,
                result: .success,
                failureCategory: nil
            )
            return mutation
        } catch let error as CommandExecutionError {
            document = committedDocument
            lastError = error
            let result: DiagnosticResult = error == .cancelled ? .cancelled : .failure
            let category: DiagnosticFailureCategory
            switch error {
            case .cancelled: category = .cancellation
            case .disabled, .revisionExhausted: category = .validation
            case .invalidResult: category = .modelInvariant
            }
            recordDiagnostic(
                name: diagnosticName,
                command: command,
                start: start,
                result: result,
                failureCategory: category
            )
            throw error
        }
    }

    private func recordDiagnostic(
        name: CommandName,
        command: DocumentCommand,
        start: UInt64,
        result: DiagnosticResult,
        failureCategory: DiagnosticFailureCategory?
    ) {
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        diagnostics.record(
            commandName: name,
            targets: command.targets,
            durationMilliseconds: Double(elapsed) / 1_000_000,
            result: result,
            failureCategory: failureCategory
        )
    }
}
