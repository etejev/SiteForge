import AppKit
import SwiftUI

// Lane C2 (Phase C, owner decision 2026-12-01 2:11 PM, design S1): the Navigator
// outline views. Small structs with explicit types keep WorkspaceShellView's
// type-check time bounded. Rows that already exist in WorkspaceShellView
// (NavigatorLayerRow, NavigatorPageRow) are passed in as closures, so their Button,
// label, identifiers, drag/drop and accessibility actions are kept, not re-implemented.

// MARK: - Model glue

extension WorkspaceShellState {
    /// The active page's outline, cached per selection scene and document revision.
    var navigatorOutlineIndex: NavigatorOutlineIndex {
        let targets = layerTargets
        guard let pageID = targets.first?.pageID else { return .empty }
        let document = authoringDocument
        return navigatorOutline.index(targets: targets,
                                      page: document.pages.first { $0.id == pageID },
                                      document: document)
    }

    /// The remembered disclosure of the open document (editor-only, S1 D5).
    var navigatorDisclosure: NavigatorDisclosureState {
        navigatorOutline.disclosure(for: documentSession.document.id)
    }

    func updateNavigatorDisclosure(_ change: (inout NavigatorDisclosureState) -> Void) {
        navigatorOutline.update(documentSession.document.id, change)
    }

    /// Same rule as `layerSearchSummary`: a non-blank query or a type filter.
    var navigatorLayerFilterIsActive: Bool {
        !layerSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || layerKindFilter != nil
    }
}

// MARK: - Row context handed to NavigatorLayerRow

struct NavigatorOutlineRowContext {
    /// Hint for rows other than the primary selection. The primary row keeps the
    /// detailed availability hint; computing it for every row was 2×n drag
    /// destination lookups per render (S1 §1.6).
    static let staticLayerHint = "Press Return to select. Use Up and Down Arrow to traverse objects, Left and Right Arrow to collapse or expand. Drag to move, or use accessible actions to place the selected layer."

    let row: NavigatorOutlineRow
    let displayDepth: Int
    let isExpanded: Bool
    let showsDisclosure: Bool
    /// Flat search/filter results name where the object lives.
    let parentPath: String?
    let showsInsertionMarker: Bool
    let isDropParent: Bool
    let toggle: (_ recursive: Bool) -> Void
    let moveLeft: () -> Void
    let moveRight: () -> Void

    var indent: CGFloat { CGFloat(displayDepth) * 12 }

    /// Spoken before the row's existing "; Parent: …" segment (UI tests split on it).
    var accessibilityOutlineValue: String {
        var parts = ["Level \(displayDepth + 1)"]
        if showsDisclosure {
            parts.append(isExpanded ? "Expanded"
                : "Collapsed, \(row.childCount) \(row.childCount == 1 ? "child" : "children")")
        }
        parts += row.badges.filter { !$0.isInExistingAccessibilityValue }.map(\.text)
        if let parentPath { parts.append("In \(parentPath)") }
        return parts.joined(separator: "; ")
    }
}

// MARK: - Small building blocks

struct NavigatorDisclosureChevron: View {
    let isExpanded: Bool
    let isAvailable: Bool
    let toggle: (_ recursive: Bool) -> Void

    var body: some View {
        if isAvailable {
            Button {
                toggle(NSEvent.modifierFlags.contains(.option))
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 12, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // R17-F1: not a Tab stop (an unlabeled, hidden stop before every row);
            // Expand/Collapse are the row's accessibility actions and Left/Right Arrow.
            .focusable(false)
            .foregroundStyle(.secondary)
            .help(isExpanded ? "Collapse (Option-click collapses everything inside)" : "Expand (Option-click expands everything inside)")
            .accessibilityHidden(true)
        } else {
            Color.clear.frame(width: 12, height: 18).accessibilityHidden(true)
        }
    }
}

/// Indentation and disclosure chevron drawn before an existing Layers row button.
struct NavigatorOutlineLeadingControls: View {
    let context: NavigatorOutlineRowContext?

    var body: some View {
        if let context {
            HStack(spacing: 0) {
                Color.clear.frame(width: context.indent, height: 1).accessibilityHidden(true)
                NavigatorDisclosureChevron(isExpanded: context.isExpanded,
                                           isAvailable: context.showsDisclosure,
                                           toggle: context.toggle)
            }
        }
    }
}

struct NavigatorOutlineBadges: View {
    let badges: [NavigatorBadge]
    var parentPath: String? = nil

    var body: some View {
        HStack(spacing: SiteForgeVisualSystem.microSpacing) {
            if let parentPath {
                Text(parentPath).font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
                    .help("Inside \(parentPath)")
            }
            ForEach(badges, id: \.self) { badge in
                Text(badge.text)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(badge.help)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A virtual Body/Positioned band (S1 D3=a): a header, never a Button, never a
/// `navigator.layer.` identifier (UI tests count those).
struct NavigatorBandRow: View {
    let band: NavigatorBand
    let segment: Int
    let memberCount: Int
    let isExpanded: Bool
    let indent: CGFloat
    let identifierPrefix: String
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: indent, height: 1).accessibilityHidden(true)
            NavigatorDisclosureChevron(isExpanded: isExpanded, isAvailable: true) { _ in toggle() }
            HStack(spacing: SiteForgeVisualSystem.controlInset) {
                Image(systemName: band.symbol).frame(width: 16).foregroundStyle(.secondary)
                Text(band.title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text("\(memberCount)").font(.caption2).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, SiteForgeVisualSystem.controlInset)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
            .onTapGesture { toggle() }
        }
        .help(band.explanation)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(band.title)
        .accessibilityValue("\(isExpanded ? "Expanded" : "Collapsed"); \(memberCount) object\(memberCount == 1 ? "" : "s")")
        .accessibilityHint(band.explanation)
        .accessibilityAddTraits(.isHeader)
        .accessibilityAction(named: isExpanded ? "Collapse" : "Expand") { toggle() }
        .accessibilityIdentifier(segment == 0 ? "\(identifierPrefix).\(band.rawValue)"
                                              : "\(identifierPrefix).\(band.rawValue).\(segment)")
    }
}

/// A collapsible section header (Website, Pages groups, route folders, Elements
/// categories). The whole header is one button; its value says expanded/collapsed.
struct NavigatorSectionHeader: View {
    let title: String
    let identifier: String
    var count: Int? = nil
    var indent: CGFloat = 0
    var uppercased = true
    let isExpanded: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 4) {
                Color.clear.frame(width: indent, height: 1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 12)
                Text(uppercased ? title.uppercased() : title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let count {
                    Text("\(count)").font(.caption2).foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 6)
            .padding(.bottom, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(identifier)
    }
}

/// Elements categories (S1 step 13): collapsible, remembered, always open while searching.
struct NavigatorCollapsibleCategory<Content: View>: View {
    let title: String
    let state: WorkspaceShellState
    @ObservedObject private var store: NavigatorOutlineStore
    let forceExpanded: Bool
    let content: () -> Content

    init(title: String, state: WorkspaceShellState, forceExpanded: Bool,
         @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.state = state
        _store = ObservedObject(wrappedValue: state.navigatorOutline)
        self.forceExpanded = forceExpanded
        self.content = content
    }

    var body: some View {
        let expanded = forceExpanded || !state.navigatorDisclosure.isCategoryCollapsed(title)
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.compactSpacing) {
            NavigatorSectionHeader(title: title,
                                   identifier: "navigator.elements.category." + title.lowercased(),
                                   uppercased: false,
                                   isExpanded: expanded) {
                state.updateNavigatorDisclosure { $0.toggleCategory(title) }
            }
            .disabled(forceExpanded)
            if expanded { content() }
        }
    }
}

/// OD-141 (lane E2U, ADR-0168; Layers now, canvas drill-in later): a component
/// nested inside the selected copy. Activating it keeps the outer copy selected
/// (the inner copy is virtual) and opens Properties at the inner copy, where its
/// values are set for this copy only.
struct NavigatorComponentInnerRow: View {
    @ObservedObject var state: WorkspaceShellState
    let inner: DocumentNode
    let instance: DocumentNode
    let definitionName: String
    let indent: CGFloat

    var body: some View {
        let steps = [inner.id]
        let count = CanonicalComponentPaths.entries(on: instance).filter { $0.key.steps.first == inner.id }.count
        let isScoped = state.componentOverrideSteps(for: instance.id).first == inner.id
        Button { state.editInnerComponent(steps, of: instance.id) } label: {
            HStack {
                Image(systemName: "square.on.square")
                Text(inner.name).lineLimit(1)
                Spacer(minLength: 4)
                Text(count == 0 ? definitionName : "\(definitionName) · \(count) set")
                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(.horizontal, SiteForgeVisualSystem.controlInset).padding(.vertical, 5)
            .padding(.leading, indent)
            .background(isScoped ? Color.accentColor.opacity(0.12) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Inner component \(inner.name), \(definitionName)")
        .accessibilityValue(count == 0 ? "No values set on this copy" : "\(count) value\(count == 1 ? "" : "s") set on this copy")
        .accessibilityHint("Opens Properties to change this inner component's values for this copy only.")
        .accessibilityIdentifier("navigator.componentInner.\(inner.id)")
    }
}

/// Moved unchanged from NavigatorView (ids, labels and values byte-identical); it is
/// now drawn directly under its component instance row (S1 step 5).
struct NavigatorComponentVisibilityRow: View {
    let property: ExposedComponentVisibilityProperty
    let instance: DocumentNode
    let indent: CGFloat

    var body: some View {
        let authored = CanonicalComponentVisibility.overrides(on: instance)[property.id]
        HStack {
            Image(systemName: (authored ?? property.defaultValue) ? "eye" : "eye.slash")
            Text(property.label).lineLimit(1)
            Spacer(minLength: 4)
            Text((authored ?? property.defaultValue) ? "Visible" : "Hidden in instance")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.horizontal, SiteForgeVisualSystem.controlInset).padding(.vertical, 5)
        .padding(.leading, indent)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Component child \(property.label)")
        .accessibilityValue("\((authored ?? property.defaultValue) ? "Visible" : "Hidden"); \(authored == nil ? "definition default" : "instance override")")
        .accessibilityHint("Select the instance and use Content to show, hide, or reset this child.")
        .accessibilityIdentifier("navigator.componentVisibility.\(property.id)")
    }
}

// MARK: - Context menu items (existing typed commands only)

/// Appended to NavigatorLayerContextMenu and used by the Pages-tab outline rows.
/// Select Parent and Show/Hide use existing selection and responsive-visibility
/// commands; Expand/Collapse is editor-only disclosure state. Lock/Unlock uses
/// lane C4's typed layer command (`commitLayerEdit`, one history entry).
struct NavigatorOutlineMenuItems: View {
    let target: SelectionTargetSnapshot
    @ObservedObject var state: WorkspaceShellState
    /// R6-F6: the outline the Expand/Collapse items act on (Pages rows pass `.pages`).
    var surface: NavigatorOutlineSurface = .layers

    private var visibilityTitle: String {
        let scope = state.selectionState.orderedIDs.contains(target.id) && state.selectionState.count > 1
            ? "Selection" : ""
        let verb = target.isVisible ? "Hide" : "Show"
        return scope.isEmpty ? "\(verb) at \(state.viewportPreset.title)"
            : "\(verb) \(scope) at \(state.viewportPreset.title)"
    }

    var body: some View {
        let index = state.navigatorOutlineIndex
        let row = index.row(target.id)
        Button("Select Parent") {
            if let parentID = row?.outlineParentID { state.selectLayer(parentID) }
        }
        .disabled(row?.outlineParentID == nil)
        if let row, row.hasChildren {
            let expanded = state.navigatorDisclosure.isExpanded(row, on: index.pageID, surface: surface)
            Button(expanded ? "Collapse" : "Expand") {
                state.updateNavigatorDisclosure { $0.toggle(row, recursive: false, in: index, surface: surface) }
            }
            Button(expanded ? "Collapse All Inside" : "Expand All Inside") {
                state.updateNavigatorDisclosure { $0.toggle(row, recursive: true, in: index, surface: surface) }
            }
        }
        Divider()
        Button(visibilityTitle) {
            if !state.selectionState.orderedIDs.contains(target.id) { state.selectLayer(target.id) }
            _ = state.commitResponsiveVisibility(!target.isVisible, provenance: .pointer)
        }
        .disabled(target.isStructuralRoot || target.isLocked)
        // Lane E1U (C4 `renameNode`, ADR-0166 `layer.rename`; no shortcut, D-REG-b A):
        // Rename… opens the Rename Layer sheet; refusals are the registry's reasons.
        let renameAvailability = state.layerRenameAvailability(target)
        Button("Rename…") { _ = state.requestLayerRename(target) }
            .disabled(!renameAvailability.isEnabled)
            .help(renameAvailability.disabledReason ?? "Renames this layer.")
            .accessibilityIdentifier("navigator.outline.menu.rename")
        // Lane C4: Lock/Unlock (typed layer command, one history entry). Refusals
        // (navigation links, page structure, shared content not used here) are announced.
        // R6-F12 / R7-F12 (lane F2): the Selection menu's rule (Unlock only when every
        // selected object is locked) and its refusal reason up front, not after the click.
        let lockIDs = state.selectionState.orderedIDs.contains(target.id) ? state.selectionState.orderedIDs : [target.id]
        let locks = state.selectionState.orderedIDs.contains(target.id) ? !state.selectionIsLocked : !target.isLocked
        let lockRefusal = LayerCommandRegistry.lockRefusal(nodeIDs: lockIDs, locked: locks, pageID: target.pageID,
                                                           in: state.authoringDocument)
        Button(locks ? "Lock" : "Unlock") {
            state.commitLayerEdit(.setLocked(lockIDs, locked: locks), pageID: target.pageID)
        }
        .disabled(lockRefusal != nil)
        .help(lockRefusal ?? (locks ? "Locks this layer." : "Unlocks this layer."))
        .accessibilityIdentifier("navigator.outline.menu.lock")
    }
}

// MARK: - Layers tab

private struct NavigatorLayersEntry: Identifiable {
    enum Content {
        case band(NavigatorBand, segment: Int, memberCount: Int, isExpanded: Bool)
        case node(NavigatorOutlineRowContext)
        case componentChild(ExposedComponentVisibilityProperty, instance: DocumentNode, indent: CGFloat)
        /// OD-141 (lane E2U): a component nested in the selected copy.
        case componentInner(DocumentNode, instance: DocumentNode, definitionName: String, indent: CGFloat)
    }

    let id: String
    let content: Content
}

/// Replaces the body of the Layers ScrollView in NavigatorView. Tree when no search
/// or type filter is active (all expanded by default, S1 D6=a); flat results with a
/// parent-path caption while filtering (S1 §2.1 principle 6).
struct NavigatorLayersOutlineList<Row: View>: View {
    @ObservedObject var state: WorkspaceShellState
    @ObservedObject var store: NavigatorOutlineStore
    let row: (NavigatorOutlineRowContext) -> Row

    init(state: WorkspaceShellState, store: NavigatorOutlineStore,
         @ViewBuilder row: @escaping (NavigatorOutlineRowContext) -> Row) {
        _state = ObservedObject(wrappedValue: state)
        _store = ObservedObject(wrappedValue: store)
        self.row = row
    }

    var body: some View {
        let index = state.navigatorOutlineIndex
        let filtered: [SelectionTargetSnapshot]? = state.navigatorLayerFilterIsActive ? state.filteredLayerTargets : nil
        let entries = makeEntries(index: index, filtered: filtered)
        let showsShowSelected = showSelectedIsNeeded(filtered: filtered, index: index)
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: SiteForgeVisualSystem.microSpacing) {
                    if filtered?.isEmpty ?? index.rows.isEmpty {
                        ContentUnavailableView.search(text: state.layerSearchText)
                            .accessibilityIdentifier("navigator.layers.search.empty")
                    }
                    if showsShowSelected {
                        Button("Show Selected Layer") { state.clearLayerFilters() }
                            .accessibilityIdentifier("navigator.layers.search.showSelected")
                    }
                    ForEach(entries) { entry in
                        entryView(entry)
                    }
                }
            }
            .accessibilityLabel("Layers navigator")
            .accessibilityIdentifier("navigator.layers.list")
            .onAppear {
                reveal(state.selectionState.primaryID, proxy: proxy)
            }
            .onChange(of: state.selectionState.primaryID) { _, id in
                reveal(id, proxy: proxy)
            }
        }
    }

    @ViewBuilder
    private func entryView(_ entry: NavigatorLayersEntry) -> some View {
        switch entry.content {
        case .band(let band, let segment, let memberCount, let isExpanded):
            NavigatorBandRow(band: band, segment: segment, memberCount: memberCount, isExpanded: isExpanded,
                             indent: 0, identifierPrefix: "navigator.layers.band") {
                let pageID = state.navigatorOutlineIndex.pageID
                state.updateNavigatorDisclosure { $0.toggleBand(band, on: pageID) }
            }
        case .node(let context):
            row(context).id(entry.id)
        case .componentChild(let property, let instance, let indent):
            NavigatorComponentVisibilityRow(property: property, instance: instance, indent: indent)
        case .componentInner(let inner, let instance, let definitionName, let indent):
            NavigatorComponentInnerRow(state: state, inner: inner, instance: instance,
                                       definitionName: definitionName, indent: indent)
        }
    }

    /// Original rule: the primary selection is a Layers row the filter hides.
    private func showSelectedIsNeeded(filtered: [SelectionTargetSnapshot]?, index: NavigatorOutlineIndex) -> Bool {
        guard let filtered, let primaryID = state.selectionState.primaryID, index.contains(primaryID) else { return false }
        return !filtered.contains { $0.id == primaryID }
    }

    /// Reveal-to-selection on every selection path (canvas, keyboard, Quick Open,
    /// Components/Assets reveal): open the ancestors, then scroll on the next turn.
    private func reveal(_ id: NodeID?, proxy: ScrollViewProxy) {
        guard let id else { return }
        let index = state.navigatorOutlineIndex
        guard index.contains(id) else { return }
        let shell = state
        shell.updateNavigatorDisclosure { $0.reveal(id, in: index) }
        Task { @MainActor in
            await Task.yield()
            guard shell.selectionState.primaryID == id else { return }
            proxy.scrollTo(id.description)
        }
    }

    private func makeEntries(index: NavigatorOutlineIndex, filtered: [SelectionTargetSnapshot]?) -> [NavigatorLayersEntry] {
        let pageID = index.pageID
        let disclosure = state.navigatorDisclosure
        let preview = state.activeDragDropPreview
        let markerID = preview.flatMap { index.rowID(atCanonical: $0.destination) }
        let dropParentID = preview.flatMap { NavigatorOutlineIndex.dropParentID(for: $0.destination) }
        let instance = state.selectedComponent
        let properties: [ExposedComponentVisibilityProperty] = instance == nil ? [] : state.componentVisibilityProperties
        // OD-141 (lane E2U): the components nested one level inside the selected copy.
        let definitions = state.componentDefinitions
        var innerCopies: [(node: DocumentNode, definitionName: String)] = []
        if let instance, let definitionID = CanonicalComponentReference.definitionID(for: instance),
           let definition = definitions.first(where: { $0.id == definitionID }) {
            for node in definition.nodes where node.kind == .component {
                let innerDefinitionID = CanonicalComponentReference.definitionID(for: node)
                let name = definitions.first(where: { $0.id == innerDefinitionID })?.name ?? "Missing component"
                innerCopies.append((node: node, definitionName: name))
            }
        }
        var entries: [NavigatorLayersEntry] = []
        entries.reserveCapacity(index.rows.count + properties.count + 4)
        var placedComponentRows = false

        func appendComponentRows(indent: CGFloat) {
            guard let instance, !placedComponentRows else { return }
            placedComponentRows = true
            for property in properties {
                entries.append(NavigatorLayersEntry(id: "component.\(property.id)",
                    content: .componentChild(property, instance: instance, indent: indent)))
            }
            for inner in innerCopies {
                entries.append(NavigatorLayersEntry(id: "component.inner.\(inner.node.id)",
                    content: .componentInner(inner.node, instance: instance, definitionName: inner.definitionName, indent: indent)))
            }
        }

        func context(_ row: NavigatorOutlineRow, depth: Int, isExpanded: Bool, tree: Bool) -> NavigatorOutlineRowContext {
            NavigatorOutlineRowContext(
                row: row,
                displayDepth: depth,
                isExpanded: isExpanded,
                showsDisclosure: tree && row.hasChildren,
                parentPath: tree ? nil : index.parentPath(of: row.id),
                showsInsertionMarker: markerID == row.id,
                isDropParent: dropParentID == row.id,
                toggle: { recursive in
                    state.updateNavigatorDisclosure { $0.toggle(row, recursive: recursive, in: index, surface: .layers) }
                },
                moveLeft: {
                    if tree && row.hasChildren && isExpanded {
                        state.updateNavigatorDisclosure { $0.setExpanded(false, rows: [row], on: pageID, surface: .layers) }
                    } else if let parentID = row.outlineParentID {
                        state.selectLayer(parentID)
                    }
                },
                moveRight: {
                    guard tree, row.hasChildren else { return }
                    if !isExpanded {
                        state.updateNavigatorDisclosure { $0.setExpanded(true, rows: [row], on: pageID, surface: .layers) }
                    } else if let childID = index.firstChildID(of: row.id) {
                        state.selectLayer(childID)
                    }
                }
            )
        }

        if let filtered {
            for target in filtered {
                guard let row = index.row(target.id) else { continue }
                entries.append(NavigatorLayersEntry(id: row.id.description,
                    content: .node(context(row, depth: 0, isExpanded: false, tree: false))))
                if row.id == instance?.id { appendComponentRows(indent: 12) }
            }
        } else {
            let items = index.visibleItems(
                isExpanded: { disclosure.isExpanded($0, on: pageID, surface: .layers) },
                isBandExpanded: { !disclosure.isBandCollapsed($0, on: pageID) }
            )
            for item in items {
                switch item {
                case .band(let band, let segment, let memberCount, let isExpanded):
                    entries.append(NavigatorLayersEntry(id: item.id,
                        content: .band(band, segment: segment, memberCount: memberCount, isExpanded: isExpanded)))
                case .node(let row, let isExpanded):
                    entries.append(NavigatorLayersEntry(id: item.id,
                        content: .node(context(row, depth: row.depth, isExpanded: isExpanded, tree: true))))
                    if row.id == instance?.id { appendComponentRows(indent: CGFloat(row.depth + 1) * 12 + 12) }
                }
            }
        }
        // The instance is not in the visible rows (collapsed parent or filtered
        // out): keep its child rows at the end, as before.
        appendComponentRows(indent: 0)
        return entries
    }
}

// MARK: - Pages tab source list

enum NavigatorSiteAction: String, CaseIterable {
    case settings, languages, collections

    var title: String {
        switch self {
        case .settings: "Website Settings…"
        case .languages: "Languages…"
        case .collections: "Collections…"
        }
    }

    var symbol: String {
        switch self {
        case .settings: "gearshape"
        case .languages: "globe"
        case .collections: "tablecells"
        }
    }

    var accessibilityIdentifier: String { "navigator.site." + rawValue }
}

struct NavigatorSiteActionRow: View {
    let action: NavigatorSiteAction
    let detail: String?
    let isEnabled: Bool
    let perform: () -> Void

    var body: some View {
        Button(action: perform) {
            HStack(spacing: 9) {
                Color.clear.frame(width: 12, height: 1)
                Image(systemName: action.symbol).frame(width: 16).foregroundStyle(.secondary)
                Text(action.title).lineLimit(1)
                Spacer(minLength: 4)
                if let detail {
                    Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(SiteForgeRowSurface(selected: false))
        .disabled(!isEnabled)
        .accessibilityLabel(action.title)
        .accessibilityValue(detail ?? "")
        .accessibilityIdentifier(action.accessibilityIdentifier)
    }
}

/// A page row from NavigatorView with its indentation, disclosure chevron and an
/// optional template caption.
struct NavigatorPageDisclosureRow<PageRow: View>: View {
    let page: DocumentPage
    let depth: Int
    let isExpanded: Bool
    let caption: String?
    let toggle: (_ recursive: Bool) -> Void
    let content: PageRow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Color.clear.frame(width: CGFloat(depth) * 12, height: 1).accessibilityHidden(true)
                NavigatorDisclosureChevron(isExpanded: isExpanded, isAvailable: true, toggle: toggle)
                content
            }
            if let caption {
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.leading, CGFloat(depth) * 12 + 21)
                    .padding(.bottom, 2)
                    .accessibilityIdentifier("navigator.pages.template." + page.id.description)
            }
        }
    }
}

/// An object row inside the active page in the Pages tab (S1 D1=a). Its id prefix is
/// `navigator.outline.node.` so the Layers UI-test queries never see it.
struct NavigatorEmbeddedLayerRow: View {
    let row: NavigatorOutlineRow
    let depth: Int
    let isExpanded: Bool
    let isSelected: Bool
    let containsSelection: Bool
    let state: WorkspaceShellState
    let toggle: (_ recursive: Bool) -> Void

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: CGFloat(depth) * 12, height: 1).accessibilityHidden(true)
            NavigatorDisclosureChevron(isExpanded: isExpanded, isAvailable: row.hasChildren, toggle: toggle)
            Button {
                let flags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
                let modifier: SelectionPointerModifier = flags.contains(.command)
                    ? .toggle : flags.contains(.shift) ? .add : .replace
                state.selectLayer(row.id, modifier: modifier)
            } label: {
                HStack(spacing: SiteForgeVisualSystem.controlInset) {
                    Image(systemName: row.symbol).frame(width: 16).foregroundStyle(.secondary)
                    Text(row.target.name).lineLimit(1)
                    Spacer(minLength: 4)
                    if containsSelection && !isSelected {
                        Circle().fill(Color.accentColor).frame(width: 5, height: 5)
                            .help("Contains the selection")
                            .accessibilityHidden(true)
                    }
                    NavigatorOutlineBadges(badges: row.badges)
                }
                .padding(.horizontal, SiteForgeVisualSystem.controlInset)
                .padding(.vertical, 3)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(SiteForgeRowSurface(selected: isSelected))
            .accessibilityLabel(row.target.name)
            .accessibilityValue(outlineAccessibilityValue)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("navigator.outline.node." + row.id.description)
            .accessibilityActions {
                if row.hasChildren {
                    Button(isExpanded ? "Collapse" : "Expand") { toggle(false) }
                }
            }
            .contextMenu {
                NavigatorOutlineMenuItems(target: row.target, state: state, surface: .pages)
            }
        }
    }

    private var outlineAccessibilityValue: String {
        var parts = ["Level \(depth)"]
        if row.hasChildren { parts.append(isExpanded ? "Expanded" : "Collapsed") }
        parts += row.badges.map(\.text)
        if containsSelection && !isSelected { parts.append("Contains the selection") }
        parts.append(isSelected ? "Selected" : "Not selected")
        return parts.joined(separator: "; ")
    }
}

private struct NavigatorPagesEntry: Identifiable {
    enum Content {
        case header(title: String, identifier: String, key: String, count: Int?, indent: CGFloat, isExpanded: Bool)
        case siteAction(NavigatorSiteAction, detail: String?, isEnabled: Bool)
        case flatPage(DocumentPage)
        case page(DocumentPage, depth: Int, isExpanded: Bool, caption: String?)
        case band(NavigatorBand, segment: Int, memberCount: Int, isExpanded: Bool, indent: CGFloat)
        case node(NavigatorOutlineRow, depth: Int, isExpanded: Bool, isSelected: Bool, containsSelection: Bool)
    }

    let id: String
    let content: Content
}

/// Replaces `ForEach(state.filteredPages) { NavigatorPageRow }` in NavigatorView:
/// Website section → Pages (Home pinned, pages, virtual route folders) → Collection
/// Templates → Utility; the active page discloses its bands and objects inline.
/// While searching it stays the flat result list it was.
struct NavigatorPagesSourceList<PageRow: View>: View {
    @ObservedObject var state: WorkspaceShellState
    @ObservedObject var store: NavigatorOutlineStore
    @ObservedObject private var features = FeatureFlagStore.shared
    let pageRow: (DocumentPage) -> PageRow

    init(state: WorkspaceShellState, store: NavigatorOutlineStore,
         @ViewBuilder pageRow: @escaping (DocumentPage) -> PageRow) {
        _state = ObservedObject(wrappedValue: state)
        _store = ObservedObject(wrappedValue: store)
        self.pageRow = pageRow
    }

    var body: some View {
        ForEach(makeEntries()) { entry in
            entryView(entry)
        }
    }

    @ViewBuilder
    private func entryView(_ entry: NavigatorPagesEntry) -> some View {
        switch entry.content {
        case .header(let title, let identifier, let key, let count, let indent, let isExpanded):
            NavigatorSectionHeader(title: title, identifier: identifier, count: count, indent: indent,
                                   isExpanded: isExpanded) {
                state.updateNavigatorDisclosure { $0.toggleGroup(key) }
            }
        case .siteAction(let action, let detail, let isEnabled):
            NavigatorSiteActionRow(action: action, detail: detail, isEnabled: isEnabled) { perform(action) }
        case .flatPage(let page):
            pageRow(page)
        case .page(let page, let depth, let isExpanded, let caption):
            NavigatorPageDisclosureRow(page: page, depth: depth, isExpanded: isExpanded, caption: caption,
                                       toggle: { _ in togglePage(page) }, content: pageRow(page))
        case .band(let band, let segment, let memberCount, let isExpanded, let indent):
            NavigatorBandRow(band: band, segment: segment, memberCount: memberCount, isExpanded: isExpanded,
                             indent: indent, identifierPrefix: "navigator.outline.band") {
                let pageID = state.navigatorOutlineIndex.pageID
                state.updateNavigatorDisclosure { $0.toggleBand(band, on: pageID) }
            }
        case .node(let row, let depth, let isExpanded, let isSelected, let containsSelection):
            NavigatorEmbeddedLayerRow(row: row, depth: depth, isExpanded: isExpanded, isSelected: isSelected,
                                      containsSelection: containsSelection, state: state) { recursive in
                let index = state.navigatorOutlineIndex
                state.updateNavigatorDisclosure { $0.toggle(row, recursive: recursive, in: index, surface: .pages) }
            }
        }
    }

    private func perform(_ action: NavigatorSiteAction) {
        switch action {
        case .settings: state.presentWebsiteSettings()
        case .languages: state.presentLanguagesEditor()
        case .collections: state.presentCollectionsEditor()
        }
    }

    /// Only the active page has a selection scene, so only it discloses its contents.
    /// The chevron of another page opens that page (selection is navigation).
    private func togglePage(_ page: DocumentPage) {
        if state.effectiveSelectedPageID == page.id {
            state.updateNavigatorDisclosure { $0.togglePage(page.id) }
        } else {
            state.selectPage(page.id)
            if state.navigatorDisclosure.isPageCollapsed(page.id) { state.updateNavigatorDisclosure { $0.togglePage(page.id) } }
        }
    }

    private func makeEntries() -> [NavigatorPagesEntry] {
        if !state.pageSearchText.isEmpty {
            return state.filteredPages.map { NavigatorPagesEntry(id: "page." + $0.id.description, content: .flatPage($0)) }
        }
        let document = state.authoringDocument
        let disclosure = state.navigatorDisclosure
        var entries: [NavigatorPagesEntry] = []

        let siteExpanded = !disclosure.isGroupCollapsed("site")
        entries.append(NavigatorPagesEntry(id: "site", content: .header(title: "Website", identifier: "navigator.site",
            key: "site", count: nil, indent: 0, isExpanded: siteExpanded)))
        if siteExpanded {
            entries.append(NavigatorPagesEntry(id: "site.settings", content: .siteAction(.settings, detail: nil,
                isEnabled: state.websiteSettingsIdentity != nil)))
            if features.isEnabled(.siteLanguages) {
                let count = document.localization?.locales.count ?? 0
                entries.append(NavigatorPagesEntry(id: "site.languages", content: .siteAction(.languages,
                    detail: count > 0 ? "\(count)" : nil, isEnabled: state.canEditLanguages)))
            }
            let collections = document.collections.count
            entries.append(NavigatorPagesEntry(id: "site.collections", content: .siteAction(.collections,
                detail: collections > 0 ? "\(collections)" : nil, isEnabled: state.canEditCollections)))
        }

        let grouped = store.pageGroups(for: document)
        let activePageID = state.effectiveSelectedPageID
        for group in grouped.groups {
            let expanded = !disclosure.isGroupCollapsed(group.kind.disclosureKey)
            entries.append(NavigatorPagesEntry(id: "group." + group.id, content: .header(title: group.kind.title,
                identifier: group.kind.accessibilityIdentifier, key: group.kind.disclosureKey,
                count: group.pageCount, indent: 0, isExpanded: expanded)))
            guard expanded else { continue }
            for item in group.items {
                switch item {
                case .page(let pageID):
                    guard let page = grouped.pagesByID[pageID] else { continue }
                    appendPage(page, depth: 0, activePageID: activePageID, captions: grouped.templateCaptions,
                               disclosure: disclosure, into: &entries)
                case .folder(let folder):
                    let folderExpanded = !disclosure.isGroupCollapsed(folder.id)
                    entries.append(NavigatorPagesEntry(id: item.id, content: .header(title: folder.title,
                        identifier: folder.accessibilityIdentifier, key: folder.id, count: folder.pageIDs.count,
                        indent: 0, isExpanded: folderExpanded)))
                    guard folderExpanded else { continue }
                    for pageID in folder.pageIDs {
                        guard let page = grouped.pagesByID[pageID] else { continue }
                        appendPage(page, depth: 1, activePageID: activePageID, captions: grouped.templateCaptions,
                                   disclosure: disclosure, into: &entries)
                    }
                }
            }
        }
        return entries
    }

    private func appendPage(_ page: DocumentPage, depth: Int, activePageID: PageID?, captions: [PageID: String],
                            disclosure: NavigatorDisclosureState, into entries: inout [NavigatorPagesEntry]) {
        let isActive = page.id == activePageID
        let index = isActive ? state.navigatorOutlineIndex : .empty
        let showsOutline = isActive && index.pageID == page.id && !disclosure.isPageCollapsed(page.id)
        entries.append(NavigatorPagesEntry(id: "page." + page.id.description,
            content: .page(page, depth: depth, isExpanded: showsOutline, caption: captions[page.id])))
        guard showsOutline else { return }
        let selected = Set(state.selectionState.orderedIDs)
        let containing = state.selectionState.primaryID.map { Set(index.ancestors(of: $0)) } ?? []
        let items = index.visibleItems(
            isExpanded: { disclosure.isExpanded($0, on: page.id, surface: .pages) },
            isBandExpanded: { !disclosure.isBandCollapsed($0, on: page.id) }
        )
        let base = depth + 1
        for item in items {
            switch item {
            case .band(let band, let segment, let memberCount, let isExpanded):
                entries.append(NavigatorPagesEntry(id: "outline." + item.id, content: .band(band, segment: segment,
                    memberCount: memberCount, isExpanded: isExpanded, indent: CGFloat(base) * 12)))
            case .node(let row, let isExpanded):
                // Rows under a virtual band sit one level deeper than the band.
                let bandOffset = index.showsBands && row.band?.isVirtual == true ? 1 : 0
                entries.append(NavigatorPagesEntry(id: "outline." + item.id, content: .node(row,
                    depth: base + bandOffset + row.depth, isExpanded: isExpanded,
                    isSelected: selected.contains(row.id), containsSelection: containing.contains(row.id))))
            }
        }
    }
}
