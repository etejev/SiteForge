import SwiftUI

// ADR-0165 (lane C3b, S4 step 8): the Header & Footer sheets — "Make this the
// site header…" (D2 pre-ticked matching pages, D9 replace warning), Use site
// header (D8), remove this page's copy, and Delete site header (D11). Each
// confirm runs ONE undoable transaction at the revision the sheet opened with
// (a newer revision fails as stale and changes nothing); a refusal keeps the
// sheet open and shows the reason.

struct SiteChromeSheet: View {
    @ObservedObject var state: WorkspaceShellState
    let request: SiteChromeSheetRequest

    var body: some View {
        switch request.kind {
        case .promote(let role, let source):
            SiteChromePromoteSheet(state: state, request: request, role: role, sourcePageID: source)
        case .useSite(let role, let pageID):
            SiteChromeConfirmSheet(state: state, request: request,
                title: "Use the Site \(Self.title(role))?",
                message: "Replace this page's own \(CanonicalSiteChrome.roleNoun(role)) with the site \(CanonicalSiteChrome.roleNoun(role))? This page's \(CanonicalSiteChrome.roleNoun(role)) will be removed (Undo restores it). If links or interactions point into it, nothing changes and they are named here.",
                actions: [SiteChromeSheetAction(id: "siteChrome.sheet.useSite", title: "Use Site \(Self.title(role))",
                                                edit: .useSite(role, pageID), isDefault: true)])
        case .removeOwn(let role, let pageID):
            SiteChromeConfirmSheet(state: state, request: request,
                title: "Remove This Page's \(Self.title(role))?",
                message: "This page's own \(CanonicalSiteChrome.roleNoun(role)) will be removed. Undo restores it.",
                actions: [SiteChromeSheetAction(id: "siteChrome.sheet.removeOwn", title: "Remove",
                                                edit: .setNone(role, pageID), isDefault: true)])
        case .removeSite(let role):
            let count = state.siteChromeUsageCount(role)
            SiteChromeConfirmSheet(state: state, request: request,
                title: "Delete the Site \(Self.title(role))?",
                message: "Used on \(count) \(count == 1 ? "page" : "pages"). Remove it from every page, or keep an independent copy on each page.",
                actions: [
                    SiteChromeSheetAction(id: "siteChrome.sheet.keepCopies", title: "Keep a Copy on Each Page",
                                          edit: .removeSite(role, keepCopies: true), isDefault: false),
                    SiteChromeSheetAction(id: "siteChrome.sheet.removeEverywhere", title: "Remove from All Pages",
                                          edit: .removeSite(role, keepCopies: false), isDefault: true),
                ])
        }
    }

    static func title(_ role: PageFlowRole) -> String { role == .footer ? "Footer" : "Header" }
}

struct SiteChromeSheetAction: Identifiable {
    let id: String
    let title: String
    let edit: SiteChromeEdit
    let isDefault: Bool
}

private struct SiteChromeSheetStatus: View {
    @ObservedObject var state: WorkspaceShellState

    var body: some View {
        if !state.siteChromeStatus.isEmpty {
            Text(state.siteChromeStatus)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("siteChrome.sheet.status")
        }
    }
}

private struct SiteChromeConfirmSheet: View {
    @ObservedObject var state: WorkspaceShellState
    let request: SiteChromeSheetRequest
    let title: String
    let message: String
    let actions: [SiteChromeSheetAction]

    var body: some View {
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
            Text(title).font(.headline)
            Text(message).fixedSize(horizontal: false, vertical: true)
            SiteChromeSheetStatus(state: state)
            HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                Spacer()
                Button("Cancel") { state.siteChromeSheet = nil }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("siteChrome.sheet.cancel")
                ForEach(actions) { action in
                    SiteChromeSheetActionButton(state: state, request: request, action: action)
                }
            }
        }
        .padding()
        .frame(minWidth: 380, idealWidth: 460, maxWidth: 560)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("siteChrome.sheet")
    }
}

private struct SiteChromeSheetActionButton: View {
    @ObservedObject var state: WorkspaceShellState
    let request: SiteChromeSheetRequest
    let action: SiteChromeSheetAction

    var body: some View {
        if action.isDefault {
            Button(action.title) { submit() }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier(action.id)
        } else {
            Button(action.title) { submit() }
                .accessibilityIdentifier(action.id)
        }
    }

    private func submit() {
        if state.performSiteChromeEdit(action.edit, revision: request.revision) { state.siteChromeSheet = nil }
    }
}

/// "Make this the site header…": pages whose own copy is identical after ID
/// normalization are pre-ticked ("same as this one"); differing pages and
/// pages without one are unticked; pages already using the site header follow.
private struct SiteChromePromoteSheet: View {
    @ObservedObject var state: WorkspaceShellState
    let request: SiteChromeSheetRequest
    let role: PageFlowRole
    let sourcePageID: PageID
    @State private var ticked: Set<PageID>

    init(state: WorkspaceShellState, request: SiteChromeSheetRequest, role: PageFlowRole, sourcePageID: PageID) {
        self.state = state
        self.request = request
        self.role = role
        self.sourcePageID = sourcePageID
        _ticked = State(initialValue: Set(request.promoteCandidates.filter { $0.state == .same }.map(\.id)))
    }

    private var noun: String { CanonicalSiteChrome.roleNoun(role) }
    private var withoutOwn: [PageID] { request.promoteCandidates.filter { $0.state == .noOwn }.map(\.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
            Text("Make This the Site \(SiteChromeSheet.title(role))").font(.headline)
            Text("The \(noun) moves into the site \(noun) with its objects unchanged. Ticked pages use it; editing it later changes every page that uses it.")
                .fixedSize(horizontal: false, vertical: true)
            if let usage = request.siteUsageCount {
                Label("Replace the current site \(noun) (used on \(usage) \(usage == 1 ? "page" : "pages")). Pages that use it will show this one.",
                      systemImage: "exclamationmark.triangle")
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("siteChrome.sheet.replaceWarning")
            }
            SiteChromePromotePageList(candidates: request.promoteCandidates, role: role, ticked: $ticked)
            if !withoutOwn.isEmpty {
                Toggle("Pages with no \(noun): use the site \(noun)", isOn: Binding(
                    get: { withoutOwn.allSatisfy { ticked.contains($0) } },
                    set: { on in if on { ticked.formUnion(withoutOwn) } else { ticked.subtract(withoutOwn) } }))
                    .accessibilityIdentifier("siteChrome.sheet.includeWithout")
            }
            SiteChromeSheetStatus(state: state)
            HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                Spacer()
                Button("Cancel") { state.siteChromeSheet = nil }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("siteChrome.sheet.cancel")
                Button(request.siteUsageCount == nil ? "Make Site \(SiteChromeSheet.title(role))"
                       : "Replace Site \(SiteChromeSheet.title(role))") { submit() }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("siteChrome.sheet.makeSite")
            }
        }
        .padding()
        .frame(minWidth: 420, idealWidth: 520, maxWidth: 640)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("siteChrome.sheet.promote")
    }

    private func submit() {
        let apply = SiteChromePromotePlan.applyPageIDs(request.promoteCandidates, ticked: ticked)
        let edit = SiteChromeEdit.makeSite(role, from: sourcePageID, apply: apply, replace: request.siteUsageCount != nil)
        if state.performSiteChromeEdit(edit, revision: request.revision) { state.siteChromeSheet = nil }
    }
}

private struct SiteChromePromotePageList: View {
    let candidates: [SiteChromePromoteCandidate]
    let role: PageFlowRole
    @Binding var ticked: Set<PageID>

    var body: some View {
        if candidates.isEmpty {
            Text("No other pages.").foregroundStyle(.secondary)
        } else {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: SiteForgeVisualSystem.microSpacing) {
                    ForEach(candidates) { candidate in
                        Toggle(isOn: Binding(
                            get: { candidate.isToggleable ? ticked.contains(candidate.id) : true },
                            set: { on in if on { ticked.insert(candidate.id) } else { ticked.remove(candidate.id) } })) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(candidate.name).lineLimit(1)
                                Text(candidate.label(role)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .disabled(!candidate.isToggleable)
                        .accessibilityIdentifier("siteChrome.sheet.page.\(candidate.id.description)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 80, maxHeight: 260)
        }
    }
}
