import Foundation

// MARK: - Shared site header and footer (ADR-0165, OD-165 D1–D12)
//
// Storage (D1, option A′): at most one `DocumentPage` with role `.siteChrome`
// lives in `document.pages`, like component definitions (ADR-0018). Its
// single root frame holds at most one Header and one Footer section built
// from the existing `page.flow.v1` / `page.chrome.v1` / `page.navigation.v1`
// metadata and validated by the same rules; nothing else sits at its root.
// Each website page records "Site" per role as one authored root property,
// `site.chrome.v1.header` / `site.chrome.v1.footer` = "site". Mode:
// the page owns that role → This page only; else the key → Site; else None.
// A page without the key behaves exactly as before (schema 27 documents
// open unchanged; the 27→28 migration step changes nothing, D2).

/// One website page's header or footer choice.
enum PageChromeMode: Equatable, Hashable, Sendable {
    /// The page shows the site's shared Header/Footer.
    case site
    /// The page owns its own Header/Footer section (today's behavior).
    case thisPageOnly(NodeID)
    /// The page has no Header/Footer.
    case none
}

enum CanonicalSiteChrome {
    static let namespace = "site.chrome.v1."
    static let headerKey = namespace + "header"
    static let footerKey = namespace + "footer"
    static let siteValue = "site"
    /// Document schema 28 introduces the role and the namespace (D7: always written).
    static let documentSchema = 28
    static let roles: [PageFlowRole] = [.header, .footer]
    static let graphName = "Site Header & Footer"
    static let pasteIntoGraphRootMessage =
        "The site header and footer hold only a Header and a Footer. Paste into one of them. Nothing was pasted."

    static func key(for role: PageFlowRole) -> String? {
        switch role {
        case .header: headerKey
        case .footer: footerKey
        case .body: nil
        }
    }

    static func ownsProperty(_ property: NodeProperty) -> Bool {
        property.key.rawValue.hasPrefix(namespace)
    }

    /// The authored root property that selects Site for `role`.
    static func siteModeProperty(_ role: PageFlowRole, id: PropertyID = PropertyID()) -> NodeProperty? {
        key(for: role).map { NodeProperty(id: id, key: PropertyKey(rawValue: $0), value: .string(siteValue), origin: .authored) }
    }

    static func roleNoun(_ role: PageFlowRole) -> String {
        switch role {
        case .header: "header"
        case .footer: "footer"
        case .body: "section"
        }
    }

    /// The site chrome graph, if the document has one.
    static func graph(in document: CanonicalDocument) -> DocumentPage? {
        document.pages.first { $0.role == .siteChrome }
    }

    static func root(of page: DocumentPage) -> DocumentNode? {
        guard page.rootNodeIDs.count == 1 else { return nil }
        return page.nodes.first { $0.id == page.rootNodeIDs[0] }
    }

    /// The single direct root child of `page` with `role` (the same rule as
    /// `PageChromeCopyRegistry.sourceRoles`), or nil.
    static func ownNode(_ role: PageFlowRole, in page: DocumentPage) -> NodeID? {
        guard page.rootNodeIDs.count == 1 else { return nil }
        let rootID = page.rootNodeIDs[0]
        let matches = page.nodes.filter { $0.parent == .node(rootID) && CanonicalPageFlow.role($0) == role }
        return matches.count == 1 ? matches[0].id : nil
    }

    /// The shared Header or Footer section, if the site has one.
    static func siteRoot(_ role: PageFlowRole, in document: CanonicalDocument) -> DocumentNode? {
        guard let graph = graph(in: document), let id = ownNode(role, in: graph) else { return nil }
        return graph.nodes.first { $0.id == id }
    }

    /// True when the page root carries the Site key for `role`.
    static func usesSite(_ role: PageFlowRole, page: DocumentPage) -> Bool {
        guard let key = key(for: role), let root = root(of: page) else { return false }
        return root.insertionProperty(key)?.value == .string(siteValue)
    }

    static func mode(_ role: PageFlowRole, page: DocumentPage, document: CanonicalDocument) -> PageChromeMode {
        if let own = ownNode(role, in: page) { return .thisPageOnly(own) }
        if usesSite(role, page: page), siteRoot(role, in: document) != nil { return .site }
        return .none
    }

    /// Website pages that use the shared Header/Footer, in page order ("used on N pages").
    static func usage(_ document: CanonicalDocument) -> [PageFlowRole: [PageID]] {
        var result: [PageFlowRole: [PageID]] = [:]
        guard graph(in: document) != nil else { return result }
        for page in document.pages where page.role.isWebsiteRoute {
            for role in roles where usesSite(role, page: page) && ownNode(role, in: page) == nil {
                result[role, default: []].append(page.id)
            }
        }
        return result
    }

    /// Every node of a subtree, parents before children (bounded; ignores missing children).
    static func subtreeIDs(_ rootID: NodeID, in page: DocumentPage) -> [NodeID] {
        let byID = Dictionary(page.nodes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var result: [NodeID] = [], seen = Set<NodeID>(), pending = [rootID]
        while let id = pending.popLast() {
            guard seen.insert(id).inserted, let node = byID[id] else { continue }
            result.append(id)
            pending.append(contentsOf: node.childIDs.reversed())
        }
        return result
    }

    // MARK: Validation (called from CanonicalDocument.validate)

    static func validate(_ document: CanonicalDocument) throws {
        if let issue = issues(document).first { throw issue.validationError }
    }

    /// Every rule of ADR-0165, as findings Check Website can name.
    static func issues(_ document: CanonicalDocument) -> [SiteChromeIssue] {
        var result: [SiteChromeIssue] = []
        let graphs = document.pages.filter { $0.role == .siteChrome }
        for extra in graphs.dropFirst() { result.append(.init(code: .duplicateGraph, pageID: extra.id, nodeID: nil)) }
        let graph = graphs.first
        if let graph { result += graphIssues(graph) }
        for page in document.pages {
            for node in page.nodes where node.properties.contains(where: ownsProperty) {
                result += modeIssues(node, page: page, graph: graph)
            }
        }
        if let graph { result += referenceIssues(graph, document: document) }
        return result
    }

    private static func graphIssues(_ graph: DocumentPage) -> [SiteChromeIssue] {
        guard graph.route.rawValue.isEmpty, let root = root(of: graph), root.kind == .frame,
              root.parent == .page(graph.id) else {
            return [.init(code: .invalidGraph, pageID: graph.id, nodeID: nil)]
        }
        var result: [SiteChromeIssue] = []
        let byID = Dictionary(graph.nodes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for childID in root.childIDs {
            guard let child = byID[childID], child.kind == .section,
                  let role = CanonicalPageFlow.role(child), role == .header || role == .footer else {
                result.append(.init(code: .invalidGraph, pageID: graph.id, nodeID: childID))
                continue
            }
        }
        for node in graph.nodes {
            if node.properties.contains(where: { $0.key.rawValue.hasPrefix(CanonicalPageState.prefix) }) {
                result.append(.init(code: .pageVariable, pageID: graph.id, nodeID: node.id))
            } else if let events = try? CanonicalEventGraph.resolve(node),
                      events.interactions.contains(where: { $0.actions.contains { $0.kind.usesVariable } }) {
                result.append(.init(code: .pageVariable, pageID: graph.id, nodeID: node.id))
            }
        }
        return result
    }

    private static func modeIssues(_ node: DocumentNode, page: DocumentPage, graph: DocumentPage?) -> [SiteChromeIssue] {
        let owned = node.properties.filter(ownsProperty)
        guard page.role.isWebsiteRoute, let root = root(of: page), root.id == node.id, root.kind == .frame,
              owned.allSatisfy({ ($0.key.rawValue == headerKey || $0.key.rawValue == footerKey)
                  && $0.value == .string(siteValue) && $0.origin == .authored }) else {
            return [.init(code: .invalidMode, pageID: page.id, nodeID: node.id)]
        }
        var result: [SiteChromeIssue] = []
        for role in roles where usesSite(role, page: page) {
            if page.nodes.contains(where: { CanonicalPageFlow.role($0) == role }) {
                result.append(.init(code: .modeWithOwnNode, pageID: page.id, nodeID: node.id))
            } else if graph.flatMap({ ownNode(role, in: $0) }) == nil {
                result.append(.init(code: .modeWithoutSite, pageID: page.id, nodeID: node.id))
            }
        }
        return result
    }

    /// v1 limits: no interaction target crosses between the site chrome graph
    /// and a page, and no link points into the graph (it is not a page, and a
    /// shared section has a different identity on every published page).
    private static func referenceIssues(_ graph: DocumentPage, document: CanonicalDocument) -> [SiteChromeIssue] {
        var result: [SiteChromeIssue] = []
        let graphNodeIDs = Set(graph.nodes.map(\.id))
        var pageNodeIDs: Set<NodeID>?
        for page in document.pages {
            let inGraph = page.id == graph.id
            for node in page.nodes {
                if node.kind.isLinkControl {
                    let pageRaw = node.insertionStringProperty(CanonicalLinkTarget.namespace + "pageID")
                    let nodeRaw = node.insertionStringProperty(CanonicalLinkTarget.namespace + "nodeID")
                    if pageRaw == graph.id.description || nodeRaw.flatMap(NodeID.init(uuidString:)).map({ graphNodeIDs.contains($0) }) == true {
                        result.append(.init(code: .linkIntoGraph, pageID: page.id, nodeID: node.id))
                        continue
                    }
                }
                guard node.insertionProperty(CanonicalEventGraph.interactionsKey) != nil,
                      let events = try? CanonicalEventGraph.resolve(node) else { continue }
                let targets = events.interactions.flatMap(\.actions).compactMap(\.target)
                if inGraph {
                    if pageNodeIDs == nil {
                        pageNodeIDs = Set(document.pages.filter { $0.id != graph.id }.flatMap { $0.nodes.map(\.id) })
                    }
                    if let others = pageNodeIDs, targets.contains(where: { others.contains($0) }) {
                        result.append(.init(code: .crossGraphTarget, pageID: page.id, nodeID: node.id))
                    }
                } else if targets.contains(where: { graphNodeIDs.contains($0) }) {
                    result.append(.init(code: .crossGraphTarget, pageID: page.id, nodeID: node.id))
                }
            }
        }
        return result
    }
}

/// One broken ADR-0165 rule. Validation throws for the first; Check Website
/// lists them all with their explanation and repair.
struct SiteChromeIssue: Equatable, Sendable {
    enum Code: String, CaseIterable, Sendable {
        case duplicateGraph = "site-chrome-duplicate"
        case invalidGraph = "site-chrome-structure"
        case pageVariable = "site-chrome-page-variable"
        case crossGraphTarget = "site-chrome-interaction-target"
        case linkIntoGraph = "site-chrome-link-target"
        case invalidMode = "site-chrome-mode-invalid"
        case modeWithOwnNode = "site-chrome-mode-with-own"
        case modeWithoutSite = "site-chrome-mode-without-site"
    }
    let code: Code
    let pageID: PageID
    let nodeID: NodeID?

    var validationError: ModelValidationError {
        switch code {
        case .duplicateGraph: .duplicatePageRole
        case .pageVariable: .invalidRuntimeState
        case .crossGraphTarget: .invalidInteractionGraphState
        case .invalidGraph, .linkIntoGraph, .invalidMode, .modeWithOwnNode, .modeWithoutSite: .invalidSemanticElementState
        }
    }

    var explanation: String {
        switch code {
        case .duplicateGraph: "The project has more than one site header and footer graph."
        case .invalidGraph: "The site header and footer may hold only one Header and one Footer section."
        case .pageVariable: "The site header or footer uses a page variable. Page variables belong to one page, so shared content cannot use them."
        case .crossGraphTarget: "An interaction targets an object across the site header or footer and a page. Shared content has a different identity on every page."
        case .linkIntoGraph: "A link points into the site header or footer. Shared sections are not link destinations."
        case .invalidMode: "A page's Site header or footer setting is damaged or stored on the wrong object."
        case .modeWithOwnNode: "A page uses the site header or footer and also has its own."
        case .modeWithoutSite: "A page uses a site header or footer that does not exist."
        }
    }

    var repair: String {
        switch code {
        case .duplicateGraph, .invalidGraph, .invalidMode, .modeWithOwnNode, .modeWithoutSite:
            "Undo the last change or restore the last saved version, then choose Site, This page only or None again."
        case .pageVariable:
            "Remove the page variable from the shared content, or choose This page only for the pages that need it."
        case .crossGraphTarget, .linkIntoGraph:
            "Point the interaction or link at an object on the same page, or choose This page only for that page."
        }
    }
}

/// Plain value for the Inspector "Header & Footer" section, the scope banner
/// and Navigator badges (C3b, lane C1/C2 views). Cheap: one pass over pages.
struct SiteChromeSummary: Equatable, Sendable {
    let pageID: PageID
    let header: PageChromeMode
    let footer: PageChromeMode
    let headerUsageCount: Int
    let footerUsageCount: Int
    let hasSiteHeader: Bool
    let hasSiteFooter: Bool
    let websitePageCount: Int

    init(document: CanonicalDocument, page: DocumentPage) {
        let usage = CanonicalSiteChrome.usage(document)
        pageID = page.id
        header = CanonicalSiteChrome.mode(.header, page: page, document: document)
        footer = CanonicalSiteChrome.mode(.footer, page: page, document: document)
        headerUsageCount = usage[.header]?.count ?? 0
        footerUsageCount = usage[.footer]?.count ?? 0
        hasSiteHeader = CanonicalSiteChrome.siteRoot(.header, in: document) != nil
        hasSiteFooter = CanonicalSiteChrome.siteRoot(.footer, in: document) != nil
        websitePageCount = document.websitePages.count
    }

    func mode(_ role: PageFlowRole) -> PageChromeMode { role == .footer ? footer : header }
    func usageCount(_ role: PageFlowRole) -> Int { role == .footer ? footerUsageCount : headerUsageCount }
    func hasSite(_ role: PageFlowRole) -> Bool { role == .footer ? hasSiteFooter : hasSiteHeader }

    /// "Shared site header — used on 7 of 9 pages" / "This page has its own header" / "No header on this page".
    func status(_ role: PageFlowRole) -> String {
        let noun = CanonicalSiteChrome.roleNoun(role)
        switch mode(role) {
        case .site:
            let count = usageCount(role)
            return "Shared site \(noun) — used on \(count) of \(websitePageCount) \(websitePageCount == 1 ? "page" : "pages")"
        case .thisPageOnly: return "This page has its own \(noun)"
        case .none: return "No \(noun) on this page"
        }
    }

    /// VoiceOver value for a Header/Footer row or badge; the label stays the node name.
    func accessibilityValue(_ role: PageFlowRole) -> String {
        let noun = CanonicalSiteChrome.roleNoun(role)
        switch mode(role) {
        case .site:
            let count = usageCount(role)
            return "site \(noun); used on \(count) \(count == 1 ? "page" : "pages")"
        case .thisPageOnly: return "this page only"
        case .none: return "no \(noun)"
        }
    }
}
