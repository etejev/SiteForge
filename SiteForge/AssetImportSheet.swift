import SwiftUI

/// OD-130 (ADR-0170): File > Import Assets…. Reviews chosen files and folders
/// (also dropped ones), shows each item's kind, size and what will happen to
/// it, and imports the selected ready items as one undoable change. Cancel or
/// Esc closes it with nothing changed. Presented by the workspace with
/// `.sheet(item: $state.assetImportRequest)`.
struct AssetImportSheet: View {
    @ObservedObject var state: WorkspaceShellState
    let request: AssetImportRequest
    @StateObject private var model: AssetImportStagingModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    init(state: WorkspaceShellState, request: AssetImportRequest) {
        self.state = state
        self.request = request
        _model = StateObject(wrappedValue: AssetImportStagingModel(lifecycle: state.lifecycle))
    }

    private var palette: SiteForgeChromePalette { .init(scheme: scheme, contrast: contrast) }

    var body: some View {
        VStack(spacing: 0) {
            Text("Import Assets")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(palette.bar)
                .accessibilityAddTraits(.isHeader)
            Rectangle().fill(palette.line).frame(height: 1).accessibilityHidden(true)
            AssetImportContent(model: model, palette: palette)
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Rectangle().fill(palette.line).frame(height: 1).accessibilityHidden(true)
            AssetImportFooter(model: model, palette: palette, canAddMore: request.chooseMore != nil,
                              addMore: addMore, cancel: cancel, commit: commit)
        }
        .frame(width: min(760, max(600, (NSScreen.main?.visibleFrame.width ?? 776) - 16)),
               height: min(600, max(420, (NSScreen.main?.visibleFrame.height ?? 620) - 20)))
        .background(palette.base)
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            guard !files.isEmpty else { return false }
            model.stage(adding: files)
            return true
        }
        .onAppear { if model.urls.isEmpty { model.stage(adding: request.urls) } }
        .onDisappear { model.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("assetImport.sheet")
    }

    private func addMore() {
        guard let urls = request.chooseMore?(), !urls.isEmpty else { return }
        model.stage(adding: urls)
    }

    private func cancel() {
        model.cancel(announcing: false)  // one announcement (review R2-F8)
        AccessibilityAnnouncementPoster.native.post("Import Assets cancelled. Nothing changed.")
        dismiss()
    }

    private func commit() {
        guard let result = model.commit(available: state.canReplaceProjectContent) else { return }
        request.didImport?(result)
        dismiss()
    }
}

private struct AssetImportContent: View {
    @ObservedObject var model: AssetImportStagingModel
    let palette: SiteForgeChromePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Images go to the Assets panel (an image from a chosen folder goes to the asset folder of the same name), fonts to Project Fonts, and video, audio and captions to Video & Audio. Duplicates are skipped. Everything selected is imported as one change you can undo.")
                .font(.callout)
                .foregroundStyle(palette.quiet)
                .fixedSize(horizontal: false, vertical: true)
            switch model.phase {
            case .idle, .committing:
                if model.plan == nil {
                    Text("Add files or folders, or drop them here.")
                        .foregroundStyle(palette.quiet)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityIdentifier("assetImport.empty")
                } else {
                    AssetImportList(model: model, palette: palette)
                }
            case .staging(let done, let total):
                VStack(alignment: .leading, spacing: 8) {
                    if total > 0 {
                        ProgressView(value: Double(done), total: Double(total))
                            .accessibilityIdentifier("assetImport.progress")
                    } else {
                        ProgressView().controlSize(.small)
                            .accessibilityIdentifier("assetImport.progress")
                    }
                    Text(model.status).font(.callout).foregroundStyle(palette.quiet)
                        .accessibilityIdentifier("assetImport.status")
                    Button("Stop Reviewing") { model.cancel() }
                        .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                        .accessibilityIdentifier("assetImport.cancelStaging")
                }
            case .ready:
                AssetImportList(model: model, palette: palette)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(palette.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("assetImport.failure")
            }
        }
    }
}

private struct AssetImportList: View {
    @ObservedObject var model: AssetImportStagingModel
    let palette: SiteForgeChromePalette

    var body: some View {
        if let plan = model.plan {
            let statuses = plan.statuses
            VStack(alignment: .leading, spacing: 8) {
                Text(plan.summary)
                    .font(.callout.weight(.semibold))
                    .accessibilityIdentifier("assetImport.summary")
                if plan.items.isEmpty {
                    Text("No files to import were found in the selection.")
                        .foregroundStyle(palette.quiet)
                        .accessibilityIdentifier("assetImport.empty")
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(plan.items.enumerated()), id: \.element.id) { index, item in
                                AssetImportRow(model: model, palette: palette, index: index, item: item,
                                               status: index < statuses.count ? statuses[index] : item.assessment)
                            }
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Files to import")
                    .accessibilityIdentifier("assetImport.list")
                }
            }
        }
    }
}

private struct AssetImportRow: View {
    @ObservedObject var model: AssetImportStagingModel
    let palette: SiteForgeChromePalette
    let index: Int
    let item: AssetImportItem
    let status: AssetImportStatus

    private var size: String { ByteCountFormatter.string(fromByteCount: Int64(item.byteCount), countStyle: .file) }
    private var kindTitle: String { item.kind?.title ?? "Unknown" }

    var body: some View {
        HStack(spacing: 8) {
            Toggle("Import \(item.displayName)", isOn: Binding(
                get: { item.include && status == .ready },
                set: { model.setIncluded(item.id, $0) }
            ))
            .labelsHidden()
            .toggleStyle(.checkbox)
            .disabled(item.assessment != .ready || model.phase != .ready)
            .accessibilityIdentifier("assetImport.include.\(index)")
            Image(systemName: item.kind?.systemImage ?? "questionmark.square")
                .frame(width: 18)
                .foregroundStyle(palette.quiet)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayName).lineLimit(1).truncationMode(.middle)
                Text(detail).font(.caption)
                    .foregroundStyle(status == .ready ? palette.quiet : palette.danger)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let rights = item.fontRights, status == .ready {
                Picker("License", selection: Binding(get: { rights }, set: { model.setRights(item.id, $0) })) {
                    ForEach(FontEmbeddingRights.allCases, id: \.self) { value in
                        Text(value.title).tag(value)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 220)
                .disabled(model.phase != .ready)
                .accessibilityLabel("License for \(item.displayName)")
                .accessibilityIdentifier("assetImport.rights.\(index)")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 6).fill(palette.panel))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(item.displayName), \(kindTitle), \(size), \(status.text)")
        .accessibilityIdentifier("assetImport.row.\(index)")
    }

    private var detail: String {
        var parts = [kindTitle, size]
        if let folder = item.folderPath { parts.append("Folder: \(folder)") }
        parts.append(status.text)
        return parts.joined(separator: " · ")
    }
}

private struct AssetImportFooter: View {
    @ObservedObject var model: AssetImportStagingModel
    let palette: SiteForgeChromePalette
    let canAddMore: Bool
    let addMore: () -> Void
    let cancel: () -> Void
    let commit: () -> Void

    private var count: Int { model.importableCount }
    private var importTitle: String { count == 1 ? "Import 1 Asset" : "Import \(count) Assets" }

    var body: some View {
        HStack(spacing: 8) {
            if canAddMore {
                Button("Add Files…", action: addMore)
                    .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                    .disabled(model.phase == .committing)
                    .help("Choose more files or folders to review")
                    .accessibilityIdentifier("assetImport.addFiles")
            }
            if case .ready = model.phase, !model.status.isEmpty {
                Text(model.status).font(.caption).foregroundStyle(palette.quiet).lineLimit(2)
                    .accessibilityIdentifier("assetImport.footerStatus")
            }
            Spacer()
            Button("Cancel", action: cancel)
                .buttonStyle(SiteForgeChromeButtonStyle(palette: palette))
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("assetImport.cancel")
            Button(importTitle, action: commit)
                .buttonStyle(SiteForgeChromeButtonStyle(palette: palette, primary: true))
                .keyboardShortcut(.defaultAction)
                .disabled(count == 0 || model.phase != .ready)
                .accessibilityIdentifier("assetImport.import")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .frame(minHeight: 51)
        .background(palette.bar)
    }
}
