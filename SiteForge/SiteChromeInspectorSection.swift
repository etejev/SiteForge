import SwiftUI

// ADR-0165 (lane C3b, S4 step 8): Inspector › Page › Header & Footer controls,
// the canvas bars (shared-selection banner, Edit Site Header bar, one-time
// hint) and the host of the Header & Footer sheets. Plain views over
// WorkspaceShellState: every mode change is ONE undoable transaction through
// `performSiteChromeEdit`; confirmations go through `presentSiteChromeSheet`.

/// One role's controls in the Page scope: picker, status and actions.
struct SiteChromeRoleControls: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage
    let role: PageFlowRole
    let summary: SiteChromeSummary

    private var roleTitle: String { role == .header ? "Header" : "Footer" }

    var body: some View {
        let mode = summary.mode(role)
        let choice = SiteChromeModeChoice(mode)
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.compactSpacing) {
            HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                Text(roleTitle).font(.callout.weight(.medium))
                Spacer(minLength: 4)
                Text(choice.title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(roleTitle) ownership")
                    .accessibilityValue(choice.title)
                    .accessibilityIdentifier("inspector.page.chrome.\(role.rawValue).ownership")
            }
            SiteChromeModePicker(state: state, page: page, role: role, choice: choice)
            Text(summary.status(role))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("inspector.page.chrome.\(role.rawValue).status")
            SiteChromeRoleActions(state: state, page: page, role: role, mode: mode, hasSite: summary.hasSite(role))
        }
    }
}

private struct SiteChromeModePicker: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage
    let role: PageFlowRole
    let choice: SiteChromeModeChoice

    var body: some View {
        let title = role == .header ? "Header" : "Footer"
        Picker("\(title) source", selection: Binding<SiteChromeModeChoice>(
            get: { choice },
            set: { state.chooseSiteChromeMode($0, role: role, pageID: page.id) }
        )) {
            ForEach(SiteChromeModeChoice.allCases) { option in
                Text(option.title).tag(option)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .disabled(!state.pageEditingIsAvailable)
        .help("Site: the shared \(CanonicalSiteChrome.roleNoun(role)) every page can use. This page only: an independent copy. None: no \(CanonicalSiteChrome.roleNoun(role)).")
        .accessibilityLabel("\(title) source")
        .accessibilityIdentifier("inspector.page.chrome.\(role.rawValue).mode")
    }
}

private struct SiteChromeRoleActions: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage
    let role: PageFlowRole
    let mode: PageChromeMode
    let hasSite: Bool

    private var roleTitle: String { role == .header ? "Header" : "Footer" }
    private var identifier: String { "inspector.page.chrome.\(role.rawValue)" }

    var body: some View {
        HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
            switch mode {
            case .site:
                Button("Select") { selectSiteRoot() }
                    .accessibilityLabel("Select \(roleTitle)")
                    .accessibilityIdentifier("\(identifier).select")
                Button("Edit Site \(roleTitle)") { _ = state.editSiteChrome(selecting: role) }
                    .help("Edit the shared \(CanonicalSiteChrome.roleNoun(role)) on its own canvas: move, resize and add objects.")
                    .accessibilityIdentifier("\(identifier).editSite")
                Button("Detach") { _ = state.performSiteChromeEdit(.detach(role, page.id)) }
                    .help("Detach for this page: give this page an independent copy. Other pages keep the site \(CanonicalSiteChrome.roleNoun(role)).")
                    .accessibilityLabel("Detach for this page")
                    .accessibilityIdentifier("\(identifier).detach")
                Button("Delete…") { state.presentSiteChromeSheet(.removeSite(role)) }
                    .help("Delete the site \(CanonicalSiteChrome.roleNoun(role)) from every page, or keep a copy on each page.")
                    .accessibilityLabel("Delete site \(CanonicalSiteChrome.roleNoun(role))")
                    .accessibilityIdentifier("\(identifier).removeSite")
            case .thisPageOnly(let nodeID):
                Button("Select") { state.performSelectionCommand(.replace, targetID: nodeID, provenance: .pointer) }
                    .accessibilityLabel("Select \(roleTitle)")
                    .accessibilityIdentifier("\(identifier).select")
                Button("Make Site \(roleTitle)…") { state.presentSiteChromeSheet(.promote(role, from: page.id)) }
                    .help("Make this the site \(CanonicalSiteChrome.roleNoun(role))…: share it with the pages you choose.")
                    .accessibilityLabel("Make this the site \(CanonicalSiteChrome.roleNoun(role))")
                    .accessibilityIdentifier("\(identifier).makeSite")
                Button("Use Site \(roleTitle)") { state.presentSiteChromeSheet(.useSite(role, page.id)) }
                    .disabled(!hasSite)
                    .accessibilityIdentifier("\(identifier).useSite")
            case .none:
                Button("Use Site \(roleTitle)") { _ = state.performSiteChromeEdit(.useSite(role, page.id)) }
                    .disabled(!hasSite)
                    .help(hasSite ? "Show the site \(CanonicalSiteChrome.roleNoun(role)) on this page."
                        : "The site has no shared \(CanonicalSiteChrome.roleNoun(role)) yet.")
                    .accessibilityIdentifier("\(identifier).useSite")
            }
        }
        .controlSize(.small)
        .disabled(!state.pageEditingIsAvailable)
    }

    private func selectSiteRoot() {
        guard let id = CanonicalSiteChrome.siteRoot(role, in: state.authoringDocument)?.id else { return }
        state.performSelectionCommand(.replace, targetID: id, provenance: .pointer)
    }
}

// MARK: - Canvas bars and the sheet host

/// Placed once in the canvas column (under the component editing bar). Always
/// present (it hosts the Header & Footer sheets), zero height when idle.
struct SiteChromeCanvasBars: View {
    @ObservedObject var state: WorkspaceShellState

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            // ADR-0166 (lane E1U): the Rename Layer sheet, hosted off the root chain.
            LayerRenameSheetHost(state: state)
            if state.editingSiteChrome {
                SiteChromeEditingBar(state: state)
                Divider()
            } else if let role = state.selectedSharedChromeRole {
                SiteChromeSelectionBanner(state: state, role: role)
                Divider()
            } else if let hint = state.siteChromeHint {
                SiteChromeHintBar(state: state, hint: hint)
                Divider()
            }
        }
        .sheet(item: $state.siteChromeSheet) { request in
            SiteChromeSheet(state: state, request: request)
        }
    }
}

private struct SiteChromeEditingBar: View {
    @ObservedObject var state: WorkspaceShellState

    var body: some View {
        let headerCount = state.siteChromeUsageCount(.header)
        let footerCount = state.siteChromeUsageCount(.footer)
        let count = max(headerCount, footerCount)
        // R19-F6: D4 asks for an accurate count; say both when they differ.
        let usage: String = headerCount == footerCount || min(headerCount, footerCount) == 0
            ? "Used on \(count) \(count == 1 ? "page" : "pages") · edits change every page"
            : "Header used on \(headerCount), footer on \(footerCount) pages · edits change every page"
        HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
            Label("Editing Site Header & Footer", systemImage: "rectangle.topthird.inset.filled")
                .lineLimit(1)
            Text(usage)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Button("Done") { state.exitSiteChromeEditing() }
                .accessibilityIdentifier("siteChrome.editing.done")
        }
        .modifier(CanvasContextBarChrome())
        .fixedSize(horizontal: false, vertical: true)
        .zIndex(1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Editing the site header and footer. Changes update every page that uses them.")
        .accessibilityIdentifier("siteChrome.editing.context")
    }
}

private struct SiteChromeSelectionBanner: View {
    @ObservedObject var state: WorkspaceShellState
    let role: PageFlowRole

    var body: some View {
        let roleTitle = role == .header ? "Header" : "Footer"
        // LANE-PD-C3b remaining work (lane E1U): a selection that mixes shared and
        // page objects says so instead of the plain banner.
        let text = state.mixedSiteChromeSelectionMessage
            ?? EditingGraphResolver.bannerText(role, usedOn: state.siteChromeUsageCount(role))
        HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
            Label(text, systemImage: "link")
                .lineLimit(2)
                .accessibilityIdentifier("siteChrome.banner.text")
            Spacer()
            Button("Edit Site \(roleTitle)") { _ = state.editSiteChrome(selecting: role) }
                .accessibilityIdentifier("siteChrome.banner.edit")
            Button("Detach for This Page") { detach() }
                .accessibilityIdentifier("siteChrome.banner.detach")
        }
        .modifier(CanvasContextBarChrome())
        .fixedSize(horizontal: false, vertical: true)
        .zIndex(1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text)
        .accessibilityIdentifier("siteChrome.banner")
    }

    private func detach() {
        guard let pageID = state.effectiveSelectedPageID else { return }
        _ = state.performSiteChromeEdit(.detach(role, pageID))
    }
}

private struct SiteChromeHintBar: View {
    @ObservedObject var state: WorkspaceShellState
    let hint: SiteChromeHint

    var body: some View {
        HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
            Label(hint.text, systemImage: "lightbulb")
                .lineLimit(1)
            Spacer()
            Button("Review…") { state.reviewSiteChromeHint() }
                .accessibilityIdentifier("siteChrome.hint.review")
            Button("Not Now") { state.dismissSiteChromeHint() }
                .accessibilityIdentifier("siteChrome.hint.dismiss")
        }
        .modifier(CanvasContextBarChrome())
        .fixedSize(horizontal: false, vertical: true)
        .zIndex(1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(hint.text)
        .accessibilityIdentifier("siteChrome.hint")
    }
}
