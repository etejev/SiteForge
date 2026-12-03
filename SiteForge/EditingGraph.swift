import Foundation

// MARK: - Editing graph routing (ADR-0165, S4 step 7, OD-165 D4)
//
// The canvas shows a page as `SiteChromeProjection.composed` draws it: the
// shared site Header/Footer keep their canonical identities, but they are
// stored once, in the site chrome graph (`PageRole.siteChrome`). An editor
// edit therefore reads geometry from the composed page and mutates the graph
// that OWNS the node. Every command stays page-addressed (`pageID` = owner),
// so undo, redo, history and snapshots are unchanged.
//
// First slice (D4 option C): Inspector property edits route in place; canvas
// drag, resize, insert and reorder inside shared nodes are refused with
// `sharedDirectManipulationMessage` and offer Edit Site Header (isolation,
// where the graph itself is the active page and nothing needs routing).

enum EditingGraphResolver {
    /// The stored graph that owns `nodeID` as the editor shows `activePage`:
    /// the active page itself, or the site chrome graph when the node is part
    /// of a shared Header/Footer that the active page uses. Nil otherwise.
    static func graphID(for nodeID: NodeID, activePage: PageID, document: CanonicalDocument) -> PageID? {
        guard let page = document.pages.first(where: { $0.id == activePage }) else { return nil }
        if page.nodes.contains(where: { $0.id == nodeID }) { return page.id }
        guard let graph = CanonicalSiteChrome.graph(in: document),
              sharedNodeIDs(on: page, in: document).contains(nodeID) else { return nil }
        return graph.id
    }

    /// Graphs other than the active page that edits made on the active page
    /// may mutate: the site chrome graph when the page uses a shared role,
    /// else empty (also while the graph itself is the active page).
    static func editableGraphIDs(activePage: PageID, document: CanonicalDocument) -> Set<PageID> {
        guard let page = document.pages.first(where: { $0.id == activePage }),
              let graph = CanonicalSiteChrome.graph(in: document), graph.id != page.id,
              !sharedNodeIDs(on: page, in: document).isEmpty else { return [] }
        return [graph.id]
    }

    /// Canonical identities of the shared nodes `page` shows (the subtrees
    /// `SiteChromeProjection.composed` splices in), parents before children.
    static func sharedNodeIDs(on page: DocumentPage, in document: CanonicalDocument) -> Set<NodeID> {
        guard page.role.isWebsiteRoute, let graph = CanonicalSiteChrome.graph(in: document) else { return [] }
        var result = Set<NodeID>()
        for role in CanonicalSiteChrome.roles where CanonicalSiteChrome.mode(role, page: page, document: document) == .site {
            guard let source = CanonicalSiteChrome.ownNode(role, in: graph) else { continue }
            result.formUnion(CanonicalSiteChrome.subtreeIDs(source, in: graph))
        }
        return result
    }

    /// The shared role (`.header` / `.footer`) a node on `page` belongs to, or nil.
    static func sharedRole(of nodeID: NodeID, on page: DocumentPage, in document: CanonicalDocument) -> PageFlowRole? {
        guard page.role.isWebsiteRoute, let graph = CanonicalSiteChrome.graph(in: document) else { return nil }
        for role in CanonicalSiteChrome.roles where CanonicalSiteChrome.mode(role, page: page, document: document) == .site {
            guard let source = CanonicalSiteChrome.ownNode(role, in: graph) else { continue }
            if CanonicalSiteChrome.subtreeIDs(source, in: graph).contains(nodeID) { return role }
        }
        return nil
    }

    /// The page a registry reads and mutates for `nodeIDs` requested on
    /// `requested`: the requested page when it holds every node; the owning
    /// editable graph when every node is a shared node the active page shows;
    /// otherwise the requested page (lookups then fail closed as before, so a
    /// selection mixing shared and page objects changes nothing).
    static func editingPage(for nodeIDs: [NodeID], requested: PageID, in document: CanonicalDocument,
                            context: TransformValidationContext) -> DocumentPage? {
        guard let requestedPage = document.pages.first(where: { $0.id == requested }) else { return nil }
        guard !nodeIDs.isEmpty, requested == context.activePageID, !context.editableGraphIDs.isEmpty else {
            return requestedPage
        }
        let own = Set(requestedPage.nodes.map(\.id))
        guard !nodeIDs.allSatisfy({ own.contains($0) }) else { return requestedPage }
        let shared = sharedNodeIDs(on: requestedPage, in: document)
        guard nodeIDs.allSatisfy({ shared.contains($0) }),
              let graph = CanonicalSiteChrome.graph(in: document),
              context.editableGraphIDs.contains(graph.id) else { return requestedPage }
        return graph
    }

    /// Refusal text for canvas drag, resize, insert, reorder and inline text
    /// editing on a shared node while a page is active (D4 first slice).
    static func sharedDirectManipulationMessage(_ role: PageFlowRole, usedOn count: Int) -> String {
        let noun = CanonicalSiteChrome.roleNoun(role)
        return "This is the site \(noun), used on \(count) \(count == 1 ? "page" : "pages"). Choose Edit Site \(noun == "footer" ? "Footer" : "Header") to move, resize or add objects. Nothing changed."
    }

    /// "Site header · used on 7 pages · edits change every page".
    static func bannerText(_ role: PageFlowRole, usedOn count: Int) -> String {
        let noun = CanonicalSiteChrome.roleNoun(role)
        return "Site \(noun) · used on \(count) \(count == 1 ? "page" : "pages") · edits change every page"
    }

    /// ADR-0132 + S4 step 7: Undo/Redo of a site chrome graph change stays on
    /// the current page when it shows that shared content; otherwise it shows
    /// the first page using it. Other page IDs keep their order.
    static func historyFollowPageIDs(_ affected: [PageID], current: PageID?,
                                     document: CanonicalDocument) -> [PageID] {
        guard let graph = CanonicalSiteChrome.graph(in: document), affected.contains(graph.id) else { return affected }
        let usage = CanonicalSiteChrome.usage(document)
        let users = CanonicalSiteChrome.roles.flatMap { usage[$0] ?? [] }
        let replacement: PageID?
        if let current, users.contains(current) { replacement = current } else { replacement = users.first }
        var seen = Set<PageID>()
        return affected.compactMap { $0 == graph.id ? replacement : $0 }.filter { seen.insert($0).inserted }
    }
}

// MARK: - Header & Footer mode choices, sheets and the one-time hint (S4 step 8)

/// The Inspector picker: Site · This page only · None.
enum SiteChromeModeChoice: String, CaseIterable, Identifiable, Sendable {
    case site, thisPageOnly, none

    var id: String { rawValue }

    var title: String {
        switch self {
        case .site: "Site"
        case .thisPageOnly: "This page only"
        case .none: "None"
        }
    }

    init(_ mode: PageChromeMode) {
        switch mode {
        case .site: self = .site
        case .thisPageOnly: self = .thisPageOnly
        case .none: self = .none
        }
    }
}

/// A confirmation or the promote sheet (editor-only state, never stored).
enum SiteChromeSheetKind: Equatable, Sendable {
    /// "Make this the site header…" (D2, D9).
    case promote(PageFlowRole, from: PageID)
    /// This page only → Site (D8).
    case useSite(PageFlowRole, PageID)
    /// This page only → None (removes the page's own copy).
    case removeOwn(PageFlowRole, PageID)
    /// Delete the site header (D11).
    case removeSite(PageFlowRole)

    var role: PageFlowRole {
        switch self {
        case .promote(let role, _), .useSite(let role, _), .removeOwn(let role, _), .removeSite(let role): role
        }
    }
}

struct SiteChromeSheetRequest: Identifiable, Equatable, Sendable {
    let id = UUID()
    let kind: SiteChromeSheetKind
    let documentID: DocumentID
    let revision: UInt64
    /// `.promote` only: computed once when the sheet opens (each row compares two subtrees).
    var promoteCandidates: [SiteChromePromoteCandidate] = []
    /// `.promote` only: the site already has this role (D9 replace warning).
    var siteUsageCount: Int? = nil
}

/// What choosing a picker value does: nothing, one command, a confirmation
/// first, or a refusal with the reason.
enum SiteChromeModeAction: Equatable, Sendable {
    case nothing
    case perform(SiteChromeEdit)
    case confirm(SiteChromeSheetKind)
    case refuse(String)

    static func resolve(from mode: PageChromeMode, to choice: SiteChromeModeChoice, role: PageFlowRole,
                        pageID: PageID, hasSite: Bool) -> SiteChromeModeAction {
        let noun = CanonicalSiteChrome.roleNoun(role)
        switch (SiteChromeModeChoice(mode), choice) {
        case (.site, .site), (.thisPageOnly, .thisPageOnly), (.none, .none):
            return .nothing
        case (.thisPageOnly, .site):
            return .confirm(hasSite ? .useSite(role, pageID) : .promote(role, from: pageID))
        case (.none, .site):
            return hasSite ? .perform(.useSite(role, pageID))
                : .refuse("The site has no shared \(noun) yet. On a page with its own \(noun), choose Make this the site \(noun)…. Nothing changed.")
        case (.site, .thisPageOnly):
            return .perform(.detach(role, pageID))
        case (.none, .thisPageOnly):
            return .refuse("Insert a \(noun == "footer" ? "Footer" : "Header") from the Insert menu to give this page its own \(noun). Nothing changed.")
        case (.site, .none):
            return .perform(.setNone(role, pageID))
        case (.thisPageOnly, .none):
            return .confirm(.removeOwn(role, pageID))
        }
    }
}

/// One row of the promote sheet.
struct SiteChromePromoteCandidate: Identifiable, Equatable, Sendable {
    enum State: Equatable, Sendable {
        /// Its own copy is identical after ID normalization: pre-ticked.
        case same
        /// Its own copy differs: unticked, stays This page only unless ticked.
        case different
        /// No header: unticked ("Pages with no header: use the site header").
        case noOwn
        /// Already uses the site header: follows the replacement (D9), not toggleable.
        case usesSite
    }

    let id: PageID
    let name: String
    let state: State

    var isTickedByDefault: Bool { state == .same || state == .usesSite }
    var isToggleable: Bool { state != .usesSite }

    func label(_ role: PageFlowRole) -> String {
        let noun = CanonicalSiteChrome.roleNoun(role)
        switch state {
        case .same: return "same as this one"
        case .different: return "different — stays This page only"
        case .noOwn: return "no \(noun) — can use the site \(noun)"
        case .usesSite: return "uses the site \(noun) — shows this one"
        }
    }
}

enum SiteChromePromotePlan {
    /// Every website page except the source, in page order.
    static func candidates(_ role: PageFlowRole, source: PageID, document: CanonicalDocument) -> [SiteChromePromoteCandidate] {
        guard let sourcePage = document.pages.first(where: { $0.id == source }),
              let sourceNode = CanonicalSiteChrome.ownNode(role, in: sourcePage) else { return [] }
        return document.websitePages.filter { $0.id != source }.map { page in
            let state: SiteChromePromoteCandidate.State
            switch CanonicalSiteChrome.mode(role, page: page, document: document) {
            case .site: state = .usesSite
            case .none: state = .noOwn
            case .thisPageOnly(let own):
                state = SiteChromeComparison.matches(sourceNode, on: source, own, on: page.id, in: document) ? .same : .different
            }
            return SiteChromePromoteCandidate(id: page.id, name: page.name, state: state)
        }
    }

    /// The `apply` list of `.makeSite`: ticked toggleable pages (pages that
    /// already use the site header follow it without being listed).
    static func applyPageIDs(_ candidates: [SiteChromePromoteCandidate], ticked: Set<PageID>) -> [PageID] {
        candidates.filter { $0.isToggleable && ticked.contains($0.id) }.map(\.id)
    }
}

/// D2: after opening a project without a site header, a one-time non-modal
/// hint appears when two or more pages have identical headers (or footers).
struct SiteChromeHint: Equatable, Sendable {
    let documentID: DocumentID
    let role: PageFlowRole
    let sourcePageID: PageID
    let matchingPageCount: Int

    var text: String {
        let noun = CanonicalSiteChrome.roleNoun(role)
        return "\(matchingPageCount) pages have the same \(noun). Make it the site \(noun)?"
    }
}

enum SiteChromeHintPolicy {
    /// Bounds the open-time comparison work (each match normalizes two subtrees).
    static let maximumPages = 60

    static func defaultsKey(_ documentID: DocumentID) -> String {
        "SiteForge.siteChromeHint.v1.\(documentID)"
    }

    static func hint(for document: CanonicalDocument) -> SiteChromeHint? {
        let pages = Array(document.websitePages.prefix(maximumPages))
        for role in CanonicalSiteChrome.roles where CanonicalSiteChrome.siteRoot(role, in: document) == nil {
            guard let source = pages.first(where: { CanonicalSiteChrome.ownNode(role, in: $0) != nil }),
                  let sourceNode = CanonicalSiteChrome.ownNode(role, in: source) else { continue }
            var count = 1
            for page in pages where page.id != source.id {
                guard let own = CanonicalSiteChrome.ownNode(role, in: page) else { continue }
                if SiteChromeComparison.matches(sourceNode, on: source.id, own, on: page.id, in: document) { count += 1 }
            }
            if count >= 2 {
                return SiteChromeHint(documentID: document.id, role: role, sourcePageID: source.id, matchingPageCount: count)
            }
        }
        return nil
    }
}

extension TransformValidationContext {
    /// True for the active page and for graphs whose shared nodes it shows.
    func accepts(_ pageID: PageID) -> Bool {
        pageID == activePageID || editableGraphIDs.contains(pageID)
    }
}
