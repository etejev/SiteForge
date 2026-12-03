import AppKit
import SwiftUI

// Phase C1 (owner 2026-12-01 2:11 PM EST; S2 plan steps 2 and 9, S3 plan
// steps 2 and 7): the generic collapsible Inspector section, the scope header
// with its breakpoint chip and clickable breadcrumb, and the per-window
// persistence of collapsed sections. Presentation only: collapsing never
// cancels or commits a draft by itself; WorkspaceShellState.setInspectorSection
// runs the shared commit gate before a section leaves the view tree.

/// One collapsible section. The header is a real Button (pointer, Space/Return
/// and VoiceOver), carries the heading trait so the rotor steps through
/// sections, and shows a set-value dot plus a one-line summary when collapsed.
struct InspectorSection<Content: View>: View {
    @ObservedObject var state: WorkspaceShellState
    let section: InspectorSectionID
    let title: String?
    let summary: String?
    let hasAuthoredValues: Bool
    /// R11-F4 (lane E3U): an optional control beside the header button (e.g.
    /// a copy's Reset to Original), reachable while the section is collapsed.
    let accessory: AnyView?
    let content: () -> Content

    init(state: WorkspaceShellState, section: InspectorSectionID, title: String? = nil, summary: String? = nil,
         hasAuthoredValues: Bool = false, accessory: AnyView? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.state = state
        self.section = section
        self.title = title
        self.summary = summary
        self.hasAuthoredValues = hasAuthoredValues
        self.accessory = accessory
        self.content = content
    }

    var body: some View {
        let expanded = state.isInspectorSectionExpanded(section)
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
            if let accessory {
                HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                    header(expanded: expanded)
                    accessory
                }
            } else {
                header(expanded: expanded)
            }
            if expanded {
                Divider().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
                    content()
                }
                .groupBoxStyle(InspectorNestedGroupStyle())
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SiteForgeInspectorSectionSurface())
        .accessibilityElement(children: .contain)
        .id(section.anchor)
    }

    private func header(expanded: Bool) -> InspectorSectionHeader {
        InspectorSectionHeader(state: state, section: section, title: title ?? section.title,
                               summary: summary, hasAuthoredValues: hasAuthoredValues, expanded: expanded)
    }
}

private struct InspectorSectionHeader: View {
    @ObservedObject var state: WorkspaceShellState
    let section: InspectorSectionID
    let title: String
    let summary: String?
    let hasAuthoredValues: Bool
    let expanded: Bool

    private var collapsedSummary: String? {
        guard !expanded, let summary, !summary.isEmpty else { return nil }
        return summary
    }

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                    .font(.caption.weight(.semibold))
                    .frame(width: 12)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                if !expanded && hasAuthoredValues {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 4)
                if let collapsedSummary {
                    Text(collapsedSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(collapsedSummary ?? title)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Show or hide this section. Option-click shows or hides every section here.")
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(section.identifier)
    }

    private var accessibilityTitle: String {
        var parts = [title]
        if !expanded && hasAuthoredValues { parts.append("has set values") }
        if let collapsedSummary { parts.append(collapsedSummary) }
        return parts.joined(separator: ", ")
    }

    private func toggle() {
        let group = section.pane.map { InspectorSectionID.sections(in: $0) } ?? InspectorSectionID.pageSections
        if NSEvent.modifierFlags.contains(.option) {
            _ = state.setInspectorSections(group, expanded: !expanded)
        } else {
            _ = state.setInspectorSection(section, expanded: !expanded)
        }
    }
}

/// Group boxes inside a section are sub-headings, not nested cards.
struct InspectorNestedGroupStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.compactSpacing) {
            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            configuration.content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Scope header: kind icon, name, kind/owner line, breakpoint chip and the
/// clickable breadcrumb. Shown for objects and for the Page scope.
struct InspectorScopeHeader: View {
    @ObservedObject var state: WorkspaceShellState
    let title: String
    let kindTitle: String
    let systemImage: String
    let ownerLine: String?

    init(state: WorkspaceShellState, title: String, kindTitle: String, systemImage: String, ownerLine: String? = nil) {
        self.state = state
        self.title = title
        self.kindTitle = kindTitle
        self.systemImage = systemImage
        self.ownerLine = ownerLine
    }

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    private var palette: SiteForgeChromePalette { .init(scheme: scheme, contrast: contrast) }

    var body: some View {
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.compactSpacing) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: systemImage)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.accent)
                    .frame(width: 26, height: 26)
                    .background(palette.selected, in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("inspector.scope.title")
                    Text(kindTitle)
                        .font(.caption)
                        .foregroundStyle(palette.quiet)
                        .accessibilityIdentifier("inspector.scope.kind")
                }
                Spacer(minLength: 4)
                InspectorBreakpointChip(state: state)
            }
            if let ownerLine {
                Text(ownerLine)
                    .font(.caption)
                    .foregroundStyle(palette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("inspector.scope.owner")
            }
            InspectorLayerNameField(state: state)
            InspectorBreadcrumbBar(state: state)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("inspector.scope.header")
    }
}

/// LANE-PD-C3b remaining work (C4 `renameNode`, lane E1U): the selected
/// object's name, editable in the scope header. Commits on Return or when
/// focus leaves (one history entry); a refusal keeps the stored name and is
/// announced by `commitLayerEdit`. Shown for one selected object only.
/// R5-F4 / R7-F11 / R9-F7 (lane F2): the draft belongs to the object it was
/// typed for (`editedTarget`). When the selection changes, or the field goes
/// away, before focus leaves, the typed name is committed to THAT object
/// instead of being dropped. Save, Preview and context changes
/// (`editCommitRequests`) commit it too; actions that need clean editors are
/// paused while a rename is pending, like the other Inspector drafts.
struct InspectorLayerNameField: View {
    @ObservedObject var state: WorkspaceShellState
    @State private var draft = ""
    @State private var editedTarget: SelectionTargetSnapshot?
    @FocusState private var isFocused: Bool

    var body: some View {
        if !state.isInspectingPageBackground, let target = state.renamableSelectionTarget {
            let availability = state.layerRenameAvailability(target)
            TextField("Name", text: $draft)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .focused($isFocused)
                .focusedValue(\.siteforgeNativeTextEditor, true)
                .disabled(!availability.isEnabled)
                .help(availability.disabledReason ?? "The object's name in Layers and Quick Open.")
                .accessibilityLabel("Name")
                .accessibilityIdentifier("inspector.scope.name")
                .onSubmit { commitEdited() }
                .onChange(of: isFocused) { _, focused in
                    if !focused { commitEdited() }
                }
                .onChange(of: target) { _, newTarget in follow(newTarget) }
                .onReceive(state.editCommitRequests) { request in handle(request) }
                .onAppear { sync(target) }
                .onDisappear { commitEdited() }
        }
    }

    /// A non-empty typed name that differs from the edited object's name.
    private var hasPendingRename: Bool {
        guard let edited = editedTarget else { return false }
        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty && name != edited.name
    }

    private func sync(_ target: SelectionTargetSnapshot) {
        draft = target.name
        editedTarget = target
    }

    /// Another object: commit the previous object's typed name first. The
    /// same object (its name or geometry changed): keep typing, refresh the
    /// snapshot so a later commit compares with the current name.
    private func follow(_ newTarget: SelectionTargetSnapshot) {
        if editedTarget?.id != newTarget.id {
            commitEdited()
            sync(newTarget)
        } else if isFocused {
            editedTarget = newTarget
        } else {
            sync(newTarget)
        }
    }

    private func handle(_ request: WorkspaceEditCommitRequest) {
        guard request.isAccepted, hasPendingRename else { return }
        if request.requiresCleanEditors {
            request.reject()
            return
        }
        commitEdited()
    }

    private func commitEdited() {
        guard let edited = editedTarget else { return }
        guard hasPendingRename else {
            draft = edited.name
            return
        }
        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !state.commitLayerEdit(.rename(edited.id, name: name), pageID: edited.pageID) { draft = edited.name }
    }
}

/// The current screen size. Keeps the `inspector.layout.breakpoint`
/// identifier and its visible text (the preset title).
struct InspectorBreakpointChip: View {
    @ObservedObject var state: WorkspaceShellState
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    private var palette: SiteForgeChromePalette { .init(scheme: scheme, contrast: contrast) }

    var body: some View {
        let preset = state.viewportPreset
        let overrides = preset != .desktop
        Text(preset.title)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(overrides ? palette.accent : palette.quiet)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(overrides ? palette.selected : palette.raised))
            .overlay(Capsule().strokeBorder(palette.line).allowsHitTesting(false))
            .help(overrides ? "\(preset.title): edits here override Desktop at this screen size."
                : "Desktop: edits apply at every screen size that has no override.")
            .accessibilityValue(overrides ? "Edits override Desktop at this screen size" : "Edits apply at every screen size without an override")
            .accessibilityIdentifier("inspector.layout.breakpoint")
    }
}

/// Website > Page > ancestors > object; every crumb but the current one is
/// a button (Website opens Website Settings, Page shows the Page scope).
struct InspectorBreadcrumbBar: View {
    @ObservedObject var state: WorkspaceShellState

    var body: some View {
        let items = state.inspectorBreadcrumb
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 3) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    InspectorBreadcrumbCrumb(state: state, item: item, index: index, isCurrent: index == items.count - 1)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Inspector path")
        .accessibilityIdentifier("inspector.scope.breadcrumb")
    }
}

private struct InspectorBreadcrumbCrumb: View {
    @ObservedObject var state: WorkspaceShellState
    let item: InspectorBreadcrumbItem
    let index: Int
    let isCurrent: Bool

    private var isEnabled: Bool {
        switch item.target {
        case .website: state.websiteSettingsIdentity != nil
        case .page, .node: !isCurrent
        }
    }

    private var hint: String {
        switch item.target {
        case .website: "Opens Website Settings."
        case .page: "Shows this page's settings in the Inspector."
        case .node: "Selects this object."
        }
    }

    var body: some View {
        Button(item.title) { state.selectInspectorBreadcrumb(item) }
            .buttonStyle(.plain)
            .font(.caption.weight(isCurrent ? .semibold : .regular))
            .foregroundStyle(isCurrent ? Color.primary : Color.secondary)
            .lineLimit(1)
            .fixedSize()
            .disabled(!isEnabled)
            .accessibilityHint(hint)
            .accessibilityIdentifier("inspector.scope.crumb.\(index)")
    }
}

/// UI-test launches open every section unless a test asks for the shipping
/// defaults, so existing journeys keep reaching controls that ship collapsed.
enum InspectorSectionLaunchPolicy {
    static let productionSectionsFlag = "-SiteForgeInspectorProductionSections"

    static func expandsEverySection(composition: DebugTestComposition = .current()) -> Bool {
        composition.boolValue(after: "-SiteForgeUITestMode") == true
            && composition.boolValue(after: productionSectionsFlag) != true
    }
}

/// Restores and saves this window's collapsed sections (SceneStorage is
/// per window). Attach once to the Inspector.
struct InspectorSectionPersistence: View {
    @ObservedObject var state: WorkspaceShellState
    @SceneStorage("inspector.collapsedSections") private var stored = ""

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .onAppear(perform: restore)
            .onChange(of: state.collapsedInspectorSections) { _, sections in
                stored = InspectorSectionExpansionStorage.encode(sections)
            }
    }

    private func restore() {
        if InspectorSectionLaunchPolicy.expandsEverySection() {
            if !state.collapsedInspectorSections.isEmpty { state.collapsedInspectorSections = [] }
            return
        }
        if let saved = InspectorSectionExpansionStorage.decode(stored), saved != state.collapsedInspectorSections {
            state.collapsedInspectorSections = saved
        }
    }
}
