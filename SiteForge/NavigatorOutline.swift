import Combine
import Foundation

// Lane C2 (Phase C, owner decision 2026-12-01 2:11 PM; design S1 D1=a, D2=b, D3=a, D4=a,
// D5 remembered, D6=a expanded): the pure Navigator outline model. Everything in this
// file is editor-only presentation state derived from the canonical document and the
// selection scene. Nothing here is written to the project package (VISUAL_CONTRACT
// editor-only rule); disclosure memory lives in UserDefaults keyed by document ID.

// MARK: - Bands

/// The page-level bands of a page-flow page. Header and Footer are the real nodes;
/// Body and Positioned are virtual, non-selectable band rows (S1 D3=a).
enum NavigatorBand: String, CaseIterable, Codable, Hashable, Sendable {
    case header, body, positioned, footer, structure

    var title: String {
        switch self {
        case .header: "Header"
        case .body: "Body"
        case .positioned: "Positioned"
        case .footer: "Footer"
        case .structure: "Page structure"
        }
    }

    /// Body and Positioned have no node of their own.
    var isVirtual: Bool { self == .body || self == .positioned }

    var symbol: String {
        switch self {
        case .header: "rectangle.topthird.inset.filled"
        case .body: "rectangle.split.1x2"
        case .positioned: "square.dashed"
        case .footer: "rectangle.bottomthird.inset.filled"
        case .structure: "rectangle.stack"
        }
    }

    var explanation: String {
        switch self {
        case .header: "The page header."
        case .body: "Sections in the page flow, in reading order."
        case .positioned: "Objects placed at a fixed position outside the page flow."
        case .footer: "The page footer."
        case .structure: "The page's own structure."
        }
    }

    static func resolve(role: PageFlowRole?, isStructuralRoot: Bool) -> NavigatorBand {
        if isStructuralRoot { return .structure }
        switch role {
        case .header?: return .header
        case .footer?: return .footer
        case .body?: return .body
        case nil: return .positioned
        }
    }
}

extension PageFlowRole {
    var navigatorTitle: String {
        switch self {
        case .header: "Header"
        case .body: "Body"
        case .footer: "Footer"
        }
    }
}

// MARK: - Header/Footer ownership seam (C3)

/// Who owns a Header or Footer row (ADR-0165, lane C3b): the page itself (This page
/// only; copies made with "Copy Header/Footer to Pages…" are independent), the shared
/// site header/footer (Site), or nobody (None, for page summaries).
enum NavigatorChromeOwnership: Hashable, Sendable {
    case thisPageOnly
    case site
    case none

    /// A row the page owns. Shared rows are recognised by `NavigatorOutlineIndex.build`
    /// from `sharedChromeNodeIDs` (they are not in the page's own nodes).
    static func resolve(role: PageFlowRole, node: DocumentNode, page: DocumentPage) -> NavigatorChromeOwnership {
        .thisPageOnly
    }

    var badgeText: String {
        switch self {
        case .thisPageOnly: "This page only"
        case .site: "Site"
        case .none: "None"
        }
    }

    func help(role: PageFlowRole) -> String {
        switch self {
        case .thisPageOnly:
            "This \(role.navigatorTitle) belongs to this page only. Editing it changes no other page; use Copy Header/Footer to Pages… to copy it."
        case .site:
            "The site \(role.navigatorTitle), shared by every page that uses it. Editing it changes every page; Detach in Page › Header & Footer makes a copy for this page."
        case .none:
            "This page has no \(role.navigatorTitle)."
        }
    }
}

// MARK: - Badges and icons

enum NavigatorBadge: Hashable, Sendable {
    case pageStructure
    case hiddenHere
    case locked
    case chrome(PageFlowRole, NavigatorChromeOwnership)
    case managedBy(PageFlowRole)
    case instance(String)
    case bound(String)

    var text: String {
        switch self {
        case .pageStructure: "Page structure"
        case .hiddenHere: "Hidden here"
        case .locked: "Locked"
        case .chrome(_, let ownership): ownership.badgeText
        case .managedBy(let role): "Managed by \(role.navigatorTitle)"
        case .instance(let name): "Instance of \(name)"
        case .bound(let name): "Bound: \(name)"
        }
    }

    var help: String {
        switch self {
        case .pageStructure: "The page's own structure. It holds every object on the page."
        case .hiddenHere: "Hidden at the current breakpoint."
        case .locked: "Locked. It can be selected but not moved or edited on the canvas."
        case .chrome(let role, let ownership): ownership.help(role: role)
        case .managedBy(let role): "This navigation link is managed by the \(role.navigatorTitle). It stays inside it; edit links in the \(role.navigatorTitle) settings."
        case .instance(let name): "A linked copy of the component \(name)."
        case .bound(let name): "Shows a value from the collection \(name) on each item page."
        }
    }

    /// Locked, hidden and page-structure are already spoken by the Layers row's
    /// existing accessibility value; the outline adds only the new ownership facts.
    var isInExistingAccessibilityValue: Bool {
        switch self {
        case .pageStructure, .hiddenHere, .locked: true
        case .chrome, .managedBy, .instance, .bound: false
        }
    }
}

enum NavigatorLayerIcon {
    static func symbol(kind: NodeKind, role: PageFlowRole?, isStructuralRoot: Bool) -> String {
        if isStructuralRoot { return "rectangle.stack" }
        if role == .header { return "rectangle.topthird.inset.filled" }
        if role == .footer { return "rectangle.bottomthird.inset.filled" }
        switch kind {
        case .frame: return "square.dashed"
        case .text: return "textformat"
        case .section: return "rectangle.split.1x2"
        case .stack: return "square.stack"
        case .grid: return "square.grid.2x2"
        case .image: return "photo"
        case .button: return "button.horizontal"
        case .link: return "link"
        case .form: return "list.bullet.rectangle"
        case .component: return "square.on.square.dashed"
        }
    }
}

enum NavigatorPageIcon {
    static func symbol(for role: PageRole, isCollectionTemplate: Bool = false) -> String {
        if isCollectionTemplate { return "doc.on.doc" }
        switch role {
        case .home: return "house"
        case .notFound: return "exclamationmark.triangle"
        case .standard: return "doc"
        case .componentDefinition: return "square.on.square.dashed"
        case .siteChrome: return "rectangle.topthird.inset.filled"
        }
    }
}

// MARK: - Outline index

struct NavigatorOutlineRow: Identifiable, Equatable, Sendable {
    let target: SelectionTargetSnapshot
    let depth: Int
    /// The row this row is drawn under; nil at the top level. Equals the selection
    /// parent (the structural root's children are top-level, as for selection scope).
    let outlineParentID: NodeID?
    /// The page band of the row's top-level ancestor; nil on pages without page flow.
    let band: NavigatorBand?
    let childCount: Int
    let acceptsChildren: Bool
    let isNavigationLink: Bool
    let symbol: String
    let badges: [NavigatorBadge]

    var id: NodeID { target.id }
    var hasChildren: Bool { childCount > 0 }
}

enum NavigatorOutlineItem: Identifiable, Equatable, Sendable {
    case band(NavigatorBand, segment: Int, memberCount: Int, isExpanded: Bool)
    case node(NavigatorOutlineRow, isExpanded: Bool)

    var id: String {
        switch self {
        case .band(let band, let segment, _, _): segment == 0 ? "band." + band.rawValue : "band.\(band.rawValue).\(segment)"
        case .node(let row, _): row.id.description
        }
    }
}

enum NavigatorOutlineSurface: Sendable {
    /// The Layers tab: every level expanded by default (S1 D6=a).
    case layers
    /// The inline outline under the active page in the Pages tab: top-level objects
    /// shown, deeper levels open on request (keeps the page list compact).
    case pages
}

/// One O(n) projection of the active page's selection targets into a tree. Built
/// once per selection scene and document revision (`NavigatorOutlineStore`).
struct NavigatorOutlineIndex: Equatable, Sendable {
    static let empty = NavigatorOutlineIndex(pageID: nil, rows: [], showsBands: false,
                                             canonicalRoots: [], canonicalChildren: [:])

    let pageID: PageID?
    /// Preorder; siblings keep the Layers paint order, so the all-expanded order equals
    /// today's flat Layers list whenever paint order follows the tree.
    let rows: [NavigatorOutlineRow]
    let showsBands: Bool
    private let positionByID: [NodeID: Int]
    private let canonicalRoots: [NodeID]
    private let canonicalChildren: [NodeID: [NodeID]]

    init(pageID: PageID?, rows: [NavigatorOutlineRow], showsBands: Bool,
         canonicalRoots: [NodeID], canonicalChildren: [NodeID: [NodeID]]) {
        self.pageID = pageID
        self.rows = rows
        self.showsBands = showsBands
        self.canonicalRoots = canonicalRoots
        self.canonicalChildren = canonicalChildren
        var positions: [NodeID: Int] = [:]
        positions.reserveCapacity(rows.count)
        for (offset, row) in rows.enumerated() where positions[row.id] == nil {
            positions[row.id] = offset
        }
        positionByID = positions
    }

    func row(_ id: NodeID) -> NavigatorOutlineRow? { positionByID[id].map { rows[$0] } }

    func contains(_ id: NodeID) -> Bool { positionByID[id] != nil }

    /// Nearest first.
    func ancestors(of id: NodeID) -> [NodeID] {
        var result: [NodeID] = []
        var visited: Set<NodeID> = [id]
        var current = row(id)?.outlineParentID
        while let parentID = current, visited.insert(parentID).inserted {
            result.append(parentID)
            current = row(parentID)?.outlineParentID
        }
        return result
    }

    /// "Header › Navigation"; "Page" at the top level. Used as the caption of a
    /// flat search/filter result.
    func parentPath(of id: NodeID) -> String {
        let names = ancestors(of: id).reversed().compactMap { row($0)?.target.name }
        return names.isEmpty ? "Page" : names.joined(separator: " › ")
    }

    /// Rows of the subtree under `id`, in preorder (contiguous by construction).
    func descendantIDs(of id: NodeID) -> [NodeID] {
        guard let start = positionByID[id] else { return [] }
        let depth = rows[start].depth
        var result: [NodeID] = []
        var position = start + 1
        while position < rows.count, rows[position].depth > depth {
            result.append(rows[position].id)
            position += 1
        }
        return result
    }

    func firstChildID(of id: NodeID) -> NodeID? {
        guard let start = positionByID[id], start + 1 < rows.count,
              rows[start + 1].outlineParentID == id else { return nil }
        return rows[start + 1].id
    }

    /// The row a drag insertion marker precedes: the node at the destination's
    /// canonical index (same rule as `WorkspaceShellState.isDragInsertionPreview`).
    func rowID(atCanonical destination: DragDestination) -> NodeID? {
        let siblings: [NodeID]
        switch destination {
        case .root: siblings = canonicalRoots
        case .container(let parentID, _): siblings = canonicalChildren[parentID] ?? []
        }
        let index = destination.requestedIndex
        guard siblings.indices.contains(index) else { return nil }
        return siblings[index]
    }

    static func dropParentID(for destination: DragDestination) -> NodeID? {
        if case .container(let parentID, _) = destination { return parentID }
        return nil
    }

    /// The rows to draw. `isExpanded` is asked only for rows with children;
    /// `isBandExpanded` only for virtual bands. O(n).
    func visibleItems(isExpanded: (NavigatorOutlineRow) -> Bool,
                      isBandExpanded: (NavigatorBand) -> Bool) -> [NavigatorOutlineItem] {
        var items: [NavigatorOutlineItem] = []
        items.reserveCapacity(rows.count + 4)
        var hiddenBelowDepth: Int?
        var currentBand: NavigatorBand?
        var bandHidden = false
        var segments: [NavigatorBand: Int] = [:]
        for (position, row) in rows.enumerated() {
            if let limit = hiddenBelowDepth {
                if row.depth > limit { continue }
                hiddenBelowDepth = nil
            }
            if row.depth == 0 {
                let band = showsBands ? row.band : nil
                if band != currentBand {
                    currentBand = band
                    bandHidden = false
                    if let band, band.isVirtual {
                        let segment = segments[band, default: 0]
                        segments[band] = segment + 1
                        let expanded = isBandExpanded(band)
                        bandHidden = !expanded
                        items.append(.band(band, segment: segment,
                                           memberCount: memberCount(from: position, band: band),
                                           isExpanded: expanded))
                    }
                }
            }
            if bandHidden { continue }
            let expanded = row.hasChildren && isExpanded(row)
            items.append(.node(row, isExpanded: expanded))
            if row.hasChildren && !expanded { hiddenBelowDepth = row.depth }
        }
        return items
    }

    private func memberCount(from start: Int, band: NavigatorBand) -> Int {
        var count = 0
        for row in rows[start...] where row.depth == 0 {
            guard row.band == band else { break }
            count += 1
        }
        return count
    }

    /// Today's Layers projection (`WorkspaceShellState.layerTargets`): the active
    /// page's available targets in paint order, ties by identifier.
    static func layerOrder(_ targets: [SelectionTargetSnapshot], activePageID: PageID) -> [SelectionTargetSnapshot] {
        targets
            .filter { $0.pageID == activePageID && $0.isAvailable }
            .sorted {
                $0.paintOrder == $1.paintOrder
                    ? $0.id.description < $1.id.description
                    : $0.paintOrder < $1.paintOrder
            }
    }

    /// `build` with component names and collection bindings taken from `document`.
    static func make(targets: [SelectionTargetSnapshot], page: DocumentPage?,
                     document: CanonicalDocument) -> NavigatorOutlineIndex {
        var names: [PageID: String] = [:]
        for candidate in document.pages where candidate.role == .componentDefinition {
            names[candidate.id] = candidate.name
        }
        var bound: [NodeID: String] = [:]
        if let pageID = page?.id {
            for collection in document.collections {
                guard let template = collection.template, template.pageID == pageID else { continue }
                for binding in template.bindings where bound[binding.nodeID] == nil {
                    bound[binding.nodeID] = collection.name
                }
            }
        }
        // ADR-0165: the outline shows the page as the canvas does; shared site
        // Header/Footer rows carry the Site badge.
        let shown = page.map { SiteChromeProjection.composed($0, in: document) }
        let shared = page.map { EditingGraphResolver.sharedNodeIDs(on: $0, in: document) } ?? []
        return build(targets: targets, page: shown, componentNames: names, boundCollections: bound,
                     sharedChromeNodeIDs: shared)
    }

    /// `targets` must be in Layers order (`layerOrder`). O(n) in targets + page nodes.
    static func build(targets: [SelectionTargetSnapshot], page: DocumentPage?,
                      componentNames: [PageID: String] = [:],
                      boundCollections: [NodeID: String] = [:],
                      sharedChromeNodeIDs: Set<NodeID> = []) -> NavigatorOutlineIndex {
        var nodes: [NodeID: DocumentNode] = [:]
        nodes.reserveCapacity(page?.nodes.count ?? 0)
        for node in page?.nodes ?? [] where nodes[node.id] == nil { nodes[node.id] = node }
        let surfaceOwners = page.map { CanonicalPageChrome.navigationOwnersBySurface(in: $0) } ?? [:]

        var present = Set<NodeID>()
        present.reserveCapacity(targets.count)
        for target in targets { present.insert(target.id) }
        var childOffsets: [NodeID: [Int]] = [:]
        var topOffsets: [Int] = []
        for (offset, target) in targets.enumerated() {
            if let parentID = target.parentID, parentID != target.id, present.contains(parentID) {
                childOffsets[parentID, default: []].append(offset)
            } else {
                topOffsets.append(offset)
            }
        }
        let showsBands = topOffsets.contains { offset in
            nodes[targets[offset].id].flatMap(CanonicalPageFlow.role) != nil
        }

        var rows: [NavigatorOutlineRow] = []
        rows.reserveCapacity(targets.count)
        var emitted = Set<NodeID>()
        emitted.reserveCapacity(targets.count)
        var pending: [(offset: Int, depth: Int, parentID: NodeID?, band: NavigatorBand?)] = []

        func drain() {
            while let entry = pending.popLast() {
                let target = targets[entry.offset]
                guard emitted.insert(target.id).inserted else { continue }
                let node = nodes[target.id]
                let role = node.flatMap(CanonicalPageFlow.role)
                let band: NavigatorBand? = entry.depth == 0
                    ? (showsBands ? NavigatorBand.resolve(role: role, isStructuralRoot: target.isStructuralRoot) : nil)
                    : entry.band
                let children = childOffsets[target.id] ?? []
                var badges: [NavigatorBadge] = []
                if target.isStructuralRoot { badges.append(.pageStructure) }
                if !target.isVisible { badges.append(.hiddenHere) }
                if target.isLocked { badges.append(.locked) }
                var isNavigationLink = false
                if let node {
                    if let role, role != .body, let page {
                        badges.append(.chrome(role, sharedChromeNodeIDs.contains(node.id) ? .site
                            : NavigatorChromeOwnership.resolve(role: role, node: node, page: page)))
                    }
                    if CanonicalPageFlow.isNavigationLink(node) {
                        isNavigationLink = true
                        if let ownerRole = managingRole(of: node, nodes: nodes, surfaceOwners: surfaceOwners) {
                            badges.append(.managedBy(ownerRole))
                        }
                    }
                    if let definitionID = CanonicalComponentReference.definitionID(for: node) {
                        badges.append(.instance(componentNames[definitionID] ?? "a missing component"))
                    }
                }
                if let collection = boundCollections[target.id] { badges.append(.bound(collection)) }
                rows.append(NavigatorOutlineRow(
                    target: target,
                    depth: entry.depth,
                    outlineParentID: entry.parentID,
                    band: band,
                    childCount: children.count,
                    acceptsChildren: target.kind.acceptsAuthoredChildren,
                    isNavigationLink: isNavigationLink,
                    symbol: NavigatorLayerIcon.symbol(kind: target.kind, role: role,
                                                      isStructuralRoot: target.isStructuralRoot),
                    badges: badges
                ))
                for child in children.reversed() {
                    pending.append((offset: child, depth: entry.depth + 1, parentID: target.id, band: band))
                }
            }
        }

        for offset in topOffsets.reversed() {
            pending.append((offset: offset, depth: 0, parentID: nil, band: nil))
        }
        drain()
        // Defensive: a malformed parent cycle never reaches the top level. Keep every
        // target listed (Layers must never lose a row).
        for (offset, target) in targets.enumerated() where !emitted.contains(target.id) {
            pending.append((offset: offset, depth: 0, parentID: nil, band: nil))
            drain()
        }

        var canonicalChildren: [NodeID: [NodeID]] = [:]
        for node in page?.nodes ?? [] where !node.childIDs.isEmpty && canonicalChildren[node.id] == nil {
            // R6-F1 (lane F2): drag destinations index the canonical page, but the
            // projection splices the shared site Header/Footer into the page root's
            // children. Skip them there so the insertion marker sits on the right row;
            // the shared subtree's own children stay as they are.
            canonicalChildren[node.id] = sharedChromeNodeIDs.isEmpty || sharedChromeNodeIDs.contains(node.id)
                ? node.childIDs : node.childIDs.filter { !sharedChromeNodeIDs.contains($0) }
        }
        return NavigatorOutlineIndex(pageID: page?.id ?? targets.first?.pageID, rows: rows,
                                     showsBands: showsBands, canonicalRoots: page?.rootNodeIDs ?? [],
                                     canonicalChildren: canonicalChildren)
    }

    static func managingRole(of link: DocumentNode, nodes: [NodeID: DocumentNode],
                             surfaceOwners: [NodeID: DocumentNode]) -> PageFlowRole? {
        guard case .node(let parentID) = link.parent else { return nil }
        if let parent = nodes[parentID], let role = CanonicalPageFlow.role(parent), role != .body { return role }
        if let owner = surfaceOwners[parentID], let role = CanonicalPageFlow.role(owner), role != .body { return role }
        return nil
    }
}

// MARK: - Disclosure state (editor-only)

/// What the author collapsed or opened in the Navigator. Default is expanded: the
/// Layers tab stores the collapsed set, so new content is always visible (S1 §2.1).
/// Never part of the document; persisted per document in UserDefaults (S1 D5).
struct NavigatorDisclosureState: Equatable, Codable, Sendable {
    static let currentVersion = 1
    /// Pages-tab inline outline: rows shallower than this open automatically. 0 means
    /// the page shows its bands and top-level objects; deeper levels open on request.
    static let pagesTabAutoExpandedDepth = 0

    var version = NavigatorDisclosureState.currentVersion
    var collapsedNodes: [PageID: Set<NodeID>] = [:]
    var collapsedBands: [PageID: Set<NavigatorBand>] = [:]
    var expandedPagesTabNodes: [PageID: Set<NodeID>] = [:]
    var collapsedPages: Set<PageID> = []
    var collapsedGroups: Set<String> = []
    var collapsedElementCategories: Set<String> = []

    func isExpanded(_ row: NavigatorOutlineRow, on pageID: PageID?, surface: NavigatorOutlineSurface) -> Bool {
        guard row.hasChildren else { return false }
        guard let pageID else { return true }
        if collapsedNodes[pageID]?.contains(row.id) == true { return false }
        switch surface {
        case .layers: return true
        case .pages:
            return row.depth < Self.pagesTabAutoExpandedDepth
                || expandedPagesTabNodes[pageID]?.contains(row.id) == true
        }
    }

    func isBandCollapsed(_ band: NavigatorBand, on pageID: PageID?) -> Bool {
        guard let pageID else { return false }
        return collapsedBands[pageID]?.contains(band) == true
    }

    func isPageCollapsed(_ pageID: PageID) -> Bool { collapsedPages.contains(pageID) }
    func isGroupCollapsed(_ key: String) -> Bool { collapsedGroups.contains(key) }
    func isCategoryCollapsed(_ name: String) -> Bool { collapsedElementCategories.contains(name) }

    mutating func setExpanded(_ expanded: Bool, rows: [NavigatorOutlineRow], on pageID: PageID?,
                              surface: NavigatorOutlineSurface) {
        guard let pageID else { return }
        for row in rows where row.hasChildren {
            let pagesOnly = surface == .pages && row.depth >= Self.pagesTabAutoExpandedDepth
            if expanded {
                collapsedNodes[pageID]?.remove(row.id)
                if pagesOnly { expandedPagesTabNodes[pageID, default: []].insert(row.id) }
            } else if pagesOnly {
                expandedPagesTabNodes[pageID]?.remove(row.id)
            } else {
                collapsedNodes[pageID, default: []].insert(row.id)
            }
        }
        removeEmptyEntries(for: pageID)
    }

    /// Option-click (`recursive`) applies the new state to the whole subtree.
    mutating func toggle(_ row: NavigatorOutlineRow, recursive: Bool, in index: NavigatorOutlineIndex,
                         surface: NavigatorOutlineSurface) {
        let expand = !isExpanded(row, on: index.pageID, surface: surface)
        var rows = [row]
        if recursive { rows += index.descendantIDs(of: row.id).compactMap { index.row($0) } }
        setExpanded(expand, rows: rows, on: index.pageID, surface: surface)
    }

    mutating func setAll(expanded: Bool, in index: NavigatorOutlineIndex, surface: NavigatorOutlineSurface) {
        setExpanded(expanded, rows: index.rows, on: index.pageID, surface: surface)
    }

    mutating func toggleBand(_ band: NavigatorBand, on pageID: PageID?) {
        guard let pageID else { return }
        if collapsedBands[pageID]?.contains(band) == true {
            collapsedBands[pageID]?.remove(band)
        } else {
            collapsedBands[pageID, default: []].insert(band)
        }
        removeEmptyEntries(for: pageID)
    }

    mutating func togglePage(_ pageID: PageID) {
        if collapsedPages.contains(pageID) { collapsedPages.remove(pageID) } else { collapsedPages.insert(pageID) }
    }

    mutating func toggleGroup(_ key: String) {
        if collapsedGroups.contains(key) { collapsedGroups.remove(key) } else { collapsedGroups.insert(key) }
    }

    mutating func toggleCategory(_ name: String) {
        if collapsedElementCategories.contains(name) {
            collapsedElementCategories.remove(name)
        } else {
            collapsedElementCategories.insert(name)
        }
    }

    /// Reveal-to-selection (S1 §2.5): opens every collapsed ancestor and the band in
    /// the Layers tab. The Pages-tab inline outline is not opened (it marks the
    /// top-level row that contains the selection instead), so canvas selections never
    /// push the page list down.
    mutating func reveal(_ id: NodeID, in index: NavigatorOutlineIndex) {
        guard let pageID = index.pageID, let row = index.row(id) else { return }
        let ancestors = index.ancestors(of: id).compactMap { index.row($0) }
        setExpanded(true, rows: ancestors, on: pageID, surface: .layers)
        let top = ancestors.last ?? row
        if let band = top.band, band.isVirtual { collapsedBands[pageID]?.remove(band) }
        removeEmptyEntries(for: pageID)
    }

    private mutating func removeEmptyEntries(for pageID: PageID) {
        if collapsedNodes[pageID]?.isEmpty == true { collapsedNodes[pageID] = nil }
        if collapsedBands[pageID]?.isEmpty == true { collapsedBands[pageID] = nil }
        if expandedPagesTabNodes[pageID]?.isEmpty == true { expandedPagesTabNodes[pageID] = nil }
    }
}

/// Per-document memory of `NavigatorDisclosureState` (S1 D5 b): UserDefaults only,
/// keyed by document ID, never the project file. Unknown pages/nodes are harmless
/// (they never match a row) and a damaged or oversized record starts fresh.
enum NavigatorDisclosurePersistence {
    static let keyPrefix = "SiteForge.navigatorDisclosure.v1."
    static let maximumBytes = 256 * 1_024

    static func key(for documentID: DocumentID) -> String { keyPrefix + documentID.description }

    static func load(documentID: DocumentID, defaults: UserDefaults) -> NavigatorDisclosureState? {
        guard let data = defaults.data(forKey: key(for: documentID)), data.count <= maximumBytes,
              let state = try? JSONDecoder().decode(NavigatorDisclosureState.self, from: data),
              state.version == NavigatorDisclosureState.currentVersion else { return nil }
        return state
    }

    static func save(_ state: NavigatorDisclosureState, documentID: DocumentID, defaults: UserDefaults) {
        let key = key(for: documentID)
        guard state != NavigatorDisclosureState() else {
            defaults.removeObject(forKey: key)
            return
        }
        guard let data = try? JSONEncoder().encode(state), data.count <= maximumBytes else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }
}

// MARK: - Page grouping (S1 D2=b: derived groups + virtual route folders, no schema change)

enum NavigatorPageGroupKind: String, CaseIterable, Sendable {
    case pages, templates, utility

    var title: String {
        switch self {
        case .pages: "Pages"
        case .templates: "Collection Templates"
        case .utility: "Utility"
        }
    }

    var accessibilityIdentifier: String { "navigator.pages.group." + rawValue }
    var disclosureKey: String { "group." + rawValue }
}

/// Pages that share a first route segment (two or more). Virtual: derived from the
/// routes, so it always mirrors the published URL tree.
struct NavigatorRouteFolder: Identifiable, Equatable, Sendable {
    let segment: String
    let pageIDs: [PageID]

    var id: String { "route:/" + segment }
    var title: String { "/" + segment }
    var accessibilityIdentifier: String { "navigator.pages.folder." + segment }
}

enum NavigatorPageGroupItem: Identifiable, Equatable, Sendable {
    case page(PageID)
    case folder(NavigatorRouteFolder)

    var id: String {
        switch self {
        case .page(let pageID): "page." + pageID.description
        case .folder(let folder): "folder." + folder.id
        }
    }

    var pageCount: Int {
        switch self {
        case .page: 1
        case .folder(let folder): folder.pageIDs.count
        }
    }
}

struct NavigatorPageGroup: Identifiable, Equatable, Sendable {
    let kind: NavigatorPageGroupKind
    let items: [NavigatorPageGroupItem]

    var id: String { kind.rawValue }
    var pageCount: Int { items.reduce(0) { $0 + $1.pageCount } }
}

struct NavigatorPageGroups: Sendable {
    let groups: [NavigatorPageGroup]
    let templateCaptions: [PageID: String]
    let pagesByID: [PageID: DocumentPage]
}

enum NavigatorPageGrouping {
    static func routeFolderKey(_ route: PageRoute) -> String? {
        route.rawValue.split(separator: "/", omittingEmptySubsequences: true).first.map(String.init)
    }

    /// Home pinned first, then the other pages in authored order (route folders at the
    /// position of their first page), Collection Templates, Utility (404). O(p).
    static func groups(pages: [DocumentPage], templatePageIDs: Set<PageID>,
                       usesRouteFolders: Bool = true) -> [NavigatorPageGroup] {
        var home: [PageID] = []
        var standard: [DocumentPage] = []
        var templates: [PageID] = []
        var utility: [PageID] = []
        for page in pages {
            switch page.role {
            case .componentDefinition, .siteChrome: continue
            case .home: home.append(page.id)
            case .notFound: utility.append(page.id)
            case .standard:
                if templatePageIDs.contains(page.id) { templates.append(page.id) } else { standard.append(page) }
            }
        }
        var members: [String: [PageID]] = [:]
        if usesRouteFolders {
            for page in standard {
                if let key = routeFolderKey(page.route) { members[key, default: []].append(page.id) }
            }
        }
        var items: [NavigatorPageGroupItem] = home.map { .page($0) }
        var emittedFolders = Set<String>()
        for page in standard {
            if let key = routeFolderKey(page.route), let folder = members[key], folder.count >= 2 {
                guard emittedFolders.insert(key).inserted else { continue }
                items.append(.folder(NavigatorRouteFolder(segment: key, pageIDs: folder)))
            } else {
                items.append(.page(page.id))
            }
        }
        var groups: [NavigatorPageGroup] = []
        if !items.isEmpty { groups.append(NavigatorPageGroup(kind: .pages, items: items)) }
        if !templates.isEmpty { groups.append(NavigatorPageGroup(kind: .templates, items: templates.map { .page($0) })) }
        if !utility.isEmpty { groups.append(NavigatorPageGroup(kind: .utility, items: utility.map { .page($0) })) }
        return groups
    }

    static func orderedPageIDs(_ groups: [NavigatorPageGroup]) -> [PageID] {
        groups.flatMap { group in
            group.items.flatMap { item -> [PageID] in
                switch item {
                case .page(let pageID): [pageID]
                case .folder(let folder): folder.pageIDs
                }
            }
        }
    }

    /// "Template · Posts · 12 published items" for each collection template page.
    static func templateCaptions(_ document: CanonicalDocument) -> [PageID: String] {
        var captions: [PageID: String] = [:]
        for collection in document.collections {
            guard let page = CollectionTemplates.activePage(for: collection, in: document),
                  captions[page.id] == nil else { continue }
            let count = CollectionTemplates.publishedItems(collection).count
            captions[page.id] = "Template · \(collection.name) · \(count) published item\(count == 1 ? "" : "s")"
        }
        return captions
    }
}

// MARK: - Scene-local store

/// One per window (`WorkspaceShellState.navigatorOutline`). Holds the remembered
/// disclosure state per document (a toggle notifies only the outline views that
/// observe this store, not the whole shell) and the per-scene caches that keep the
/// Navigator from recomputing the Layers projection several times per body (S1 §1.6,
/// §2.6). Reads fill plain stored caches (lazily loading a document's remembered
/// state), so reading during a view update publishes nothing; only `update` notifies.
final class NavigatorOutlineStore: ObservableObject {
    private let defaults: UserDefaults
    private let persists: Bool
    private var disclosureByDocument: [DocumentID: NavigatorDisclosureState] = [:]
    private var targetsCache: (source: [SelectionTargetSnapshot], pageID: PageID, value: [SelectionTargetSnapshot])?
    private var indexCache: (targets: [SelectionTargetSnapshot], documentID: DocumentID, revision: UInt64,
                             pageID: PageID?, value: NavigatorOutlineIndex)?
    private var groupsCache: (documentID: DocumentID, revision: UInt64, value: NavigatorPageGroups)?

    init(defaults: UserDefaults = .standard, persists: Bool = true) {
        self.defaults = defaults
        self.persists = persists
    }

    /// The remembered disclosure of `documentID` (loaded once from UserDefaults).
    func disclosure(for documentID: DocumentID) -> NavigatorDisclosureState {
        if let known = disclosureByDocument[documentID] { return known }
        let restored = persists ? NavigatorDisclosurePersistence.load(documentID: documentID, defaults: defaults) : nil
        let value = restored ?? NavigatorDisclosureState()
        disclosureByDocument[documentID] = value
        return value
    }

    func update(_ documentID: DocumentID, _ change: (inout NavigatorDisclosureState) -> Void) {
        let current = disclosure(for: documentID)
        var next = current
        change(&next)
        guard next != current else { return }
        objectWillChange.send()
        disclosureByDocument[documentID] = next
        if persists {
            NavigatorDisclosurePersistence.save(next, documentID: documentID, defaults: defaults)
        }
    }

    /// The Layers projection of a selection scene, computed once per scene. Scene
    /// targets are immutable; re-scoped scenes share the same array (O(1) compare).
    func layerTargets(for scene: SelectionSceneSnapshot) -> [SelectionTargetSnapshot] {
        if let cache = targetsCache, cache.pageID == scene.activePageID, cache.source == scene.targets {
            return cache.value
        }
        let value = NavigatorOutlineIndex.layerOrder(scene.targets, activePageID: scene.activePageID)
        targetsCache = (source: scene.targets, pageID: scene.activePageID, value: value)
        return value
    }

    func index(targets: [SelectionTargetSnapshot], page: DocumentPage?, document: CanonicalDocument) -> NavigatorOutlineIndex {
        if let cache = indexCache, cache.documentID == document.id, cache.revision == document.revision,
           cache.pageID == page?.id, cache.targets == targets {
            return cache.value
        }
        let value = NavigatorOutlineIndex.make(targets: targets, page: page, document: document)
        indexCache = (targets: targets, documentID: document.id, revision: document.revision,
                      pageID: page?.id, value: value)
        return value
    }

    func pageGroups(for document: CanonicalDocument) -> NavigatorPageGroups {
        if let cache = groupsCache, cache.documentID == document.id, cache.revision == document.revision {
            return cache.value
        }
        let pages = document.websitePages
        let value = NavigatorPageGroups(
            groups: NavigatorPageGrouping.groups(pages: pages, templatePageIDs: CollectionTemplates.templatePageIDs(document)),
            templateCaptions: NavigatorPageGrouping.templateCaptions(document),
            pagesByID: Dictionary(pages.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        )
        groupsCache = (documentID: document.id, revision: document.revision, value: value)
        return value
    }
}
