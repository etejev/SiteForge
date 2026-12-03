import SwiftUI

struct ProjectSnapshotsSheet: View {
    @ObservedObject var state: WorkspaceShellState
    /// Observed so the Compare buttons follow a flag change while the sheet is open.
    @ObservedObject private var features = FeatureFlagStore.shared
    @State private var newName: String
    @State private var renamingID: ProjectSnapshotID?
    @State private var renameDraft = ""
    @State private var restoreTarget: ProjectSnapshotEntry?
    @State private var keepsCurrent = true
    @State private var keepName = ""
    @State private var deleteTarget: ProjectSnapshotEntry?
    @State private var isConfirmingDeleteAll = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    init(state: WorkspaceShellState) {
        self.state = state
        _newName = State(initialValue: state.suggestedSnapshotName())
    }

    private var palette: SiteForgeChromePalette { .init(scheme: scheme, contrast: contrast) }
    private var isAtLimit: Bool { state.snapshotEntries.count >= ProjectSnapshotIndex.maximumCount }

    var body: some View {
        VStack(spacing: 0) {
            Text("Snapshots")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(palette.bar)
                .accessibilityAddTraits(.isHeader)
            rule
            VStack(alignment: .leading, spacing: 12) {
                Text("Snapshots are kept inside this project file and become permanent when you save. Restoring one is a new change you can undo; the current version is never deleted.")
                    .font(.callout)
                    .foregroundStyle(palette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                if let failure = state.snapshotStorageFailure {
                    storageFailure(failure)
                } else if let target = restoreTarget {
                    restorePanel(target)
                } else {
                    createRow
                    snapshotList
                    if features.isEnabled(.automaticSnapshots) {
                        rule
                        AutomaticSnapshotsSection(state: state, palette: palette,
                                                  allowsCompare: features.isEnabled(.versionComparison)) { entry in
                            beginRestore(entry)
                        }
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            rule
            footer
        }
        .frame(width: min(720, max(560, (NSScreen.main?.visibleFrame.width ?? 736) - 16)),
               height: min(640, max(400, (NSScreen.main?.visibleFrame.height ?? 660) - 20)))
        .background(palette.base)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("snapshots.sheet")
        .confirmationDialog("Delete this snapshot?",
                            isPresented: Binding(get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }),
                            titleVisibility: .visible, presenting: deleteTarget) { entry in
            Button("Delete \u{201C}\(entry.name)\u{201D}", role: .destructive) {
                _ = state.deleteSnapshot(entry.id)
                deleteTarget = nil
            }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: { _ in
            Text("The kept version is removed from the project file when you save. The current document is not changed.")
        }
        .confirmationDialog("Delete all snapshots?", isPresented: $isConfirmingDeleteAll, titleVisibility: .visible) {
            Button("Delete All Snapshots", role: .destructive) { _ = state.deleteAllSnapshots() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every kept version in this project is removed when you save. The current document is not changed.")
        }
    }

    private var rule: some View {
        Rectangle().fill(palette.line).frame(height: 1).accessibilityHidden(true)
    }

    private var createRow: some View {
        let issue = newName.isEmpty ? nil : state.snapshotNameIssue(newName)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                TextField("Snapshot name", text: $newName)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { create() }
                    .accessibilityLabel("New snapshot name")
                    .accessibilityIdentifier("snapshots.name")
                Button("Create Snapshot") { create() }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette, primary: true))
                    .disabled(!state.canCreateSnapshot || state.snapshotNameIssue(newName) != nil)
                    .help("Keep the current document as a named snapshot in this project")
                    .accessibilityIdentifier("snapshots.create")
            }
            if let issue {
                Text(issue).font(.caption).foregroundStyle(palette.danger)
                    .accessibilityIdentifier("snapshots.name.issue")
            } else if isAtLimit {
                Text(ProjectSnapshotError.limitReached.localizedDescription).font(.caption).foregroundStyle(palette.quiet)
                    .accessibilityIdentifier("snapshots.limit")
            }
        }
    }

    @ViewBuilder
    private var snapshotList: some View {
        if state.snapshotRows.isEmpty {
            Text("No snapshots yet. Name the current version above and choose Create Snapshot.")
                .multilineTextAlignment(.center)
                .foregroundStyle(palette.quiet)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("snapshots.empty")
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(state.snapshotRows) { entry in
                        snapshotRow(entry)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Snapshots, newest first")
            .accessibilityIdentifier("snapshots.list")
        }
    }

    private func snapshotRow(_ entry: ProjectSnapshotEntry) -> some View {
        let key = entry.id.description
        return HStack(spacing: 8) {
            if renamingID == entry.id {
                TextField("Snapshot name", text: $renameDraft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { commitRename(entry) }
                    .accessibilityLabel("New name for \(entry.name)")
                    .accessibilityIdentifier("snapshots.\(key).renameField")
                Button("Cancel") { renamingID = nil }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("snapshots.\(key).renameCancel")
                Button("Rename") { commitRename(entry) }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette, primary: true))
                    .disabled(state.snapshotNameIssue(renameDraft, renaming: entry.id) != nil
                        || (try? ProjectSnapshots.validatedName(renameDraft)) == entry.name)
                    .accessibilityIdentifier("snapshots.\(key).renameApply")
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name).lineLimit(1)
                    Text(WorkspaceShellState.snapshotDetail(entry)).font(.caption).foregroundStyle(palette.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                Button("Restore…") { beginRestore(entry) }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!state.canReplaceProjectContent)
                    .help(state.canReplaceProjectContent
                        ? "Make the document match this snapshot as one undoable change"
                        : WorkspaceShellState.variantOpenReplacementMessage)
                    .accessibilityLabel("Restore \(entry.name)")
                    .accessibilityIdentifier("snapshots.\(key).restore")
                if features.isEnabled(.versionComparison) {
                    Button("Compare") { state.compareSnapshotWithCurrent(entry.id) }
                        .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                        .help("Compare this snapshot with the current document")
                        .accessibilityLabel("Compare \(entry.name) with the current document")
                        .accessibilityIdentifier("snapshots.\(key).compare")
                }
                Button("Rename…") {
                    renameDraft = entry.name
                    renamingID = entry.id
                }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!state.canManageSnapshots)
                    .accessibilityLabel("Rename \(entry.name)")
                    .accessibilityIdentifier("snapshots.\(key).rename")
                Button("Delete…") { deleteTarget = entry }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!state.canManageSnapshots)
                    .accessibilityLabel("Delete \(entry.name)")
                    .accessibilityIdentifier("snapshots.\(key).delete")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 6).fill(palette.panel))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("snapshots.row.\(key)")
    }

    private func restorePanel(_ entry: ProjectSnapshotEntry) -> some View {
        let keepIssue = keepsCurrent ? state.snapshotNameIssue(keepName) : nil
        let blocked = keepIssue != nil || (keepsCurrent && isAtLimit)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Restore \u{201C}\(entry.name)\u{201D}?")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text("The document will match this snapshot as one new change; choose Undo to go back. Its creation settings stay with the current document.")
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Keep the current version as a snapshot first", isOn: $keepsCurrent)
                .accessibilityIdentifier("snapshots.restore.keep")
            if keepsCurrent {
                TextField("Name for the current version", text: $keepName)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Name for the current version")
                    .accessibilityIdentifier("snapshots.restore.keepName")
                if let keepIssue {
                    Text(keepIssue).font(.caption).foregroundStyle(palette.danger)
                        .accessibilityIdentifier("snapshots.restore.keepIssue")
                } else if isAtLimit {
                    Text(ProjectSnapshotError.limitReached.localizedDescription).font(.caption).foregroundStyle(palette.danger)
                        .accessibilityIdentifier("snapshots.restore.limit")
                }
            }
            if !state.canReplaceProjectContent {
                Text(WorkspaceShellState.variantOpenReplacementMessage).font(.caption).foregroundStyle(palette.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("snapshots.restore.variantOpen")
            }
            HStack(spacing: 8) {
                // SF-1301-003: see exactly what the restore would change first.
                if features.isEnabled(.versionComparison) {
                    Button("Review Changes…") {
                        restoreTarget = nil
                        state.previewSnapshotRestore(entry.id)
                    }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .help("Compare the current document with this snapshot; nothing is restored")
                    .accessibilityLabel("Review what restoring \(entry.name) would change")
                    .accessibilityIdentifier("snapshots.restore.review")
                }
                Spacer()
                Button("Cancel") { restoreTarget = nil }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("snapshots.restore.cancel")
                Button("Restore") {
                    if state.restoreSnapshot(entry.id, keepingCurrentAs: keepsCurrent ? keepName : nil) {
                        restoreTarget = nil
                        newName = state.suggestedSnapshotName()
                    }
                }
                .buttonStyle(SiteForgeChromeButtonStyle(palette: palette, primary: true))
                .keyboardShortcut(.defaultAction)
                .disabled(blocked || !state.canReplaceProjectContent)
                .accessibilityIdentifier("snapshots.restore.confirm")
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 8).fill(palette.panel))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("snapshots.restore")
    }

    private func storageFailure(_ failure: ProjectSnapshotError) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(failure.localizedDescription, systemImage: "exclamationmark.triangle")
                .foregroundStyle(palette.danger)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("snapshots.failure")
            Text("Deleting all snapshots removes only the kept versions. The current document is not changed.")
                .font(.callout)
                .foregroundStyle(palette.quiet)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button("Try Again") { state.reloadSnapshots() }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .accessibilityIdentifier("snapshots.retry")
                Button("Delete All Snapshots…", role: .destructive) { isConfirmingDeleteAll = true }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!state.canManageSnapshots)
                    .accessibilityIdentifier("snapshots.recover.deleteAll")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if !state.snapshotsStatus.isEmpty {
                Text(state.snapshotsStatus).font(.callout)
                    .foregroundStyle(palette.quiet)
                    .lineLimit(2)
                    .accessibilityIdentifier("snapshots.status")
            }
            Spacer()
            if state.snapshotStorageFailure == nil, !state.snapshotEntries.isEmpty, restoreTarget == nil {
                Button("Delete All…") { isConfirmingDeleteAll = true }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!state.canManageSnapshots)
                    .accessibilityIdentifier("snapshots.deleteAll")
            }
            Button("Done") { state.isSnapshotsPresented = false }
                .buttonStyle(SiteForgeChromeButtonStyle(palette: palette, primary: restoreTarget == nil))
                .keyboardShortcut(restoreTarget == nil && renamingID == nil ? KeyboardShortcut.cancelAction : nil)
                .accessibilityIdentifier("snapshots.done")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .frame(minHeight: 51)
        .background(palette.bar)
    }

    private func create() {
        guard state.canCreateSnapshot, state.snapshotNameIssue(newName) == nil else { return }
        if state.createSnapshot(named: newName) { newName = state.suggestedSnapshotName() }
    }

    private func commitRename(_ entry: ProjectSnapshotEntry) {
        guard state.snapshotNameIssue(renameDraft, renaming: entry.id) == nil else { return }
        if state.renameSnapshot(entry.id, to: renameDraft) { renamingID = nil }
    }

    private func beginRestore(_ entry: ProjectSnapshotEntry) {
        renamingID = nil
        keepsCurrent = !isAtLimit
        keepName = state.suggestedSnapshotName(base: "Before restoring \(entry.name)")
        restoreTarget = entry
    }
}

/// OD-050a (ADR-0169): the per-project "Keep automatic snapshots when saving"
/// setting and the automatic list, newest first. Restore goes through the
/// sheet's restore panel (one undoable change); Keep as Named moves one into
/// the named list. Reads the lifecycle directly and reloads after each action.
private struct AutomaticSnapshotsSection: View {
    @ObservedObject var state: WorkspaceShellState
    let palette: SiteForgeChromePalette
    let allowsCompare: Bool
    let onRestore: (ProjectSnapshotEntry) -> Void
    @State private var entries: [ProjectSnapshotEntry] = []
    @State private var isEnabled = false
    @State private var failure: ProjectSnapshotError?
    @State private var status = ""
    @State private var keepingID: ProjectSnapshotID?
    @State private var keepDraft = ""
    @State private var deleteTarget: ProjectSnapshotEntry?
    @State private var isConfirmingDeleteAll = false

    static let ruleText = "When this is on, Save keeps the saved version at most every 30 minutes. The 5 newest are kept and older ones are removed; they never count toward the named snapshots."

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            Text(Self.ruleText)
                .font(.caption)
                .foregroundStyle(palette.quiet)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("snapshots.automatic.rule")
            content
            if !status.isEmpty {
                Text(status).font(.caption).foregroundStyle(palette.quiet)
                    .lineLimit(2)
                    .accessibilityIdentifier("snapshots.automatic.status")
            }
        }
        .onAppear(perform: reload)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Automatic snapshots")
        .accessibilityIdentifier("snapshots.automatic")
        .confirmationDialog("Delete this automatic snapshot?",
                            isPresented: Binding(get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }),
                            titleVisibility: .visible, presenting: deleteTarget) { entry in
            Button("Delete \u{201C}\(ProjectAutoSnapshots.displayName(entry))\u{201D}", role: .destructive) {
                perform { try state.lifecycle.deleteAutomaticProjectSnapshot(entry.id); return "Automatic snapshot deleted. Save the project to make this permanent; the document is unchanged." }
                deleteTarget = nil
            }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: { _ in
            Text("The kept version is removed from the project file when you save. The current document is not changed.")
        }
        .confirmationDialog("Delete all automatic snapshots?", isPresented: $isConfirmingDeleteAll, titleVisibility: .visible) {
            Button("Delete All Automatic Snapshots", role: .destructive) {
                perform { try state.lifecycle.deleteAllAutomaticProjectSnapshots(); return "All automatic snapshots were deleted. Save the project to make this permanent; the document is unchanged." }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Named snapshots and the current document are not changed.")
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Toggle("Keep automatic snapshots when saving", isOn: Binding(get: { isEnabled }, set: { setEnabled($0) }))
                .disabled(!state.canManageSnapshots || failure != nil)
                .help("A setting of this project, saved with it")
                .accessibilityIdentifier("snapshots.automatic.toggle")
            Spacer(minLength: 0)
            if failure == nil, !entries.isEmpty {
                Button("Delete All Automatic…") { isConfirmingDeleteAll = true }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!state.canManageSnapshots)
                    .accessibilityIdentifier("snapshots.automatic.deleteAll")
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let failure {
            VStack(alignment: .leading, spacing: 6) {
                Label(failure.localizedDescription, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("snapshots.automatic.failure")
                Button("Delete All Automatic Snapshots…", role: .destructive) { isConfirmingDeleteAll = true }
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!state.canManageSnapshots)
                    .accessibilityIdentifier("snapshots.automatic.recover")
            }
        } else if entries.isEmpty {
            Text(isEnabled ? "No automatic snapshots yet. One is kept the next time you save." : "No automatic snapshots.")
                .font(.callout)
                .foregroundStyle(palette.quiet)
                .accessibilityIdentifier("snapshots.automatic.empty")
        } else {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(entries.reversed())) { entry in
                    AutomaticSnapshotRow(
                        entry: entry, palette: palette, allowsCompare: allowsCompare,
                        canManage: state.canManageSnapshots, canRestore: state.canReplaceProjectContent,
                        isKeeping: keepingID == entry.id, keepDraft: $keepDraft,
                        restore: { onRestore(Self.displayEntry(entry)) },
                        compare: { state.compareSnapshotWithCurrent(entry.id) },
                        beginKeep: { keepDraft = ProjectAutoSnapshots.displayName(entry); keepingID = entry.id },
                        cancelKeep: { keepingID = nil },
                        commitKeep: { keep(entry) },
                        delete: { deleteTarget = entry }
                    )
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Automatic snapshots, newest first")
            .accessibilityIdentifier("snapshots.automatic.list")
        }
    }

    /// The restore panel shows the readable name.
    static func displayEntry(_ entry: ProjectSnapshotEntry) -> ProjectSnapshotEntry {
        ProjectSnapshotEntry(
            id: entry.id, name: ProjectAutoSnapshots.displayName(entry), createdAt: entry.createdAt,
            documentRevision: entry.documentRevision, documentSchemaVersion: entry.documentSchemaVersion,
            byteCount: entry.byteCount, sha256: entry.sha256
        )
    }

    private func reload() {
        isEnabled = state.lifecycle.automaticSnapshotsEnabled
        do {
            entries = try state.lifecycle.automaticProjectSnapshots()
            failure = nil
        } catch {
            entries = []
            failure = (error as? ProjectSnapshotError) ?? .corrupt
        }
    }

    private func setEnabled(_ enabled: Bool) {
        perform {
            try state.lifecycle.setAutomaticSnapshotsEnabled(enabled)
            return enabled
                ? "Automatic snapshots are on for this project. Save the project to keep the setting."
                : "Automatic snapshots are off for this project; the kept ones stay. Save the project to keep the setting."
        }
    }

    private func keep(_ entry: ProjectSnapshotEntry) {
        let draft = keepDraft
        perform {
            let kept = try state.lifecycle.keepAutomaticProjectSnapshot(entry.id, asNamed: draft)
            keepingID = nil
            return "Kept as the named snapshot \u{201C}\(kept.name)\u{201D}. Save the project to keep it."
        }
        state.reloadSnapshots()
    }

    private func perform(_ body: () throws -> String) {
        guard state.canManageSnapshots else {
            post(ProjectSnapshotError.unavailable.localizedDescription)
            return
        }
        do { post(try body()) } catch { post(error.localizedDescription) }
        reload()
    }

    private func post(_ message: String) {
        status = message
        AccessibilityAnnouncementPoster.native.post(message)
    }
}

private struct AutomaticSnapshotRow: View {
    let entry: ProjectSnapshotEntry
    let palette: SiteForgeChromePalette
    let allowsCompare: Bool
    let canManage: Bool
    let canRestore: Bool
    let isKeeping: Bool
    @Binding var keepDraft: String
    let restore: () -> Void
    let compare: () -> Void
    let beginKeep: () -> Void
    let cancelKeep: () -> Void
    let commitKeep: () -> Void
    let delete: () -> Void

    private var key: String { entry.id.description }
    private var name: String { ProjectAutoSnapshots.displayName(entry) }

    var body: some View {
        HStack(spacing: 8) {
            if isKeeping {
                TextField("Snapshot name", text: $keepDraft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(commitKeep)
                    .accessibilityLabel("Name for the kept snapshot")
                    .accessibilityIdentifier("snapshots.automatic.\(key).keepField")
                Button("Cancel", action: cancelKeep)
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .accessibilityIdentifier("snapshots.automatic.\(key).keepCancel")
                Button("Keep", action: commitKeep)
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette, primary: true))
                    .disabled((try? ProjectSnapshots.validatedName(keepDraft)) == nil)
                    .accessibilityIdentifier("snapshots.automatic.\(key).keepApply")
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).lineLimit(1)
                    Text(WorkspaceShellState.snapshotDetail(entry)).font(.caption).foregroundStyle(palette.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                Button("Restore…", action: restore)
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!canRestore)
                    .accessibilityLabel("Restore \(name)")
                    .accessibilityIdentifier("snapshots.automatic.\(key).restore")
                if allowsCompare {
                    Button("Compare", action: compare)
                        .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                        .help("Compare this automatic snapshot with the current document")
                        .accessibilityLabel("Compare \(name) with the current document")
                        .accessibilityIdentifier("snapshots.automatic.\(key).compare")
                }
                Button("Keep as Named…", action: beginKeep)
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!canManage)
                    .help("Move it to the named snapshots so it is never removed automatically")
                    .accessibilityLabel("Keep \(name) as a named snapshot")
                    .accessibilityIdentifier("snapshots.automatic.\(key).keep")
                Button("Delete…", action: delete)
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(!canManage)
                    .accessibilityLabel("Delete \(name)")
                    .accessibilityIdentifier("snapshots.automatic.\(key).delete")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 6).fill(palette.panel))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("snapshots.automatic.row.\(key)")
    }
}
