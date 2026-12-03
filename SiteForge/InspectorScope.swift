import Foundation

// Phase C1 (owner 2026-12-01 2:11 PM EST, S2 D1=B / S3 D2 variant and D7=A):
// the right Inspector shows three panes, Properties | Interactions |
// Accessibility, each a fixed list of collapsible sections, and a Page scope
// when nothing is selected. Everything here is pure editor presentation
// state: nothing enters the document or the package.

/// The three Inspector panes. `InspectorTab` stays as the destination alias
/// used by reveal requests, build findings, section discovery and tests:
/// `.design`, `.layout` and `.content` all open Properties.
enum InspectorPane: String, CaseIterable, Identifiable, Hashable, Sendable {
    case properties
    case interactions
    case accessibility

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var accessibilityDescription: String { "\(title) inspector tab." }

    /// The destination recorded when the pane itself is chosen.
    var primaryTab: InspectorTab {
        switch self {
        case .properties: .design
        case .interactions: .interactions
        case .accessibility: .accessibility
        }
    }
}

extension InspectorTab {
    /// The pane that shows this legacy destination.
    var pane: InspectorPane {
        switch self {
        case .design, .layout, .content: .properties
        case .interactions: .interactions
        case .accessibility: .accessibility
        }
    }

    /// The Properties section a legacy destination opens and scrolls to.
    var revealSection: InspectorSectionID? {
        switch self {
        case .design: .fill
        case .layout: .positionSize
        case .content: .type
        case .interactions, .accessibility: nil
        }
    }
}

/// One collapsible Inspector section. Declaration order is display order.
enum InspectorSectionID: String, CaseIterable, Identifiable, Hashable, Sendable {
    // Properties pane (fixed order, owner 2:11 PM).
    case type
    case positionSize
    case layout
    case typography
    case fill
    case borderCorners
    case shadowEffects
    case stylesStates
    case responsive
    case translations
    // Interactions pane.
    case link
    case interactions
    case motion
    case overlay
    // Accessibility pane.
    case elementRole
    case nameDescription
    case formAccessibility
    case imageText
    // Page scope (shown in every pane when nothing is selected).
    case page
    case background
    case headerFooter
    case pageFlow
    case searchSharing
    case pageVariables
    case pageInteractions
    case canvas

    var id: String { rawValue }

    /// The pane an object section belongs to; nil for Page scope sections,
    /// which every pane shows.
    var pane: InspectorPane? {
        switch self {
        case .type, .positionSize, .layout, .typography, .fill, .borderCorners, .shadowEffects,
             .stylesStates, .responsive, .translations:
            .properties
        case .link, .interactions, .motion, .overlay:
            .interactions
        case .elementRole, .nameDescription, .formAccessibility, .imageText:
            .accessibility
        case .page, .background, .headerFooter, .pageFlow, .searchSharing, .pageVariables,
             .pageInteractions, .canvas:
            nil
        }
    }

    var isPageScope: Bool { pane == nil }

    var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }

    var title: String {
        switch self {
        case .type: "Object"
        case .positionSize: "Position & Size"
        case .layout: "Layout"
        case .typography: "Typography"
        case .fill: "Fill"
        case .borderCorners: "Border & Corners"
        case .shadowEffects: "Shadow & Effects"
        case .stylesStates: "Styles & States"
        case .responsive: "Responsive"
        case .translations: "Translations"
        case .link: "Link"
        case .interactions: "Interactions"
        case .motion: "Motion"
        case .overlay: "Overlay & Conditions"
        case .elementRole: "Element & Role"
        case .nameDescription: "Name & Description"
        case .formAccessibility: "Form Accessibility"
        case .imageText: "Image Text"
        case .page: "Page"
        case .background: "Background"
        case .headerFooter: "Header & Footer"
        case .pageFlow: "Page Flow"
        case .searchSharing: "Search & Sharing"
        case .pageVariables: "Page Variables"
        case .pageInteractions: "Page Interactions"
        case .canvas: "Canvas"
        }
    }

    var systemImage: String {
        switch self {
        case .type: "square.on.square"
        case .positionSize: "arrow.up.left.and.arrow.down.right"
        case .layout: "square.grid.2x2"
        case .typography: "textformat"
        case .fill: "paintpalette"
        case .borderCorners: "square.dashed"
        case .shadowEffects: "shadow"
        case .stylesStates: "swatchpalette"
        case .responsive: "rectangle.3.group"
        case .translations: "globe"
        case .link: "link"
        case .interactions: "cursorarrow.click"
        case .motion: "wind"
        case .overlay: "rectangle.on.rectangle"
        case .elementRole: "chevron.left.forwardslash.chevron.right"
        case .nameDescription: "accessibility"
        case .formAccessibility: "list.bullet.rectangle"
        case .imageText: "text.below.photo"
        case .page: "doc"
        case .background: "paintpalette"
        case .headerFooter: "rectangle.topthird.inset.filled"
        case .pageFlow: "list.number"
        case .searchSharing: "magnifyingglass"
        case .pageVariables: "x.squareroot"
        case .pageInteractions: "cursorarrow.click.2"
        case .canvas: "ruler"
        }
    }

    /// S2 section 2.2: basics open, details closed until the user opens them.
    var defaultExpanded: Bool {
        switch self {
        case .borderCorners, .shadowEffects, .stylesStates, .responsive, .translations,
             .searchSharing, .pageVariables, .pageInteractions, .canvas:
            false
        default:
            true
        }
    }

    /// The disclosure header's accessibility identifier.
    var identifier: String { "inspector.section." + rawValue }
    /// The ScrollViewReader anchor of the section.
    var anchor: String { "section:" + rawValue }

    static var defaultCollapsed: Set<InspectorSectionID> { Set(allCases.filter { !$0.defaultExpanded }) }

    static func sections(in pane: InspectorPane) -> [InspectorSectionID] {
        allCases.filter { $0.pane == pane }
    }

    static var pageSections: [InspectorSectionID] { allCases.filter(\.isPageScope) }

    /// The first Properties section is titled by what the object is.
    static func typeSectionTitle(for kinds: [NodeKind]) -> String {
        guard let first = kinds.first else { return InspectorSectionID.type.title }
        guard kinds.allSatisfy({ $0 == first }) else { return "Mixed Objects" }
        switch first {
        case .text: return "Text"
        case .image: return "Image"
        case .button, .link: return "Button & Link"
        case .form: return "Form"
        case .section: return "Section"
        case .component: return "Component"
        case .frame: return "Frame"
        case .stack: return "Stack"
        case .grid: return "Grid"
        }
    }
}

/// The remembered collapse state of one window, persisted as text in the
/// scene's SceneStorage. Unknown names from a newer build are ignored.
enum InspectorSectionExpansionStorage {
    static let prefix = "v1:"

    static func encode(_ collapsed: Set<InspectorSectionID>) -> String {
        prefix + collapsed.map(\.rawValue).sorted().joined(separator: ",")
    }

    /// nil when nothing was stored yet (use the defaults).
    static func decode(_ text: String) -> Set<InspectorSectionID>? {
        guard text.hasPrefix(prefix) else { return nil }
        let names = text.dropFirst(prefix.count).split(separator: ",")
        return Set(names.compactMap { InspectorSectionID(rawValue: String($0)) })
    }
}

/// A one-shot request to open (without changing the saved preference) and
/// scroll to a section.
struct InspectorSectionRevealRequest: Equatable, Sendable {
    let id: UUID
    let section: InspectorSectionID

    init(section: InspectorSectionID, id: UUID = UUID()) {
        self.id = id
        self.section = section
    }
}

/// What the Inspector is about (S3 plan step 1).
enum InspectorScope: Equatable, Sendable {
    /// No website page (for example while editing an empty component original).
    case none
    /// Nothing selected, Escape, empty canvas or a page row click.
    case page(PageID)
    /// The page Root, edited as Page Background.
    case pageBackground(PageID)
    case object(pageID: PageID, primaryID: NodeID, count: Int)

    var pageID: PageID? {
        switch self {
        case .none: nil
        case .page(let id), .pageBackground(let id): id
        case .object(let pageID, _, _): pageID
        }
    }

    var isPage: Bool { if case .page = self { true } else { false } }
}

/// One crumb of Website > Page > ancestors > object.
struct InspectorBreadcrumbItem: Identifiable, Equatable, Sendable {
    enum Target: Equatable, Sendable {
        case website
        case page(PageID)
        case node(NodeID)
    }

    let target: Target
    let title: String

    var id: String {
        switch target {
        case .website: "website"
        case .page(let id): "page:" + id.description
        case .node(let id): "node:" + id.description
        }
    }
}

enum InspectorBreadcrumb {
    static let websiteTitle = "Website"
    static let maximumDepth = 32

    /// Website > Page > ancestors > primary object. The page Root is the page
    /// itself, so it never appears as its own crumb.
    static func items(page: DocumentPage?, primaryID: NodeID?) -> [InspectorBreadcrumbItem] {
        var items = [InspectorBreadcrumbItem(target: .website, title: websiteTitle)]
        guard let page else { return items }
        items.append(InspectorBreadcrumbItem(target: .page(page.id), title: page.name))
        guard let primaryID else { return items }
        var chain: [DocumentNode] = []
        var seen: Set<NodeID> = []
        var current = page.nodes.first { $0.id == primaryID }
        while let node = current, chain.count < maximumDepth, seen.insert(node.id).inserted {
            chain.append(node)
            guard case .node(let parentID) = node.parent else { break }
            current = page.nodes.first { $0.id == parentID }
        }
        let rootID = PageBackgroundPolicy.root(in: page)?.id
        for node in chain.reversed() where node.id != rootID {
            items.append(InspectorBreadcrumbItem(target: .node(node.id), title: node.name.isEmpty ? "Object" : node.name))
        }
        return items
    }
}

/// Who owns a page's Header or Footer (ADR-0165, lane C3b): the page itself
/// (This page only), the shared site header/footer (Site), or nobody (None).
/// Not used by the views (the Page scope reads `SiteChromeSummary`); kept for
/// the unit tests that pin the per-page and Site resolution (review R16-F3).
enum PageChromeOwnership: Equatable, Sendable {
    case thisPageOnly(NodeID)
    case site
    case none

    var title: String {
        switch self {
        case .thisPageOnly: "This page only"
        case .site: "Site"
        case .none: "None"
        }
    }

    /// The page's own copy only (no document: the Site mode cannot be seen).
    static func resolve(_ role: PageFlowRole, in page: DocumentPage) -> PageChromeOwnership {
        guard role != .body, let node = page.nodes.first(where: { CanonicalPageFlow.role($0) == role }) else {
            return .none
        }
        return .thisPageOnly(node.id)
    }

    /// The page's mode in `document` (`CanonicalSiteChrome.mode`).
    static func resolve(_ role: PageFlowRole, in page: DocumentPage, document: CanonicalDocument) -> PageChromeOwnership {
        guard role != .body else { return .none }
        switch CanonicalSiteChrome.mode(role, page: page, document: document) {
        case .thisPageOnly(let id): return .thisPageOnly(id)
        case .site: return .site
        case .none: return .none
        }
    }
}

/// Read-only summaries the Page scope shows (S3 D1=B: page search settings
/// stay edited in Website Settings).
enum PageScopeSummary {
    /// The page's connected body Sections in flow order.
    static func flowSections(in page: DocumentPage) -> [DocumentNode] {
        let sections = page.nodes.filter { CanonicalPageFlow.role($0) == .body }
        guard let root = PageBackgroundPolicy.root(in: page) else { return sections }
        let ordered = root.childIDs.compactMap { id in sections.first { $0.id == id } }
        return ordered.count == sections.count ? ordered : sections
    }

    static func searchTitle(page: DocumentPage, metadata: WebsiteMetadata?) -> String {
        let entry = metadata?.pages.first { $0.pageID == page.id }
        if let title = entry?.title, !title.isEmpty { return title }
        return "Default (\(page.name))"
    }

    static func searchDescription(page: DocumentPage, metadata: WebsiteMetadata?) -> String {
        let entry = metadata?.pages.first { $0.pageID == page.id }
        if let text = entry?.description, !text.isEmpty { return text }
        if let text = metadata?.defaultDescription, !text.isEmpty { return "Website default" }
        return "None"
    }

    static func allowsIndexing(page: DocumentPage, metadata: WebsiteMetadata?) -> Bool {
        let entry = metadata?.pages.first { $0.pageID == page.id }
        return entry?.allowsIndexing ?? metadata?.allowsIndexing ?? true
    }

    static func roleTitle(_ role: PageRole) -> String {
        switch role {
        case .home: "Home page"
        case .notFound: "Not Found page"
        case .standard: "Page"
        case .componentDefinition: "Component original"
        case .siteChrome: "Site header and footer"
        }
    }
}
