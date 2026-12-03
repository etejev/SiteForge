import Combine
import AppKit
import os
import SwiftUI

/// Synchronous user-event adapter, not a draft store. Visible editors retain
/// their own strings and validate through their existing typed registries.
@MainActor
final class WorkspaceEditCommitRequest {
    enum Action: String { case save = "Save", saveAs = "Save As", preview = "Preview", context = "Change context", close = "Close" }
    let action: Action
    let requiresCleanEditors: Bool
    private(set) var isAccepted = true
    init(_ action: Action, requiresCleanEditors: Bool = false) {
        self.action = action; self.requiresCleanEditors = requiresCleanEditors
    }
    func reject() { isAccepted = false }
}

/// Allocate complete labels, never cropped scroll fragments. Surplus width is
/// shared across visible segments; destinations that cannot fit use More.
enum ShellTabLayoutPolicy {
    @MainActor
    static func rowHeight(fontSize: CGFloat) -> CGFloat {
        guard fontSize.isFinite, fontSize > 0 else { return SiteForgeVisualSystem.tabStripHeight }
        let font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        return max(SiteForgeVisualSystem.tabStripHeight,
            ceil(font.ascender - font.descender + font.leading) + 2 * SiteForgeVisualSystem.compactSpacing)
    }

    @MainActor
    static func measuredMinimumWidths(labels: [String], fontSize: CGFloat) -> [Double] {
        guard fontSize.isFinite, fontSize > 0 else { return [] }
        let font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        return labels.map {
            Double(ceil(($0 as NSString).size(withAttributes: [.font: font]).width)
                + SiteForgeVisualSystem.tabLabelInset * 2)
        }
    }

    static func requiredWidth(minimumWidths: [Double], gap: Double = 1) -> Double {
        guard !minimumWidths.isEmpty, minimumWidths.allSatisfy({ $0.isFinite && $0 > 0 }),
              gap.isFinite, gap >= 0 else { return 0 }
        return minimumWidths.reduce(0, +) + gap * Double(minimumWidths.count - 1)
    }

    struct Allocation: Equatable {
        let indices: [Int]
        let widths: [Double]
        let overflow: Bool
        var menuWidth: Double = 0
    }
    static func allocate(width: Double, minimumWidths: [Double], selected: Int,
                         gap: Double = 1, overflowWidth: Double = 28) -> Allocation {
        guard width.isFinite, width > 0, gap.isFinite, gap >= 0,
              overflowWidth.isFinite, overflowWidth > 0, !minimumWidths.isEmpty,
              minimumWidths.allSatisfy({ $0.isFinite && $0 > 0 }),
              minimumWidths.indices.contains(selected) else {
            return .init(indices: [], widths: [], overflow: false)
        }
        let all = Array(minimumWidths.indices)
        let fits = requiredWidth(minimumWidths: minimumWidths, gap: gap) <= width
        if !fits && minimumWidths[selected] + gap + overflowWidth > width {
            return .init(indices: [], widths: [], overflow: true, menuWidth: width)
        }
        var indices = fits ? all : [selected]
        if !fits {
            for index in all where index != selected {
                let candidate = (indices + [index]).sorted()
                if candidate.map({ minimumWidths[$0] }).reduce(0, +)
                    + gap * Double(candidate.count) + overflowWidth <= width { indices = candidate }
            }
        }
        let occupied = indices.map { minimumWidths[$0] }.reduce(0, +)
        let spaces = gap * Double(max(0, indices.count - 1) + (fits ? 0 : 1))
        let spare = max(0, width - occupied - spaces - (fits ? 0 : overflowWidth)) / Double(indices.count)
        return .init(indices: indices, widths: indices.map { minimumWidths[$0] + spare }, overflow: !fits,
                     menuWidth: fits ? 0 : overflowWidth)
    }
}

extension NSPasteboard.PasteboardType {
    static let siteForgeObjects = Self("com.siteforge.authored-objects.v1")
    static let siteForgeInspectorGeometry = Self("com.siteforge.inspector-geometry.v1")
    static let siteForgeFormatting = Self("com.siteforge.formatting.v1")
}

enum StaticBuildFindingSource: Equatable { case browserPreview, checkWebsite }

struct StaticBuildFindingOrigin: Equatable {
    let pageID: PageID?
    let definitionID: PageID?
    let sceneID: CanvasViewportSceneID
}

struct StaticBuildFindingEditorRequest: Equatable {
    let id: UUID
    let documentID: DocumentID
    let revision: UInt64
    let pageID: PageID
    let nodeID: NodeID
    let sceneID: CanvasViewportSceneID
    let destination: StaticBuildFindingEditor
    let inspectorTab: InspectorTab
}

struct FormattingActionCapture: Equatable, Sendable {
    let edit: ResponsiveInspectorEditContext
    let renderer: CanvasRenderRequestIdentity
    let styleState: CanonicalInteractionStyleState
    let componentDefinitionID: PageID?
}

struct FormattingTransferDiagnostic: Equatable, Sendable {
    let requirementID = "SF-0702-008"
    let operation: String
    let family: FormattingFamily
    let documentIdentifier: String
    let selectedCount: Int
    let failureCategory: String
    let durationMilliseconds: Double
}

enum PreparedFormattingCopy: Sendable {
    case ready(Data)
    case unavailable(FormattingTransferError)
}

actor FormattingTransferWorker {
    private func availableImages(for transfer: FormattingTransfer, document: CanonicalDocument,
                                 package: ProjectPackage) throws -> Set<AssetID> {
        guard transfer.properties.contains(where: { $0.key == CanonicalImageFill.assetKey }) else { return [] }
        guard document.id == package.document.id,
              let property = transfer.properties.first(where: { $0.key == CanonicalImageFill.assetKey }),
              case .string(let raw) = property.value, let id = AssetID(uuidString: raw),
              let asset = document.imageAssets.first(where: { $0.id == id }),
              let index = try ProjectResourceIndex.decode(from: package),
              let descriptor = index.resources.first(where: { $0.id == asset.resourceID }),
              descriptor.sha256 == asset.contentHash, descriptor.byteCount == asset.byteCount else { throw FormattingTransferError.missingDependency }
        do { _ = try package.resourceData(for: descriptor) } catch { throw FormattingTransferError.missingDependency }
        return [id]
    }
    func copyCandidates(document: CanonicalDocument, pageID: PageID, nodeIDs: [NodeID],
                        package: ProjectPackage) throws -> [FormattingFamily: PreparedFormattingCopy] {
        var result: [FormattingFamily: PreparedFormattingCopy] = [:]
        for family in FormattingFamily.allCases {
            try Task.checkCancellation()
            do {
                let transfer = try FormattingTransfer.capture(family: family, document: document, pageID: pageID, orderedNodeIDs: nodeIDs)
                let images = try availableImages(for: transfer, document: document, package: package)
                try transfer.validateDependencies(in: document, availableImageIDs: images)
                result[family] = .ready(try transfer.encoded())
            } catch let error as FormattingTransferError { result[family] = .unavailable(error) }
            catch is CancellationError { throw CancellationError() }
            catch { result[family] = .unavailable(.invalidPayload) }
        }
        return result
    }
    func paste(_ data: Data, family: FormattingFamily, identity: DesignInspectorOperationIdentity,
               nodeIDs: [NodeID], document: CanonicalDocument, context: TransformValidationContext,
               package: ProjectPackage, breakpoint: ResponsiveBreakpoint) throws -> PreparedDesignInspectorEdit {
        try Task.checkCancellation()
        let transfer = try FormattingTransfer.decode(data)
        guard transfer.family == family else { throw FormattingTransferError.wrongFamily }
        try transfer.validateDependencies(in: document)
        let images = try availableImages(for: transfer, document: document, package: package)
        let prepared = try DesignInspectorCommandRegistry().prepare(FormattingPasteCommand(identity: identity, orderedNodeIDs: nodeIDs,
            transfer: transfer, cancelled: false, breakpoint: breakpoint), in: document, context: context, availableImageIDs: images)
        try Task.checkCancellation()
        return prepared
    }
}

struct PageChromeCopySheetRequest: Identifiable {
    let id = UUID()
    let capture: FormattingActionCapture
    let sourcePageID: PageID
    let sourceName: String
    let sourceRoles: [PageFlowRole: NodeID]
    let initialRoles: Set<PageFlowRole>
    let targets: [PageChromeCopyTarget]
}
struct PageChromeCopyDiagnostic: Equatable, Sendable {
    let requirementID = "SF-0308-008"
    let documentIdentifier: String
    let sourcePageIdentifier: String
    let targetCount: Int
    let failureCategory: String
    let durationMilliseconds: Double
}
actor PageChromeCopyWorker {
    func prepare(_ request: PageChromeCopyRequest, document: CanonicalDocument, package: ProjectPackage) throws -> PreparedPageChromeCopy {
        try Task.checkCancellation()
        guard package.document.id == document.id, request.documentID == document.id,
              request.revision == document.revision,
              let source = document.pages.first(where: { $0.id == request.sourcePageID }),
              request.sourceRoles == PageChromeCopyRegistry.sourceRoles(source) else { throw PageChromeCopyError.stale }
        let nodes = try PageChromeCopyRegistry.dependencyNodes(request: request, document: document)
        let assetIDs = Set(nodes.flatMap(CanonicalGraphReferences.assets))
        let index: ProjectResourceIndex?
        if assetIDs.isEmpty { index = nil }
        else {
            do { index = try ProjectResourceIndex.decode(from: package) }
            catch { throw PageChromeCopyError.dependency }
        }
        for id in assetIDs {
            try Task.checkCancellation()
            guard let asset = document.imageAssets.first(where: { $0.id == id }),
                  let descriptor = index?.resources.first(where: { $0.id == asset.resourceID }),
                  descriptor.sha256 == asset.contentHash, descriptor.byteCount == asset.byteCount else { throw PageChromeCopyError.dependency }
            do { _ = try package.resourceData(for: descriptor) } catch { throw PageChromeCopyError.dependency }
        }
        let prepared = try PageChromeCopyRegistry().prepare(request, document: document, availableImageIDs: assetIDs)
        try Task.checkCancellation()
        return prepared
    }
}

/// Scene-local immutable ownership for the currently open preview. It never
/// mutates canonical content or authoring history.
struct LocalPreviewState: Equatable, Sendable {
    private(set) var snapshot: CanvasPreviewSceneSnapshot?
    private(set) var runtime: LocalPreviewRuntimeSnapshot?
    private(set) var currentPageID: PageID?
    private(set) var backStack: [PageID] = []
    private(set) var forwardStack: [PageID] = []
    private(set) var focusedSectionID: NodeID?
    private(set) var status = "Preview is ready"

    var currentPage: LocalPreviewPageSnapshot? {
        guard let currentPageID else { return nil }
        return runtime?.pages.first { $0.id == currentPageID }
    }
    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }

    mutating func open(plan: CanvasRenderPlan?) {
        runtime = nil
        currentPageID = nil
        backStack = []
        forwardStack = []
        focusedSectionID = nil
        guard let plan else {
            snapshot = nil
            status = "Preview unavailable until the current canvas is ready."
            return
        }
        snapshot = CanvasPreviewSceneSnapshot(
            documentID: plan.identity.documentID,
            revision: plan.identity.revision,
            objects: plan.authoredObjects,
            deterministicDigest: plan.deterministicDigest,
            pageBackground: plan.pageBackground
        )
        status = plan.authoredObjects.isEmpty
            ? "Previewing an empty page. Insert content in the editor, then Refresh Preview."
            : "Previewing revision \(plan.identity.revision). Refresh Preview to adopt later edits."
    }

    mutating func adopt(_ runtime: LocalPreviewRuntimeSnapshot, initialPageID: PageID?) {
        guard !runtime.pages.isEmpty else {
            self.runtime = runtime
            snapshot = nil
            status = "Preview has no website page to display."
            return
        }
        self.runtime = runtime
        let initial = runtime.pages.first(where: { $0.id == initialPageID })
            ?? runtime.pages.first(where: { $0.role == .home })
            ?? runtime.pages[0]
        currentPageID = initial.id
        backStack = []
        forwardStack = []
        focusedSectionID = nil
        adoptPage(initial)
        status = "Previewing \(initial.name) at \(initial.route.rawValue), revision \(runtime.revision)."
    }

    @discardableResult
    mutating func follow(_ link: CanvasPreviewLink) -> Bool {
        guard let runtime else {
            status = "Preview navigation is not ready. Refresh Preview."
            return false
        }
        guard !link.isMissing else {
            status = "This link target is missing. Return to the Interactions Inspector to repair or remove it."
            return false
        }
        let destination: (PageID, NodeID?)?
        switch link.target {
        case .none:
            destination = nil
        case .page(let pageID):
            destination = (pageID, nil)
        case .section(let pageID, let nodeID):
            destination = (pageID, nodeID)
        case .external(let url):
            status = "External target ready: \(URLComponents(string: url)?.host ?? "external site"). Open it outside local Preview."
            return false
        }
        guard let destination,
              let page = runtime.pages.first(where: { $0.id == destination.0 }) else {
            status = "This link target is unavailable. Return to the Interactions Inspector to repair it."
            return false
        }
        if let currentPageID, currentPageID != page.id { backStack.append(currentPageID) }
        currentPageID = page.id
        forwardStack = []
        focusedSectionID = destination.1
        adoptPage(page)
        status = destination.1 == nil
            ? "Navigated to \(page.name), \(page.route.rawValue)."
            : "Navigated to a section on \(page.name), \(page.route.rawValue)."
        return true
    }

    mutating func goBack() {
        guard let destination = backStack.popLast(), let currentPageID,
              let page = runtime?.pages.first(where: { $0.id == destination }) else { return }
        forwardStack.append(currentPageID)
        self.currentPageID = destination
        focusedSectionID = nil
        adoptPage(page)
        status = "Back to \(page.name), \(page.route.rawValue)."
    }

    mutating func goForward() {
        guard let destination = forwardStack.popLast(), let currentPageID,
              let page = runtime?.pages.first(where: { $0.id == destination }) else { return }
        backStack.append(currentPageID)
        self.currentPageID = destination
        focusedSectionID = nil
        adoptPage(page)
        status = "Forward to \(page.name), \(page.route.rawValue)."
    }

    private mutating func adoptPage(_ page: LocalPreviewPageSnapshot) {
        guard let runtime else { return }
        snapshot = .init(documentID: runtime.documentID, revision: runtime.revision,
                         objects: page.objects,
                         deterministicDigest: runtime.deterministicDigest + ":" + page.id.description,
                         pageBackground: page.pageBackground)
    }

    mutating func refresh(plan: CanvasRenderPlan?) {
        guard runtime == nil else {
            status = "Build a refreshed Preview from the current document revision."
            return
        }
        guard let plan else {
            status = "Preview refresh unavailable until the current canvas is ready."
            return
        }
        guard snapshot?.documentID == nil || snapshot?.documentID == plan.identity.documentID else {
            status = "Preview belongs to a different document. Close it and open Preview again."
            return
        }
        guard snapshot?.revision != plan.identity.revision || snapshot?.deterministicDigest != plan.deterministicDigest else {
            status = "Preview already shows the current revision."
            return
        }
        open(plan: plan)
    }

    mutating func noteAlreadyCurrent(revision: UInt64) {
        guard runtime?.revision == revision else { return }
        status = "Preview already shows the current revision."
    }

    mutating func rejectRuntimePreparation() {
        status = snapshot == nil
            ? "Preview could not be prepared. Return to the editor and try Refresh Preview."
            : "Multi-page Preview could not be prepared. The last valid page remains visible; try Refresh Preview."
    }
    mutating func rejectComponentRecovery() {
        status = "Preview needs original component data or a decision about affected custom values. Inspect the component in Properties; recover original data or explicitly remove affected values. The document is unchanged."
            + (snapshot == nil ? "" : " The previous valid snapshot is unchanged.")
    }

    mutating func close() {
        snapshot = nil
        runtime = nil
        currentPageID = nil
        backStack = []
        forwardStack = []
        focusedSectionID = nil
        status = "Preview closed"
    }
}

/// Scene-local Form validation presentation. It retains result categories and
/// stable IDs only; visitor values remain caller-owned and cannot be persisted.
struct LocalFormValidationPreviewState: Equatable, Sendable {
    private(set) var snapshot: FormValidationSnapshot?
    private(set) var status = "Local validation is ready. Submission is unavailable."

    mutating func adopt(_ result: FormValidationSnapshot, expectedDocumentID: DocumentID,
                        revision: UInt64, formID: NodeID) {
        guard result.identity.documentID == expectedDocumentID,
              result.identity.revision == revision, result.identity.formID == formID else {
            status = "Local validation is stale. Review the live form and validate again."
            return
        }
        snapshot = result
        status = result.isValid
            ? "Local form validation passed. Submission is unavailable."
            : "Local validation found \(result.fields.filter { !$0.isValid }.count) field issue\(result.fields.filter { !$0.isValid }.count == 1 ? "" : "s"). Submission is unavailable."
    }

    mutating func reject(_ error: FormValidationError) {
        snapshot = nil
        status = error.localizedDescription
    }

    mutating func invalidate(for document: CanonicalDocument) {
        guard let snapshot, (snapshot.identity.documentID != document.id || snapshot.identity.revision != document.revision) else { return }
        self.snapshot = nil
        status = "Local validation is stale. Review the live form and validate again."
    }
}

enum StaticBuildWorkspacePhase: Equatable, Sendable {
    case idle, preflighting, ready, writing, succeeded(URL), cancelled, stale, failed(String)
}

actor StaticBuildWorker {
    func compile(document: CanonicalDocument, profile: LocalBuildProfileSelection,
                 package: ProjectPackage) -> StaticBuildCompilation {
        StaticBuildCompiler.compile(document: document, profileSelection: profile, package: package)
    }
    func compile(document: CanonicalDocument, profile: LocalBuildProfileSelection,
                 descriptors: [ResourceID: ProjectResourceDescriptor], data: [ResourceID: Data]) -> StaticBuildCompilation {
        StaticBuildCompiler.compile(document: document, profileSelection: profile,
                                    resourceDescriptors: descriptors, resourceData: data,
                                    cancelled: Task.isCancelled)
    }

    func write(plan: LocalStaticBuildPlan, destination: URL, expectedRevision: UInt64,
               replacingExisting: Bool, approvedDestination: StaticExportDestinationIdentity? = nil,
               target: StaticExportTarget = .folder) throws {
        try Task.checkCancellation()
        switch target {
        case .folder:
            try LocalStaticBuildWriter.write(plan, to: destination, expectedRevision: expectedRevision,
                                             replacingExisting: replacingExisting,
                                             approvedDestination: approvedDestination,
                                             cancelled: Task.isCancelled)
        case .zipArchive:
            try LocalStaticBuildWriter.writeZipArchive(plan, to: destination, expectedRevision: expectedRevision,
                                                       replacingExisting: replacingExisting,
                                                       approvedDestination: approvedDestination,
                                                       cancelled: Task.isCancelled)
        }
    }
}

/// Accessibility presentation remains strictly scene-local and intentionally
/// summarizes categories/counts, never visitor-entered values or field text.
struct LocalFormValidationAccessibilitySummary: Equatable, Sendable {
    let label: String
    let value: String
    let hint: String

    init(state: LocalFormValidationPreviewState) {
        label = "Local form validation"
        value = state.status
        hint = "Validate the selected Form locally. Submission is unavailable."
    }
}

private enum CanvasRendererSignposts {
    static let log = OSLog(subsystem: "app.siteforge.SiteForge", category: "canvas-renderer")
}

private enum InsertionSignposts {
    static let log = OSLog(subsystem: "app.siteforge.SiteForge", category: "insertion")
}

enum CanvasTool: String, CaseIterable, Identifiable {
    case select
    case section
    case stack
    case grid
    case frame
    case text
    case image
    case button
    case link
    case form
    case component

    var id: String { rawValue }

    /// The persistent authoring rail stays deliberately bounded at the
    /// practical minimum window. Every other tool remains available through
    /// the adjacent native menu and the central Insert menu/shortcuts.
    static let primaryToolbarTools: [Self] = [.select, .frame, .text, .image, .section]
    static let additionalToolbarTools: [Self] = allCases.filter { !primaryToolbarTools.contains($0) }

    var title: String {
        rawValue.capitalized
    }

    var systemImage: String {
        switch self {
        case .select: "pointer.arrow"
        case .section: "rectangle.split.3x1"
        case .stack: "square.3.layers.3d"
        case .grid: "square.grid.2x2"
        case .frame: "square.dashed"
        case .text: "textformat"
        case .image: "photo"
        case .button: "capsule"
        case .link: "link"
        case .form: "list.bullet.rectangle"
        case .component: "square.stack.3d.up"
        }
    }

    var shortcut: KeyEquivalent {
        switch self {
        case .select: "v"
        case .section: "1"
        case .stack: "2"
        case .grid: "3"
        case .frame: "f"
        case .text: "t"
        case .image: "i"
        case .button: "b"
        case .link: "l"
        case .form: "m"
        case .component: "c"
        }
    }
}

enum NavigatorTab: String, CaseIterable, Identifiable {
    case pages
    case layers
    case elements
    case assets
    case components

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum ElementCatalogAvailability: Equatable {
    case available(CanvasTool)
    case unavailable(String)
}

enum ElementCatalogItem: String, CaseIterable, Identifiable {
    case section, stack, grid, frame, text, heading, image, button, link, form
    case input, emailInput, textArea, checkbox, selectField, submit
    case divider, header, navbar, footer

    var id: String { rawValue }
    var title: String {
        switch self {
        case .navbar: "Navigation"
        case .emailInput: "Email"
        case .textArea: "Text Area"
        case .selectField: "Select"
        default: rawValue.capitalized
        }
    }
    var category: String {
        switch self {
        case .section, .stack, .grid, .frame: "Layout"
        case .text, .heading, .image, .button, .link, .form, .divider: "Basic"
        case .input, .emailInput, .textArea, .checkbox, .selectField, .submit: "Forms"
        case .header, .navbar, .footer: "Site"
        }
    }
    var systemImage: String {
        switch self {
        case .section: "rectangle.split.3x1"
        case .stack: "square.3.layers.3d"
        case .grid: "square.grid.2x2"
        case .frame: "rectangle.dashed"
        case .text: "textformat"
        case .heading: "textformat.size.larger"
        case .image: "photo"
        case .button: "capsule"
        case .link: "link"
        case .form: "list.bullet.rectangle"
        case .input: "text.cursor"
        case .emailInput: "envelope"
        case .textArea: "text.alignleft"
        case .checkbox: "checkmark.square"
        case .selectField: "chevron.up.chevron.down"
        case .submit: "paperplane"
        case .divider: "minus"
        case .header: "rectangle.topthird.inset.filled"
        case .navbar: "rectangle.topthird.inset.filled"
        case .footer: "rectangle.bottomthird.inset.filled"
        }
    }
    var keyboardPath: String {
        switch self {
        case .frame: "F"
        case .text: "T"
        case .image: "I"
        case .button: "B"
        case .link: "L"
        case .form: "No shortcut"
        default: "No shortcut"
        }
    }
    var availability: ElementCatalogAvailability {
        switch self {
        case .section: .available(.section)
        case .stack: .available(.stack)
        case .grid: .available(.grid)
        case .frame: .available(.frame)
        case .text, .heading: .available(.text)
        case .image: .available(.image)
        case .button: .available(.button)
        case .link: .available(.link)
        case .form: .available(.form)
        case .input, .emailInput, .textArea, .checkbox, .selectField, .submit: .available(.text)
        case .divider: .available(.frame)
        case .header, .navbar, .footer: .available(.section)
        }
    }

    var insertionKind: InsertionKind? {
        switch self {
        case .section: .section
        case .stack: .stack
        case .grid: .grid
        case .frame: .frame
        case .text, .heading: .text
        case .image: .image
        case .button: .button
        case .link: .link
        case .form: .form
        case .input, .emailInput, .textArea, .checkbox, .selectField, .submit: .text
        case .divider: .frame
        case .header, .navbar, .footer: .section
        }
    }
    var template: AuthoringElementTemplate? {
        switch self {
        case .heading: .heading
        case .divider: .divider
        case .header: .header
        case .navbar: .navigation
        case .footer: .footer
        case .input: .input
        case .emailInput: .emailInput
        case .textArea: .textArea
        case .checkbox: .checkbox
        case .selectField: .selectField
        case .submit: .submit
        default: nil
        }
    }
    /// The precise bounded behavior this row is allowed to expose.  This is
    /// editor-catalogue metadata, never an authored node or package member.
    var capabilityContract: String {
        if let template {
            return template.formFieldKind != nil
                ? "Inserts a configured \(template.displayName) field into the selected Form through the existing transaction."
                : "Inserts a transactional \(template.rawValue) template using the existing Frame or Section command."
        }
        return switch availability {
        case .available(.section): "Arms the transactional Section insertion path."
        case .available(.stack): "Arms the transactional Stack insertion path."
        case .available(.grid): "Arms the transactional Grid insertion path."
        case .available(.frame): "Arms the existing transactional Frame insertion path."
        case .available(.text): "Arms the existing transactional plain-Text insertion path."
        case .available(.image): "Inserts the selected local image asset through the transactional Image path."
        case .available(.button): "Arms transactional Button insertion with an editable label and navigation intent."
        case .available(.link): "Arms transactional Link insertion with an editable label and navigation intent."
        case .available(.form): "Inserts a transactional Form container. Add Text children, then configure each field in Properties."
        case .available(.select), .available(.component): "No insertion capability is available for this tool."
        case .unavailable(let reason): reason
        }
    }
    var accessibilityDescription: String {
        switch availability {
        case .available: "\(title), \(category) element. Shortcut \(keyboardPath). Inserts through the transactional command registry."
        case .unavailable: "\(title), \(category) element. Not available yet. \(capabilityContract)"
        }
    }
}

/// Catalogue discovery is an editor-only projection; it never changes the
/// insertion registry's availability or authorizes an unavailable element.
enum ElementCatalogSearchPolicy {
    static func results(in items: [ElementCatalogItem], query: String) -> [ElementCatalogItem] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        guard !source.isEmpty else { return items }
        let locale = Locale(identifier: "en_US_POSIX")
        let needle = source.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        return items.filter {
            $0.title.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale).contains(needle)
                || $0.category.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale).contains(needle)
        }
    }
}

enum InspectorTab: String, CaseIterable, Identifiable, Hashable, Sendable {
    case design
    case layout
    case content
    case interactions
    case accessibility

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var availability: InspectorTabAvailability {
        switch self {
        case .design, .layout, .accessibility, .content, .interactions:
            .available
        }
    }

    var accessibilityDescription: String {
        switch availability {
        case .available:
            "\(title) inspector tab."
        case let .unavailable(reason, nextStep):
            "\(title) inspector tab. Not available yet. \(reason) \(nextStep)"
        }
    }
}

enum InspectorSectionDiscovery {
    static func sections(matching query: String, pinned: Set<InspectorTab>) -> [InspectorTab] {
        let terms = String(query.prefix(256)).folding(options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "en_US_POSIX")).split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let matches = InspectorTab.allCases.filter { tab in
            let keywords: String = switch tab {
            case .design: "design fill color opacity layers gradient border radius shadow typography font tracking alignment"
            case .layout: "layout geometry x y width height padding inner spacing gap space between items columns direction breakpoint screen size inherited uses desktop override responsive fluid smooth scaling fixed exact size hug fit content fill available space"
            case .content: "content text image asset component original copy custom value property group choice media action slot fallback default contents attention recovery form"
            case .interactions: "interactions link destination page navigation context button"
            case .accessibility: "accessibility label description alt decorative role focus"
            }
            return terms.allSatisfy(keywords.contains)
        }
        return matches.filter { pinned.contains($0) } + matches.filter { !pinned.contains($0) }
    }
}

enum InspectorTabAvailability: Equatable {
    case available
    case unavailable(reason: String, nextStep: String)
}

enum ViewportPreset: String, CaseIterable, Identifiable {
    case desktop
    case tablet
    case mobile

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var width: Int {
        switch self {
        case .desktop: 1_440
        case .tablet: 768
        case .mobile: 390
        }
    }

    var responsiveBreakpoint: ResponsiveBreakpoint {
        switch self { case .desktop: .desktop; case .tablet: .tablet; case .mobile: .mobile }
    }
}

/// SF-0602: validates editor presentation, never authored node geometry.
enum ViewportWidthPolicy {
    static let minimum = TransformPolicy.minimumDimension
    static let maximum = LayoutPolicy.maximumDimension

    static func isValid(_ width: Double) -> Bool {
        width.isFinite && width >= minimum && width <= maximum
    }

    static func parse(_ text: String, locale: Locale = .current) -> Double? {
        guard case .success(let width) = GeometryInspectorNumberParser.parse(text, locale: locale),
              isValid(width) else { return nil }
        return width
    }

    static func preset(for width: Double) -> ViewportPreset {
        switch ResponsiveBreakpoint.resolving(width: width) {
        case .desktop: .desktop
        case .tablet: .tablet
        case .mobile: .mobile
        }
    }
}

struct ViewportWidthDiagnostic: Equatable, Sendable {
    let requirementID = "SF-0602-008"
    let operation = "commit-inspection-width"
    let sceneIdentifier: String
    let durationMilliseconds: Double
    let failureCategory: String
}

/// Derived inspection context, not a canonical audit/suppression record.
struct ResponsiveLayoutReviewOrigin: Hashable, Sendable {
    let documentID: DocumentID
    let revision: UInt64
    let pageID: PageID
}

struct ResponsiveLayoutReviewDiagnostic: Equatable, Sendable {
    let requirementID = "SF-0606-008"
    let operation: String
    let documentIdentifier: String
    let pageIdentifier: String
    let nodeIdentifier: String?
    let durationMilliseconds: Double
    let failureCategory: String
}

struct ResponsiveLayoutFinding: Identifiable, Equatable, Sendable {
    enum Classification: String, Equatable, Sendable { case review }
    let classification = Classification.review
    enum Boundary: String, Hashable, Sendable { case artboard, clippedContainer }
    enum Edge: String, Hashable, Sendable { case left, right }
    struct ID: Hashable, Sendable {
        let origin: ResponsiveLayoutReviewOrigin
        let nodeID: NodeID
        let width: Double
        let isCurrentSample: Bool
        let boundary: Boundary
        let edge: Edge
    }
    let id: ID
    let breakpoint: ResponsiveBreakpoint
    let containingNodeID: NodeID?
    let objectBounds: WorldRect
    let containingBounds: WorldRect
    let widthSource: String
    var overflow: Double {
        id.edge == .left ? containingBounds.minX - objectBounds.minX
            : objectBounds.maxX - containingBounds.maxX
    }
    var contextDescription: String {
        func format(_ value: Double) -> String {
            let display = GeometryInspectorNumberParser.format(value)
            return value != 0 && display == GeometryInspectorNumberParser.format(0) ? String(value) : display
        }
        return "Review \(id.edge.rawValue) edge: \(format(overflow)) CSS px beyond \(id.boundary == .artboard ? "artboard" : "content clip"). "
            + "X \(format(objectBounds.minX)), width \(format(objectBounds.size.width)); containing X \(format(containingBounds.minX)), width \(format(containingBounds.size.width)). \(widthSource)."
    }
    var nextAction: String {
        "Review element in Properties › Position & Size. Inspect X, Width, responsive sizing and parent padding; no automatic fix is applied."
    }
}

enum ResponsiveLayoutReviewPolicy {
    // Bounded presentation only; the total remains explicit rather than
    // claiming that an omitted row means an all-clear result.
    static let maximumPresentedFindings = 200
    struct Result: Equatable, Sendable {
        let findings: [ResponsiveLayoutFinding]
        let totalCount: Int
    }
    static func inspect(origin: ResponsiveLayoutReviewOrigin, page: DocumentPage,
                        scene: CanvasRenderSceneSnapshot, artboard: WorldRect,
                        width: Double, isCurrentSample: Bool, selectedNodeIDs: [NodeID],
                        drawnPage: DocumentPage? = nil,
                        checkpoint: () throws -> Void = {}) throws -> Result {
        guard origin.pageID == page.id, scene.identity.documentID == origin.documentID,
              scene.identity.revision == origin.revision, ViewportWidthPolicy.isValid(width),
              artboard.isValid, artboard.size.width == width else { throw CanvasRendererError.staleResult }
        guard scene.schemaVersion == CanvasRenderSceneSnapshot.currentSchemaVersion else {
            throw CanvasRendererError.unsupportedSchema(scene.schemaVersion)
        }
        let breakpoint = ResponsiveBreakpoint.resolving(width: width)
        let selected = Set(selectedNodeIDs)
        let ordered = page.canonicalDepthFirstNodes()
        let nodes = Dictionary(uniqueKeysWithValues: ordered.map { ($0.id, $0) })
        // Lane Q07 (SF-0605-003): `drawnPage` is the page the scene was
        // prepared from (container-query rules applied), so an object a Show
        // rule reveals at this width is reviewed like the canvas draws it.
        let visible = (drawnPage ?? page).effectiveVisibleNodeIDs(breakpoint: breakpoint)
        let chrome = Set(page.rootNodeIDs.filter { nodes[$0]?.insertionGeometry == nil } + page.nodes.flatMap { node in
            [CanonicalPageChrome.reference(CanonicalPageChrome.contentKey, on: node),
             CanonicalPageChrome.reference(CanonicalPageChrome.navigationKey, on: node)].compactMap { $0 }
        })
        var clipOwner: [NodeID: NodeID] = [:]
        var viewportDependent = Set<NodeID>()
        for node in ordered {
            try checkpoint()
            if !CanonicalPageFlow.isManaged(node), let mode = CanonicalPositioning.resolve(node)?.mode,
               mode == .fixed || mode == .sticky { viewportDependent.insert(node.id) }
            guard case .node(let parentID) = node.parent, let parent = nodes[parentID] else { continue }
            if viewportDependent.contains(parentID) { viewportDependent.insert(node.id) }
            if DesignBoxStyleCommandRegistry.contentBoxKinds.contains(parent.kind),
               DesignBoxStyleCommandRegistry.resolvedStyle(for: parent)?.clipsContent == true {
                clipOwner[node.id] = parentID
            } else { clipOwner[node.id] = clipOwner[parentID] }
        }
        var objects: [NodeID: CanvasRenderObject] = [:]
        for object in scene.objects {
            try checkpoint()
            guard object.frame.isValid, object.clipRect?.isValid != false else { throw CanvasRendererError.invalidObject(object.id) }
            guard objects.updateValue(object, forKey: object.id) == nil else { throw CanvasRendererError.duplicateObject(object.id) }
        }
        var findings: [ResponsiveLayoutFinding] = []
        var total = 0
        for node in ordered {
            try checkpoint()
            guard !chrome.contains(node.id), visible.contains(node.id),
                  !viewportDependent.contains(node.id),
                  selected.isEmpty || selected.contains(node.id),
                  let object = objects[node.id], object.isVisible else { continue }
            let mode = CanonicalSizingConstraints.effectiveMode(.width, node: node,
                breakpoint: breakpoint, width: width)
            let resolution = CanonicalSizingConstraints.dimensionResolution(.width, node: node,
                breakpoint: breakpoint, width: width)
            let winning = resolution.numericSource?.label
                ?? "\(resolution.modeOrigin == .authored ? "Authored" : "Defaulted") Desktop sizing mode"
            let source = "\(mode.rawValue.capitalized) sizing: \(winning)"
            // Canvas clips at the artboard and at opted-in ancestor clips.
            // Ordinary overflow-visible containers are NOT implicit clips.
            let owner = clipOwner[node.id]
            let bounds = owner == nil ? artboard : (object.clipRect ?? artboard)
            let boundary: ResponsiveLayoutFinding.Boundary = owner == nil ? .artboard : .clippedContainer
            for edge in [ResponsiveLayoutFinding.Edge.left, .right] {
                let crosses = edge == .left ? object.frame.minX < bounds.minX : object.frame.maxX > bounds.maxX
                guard crosses else { continue }
                total += 1
                guard findings.count < maximumPresentedFindings else { continue }
                findings.append(.init(id: .init(origin: origin, nodeID: node.id, width: width,
                    isCurrentSample: isCurrentSample, boundary: boundary, edge: edge),
                    breakpoint: breakpoint, containingNodeID: owner, objectBounds: object.frame,
                    containingBounds: bounds, widthSource: source))
            }
        }
        return .init(findings: findings, totalCount: total)
    }
}

/// Scene-local responsive review. It projects the same canonical resolvers
/// used by layout and rendering; comparison never becomes project content or
/// invents another breakpoint cascade.
struct ResponsiveBreakpointReview: Identifiable, Equatable, Sendable {
    let breakpoint: ResponsiveBreakpoint
    let viewportWidth: Double
    var isCurrentWidthSample = false
    let objectCount: Int
    let visibleCount: Int
    let changedFromDesktopCount: Int
    let geometryOverrideCount: Int
    let containerOverrideCount: Int
    let visibilityOverrideCount: Int
    let fluidValueCount: Int
    let primaryName: String?
    let primaryGeometry: InsertionGeometry?
    let primaryIsVisible: Bool?
    let primaryProvenance: String?
    let primaryFluidSummary: String?
    var layoutFindings: [ResponsiveLayoutFinding] = []
    var totalLayoutFindingCount = 0

    var id: String { breakpoint.rawValue + ":" + String(viewportWidth) + ":" + String(isCurrentWidthSample) }
    var title: String { isCurrentWidthSample ? "Current width · \(breakpoint.title)" : breakpoint.title }
    var differenceSummary: String {
        if isCurrentWidthSample {
            return "Current inspection sample; \(changedFromDesktopCount) differences from the Desktop 1440 reference"
        }
        return breakpoint == .desktop
            ? "Desktop base source"
            : changedFromDesktopCount == 0
                ? "Matches Desktop for this review scope"
                : "\(changedFromDesktopCount) object\(changedFromDesktopCount == 1 ? "" : "s") differ from Desktop"
    }
    var accessibilityValue: String {
        var values = [
            "\(GeometryInspectorNumberParser.format(viewportWidth)) CSS px viewport",
            "\(visibleCount) of \(objectCount) reviewed objects visible",
            differenceSummary,
            "\(totalLayoutFindingCount) horizontal boundary reviews",
            AuthoringLanguage.reviewCustomizationCount(geometryOverrideCount, name: "Custom size or position"),
            AuthoringLanguage.reviewCustomizationCount(containerOverrideCount, name: "Custom layout"),
            AuthoringLanguage.reviewCustomizationCount(visibilityOverrideCount, name: "Custom visibility"),
            Self.count(fluidValueCount, label: "smooth scaling range"),
            AuthoringLanguage.reviewCountsHelp,
        ]
        if let primaryName, let primaryGeometry, let primaryIsVisible, let primaryProvenance {
            values.append("\(primaryName), \(primaryIsVisible ? "visible" : "hidden"), \(primaryProvenance), x \(Self.number(primaryGeometry.origin.x)), y \(Self.number(primaryGeometry.origin.y)), width \(Self.number(primaryGeometry.size.width)), height \(Self.number(primaryGeometry.size.height))")
        }
        if let primaryFluidSummary { values.append(primaryFluidSummary) }
        return values.joined(separator: "; ")
    }
    private static func number(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
    private static func count(_ value: Int, label: String) -> String {
        "\(value) \(label)\(value == 1 ? "" : "s")"
    }
}

enum ResponsiveBreakpointReviewPolicy {
    /// Lane Q07 (SF-0605-003, SF-0602-003): the page a sample draws, prepared
    /// as `WorkspaceScenePreparationWorker` prepares the canvas: components
    /// expanded at the breakpoint, then container-query rules applied at that
    /// breakpoint and width. With a document the shared site Header/Footer is
    /// always composed first (ADR-0165, like the canvas); without a document,
    /// or when no page has rules, nothing else changes. Stored identities are kept.
    static func drawnPage(_ page: DocumentPage, document: CanonicalDocument?,
                          breakpoint: ResponsiveBreakpoint, width: Double) -> DocumentPage {
        // ADR-0165: samples draw the shared site Header/Footer like the canvas.
        let shown = document.map { SiteChromeProjection.composed(page, in: $0) } ?? page
        guard let document,
              document.pages.contains(where: { $0.nodes.contains(where: CanonicalContainerQueries.hasRules) }) else { return shown }
        let expanded = (try? ComponentGraphResolver.resolvedPage(shown, in: document, breakpoint: breakpoint)) ?? shown
        return CanonicalContainerQueries.evaluated(expanded, breakpoint: breakpoint, viewportWidth: width,
                                                   availablePageIDs: Set(document.websitePages.map(\.id)),
                                                   styleSource: document).page
    }

    /// `document` (lane Q07): geometry and visibility come from the page each
    /// sample draws (`drawnPage`); customization counts stay the stored ones.
    static func reviews(page: DocumentPage, selectedNodeIDs: [NodeID], currentViewportWidth: Double? = nil,
                        document: CanonicalDocument? = nil) -> [ResponsiveBreakpointReview] {
        let selected = Set(selectedNodeIDs)
        let authored = page.nodes.filter { $0.insertionGeometry != nil }
        let scoped = selected.isEmpty ? authored : authored.filter { selected.contains($0.id) }
        let desktopWidth = Double(ViewportPreset.desktop.width)
        let desktopPage = drawnPage(page, document: document, breakpoint: .desktop, width: desktopWidth)
        let desktopGeometry = desktopPage.resolvedStructuralGeometry(
            breakpoint: .desktop, viewportWidth: desktopWidth)
        let desktopVisible = desktopPage.effectiveVisibleNodeIDs(breakpoint: .desktop)
        var samples = ViewportPreset.allCases.map { ($0.responsiveBreakpoint, Double($0.width), false) }
        if let width = currentViewportWidth, ViewportWidthPolicy.isValid(width) {
            samples.append((ResponsiveBreakpoint.resolving(width: width), width, true))
        }
        return samples.compactMap { breakpoint, reviewWidth, isCurrent -> ResponsiveBreakpointReview? in
            guard !Task.isCancelled else { return nil }
            let drawn = drawnPage(page, document: document, breakpoint: breakpoint, width: reviewWidth)
            let geometry = drawn.resolvedStructuralGeometry(
                breakpoint: breakpoint, viewportWidth: reviewWidth)
            let visible = drawn.effectiveVisibleNodeIDs(breakpoint: breakpoint)
            let geometryOverrides = breakpoint == .desktop ? 0 : scoped.filter { node in
                GeometryInspectorField.allCases.contains {
                    node.insertionProperty(ResponsiveGeometryResolver.key($0, breakpoint: breakpoint)) != nil
                }
            }.count
            let containerOverrides = breakpoint == .desktop ? 0 : scoped.filter { node in
                ContainerLayoutField.allCases.contains {
                    node.insertionProperty(ResponsiveContainerLayoutResolver.key($0, breakpoint: breakpoint)) != nil
                }
            }.count
            let visibilityOverrides = breakpoint == .desktop ? 0 : scoped.filter {
                $0.insertionProperty(ResponsiveVisibilityResolver.key(breakpoint)) != nil
            }.count
            let fluidValues = scoped.reduce(into: 0) { count, node in
                count += FluidValueTarget.allCases.filter {
                    CanonicalFluidValueCodec.value(for: $0, node: node) != nil
                }.count
            }
            let changed = scoped.filter { node in
                geometry[node.id] != desktopGeometry[node.id]
                    || visible.contains(node.id) != desktopVisible.contains(node.id)
            }.count
            let primary = selectedNodeIDs.compactMap { id in scoped.first { $0.id == id } }.first
            let primaryHasGeometryOverride = primary.map { node in
                breakpoint != .desktop && GeometryInspectorField.allCases.contains {
                    node.insertionProperty(ResponsiveGeometryResolver.key($0, breakpoint: breakpoint)) != nil
                }
            } ?? false
            let primaryHasVisibilityOverride = primary.map {
                breakpoint != .desktop && $0.insertionProperty(ResponsiveVisibilityResolver.key(breakpoint)) != nil
            } ?? false
            let primaryHasFluidGeometry = primary.map { node in
                CanonicalFluidValueCodec.value(for: .width, node: node) != nil
                    || CanonicalFluidValueCodec.value(for: .height, node: node) != nil
            } ?? false
            let provenance: String? = primary.map { _ in
                if breakpoint == .desktop { return "Desktop base" }
                let geometry = primaryHasGeometryOverride ? "authored geometry"
                    : primaryHasFluidGeometry ? "fluid geometry" : "inherited geometry"
                let visibility = primaryHasVisibilityOverride ? "authored visibility" : "inherited visibility"
                return "\(geometry), \(visibility)"
            }
            let fluidSummary = primary.flatMap { node -> String? in
                let values = FluidValueTarget.allCases.compactMap { target -> String? in
                    guard let resolved = CanonicalFluidValueCodec.resolved(
                        target, node: node, viewportWidth: reviewWidth) else { return nil }
                    let display = resolved.rounded() == resolved
                        ? String(Int(resolved)) : String(format: "%.1f", resolved)
                    return "\(target.title) \(display)"
                }
                return values.isEmpty ? nil : "Fluid: " + values.joined(separator: ", ")
            }
            return .init(
                breakpoint: breakpoint,
                viewportWidth: reviewWidth,
                isCurrentWidthSample: isCurrent,
                objectCount: scoped.count,
                visibleCount: scoped.filter { visible.contains($0.id) }.count,
                changedFromDesktopCount: changed,
                geometryOverrideCount: geometryOverrides,
                containerOverrideCount: containerOverrides,
                visibilityOverrideCount: visibilityOverrides,
                fluidValueCount: fluidValues,
                primaryName: primary?.name,
                primaryGeometry: primary.flatMap { geometry[$0.id] },
                primaryIsVisible: primary.map { visible.contains($0.id) },
                primaryProvenance: provenance,
                primaryFluidSummary: fluidSummary
            )
        }
    }
}

actor ResponsiveBreakpointReviewWorker {
    private let sceneWorker = WorkspaceScenePreparationWorker()
    func prepare(document: CanonicalDocument, pageID: PageID, selectedNodeIDs: [NodeID], width: Double) async throws -> [ResponsiveBreakpointReview] {
        try Task.checkCancellation()
        guard let stored = document.pages.first(where: { $0.id == pageID }) else { throw CanvasRendererError.staleResult }
        let page = SiteChromeProjection.composed(stored, in: document)
        var result = ResponsiveBreakpointReviewPolicy.reviews(page: page, selectedNodeIDs: selectedNodeIDs,
            currentViewportWidth: width, document: document)
        let origin = ResponsiveLayoutReviewOrigin(documentID: document.id, revision: document.revision, pageID: pageID)
        for index in result.indices {
            try Task.checkCancellation()
            let sample = result[index]
            let bounds = WorldRect(origin: .init(x: 0, y: 0), size: .init(width: sample.viewportWidth,
                height: CanonicalPageFlow.contentHeight(page, breakpoint: sample.breakpoint, width: sample.viewportWidth)))
            let viewport = try CanvasViewportState(viewportSize: .init(width: sample.viewportWidth, height: 900), contentBounds: bounds)
            let prepared = try await sceneWorker.prepare(.init(document: document, activePageID: pageID,
                activeContainerID: nil, viewport: viewport, surfaceID: .init(),
                breakpoint: sample.breakpoint, viewportWidth: sample.viewportWidth))
            let finding = try ResponsiveLayoutReviewPolicy.inspect(origin: origin, page: page,
                scene: prepared.renderScene, artboard: bounds, width: sample.viewportWidth,
                isCurrentSample: sample.isCurrentWidthSample, selectedNodeIDs: selectedNodeIDs,
                drawnPage: prepared.resolvedPage,
                checkpoint: { try Task.checkCancellation() })
            result[index].layoutFindings = finding.findings
            result[index].totalLayoutFindingCount = finding.totalCount
        }
        try Task.checkCancellation()
        return result
    }
}

enum ShellRegion: String, CaseIterable {
    case navigator = "shell.navigator"
    case canvas = "shell.canvas"
    case inspector = "shell.inspector"
    case statusBar = "shell.status"
}

enum ShellFocus: Hashable {
    case navigatorPages
    case navigatorLayers
    case navigatorElements
    case navigatorAssets
    case navigatorComponents
    case navigatorOverflow
    case navigatorPage(PageID)
    case navigatorDuplicate(PageID)
    case navigatorDelete(PageID)
    case navigatorMore(PageID)
    case navigatorLayer(NodeID)
    case viewportPreset
    case viewportWidth
    case viewportCompare
    case viewportGrid
    case viewportZoomOut
    case viewportZoomIn
    case viewportFitCanvas
    case viewportCanvas
    case inspectorDesign
    case inspectorLayout
    case inspectorContent
    case inspectorInteractions
    case inspectorAccessibility
    case inspectorOverflow
}

enum ShellFocusDirection {
    case forward
    case reverse
}

enum ShellFocusTraversal {
    static func order(pageIDs: [PageID], layerIDs: [NodeID] = []) -> [ShellFocus] {
        [
            .navigatorPages, .navigatorLayers, .navigatorElements, .navigatorAssets, .navigatorComponents,
        ] + pageIDs.flatMap { [.navigatorPage($0), .navigatorMore($0)] }
            + layerIDs.map(ShellFocus.navigatorLayer) + [
            .viewportPreset, .viewportWidth, .viewportCompare, .viewportGrid, .viewportZoomOut, .viewportZoomIn,
            .viewportFitCanvas, .viewportCanvas,
            // Phase C1: three panes. `.inspectorDesign` is the Properties pane.
            .inspectorDesign, .inspectorInteractions, .inspectorAccessibility,
        ]
    }

    static func adjacent(
        to current: ShellFocus?,
        direction: ShellFocusDirection,
        pageIDs: [PageID],
        layerIDs: [NodeID] = []
    ) -> ShellFocus? {
        let values = order(pageIDs: pageIDs, layerIDs: layerIDs)
        guard !values.isEmpty else { return nil }
        guard let current, let index = values.firstIndex(of: current) else {
            return direction == .forward ? values.first : values.last
        }
        let offset = direction == .forward ? 1 : -1
        return values[(index + offset + values.count) % values.count]
    }
}

extension ShellFocus {
    var diagnosticIdentifier: String {
        switch self {
        case .navigatorPages: "navigator.tab.pages"
        case .navigatorLayers: "navigator.tab.layers"
        case .navigatorElements: "navigator.tab.elements"
        case .navigatorAssets: "navigator.tab.assets"
        case .navigatorComponents: "navigator.tab.components"
        case .navigatorOverflow: "navigator.tab.overflow"
        case let .navigatorPage(id): NavigatorPageAccessibility.identifier(for: id)
        case let .navigatorDuplicate(id): "navigator.pageActions.duplicate.\(id.description)"
        case let .navigatorDelete(id): "navigator.pageActions.delete.\(id.description)"
        case let .navigatorMore(id): "navigator.pageActions.more.\(id.description)"
        case let .navigatorLayer(id): "navigator.layer.\(id.description)"
        case .viewportPreset: "canvas.viewport.preset"
        case .viewportWidth: "canvas.viewport.width"
        case .viewportCompare: "canvas.viewport.compare"
        case .viewportGrid: "canvas.grid.toggle"
        case .viewportZoomOut: "canvas.zoom.out"
        case .viewportZoomIn: "canvas.zoom.in"
        case .viewportFitCanvas: "canvas.zoom.fitCanvas"
        case .viewportCanvas: "canvas.interaction"
        // Phase C1: Design, Layout and Content are destinations inside Properties.
        case .inspectorDesign, .inspectorLayout, .inspectorContent: "inspector.tab.properties"
        case .inspectorInteractions: "inspector.tab.interactions"
        case .inspectorAccessibility: "inspector.tab.accessibility"
        case .inspectorOverflow: "inspector.tab.overflow"
        }
    }
}

struct WorkspaceTabRoutingContext: Equatable {
    let isWorkspaceWindowEvent: Bool
    let isKeyWindow: Bool
    let hasAttachedSheet: Bool
    let isTextEditing: Bool
    let hasTransientPresentation: Bool
}

enum WorkspaceTabRoutingPassReason: Equatable {
    case wrongWindow
    case inactiveWindow
    case attachedSheet
    case textEditing
    case transientPresentation
    case noLogicalFocus
    case notMixedFrameworkBoundary
}

enum WorkspaceTabRoutingDecision: Equatable {
    case route(ShellFocus)
    case passThrough(WorkspaceTabRoutingPassReason)
}

enum WorkspaceTabRoutingPolicy {
    static func decision(
        from current: ShellFocus?,
        direction: ShellFocusDirection,
        pageIDs: [PageID],
        layerIDs: [NodeID] = [],
        context: WorkspaceTabRoutingContext
    ) -> WorkspaceTabRoutingDecision {
        guard context.isWorkspaceWindowEvent else { return .passThrough(.wrongWindow) }
        guard context.isKeyWindow else { return .passThrough(.inactiveWindow) }
        guard !context.hasAttachedSheet else { return .passThrough(.attachedSheet) }
        guard !context.isTextEditing else { return .passThrough(.textEditing) }
        guard !context.hasTransientPresentation else {
            return .passThrough(.transientPresentation)
        }
        guard let current else { return .passThrough(.noLogicalFocus) }
        guard let target = ShellFocusTraversal.adjacent(
            to: current,
            direction: direction,
            pageIDs: pageIDs,
            layerIDs: layerIDs
        ) else {
            return .passThrough(.noLogicalFocus)
        }
        guard current == .viewportPreset || target == .viewportPreset else {
            return .passThrough(.notMixedFrameworkBoundary)
        }
        return .route(target)
    }
}

enum NavigatorPageAccessibility {
    static func identifier(for pageID: PageID) -> String {
        "navigator.page.\(pageID.description)"
    }

    static func roleValue(for role: PageRole) -> String {
        switch role {
        case .home: "Home page"
        case .notFound: "Not Found page"
        case .standard: "Standard page"
        case .componentDefinition: "Component definition"
        case .siteChrome: "Site header and footer"
        }
    }
}

enum WorkspaceMetrics {
    static let minimumWindowSize = CGSize(width: 1_100, height: 700)
    static let defaultWindowSize = CGSize(width: 1_280, height: 800)
    static let navigatorWidth: ClosedRange<CGFloat> = 268...360
    static let inspectorWidth: ClosedRange<CGFloat> = 252...420
    static let minimumCanvasWidth: CGFloat = 500
    static let uiTestScreenEdgeInset: CGFloat = 16
    struct SidePaneAllocation: Equatable {
        let navigatorMinimum: CGFloat
        let navigatorMaximum: CGFloat
        let inspectorMinimum: CGFloat
        let inspectorMaximum: CGFloat
    }

    /// Measured complete strips may raise a pane's minimum only when they fit
    /// its existing budget. Increased text/compact panes use explicit overflow;
    /// they cannot steal the canvas minimum or grow the window implicitly.
    static func sidePaneAllocation(windowWidth: CGFloat, navigatorRequired: CGFloat,
                                   inspectorRequired: CGFloat) -> SidePaneAllocation {
        let width = windowWidth.isFinite ? max(minimumWindowSize.width, windowWidth) : minimumWindowSize.width
        let navMax = navigatorMaximumWidth(for: width), inspectorMax = inspectorMaximumWidth(for: width)
        func minimum(_ base: CGFloat, _ maximum: CGFloat, _ required: CGFloat) -> CGFloat {
            guard required.isFinite, required <= maximum else { return base }
            return max(base, required)
        }
        return .init(navigatorMinimum: minimum(navigatorMinimumWidth(for: width), navMax, navigatorRequired),
            navigatorMaximum: navMax,
            inspectorMinimum: minimum(inspectorMinimumWidth(for: width), inspectorMax, inspectorRequired),
            inspectorMaximum: inspectorMax)
    }
    static func navigatorMinimumWidth(for windowWidth: CGFloat) -> CGFloat {
        navigatorWidth.lowerBound
    }

    static func inspectorMinimumWidth(for windowWidth: CGFloat) -> CGFloat {
        windowWidth >= defaultWindowSize.width ? SiteForgeVisualSystem.inspectorIdealWidth : inspectorWidth.lowerBound
    }

    static var workspacePaneOverhead: CGFloat { SiteForgeVisualSystem.toolRailWidth + 3 }

    static func navigatorMaximumWidth(for windowWidth: CGFloat) -> CGFloat {
        let available = windowWidth - minimumCanvasWidth - workspacePaneOverhead
        let inspectorMinimum = inspectorMinimumWidth(for: windowWidth)
        return max(navigatorWidth.lowerBound, min(navigatorWidth.upperBound, available - inspectorMinimum, available * 0.47))
    }

    static func inspectorMaximumWidth(for windowWidth: CGFloat) -> CGFloat {
        let available = windowWidth - minimumCanvasWidth - workspacePaneOverhead - navigatorMaximumWidth(for: windowWidth)
        let compactLimit = inspectorWidth.lowerBound + max(0, windowWidth - minimumWindowSize.width)
        return max(inspectorMinimumWidth(for: windowWidth), min(inspectorWidth.upperBound, available, compactLimit))
    }

    static func navigatorIdealWidth(for windowWidth: CGFloat) -> CGFloat {
        windowWidth <= minimumWindowSize.width ? navigatorWidth.lowerBound : SiteForgeVisualSystem.navigatorIdealWidth
    }

    static func inspectorIdealWidth(for windowWidth: CGFloat) -> CGFloat {
        windowWidth <= minimumWindowSize.width ? inspectorWidth.lowerBound : SiteForgeVisualSystem.inspectorIdealWidth
    }

    static func supportsLayout(at size: CGSize) -> Bool {
        size.width >= minimumWindowSize.width
            && size.height >= minimumWindowSize.height
            && navigatorWidth.lowerBound + minimumCanvasWidth + inspectorWidth.lowerBound + workspacePaneOverhead <= size.width
    }

    static func requestedWindowSize(composition: DebugTestComposition = .current()) -> CGSize? {
        guard composition.value(after: "-SiteForgeWindowSize") == "minimum" else { return nil }
        return minimumWindowSize
    }

    static func requestedReviewFrameSize(composition: DebugTestComposition = .current()) -> CGSize? {
        guard composition.boolValue(after: "-SiteForgeUITestMode") == true else { return nil }
        switch composition.value(after: "-SiteForgeReviewWindowSize") {
        case "start": return CGSize(width: 1_440, height: 780)
        case "workspace": return CGSize(width: 1_440, height: 800)
        case "compact": return minimumWindowSize
        default: return nil
        }
    }

    static func requestedWindowFrameSize(
        contentSize: CGSize,
        currentFrameSize: CGSize,
        currentContentLayoutSize: CGSize
    ) -> CGSize {
        CGSize(
            width: contentSize.width
                + max(0, currentFrameSize.width - currentContentLayoutSize.width),
            height: contentSize.height
                + max(0, currentFrameSize.height - currentContentLayoutSize.height)
        )
    }

    @MainActor static var windowContentMinimum: CGSize {
        let composition = DebugTestComposition.current()
        guard composition.boolValue(after: "-SiteForgeUITestMode") == true,
              let visible = NSScreen.main?.visibleFrame.size else {
            return effectiveMinimumWindowSize(composition: composition)
        }
        let titleBar = NSWindow.frameRect(forContentRect: .zero, styleMask: .titled).height
        return fittedTestContentMinimum(visibleSize: visible, frameOverhead: titleBar,
                                        requested: effectiveMinimumWindowSize(composition: composition))
    }

    static func fittedTestContentMinimum(visibleSize: CGSize, frameOverhead: CGFloat, requested: CGSize) -> CGSize {
        CGSize(width: min(visibleSize.width, requested.width),
               height: min(max(1, visibleSize.height - frameOverhead), requested.height))
    }

    static func effectiveMinimumWindowSize(
        composition: DebugTestComposition = .current()
    ) -> CGSize {
        guard requestedUITestWindowPlacement(composition: composition) != nil
                || requestedReviewFrameSize(composition: composition) != nil else {
            return minimumWindowSize
        }
        // A titled AppKit window cannot move its title bar above the hosted
        // display's menu-bar-safe edge. An explicit Debug/UI-test placement
        // may therefore fit vertically, while retaining the 1100-point
        // product width. Right alignment intentionally lets the window extend
        // beyond the leading display edge so trailing toolbar/status controls
        // remain genuinely pointer-accessible.
        return CGSize(width: minimumWindowSize.width, height: 1)
    }

    static func usesDeterministicUITestPlacement(
        composition: DebugTestComposition = .current()
    ) -> Bool {
        requestedUITestWindowPlacement(composition: composition) != nil
    }

    /// Normal production presentation is the default for both release and
    /// generic automation composition. A named placement is the sole opt-in
    /// escape hatch for constrained-display pointer tests.
    static func usesNormalVisibleFramePresentation(
        composition: DebugTestComposition = .current()
    ) -> Bool {
        requestedUITestWindowPlacement(composition: composition) == nil
    }

    static func requestedUITestWindowPlacement(
        composition: DebugTestComposition = .current()
    ) -> WorkspaceUITestWindowPlacement? {
        guard composition.boolValue(after: "-SiteForgeUITestMode") == true else {
            return nil
        }
        let horizontal = composition.value(after: "-SiteForgeUITestWindowAlignment")
            .flatMap(WorkspaceUITestWindowAlignment.init(rawValue:))
        let vertical = composition.value(after: "-SiteForgeUITestWindowVerticalAlignment")
            .flatMap(WorkspaceUITestWindowVerticalAlignment.init(rawValue:))
        // Window placement is an explicit Debug/UI-test geometry override,
        // not a side effect of enabling the general automation composition.
        // Generic keyboard and accessibility journeys exercise the production
        // minimum and window behavior; only pointer journeys that name an
        // edge receive the AppKit fitting bridge.
        guard horizontal != nil || vertical != nil else { return nil }
        return WorkspaceUITestWindowPlacement(
            horizontal: horizontal ?? .left,
            vertical: vertical ?? .top
        )
    }

    static func uiTestWindowFrame(
        windowFrame: CGRect,
        visibleFrame: CGRect,
        placement: WorkspaceUITestWindowPlacement,
        inset: CGFloat = uiTestScreenEdgeInset
    ) -> CGRect {
        // AppKit keeps a titled window's title bar on screen. Fit explicit
        // Debug/UI-test windows vertically before AppKit can apply a smaller,
        // origin-dependent constraint of its own. Width is deliberately not
        // fitted: the named trailing-edge tests need the real product width
        // with its leading edge outside a narrower hosted display.
        // Preserve a safe boundary at *both* vertical display edges.  The
        // bottom-aligned text-edit journey operates real status-bar controls,
        // so placing the window's lower edge at the visible-frame edge would
        // still leave those controls beneath the automation-safe area.
        let height = min(windowFrame.height, max(1, visibleFrame.height - (2 * inset)))
        let x = switch placement.horizontal {
        case .left: visibleFrame.minX + inset
        case .right: visibleFrame.maxX - windowFrame.width - inset
        }
        let y = switch placement.vertical {
        case .top: visibleFrame.maxY - height - inset
        case .bottom: visibleFrame.minY + inset
        }
        return CGRect(
            x: x,
            y: y,
            width: windowFrame.width,
            height: height
        )
    }

    static func requestedWindowSize(arguments: [String]) -> CGSize? {
        requestedWindowSize(composition: .current(arguments: arguments))
    }
}

/// A small, value-only policy for the normal macOS window. It deliberately
/// has no relationship to canonical project state: AppKit owns restoration,
/// while the policy only decides whether a restored frame is safe to retain.
enum WorkspaceWindowPresentation {
    static let frameAutosaveName = "SiteForge.workspace.window"

    static func acceptsRestoredFrame(
        _ frame: CGRect,
        visibleFrame: CGRect,
        minimumFrameSize: CGSize
    ) -> Bool {
        guard frame.isFiniteRect,
              visibleFrame.isFiniteRect,
              frame.width >= minimumFrameSize.width,
              frame.height >= minimumFrameSize.height,
              frame.intersects(visibleFrame) else { return false }

        // A restored frame must retain a meaningful visible title-bar/pointer
        // target. This rejects an old display's completely off-screen frame
        // without unnecessarily recentering a user-positioned workspace.
        return frame.intersection(visibleFrame).width >= 96
            && frame.intersection(visibleFrame).height >= 96
    }

    static func initialFrame(
        visibleFrame: CGRect,
        restoredFrame: CGRect?,
        minimumFrameSize: CGSize
    ) -> CGRect {
        if let restoredFrame,
           acceptsRestoredFrame(
            restoredFrame,
            visibleFrame: visibleFrame,
            minimumFrameSize: minimumFrameSize
           ) {
            return restoredFrame
        }
        // `visibleFrame` is AppKit's usable display area: it excludes the
        // menu bar and Dock while remaining a normal (non-Space) window. A
        // display narrower than the supported production minimum cannot fit
        // the complete workspace. Preserve the minimum and its trailing
        // controls by aligning that oversized frame to the usable right edge.
        let width = max(visibleFrame.width, minimumFrameSize.width)
        return CGRect(
            x: visibleFrame.maxX - width,
            y: visibleFrame.minY,
            width: width,
            height: visibleFrame.height
        )
    }
}

private extension CGRect {
    var isFiniteRect: Bool {
        [minX, minY, width, height].allSatisfy(\.isFinite)
            && width > 0 && height > 0
    }
}

enum WorkspaceUITestWindowAlignment: String {
    case left
    case right
}

enum WorkspaceUITestWindowVerticalAlignment: String {
    case top
    case bottom
}

struct WorkspaceUITestWindowPlacement: Equatable {
    let horizontal: WorkspaceUITestWindowAlignment
    let vertical: WorkspaceUITestWindowVerticalAlignment
}

/// Named scale fixtures (spec "Performance and scale": standard 100 objects,
/// large 10,000, stress at the documented practical limit). Every fixture page
/// carries exactly one minimum root node.
enum WorkspaceFixtureScale: String {
    case standard
    case large
    /// Fills the canonical node budget shared by insertion, layout and the
    /// resolved render graph (`InsertionPolicy.maximumNodeCount`, 20,000)
    /// exactly, so no further node can be inserted. Above one 4 MiB member the
    /// project is saved as package v2 within the 8 MiB file limit (OD-032,
    /// ADR-0030); persistence tests check that limit explicitly.
    case stress

    static func from(composition: DebugTestComposition = .current()) -> Self? {
        composition.value(after: "-SiteForgeWorkspaceFixture").flatMap(Self.init)
    }

    var pageCount: Int {
        switch self {
        case .standard: 100
        case .large: 10_000
        case .stress: Self.stressPageCount
        }
    }

    /// The blank baseline's pages plus one single-root page per remaining
    /// node in the budget.
    static var stressPageCount: Int {
        let baseline = ProjectCreation.blank()
        let baselineNodes = baseline.pages.reduce(0) { $0 + $1.nodes.count }
        return baseline.pages.count + max(0, InsertionPolicy.maximumNodeCount - baselineNodes)
    }

    func document() -> CanonicalDocument {
        var document = ProjectCreation.blank()
        guard pageCount > document.pages.count else { return document }
        for index in document.pages.count..<pageCount {
            document.pages.append(DocumentPage(
                name: "Fixture Page \(index + 1)",
                route: PageRoute(rawValue: "/fixture-\(index + 1)")
            ))
        }
        return document
    }
}

enum WorkspaceSelectionFixture: String {
    case multiple

    static func from(composition: DebugTestComposition = .current()) -> Self? {
        composition.value(after: "-SiteForgeSelectionFixture").flatMap(Self.init)
    }

    func document() -> CanonicalDocument {
        var document = ProjectCreation.blank()
        guard var page = document.pages.first,
              let structuralRootID = page.rootNodeIDs.first,
              let structuralRootIndex = page.nodes.firstIndex(where: { $0.id == structuralRootID }) else {
            return document
        }
        let extraIDs = [
            NodeID(UUID(uuidString: "77777777-7777-4777-8777-777777777701")!),
            NodeID(UUID(uuidString: "77777777-7777-4777-8777-777777777702")!),
        ]
        page.nodes[structuralRootIndex].childIDs.append(contentsOf: extraIDs)
        page.nodes.append(contentsOf: extraIDs.enumerated().map { offset, id in
            let x = Double(80 + (offset * 280))
            return DocumentNode(
                id: id,
                kind: .frame,
                name: "Fixture Layer \(offset + 1)",
                parent: .node(structuralRootID),
                properties: [
                    NodeProperty(key: .init(rawValue: "layout.x"), value: .number(x), origin: .defaulted),
                    NodeProperty(key: .init(rawValue: "layout.y"), value: .number(120), origin: .defaulted),
                    NodeProperty(key: .init(rawValue: "layout.width"), value: .number(240), origin: .defaulted),
                    NodeProperty(key: .init(rawValue: "layout.height"), value: .number(160), origin: .defaulted),
                    NodeProperty(key: .init(rawValue: "style.fill"), value: .string("surface"), origin: .defaulted),
                ]
            )
        })
        document.pages[0] = page
        return document
    }
}

/// Immutable input for the production workspace-scene projection. Copying the
/// canonical value here is cheap (its arrays are copy-on-write); all tree
/// traversal, geometry resolution, and renderer/selection projection happens
/// on `WorkspaceScenePreparationWorker`, away from the main actor.
struct WorkspaceScenePreparationRequest: Sendable {
    let document: CanonicalDocument
    let activePageID: PageID?
    let activeContainerID: NodeID?
    let isolationRootID: NodeID?
    let forcedStyleState: CanonicalInteractionStyleState
    let viewport: CanvasViewportState
    let surfaceID: CanvasRenderSurfaceID
    let breakpoint: ResponsiveBreakpoint
    let viewportWidth: Double
    let imageResourceData: [AssetID: Data]
    /// OD-038 part 4c (ADR-0086): mirror the layout for a right-to-left language.
    let mirrorsLayoutRightToLeft: Bool
    /// OD-038 (ADR-0087): the language the canvas shows (`nil`: the document
    /// itself). The worker translates `document` for it, off the main actor.
    let displayedLocaleID: SiteLocaleID?

    init(document: CanonicalDocument, activePageID: PageID?, activeContainerID: NodeID?,
         isolationRootID: NodeID? = nil,
         forcedStyleState: CanonicalInteractionStyleState = .default,
         viewport: CanvasViewportState, surfaceID: CanvasRenderSurfaceID,
         breakpoint: ResponsiveBreakpoint = .desktop,
         viewportWidth: Double? = nil,
         imageResourceData: [AssetID: Data] = [:],
         mirrorsLayoutRightToLeft: Bool = false,
         displayedLocaleID: SiteLocaleID? = nil) {
        self.document = document; self.activePageID = activePageID; self.activeContainerID = activeContainerID
        self.isolationRootID = isolationRootID
        self.forcedStyleState = forcedStyleState
        self.viewport = viewport; self.surfaceID = surfaceID; self.breakpoint = breakpoint
        self.viewportWidth = viewportWidth ?? Double(ViewportPreset.allCases.first {
            $0.responsiveBreakpoint == breakpoint
        }?.width ?? ViewportPreset.desktop.width)
        self.imageResourceData = imageResourceData
        self.mirrorsLayoutRightToLeft = mirrorsLayoutRightToLeft
        self.displayedLocaleID = displayedLocaleID
    }

    /// The request with `document` as `displayedLocaleID` shows it, exactly
    /// what export writes for that language; `self` for the default language.
    func displayingShownLanguage() -> WorkspaceScenePreparationRequest {
        guard displayedLocaleID != nil else { return self }
        return WorkspaceScenePreparationRequest(
            document: SiteCanvasLanguage.displayedDocument(document, showing: displayedLocaleID, in: document.localization),
            activePageID: activePageID, activeContainerID: activeContainerID, isolationRootID: isolationRootID,
            forcedStyleState: forcedStyleState, viewport: viewport, surfaceID: surfaceID, breakpoint: breakpoint,
            viewportWidth: viewportWidth, imageResourceData: imageResourceData,
            mirrorsLayoutRightToLeft: mirrorsLayoutRightToLeft)
    }
}

struct WorkspaceScenePreparationResult: Sendable {
    let viewportRequest: CanvasViewportPreparationRequest
    let renderScene: CanvasRenderSceneSnapshot
    let overlays: CanvasEditorOverlaySnapshot
    let selectionScene: SelectionSceneSnapshot?
    let resolvedPage: DocumentPage?
}

struct WorkspaceScenePreparationProgress: Sendable {
    let checkpoint: @Sendable (Int) -> Void

    static let none = WorkspaceScenePreparationProgress(checkpoint: { _ in })
}

enum WorkspaceScenePreparationError: Error, Equatable, Sendable {
    case cancelled
}

/// SF-0407-006 / SF-1502-001: the projection is deliberately actor-isolated
/// so a 10,000-object/page fixture cannot monopolize AppKit's main actor. The
/// returned snapshots retain the exact document, scene, viewport generation,
/// and stable identities that adoption validates later on the main actor.
actor WorkspaceScenePreparationWorker {
    func prepare(
        _ incomingRequest: WorkspaceScenePreparationRequest,
        progress: WorkspaceScenePreparationProgress = .none
    ) throws -> WorkspaceScenePreparationResult {
        var completed = 0
        func checkpoint() throws {
            completed += 1
            if completed.isMultiple(of: 64) {
                progress.checkpoint(completed)
                guard !Task.isCancelled else { throw WorkspaceScenePreparationError.cancelled }
            }
        }

        guard !Task.isCancelled else { throw WorkspaceScenePreparationError.cancelled }
        // OD-038 (ADR-0087): a large site is translated for the shown language
        // here, off the main actor. Identity and revision are unchanged.
        let request = incomingRequest.displayingShownLanguage()
        guard !Task.isCancelled else { throw WorkspaceScenePreparationError.cancelled }
        let identity = CanvasRenderRequestIdentity(
            documentID: request.document.id,
            revision: request.document.revision,
            sceneID: request.viewport.sceneID,
            sceneGeneration: request.document.revision,
            viewportGeneration: request.viewport.generation,
            scale: request.viewport.pixelRatio
        )

        // ADR-0165 (S4 step 7): the canvas, native Preview and selection see
        // the page as composed (shared site Header first, Footer last, with
        // canonical identities); edits route to the owning graph.
        let canonicalPage = request.document.pages.first { $0.id == request.activePageID }
            .map { SiteChromeProjection.composed($0, in: request.document) }
        let expandedPage = try canonicalPage.map {
            try ComponentGraphResolver.resolvedPage($0, in: request.document, breakpoint: request.breakpoint,
                maximumNodes: CanvasRendererPolicy.maximumObjects,
                checkpoint: { if Task.isCancelled { throw WorkspaceScenePreparationError.cancelled } })
        }
        // SF-0605: container queries apply to the expanded page (so rules
        // inside components follow each copy's container) at this breakpoint
        // and width, the same way export's `@container` rules do.
        let activePage = expandedPage.map {
            CanonicalContainerQueries.evaluated($0, breakpoint: request.breakpoint, viewportWidth: request.viewportWidth,
                                                availablePageIDs: Set(request.document.websitePages.map(\.id)),
                                                styleSource: request.document).page
        }
        let allActiveNodes = activePage?.canonicalDepthFirstNodes() ?? []
        // Virtual component section identities exist in the resolved graph,
        // not the canonical package. Resolve each linked page once in this
        // immutable request before deciding whether Preview can follow it.
        var sectionIDsByPage: [PageID: Set<NodeID>] = [:]
        if let activePage {
            sectionIDsByPage[activePage.id] = Set(activePage.nodes.filter { $0.kind == .section }.map(\.id))
        }
        func resolvedLinkIsMissing(_ target: CanonicalLinkTarget) throws -> Bool {
            switch target {
            case .none, .external: return false
            case .page(let id): return !request.document.websitePages.contains { $0.id == id }
            case .section(let pageID, let nodeID):
                guard let destination = request.document.websitePages.first(where: { $0.id == pageID }) else { return true }
                if sectionIDsByPage[pageID] == nil {
                    let resolved = try ComponentGraphResolver.resolvedPage(destination, in: request.document,
                        breakpoint: request.breakpoint, maximumNodes: CanvasRendererPolicy.maximumObjects,
                        checkpoint: { if Task.isCancelled { throw WorkspaceScenePreparationError.cancelled } })
                    sectionIDsByPage[pageID] = Set(resolved.nodes.filter { $0.kind == .section }.map(\.id))
                }
                return sectionIDsByPage[pageID]?.contains(nodeID) != true
            }
        }
        let isolatedNodeIDs: Set<NodeID>? = request.isolationRootID.flatMap { rootID in
            guard let page = activePage, page.nodes.contains(where: { $0.id == rootID }) else { return nil }
            let byID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
            var result = Set<NodeID>(), pending = [rootID]
            while let id = pending.popLast(), result.insert(id).inserted {
                pending.append(contentsOf: byID[id]?.childIDs ?? [])
            }
            return result
        }
        let orderedActiveNodes = isolatedNodeIDs.map { ids in allActiveNodes.filter { ids.contains($0.id) } }
            ?? allActiveNodes
        let unmirroredGeometry = activePage?.resolvedStructuralGeometry(
            breakpoint: request.breakpoint, viewportWidth: request.viewportWidth,
            availablePageIDs: Set(request.document.websitePages.map(\.id))) ?? [:]
        // OD-038 part 4c (ADR-0086): a right-to-left language mirrors the layout
        // the way `dir="rtl"` does in export; frames, clips, hit testing and
        // selection all use the mirrored frames.
        let resolvedGeometry: [NodeID: InsertionGeometry] = if request.mirrorsLayoutRightToLeft, let activePage {
            SiteRightToLeftCanvasLayout.mirrored(unmirroredGeometry, page: activePage,
                breakpoint: request.breakpoint, viewportWidth: request.viewportWidth)
        } else { unmirroredGeometry }
        let effectivelyVisible = activePage?.effectiveVisibleNodeIDs(breakpoint: request.breakpoint) ?? []
        let activeNodesByID = Dictionary(uniqueKeysWithValues: (activePage?.nodes ?? []).map { ($0.id, $0) })
        let reusableStyleIndex = try CanonicalReusableStyleIndex(document: request.document)
        let paintOrderedNodes = orderedActiveNodes.enumerated().sorted { lhs, rhs in
            let lhsZ = CanonicalPositioning.resolve(lhs.element)?.zIndex ?? 0
            let rhsZ = CanonicalPositioning.resolve(rhs.element)?.zIndex ?? 0
            return lhsZ == rhsZ ? lhs.offset < rhs.offset : lhsZ < rhsZ
        }.map(\.element)
        func intersection(_ lhs: WorldRect, _ rhs: WorldRect) -> WorldRect? {
            let minX = max(lhs.minX, rhs.minX), minY = max(lhs.minY, rhs.minY)
            let maxX = min(lhs.maxX, rhs.maxX), maxY = min(lhs.maxY, rhs.maxY)
            guard maxX > minX, maxY > minY else { return nil }
            return .init(origin: .init(x: minX, y: minY), size: .init(width: maxX - minX, height: maxY - minY))
        }
        // A content clip belongs to the eligible ancestor, never to its own
        // border/shadow. Every descendant receives the same resolved clip for
        // raster, hit testing, accessibility and selection projection.
        func inheritedContentClip(for node: DocumentNode) -> WorldRect? {
            var clip = request.viewport.contentBounds
            var current = node.parent
            while case .node(let parentID) = current {
                guard let parent = activeNodesByID[parentID] else { return nil }
                if DesignBoxStyleCommandRegistry.contentBoxKinds.contains(parent.kind),
                   DesignBoxStyleCommandRegistry.resolvedStyle(for: parent)?.clipsContent == true,
                   let parentFrame = resolvedGeometry[parentID]?.frame {
                    guard let next = intersection(clip, parentFrame) else { return nil }
                    clip = next
                }
                current = parent.parent
            }
            return clip
        }
        var renderObjects: [CanvasRenderObject] = []
        var pageBackground: CanvasRenderObject?
        let pageBackgroundID = activePage.flatMap { PageBackgroundPolicy.root(in: $0)?.id }
        let chromeLayoutIDs = Set((activePage?.nodes ?? []).flatMap { owner in
            [CanonicalPageChrome.reference(CanonicalPageChrome.contentKey, on: owner),
             CanonicalPageChrome.reference(CanonicalPageChrome.navigationKey, on: owner)].compactMap { $0 }
        })
        let navigationSurfaceIDs = Set((activePage?.nodes ?? []).compactMap { CanonicalPageChrome.reference(CanonicalPageChrome.navigationKey, on: $0) })
        let managedChromeFrameIDs = Set((activePage?.nodes ?? []).flatMap { owner in
            [CanonicalPageChrome.reference(CanonicalPageChrome.contentKey, on: owner),
             CanonicalPageChrome.isCustom(owner) ? nil : CanonicalPageChrome.reference(CanonicalPageChrome.navigationKey, on: owner)]
                .compactMap { $0 }
        })
        let navigationSnapshots: [NodeID: PageNavigationSnapshot] = Dictionary(uniqueKeysWithValues:
            (activePage?.nodes ?? []).compactMap { node in
                guard navigationSurfaceIDs.contains(node.id) ||
                    (CanonicalPageFlow.role(node) != nil && CanonicalPageChrome.reference(CanonicalPageChrome.navigationKey, on: node) == nil),
                      let page = activePage, let snapshot = CanonicalPageFlow.navigation(owner: node, page: page,
                        document: request.document, breakpoint: request.breakpoint, width: request.viewportWidth) else { return nil }
                return (node.id, snapshot)
            })
        // A closed responsive menu is one authored navigation surface. Its
        // retained links remain inspectable in Layers, but must not paint or
        // create invisible canvas hit/accessibility targets behind the menu.
        let collapsedNavigationMembers = Set(navigationSnapshots.values.filter(\.usesHamburger).flatMap { $0.links.map(\.id) })
        renderObjects.reserveCapacity(orderedActiveNodes.count)

        for node in paintOrderedNodes {
            try checkpoint()
            guard effectivelyVisible.contains(node.id) else { continue }
            guard !collapsedNavigationMembers.contains(node.id) else { continue }
            // A structural Root owns the page's appearance, not an authored
            // object rectangle. Project it separately onto the real artboard;
            // never add it to selection, hit testing or accessibility objects.
            let isPageBackground = node.id == pageBackgroundID && node.insertionGeometry == nil
            guard let authoredGeometry = node.insertionGeometry ?? (isPageBackground
                ? InsertionGeometry(origin: request.viewport.contentBounds.origin, size: request.viewport.contentBounds.size)
                : nil) else { continue }
            guard let inheritedClip = inheritedContentClip(for: node) else { continue }
            let baseFrame = (resolvedGeometry[node.id] ?? authoredGeometry).frame
            let frame = isPageBackground || managedChromeFrameIDs.contains(node.id) ? baseFrame : positionedFrame(
                node: node, base: baseFrame, resolvedGeometry: resolvedGeometry,
                nodesByID: activeNodesByID, viewport: request.viewport.visibleWorldRect
            )
            let style: CanvasPaintStyle = switch node.kind {
            case .frame:
                if case .page(let pageID) = node.parent, pageID == request.activePageID {
                    .page
                } else if node.insertionStringProperty("style.fill") == "surface" {
                    .frameSurface
                } else {
                    .container
                }
            case .section: .sectionSurface
            case .stack: .stackSurface
            case .grid: .gridSurface
            case .text: .textPlaceholder
            case .button: .frameSurface
            case .link: .textPlaceholder
            case .image: .imagePlaceholder
            case .form: .container
            case .component: .container
            }
            let canonicalAppearance = try CanonicalResolvedAppearance.resolve(
                node: node, index: reusableStyleIndex, state: request.forcedStyleState
            )
            let hasForcedFill = request.forcedStyleState != .default
                && node.insertionProperty(CanonicalReusableStyleIndex.stateNamespace
                    + request.forcedStyleState.rawValue + ".fill") != nil
            let resolvedCanonicalLayers: [CanonicalFillLayer] = if hasForcedFill, let color = canonicalAppearance.fill {
                [.solid(id: FillLayerID(node.insertionProperty(
                    CanonicalReusableStyleIndex.stateNamespace + request.forcedStyleState.rawValue + ".id"
                )?.id.rawValue ?? UUID()), color: color)]
            } else {
                LocalColorTokenResolver.resolvedLayers(for: node, in: request.document)
            }
            let fillLayers = resolvedCanonicalLayers.map { layer in
                switch layer.kind {
                case .solid:
                    return CanvasAuthoredFillLayer(
                        id: layer.id.rawValue,
                        kind: .solid,
                        isEnabled: layer.isEnabled,
                        rgba: layer.solidColor.map { [$0.red, $0.green, $0.blue, $0.alpha] },
                        angleDegrees: nil,
                        stops: []
                    )
                case .linearGradient:
                    return CanvasAuthoredFillLayer(
                        id: layer.id.rawValue,
                        kind: .linearGradient,
                        isEnabled: layer.isEnabled,
                        rgba: nil,
                        angleDegrees: layer.normalizedAngleDegrees,
                        stops: layer.stops.map {
                            .init(
                                id: $0.id.rawValue,
                                position: $0.position,
                                rgba: [$0.color.red, $0.color.green, $0.color.blue, $0.color.alpha]
                            )
                        }
                    )
                }
            }
            // SF-0510-003: linked border/corners/shadow resolve through the same
            // rule as Preview and export (own value first, then linked styles).
            let boxStyle = LocalColorTokenResolver.resolvedBoxStyle(for: node,
                tokens: request.document.colorTokens, reusableStyles: reusableStyleIndex)
            let border = boxStyle?.border.map {
                CanvasAuthoredBorder(
                    rgba: [$0.color.red, $0.color.green, $0.color.blue, $0.color.alpha],
                    width: $0.width,
                    style: CanvasBorderStyle(rawValue: $0.style.rawValue) ?? .solid
                )
            }
            let shadow: CanvasAuthoredShadow? = boxStyle?.shadow.flatMap { resolvedShadow in
                guard boxStyle?.shadowEnabled != false else { return nil }
                return CanvasAuthoredShadow(
                    rgba: [resolvedShadow.color.red, resolvedShadow.color.green, resolvedShadow.color.blue, resolvedShadow.color.alpha],
                    offsetX: resolvedShadow.offsetX, offsetY: resolvedShadow.offsetY,
                    blur: resolvedShadow.blur, spread: resolvedShadow.spread
                )
            }
            let typographySource = if navigationSnapshots[node.id]?.usesHamburger == true,
                let page = activePage,
                let shared = CanonicalPageChrome.uniformNavigationTextSource(surface: node, page: page,
                    tokens: request.document.colorTokens) { shared } else { node }
            let resolvedTypography = TypographyCommandRegistry.resolvedTypography(
                for: typographySource, viewportWidth: request.viewportWidth)
                ?? (navigationSnapshots[node.id]?.usesHamburger == true ? CanonicalTypography.defaultValue : nil)
            let typography: CanvasTypography? = resolvedTypography.map { authored in
                let font = ResponsiveTextMetrics.font(family: authored.family,
                    weight: authored.weight.rawValue, size: authored.size)
                var snapshot = CanvasTypography(
                    authoredFamily: authored.family, resolvedFamily: font.family,
                    weight: authored.weight.rawValue, size: authored.size,
                    lineHeight: authored.lineHeight, tracking: authored.tracking,
                    alignment: CanvasTextAlignment(rawValue: authored.alignment.rawValue) ?? .leading,
                    usesFallback: font.usesFallback
                )
                let foreground = if navigationSnapshots[node.id]?.usesHamburger == true, let page = activePage {
                    CanonicalPageChrome.navigationForeground(surface: node, page: page, tokens: request.document.colorTokens)
                } else { LocalColorTokenResolver.textForeground(for: typographySource, tokens: request.document.colorTokens) }
                if let color = foreground {
                    snapshot.foregroundRGBA = [color.red, color.green, color.blue, color.alpha]
                }
                return snapshot
            }
            let authoredImageFill = CanonicalImageFill.resolve(node)
            let imageAssetID = node.kind == .image
                ? node.insertionStringProperty(CanonicalImageStyle.namespace + "assetID").flatMap(AssetID.init(uuidString:))
                : authoredImageFill?.assetID
            let imageAsset = imageAssetID.flatMap { id in
                request.document.imageAssets.first(where: { $0.id == id })
            }
            let imageFit = authoredImageFill.map { CanvasImageFitMode(rawValue: $0.mode.rawValue) ?? .fill }
                ?? node.insertionStringProperty(CanonicalImageStyle.namespace + "fit")
                    .flatMap(CanvasImageFitMode.init(rawValue:))
            let imageFocalX = node.insertionNumberProperty(CanonicalImageStyle.namespace + "focal.x") ?? 0.5
            let imageFocalY = node.insertionNumberProperty(CanonicalImageStyle.namespace + "focal.y") ?? 0.5
            let imageAlt = node.insertionStringProperty(CanonicalImageStyle.namespace + "alt") ?? ""
            let imageDecorative = node.insertionBooleanProperty(CanonicalImageStyle.namespace + "decorative")
            let imageAccessibilityLabel: String? = if node.kind == .image {
                if imageDecorative {
                    "Decorative image: \(imageAsset?.displayName ?? node.name)"
                } else if imageAlt.isEmpty {
                    "Image: \(imageAsset?.displayName ?? node.name); alternative text is empty"
                } else {
                    imageAlt
                }
            } else { nil }
            let authoredAccessibilityName = CanonicalAccessibilityMetadata.value(.name, for: node).0
            let authoredAccessibilityHelp = CanonicalAccessibilityMetadata.value(.help, for: node).0
            let previewLink: CanvasPreviewLink? = if node.kind == .link,
                let target = try? CanonicalLinkTarget.resolve(node), target != .none {
                .init(target: target, context: node.controlContext,
                      isMissing: try resolvedLinkIsMissing(target))
            } else { nil }
            let object = CanvasRenderObject(
                id: node.id,
                frame: frame,
                clipRect: inheritedClip,
                paintOrder: isPageBackground ? -1 : renderObjects.count,
                style: isPageBackground ? .container : style,
                isVisible: !node.selectionBooleanProperty("hidden"),
                accessibilityLabel: authoredAccessibilityName
                    ?? (CanonicalPageFlow.isNavigationLink(node) ? node.controlLabel + " page link"
                        : node.kind == .text ? "Text object" : (imageAccessibilityLabel ?? node.name)),
                accessibilityHelp: authoredAccessibilityHelp ?? (CanonicalPageFlow.isNavigationLink(node)
                    ? (previewLink?.isMissing == true ? "Missing original page. Open Header/Footer settings to repair this reference."
                       : "Authored page-navigation link. Select its Header/Footer owner to edit the destination.") : nil),
                plainText: navigationSnapshots[node.id]?.usesHamburger == true ? "☰ Menu"
                    : (node.kind.isLinkControl ? node.controlLabel : (node.kind == .text ? node.insertionStringProperty("content.text") : nil)),
                displayName: isPageBackground || node.kind.isTextual || chromeLayoutIDs.contains(node.id) ? nil : node.name,
                fillRGBA: fillLayers.isEmpty ? (canonicalAppearance.fill.map { [$0.red, $0.green, $0.blue, $0.alpha] }
                    ?? (node.insertionProperty(CanonicalFillLayerCodec.orderKey) != nil ? [0, 0, 0, 0] : nil)) : nil,
                fillLayers: fillLayers,
                opacity: canonicalAppearance.opacity,
                border: border,
                cornerRadius: boxStyle?.cornerRadius ?? 0,
                shadow: shadow,
                typography: typography,
                imageAssetID: imageAssetID,
                imageIsPixelated: (try? CanonicalQRCode.resolve(node)) != nil ? true : nil,
                imageData: imageAssetID.flatMap { request.imageResourceData[$0] },
                imagePixelWidth: imageAsset?.pixelWidth,
                imagePixelHeight: imageAsset?.pixelHeight,
                imageFitMode: imageFit,
                imageFocalX: imageFocalX,
                imageFocalY: imageFocalY,
                semanticElement: SemanticElementCommandRegistry.resolvedElement(for: node)?.0.rawValue,
                previewLink: previewLink,
                navigation: navigationSnapshots[node.id],
                navigationOwnerID: CanonicalPageFlow.isNavigationLink(node) ? { if case .node(let id) = node.parent { id } else { nil } }() : nil,
                parentNodeID: { if case .node(let id) = node.parent { id } else { nil } }(),
                pageFlowRole: CanonicalPageFlow.role(node)
            )
            if isPageBackground {
                if !fillLayers.isEmpty || canonicalAppearance.fill != nil || imageAssetID != nil {
                    pageBackground = object
                }
            } else { renderObjects.append(object) }
        }

        let rendered = Dictionary(uniqueKeysWithValues: renderObjects.map { ($0.id, $0) })
        var fallbackOrder = renderObjects.count
        var selectionTargets: [SelectionTargetSnapshot] = []
        selectionTargets.reserveCapacity(activePage?.nodes.count ?? 0)
        if let page = canonicalPage {
            let names = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0.name) })
            let structuralRootIDs = Set(page.rootNodeIDs.filter { rootID in
                page.nodes.first(where: { $0.id == rootID })?.insertionGeometry == nil
            })
            for node in page.canonicalDepthFirstNodes() where isolatedNodeIDs?.contains(node.id) ?? true {
                try checkpoint()
                let object = rendered[node.id]
                // The implicit ownership root remains available to Layers once
                // authored children exist, but it never enters canvas traversal
                // or receives a fabricated editor overlay. Its direct children
                // behave as page-level visible objects for selection scope.
                guard object != nil || structuralRootIDs.contains(node.id) || page.nodes.count > 1 else { continue }
                let canonicalParentID: NodeID? = if case .node(let id) = node.parent { id } else { nil }
                let selectionParentID = canonicalParentID.flatMap {
                    structuralRootIDs.contains($0) ? nil : $0
                }
                selectionTargets.append(SelectionTargetSnapshot(
                    id: node.id,
                    pageID: page.id,
                    parentID: selectionParentID,
                    name: node.name,
                    kind: node.kind,
                    parentName: canonicalParentID.flatMap { names[$0] },
                    frame: object?.frame ?? resolvedGeometry[node.id]?.frame ?? request.viewport.contentBounds,
                    clipRect: object?.clipRect,
                    paintOrder: object?.paintOrder ?? fallbackOrder,
                    isVisible: effectivelyVisible.contains(node.id) && (object != nil || structuralRootIDs.contains(node.id)),
                    isLocked: node.selectionBooleanProperty("locked"),
                    isAvailable: object != nil || structuralRootIDs.contains(node.id) || page.nodes.count > 1,
                    participatesInCanvasTraversal: object != nil,
                    isStructuralRoot: structuralRootIDs.contains(node.id)
                ))
                fallbackOrder += 1
            }
        }
        progress.checkpoint(completed)
        guard !Task.isCancelled else { throw WorkspaceScenePreparationError.cancelled }

        let scene = CanvasRenderSceneSnapshot(
            identity: identity,
            surfaceID: request.surfaceID,
            objects: renderObjects,
            pageBackground: pageBackground
        )
        let viewportObjects = renderObjects.map {
            CanvasViewportSceneObject(id: $0.id, bounds: request.viewport.contentBounds)
        }
        let viewportIdentity = CanvasViewportOperationIdentity(
            documentID: request.document.id,
            revision: request.document.revision,
            sceneID: request.viewport.sceneID,
            generation: request.viewport.generation
        )
        let selectionScene = request.activePageID.map {
            SelectionSceneSnapshot(
                identity: identity,
                activePageID: $0,
                activeContainerID: request.activeContainerID,
                targets: selectionTargets
            )
        }
        return WorkspaceScenePreparationResult(
            viewportRequest: CanvasViewportPreparationRequest(
                identity: viewportIdentity,
                viewport: request.viewport,
                objects: viewportObjects
            ),
            renderScene: scene,
            overlays: CanvasEditorOverlaySnapshot(identity: identity, overlays: []),
            selectionScene: selectionScene,
            resolvedPage: activePage
        )
    }

    private func positionedFrame(
        node: DocumentNode,
        base: WorldRect,
        resolvedGeometry: [NodeID: InsertionGeometry],
        nodesByID: [NodeID: DocumentNode],
        viewport: WorldRect
    ) -> WorldRect {
        guard !CanonicalPageFlow.isManaged(node), let positioning = CanonicalPositioning.resolve(node), positioning.mode != .static else { return base }
        func shifted(_ rect: WorldRect) -> WorldRect {
            .init(origin: .init(
                x: rect.origin.x + (positioning.left ?? 0) - (positioning.right ?? 0),
                y: rect.origin.y + (positioning.top ?? 0) - (positioning.bottom ?? 0)
            ), size: rect.size)
        }
        switch positioning.mode {
        case .static: return base
        case .relative: return shifted(base)
        case .absolute:
            let containing: WorldRect = if case .node(let parentID) = node.parent,
                nodesByID[parentID] != nil, let frame = resolvedGeometry[parentID]?.frame { frame } else { viewport }
            let x = positioning.left.map { containing.minX + $0 }
                ?? positioning.right.map { containing.maxX - $0 - base.size.width } ?? base.origin.x
            let y = positioning.top.map { containing.minY + $0 }
                ?? positioning.bottom.map { containing.maxY - $0 - base.size.height } ?? base.origin.y
            return .init(origin: .init(x: x, y: y), size: base.size)
        case .fixed:
            let x = positioning.left.map { viewport.minX + $0 }
                ?? positioning.right.map { viewport.maxX - $0 - base.size.width } ?? base.origin.x
            let y = positioning.top.map { viewport.minY + $0 }
                ?? positioning.bottom.map { viewport.maxY - $0 - base.size.height } ?? base.origin.y
            return .init(origin: .init(x: x, y: y), size: base.size)
        case .sticky:
            let shifted = shifted(base)
            let top = positioning.top.map { viewport.minY + $0 } ?? shifted.origin.y
            return .init(origin: .init(x: shifted.origin.x, y: max(shifted.origin.y, top)), size: shifted.size)
        }
    }
}

enum LocalPreviewRuntimeError: Error, Equatable, Sendable {
    case cancelled
    case noWebsitePages
    case componentRecoveryRequired
    case invalidViewportWidth
}

/// SF-0606-002/003/007: runs the responsive audit for one page. Each sample
/// is prepared exactly as the canvas and Preview prepare it, off the main
/// actor, and checked with `CanonicalResponsiveAudit`. Cancellation is
/// checked between samples and inside each check.
enum ResponsiveAuditRunner {
    static func run(document: CanonicalDocument, pageID: PageID,
                    samples: [ResponsiveAuditSample] = ResponsiveAuditSample.standard) async throws -> ResponsiveAuditReport {
        guard let stored = document.pages.first(where: { $0.id == pageID }) else { throw CanvasRendererError.staleResult }
        let page = SiteChromeProjection.composed(stored, in: document)
        let worker = WorkspaceScenePreparationWorker()
        var findings: [ResponsiveAuditFinding] = []
        for sample in samples {
            try Task.checkCancellation()
            let bounds = WorldRect(origin: .init(x: 0, y: 0), size: .init(width: sample.width,
                height: CanonicalPageFlow.contentHeight(page, breakpoint: sample.breakpoint, width: sample.width)))
            // Lane V14a: the browser's viewport starts at the page's top-left
            // corner, so fixed, sticky and page-level absolute objects are
            // placed from there, not from the editor's default scroll origin.
            let viewport = try CanvasViewportState(worldOrigin: .init(x: 0, y: 0),
                                                   viewportSize: .init(width: sample.width, height: 900),
                                                   contentBounds: bounds, pixelRatio: .init(1))
            let prepared = try await worker.prepare(.init(document: document, activePageID: pageID, activeContainerID: nil,
                viewport: viewport, surfaceID: CanvasRenderSurfaceID(), breakpoint: sample.breakpoint, viewportWidth: sample.width))
            guard let evaluated = prepared.resolvedPage else { throw CanvasRendererError.staleResult }
            findings += try CanonicalResponsiveAudit.findings(page: evaluated, canonicalPage: page,
                objects: prepared.renderScene.objects, sample: sample, checkpoint: { try Task.checkCancellation() })
        }
        return .init(documentID: document.id, revision: document.revision, pageID: pageID, samples: samples, findings: findings)
    }
}

/// SF-0605-008 / SF-0606-008: sanitized record of one container-query edit,
/// responsive-audit run or finding suppression. It holds the requirement,
/// operation, hashed stable identities (node or page), a count, timing and a
/// failure category, never raw identifiers, names, text or setting values.
struct ResponsiveAuthoringDiagnostic: Equatable, Sendable {
    let requirementID: String
    let operation: String
    let identifiers: [String]
    let findingCount: Int
    let durationMilliseconds: Int
    let failureCategory: String

    init(requirementID: String, operation: String, identifiers: [String], findingCount: Int = 0,
         durationMilliseconds: Int, error: Error?) {
        self.requirementID = requirementID
        self.operation = operation
        self.identifiers = identifiers.map {
            DiagnosticStableIdentifier.sanitize($0, domain: .document, kind: "responsive-target")
        }
        self.findingCount = findingCount
        self.durationMilliseconds = durationMilliseconds
        failureCategory = Self.category(for: error)
    }

    static func category(for error: Error?) -> String {
        guard let error else { return "none" }
        // The scene worker's only error is cancellation.
        if error is CancellationError || error is WorkspaceScenePreparationError { return "cancelled" }
        if let error = error as? CanvasRendererError, error == .staleResult { return "stale" }
        guard let error = error as? CommandExecutionError else { return "unexpected" }
        switch error {
        case .disabled: return "refused"
        case .cancelled: return "cancelled"
        case .revisionExhausted: return "revision-exhausted"
        case .invalidResult: return "invalid-result"
        }
    }
}

/// Builds every website page through the same immutable scene resolver used
/// by the authoring canvas. The result is side-effect free: Preview navigation
/// never selects an editor page or creates document/history mutations.
actor LocalPreviewRuntimeCompiler {
    private let sceneWorker = WorkspaceScenePreparationWorker()

    func compile(document: CanonicalDocument, package: ProjectPackage, pixelRatio: CanvasPixelRatio,
                 breakpoint: ResponsiveBreakpoint = .desktop, viewportWidth: Double? = nil) async throws -> LocalPreviewRuntimeSnapshot {
        let input = try ProjectImageResourceSnapshot(document: document, package: package)
        return try await compile(document: document, imageResourceData: input.images,
                                 pixelRatio: pixelRatio, breakpoint: breakpoint, viewportWidth: viewportWidth)
    }

    func compile(
        document: CanonicalDocument,
        imageResourceData: [AssetID: Data],
        pixelRatio: CanvasPixelRatio,
        breakpoint: ResponsiveBreakpoint = .desktop,
        viewportWidth: Double? = nil
    ) async throws -> LocalPreviewRuntimeSnapshot {
        let pages = document.pages.filter { $0.role.isWebsiteRoute }
        guard !pages.isEmpty else { throw LocalPreviewRuntimeError.noWebsitePages }
        for instance in CanonicalComponentGraph.outputInstances(in: document) {
            guard !Task.isCancelled else { throw LocalPreviewRuntimeError.cancelled }
            guard try !CanonicalComponentOverrides.requiresRecovery(instance: instance, document: document) else {
                throw LocalPreviewRuntimeError.componentRecoveryRequired
            }
        }
        var snapshots: [LocalPreviewPageSnapshot] = []
        snapshots.reserveCapacity(pages.count)
        var pageDigests: [String] = []
        let width = viewportWidth ?? Double(ViewportPreset.allCases.first { $0.responsiveBreakpoint == breakpoint }?.width
                           ?? ViewportPreset.desktop.width)
        guard ViewportWidthPolicy.isValid(width) else { throw LocalPreviewRuntimeError.invalidViewportWidth }
        let resolvedBreakpoint = viewportWidth == nil ? breakpoint : ResponsiveBreakpoint.resolving(width: width)
        for page in pages {
            guard !Task.isCancelled else { throw LocalPreviewRuntimeError.cancelled }
            let bounds = WorldRect(origin: .init(x: 0, y: 0), size: .init(width: width,
                height: CanonicalPageFlow.contentHeight(SiteChromeProjection.composed(page, in: document),
                    breakpoint: resolvedBreakpoint, width: width)))
            // Lane V14a: Preview shows the page from its top-left corner, as the
            // browser does; fixed, sticky and page-level absolute objects are
            // placed from there, not from the editor's default scroll origin.
            let viewport = try CanvasViewportState(
                worldOrigin: .init(x: 0, y: 0),
                viewportSize: .init(width: width, height: 900),
                contentBounds: bounds,
                pixelRatio: pixelRatio
            )
            let result = try await sceneWorker.prepare(.init(
                document: document,
                activePageID: page.id,
                activeContainerID: nil,
                viewport: viewport,
                surfaceID: CanvasRenderSurfaceID(),
                breakpoint: resolvedBreakpoint,
                viewportWidth: width,
                imageResourceData: imageResourceData
            ))
            snapshots.append(.init(
                id: page.id, name: page.name, route: page.route, role: page.role,
                viewportBounds: bounds, objects: result.renderScene.objects,
                pageBackground: result.renderScene.pageBackground
            ))
            // Reuse the authored-paint digest, including the structural page
            // surface: a color-only change must invalidate Preview as well.
            pageDigests += [page.id.description, page.route.rawValue,
                CanvasRendererCore().previewSnapshot(from: result.renderScene).deterministicDigest]
        }
        let material = pageDigests.joined(separator: "\u{0}")
        return .init(documentID: document.id, revision: document.revision, pages: snapshots,
                     deterministicDigest: ProjectResourceStore.digest(Data(material.utf8)))
    }
}

private struct InspectorAnnouncementContext {
    let breakpoint: ResponsiveBreakpoint
    let orderedNodeIDs: [NodeID]

    func matches(breakpoint: ResponsiveBreakpoint, orderedNodeIDs: [NodeID]) -> Bool {
        self.breakpoint == breakpoint && self.orderedNodeIDs == orderedNodeIDs
    }
}

/// A scene-local query projection; it never becomes a document preference or
/// changes page identity, route order, selection, or the canonical revision.
enum PageSearchPolicy {
    static func results(in pages: [DocumentPage], query: String) -> [DocumentPage] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        guard !source.isEmpty else { return pages }
        let locale = Locale(identifier: "en_US_POSIX")
        let needle = source.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        return pages.filter { page in
            page.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale).contains(needle)
                || page.route.rawValue.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale).contains(needle)
        }
    }
}

/// Filters the already-authorized Layers projection; a query cannot expose
/// hidden targets or reorder the current page's paint/selection hierarchy.
enum LayerSearchPolicy {
    static func results(
        in targets: [SelectionTargetSnapshot], query: String, kind: NodeKind? = nil
    ) -> [SelectionTargetSnapshot] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        let locale = Locale(identifier: "en_US_POSIX")
        let needle = source.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        return targets.filter {
            (kind == nil || $0.kind == kind)
                && (source.isEmpty || $0.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale).contains(needle))
        }
    }
}

/// Quick Open composes the same current-document/page projections as the two
/// navigators; it owns no index and cannot authorize an unavailable target.
enum QuickOpenSearchPolicy {
    static func results(
        pages: [DocumentPage], layers: [SelectionTargetSnapshot], query: String,
        scope: QuickOpenScope = .all, hasSelectedImageAsset: Bool = false,
        assets: [ImageAsset] = [], components: [DocumentPage] = []
    ) -> (pages: [DocumentPage], layers: [SelectionTargetSnapshot], actions: [QuickOpenViewAction], insertions: [QuickOpenInsertAction], pageActions: [QuickOpenPageAction], assets: [ImageAsset], components: [DocumentPage]) {
        (
            scope.includesPages ? PageSearchPolicy.results(in: pages, query: query) : [],
            scope.includesLayers ? LayerSearchPolicy.results(in: layers, query: query) : [],
            scope.includesActions ? QuickOpenViewAction.matches(query) : [],
            scope.includesActions ? QuickOpenInsertAction.matches(query, hasSelectedImageAsset: hasSelectedImageAsset) : [],
            scope.includesActions ? QuickOpenPageAction.matches(query) : [],
            scope == .all ? QuickOpenAssetSearchPolicy.results(in: assets, query: query) : [],
            scope == .all ? Array(ComponentSearchPolicy.results(in: components, query: query).prefix(100)) : []
        )
    }
}

enum QuickOpenPageAction: String, CaseIterable, Identifiable {
    case newPage
    var id: String { rawValue }
    var title: String { "New Page…" }
    static func matches(_ query: String) -> [Self] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        guard !source.isEmpty else { return allCases }
        return titleMatches(source, title: Self.newPage.title) ? [.newPage] : []
    }
}

private func titleMatches(_ query: String, title: String) -> Bool {
    let locale = Locale(identifier: "en_US_POSIX")
    return title.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        .contains(query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale))
}

enum ComponentSearchPolicy {
    static func results(in definitions: [DocumentPage], query: String) -> [DocumentPage] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        guard !source.isEmpty else { return definitions }
        return definitions.filter { titleMatches(source, title: $0.name) }
    }

    static func organizedResults(
        in definitions: [DocumentPage],
        snapshot: ComponentDependencySnapshot?,
        query: String,
        filter: ComponentCollectionFilter,
        sort: ComponentCollectionSort
    ) -> [DocumentPage] {
        var matches = results(in: definitions, query: query)
        guard let snapshot else { return matches }
        matches = matches.filter { definition in
            guard let entry = snapshot.entry(for: definition.id) else { return filter == .all }
            switch filter {
            case .all: return true
            case .inUse: return !entry.usages.isEmpty
            case .unused: return entry.usages.isEmpty
            case .issues: return !entry.issues.isEmpty
            }
        }
        switch sort {
        case .canonical:
            break
        case .name:
            matches.sort {
                let comparison = $0.name.localizedStandardCompare($1.name)
                return comparison == .orderedAscending
                    || (comparison == .orderedSame && $0.id.description < $1.id.description)
            }
        case .usage:
            matches.sort {
                let lhs = snapshot.entry(for: $0.id)?.usages.count ?? 0
                let rhs = snapshot.entry(for: $1.id)?.usages.count ?? 0
                return lhs == rhs ? $0.id.description < $1.id.description : lhs > rhs
            }
        }
        return matches
    }
}

enum ComponentCollectionFilter: String, CaseIterable, Identifiable, Sendable {
    case all, inUse, unused, issues
    var id: String { rawValue }
    var title: String {
        switch self { case .all: "All"; case .inUse: "In Use"; case .unused: "Unused"; case .issues: "Issues" }
    }
}

enum ComponentCollectionSort: String, CaseIterable, Identifiable, Sendable {
    case canonical, name, usage
    var id: String { rawValue }
    var title: String {
        switch self { case .canonical: "Project Order"; case .name: "Name"; case .usage: "Most Used" }
    }
}

struct ComponentDetailsRequest: Identifiable, Equatable {
    let id: PageID
    let documentID: DocumentID
    let instanceID: NodeID?
}

struct ComponentDependencySnapshot: Equatable, Sendable {
    static let maximumDefinitions = 1_000
    static let maximumNodes = 10_000

    struct Usage: Identifiable, Equatable, Sendable {
        var id: NodeID { nodeID }
        let definitionID: PageID
        let pageID: PageID
        let pageName: String
        let nodeID: NodeID
        let containerID: NodeID?
        let containerName: String?
        let isHidden: Bool

        var locationLabel: String {
            containerName.map { "\(pageName) › \($0)" } ?? pageName
        }
    }

    enum Issue: String, Equatable, Sendable {
        case missingDefinition = "Missing component definition"
        case missingAsset = "Missing image asset"
        case missingToken = "Missing color token"
        case missingStyle = "Missing reusable style"
        case cyclicDependency = "Component dependency cycle"
        case overrideConflict = "Unresolved component override"
        case missingActionDestination = "Missing component action destination"
        case capacityExceeded = "Component dependency index capacity exceeded"

        var presentation: String {
            switch self {
            case .missingDefinition: "Original component unavailable"
            case .missingAsset: "Image unavailable — locate or replace it"
            case .missingToken: "Color token unavailable — recover or choose an available color"
            case .missingStyle: "Reusable style unavailable — recover it or remove its link"
            case .cyclicDependency: "Components link back to each other — remove the circular link"
            case .overrideConflict: "Custom values need attention — inspect the affected copy"
            case .missingActionDestination: "Destination unavailable — choose another destination"
            case .capacityExceeded: "Component inspection is at its limit — remove unused components or open a smaller project"
            }
        }
    }

    struct Entry: Identifiable, Equatable, Sendable {
        var id: PageID { definitionID }
        let definitionID: PageID
        let name: String
        let usages: [Usage]
        let directDefinitionIDs: [PageID]
        let transitiveDefinitionIDs: [PageID]
        let assetIDs: [AssetID]
        let tokenIDs: [ColorTokenID]
        let styleIDs: [ReusableStyleID]
        let textProperties: [ExposedComponentTextProperty]
        let visibilityProperties: [ExposedComponentVisibilityProperty]
        let choiceProperties: [ExposedComponentChoiceProperty]
        let mediaProperties: [ExposedComponentMediaProperty]
        let actionProperties: [ExposedComponentActionProperty]
        let actionPageIDs: [PageID]
        let slotProperties: [ExposedComponentSlotProperty]
        let propertyOrganization: [CanonicalComponentOrganization.Entry]
        let overrideConflicts: [ComponentOverrideConflictFinding]
        let authoredOverrideCount: Int
        let overrideConflictCount: Int
        let issues: [Issue]
        let dependentDefinitionIDs: [PageID]

        var canRemoveWithoutDetach: Bool {
            usages.isEmpty && dependentDefinitionIDs.isEmpty && issues.isEmpty
        }
        /// OD-034: uses inside other definitions are detached by the same
        /// transaction as page uses.
        var canDetachUses: Bool { !(usages.isEmpty && dependentDefinitionIDs.isEmpty) && issues.isEmpty }
        var isTransferable: Bool { issues.isEmpty }
        var transferStatus: String {
            isTransferable
                ? "Transferable with supported local dependencies"
                : "Transfer blocked: " + issues.map(\.rawValue).joined(separator: ", ")
        }
    }

    let documentID: DocumentID
    let revision: UInt64
    let entries: [Entry]
    let unresolvedUsages: [Usage]

    func entry(for id: PageID) -> Entry? { entries.first { $0.definitionID == id } }

    static func build(document: CanonicalDocument) throws -> Self {
        guard document.componentDefinitions.count <= maximumDefinitions,
              document.pages.reduce(0, { $0 + $1.nodes.count }) <= maximumNodes else {
            throw ComponentDependencyIndexError.capacityExceeded
        }
        let definitions = document.componentDefinitions
        let definitionsByID = Dictionary(uniqueKeysWithValues: definitions.map { ($0.id, $0) })
        let assetIDs = Set(document.imageAssets.map(\.id))
        let tokenIDs = Set(document.colorTokens.map(\.id))
        let styleIndex = try CanonicalReusableStyleIndex(document: document)
        let styleIDs = Set(styleIndex.byID.keys)
        let websiteNodes = Dictionary(uniqueKeysWithValues: document.websitePages.flatMap(\.nodes).map { ($0.id, $0) })
        var usages: [PageID: [Usage]] = [:]
        var unresolved: [Usage] = []
        for page in document.websitePages {
            let nodesByID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
            for node in page.nodes where node.kind == .component {
                guard let definitionID = CanonicalComponentReference.definitionID(for: node) else { continue }
                let containerID: NodeID? = if case .node(let id) = node.parent { id } else { nil }
                let usage = Usage(
                    definitionID: definitionID, pageID: page.id, pageName: page.name, nodeID: node.id,
                    containerID: containerID, containerName: containerID.flatMap { nodesByID[$0]?.name },
                    isHidden: node.selectionBooleanProperty("hidden")
                )
                if definitionsByID[definitionID] == nil { unresolved.append(usage) }
                else { usages[definitionID, default: []].append(usage) }
            }
        }
        let direct = Dictionary(uniqueKeysWithValues: definitions.map { definition in
            (definition.id, Set(definition.nodes.compactMap(CanonicalComponentReference.definitionID)))
        })
        var dependents: [PageID: Set<PageID>] = [:]
        for (owner, dependencies) in direct {
            for dependency in dependencies { dependents[dependency, default: []].insert(owner) }
        }
        var entries: [Entry] = []
        for definition in definitions {
            if Task.isCancelled { throw CancellationError() }
            let referencedAssets = Set(definition.nodes.flatMap { node in
                [CanonicalImageStyle.namespace + "assetID", CanonicalImageFill.assetKey].compactMap {
                    node.insertionStringProperty($0).flatMap(AssetID.init(uuidString:))
                }
            })
            // Review R10-F11: appearance overrides of inner copies name tokens too.
            let referencedTokens = Set(definition.nodes.flatMap(CanonicalGraphReferences.tokens))
            let referencedStyles = Set(try definition.nodes.flatMap(CanonicalReusableStyleIndex.strictlyDecodedAppliedIDs))
            var issues: Set<Issue> = []
            if definition.nodes.filter({ $0.kind.isLinkControl }).contains(where: {
                (try? CanonicalLinkTarget.resolve($0).isMissing(in: document)) == true
            }) { issues.insert(.missingActionDestination) }
            if !referencedAssets.isSubset(of: assetIDs) { issues.insert(.missingAsset) }
            if !referencedTokens.isSubset(of: tokenIDs) { issues.insert(.missingToken) }
            if !referencedStyles.isSubset(of: styleIDs) { issues.insert(.missingStyle) }
            let directIDs = direct[definition.id, default: []]
            if directIDs.contains(where: { definitionsByID[$0] == nil }) { issues.insert(.missingDefinition) }
            var transitive = Set<PageID>(), visiting = Set<PageID>()
            func visit(_ id: PageID) {
                guard visiting.insert(id).inserted else { issues.insert(.cyclicDependency); return }
                for next in direct[id, default: []] {
                    if next == definition.id { issues.insert(.cyclicDependency) }
                    if transitive.insert(next).inserted, definitionsByID[next] != nil { visit(next) }
                }
                visiting.remove(id)
            }
            visit(definition.id); transitive.remove(definition.id)
            var authoredOverrideCount = 0
            var overrideConflictCount = 0
            var overrideConflicts: [ComponentOverrideConflictFinding] = []
            var actionTargets = Set(definition.nodes.filter { $0.kind.isLinkControl }.compactMap { try? CanonicalLinkTarget.resolve($0) })
            for usage in usages[definition.id, default: []] {
                guard let instance = websiteNodes[usage.nodeID] else { continue }
                let resolved = try CanonicalComponentOverrides.resolve(instance: instance, document: document)
                overrideConflicts += try CanonicalComponentOverrides.conflicts(instance: instance, document: document)
                for entry in resolved {
                    if case .action(let target) = entry.effectiveValue {
                        actionTargets.insert(target)
                        if target.isMissing(in: document) { issues.insert(.missingActionDestination) }
                    }
                    switch entry.resolution {
                    case .inherited: break
                    case .authored: authoredOverrideCount += 1
                    case .conflict: authoredOverrideCount += 1; overrideConflictCount += 1
                    }
                }
            }
            if overrideConflictCount > 0 { issues.insert(.overrideConflict) }
            entries.append(Entry(
                definitionID: definition.id, name: definition.name,
                usages: usages[definition.id, default: []].sorted { lhs, rhs in
                    if lhs.pageName != rhs.pageName { return lhs.pageName < rhs.pageName }
                    if lhs.locationLabel != rhs.locationLabel { return lhs.locationLabel < rhs.locationLabel }
                    return lhs.nodeID.description < rhs.nodeID.description
                },
                directDefinitionIDs: directIDs.sorted { $0.description < $1.description },
                transitiveDefinitionIDs: transitive.sorted { $0.description < $1.description },
                assetIDs: referencedAssets.sorted { $0.description < $1.description },
                tokenIDs: referencedTokens.sorted { $0.description < $1.description },
                styleIDs: referencedStyles.sorted { $0.description < $1.description },
                textProperties: CanonicalComponentText.properties(in: definition),
                visibilityProperties: CanonicalComponentVisibility.properties(in: definition),
                choiceProperties: CanonicalComponentChoice.properties(in: definition),
                mediaProperties: CanonicalComponentMedia.properties(in: definition),
                actionProperties: CanonicalComponentAction.properties(in: definition),
                actionPageIDs: Set(actionTargets.compactMap { target -> PageID? in
                    switch target {
                    case .page(let id), .section(let id, _): return id
                    case .none, .external: return nil
                    }
                }).sorted { $0.description < $1.description },
                slotProperties: CanonicalComponentSlot.properties(in: definition),
                propertyOrganization: CanonicalComponentOrganization.entries(in: definition),
                overrideConflicts: overrideConflicts.sorted { $0.id < $1.id },
                authoredOverrideCount: authoredOverrideCount,
                overrideConflictCount: overrideConflictCount,
                issues: issues.sorted { $0.rawValue < $1.rawValue },
                dependentDefinitionIDs: dependents[definition.id, default: []].sorted { $0.description < $1.description }
            ))
        }
        return .init(documentID: document.id, revision: document.revision, entries: entries,
                     unresolvedUsages: unresolved.sorted { $0.nodeID.description < $1.nodeID.description })
    }
}

enum ComponentDependencyIndexError: Error, Equatable, LocalizedError, Sendable {
    case capacityExceeded
    var errorDescription: String? {
        "Component dependency inspection exceeds the bounded local index. Narrow the project before retrying."
    }
}

actor ComponentDependencyIndexWorker {
    func build(document: CanonicalDocument) throws -> ComponentDependencySnapshot {
        try ComponentDependencySnapshot.build(document: document)
    }
}

enum QuickOpenAssetSearchPolicy {
    static let displayLimit = 100
    static func results(in assets: [ImageAsset], query: String) -> [ImageAsset] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        guard !source.isEmpty else { return Array(assets.prefix(displayLimit)) }
        return Array(assets.filter {
            titleMatches(source, title: $0.displayName) || titleMatches(source, title: $0.originalFilename)
        }.prefix(displayLimit))
    }
}

enum AssetUsageFilter: String, CaseIterable, Identifiable {
    case all, used, unused
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    func includes(_ usageCount: Int) -> Bool {
        switch self {
        case .all: true
        case .used: usageCount > 0
        case .unused: usageCount == 0
        }
    }
}

enum QuickOpenScope: String, CaseIterable, Identifiable {
    case all, pages, layers, actions
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var includesPages: Bool { self == .all || self == .pages }
    var includesLayers: Bool { self == .all || self == .layers }
    var includesActions: Bool { self == .all || self == .actions }
}

/// A closed, non-destructive editor-action surface. Canonical insertions live
/// in QuickOpenInsertAction and reuse the existing validated command boundary.
enum QuickOpenViewAction: String, CaseIterable, Identifiable {
    case fitDocument, actualSize, toggleGrid

    var id: String { rawValue }
    var title: String {
        switch self {
        case .fitDocument: "Fit Document"
        case .actualSize: "Actual Size"
        case .toggleGrid: "Toggle Grid"
        }
    }

    static func matches(_ query: String) -> [Self] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        guard !source.isEmpty else { return allCases }
        let locale = Locale(identifier: "en_US_POSIX")
        let needle = source.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        return allCases.filter {
            $0.title.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale).contains(needle)
        }
    }

    @MainActor
    func perform(on state: WorkspaceShellState) {
        switch self {
        case .fitDocument: state.performViewportCommand(CanvasViewportCommand(.fitDocument))
        case .actualSize: state.performViewportCommand(CanvasViewportCommand(.actualSize))
        case .toggleGrid: state.isWorldGridVisible.toggle()
        }
    }
}

/// A closed Quick Open projection of the existing Insert-menu commands. The
/// command registry still owns validation, canonical mutation, and history.
enum QuickOpenInsertAction: String, CaseIterable, Identifiable {
    case frame, text, section, stack, grid, button, link, form, selectedImage, importImage

    var id: String { rawValue }
    var title: String {
        switch self {
        case .selectedImage: "Insert Selected Image"
        case .importImage: "Import and Insert Image…"
        default: "Insert \(rawValue.capitalized) at Center"
        }
    }
    var insertionKind: InsertionKind? {
        switch self {
        case .selectedImage, .importImage: .image
        default: InsertionKind(rawValue: rawValue)
        }
    }

    static func matches(_ query: String, hasSelectedImageAsset: Bool) -> [Self] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        let locale = Locale(identifier: "en_US_POSIX")
        let needle = source.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        return allCases.filter { action in
            (action != .selectedImage || hasSelectedImageAsset)
                && (source.isEmpty || action.title.folding(
                    options: [.caseInsensitive, .diacriticInsensitive], locale: locale
                ).contains(needle))
        }
    }

    @MainActor
    func isAvailable(on state: WorkspaceShellState) -> Bool {
        switch self {
        case .importImage: true
        case .selectedImage: state.selectedAssetID != nil && state.insertionAvailability(.image).isEnabled
        default: insertionKind.map { state.insertionAvailability($0).isEnabled } ?? false
        }
    }

    @MainActor
    @discardableResult
    func perform(on state: WorkspaceShellState) -> Bool {
        guard isAvailable(on: state) else { return false }
        switch self {
        case .selectedImage: state.insertSelectedImage()
        case .importImage: state.importImages(insertFirst: true)
        default:
            guard let insertionKind else { return false }
            state.performDefaultInsertion(insertionKind, provenance: .accessibility)
        }
        return true
    }
}

/// Scene-only MRU; invalid IDs are removed when projected against the live
/// document, and no query or visit history is serialized into a project.
enum QuickOpenRecentPagePolicy {
    static func recording(_ id: PageID, in current: [PageID], limit: Int = 8) -> [PageID] {
        guard limit > 0 else { return [] }
        return Array(([id] + current.filter { $0 != id }).prefix(limit))
    }

    static func available(_ ids: [PageID], in pages: [DocumentPage]) -> [DocumentPage] {
        let byID = Dictionary(uniqueKeysWithValues: pages.map { ($0.id, $0) })
        return ids.compactMap { byID[$0] }
    }
}

enum QuickOpenRecentLayerPolicy {
    static func recording(_ id: NodeID, in current: [NodeID], limit: Int = 8) -> [NodeID] {
        guard limit > 0 else { return [] }
        return Array(([id] + current.filter { $0 != id }).prefix(limit))
    }

    static func available(_ ids: [NodeID], in layers: [SelectionTargetSnapshot]) -> [SelectionTargetSnapshot] {
        let byID = Dictionary(uniqueKeysWithValues: layers.map { ($0.id, $0) })
        return ids.compactMap { byID[$0] }
    }
}

@MainActor
final class WorkspaceShellState: ObservableObject {
    static let requirementIDs: Set<String> = [
        "SF-0201-002",
        "SF-0201-004",
        "SF-0201-006",
        "SF-0201-008",
        "SF-0203-006",
        "SF-0203-008",
        "SF-0602-002",
        "SF-0602-006",
        "SF-1102-002", "SF-1102-003", "SF-1102-004", "SF-1102-006",
        "SF-1201-001", "SF-1201-002", "SF-1201-003", "SF-1201-004", "SF-1201-006",
        "SF-1902-006",
        "SF-1902-008",
        "SF-0401-001", "SF-0401-002", "SF-0401-003", "SF-0401-004",
        "SF-0401-005", "SF-0401-006", "SF-0401-007", "SF-0401-008",
        "SF-0402-001", "SF-0402-002", "SF-0402-003", "SF-0402-004",
        "SF-0402-005", "SF-0402-006", "SF-0402-007", "SF-0402-008",
        "SF-0403-001", "SF-0403-002", "SF-0403-003", "SF-0403-004",
        "SF-0403-005", "SF-0403-006", "SF-0403-007", "SF-0403-008",
        "SF-0404-001", "SF-0404-002", "SF-0404-003", "SF-0404-004",
        "SF-0404-005", "SF-0404-006", "SF-0404-007", "SF-0404-008",
        "SF-0405-001", "SF-0405-002", "SF-0405-003", "SF-0405-004",
        "SF-0405-005", "SF-0405-006", "SF-0405-007", "SF-0405-008",
        "SF-0406-001", "SF-0406-002", "SF-0406-003", "SF-0406-004",
        "SF-0406-005", "SF-0406-006", "SF-0406-007", "SF-0406-008",
        "SF-0409-001", "SF-0409-002", "SF-0409-003", "SF-0409-004",
        "SF-0409-005", "SF-0409-006", "SF-0409-007", "SF-0409-008",
    ]

    @Published var selectedTool: CanvasTool = .select
    @Published var navigatorTab: NavigatorTab = .pages
    /// Lane C2 (S1, owner 2:11 PM): editor-only Navigator disclosure memory and the
    /// per-scene Layers/outline caches. Not published: only the outline views observe it.
    /// R6-F9 (lane F2): UI-test launches never read or write disclosure memory.
    let navigatorOutline = NavigatorOutlineStore(
        persists: DebugTestComposition.current().boolValue(after: "-SiteForgeUITestMode") != true)
    @Published var selectedPageID: PageID?
    @Published var inspectorTab: InspectorTab = .design
    @Published var inspectorSectionQuery = ""
    @Published var pinnedInspectorSections: Set<InspectorTab> = []
    /// Phase C1 (owner 2026-12-01 2:11 PM): the remembered collapsed Inspector
    /// sections of this window (SceneStorage via InspectorSectionPersistence).
    /// Editor presentation only; never document state.
    @Published var collapsedInspectorSections: Set<InspectorSectionID> = InspectorSectionID.defaultCollapsed
    /// Sections a reveal request opened without changing the saved preference.
    @Published private(set) var revealedInspectorSections: Set<InspectorSectionID> = []
    @Published private(set) var inspectorSectionRevealRequest: InspectorSectionRevealRequest?
    @Published var inspectorTransferField: GeometryInspectorField = .width
    @Published private(set) var inspectorWorkflowAnnouncement = "Inspector discovery is local to this window."
    @Published private(set) var formattingTransferStatus = "Base formatting only; geometry, content and existing state variants stay unchanged."
    @Published private(set) var isPreparingFormattingCopy = false
    @Published private(set) var isPastingFormatting = false
    @Published private var preparedFormattingCopies: [FormattingFamily: PreparedFormattingCopy] = [:]
    private var preparedFormattingCapture: FormattingActionCapture?
    private var copiedFormattingClipboard: (changeCount: Int, family: FormattingFamily)?
    private let formattingWorker = FormattingTransferWorker()
    private var formattingCopyRequestID = UUID()
    private var formattingPasteRequestID = UUID()
    private var formattingPasteTask: Task<Void, Never>?
    private var pendingFormattingAdoption: (documentID: DocumentID, revision: UInt64, message: String)?
    @Published private(set) var lastFormattingFailureCategory = "none"
    @Published private(set) var lastFormattingDiagnostic: FormattingTransferDiagnostic?
    // The existing viewport is the sole owner: presets are reference actions,
    // while the displayed scope follows its actual CSS/layout width.
    var viewportLayoutWidth: Double { viewportState.contentBounds.size.width }
    var viewportPreset: ViewportPreset {
        get { ViewportWidthPolicy.preset(for: viewportLayoutWidth) }
        set { _ = commitViewportWidth(Double(newValue.width)) }
    }
    @Published private(set) var viewportWidthStatus = "Width is scene-local CSS pixels; project geometry is unchanged."
    @Published private(set) var lastViewportWidthDiagnostic: ViewportWidthDiagnostic?
    @Published private var preparedResponsiveReviews: [ResponsiveBreakpointReview] = []
    private var responsiveReviewContext: ResponsiveInspectorEditContext?
    private var responsiveReviewGeneration: UInt64?
    var responsiveBreakpointReviews: [ResponsiveBreakpointReview] {
        guard responsiveReviewContext == responsiveInspectorEditContext,
              responsiveReviewGeneration == viewportState.generation else { return [] }
        return preparedResponsiveReviews
    }
    @Published private(set) var isPreparingResponsiveComparison = false
    @Published private(set) var responsiveComparisonStatus = "Compare representative and current widths; findings are geometric Review suggestions, not automatic errors."
    @Published private(set) var responsiveLayoutReviewStatus = ""
    private var responsiveLayoutReviewStatusContext: ResponsiveInspectorEditContext?
    @Published private(set) var responsiveLayoutInspectorRequestID: UUID?
    var hasCurrentResponsiveLayoutInspectorRequest: Bool {
        responsiveLayoutInspectorRequestID != nil && responsiveLayoutReviewStatusContext == responsiveInspectorEditContext
    }
    @Published private(set) var responsiveComparisonFailureCategory = "none"
    @Published private(set) var lastResponsiveLayoutReviewDiagnostic: ResponsiveLayoutReviewDiagnostic?
    private struct PendingResponsiveLayoutReview {
        let finding: ResponsiveLayoutFinding
        let sceneID: CanvasViewportSceneID
        let generation: UInt64
        let openingSelection: [NodeID]
    }
    private var pendingResponsiveLayoutReview: PendingResponsiveLayoutReview?
    @Published var isResponsiveComparisonPresented = false {
        didSet {
            let request = UUID(); responsivePresentationRequestID = request
            Task { @MainActor [weak self] in
                await Task.yield()
                guard let self, self.responsivePresentationRequestID == request else { return }
                self.scheduleResponsiveComparison()
            }
        }
    }
    @Published private(set) var viewportState: CanvasViewportState
    @Published private(set) var preparedViewportScene: PreparedCanvasViewportScene?
    @Published private(set) var canvasRenderPlan: CanvasRenderPlan?
    @Published private(set) var canvasRendererFailure: CanvasRendererError?
    @Published private(set) var selectionState = SelectionState()
    @Published private(set) var selectionOverlayPlan: SelectionOverlayPlan?
    @Published private(set) var pageFlowMarker: WorldRect?
    private struct PageFlowGesture {
        let nodeID: NodeID
        let identity: DesignInspectorOperationIdentity
        let frame: WorldRect
        let heightScope: LayoutInspectorDraftScope?
        var resizesHeight: Bool { heightScope != nil }
        var target: Double
        /// Lane PBM / U3 (SF-0404): the Header/Footer height floor for this
        /// scope, computed once at begin. A drag stops here instead of failing
        /// document validation on release.
        var minimumHeight = 1.0
        var reachedMinimum = false
    }
    private var pageFlowGesture: PageFlowGesture?
    @Published private(set) var selectionMarqueePresentation: SelectionMarqueePresentation?
    @Published private(set) var selectionFailure: SelectionCommandError?
    @Published private(set) var lastSelectionAnnouncement = "No object selected"
    @Published private(set) var insertionSession = InsertionSession()
    @Published private(set) var insertionFailure: InsertionError?
    @Published private(set) var lastInsertionAnnouncement = "Insertion inactive"
    @Published private(set) var dragDropSession = DragDropSession()
    @Published private(set) var dragDropFailure: DragDropError?
    @Published private(set) var lastDragDropAnnouncement = "Drag and drop inactive"
    @Published private(set) var lastClipboardAnnouncement = "Clipboard editing inactive"
    @Published var isClipboardComponentPreflightPresented = false
    @Published private(set) var pendingClipboardComponentSummary: ClipboardComponentTransferSummary?
    @Published private(set) var textEditingSession = InlineTextEditingSession()
    @Published private(set) var textEditingFailure: TextEditError?
    @Published private(set) var lastTextEditingAnnouncement = "Text editing inactive"
    @Published private(set) var transformSession = TransformSession()
    @Published private(set) var transformFailure: TransformError?
    @Published private(set) var lastTransformAnnouncement = "Transform inactive"
    /// R16-F1 / R19-F2 (owner 2026-12-01 12:52, U3/U6): why the last canvas press
    /// can't move or resize. Shown in the status bar and posted once to VoiceOver
    /// when that press drags past the click slop; cleared by the next press.
    @Published private(set) var canvasPointerRefusal: String?
    /// The refused press whose drag has not been explained yet (a click says nothing).
    private var refusedPointerPress: (start: WorldPoint, explanation: String)?
    @Published private(set) var geometryInspectorFailure: GeometryInspectorError?
    @Published private(set) var lastGeometryInspectorAnnouncement = "Layout Inspector inactive"
    @Published private(set) var lastSizingConstraintAnnouncement = "Sizing constraints inactive"
    @Published private(set) var containerLayoutFailure: ContainerLayoutError?
    @Published private(set) var lastContainerLayoutAnnouncement = "Container layout inactive"
    @Published private(set) var fluidValueFailure: FluidValueCommandError?
    @Published private(set) var lastFluidValueAnnouncement = "Fluid values inactive"
    private var fluidValueAnnouncementContext: ResponsiveInspectorEditContext?
    private var fluidValueAnnouncementTarget: FluidValueTarget?
    @Published private(set) var responsiveVisibilityFailure: ResponsiveVisibilityError?
    @Published private(set) var lastResponsiveVisibilityAnnouncement = "Breakpoint visibility inactive"
    private var containerLayoutAnnouncementContext: InspectorAnnouncementContext?
    private var responsiveVisibilityAnnouncementContext: InspectorAnnouncementContext?
    @Published private(set) var designInspectorFailure: DesignInspectorError?
    @Published private(set) var lastDesignInspectorAnnouncement = "Design Inspector inactive"
    @Published var forcedStyleState: CanonicalInteractionStyleState = .default {
        didSet {
            guard forcedStyleState != oldValue else { return }
            lastDesignInspectorAnnouncement = forcedStyleState == .default
                ? "Previewing the default authored state"
                : "Previewing the \(forcedStyleState.rawValue) authored state"
            scheduleScenePreparation()
        }
    }
    @Published var pageSearchText = ""
    @Published var layerSearchText = ""
    @Published var layerKindFilter: NodeKind?
    @Published var isQuickOpenPresented = false
    private var pendingQuickOpenPageCreationDocumentID: DocumentID?
    @Published private(set) var recentPageIDs: [PageID] = []
    private var recentPageDocumentID: DocumentID?
    @Published private(set) var recentLayerIDs: [NodeID] = []
    private var recentLayerDocumentID: DocumentID?
    @Published var assetSearchText = ""
    @Published var assetFavoritesOnly = false
    @Published var assetUsageFilter: AssetUsageFilter = .all
    @Published var assetFolderFilter: String?
    @Published var assetTagFilter: String?
    @Published var selectedAssetID: AssetID?
    @Published private(set) var isAddingFooterContent = false
    @Published private(set) var lastFooterContentAnnouncement = ""
    @Published private(set) var footerContentCompletion = UUID()
    private let footerContentWorker = FooterContentWorker()
    private var footerContentTask: Task<Void, Never>?
    @Published private(set) var isImportingImages = false
    @Published private(set) var isImportingFonts = false
    @Published private(set) var lastFontAnnouncement = ""
    @Published private(set) var isImportingMedia = false
    @Published private(set) var lastMediaAnnouncement = ""
    @Published private(set) var lastAssetAnnouncement = "No image asset selected"
    @Published private(set) var imageThumbnailData: [AssetID: Data] = [:]
    @Published private(set) var imageInspectorFailure: ImageInspectorError?
    @Published private(set) var lastImageInspectorAnnouncement = "Image Inspector inactive"
    @Published private(set) var lastLinkInspectorAnnouncement = "Button and Link properties"
    @Published private(set) var lastFormInspectorAnnouncement = "Form field properties"
    @Published var pageEditorRequest: PageEditorRequest?
    @Published var pageChromeCopySheet: PageChromeCopySheetRequest?
    @Published private(set) var pageChromeCopyStatus = "Independent editable copies. Later source edits do not propagate. Existing chrome is kept."
    @Published private(set) var isPreparingPageChromeCopy = false
    @Published private(set) var isAwaitingPageChromeCopyAdoption = false
    @Published private(set) var pageChromeCopiedTargets: [PageID] = []
    @Published private(set) var lastPageChromeCopyDiagnostic: PageChromeCopyDiagnostic?
    private let pageChromeCopyWorker = PageChromeCopyWorker()
    private var pageChromeCopyTask: Task<Void, Never>?
    private var pageChromeCopyOperationID = UUID()
    private var pageChromeCopyStarted: UInt64?
    private var pendingPageChromeCopyAdoption: (documentID: DocumentID, revision: UInt64, message: String)?
    @Published private(set) var pageAnnouncement = ""
    @Published private(set) var componentAnnouncement = ""
    @Published var componentDetailsRequest: ComponentDetailsRequest?
    @Published var componentSearchText = ""
    @Published var componentCollectionFilter: ComponentCollectionFilter = .all
    @Published var componentCollectionSort: ComponentCollectionSort = .canonical
    @Published private(set) var componentDependencySnapshot: ComponentDependencySnapshot?
    @Published private(set) var isComponentDependencyIndexing = false
    @Published var highlightedComponentDefinitionID: PageID?
    @Published private(set) var editingComponentID: PageID? {
        // OD-033: variant editing belongs to the open definition.
        didSet { if editingComponentID != oldValue { endVariantEditing() } }
    }
    /// ADR-0165 (OD-165 D4 first slice): Edit Site Header isolation. The site
    /// chrome graph is the active page, so canvas drag, resize, insert and
    /// reorder work on it unchanged. Editor-only state.
    @Published private(set) var editingSiteChrome = false
    private var siteChromeReturnPageID: PageID?
    private var componentReturnContext: ComponentDefinitionReturnContext?
    private var pendingAssetUsageReveal: (documentID: DocumentID, pageID: PageID, nodeID: NodeID)?
    private(set) var linkInspectorDiagnostics: [LinkInspectorDiagnostic] = []
    @Published private(set) var snapResolution: SnapResolution?
    @Published private(set) var isSnappingSuppressed = false
    /// Scene-local editor orientation preference; never canonical project data.
    @Published var isWorldGridVisible: Bool
    /// SF-0206-003: resolved project grid interval (minor, points at 100%).
    @Published private(set) var worldGridSpacing = ProjectPreferences.defaultGridSpacing
    @Published private(set) var selectedGuideID: GuideID?
    @Published private(set) var guideEditingSession = GuideEditingSession()
    @Published private(set) var guideFailure: GuideCommandError?
    @Published private(set) var lastGuideAnnouncement = "No authored guide selected"
    @Published private(set) var viewportFailure: CanvasViewportError?
    @Published private(set) var lastViewportAnnouncement = "Canvas viewport at 100 percent"
    @Published private(set) var canvasInteractionCount = 0
    @Published private(set) var isolationRootID: NodeID?
    @Published private(set) var lastIsolationAnnouncement = "Canvas isolation inactive"
    @Published var isFocusModeEnabled = false
    @Published private(set) var isPresentationMode = false
    @Published var isPreviewPresented = false {
        didSet {
            if isPreviewPresented {
                cancelDragDrop()
                cancelInsertion(resetTool: true)
                cancelTransform()
                cancelGuideEditing()
                cancelTextEditing()
            }
        }
    }
    @Published private(set) var previewState = LocalPreviewState()
    let browserPreview = BrowserPreviewController()
    @Published var isBrowserPreviewPresented = false
    @Published var isWebsiteSettingsPresented = false
    @Published private(set) var websiteSettingsDraftIdentity: DesignInspectorOperationIdentity?
    @Published private(set) var websiteSettingsStatus = ""
    /// OD-189 (lane QZ): page title/description translations are applied inside
    /// Website Settings as their own undo steps while its form stays open. They
    /// live on the page root, not in the website metadata, so the revision the
    /// sheet's last one produced and the metadata the sheet opened with let
    /// Apply follow that revision (`websiteSettingsApplyIdentity`).
    private var websiteSettingsTranslationRevision: UInt64?
    private var websiteSettingsOpeningMetadata: WebsiteMetadata?

    /// SF-1306 (OD-043, ADR-0040): the open Compare Versions sheet, or nil.
    @Published var projectComparisonRequest: ProjectComparisonRequest?

    /// `visual` (OD-050b, registry `versions.compare.visual`) opens the Visual view.
    func presentProjectComparison(baseline: ProjectSnapshotID? = nil, target: ProjectSnapshotID? = nil, visual: Bool = false) {
        guard FeatureFlagStore.shared.isEnabled(.versionComparison) else { return }
        guard prepareForWorkspaceAction(.context) else { return }
        projectComparisonRequest = ProjectComparisonRequest(
            baseline: baseline, target: target,
            startsVisual: visual && FeatureFlagStore.shared.isEnabled(.renderedComparison))
    }

    /// SF-0906 (OD-046, ADR-0041): the Component Libraries sheet. Closing it
    /// re-reads the records, so Remove All Library Records clears the notice.
    @Published var isComponentLibrariesPresented = false {
        didSet {
            if oldValue && !isComponentLibrariesPresented { refreshComponentLibraryDamage(announce: false) }
        }
    }

    /// SF-0906-004/005 (audit finding 5, LANE-Q04 follow-up): why this
    /// project's component library records cannot be read, or nil. While set,
    /// the lifecycle keeps every component definition and color token
    /// read-only until File > Component Libraries… > Remove All Library
    /// Records. Read when another document opens and when the sheet closes.
    @Published private(set) var componentLibraryDamageMessage: String?
    private var componentLibraryDamageDocumentID: DocumentID?
    /// R5-F4: the package generation and library record members last read.
    private var componentLibraryDamageGeneration: UInt64?
    private var componentLibraryDamageMembers: [ProjectPackageMember] = []

    func presentComponentLibraries() {
        guard FeatureFlagStore.shared.isEnabled(.componentLibraries) else { return }
        guard prepareForWorkspaceAction(.context) else { return }
        isComponentLibrariesPresented = true
    }

    /// Re-reads the records with the same classification as the commit guard
    /// (`ComponentLibraries.protection`). Announces damage only when it is new.
    @discardableResult
    func refreshComponentLibraryDamage(announce: Bool) -> String? {
        componentLibraryDamageDocumentID = documentSession.document.id
        componentLibraryDamageGeneration = lifecycle.projectGeneration
        componentLibraryDamageMembers = lifecycle.componentLibraryRecordMembers
        let message: String?
        do {
            _ = try lifecycle.componentLibraryIndex()
            message = nil
        } catch let error as ComponentLibraryError {
            message = ComponentLibraries.unverifiableRecordsMessage(error)
        } catch {
            message = ComponentLibraries.unverifiableRecordsMessage(.corrupt)
        }
        let isNew = message != componentLibraryDamageMessage
        componentLibraryDamageMessage = message
        if announce, isNew, let message { announcementPoster.post(message) }
        return message
    }

    /// A project opening replaces the document identity; edits keep it.
    /// R5-F4 (SF-0906-004): Revert to Saved and opening a copy with the same
    /// document identity replace the records too, so re-read (and announce new
    /// damage) when the package changed and its library record members differ.
    /// Ordinary edits leave the package generation alone and stay O(1).
    private func synchronizeComponentLibraryDamage(_ document: CanonicalDocument) {
        if document.id == componentLibraryDamageDocumentID {
            let generation = lifecycle.projectGeneration
            guard generation != componentLibraryDamageGeneration else { return }
            componentLibraryDamageGeneration = generation
            guard lifecycle.componentLibraryRecordMembers != componentLibraryDamageMembers else { return }
        }
        refreshComponentLibraryDamage(announce: true)
    }

    var websiteSettingsIdentity: DesignInspectorOperationIdentity? {
        let context = transformValidationContext
        guard context.isLifecycleAvailable, context.rendererGeneration == authoringDocument.revision,
              pages.contains(where: { $0.id == context.activePageID }) else { return nil }
        return .init(documentID: authoringDocument.id, pageID: context.activePageID,
                     revision: authoringDocument.revision, sceneID: context.currentSceneID,
                     rendererGeneration: context.rendererGeneration)
    }

    func presentWebsiteSettings() {
        guard let identity = websiteSettingsIdentity else { return }
        websiteSettingsDraftIdentity = identity
        websiteSettingsStatus = ""
        websiteSettingsTranslationRevision = nil
        websiteSettingsOpeningMetadata = authoringDocument.websiteMetadata
        pageTranslationStatus = ""
        pageTranslationFieldIsFocused = false
        isWebsiteSettingsPresented = true
    }

    /// The identity Website Settings' Apply uses: the opening one, or the
    /// current one only when the document is exactly what the sheet's own last
    /// page translation left and the website metadata is still the one the
    /// form opened with (OD-189). Anything else keeps the opening identity,
    /// which the registry refuses as stale, as before.
    private func websiteSettingsApplyIdentity(_ identity: DesignInspectorOperationIdentity) -> DesignInspectorOperationIdentity {
        guard let translated = websiteSettingsTranslationRevision, identity.revision < translated,
              authoringDocument.revision == translated,
              authoringDocument.websiteMetadata == websiteSettingsOpeningMetadata,
              let current = websiteSettingsIdentity,
              current.documentID == identity.documentID, current.pageID == identity.pageID else { return identity }
        return current
    }

    @discardableResult
    func commitWebsiteSettings(_ metadata: WebsiteMetadata?, identity: DesignInspectorOperationIdentity) -> Bool {
        do {
            let command = try WebsiteMetadataCommandRegistry().prepare(metadata, identity: websiteSettingsApplyIdentity(identity),
                document: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(command)
            websiteSettingsStatus = "Website Settings updated."
            announcementPoster.post(websiteSettingsStatus)
            return true
        } catch DesignInspectorError.noChanges {
            // The registry already validated the opening identity and draft.
            // A valid no-op closes Apply without a transaction or an unrelated
            // appearance error; stale drafts still follow the failure path.
            websiteSettingsStatus = "Website Settings are unchanged."
            announcementPoster.post(websiteSettingsStatus)
            return true
        } catch {
            websiteSettingsStatus = error.localizedDescription
            announcementPoster.post(websiteSettingsStatus)
            return false
        }
    }

    // MARK: OD-035 / SF-1001, SF-1002 collections

    @Published var isCollectionsEditorPresented = false
    @Published private(set) var collectionsOpeningRevision: UInt64?
    @Published private(set) var collectionsStatus = ""
    @Published private(set) var lastCollectionsDiagnostic: CollectionEditDiagnostic?

    var canEditCollections: Bool { transformValidationContext.isLifecycleAvailable }

    /// The item Collections opens on when Reveal Usage shows a collection
    /// item's image (SF-0807-003), or the collection a Check Website finding
    /// names (`itemID` nil, SF-1003-004). Editor UI state only; read when it opens.
    private(set) var collectionsEditorRevealTarget: (collectionID: CollectionID, itemID: CollectionItemID?)?

    func presentCollectionsEditor(revealing target: (collectionID: CollectionID, itemID: CollectionItemID?)? = nil) {
        guard canEditCollections else {
            collectionsStatus = CollectionEditError.busy.localizedDescription
            announcementPoster.post(collectionsStatus)
            return
        }
        // Same edit boundary as the other project sheets: an unfinished
        // Inspector or text draft commits (or keeps the sheet closed) first,
        // so it cannot land after the sheet captured its opening revision.
        guard prepareForWorkspaceAction(.context) else { return }
        collectionsOpeningRevision = authoringDocument.revision
        collectionsStatus = ""
        collectionsEditorRevealTarget = target
        collectionsEditorRevealPane = nil
        isCollectionsEditorPresented = true
    }

    /// Lane E2U (OD-080 part A3): the pane Edit in Collections… opens on for a
    /// bound layer — Template for a template binding, Lists for a list binding.
    /// Editor UI state only; read when the editor opens.
    enum CollectionsEditorRevealPane: Equatable, Sendable { case template, lists, fields }
    private(set) var collectionsEditorRevealPane: CollectionsEditorRevealPane?

    /// Lane E2U (OD-080 part A3): Properties › <Type> "Edit in Collections…".
    func presentCollectionsEditor(forBinding display: CollectionBindingDisplay) {
        presentCollectionsEditor(revealing: (collectionID: display.collectionID, itemID: nil))
        guard isCollectionsEditorPresented else { return }
        collectionsEditorRevealPane = display.listID == nil ? .template : .lists
    }

    /// SF-1001-005: the whole editor draft is one undoable transaction.
    @discardableResult
    func commitCollections(_ collections: [ContentCollection]) -> Bool {
        let started = Date()
        do {
            guard let revision = collectionsOpeningRevision else { throw CollectionEditError.stale }
            let command = try CollectionEditing.prepare(collections, openingRevision: revision, document: authoringDocument,
                                                        isLifecycleAvailable: canEditCollections)
            _ = try documentSession.execute(command)
            collectionsStatus = "Collections updated."
            lastCollectionsDiagnostic = CollectionEditing.diagnostic("apply", collections: collections, startedAt: started, error: nil)
            announcementPoster.post(collectionsStatus)
            return true
        } catch CollectionEditError.unchanged {
            collectionsStatus = "Collections are unchanged."
            lastCollectionsDiagnostic = CollectionEditing.diagnostic("apply", collections: collections, startedAt: started,
                                                                     error: CollectionEditError.unchanged)
            announcementPoster.post(collectionsStatus)
            return true
        } catch {
            collectionsStatus = error.localizedDescription
            lastCollectionsDiagnostic = CollectionEditing.diagnostic("apply", collections: collections, startedAt: started, error: error)
            announcementPoster.post(collectionsStatus)
            return false
        }
    }

    /// SF-1005-008: the Collections editor's Import tab records its sanitized
    /// import diagnostics here (identities and counts only, ADR-0074).
    func recordCollectionsDiagnostic(_ diagnostic: CollectionEditDiagnostic) {
        lastCollectionsDiagnostic = diagnostic
    }

    // MARK: OD-038 / SF-1007, SF-1506 Languages sheet (ADR-0083)

    @Published var isLanguagesEditorPresented = false
    @Published private(set) var languagesOpeningRevision: UInt64?
    @Published private(set) var languagesStatus = ""
    @Published private(set) var lastLanguagesDiagnostic: SiteLocalizationEditDiagnostic?

    /// Languages edit the project itself, so they wait while a component
    /// variant is open (its edits are converted for the variant before they commit).
    var canEditLanguages: Bool { transformValidationContext.isLifecycleAvailable && variantEditingTarget == nil }

    func presentLanguagesEditor() {
        guard canEditLanguages else {
            languagesStatus = variantEditingTarget == nil
                ? SiteLocalizationEditError.busy.localizedDescription
                : "Close the component variant before changing the site's languages. Nothing changed."
            announcementPoster.post(languagesStatus)
            return
        }
        guard prepareForWorkspaceAction(.context) else { return }
        languagesOpeningRevision = documentSession.document.revision
        languagesStatus = ""
        isLanguagesEditorPresented = true
    }

    /// SF-1007-002: how many translations applying `draft` removes; the sheet
    /// shows it before Apply. An unchanged draft removes nothing.
    func languagesDroppedTranslationCount(_ draft: SiteLocalization?) -> Int {
        guard draft != documentSession.document.localization else { return 0 }
        return SiteTranslationEditing.droppedTranslationCount(to: draft, in: documentSession.document)
    }

    /// SF-1007-002: what is still untranslated in the project as it is now.
    var languagesTranslationReport: SiteTranslationReport { SiteTranslationReport.build(documentSession.document) }

    /// SF-1007-002/004/005: the whole draft, with the translation edits it
    /// implies, is one undoable transaction; a refused draft changes nothing.
    @discardableResult
    func commitLanguages(_ localization: SiteLocalization?) -> Bool {
        let started = Date()
        do {
            guard let revision = languagesOpeningRevision else { throw SiteLocalizationEditError.stale }
            let document = documentSession.document
            let dropped = SiteTranslationEditing.droppedTranslationCount(to: localization, in: document)
            let command = try SiteLocalizationEditing.prepare(localization, openingRevision: revision, document: document,
                                                              isLifecycleAvailable: canEditLanguages)
            _ = try documentSession.execute(command)
            languagesStatus = localization == nil ? "Languages turned off." : "Languages updated."
            if dropped > 0 { languagesStatus += " \(dropped) translation(s) removed; choose Undo to restore them." }
            recordLanguagesDiagnostic(localization, startedAt: started, error: nil)
            announcementPoster.post(languagesStatus)
            return true
        } catch SiteLocalizationEditError.unchanged {
            languagesStatus = SiteLocalizationEditError.unchanged.localizedDescription
            recordLanguagesDiagnostic(localization, startedAt: started, error: SiteLocalizationEditError.unchanged)
            announcementPoster.post(languagesStatus)
            return true
        } catch {
            languagesStatus = error.localizedDescription
            recordLanguagesDiagnostic(localization, startedAt: started, error: error)
            announcementPoster.post(languagesStatus)
            return false
        }
    }

    private func recordLanguagesDiagnostic(_ localization: SiteLocalization?, startedAt started: Date, error: Error?) {
        lastLanguagesDiagnostic = SiteLocalizationEditDiagnostic(
            operation: "apply", localization: localization,
            durationMilliseconds: max(0, Int(Date().timeIntervalSince(started) * 1_000)), error: error)
    }

    // MARK: OD-038 / SF-1007 Inspector translations (ADR-0084)

    /// The language the Inspector's Translations section edits. Kept across
    /// selections; when it is no longer translatable the first one is used.
    @Published var translationInspectorLocaleID: SiteLocaleID?
    @Published private(set) var translationInspectorStatus = ""
    @Published private(set) var lastTranslationInspectorDiagnostic: SiteTranslationEditDiagnostic?

    /// Translations edit the project itself, so, like Languages, they wait
    /// while a component variant is open.
    var canEditTranslations: Bool { canEditLanguages }

    /// The one selected element the Translations section shows; `nil` while a
    /// component variant is open (its edits are converted before they commit)
    /// or nothing translatable is selected. An open component definition is
    /// translatable, because every instance exports its translations (ADR-0087).
    var translationInspectorTarget: SiteTranslationInspectorTarget? {
        guard variantEditingTarget == nil else { return nil }
        return SiteTranslationInspection.target(selectedNodeIDs: selectionState.orderedIDs, pageID: effectiveSelectedPageID,
                                                in: documentSession.document)
    }

    var translationInspectorEffectiveLocaleID: SiteLocaleID? {
        SiteTranslationInspection.locale(preferred: translationInspectorLocaleID, in: documentSession.document.localization)
    }

    /// SF-1007-002/004/005: sets (`value`) or clears (`nil`) one translation
    /// as one undoable edit. A refused edit changes nothing and says why; an
    /// unchanged one is not an error.
    @discardableResult
    func commitTranslation(_ value: String?, field: SiteTranslationField, nodeID: NodeID, pageID: PageID,
                           localeID: SiteLocaleID, openingRevision: UInt64) -> Bool {
        let started = Date()
        let operation = value == nil ? "clear" : "set"
        do {
            let command = try SiteTranslationEditing.prepare(value, field: field, nodeID: nodeID, pageID: pageID,
                                                             localeID: localeID, openingRevision: openingRevision,
                                                             document: documentSession.document,
                                                             isLifecycleAvailable: canEditTranslations)
            _ = try documentSession.execute(command)
            translationInspectorStatus = value == nil
                ? "\(field.title) translation removed; the fallback value is shown again."
                : "\(field.title) translation saved."
            recordTranslationInspectorDiagnostic(operation, field: field, nodeID: nodeID, localeID: localeID,
                                                 startedAt: started, error: nil)
            announcementPoster.post(translationInspectorStatus)
            return true
        } catch SiteTranslationEditError.unchanged {
            translationInspectorStatus = SiteTranslationEditError.unchanged.localizedDescription
            recordTranslationInspectorDiagnostic(operation, field: field, nodeID: nodeID, localeID: localeID,
                                                 startedAt: started, error: SiteTranslationEditError.unchanged)
            announcementPoster.post(translationInspectorStatus)
            return true
        } catch {
            translationInspectorStatus = error.localizedDescription
            recordTranslationInspectorDiagnostic(operation, field: field, nodeID: nodeID, localeID: localeID,
                                                 startedAt: started, error: error)
            announcementPoster.post(translationInspectorStatus)
            return false
        }
    }

    private func recordTranslationInspectorDiagnostic(_ operation: String, field: SiteTranslationField, nodeID: NodeID,
                                                      localeID: SiteLocaleID, startedAt started: Date, error: Error?) {
        lastTranslationInspectorDiagnostic = SiteTranslationEditDiagnostic(
            operation: operation, nodeID: nodeID, localeID: localeID, field: field,
            durationMilliseconds: max(0, Int(Date().timeIntervalSince(started) * 1_000)), error: error)
    }

    // MARK: OD-090 part 2 page translations (lane E3U, LANE-PE-E3M)

    /// The last page-translation result or refusal (Page scope › Page, and
    /// Website Settings' page form since OD-189), announced; cleared when
    /// Website Settings opens.
    @Published private(set) var pageTranslationStatus = ""
    /// R18-F3 (OD-189): a page translation field has keyboard focus. Website
    /// Settings then gives up its Return/Escape shortcuts, so Return applies that
    /// translation and Escape discards only its draft. Editor UI state only.
    @Published var pageTranslationFieldIsFocused = false

    /// Sets (`value`) or clears (`nil`) one page name/title/description
    /// translation as one undoable edit (`SitePageTranslationEditing`). A
    /// refused edit changes nothing and says why; an unchanged one is not an error.
    @discardableResult
    func commitPageTranslation(_ value: String?, field: SitePageTranslationField, pageID: PageID,
                               localeID: SiteLocaleID, openingRevision: UInt64) -> Bool {
        do {
            let sheetRevision = websiteSettingsTranslationRevision ?? websiteSettingsDraftIdentity?.revision
            let canAdvanceSheet = isWebsiteSettingsPresented && field != .name && openingRevision == sheetRevision
            let command = try SitePageTranslationEditing.prepare(value, field: field, pageID: pageID, localeID: localeID,
                                                                 openingRevision: openingRevision,
                                                                 document: documentSession.document,
                                                                 isLifecycleAvailable: canEditTranslations)
            _ = try documentSession.execute(command)
            // OD-189: only an uninterrupted chain of the sheet's translation
            // edits can advance its draft. A later translation can't make
            // an already-stale Website Settings draft current again.
            if canAdvanceSheet { websiteSettingsTranslationRevision = documentSession.document.revision }
            pageTranslationStatus = value == nil
                ? "\(field.label) translation removed; the fallback value is shown again."
                : "\(field.label) translation saved."
            announcementPoster.post(pageTranslationStatus)
            return true
        } catch SiteTranslationEditError.unchanged {
            pageTranslationStatus = SiteTranslationEditError.unchanged.localizedDescription
            announcementPoster.post(pageTranslationStatus)
            return true
        } catch {
            pageTranslationStatus = error.localizedDescription
            announcementPoster.post(pageTranslationStatus)
            return false
        }
    }

    // MARK: OD-038 / SF-1007 language shown on the canvas (ADR-0085)

    /// View state only: never saved and never undone; reset when another
    /// document opens. `nil` shows the document itself (the default language).
    @Published private(set) var canvasLanguageLocaleID: SiteLocaleID?
    @Published private(set) var canvasLanguageAnnouncement = ""
    @Published private(set) var lastCanvasLanguageDiagnostic: SiteCanvasLanguageDiagnostic?
    /// The language Local Preview captured at Open or Refresh.
    @Published private(set) var previewLocaleID: SiteLocaleID?
    /// The language of the adopted canvas plan, so Preview never captures a
    /// plan of the language shown before.
    private var canvasRenderPlanLocaleID: SiteLocaleID?

    var canvasLanguageOptions: [SiteCanvasLanguageOption] { SiteCanvasLanguage.options(documentSession.document.localization) }

    /// `nil` while the default language is shown, including after the chosen
    /// language was removed from the site.
    var canvasShownLocaleID: SiteLocaleID? {
        SiteCanvasLanguage.shownLocale(canvasLanguageLocaleID, in: documentSession.document.localization)
    }

    /// ADR-0087: view state only, like the shown language. While the default
    /// language reads right to left the author may mirror the canvas the way
    /// export writes it (Mirror Layout); reset when another document opens.
    /// OD-090 part 1b (owner 2026-12-01 3:47 PM, D-090-b A): Mirror Layout is on at
    /// every open for a right-to-left default; turning it off lasts for this
    /// window until the next open. View state only (ADR-0087), never persisted.
    var canvasMirrorsDefaultLanguage: Bool { canvasDefaultReadsRightToLeft && !defaultMirrorTurnedOffInWindow }
    @Published private var defaultMirrorTurnedOffInWindow = false
    /// Whether the adopted canvas plan is mirrored, so Preview and the Geometry
    /// Inspector never read a plan of the other layout.
    private var canvasRenderPlanMirrors = false
    /// Whether Local Preview captured a mirrored plan at Open or Refresh.
    private var previewMirrorsRightToLeft = false

    /// The default language reads right to left, so the canvas offers Mirror Layout.
    var canvasDefaultReadsRightToLeft: Bool {
        SiteRightToLeftCanvasLayout.defaultReadsRightToLeft(documentSession.document.localization)
    }

    /// OD-038 part 4c (ADR-0086): the canvas mirrors the layout while a
    /// right-to-left language other than the default is shown, and (ADR-0087)
    /// while Mirror Layout is on for a right-to-left default language.
    var canvasMirrorsRightToLeft: Bool {
        let localization = documentSession.document.localization
        if SiteRightToLeftCanvasLayout.isMirrored(showing: canvasLanguageLocaleID, in: localization) { return true }
        return canvasMirrorsDefaultLanguage && SiteCanvasLanguage.shownLocale(canvasLanguageLocaleID, in: localization) == nil
            && SiteRightToLeftCanvasLayout.defaultReadsRightToLeft(localization)
    }

    /// OD-090 part 1b (lane E1U, D-090-a A): moving and resizing work on the
    /// mirrored canvas (a shown right-to-left language or a mirrored default).
    /// The sign mapping of the current transform session; nil = identity.
    private var rightToLeftTransformMapping: RightToLeftTransformMapping?

    /// The mapping for the current selection on the adopted plan: the identity
    /// when the plan is not mirrored, nil for a mixed-direction selection.
    private func currentRightToLeftTransformMapping() -> RightToLeftTransformMapping? {
        guard canvasRenderPlanMirrors, let page = activeDisplayedPage else { return .identity }
        let breakpoint = viewportPreset.responsiveBreakpoint, width = viewportLayoutWidth
        return RightToLeftTransformMapping(signs: selectionState.orderedIDs.map {
            RightToLeftTransformMapping.horizontalSign(of: $0, in: page, breakpoint: breakpoint, viewportWidth: width)
        })
    }

    /// Sets the session mapping; false (announced, nothing changes) for a
    /// selection whose objects run in opposite directions.
    private func prepareRightToLeftTransformMapping() -> Bool {
        rightToLeftTransformMapping = nil
        guard canvasRenderPlanMirrors else { return true }
        guard let mapping = currentRightToLeftTransformMapping() else {
            lastTransformAnnouncement = RightToLeftTransformMapping.mixedDirectionRefusal
            announcementPoster.post(lastTransformAnnouncement)
            return false
        }
        rightToLeftTransformMapping = mapping
        return true
    }

    /// What the canvas and Local Preview render.
    var canvasDisplayedDocument: CanonicalDocument {
        SiteCanvasLanguage.displayedDocument(authoringDocument, showing: canvasLanguageLocaleID,
                                             in: documentSession.document.localization)
    }

    /// The canvas bar reads its status on every render and the translation
    /// report behind it walks the whole site, so it is rebuilt only when the
    /// document, the shown language or Mirror Layout changes (ADR-0087).
    private var canvasLanguageStatusCache: (documentID: DocumentID, revision: UInt64, localeID: SiteLocaleID?,
                                            mirrorsDefault: Bool, status: String)?

    var canvasLanguageStatus: String {
        let document = documentSession.document
        if let cache = canvasLanguageStatusCache, cache.documentID == document.id, cache.revision == document.revision,
           cache.localeID == canvasLanguageLocaleID, cache.mirrorsDefault == canvasMirrorsDefaultLanguage {
            return cache.status
        }
        let status = canvasShownLocaleID == nil && canvasMirrorsRightToLeft
            ? SiteRightToLeftCanvasLayout.defaultMirrorStatusNote
            : SiteCanvasLanguage.status(showing: canvasLanguageLocaleID, in: document)
        canvasLanguageStatusCache = (document.id, document.revision, canvasLanguageLocaleID, canvasMirrorsDefaultLanguage, status)
        return status
    }

    /// OD-080 part A3 (lane E1D): the canvas chip text of each bound layer on
    /// the shown page. The canvas reads it on every update, so it is rebuilt
    /// only when the document or the shown page changes.
    private var collectionBindingChipCache: (documentID: DocumentID, revision: UInt64, pageID: PageID?, chips: [NodeID: String])?

    var collectionBindingChipTexts: [NodeID: String] {
        let document = documentSession.document
        let pageID = effectiveSelectedPageID
        if let cache = collectionBindingChipCache, cache.documentID == document.id, cache.revision == document.revision,
           cache.pageID == pageID {
            return cache.chips
        }
        let chips = pageID.map { CollectionBindingDisplays.chipTexts(onPage: $0, in: document) } ?? [:]
        collectionBindingChipCache = (document.id, document.revision, pageID, chips)
        return chips
    }

    var previewLanguageName: String? {
        let localization = documentSession.document.localization
        guard let id = SiteCanvasLanguage.shownLocale(previewLocaleID, in: localization) else { return nil }
        return localization?.locale(id)?.name
    }

    /// SF-1007-003, SF-1506-003: shows `id` (`nil` or the default language:
    /// the document itself) on the canvas and in the next Local Preview. Never
    /// changes the document; an open inline text edit is committed first.
    @discardableResult
    func showCanvasLanguage(_ id: SiteLocaleID?) -> Bool {
        let started = Date()
        let localization = documentSession.document.localization
        if let id, localization?.locale(id) == nil {
            return refuseCanvasLanguage(SiteLocalizationEditError.unknownLocale.localizedDescription,
                                        category: "unknown-locale", localeID: nil, startedAt: started)
        }
        if textEditingSession.isActive {
            commitTextEditing()
            guard !textEditingSession.isActive else {
                return refuseCanvasLanguage("Finish editing the text before showing another language.",
                                            category: "busy", localeID: id, startedAt: started)
            }
        }
        let shown = SiteCanvasLanguage.shownLocale(id, in: localization)
        let changed = shown != canvasShownLocaleID
        if changed {
            cancelTransform()
            cancelGuideEditing()
        }
        canvasLanguageLocaleID = shown
        if let shown { translationInspectorLocaleID = shown }
        canvasLanguageAnnouncement = shown.flatMap { localization?.locale($0)?.name }.map { "The canvas shows \($0)." }
            ?? "The canvas shows the default language."
        lastCanvasLanguageDiagnostic = SiteCanvasLanguageDiagnostic(
            requirementID: "SF-1007-003", operation: "show", localeIdentifier: shown?.description,
            durationMilliseconds: max(0, Int(Date().timeIntervalSince(started) * 1_000)), failureCategory: "none")
        announcementPoster.post(canvasLanguageAnnouncement)
        if changed { scheduleScenePreparation() }
        return true
    }

    private func refuseCanvasLanguage(_ message: String, category: String, localeID: SiteLocaleID?,
                                      startedAt started: Date, operation: String = "show") -> Bool {
        canvasLanguageAnnouncement = message
        lastCanvasLanguageDiagnostic = SiteCanvasLanguageDiagnostic(
            requirementID: "SF-1007-003", operation: operation, localeIdentifier: localeID?.description,
            durationMilliseconds: max(0, Int(Date().timeIntervalSince(started) * 1_000)), failureCategory: category)
        announcementPoster.post(message)
        return false
    }

    /// ADR-0087 / SF-1506-003: mirrors (`true`) or unmirrors the canvas for a
    /// right-to-left default language. View state only: never saved and never
    /// an undoable edit; an open inline text edit is committed first.
    @discardableResult
    func setDefaultLanguageMirroring(_ isOn: Bool) -> Bool {
        let started = Date()
        let operation = isOn ? "mirror-default" : "unmirror-default"
        guard !isOn || canvasDefaultReadsRightToLeft else {
            return refuseCanvasLanguage("Mirror Layout is available while the default language reads right to left.",
                                        category: "not-right-to-left", localeID: nil, startedAt: started, operation: operation)
        }
        if textEditingSession.isActive {
            commitTextEditing()
            guard !textEditingSession.isActive else {
                return refuseCanvasLanguage("Finish editing the text before mirroring the layout.",
                                            category: "busy", localeID: nil, startedAt: started, operation: operation)
            }
        }
        let wasMirrored = canvasMirrorsRightToLeft
        defaultMirrorTurnedOffInWindow = !isOn
        let changed = wasMirrored != canvasMirrorsRightToLeft
        if changed {
            cancelTransform()
            cancelGuideEditing()
        }
        canvasLanguageAnnouncement = isOn
            ? "The canvas mirrors the default language's right-to-left layout."
            : "The canvas shows the authored layout."
        lastCanvasLanguageDiagnostic = SiteCanvasLanguageDiagnostic(
            requirementID: "SF-1506-003", operation: operation,
            localeIdentifier: documentSession.document.localization?.defaultLocaleID.description,
            durationMilliseconds: max(0, Int(Date().timeIntervalSince(started) * 1_000)), failureCategory: "none")
        announcementPoster.post(canvasLanguageAnnouncement)
        if changed { scheduleScenePreparation() }
        return true
    }

    // MARK: OD-043 / SF-1301 named snapshots sheet (ADR-0038, ADR-0039)

    @Published var isSnapshotsPresented = false
    /// The project's snapshots as last read from the lifecycle, oldest first.
    @Published private(set) var snapshotEntries: [ProjectSnapshotEntry] = []
    /// Set when the stored list cannot be read; Delete All is the recovery.
    @Published private(set) var snapshotStorageFailure: ProjectSnapshotError?
    @Published private(set) var snapshotsStatus = ""
    /// The comparison to open once the Snapshots sheet has gone; a nil side
    /// is the current document.
    private var pendingSnapshotComparison: (baseline: ProjectSnapshotID?, target: ProjectSnapshotID?)?

    var canManageSnapshots: Bool { transformValidationContext.isLifecycleAvailable }

    /// Restoring a snapshot and importing or updating a component library
    /// replace whole pages, so they wait while a component variant is open
    /// (its edits are converted for the variant before they commit).
    var canReplaceProjectContent: Bool { canManageSnapshots && variantEditingTarget == nil }
    static let variantOpenReplacementMessage =
        "Close the component variant before restoring a snapshot or changing component libraries. Nothing changed."

    /// Newest first, as the Snapshots sheet lists them.
    var snapshotRows: [ProjectSnapshotEntry] { Array(snapshotEntries.reversed()) }

    var canCreateSnapshot: Bool {
        canManageSnapshots && snapshotStorageFailure == nil
            && snapshotEntries.count < ProjectSnapshotIndex.maximumCount
    }

    func presentSnapshots() {
        guard prepareForWorkspaceAction(.context) else { return }
        pendingSnapshotComparison = nil
        snapshotsStatus = ""
        reloadSnapshots()
        isSnapshotsPresented = true
    }

    func reloadSnapshots() {
        do {
            snapshotEntries = try lifecycle.projectSnapshots()
            snapshotStorageFailure = nil
        } catch {
            snapshotEntries = []
            snapshotStorageFailure = (error as? ProjectSnapshotError) ?? .corrupt
        }
    }

    /// A free name: `base` (then "base 2", "base 3"…) when it is a valid
    /// name, otherwise "Snapshot N".
    func suggestedSnapshotName(base: String? = nil) -> String {
        let used = Set(snapshotEntries.map { ProjectSnapshots.nameKey($0.name) })
        if let base, let name = try? ProjectSnapshots.validatedName(base) {
            for suffix in 1...(ProjectSnapshotIndex.maximumCount + 1) {
                let candidate = suffix == 1 ? name : "\(name) \(suffix)"
                if !used.contains(ProjectSnapshots.nameKey(candidate)),
                   (try? ProjectSnapshots.validatedName(candidate)) == candidate {
                    return candidate
                }
            }
        }
        var number = snapshotEntries.count + 1
        while used.contains(ProjectSnapshots.nameKey("Snapshot \(number)")) { number += 1 }
        return "Snapshot \(number)"
    }

    /// Live validation for a name draft (nil when valid). `renaming` excludes
    /// that snapshot, so it may change the case of its own name.
    func snapshotNameIssue(_ draft: String, renaming id: ProjectSnapshotID? = nil) -> String? {
        guard let name = try? ProjectSnapshots.validatedName(draft) else {
            return ProjectSnapshotError.invalidName.localizedDescription
        }
        if snapshotEntries.contains(where: {
            $0.id != id && ProjectSnapshots.nameKey($0.name) == ProjectSnapshots.nameKey(name)
        }) {
            return ProjectSnapshotError.duplicateName.localizedDescription
        }
        return nil
    }

    /// Row detail: creation time, document revision and stored size.
    static func snapshotDetail(_ entry: ProjectSnapshotEntry) -> String {
        let created = entry.createdAt.date.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Unknown date"
        let size = ByteCountFormatter.string(fromByteCount: Int64(entry.byteCount), countStyle: .file)
        return "\(created) · revision \(entry.documentRevision) · \(size)"
    }

    @discardableResult
    func createSnapshot(named name: String) -> Bool {
        performSnapshotAction {
            let entry = try lifecycle.createProjectSnapshot(named: name)
            return "Snapshot \u{201C}\(entry.name)\u{201D} created. Save the project to keep it."
        }
    }

    @discardableResult
    func renameSnapshot(_ id: ProjectSnapshotID, to name: String) -> Bool {
        performSnapshotAction {
            try lifecycle.renameProjectSnapshot(id, to: name)
            return "Snapshot renamed. Save the project to keep the new name."
        }
    }

    @discardableResult
    func deleteSnapshot(_ id: ProjectSnapshotID) -> Bool {
        performSnapshotAction {
            try lifecycle.deleteProjectSnapshot(id)
            return "Snapshot deleted. Save the project to make this permanent; the document is unchanged."
        }
    }

    /// Recovery for damaged or unsupported snapshot storage; never edits the document.
    @discardableResult
    func deleteAllSnapshots() -> Bool {
        performSnapshotAction {
            try lifecycle.deleteAllProjectSnapshots()
            return "All snapshots were deleted. Save the project to make this permanent; the document is unchanged."
        }
    }

    /// One new undoable change; with `keepingCurrentAs` the current version is
    /// kept as a snapshot first. If either step fails, nothing changes.
    @discardableResult
    func restoreSnapshot(_ id: ProjectSnapshotID, keepingCurrentAs keepName: String?) -> Bool {
        guard variantEditingTarget == nil else {
            snapshotsStatus = Self.variantOpenReplacementMessage
            announcementPoster.post(snapshotsStatus)
            return false
        }
        // OD-050a: an automatic snapshot is named by its date.
        let name = snapshotEntries.first(where: { $0.id == id })?.name
            ?? (try? lifecycle.automaticProjectSnapshots())?.first(where: { $0.id == id }).map(ProjectAutoSnapshots.displayName)
            ?? "the snapshot"
        return performSnapshotAction {
            try lifecycle.restoreProjectSnapshot(id, keepingCurrentAs: keepName)
            guard let keepName else {
                return "Restored \u{201C}\(name)\u{201D} as a new change. Choose Undo to go back."
            }
            let kept = (try? ProjectSnapshots.validatedName(keepName)) ?? keepName
            return "Restored \u{201C}\(name)\u{201D} as a new change; the previous version was kept as \u{201C}\(kept)\u{201D}."
        }
    }

    /// SF-0309-004 (ADR-0133): restores the document kept before a schema
    /// upgrade as one new undoable change, through the Snapshots path, its
    /// messages and its variant-editing guard. Right after opening, the kept
    /// original reads back as the open document, so it reports "unchanged".
    @discardableResult
    func restoreMigrationOriginal() -> Bool {
        guard let id = lifecycle.migrationBackupID else { return false }
        guard prepareForWorkspaceAction(.context) else { return false }
        reloadSnapshots()
        return restoreSnapshot(id, keepingCurrentAs: nil)
    }

    /// SF-1301-002: compare without leaving the task. The Snapshots sheet
    /// closes first; Compare Versions (SF-1306) opens from its dismissal.
    func compareSnapshotWithCurrent(_ id: ProjectSnapshotID) {
        pendingSnapshotComparison = (baseline: id, target: nil)
        isSnapshotsPresented = false
    }

    /// SF-1301-003: before a restore, what it would change — the current
    /// document compared with the snapshot. Nothing is restored.
    func previewSnapshotRestore(_ id: ProjectSnapshotID) {
        pendingSnapshotComparison = (baseline: nil, target: id)
        isSnapshotsPresented = false
    }

    func completeSnapshotsDismissal() {
        guard let pending = pendingSnapshotComparison else { return }
        pendingSnapshotComparison = nil
        presentProjectComparison(baseline: pending.baseline, target: pending.target)
    }

    // MARK: OD-050a automatic snapshots command (ADR-0169) — lane E1S

    /// The per-project setting, saved with the project (OD-050a D1 A).
    var automaticSnapshotsEnabled: Bool { lifecycle.automaticSnapshotsEnabled }

    /// Registry command `snapshots.automatic.toggle` (no shortcut): one project
    /// change saved with the next Save; never edits the document.
    @discardableResult
    func toggleAutomaticSnapshots() -> Bool {
        guard FeatureFlagStore.shared.isEnabled(.automaticSnapshots) else { return false }
        let enabling = !lifecycle.automaticSnapshotsEnabled
        return performSnapshotAction {
            try lifecycle.setAutomaticSnapshotsEnabled(enabling)
            return enabling
                ? "Automatic snapshots are on for this project. Save the project to keep the setting."
                : "Automatic snapshots are off for this project; the kept ones stay. Save the project to keep the setting."
        }
    }

    // MARK: OD-130 staged Import Assets (ADR-0170) — lane E1S

    /// The open Import Assets sheet (`AssetImportSheet`); nil when closed.
    @Published var assetImportRequest: AssetImportRequest? = nil

    /// Registry availability for `assets.import.present` (D9 A: no shortcut).
    var canImportAssets: Bool { FeatureFlagStore.shared.isEnabled(.stagedAssetImport) && canReplaceProjectContent }

    /// File > Import Assets…: choose files and folders, then review them in the
    /// staged sheet. D8 A: Import Images…, Project Fonts › Import and Video &
    /// Audio › Import stay immediate imports.
    func presentAssetImport(urls: [URL]? = nil) {
        guard canImportAssets, prepareForWorkspaceAction(.context) else { return }
        // An empty list (e.g. a registry perform passing `urls: []`) means "ask", not "cancelled".
        guard let chosen = (urls?.isEmpty == false ? urls : nil) ?? NativeAssetImportOpenPanel.chooseFilesAndFolders(),
              !chosen.isEmpty else {
            lastAssetAnnouncement = "Import Assets cancelled; the project is unchanged"
            announcementPoster.post(lastAssetAnnouncement)
            return
        }
        assetImportRequest = AssetImportRequest(
            urls: chosen,
            chooseMore: { NativeAssetImportOpenPanel.chooseFilesAndFolders() },
            didImport: { [weak self] result in self?.noteStagedAssetImport(result) }
        )
    }

    /// After a staged import committed: thumbnails, the first imported image
    /// selected in the Assets panel, and the announcement.
    func noteStagedAssetImport(_ result: AssetImportCommitResult) {
        refreshImageThumbnails(for: authoringDocument)
        if let first = result.firstImageAssetID { selectedAssetID = first }
        lastAssetAnnouncement = result.announcement
        announcementPoster.post(result.announcement)
    }

    private func performSnapshotAction(_ body: () throws -> String) -> Bool {
        guard canManageSnapshots else {
            snapshotsStatus = ProjectSnapshotError.unavailable.localizedDescription
            announcementPoster.post(snapshotsStatus)
            return false
        }
        let succeeded: Bool
        do {
            snapshotsStatus = try body()
            succeeded = true
        } catch {
            snapshotsStatus = error.localizedDescription
            succeeded = false
        }
        reloadSnapshots()
        announcementPoster.post(snapshotsStatus)
        return succeeded
    }

    // MARK: SF-0206 project-scoped preferences

    private var appliedProjectPreferencesDocumentID: DocumentID?
    private var appliedProjectPreferences: ProjectPreferences?

    func synchronizeProjectPreferences(_ document: CanonicalDocument) {
        synchronizeProjectPreferences(document,
            applicationGridDefault: CanvasSettingsStore.committedGridRecord()?.visibleByDefault)
    }

    /// Applies the project's resolved canvas preferences. Opening a project
    /// adopts only a Grid value it authored, so projects without preferences
    /// keep today's scene-local Grid; within one project, a changed Grid
    /// preference (Apply, Undo or Redo) re-applies the resolved value. Unrelated
    /// edits never override the scene-local Grid toggle, which never writes the
    /// project. Spacing always follows the resolved project value.
    func synchronizeProjectPreferences(_ document: CanonicalDocument, applicationGridDefault: Bool?) {
        let preferences = document.projectPreferences
        let opened = appliedProjectPreferencesDocumentID != document.id
        guard opened || preferences != appliedProjectPreferences else { return }
        let previous = appliedProjectPreferences
        appliedProjectPreferencesDocumentID = document.id
        appliedProjectPreferences = preferences
        let gridChanged = opened ? preferences?.gridVisibleOnOpen != nil
            : previous?.gridVisibleOnOpen != preferences?.gridVisibleOnOpen
        if gridChanged {
            let resolved = ProjectPreferenceResolver.gridVisibleOnOpen(preferences,
                applicationDefault: applicationGridDefault).value
            if isWorldGridVisible != resolved { isWorldGridVisible = resolved }
        }
        let spacing = ProjectPreferenceResolver.gridSpacing(preferences).value
        if worldGridSpacing != spacing { worldGridSpacing = spacing }
        // SF-1208-001 (ADR-0122): Check Website starts with the project's saved
        // profile. Opening adopts only a saved value; within one project a
        // changed saved profile (Save, Undo or Redo) re-applies the resolved
        // value. Choosing a profile for one check never writes the project.
        let profileChanged = opened ? preferences?.build?.profile != nil
            : previous?.build?.profile != preferences?.build?.profile
        if profileChanged {
            let profile = BuildSettingsResolver.profile(preferences?.build).value
            if staticBuildProfile != profile { staticBuildProfile = profile }
        }
    }

    /// The lifecycle gate shared with other document edits (open Preview,
    /// unresolved file conflict). Settings uses it to explain a disabled Apply.
    var projectPreferencesAvailability: (isAvailable: Bool, reason: String?) {
        let context = transformValidationContext
        return (context.isLifecycleAvailable, context.lifecycleDisabledReason)
    }

    var projectPreferencesTitle: String {
        lifecycle.fileURL?.deletingPathExtension().lastPathComponent ?? "Untitled project"
    }

    /// Commits one project-preferences transaction only while the committed
    /// value the caller reviewed is still current. Unrelated edits since the
    /// review rebase onto the current revision; a changed preference is stale.
    func commitProjectPreferences(_ edit: ProjectPreferencesEdit, expectedDocumentID: DocumentID,
                                  expectedPreferences: ProjectPreferences?) throws {
        let document = authoringDocument
        guard document.id == expectedDocumentID, document.projectPreferences == expectedPreferences else {
            throw ProjectPreferencesError.stale
        }
        let availability = projectPreferencesAvailability
        let command = try ProjectPreferencesCommandRegistry().prepare(edit, expectedDocumentID: document.id,
            expectedRevision: document.revision, document: document,
            isLifecycleAvailable: availability.isAvailable, lifecycleDisabledReason: availability.reason)
        _ = try documentSession.execute(command)
    }

    // MARK: SF-1208 / SF-1211 build settings (OD-042, ADR-0122)

    @Published private(set) var buildSettingsStatus = ""
    private(set) var lastBuildSettingsDiagnostic: BuildSettingsDiagnostic?

    /// SF-1208-002/004/005 (ADR-0122): saves Check Website's build-settings
    /// draft as one undoable project-preferences transaction, only while the
    /// saved settings the user reviewed are still current. Grid preferences and
    /// unrelated edits since the review are kept. On any failure the project is
    /// unchanged, the draft stays with the caller and the status names a repair.
    @discardableResult
    func saveBuildSettings(_ settings: BuildProfileSettings?, reviewed: BuildProfileSettings?,
                           operation: String = "save-build-settings") -> Bool {
        let started = ContinuousClock.now
        let document = authoringDocument
        let normalized = settings?.isEmpty == true ? nil : settings
        let changed = normalized?.changedSettingIDs(from: reviewed) ?? reviewed?.changedSettingIDs(from: nil) ?? []
        guard staticBuildPhase != .writing else {
            buildSettingsStatus = "Wait for the build to finish, or cancel it, before changing build settings. Your draft is kept."
            recordBuildSettings(operation, started: started, failure: "build-running", settings: changed)
            announcementPoster.post(buildSettingsStatus)
            return false
        }
        guard document.projectPreferences?.build == reviewed else {
            buildSettingsStatus = "SF-1208-004: this project's build settings changed elsewhere, for example by Undo. Revert to review the current values."
            recordBuildSettings(operation, started: started, failure: "stale-context", settings: changed)
            announcementPoster.post(buildSettingsStatus)
            return false
        }
        do {
            try commitProjectPreferences(.build(normalized), expectedDocumentID: document.id,
                                         expectedPreferences: document.projectPreferences)
        } catch let error as ProjectPreferencesError {
            buildSettingsStatus = error == .noChanges ? "Build settings already have these values."
                : (error.errorDescription ?? "Build settings could not be saved. The project is unchanged.")
            recordBuildSettings(operation, started: started, failure: Self.buildSettingsCategory(error), settings: changed)
            announcementPoster.post(buildSettingsStatus)
            return false
        } catch {
            buildSettingsStatus = "SF-1208-004: build settings could not be saved. The project is unchanged; try again or Revert."
            recordBuildSettings(operation, started: started, failure: "command-rejected", settings: changed)
            announcementPoster.post(buildSettingsStatus)
            return false
        }
        synchronizeProjectPreferences(authoringDocument)
        buildSettingsStatus = normalized == nil
            ? "Build settings removed. This project follows the SiteForge defaults; Undo restores them."
            : "Build settings saved in this project. Undo restores the previous values."
        recordBuildSettings(operation, started: started, failure: "none", settings: changed)
        announcementPoster.post(buildSettingsStatus)
        if isBuildDiagnosticsPresented { runStaticBuildPreflight() }
        return true
    }

    /// SF-1211-002 (ADR-0122): the one-step repair offered beside a finding of
    /// the current check, if any. Earlier or running checks offer none.
    func buildRepairAction(for finding: StaticBuildFinding) -> StaticBuildRepairAction? {
        guard let compilation = staticBuildCompilation, compilation.findings.contains(finding),
              compilation.documentID == authoringDocument.id, compilation.revision == authoringDocument.revision,
              staticBuildPhase != .preflighting, staticBuildPhase != .writing else { return nil }
        // The settings the check used (ADR-0123); the same revision, so they equal the current ones.
        return StaticBuildRepairAction.action(for: finding, report: compilation.report,
            settings: compilation.buildSettings ?? BuildSettingsResolution(document: authoringDocument),
            profile: compilation.profile,
            customCodeDigest: CustomCodeReview.digest(authoringDocument.websiteMetadata))
    }

    /// SF-1211-002/004 (ADR-0122): applies a repair. A settings repair is one
    /// undoable project-preferences edit; a profile repair changes only this check.
    @discardableResult
    func applyBuildRepair(_ action: StaticBuildRepairAction) -> Bool {
        let current = authoringDocument.projectPreferences?.build
        var next = current ?? BuildProfileSettings()
        switch action {
        case .useProfile(let profile):
            staticBuildProfile = profile
            buildSettingsStatus = "Checking with the \(profile.title) profile. The project is unchanged."
            announcementPoster.post(buildSettingsStatus)
            if isBuildDiagnosticsPresented { runStaticBuildPreflight() }
            return true
        case .raiseBudget(let kind, let kilobytes):
            next.setBudget(kind, kilobytes)
        case .allowWarnings:
            next.releasePolicy = .errorsOnly
        case .acknowledgeCustomCode(let digest):
            // ADR-0037 amendment: only the code the check showed can be marked
            // as reviewed; code edited since then needs a new check and review.
            guard digest == CustomCodeReview.digest(authoringDocument.websiteMetadata) else {
                buildSettingsStatus = "SF-1107-004: the custom code changed after this check. Check the website again, review the code, then mark it as reviewed."
                recordBuildSettings("review-custom-code", started: ContinuousClock.now, failure: "stale-context",
                                    settings: [.customCodeReview])
                announcementPoster.post(buildSettingsStatus)
                return false
            }
            next.reviewedCustomCodeDigest = digest
            return saveBuildSettings(next, reviewed: current, operation: "review-custom-code")
        }
        return saveBuildSettings(next, reviewed: current, operation: "repair-build-settings")
    }

    /// SF-1208-008 / SF-1211-008: no setting values or project content are recorded.
    private func recordBuildSettings(_ operation: String, started: ContinuousClock.Instant, failure: String,
                                     settings: [BuildSettingID]) {
        let elapsed = started.duration(to: .now).components
        let milliseconds = elapsed.seconds * 1_000 + elapsed.attoseconds / 1_000_000_000_000_000
        let specific = failure == "none" ? ["SF-1208-001", "SF-1208-002", "SF-1208-005"] : ["SF-1208-004"]
        lastBuildSettingsDiagnostic = BuildSettingsDiagnostic(
            requirementIDs: specific + ["SF-1208-008", "SF-1211-008"], operation: operation,
            sanitizedDocumentID: DiagnosticStableIdentifier.sanitize(authoringDocument.id.description,
                                                                     domain: .document, kind: "document"),
            settingIDs: settings.map(\.rawValue), durationMilliseconds: Int(max(0, milliseconds)),
            failureCategory: failure)
    }

    private static func buildSettingsCategory(_ error: ProjectPreferencesError) -> String {
        switch error {
        case .stale: "stale-context"
        case .cancelled: "cancelled"
        case .invalidValue, .invalidBuildBudget: "invalid-value"
        case .unavailable: "lifecycle-unavailable"
        case .noChanges: "no-changes"
        }
    }
    @Published private(set) var formValidationPreviewState = LocalFormValidationPreviewState()
    @Published var isBuildDiagnosticsPresented = false
    @Published var staticBuildProfile: LocalBuildProfile = .development
    @Published private(set) var staticBuildPhase: StaticBuildWorkspacePhase = .idle
    @Published private(set) var staticBuildCompilation: StaticBuildCompilation?
    /// SF-1208 (ADR-0123): files changed since the previous check of the same project and profile.
    @Published private(set) var staticBuildChanges: StaticOutputChangeSummary?
    /// SF-1204/SF-1206/SF-1208/SF-1211-008 (ADR-0123): value-free record of the last completed check.
    private(set) var lastStaticOutputDiagnostic: StaticOutputDiagnostic?
    @Published private(set) var staticBuildFindingReceipt: StaticBuildFindingReceipt?
    @Published private(set) var isRevealingBuildFinding = false
    @Published private(set) var buildFindingRevealStatus = ""
    @Published private(set) var buildFindingEditorRequest: StaticBuildFindingEditorRequest?
    private var browserFindingOrigin: StaticBuildFindingOrigin?
    private var staticFindingOrigin: StaticBuildFindingOrigin?
    private var findingRevealTask: Task<Void, Never>?
    private var findingRevealID = UUID()
    private struct PendingFindingReveal {
        let receipt: StaticBuildFindingReceipt
        let finding: StaticBuildFinding
        let source: StaticBuildFindingSource
        let pageID: PageID
        let nodeID: NodeID
        let sceneID: CanvasViewportSceneID
        let openingSelection: [NodeID]
        let destination: StaticBuildFindingEditor
        let inspectorTab: InspectorTab
        let breakpoint: ResponsiveBreakpoint
        let viewportWidth: Double
    }
    private var pendingFindingReveal: PendingFindingReveal?
    @Published private(set) var staticBuildStatus = "Run preflight to inspect local static output."
    /// SF-1209-008 (ADR-0145): the last local export's value-free record.
    @Published private(set) var lastStaticExportDiagnostic: StaticExportDiagnostic?
    let documentSession: DocumentSession
    let lifecycle: DocumentLifecycleController
    private var documentSessionObservation: AnyCancellable?
    private let viewportRegistry = CanvasViewportCommandRegistry()
    private let viewportPreparer: CanvasViewportScenePreparer
    private let scenePreparationWorker = WorkspaceScenePreparationWorker()
    private let previewRuntimeCompiler = LocalPreviewRuntimeCompiler()
    private let staticBuildWorker = StaticBuildWorker()
    private let renderWorker = CanvasRenderWorker()
    private let selectionRegistry = SelectionCommandRegistry()
    private let isolationRegistry = IsolationCommandRegistry()
    private let selectionOverlayPlanner = SelectionOverlayPlanner()
    private let insertionRegistry = InsertionCommandRegistry()
    private let dragDropRegistry = DragDropCommandRegistry()
    private let clipboardRegistry = ClipboardTransferRegistry()
    private let textEditingRegistry = InlineTextCommandRegistry()
    private let transformRegistry = TransformCommandRegistry()
    private let geometryInspectorRegistry = GeometryInspectorCommandRegistry()
    private var geometryInspectorAvailabilityCache = GeometryInspectorAvailabilityCache()
    private var transformAvailabilityCache = WorkspaceAvailabilityCache<GeometryInspectorAvailabilityCache.Key, TransformOperation, TransformAvailability>()
    private struct InsertionAvailabilityKey: Equatable {
        let identity: InsertionOperationIdentity
        let viewport: CanvasViewportState
        let renderer: CanvasRenderRequestIdentity?
        let context: InsertionValidationContext
        let parentID: NodeID
        let index: Int
        let assetID: AssetID?
    }
    private struct InsertionAvailabilityOperation: Equatable {
        let kind: InsertionKind
        let template: AuthoringElementTemplate?
    }
    private var insertionAvailabilityCache = WorkspaceAvailabilityCache<InsertionAvailabilityKey, InsertionAvailabilityOperation, InsertionAvailability>()
    private struct DragDropAvailabilityKey: Equatable {
        let scope: LayoutInspectorDraftScope
        let revision: UInt64
        let renderer: CanvasRenderRequestIdentity
        let context: DragDropValidationContext
    }
    private struct DragDropAvailabilityOperation: Equatable {
        let sourceID: NodeID
        let destination: DragDestination
        let provenance: DragDropProvenance
    }
    // Multiple context actions per visible Layers row share one revision.
    // Keep their working set bounded without evicting it on every row redraw.
    private var dragDropAvailabilityCache = WorkspaceAvailabilityCache<DragDropAvailabilityKey, DragDropAvailabilityOperation, DragDropAvailability>(capacity: 256)
    private let sizingConstraintRegistry = SizingConstraintCommandRegistry()
    private let containerLayoutRegistry = ContainerLayoutCommandRegistry()
    private let fluidValueRegistry = FluidValueCommandRegistry()
    private let responsiveVisibilityRegistry = ResponsiveVisibilityCommandRegistry()
    private let designInspectorRegistry = DesignInspectorCommandRegistry()
    private let advancedStyleRegistry = AdvancedStyleCommandRegistry()
    private let designBoxStyleRegistry = DesignBoxStyleCommandRegistry()
    /// Lane C4: the last Rename/Lock/Unlock layer announcement or refusal (menus, UI tests).
    @Published private(set) var lastLayerEditAnnouncement = ""
    private let typographyRegistry = TypographyCommandRegistry()
    private let semanticElementRegistry = SemanticElementCommandRegistry()
    private let accessibilityMetadataRegistry = AccessibilityMetadataCommandRegistry()
    private let imageImportWorker = ImageImportWorker()
    private let fontImportWorker = FontImportWorker()
    private let mediaImportWorker = MediaImportWorker()
    private let imageThumbnailWorker = ImageThumbnailWorker()
    private let imageInspectorRegistry = ImageInspectorCommandRegistry()
    private let formInspectorRegistry = FormInspectorCommandRegistry()
    private let snapResolver = SnapResolver()
    private let guideRegistry = GuideCommandRegistry()
    private let renderSurfaceID = CanvasRenderSurfaceID()
    let canvasRenderDiagnostics = CanvasRenderDiagnostics()
    let selectionDiagnostics = SelectionDiagnostics()
    let isolationDiagnostics = IsolationDiagnostics()
    let insertionDiagnostics = InsertionDiagnostics()
    let dragDropDiagnostics = DragDropDiagnostics()
    let clipboardDiagnostics = ClipboardDiagnostics()
    let textEditingDiagnostics = TextEditDiagnostics()
    let transformDiagnostics = TransformDiagnostics()
    let geometryInspectorDiagnostics = GeometryInspectorDiagnostics()
    let containerLayoutDiagnostics = ContainerLayoutDiagnostics()
    let fluidValueDiagnostics = FluidValueDiagnostics()
    let responsiveVisibilityDiagnostics = ResponsiveVisibilityDiagnostics()
    let advancedStyleDiagnostics = AdvancedStyleDiagnostics()
    let snapDiagnostics = SnapDiagnostics()
    let viewportDiagnostics: CanvasViewportDiagnostics
    private let announcementPoster: AccessibilityAnnouncementPoster
    private var viewportDocumentID: DocumentID
    private var preparationTask: Task<Void, Never>?
    private let responsiveReviewWorker = ResponsiveBreakpointReviewWorker()
    private var responsiveReviewTask: Task<Void, Never>?
    private var responsiveReviewRequestID = UUID()
    private var responsivePresentationRequestID = UUID()
    private var previewPreparationTask: Task<Void, Never>?
    private var previewPreparationID = UUID()
    private var staticBuildTask: Task<Void, Never>?
    private let componentDependencyWorker = ComponentDependencyIndexWorker()
    private var componentDependencyTask: Task<Void, Never>?
    private var componentDependencyRequestedDocumentID: DocumentID?
    private var componentDependencyRequestedRevision: UInt64?
    private var componentDependencyRequestID: UInt64 = 0
    private var staticBuildRequestID: UInt64 = 0
    private var previousRenderScene: CanvasRenderSceneSnapshot?
    private var selectionScene: SelectionSceneSnapshot?
    private var pendingSelectionLifecycleBoundary: SelectionLifecycleBoundary?
    private var pendingSelectionAfterInsertion: NodeID?
    private var pendingSelectionAfterClipboard: [NodeID]?
    private var pendingSelectionAfterInspectorEdit: SelectionState?
    let editCommitRequests = PassthroughSubject<WorkspaceEditCommitRequest, Never>()
    @Published private(set) var workspaceActionStatus = ""
    private var isPreparingWorkspaceAction = false

    func clearWorkspaceActionNotice() { workspaceActionStatus = "" }

    /// Must run at the command event, before any snapshot or context change.
    /// Deferred SwiftUI focus-loss is too late for File > Save / toolbar Preview.
    @discardableResult
    func prepareForWorkspaceAction(_ action: WorkspaceEditCommitRequest.Action, requiresCleanEditors: Bool = false) -> Bool {
        guard !isPreparingWorkspaceAction else { return !requiresCleanEditors }
        isPreparingWorkspaceAction = true
        defer { isPreparingWorkspaceAction = false }
        let request = WorkspaceEditCommitRequest(action, requiresCleanEditors: requiresCleanEditors)
        if requiresCleanEditors,
           textEditingSession.isActive || (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() == true {
            request.reject()
        }
        editCommitRequests.send(request)
        if request.isAccepted, let preview = designStylePreview, !finishDesignStylePreview(owner: preview.owner) { request.reject() }
        if request.isAccepted, textEditingSession.isActive { commitTextEditing() }
        guard request.isAccepted, !textEditingSession.isActive else {
            workspaceActionStatus = "\(action.rawValue) paused. Finish the current edit or press Escape to cancel its draft, then retry. This action has not run; the remaining draft is retained."
            announcementPoster.post(workspaceActionStatus)
            return false
        }
        workspaceActionStatus = ""
        return true
    }

    /// Phase C1: `InspectorTab` is a destination alias. `.design`, `.layout`
    /// and `.content` open the Properties pane and reveal Fill, Position & Size
    /// or the object's type section.
    @discardableResult
    func selectInspectorTab(_ tab: InspectorTab) -> Bool {
        guard tab != inspectorTab else { revealInspectorDestination(tab); return true }
        guard prepareForWorkspaceAction(.context) else { return false }
        inspectorTab = tab
        revealInspectorDestination(tab)
        return true
    }

    /// Phase C1: the visible Inspector pane.
    var inspectorPane: InspectorPane { inspectorTab.pane }

    /// Choosing a pane keeps the current Properties destination and reveals nothing.
    @discardableResult
    func selectInspectorPane(_ pane: InspectorPane) -> Bool {
        guard pane != inspectorTab.pane else { return true }
        guard prepareForWorkspaceAction(.context) else { return false }
        inspectorTab = pane.primaryTab
        return true
    }

    func isInspectorSectionExpanded(_ section: InspectorSectionID) -> Bool {
        !collapsedInspectorSections.contains(section) || revealedInspectorSections.contains(section)
    }

    /// A user toggle. Collapsing first commits (or keeps) open drafts through
    /// the same gate as a pane switch, so a collapsed section never strands a
    /// draft; a refused commit leaves the section open.
    @discardableResult
    func setInspectorSection(_ section: InspectorSectionID, expanded: Bool) -> Bool {
        guard expanded != isInspectorSectionExpanded(section) else { return true }
        if !expanded { guard prepareForWorkspaceAction(.context) else { return false } }
        revealedInspectorSections.remove(section)
        if expanded { collapsedInspectorSections.remove(section) } else { collapsedInspectorSections.insert(section) }
        return true
    }

    /// Option-click on a section header: every listed section follows.
    @discardableResult
    func setInspectorSections(_ sections: [InspectorSectionID], expanded: Bool) -> Bool {
        if !expanded { guard prepareForWorkspaceAction(.context) else { return false } }
        for section in sections {
            revealedInspectorSections.remove(section)
            if expanded { collapsedInspectorSections.remove(section) } else { collapsedInspectorSections.insert(section) }
        }
        return true
    }

    /// Opens a section for this reveal only (the saved preference is kept)
    /// and asks the Inspector to scroll to it.
    func revealInspectorSection(_ section: InspectorSectionID) {
        if collapsedInspectorSections.contains(section) { revealedInspectorSections.insert(section) }
        inspectorSectionRevealRequest = InspectorSectionRevealRequest(section: section)
    }

    private func revealInspectorDestination(_ tab: InspectorTab) {
        if let section = tab.revealSection { revealInspectorSection(section) }
    }

    /// Phase C1 (S3 plan step 1): what the Inspector is about.
    var inspectorScope: InspectorScope {
        guard let pageID = effectiveSelectedPageID else { return .none }
        if selectionState.isEmpty { return editingComponentID == nil && !editingSiteChrome ? .page(pageID) : .none }
        if isInspectingPageBackground { return .pageBackground(pageID) }
        guard let primaryID = selectionState.primaryID else { return .page(pageID) }
        return .object(pageID: pageID, primaryID: primaryID, count: selectionState.count)
    }

    /// Website › Page › ancestors › object for the scope header.
    var inspectorBreadcrumb: [InspectorBreadcrumbItem] {
        InspectorBreadcrumb.items(page: activeDisplayedPage,
                                  primaryID: isInspectingPageBackground ? nil : selectionState.primaryID)
    }

    /// A crumb click: Website opens Website Settings, the page shows the Page
    /// scope (clears the selection), an ancestor selects that object.
    func selectInspectorBreadcrumb(_ item: InspectorBreadcrumbItem) {
        switch item.target {
        case .website: presentWebsiteSettings()
        case .page: performSelectionCommand(.clear, provenance: .pointer)
        case .node(let id): performSelectionCommand(.replace, targetID: id, provenance: .pointer)
        }
    }
    private var selectionMarqueeDraft: SelectionMarqueeDraft?
    private var retainedTextEditingFrame: WorldRect?
    // A viewport is editor convenience state. Fit a fresh/adopted document
    // once after the AppKit canvas has a real usable size, then retain that
    // fit on resizes until user navigation changes the policy.
    private var shouldInitialFitViewport = true
    private var activePointerDragTransfer: LocalLayerDragTransfer?
    private var activePointerDropCallback: LocalLayerDragCallbackToken?
    private var pointerDragCallbackGeneration: UInt64 = 0
    private var thumbnailTasks: [AssetID: Task<Void, Never>] = [:]
    private var thumbnailRequestIDs: [AssetID: UUID] = [:]
    private var thumbnailResourceIDs: [AssetID: ResourceID] = [:]
    private var thumbnailDocumentID: DocumentID?
    private struct IsolationRestorationSnapshot {
        let documentID: DocumentID
        let pageID: PageID?
        let selection: SelectionState
        let viewport: CanvasViewportState
        let navigatorTab: NavigatorTab
        let inspectorTab: InspectorTab
        let isolationRootID: NodeID?
    }
    private var isolationRestorationStack: [IsolationRestorationSnapshot] = []

    init(
        documentSession: DocumentSession = DocumentSession(),
        lifecycle: DocumentLifecycleController? = nil,
        initialWorldGridVisible: Bool = true,
        viewportPreparer: CanvasViewportScenePreparer = CanvasViewportScenePreparer(),
        viewportDiagnostics: CanvasViewportDiagnostics = CanvasViewportDiagnostics(),
        announcementPoster: AccessibilityAnnouncementPoster = .native
    ) {
        self.documentSession = documentSession
        let initialDocument = documentSession.document
        isWorldGridVisible = initialWorldGridVisible
        viewportState = try! CanvasViewportState()
        viewportDocumentID = initialDocument.id
        self.viewportPreparer = viewportPreparer
        self.viewportDiagnostics = viewportDiagnostics
        self.announcementPoster = announcementPoster
        selectedPageID = initialDocument.pages.first?.id
        isolationRootID = CanonicalIsolationRoot.resolved(in: initialDocument)?.nodeID
        let lifecycle = lifecycle ?? DocumentLifecycleController(session: documentSession)
        precondition(lifecycle.session === documentSession, "Workspace state and lifecycle must own the same session")
        self.lifecycle = lifecycle
        documentSessionObservation = documentSession.$document.dropFirst().sink { [weak self] document in
            // `DocumentSession` publishes synchronously as a transaction
            // commits. Forwarding that publication directly into the shell
            // can occur while SwiftUI is reconciling the originating control
            // (notably an Inspector or Layers button), which is undefined.
            // Synchronize derived editor state on the next main event turn;
            // the revision guard makes superseded publications neutral.
            DispatchQueue.main.async { [weak self] in
                guard let self,
                      self.authoringDocument.id == document.id,
                      self.authoringDocument.revision == document.revision else {
                    return
                }
                self.reconcileVariantEditingTarget()
                self.formValidationPreviewState.invalidate(for: document)
                self.browserPreview.noteRevision(documentID: document.id, revision: document.revision)
                self.synchronizeIsolationRoot(document)
                self.synchronizeViewportDocumentBoundary(document)
                self.synchronizeProjectPreferences(document)
                self.registerProjectFontsForCanvas(document)
                self.synchronizeComponentLibraryDamage(document)
            }
        }
        refreshImageThumbnails(for: authoringDocument)
        synchronizeProjectPreferences(authoringDocument)
        registerProjectFontsForCanvas(authoringDocument)
        refreshComponentLibraryDamage(announce: false)
    }

    /// Preview snapshots are deliberately captured at an explicit user action.
    /// Subsequent editor changes do not mutate an open preview until Refresh.
    @discardableResult
    func openPreview() -> Bool {
        guard prepareForWorkspaceAction(.preview) else { return false }
        guard layoutInspectorHasCurrentScene, selectionScene?.activePageID == effectiveSelectedPageID,
              canvasRenderPlanLocaleID == canvasShownLocaleID, canvasRenderPlanMirrors == canvasMirrorsRightToLeft else {
            workspaceActionStatus = "Preview is waiting for the latest canvas. Retry Preview after the current edit appears."
            announcementPoster.post(workspaceActionStatus)
            return false
        }
        guard componentOutputIsAvailable else {
            previewState.rejectComponentRecovery(); announcementPoster.post(previewState.status); return false
        }
        previewState.open(plan: canvasRenderPlan)
        previewLocaleID = canvasShownLocaleID
        previewMirrorsRightToLeft = canvasMirrorsRightToLeft
        isPreviewPresented = true
        announcementPoster.post(previewState.status)
        preparePreviewRuntime()
        return true
    }

    func openBrowserPreview() {
        guard !isBuildDiagnosticsPresented else {
            buildFindingRevealStatus = "Close Check Website before opening Website Preview."
            return
        }
        if browserPreview.isExporting {
            guard prepareForWorkspaceAction(.context, requiresCleanEditors: true) else { return }
            isBrowserPreviewPresented = true
            buildFindingRevealStatus = "Export is still running. Wait for it to finish or choose Cancel Export; Refresh has not started."
            return
        }
        guard prepareForWorkspaceAction(.preview) else { return }
        cancelDragDrop()
        cancelInsertion(resetTool: true)
        cancelTransform()
        cancelGuideEditing()
        isBrowserPreviewPresented = true
        startBrowserPreviewBuild()
    }

    func refreshBrowserPreview() {
        guard !browserPreview.isExporting else {
            buildFindingRevealStatus = "Wait for Export to finish, or cancel Export before refreshing."
            return
        }
        guard prepareForWorkspaceAction(.preview) else { return }
        startBrowserPreviewBuild()
    }

    private func startBrowserPreviewBuild() {
        cancelBuildFindingReveal(silent: true)
        buildFindingEditorRequest = nil; buildFindingRevealStatus = ""
        // Website Preview and its export show the site as saved: the stored
        // project, never the open definition presented as the variant being
        // edited (which would draw every copy with that variant, OD-033).
        let document = documentSession.document
        let originPageID = effectiveSelectedPageID, originDefinitionID = editingComponentID
        browserFindingOrigin = currentBuildFindingOrigin
        browserPreview.build(document: document, pageID: originPageID,
                             package: lifecycle.staticBuildResourceSnapshot(),
                             localeID: canvasShownLocaleID,
                             isDocumentCurrent: { [weak self] id in self?.authoringDocument.id == id }) { [weak self] id, revision in
            self?.authoringDocument.id == id && self?.authoringDocument.revision == revision
                && self?.effectiveSelectedPageID == originPageID && self?.editingComponentID == originDefinitionID
        }
    }

    var canIsolateSelection: Bool {
        guard selectionState.count == 1, let id = selectionState.primaryID,
              let page = activeAuthoringPage,
              let node = page.nodes.first(where: { $0.id == id }) else { return false }
        return CanonicalIsolationRoot.supportedKinds.contains(node.kind) && node.insertionGeometry != nil
    }

    var isolationBreadcrumb: [DocumentNode] {
        guard let rootID = isolationRootID, let page = activeAuthoringPage else { return [] }
        let byID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
        var result: [DocumentNode] = [], current: NodeID? = rootID, visited = Set<NodeID>()
        while let id = current, visited.insert(id).inserted, let node = byID[id] {
            result.append(node)
            if case .node(let parentID) = node.parent { current = parentID } else { current = nil }
        }
        return result.reversed()
    }

    @discardableResult
    func enterIsolation(provenance: IsolationCommandProvenance) -> Bool {
        guard prepareForWorkspaceAction(.context) else { return false }
        let started = DispatchTime.now().uptimeNanoseconds
        guard canIsolateSelection, let rootID = selectionState.primaryID,
              let pageID = effectiveSelectedPageID, let context = isolationContext(pageID: pageID) else {
            lastIsolationAnnouncement = IsolationCommandError.noSelection.localizedDescription
            return false
        }
        let snapshot = IsolationRestorationSnapshot(documentID: authoringDocument.id,
            pageID: selectedPageID, selection: selectionState, viewport: viewportState,
            navigatorTab: navigatorTab, inspectorTab: inspectorTab,
            isolationRootID: isolationRootID)
        do {
            let command = try isolationRegistry.prepare(rootID: rootID, document: authoringDocument,
                                                        expected: context, live: context)
            _ = try documentSession.execute(command)
            isolationRestorationStack.append(snapshot)
            isolationRootID = rootID
            selectionState.setContainer(rootID)
            selectionState.setSelection([], primary: nil, anchor: nil, provenance: .lifecycleRepair)
            lastIsolationAnnouncement = "Isolated \(activeAuthoringPage?.nodes.first(where: { $0.id == rootID })?.name ?? "container")"
            announcementPoster.post(lastIsolationAnnouncement)
            scheduleScenePreparation()
            Task { await isolationDiagnostics.append(IsolationDiagnosticFactory.make(
                operation: "enter-\(provenance.rawValue)", nodeID: rootID, started: started, result: "success")) }
            return true
        } catch let error as IsolationCommandError {
            lastIsolationAnnouncement = error.localizedDescription
            announcementPoster.post(lastIsolationAnnouncement)
            Task { await isolationDiagnostics.append(IsolationDiagnosticFactory.make(
                operation: "enter-\(provenance.rawValue)", nodeID: rootID, started: started,
                result: "failure", error: error)) }
            return false
        } catch { return false }
    }

    func exitIsolation(all: Bool = false) {
        guard prepareForWorkspaceAction(.context) else { return }
        guard isolationRootID != nil, let pageID = effectiveSelectedPageID,
              let context = isolationContext(pageID: pageID) else { return }
        do {
            let snapshot = all ? isolationRestorationStack.first : isolationRestorationStack.last
            let restoredRootID = all ? nil : snapshot?.isolationRootID
            let command = try isolationRegistry.prepare(rootID: restoredRootID,
                                                        document: authoringDocument,
                                                        expected: context, live: context,
                                                        requiresSelection: false)
            _ = try documentSession.execute(command)
            isolationRootID = restoredRootID
            selectionState.setContainer(restoredRootID)
            if let snapshot {
                selectionState = snapshot.selection
                viewportState = snapshot.viewport
                navigatorTab = snapshot.navigatorTab
                _ = selectInspectorTab(snapshot.inspectorTab)
            }
            if all { isolationRestorationStack.removeAll() }
            else if !isolationRestorationStack.isEmpty { isolationRestorationStack.removeLast() }
            lastIsolationAnnouncement = all ? "Exited all canvas isolation" : "Exited canvas isolation"
            announcementPoster.post(lastIsolationAnnouncement)
            scheduleScenePreparation()
        } catch {
            lastIsolationAnnouncement = error.localizedDescription
            announcementPoster.post(lastIsolationAnnouncement)
        }
    }

    func toggleFocusMode() {
        isFocusModeEnabled.toggle()
        lastIsolationAnnouncement = isFocusModeEnabled ? "Focus mode enabled" : "Focus mode disabled"
        announcementPoster.post(lastIsolationAnnouncement)
    }

    func openPresentationMode() {
        if openPreview() { isPresentationMode = true }
    }

    func closePresentationMode() {
        isPresentationMode = false
        closePreview()
    }

    private func isolationContext(pageID: PageID) -> IsolationCommandContext? {
        guard let plan = canvasRenderPlan else { return nil }
        return .init(documentID: authoringDocument.id, pageID: pageID,
                     revision: authoringDocument.revision,
                     sceneID: plan.identity.sceneID,
                     rendererGeneration: plan.identity.sceneGeneration,
                     selectionIDs: selectionState.orderedIDs,
                     availableNodeIDs: Set(selectionScene?.targets.filter(\.isAvailable).map(\.id) ?? []))
    }

    private func synchronizeIsolationRoot(_ document: CanonicalDocument) {
        let resolved = CanonicalIsolationRoot.resolved(in: document)?.nodeID
        // Layers may inspect a nested container without entering isolation.
        // An ordinary edit must not replace that selection scope with nil
        // merely because the unchanged document has no isolation root.
        if isolationRootID != resolved {
            isolationRootID = resolved
            selectionState.setContainer(resolved)
        }
        if resolved == nil, !isolationRestorationStack.isEmpty { isolationRestorationStack.removeAll() }
    }

    func refreshPreview() {
        guard prepareForWorkspaceAction(.preview) else { return }
        guard layoutInspectorHasCurrentScene, selectionScene?.activePageID == effectiveSelectedPageID,
              canvasRenderPlanLocaleID == canvasShownLocaleID, canvasRenderPlanMirrors == canvasMirrorsRightToLeft else {
            workspaceActionStatus = "Preview is waiting for the latest canvas. Retry Refresh after the current edit appears."
            announcementPoster.post(workspaceActionStatus)
            return
        }
        guard componentOutputIsAvailable else {
            previewState.rejectComponentRecovery(); announcementPoster.post(previewState.status); return
        }
        if previewLocaleID == canvasShownLocaleID, previewMirrorsRightToLeft == canvasMirrorsRightToLeft,
           previewState.runtime?.documentID == authoringDocument.id,
           previewState.runtime?.revision == authoringDocument.revision,
           previewState.runtime?.pages.allSatisfy({ $0.viewportBounds.size.width == viewportLayoutWidth }) == true {
            previewState.noteAlreadyCurrent(revision: authoringDocument.revision)
            announcementPoster.post(previewState.status)
            return
        }
        previewState.refresh(plan: canvasRenderPlan)
        previewLocaleID = canvasShownLocaleID
        previewMirrorsRightToLeft = canvasMirrorsRightToLeft
        announcementPoster.post(previewState.status)
        preparePreviewRuntime()
    }

    private var componentOutputIsAvailable: Bool {
        do {
            for instance in CanonicalComponentGraph.outputInstances(in: authoringDocument) {
                if try CanonicalComponentOverrides.requiresRecovery(instance: instance, document: authoringDocument) { return false }
            }
            return true
        } catch { return false }
    }

    func closePreview() {
        previewPreparationID = UUID()
        previewPreparationTask?.cancel()
        previewPreparationTask = nil
        isPreviewPresented = false
        isPresentationMode = false
        previewState.close()
        announcementPoster.post(previewState.status)
    }

    func openBuildDiagnostics() {
        guard !isBrowserPreviewPresented else {
            buildFindingRevealStatus = "Close Website Preview before opening Check Website."
            return
        }
        if presentRunningStaticBuild() { return }
        guard prepareForWorkspaceAction(.preview) else { return }
        isBuildDiagnosticsPresented = true
        if staticBuildCompilation?.documentID != authoringDocument.id
            || staticBuildCompilation?.revision != authoringDocument.revision
            || staticBuildCompilation?.profile != staticBuildProfile
            || staticBuildFindingReceipt == nil || staticFindingOrigin != currentBuildFindingOrigin
            || staticBuildPhase == .stale || staticBuildPhase == .cancelled {
            startStaticBuildPreflight()
        }
    }

    func runStaticBuildPreflight() {
        guard !isBrowserPreviewPresented else {
            buildFindingRevealStatus = "Close Website Preview before opening Check Website."
            return
        }
        if presentRunningStaticBuild() { return }
        guard prepareForWorkspaceAction(.preview) else { return }
        isBuildDiagnosticsPresented = true
        startStaticBuildPreflight()
    }

    private func presentRunningStaticBuild() -> Bool {
        guard staticBuildPhase == .writing, staticBuildTask != nil else { return false }
        isBuildDiagnosticsPresented = true
        buildFindingRevealStatus = "Local output is still being written. Wait for it to finish, or choose Cancel before checking again. The selected snapshot has not changed."
        announcementPoster.post(buildFindingRevealStatus)
        return true
    }

    private func startStaticBuildPreflight() {
        cancelBuildFindingReveal(silent: true)
        buildFindingEditorRequest = nil; buildFindingRevealStatus = ""
        staticBuildFindingReceipt = nil
        cancelStaticBuild(silent: true)
        guard staticBuildRequestID < UInt64.max else {
            staticBuildPhase = .failed("request-exhausted")
            staticBuildStatus = "Build diagnostics are unavailable until this workspace is reopened."
            return
        }
        staticBuildRequestID += 1
        let request = staticBuildRequestID
        let receiptID = UUID()
        staticFindingOrigin = currentBuildFindingOrigin
        // Check Website and local output compile the stored project, not the
        // variant presentation of an open definition (OD-033).
        let document = documentSession.document
        let profile = LocalBuildProfileSelection(profile: staticBuildProfile)
        let package = lifecycle.staticBuildResourceSnapshot()
        let started = ContinuousClock.now
        staticBuildPhase = .preflighting
        staticBuildStatus = "Checking the immutable revision \(document.revision) snapshot…"
        staticBuildTask = Task(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            defer { if staticBuildRequestID == request { staticBuildTask = nil } }
            let result = await staticBuildWorker.compile(document: document, profile: profile, package: package)
            guard !Task.isCancelled, staticBuildRequestID == request else { return }
            guard authoringDocument.id == result.documentID,
                  authoringDocument.revision == result.revision,
                  staticBuildProfile == result.profile else {
                staticBuildPhase = .stale
                staticBuildStatus = "The project changed during preflight. Run it again for the current revision."
                return
            }
            // SF-1208 (ADR-0123): what this check changes compared with the previous
            // check of the same project and profile, by each file's cache key.
            if let previous = staticBuildCompilation, previous.documentID == result.documentID,
               previous.profile == result.profile, let before = previous.report?.outputFiles,
               let after = result.report?.outputFiles {
                staticBuildChanges = StaticOutputChangeSummary(previous: before, current: after)
            } else {
                staticBuildChanges = nil
            }
            let elapsed = started.duration(to: .now).components
            let milliseconds = elapsed.seconds * 1_000 + elapsed.attoseconds / 1_000_000_000_000_000
            lastStaticOutputDiagnostic = StaticOutputDiagnostic(compilation: result,
                                                                durationMilliseconds: Int(max(0, milliseconds)))
            staticBuildCompilation = result
            staticBuildFindingReceipt = .init(id: receiptID, compilation: result)
            staticBuildPhase = result.canWrite ? .ready : .failed("preflight-blocked")
            let blocking = result.findings.filter { $0.severity == .error }.count
            staticBuildStatus = blocking == 0
                ? "Preflight ready: \(result.report?.filePaths.count ?? 0) files, \(result.findings.count) finding(s)."
                : "Preflight found \(blocking) blocking issue(s). Repair them before building."
            announcementPoster.post(staticBuildStatus)
            staticBuildTask = nil
        }
    }

    func cancelStaticBuild(silent: Bool = false) {
        guard staticBuildTask != nil else { return }
        staticBuildTask?.cancel(); staticBuildTask = nil
        if staticBuildRequestID < UInt64.max { staticBuildRequestID += 1 }
        // Silent dismissal suppresses the announcement, not the operation's
        // state transition. Otherwise a taskless `writing` phase looks busy
        // forever when the results panel is reopened.
        staticBuildPhase = .cancelled
        staticBuildStatus = "Static build cancelled. The last valid output is unchanged."
        buildFindingRevealStatus = ""
        if !silent { announcementPoster.post(staticBuildStatus) }
    }

    /// SF-1206-004, SF-1209-004: `approvedDestination` is the item confirmed in
    /// the save panel; promotion replaces only that item (ADR-0007).
    func writeStaticBuild(to destination: URL, replacingExisting: Bool,
                          expectedCompilation: StaticBuildCompilation? = nil,
                          target: StaticExportTarget = .folder,
                          approvedDestination: StaticExportDestinationIdentity? = nil) {
        guard !isOpeningBuildFinding else {
            buildFindingRevealStatus = "Finish opening the repair location before exporting website files."
            return
        }
        guard prepareForWorkspaceAction(.preview) else { return }
        guard case .ready = staticBuildPhase,
              let compilation = staticBuildCompilation,
              expectedCompilation == nil || expectedCompilation == compilation,
              let plan = compilation.plan,
              compilation.documentID == authoringDocument.id,
              compilation.revision == authoringDocument.revision,
              compilation.profile == staticBuildProfile else {
            staticBuildPhase = .stale
            staticBuildStatus = "Run preflight for the current project revision before building."
            return
        }
        cancelStaticBuild(silent: true)
        guard staticBuildRequestID < UInt64.max else { return }
        staticBuildRequestID += 1
        let request = staticBuildRequestID
        staticBuildPhase = .writing
        buildFindingRevealStatus = ""
        staticBuildStatus = "Writing staged local output…"
        let started = ContinuousClock.now
        staticBuildTask = Task(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            defer { if staticBuildRequestID == request { staticBuildTask = nil } }
            do {
                try await staticBuildWorker.write(plan: plan, destination: destination,
                                                  expectedRevision: compilation.revision,
                                                  replacingExisting: replacingExisting,
                                                  approvedDestination: approvedDestination,
                                                  target: target)
                guard staticBuildRequestID == request else { return }
                lastStaticExportDiagnostic = StaticExportDiagnostic(target: target, documentID: compilation.documentID,
                                                   plan: plan, duration: started.duration(to: .now), failure: nil)
                buildFindingRevealStatus = ""
                guard authoringDocument.id == compilation.documentID,
                      authoringDocument.revision == compilation.revision,
                      staticBuildProfile == compilation.profile else {
                    staticBuildPhase = .stale
                    staticBuildStatus = "The selected snapshot was written, but the project or profile changed. Run preflight before exporting newer edits."
                    return
                }
                staticBuildPhase = .succeeded(destination)
                staticBuildStatus = target == .zipArchive
                    ? "Local zip archive created successfully. Nothing was published."
                    : "Local static output created successfully. Nothing was published."
            } catch let error as LocalStaticBuildWriteError {
                guard staticBuildRequestID == request else { return }
                lastStaticExportDiagnostic = StaticExportDiagnostic(target: target, documentID: compilation.documentID,
                                                   plan: plan, duration: started.duration(to: .now), failure: error)
                buildFindingRevealStatus = ""
                let message: String = switch error {
                case .unsafeDestination: target == .zipArchive
                    ? "Choose a new .zip name outside the project package. A zip archive never replaces a folder."
                    : "Choose a safe local folder outside the project package."
                case .destinationExists: "Choose a new folder or explicitly approve replacement."
                case .stale: "The project changed. Run preflight again."
                case .cancelled: "Static build cancelled. The last valid output is unchanged."
                case .insufficientSpace: "The destination does not have enough available space."
                case .permissionDenied: "SiteForge does not have permission to write that destination."
                case .writeFailed: "Static output could not be written safely. Choose another destination."
                case .archiveTooLarge: "The website is too large for one zip archive. Build it as a folder instead."
                case .destinationChanged(let retainedItemPath):
                    "Something else changed the destination while SiteForge was writing. The website is there now. The item that was there was not deleted: it is kept as \(retainedItemPath). Finder hides it; press Shift-Command-Period to show it."
                case .destinationTakenDuringReplace(let movedAsidePath):
                    // Review R21-F2 / R19-F1 (OD-153 amendment): no-exchange volumes only.
                    "Something else took the destination while SiteForge was writing, so the website was not exported. Nothing was deleted: the item that was there before is kept as \(movedAsidePath). Finder hides it; press Shift-Command-Period to show it."
                }
                staticBuildPhase = error == .cancelled ? .cancelled : .failed(String(describing: error))
                staticBuildStatus = message
            } catch {
                guard staticBuildRequestID == request else { return }
                lastStaticExportDiagnostic = StaticExportDiagnostic(target: target, documentID: compilation.documentID,
                                                   plan: plan, duration: started.duration(to: .now), failure: .writeFailed)
                buildFindingRevealStatus = ""
                staticBuildPhase = .failed("unexpected")
                staticBuildStatus = "Static output failed safely. The project and last valid output are unchanged."
            }
            announcementPoster.post(staticBuildStatus)
            staticBuildTask = nil
        }
    }

    func copyStaticBuildSummary() {
        guard let summary = staticBuildCompilation?.redactedSummary else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(summary, forType: .string)
        staticBuildStatus = "Copied a redacted build summary."
        announcementPoster.post(staticBuildStatus)
    }

    private var currentBuildFindingOrigin: StaticBuildFindingOrigin {
        .init(pageID: effectiveSelectedPageID, definitionID: editingComponentID, sceneID: viewportState.sceneID)
    }
    private func ownsFindingReceipt(_ receipt: StaticBuildFindingReceipt, source: StaticBuildFindingSource,
                                    allowRevealedPage: Bool = false) -> Bool {
        switch source {
        case .browserPreview:
            return isBrowserPreviewPresented && (allowRevealedPage
                ? browserPreview.ownsFindingAttempt(receipt) : browserPreview.ownsCurrentFindings(receipt))
        case .checkWebsite:
            return isBuildDiagnosticsPresented && staticBuildFindingReceipt == receipt
                && staticBuildCompilation?.documentID == receipt.documentID
                && staticBuildCompilation?.revision == receipt.revision
                && staticBuildCompilation?.profile == staticBuildProfile
                && staticBuildPhase != .preflighting && staticBuildPhase != .writing
                && staticBuildPhase != .cancelled && staticBuildPhase != .stale
        }
    }
    func buildFindingRevealAvailability(_ finding: StaticBuildFinding, receipt: StaticBuildFindingReceipt,
                                        source: StaticBuildFindingSource) -> StaticBuildFindingRevealAvailability {
        guard let id = finding.affectedNodeID else {
            // SF-1003-004 / SF-1007-004 (reviews R3, R5): a collection finding opens Collections.
            guard finding.affectedCollectionID != nil else { return .noTarget }
            guard ownsFindingReceipt(receipt, source: source), receipt.contains(finding, document: authoringDocument) else {
                return .unavailable(source == .browserPreview ? "Refresh Preview to check this current page and revision." : "Choose Check Website to check this current page and revision.")
            }
            return canEditCollections ? .action("Open Collections") : .unavailable(CollectionEditError.busy.localizedDescription)
        }
        guard !isRevealingBuildFinding, pendingFindingReveal == nil else { return .unavailable("") }
        guard !browserPreview.isExporting, staticBuildPhase != .writing else {
            return .unavailable("Wait for Export to finish, or cancel it before opening an editor.")
        }
        let origin = source == .browserPreview ? browserFindingOrigin : staticFindingOrigin
        guard ownsFindingReceipt(receipt, source: source), receipt.contains(finding, document: authoringDocument),
              origin == currentBuildFindingOrigin else {
            return .unavailable(source == .browserPreview ? "Refresh Preview to check this current page and revision." : "Choose Check Website to check this current page and revision.")
        }
        guard transformValidationContext.isLifecycleAvailable, layoutInspectorHasCurrentScene else {
            return .unavailable("Wait for the current canvas and resolve any document recovery prompt, then try again.")
        }
        let target: StaticBuildFindingTarget
        do {
            target = try .prepare(finding, receipt: receipt, document: authoringDocument,
                breakpoint: viewportPreset.responsiveBreakpoint)
        } catch let error as StaticBuildFindingTarget.Failure { return .unavailable(error.recovery) }
        catch { return .unavailable("Check this object again before opening its editor.") }
        guard let page = authoringDocument.pages.first(where: { $0.id == target.pageID }) else {
            return .unavailable("The original page is unavailable. Check the current document again.")
        }
        guard editingComponentID == nil || editingComponentID == page.id else {
            return .unavailable("Return from the original component to its page, then check the website again.")
        }
        guard isolationRootID == nil || (page.id == effectiveSelectedPageID && activeAuthoringPage?.nodes.contains { $0.id == id } == true) else {
            return .unavailable("Exit isolation before opening this object, then check the website again.")
        }
        return .action(target.destination.title)
    }

    @discardableResult
    func revealStaticBuildFinding(_ finding: StaticBuildFinding, receipt: StaticBuildFindingReceipt) -> Task<Void, Never>? {
        revealBuildFinding(finding, receipt: receipt, source: .checkWebsite)
    }
    @discardableResult
    func revealBrowserBuildFinding(_ finding: StaticBuildFinding, receipt: StaticBuildFindingReceipt) -> Task<Void, Never>? {
        revealBuildFinding(finding, receipt: receipt, source: .browserPreview)
    }
    private func revealBuildFinding(_ finding: StaticBuildFinding, receipt: StaticBuildFindingReceipt,
                                    source: StaticBuildFindingSource) -> Task<Void, Never>? {
        guard case .action = buildFindingRevealAvailability(finding, receipt: receipt, source: source) else {
            if case .unavailable(let reason) = buildFindingRevealAvailability(finding, receipt: receipt, source: source) {
                if !reason.isEmpty { buildFindingRevealStatus = reason; announcementPoster.post(reason) }
            }
            return nil
        }
        if finding.affectedNodeID == nil, let collectionID = finding.affectedCollectionID {
            // Collections is its own sheet: open it on the named collection,
            // then close the report.
            presentCollectionsEditor(revealing: (collectionID: collectionID, itemID: nil))
            guard isCollectionsEditorPresented else { return nil }
            switch source {
            case .browserPreview: isBrowserPreviewPresented = false
            case .checkWebsite: isBuildDiagnosticsPresented = false
            }
            buildFindingRevealStatus = "Opened Collections. Fix the collection at the address the finding named, then check the website again. No automatic repair was applied."
            announcementPoster.post(buildFindingRevealStatus)
            return nil
        }
        guard prepareForWorkspaceAction(.context, requiresCleanEditors: true),
              case .action = buildFindingRevealAvailability(finding, receipt: receipt, source: source),
              let target = try? StaticBuildFindingTarget.prepare(finding, receipt: receipt,
                document: authoringDocument, breakpoint: viewportPreset.responsiveBreakpoint),
              let page = authoringDocument.pages.first(where: { $0.id == target.pageID }) else {
            buildFindingRevealStatus = "Finish the current edit or press Escape to cancel its draft, then choose the repair action again. No navigation occurred."
            announcementPoster.post(buildFindingRevealStatus); return nil
        }
        let context = responsiveInspectorEditContext
        let document = authoringDocument
        let id = target.nodeID, destination = target.destination
        let requestID = UUID(); findingRevealID = requestID
        buildFindingEditorRequest = nil
        isRevealingBuildFinding = true
        buildFindingRevealStatus = "Checking the exact object before opening its editor…"
        let request = WorkspaceScenePreparationRequest(document: document, activePageID: page.id,
            activeContainerID: nil, isolationRootID: isolationRootID, viewport: viewportState,
            surfaceID: renderSurfaceID, breakpoint: viewportPreset.responsiveBreakpoint, viewportWidth: viewportLayoutWidth)
        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if findingRevealID == requestID {
                    findingRevealTask = nil; isRevealingBuildFinding = false
                    announcementPoster.post(buildFindingRevealStatus)
                }
            }
            do {
                let prepared = try await scenePreparationWorker.prepare(request)
                try Task.checkCancellation()
                guard findingRevealID == requestID, context == responsiveInspectorEditContext,
                      ownsFindingReceipt(receipt, source: source), receipt.contains(finding, document: authoringDocument),
                      let target = prepared.selectionScene?.targets.first(where: { $0.id == id }),
                      target.isAvailable, target.isVisible, !target.isLocked,
                      transformValidationContext.isLifecycleAvailable,
                      !browserPreview.isExporting, staticBuildPhase != .writing,
                      prepareForWorkspaceAction(.context, requiresCleanEditors: true),
                      context == responsiveInspectorEditContext else {
                    buildFindingRevealStatus = "The object or editing context is no longer available. Finish any draft and refresh the check. No page or selection changed."
                    return
                }
                // No suspension after this point: preparation/cancellation is
                // finished before the existing navigation event is applied.
                if page.role == .componentDefinition, editingComponentID == nil {
                    guard adoptComponentDefinition(page.id) else {
                        buildFindingRevealStatus = "The original component cannot be opened from this context. Return to its page and check again."
                        return
                    }
                    pendingSelectionAfterInsertion = nil
                } else if effectiveSelectedPageID != page.id { adoptSelectedPage(page.id) }
                navigatorTab = .layers; inspectorSectionQuery = ""
                switch destination {
                case .pageContents: inspectorTab = .content; revealInspectorSection(.type)
                case .layout: inspectorTab = .layout; revealInspectorSection(.positionSize)
                case .designBox: inspectorTab = .design; revealInspectorSection(.borderCorners)
                case .object: break
                }
                pendingFindingReveal = .init(receipt: receipt, finding: finding, source: source,
                    pageID: page.id, nodeID: id, sceneID: viewportState.sceneID,
                    openingSelection: selectionState.orderedIDs, destination: destination,
                    inspectorTab: inspectorTab, breakpoint: viewportPreset.responsiveBreakpoint, viewportWidth: viewportLayoutWidth)
                buildFindingRevealStatus = "Opening the exact object; waiting for the live canvas and Inspector."
                scheduleScenePreparation()
            } catch {
                guard findingRevealID == requestID else { return }
                buildFindingRevealStatus = error is CancellationError
                    ? "Opening cancelled. No page or selection changed."
                    : "The object could not be prepared safely. Refresh the check; the editor is unchanged."
            }
        }
        findingRevealTask = task
        return task
    }

    func cancelBuildFindingReveal(silent: Bool = false) {
        guard findingRevealTask != nil || pendingFindingReveal != nil else { return }
        findingRevealTask?.cancel(); findingRevealTask = nil; findingRevealID = UUID()
        pendingFindingReveal = nil; isRevealingBuildFinding = false
        if !silent { buildFindingRevealStatus = "Opening cancelled. No content changed." }
    }
    var isOpeningBuildFinding: Bool { isRevealingBuildFinding || pendingFindingReveal != nil }
    var isAdoptingBuildFinding: Bool { pendingFindingReveal != nil }
    var hasCurrentBuildFindingEditorRequest: Bool {
        guard let request = buildFindingEditorRequest else { return false }
        return request.documentID == authoringDocument.id && request.revision == authoringDocument.revision
            && request.pageID == effectiveSelectedPageID && request.sceneID == viewportState.sceneID
            && selectionState.primaryID == request.nodeID && inspectorTab == request.inspectorTab
    }
    var buildFindingInspectorAnchor: String? {
        guard hasCurrentBuildFindingEditorRequest, let request = buildFindingEditorRequest else { return nil }
        switch request.destination {
        case .pageContents: return "page-structure-content:" + request.documentID.description + request.nodeID.description
        case .layout: return "position:" + geometryInspectorSelectionKey
        case .designBox: return "inspector.design.boxStyle"
        case .object: return "inspector.selection.top"
        }
    }
    private func validatePendingBuildFindingReveal() {
        guard let pending = pendingFindingReveal else { return }
        guard pending.receipt.documentID == authoringDocument.id,
              pending.receipt.revision == authoringDocument.revision,
              ownsFindingReceipt(pending.receipt, source: pending.source, allowRevealedPage: true),
              pending.pageID == effectiveSelectedPageID, pending.sceneID == viewportState.sceneID,
              pending.inspectorTab == inspectorTab, pending.breakpoint == viewportPreset.responsiveBreakpoint,
              pending.viewportWidth == viewportLayoutWidth, transformValidationContext.isLifecycleAvailable,
              pending.openingSelection == selectionState.orderedIDs else {
            cancelBuildFindingReveal(); return
        }
    }
    private func completeBuildFindingReveal(from plan: CanvasRenderPlan) {
        guard let pending = pendingFindingReveal,
              plan.identity.documentID == pending.receipt.documentID,
              plan.identity.revision == pending.receipt.revision,
              plan.identity.sceneID == pending.sceneID, plan.identity.viewportGeneration == viewportState.generation,
              effectiveSelectedPageID == pending.pageID else { return }
        guard let target = selectionScene?.targets.first(where: { $0.id == pending.nodeID }),
              target.isAvailable, target.isVisible, !target.isLocked,
              prepareForWorkspaceAction(.context, requiresCleanEditors: true) else {
            cancelBuildFindingReveal(silent: true)
            buildFindingRevealStatus = "The current object or editor is unavailable. Finish any draft and review Layers before checking again. No automatic repair was applied."
            return
        }
        // Use the existing Layers route, not canvas traversal: an off-artboard
        // object may be editable without a fabricated canvas hit/AX target.
        adoptLayerSelection(pending.nodeID)
        guard selectionState.primaryID == pending.nodeID else {
            cancelBuildFindingReveal(silent: true)
            buildFindingRevealStatus = "The exact object could not be selected. Review its state in Layers and check again."
            return
        }
        pendingFindingReveal = nil
        buildFindingEditorRequest = .init(id: UUID(), documentID: pending.receipt.documentID,
            revision: pending.receipt.revision, pageID: pending.pageID, nodeID: pending.nodeID,
            sceneID: pending.sceneID, destination: pending.destination, inspectorTab: pending.inspectorTab)
        buildFindingRevealStatus = "Opened the affected object. Edit its existing properties, then return to Preview and choose Refresh, or run Check Website again. No automatic repair was applied."
        switch pending.source {
        case .browserPreview: isBrowserPreviewPresented = false
        case .checkWebsite: isBuildDiagnosticsPresented = false
        }
        announcementPoster.post(buildFindingRevealStatus)
    }
    private func failBuildFindingReveal(for request: WorkspaceScenePreparationRequest) {
        guard let pending = pendingFindingReveal, request.activePageID == pending.pageID,
              request.document.id == pending.receipt.documentID,
              request.document.revision == pending.receipt.revision else { return }
        cancelBuildFindingReveal(silent: true)
        buildFindingRevealStatus = "The canvas could not finish opening this object. Resolve its current error and check the website again; no automatic repair was applied."
        announcementPoster.post(buildFindingRevealStatus)
    }

    func followPreviewLink(_ link: CanvasPreviewLink) {
        _ = previewState.follow(link)
        announcementPoster.post(previewState.status)
    }

    func previewBack() {
        previewState.goBack()
        announcementPoster.post(previewState.status)
    }

    func previewForward() {
        previewState.goForward()
        announcementPoster.post(previewState.status)
    }

    private func preparePreviewRuntime() {
        previewPreparationTask?.cancel()
        let request = UUID(); previewPreparationID = request
        // OD-038 part 4c (ADR-0085): other pages follow the canvas language.
        let shownLocaleID = canvasShownLocaleID
        let document = canvasDisplayedDocument
        let initialPageID = effectiveSelectedPageID
        let definitionID = editingComponentID
        let ratio = viewportState.pixelRatio
        let breakpoint = viewportPreset.responsiveBreakpoint
        let previewWidth = viewportLayoutWidth
        let previewScene = viewportState.sceneID
        let previewGeneration = viewportState.generation
        let package = lifecycle.staticBuildResourceSnapshot()
        previewPreparationTask = Task(priority: .userInitiated) { @MainActor [weak self] in
            guard let self else { return }
            defer { if previewPreparationID == request { previewPreparationTask = nil } }
            do {
                let runtime = try await previewRuntimeCompiler.compile(
                    document: document,
                    package: package,
                    pixelRatio: ratio,
                    breakpoint: breakpoint,
                    viewportWidth: previewWidth
                )
                guard !Task.isCancelled, isPreviewPresented, previewPreparationID == request,
                      authoringDocument.id == document.id,
                      effectiveSelectedPageID == initialPageID, editingComponentID == definitionID,
                      viewportLayoutWidth == previewWidth,
                      viewportState.sceneID == previewScene, viewportState.generation == previewGeneration,
                      runtime.documentID == document.id,
                      runtime.revision == document.revision,
                      canvasShownLocaleID == shownLocaleID else { return }
                previewState.adopt(runtime, initialPageID: initialPageID)
            } catch {
                guard !Task.isCancelled, isPreviewPresented, previewPreparationID == request,
                      authoringDocument.id == document.id else { return }
                previewState.rejectRuntimePreparation()
            }
            announcementPoster.post(previewState.status)
        }
    }

    /// Runs local validation without creating a command. Values are accepted
    /// only for this call and are neither copied into shell state nor logged.
    @discardableResult
    func validateSelectedFormLocally(values: [NodeID: FormVisitorValue] = [:], cancelled: Bool = false) -> Bool {
        guard let form = selectedFormContainer, let pageID = effectiveSelectedPageID,
              let plan = canvasRenderPlan else {
            formValidationPreviewState.reject(.unavailableForm)
            announcementPoster.post(formValidationPreviewState.status)
            return false
        }
        let input = FormVisitorValueSnapshot(
            documentID: authoringDocument.id, pageID: pageID, formID: form.id,
            revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration, values: values
        )
        do {
            let result = try LocalFormValidationEngine().validate(input, in: authoringDocument,
                context: transformValidationContext, cancelled: cancelled)
            formValidationPreviewState.adopt(result, expectedDocumentID: authoringDocument.id,
                                              revision: authoringDocument.revision, formID: form.id)
            announcementPoster.post(formValidationPreviewState.status)
            return result.isValid
        } catch let error as FormValidationError {
            formValidationPreviewState.reject(error)
        } catch {
            formValidationPreviewState.reject(.stale)
        }
        announcementPoster.post(formValidationPreviewState.status)
        return false
    }

    var canValidateSelectedFormLocally: Bool {
        selectedFormContainer != nil && effectiveSelectedPageID != nil && canvasRenderPlan != nil
            && transformValidationContext.isLifecycleAvailable
    }

    var formValidationAccessibilitySummary: LocalFormValidationAccessibilitySummary {
        .init(state: formValidationPreviewState)
    }

    var canUndo: Bool { documentSession.canUndo }
    var canRedo: Bool { documentSession.canRedo }
    var nextUndoLabel: String? { documentSession.nextUndoLabel }
    var nextRedoLabel: String? { documentSession.nextRedoLabel }
    var nextUndoDescription: String? { documentSession.nextUndoDescription }
    var nextRedoDescription: String? { documentSession.nextRedoDescription }
    var undoDisabledReason: String? { documentSession.undoAvailability.disabledReason }
    var redoDisabledReason: String? { documentSession.redoAvailability.disabledReason }

    var imageAssets: [ImageAsset] {
        let query = assetSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        // SF-0807: "used" means exactly what Remove Unused keeps (pages,
        // favicon, social image, collection items and translations).
        let usedIDs: Set<AssetID> = assetUsageFilter == .all ? [] : ImageAssetDependencies.usedAssetIDs(in: authoringDocument)
        return authoringDocument.imageAssets.filter { asset in
            (!assetFavoritesOnly || asset.organization?.favorite == true)
                && assetUsageFilter.includes(usedIDs.contains(asset.id) ? 1 : 0)
                && (assetFolderFilter == nil || asset.organization?.folderPath == assetFolderFilter)
                && (assetTagFilter.map { tag in asset.organization?.tags.contains(tag) == true } ?? true)
                && (query.isEmpty || asset.displayName.localizedCaseInsensitiveContains(query)
                    || asset.originalFilename.localizedCaseInsensitiveContains(query)
                    || asset.organization?.folderPath?.localizedCaseInsensitiveContains(query) == true
                    || asset.organization?.tags.contains(where: { $0.localizedCaseInsensitiveContains(query) }) == true)
        }
    }

    var imageAssetFolders: [String] {
        Array(Set(authoringDocument.imageAssets.compactMap { $0.organization?.folderPath })).sorted()
    }

    /// A reuse sheet has its own search; hidden navigator rows must not force
    /// a duplicate import or silently change the navigator's local filters.
    func imageAssetsForReuse(search: String) -> [ImageAsset] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return authoringDocument.imageAssets.filter { asset in
            query.isEmpty || asset.displayName.localizedCaseInsensitiveContains(query)
                || asset.originalFilename.localizedCaseInsensitiveContains(query)
                || asset.organization?.folderPath?.localizedCaseInsensitiveContains(query) == true
                || asset.organization?.tags.contains(where: { $0.localizedCaseInsensitiveContains(query) }) == true
        }
    }

    func clearImageAssetFilters() {
        assetSearchText = ""; assetFavoritesOnly = false; assetUsageFilter = .all
        assetFolderFilter = nil; assetTagFilter = nil
    }

    var imageAssetTags: [String] {
        Array(Set(authoringDocument.imageAssets.flatMap { $0.organization?.tags ?? [] })).sorted()
    }

    func organizeImageAsset(_ assetID: AssetID, folder: String?, tags: [String], favorite: Bool,
                            expected: AssetOrganizationEditIdentity? = nil, cancelled: Bool = false) {
        guard selectedAssetID == assetID else {
            lastAssetAnnouncement = AssetOrganizationEditError.stale.message
            announcementPoster.post(lastAssetAnnouncement)
            return
        }
        let live = AssetOrganizationEditIdentity(documentID: authoringDocument.id,
            revision: authoringDocument.revision, assetID: assetID, sceneID: viewportState.sceneID)
        do {
            let command = try AssetOrganizationCommandRegistry().prepare(
                folder: folder, tags: tags, favorite: favorite, identity: expected ?? live,
                live: live, document: authoringDocument, cancelled: cancelled)
            _ = try documentSession.execute(command)
            lastAssetAnnouncement = "Updated asset organization"
        } catch let error as AssetOrganizationEditError {
            lastAssetAnnouncement = error.message
        } catch {
            lastAssetAnnouncement = "Asset organization could not be updated; select the asset and try again."
        }
        announcementPoster.post(lastAssetAnnouncement)
    }

    func assetOrganizationEditIdentity(_ assetID: AssetID) -> AssetOrganizationEditIdentity {
        .init(documentID: authoringDocument.id, revision: authoringDocument.revision,
              assetID: assetID, sceneID: viewportState.sceneID)
    }

    var imageFillSelection: [DocumentNode] {
        selectedCanonicalNodes.filter { [.frame, .section].contains($0.kind) }
    }

    func imageFillInspectorStatus() -> String {
        let applicable = imageFillSelection
        guard !applicable.isEmpty else { return "Select a Frame or Section for an image fill." }
        let skipped = selectedCanonicalNodes.count - applicable.count
        let suffix = skipped == 0 ? "" : " · \(skipped) incompatible skipped"
        let values = applicable.map(CanonicalImageFill.resolve)
        guard values.dropFirst().allSatisfy({ $0 == values[0] }) else { return "Mixed image fills\(suffix)" }
        guard let fill = values[0] else { return "No image fill · defaulted\(suffix)" }
        guard let asset = authoringDocument.imageAssets.first(where: { $0.id == fill.assetID }) else {
            return "Missing image asset · replace or remove\(suffix)"
        }
        let adopted = canvasRenderPlan?.authoredObjects.first { $0.id == applicable[0].id }
        let availability = adopted?.imageAssetID == asset.id && adopted?.imageData == nil
            ? " · resource unavailable" : ""
        return "\(asset.displayName) · \(asset.pixelWidth) × \(asset.pixelHeight) · \(fill.mode.rawValue.capitalized) · authored\(availability)\(suffix)"
    }

    func imageFillMode() -> ImageFitMode? {
        let values = imageFillSelection.compactMap(CanonicalImageFill.resolve)
        guard let first = values.first, values.count == imageFillSelection.count,
              values.allSatisfy({ $0.mode == first.mode }) else { return nil }
        return first.mode
    }

    @discardableResult
    func commitImageFillEdit(_ edit: ImageFillEdit) -> Bool {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            lastImageInspectorAnnouncement = ImageFillCommandError.stale.localizedDescription
            return false
        }
        let identity = ImageInspectorOperationIdentity(
            documentID: authoringDocument.id, pageID: pageID,
            revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration,
            selectedNodeIDs: selectionState.orderedIDs)
        do {
            let prepared = try ImageFillCommandRegistry().prepare(edit, identity: identity,
                in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.command)
            lastImageInspectorAnnouncement = "Image fill committed for \(prepared.applicableNodeIDs.count) object(s)"
                + (prepared.skippedNodeIDs.isEmpty ? "" : "; skipped \(prepared.skippedNodeIDs.count) incompatible")
            announcementPoster.post(lastImageInspectorAnnouncement)
            return true
        } catch {
            lastImageInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastImageInspectorAnnouncement)
            return false
        }
    }

    func imageAssetUsageCount(_ assetID: AssetID) -> Int {
        imageAssetReferences(assetID).count
    }
    func imageAssetUsageSummary(_ assetID: AssetID) -> String {
        let references = imageAssetReferences(assetID)
        return references.isEmpty ? "No canonical references" : ImageAssetReference.summary(references)
    }

    func imageAssetUseRequest(_ target: ImageAssetUseRequest.Target) -> ImageAssetUseRequest? {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id, plan.identity.revision == authoringDocument.revision,
              !selectionState.isEmpty, transformValidationContext.isLifecycleAvailable else { return nil }
        return .init(identity: .init(documentID: authoringDocument.id, pageID: pageID,
            revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration, selectedNodeIDs: selectionState.orderedIDs), target: target,
            definitionEditing: activeAuthoringPage?.role == .componentDefinition)
    }
    @discardableResult
    func chooseImageAssetForUse(_ assetID: AssetID, request: ImageAssetUseRequest) -> Bool {
        do {
            let command = try imageInspectorRegistry.prepareAssetUse(assetID, request: request,
                in: authoringDocument, context: transformValidationContext)
            if case .batch(let commands) = command, commands.isEmpty {
                lastImageInspectorAnnouncement = "This use already has that image; nothing changed."
            } else {
                _ = try documentSession.execute(command)
                lastImageInspectorAnnouncement = "Changed selected image use; other uses and authored geometry are unchanged."
            }
            componentAnnouncement = lastImageInspectorAnnouncement
            announcementPoster.post(lastImageInspectorAnnouncement)
            return true
        } catch {
            lastImageInspectorAnnouncement = "Image selection did not commit. Review the active selection and choose again."
            componentAnnouncement = lastImageInspectorAnnouncement
            announcementPoster.post(lastImageInspectorAnnouncement)
            return false
        }
    }
    func importImageForUse(_ request: ImageAssetUseRequest) {
        guard !isImportingImages else { return }
        // Capture is supplied before the panel, never after it has changed
        // focus or another document/selection has replaced the origin.
        let url = NativeImageOpenPanel.chooseImageForUse()
        importImageURLForUse(url, request: request)
    }
    func importImageURLForUse(_ url: URL?, request: ImageAssetUseRequest) {
        guard !isImportingImages else { return }
        guard let url else {
            lastImageInspectorAnnouncement = "Image import cancelled; selected use and library are unchanged."
            announcementPoster.post(lastImageInspectorAnnouncement); return
        }
        isImportingImages = true
        lastImageInspectorAnnouncement = "Importing image for selected use…"
        Task { [weak self] in
            guard let self else { return }
            defer { isImportingImages = false }
            do {
                let imported = try await imageImportWorker.prepare(url: url)
                let prepared = try imageInspectorRegistry.prepareImportedAssetUse(imported, request: request,
                    in: authoringDocument, context: transformValidationContext)
                if case .batch(let commands) = prepared.command, commands.isEmpty {
                    lastImageInspectorAnnouncement = "This image is already used here; no new asset or history entry."
                } else if prepared.installsResource {
                    _ = try lifecycle.installingProjectResource(imported.descriptor, data: imported.data) {
                        try documentSession.execute(prepared.command)
                    }
                    lastImageInspectorAnnouncement = "Imported image and changed only selected uses in one undoable edit."
                } else {
                    _ = try documentSession.execute(prepared.command)
                    lastImageInspectorAnnouncement = "Reused existing image for selected uses; other references are unchanged."
                }
                selectedAssetID = prepared.assetID
                refreshImageThumbnails(for: authoringDocument)
            } catch let error as ImageImportError { lastImageInspectorAnnouncement = error.localizedDescription }
            catch { lastImageInspectorAnnouncement = "Image import did not commit because the document or selection changed. Choose again; no resource was installed." }
            componentAnnouncement = lastImageInspectorAnnouncement
            announcementPoster.post(lastImageInspectorAnnouncement)
        }
    }

    func imageAssetData(_ assetID: AssetID) -> Data? {
        guard let asset = authoringDocument.imageAssets.first(where: { $0.id == assetID }) else { return nil }
        return try? lifecycle.projectResourceData(for: asset.resourceID)
    }

    func imageAssetThumbnail(_ assetID: AssetID) -> Data? {
        imageThumbnailData[assetID]
    }

    private func refreshImageThumbnails(for document: CanonicalDocument) {
        if thumbnailDocumentID != document.id {
            thumbnailTasks.values.forEach { $0.cancel() }
            thumbnailTasks.removeAll(); thumbnailRequestIDs.removeAll(); thumbnailResourceIDs.removeAll()
            imageThumbnailData.removeAll(); thumbnailDocumentID = document.id
        }
        let resources = Dictionary(uniqueKeysWithValues: document.imageAssets.map { ($0.id, $0.resourceID) })
        for (id, resourceID) in thumbnailResourceIDs where resources[id] != resourceID {
            thumbnailTasks[id]?.cancel(); thumbnailTasks[id] = nil
            thumbnailRequestIDs[id] = nil; thumbnailResourceIDs[id] = nil; imageThumbnailData[id] = nil
        }
        let liveIDs = Set(document.imageAssets.map(\.id))
        imageThumbnailData = imageThumbnailData.filter { liveIDs.contains($0.key) }
        for (id, task) in thumbnailTasks where !liveIDs.contains(id) {
            task.cancel()
            thumbnailTasks[id] = nil
            thumbnailRequestIDs[id] = nil
        }
        for asset in document.imageAssets where imageThumbnailData[asset.id] == nil && thumbnailTasks[asset.id] == nil {
            thumbnailResourceIDs[asset.id] = asset.resourceID
            guard let bytes = try? lifecycle.projectResourceData(for: asset.resourceID) else { continue }
            let expectedResourceID = asset.resourceID
            let requestID = UUID()
            thumbnailRequestIDs[asset.id] = requestID
            thumbnailTasks[asset.id] = Task { [weak self] in
                guard let self else { return }
                defer {
                    // An old cancelled request must not erase a replacement
                    // request, including an Undo/Redo resource-ID ABA cycle.
                    if thumbnailRequestIDs[asset.id] == requestID {
                        thumbnailTasks[asset.id] = nil; thumbnailRequestIDs[asset.id] = nil
                    }
                }
                guard let thumbnail = try? await imageThumbnailWorker.thumbnailPNG(from: bytes),
                      !Task.isCancelled,
                      thumbnailDocumentID == document.id, authoringDocument.id == document.id,
                      thumbnailRequestIDs[asset.id] == requestID,
                      authoringDocument.imageAssets.contains(where: {
                          $0.id == asset.id && $0.resourceID == expectedResourceID
                      }) else { return }
                imageThumbnailData[asset.id] = thumbnail
            }
        }
    }

    func insertSelectedImage() {
        guard selectedAssetID != nil else {
            lastAssetAnnouncement = "Select an imported image first"
            announcementPoster.post(lastAssetAnnouncement)
            return
        }
        performDefaultInsertion(.image, provenance: .accessibility)
    }

    func revealImageUsage(_ assetID: AssetID) {
        guard prepareForWorkspaceAction(.context) else { return }
        let references = imageAssetReferences(assetID)
        guard let reference = references.first else {
            lastAssetAnnouncement = "This image asset has no references"; announcementPoster.post(lastAssetAnnouncement); return
        }
        // The favicon and the social image are set in Website Settings.
        if reference.kind == .favicon || reference.kind == .socialImage {
            presentWebsiteSettings()
            return
        }
        // OD-035: a collection item's image is edited in Collections.
        if reference.kind == .collectionItem { revealCollectionItemImageUse(reference); return }
        guard let pageID = reference.pageID, let nodeID = reference.nodeID,
              let page = authoringDocument.pages.first(where: { $0.id == pageID }),
              page.nodes.contains(where: { $0.id == nodeID }) else { return }
        if let editingComponentID, editingComponentID != pageID {
            lastAssetAnnouncement = "Return to the page before opening another asset reference. No selection changed."
            announcementPoster.post(lastAssetAnnouncement); return
        }
        if page.role == .componentDefinition && editingComponentID == nil { editComponentDefinition(pageID) }
        else if effectiveSelectedPageID != pageID { selectPage(pageID) }
        navigatorTab = .layers
        performSelectionCommand(.clear, provenance: .layersNavigator)
        pendingSelectionAfterInsertion = nil
        pendingAssetUsageReveal = (authoringDocument.id, pageID, nodeID)
        scheduleScenePreparation()
        lastAssetAnnouncement = "Opened \(reference.kind.rawValue) reference in Layers. Hidden or locked content is not made visible."
        announcementPoster.post(lastAssetAnnouncement)
    }

    func replaceImageAsset(_ assetID: AssetID) {
        guard prepareForWorkspaceAction(.context) else { return }
        guard !isImportingImages, transformValidationContext.isLifecycleAvailable,
              let original = authoringDocument.imageAssets.first(where: { $0.id == assetID }) else { return }
        if authoringDocument.pages.flatMap(\.nodes).contains(where: {
            CanonicalImageStyle.resolve($0)?.assetID == assetID && (try? CanonicalQRCode.resolve($0)) != nil
        }) {
            lastAssetAnnouncement = "This asset is a generated QR code. Select its Image and use Regenerate QR, or Convert to Image before replacing its bytes."
            announcementPoster.post(lastAssetAnnouncement); return
        }
        let expectedDocumentID = authoringDocument.id
        let expectedRevision = authoringDocument.revision
        let references = imageAssetReferences(assetID)
        let alert = NSAlert()
        alert.messageText = "Replace Asset Everywhere?"
        alert.informativeText = "This changes the shared asset, not just the selected Image. \(references.count) canonical references may change: \(ImageAssetReference.summary(references)). Existing fit, alt text, geometry and organization stay intact. One Undo restores the old resource; original bytes are retained."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Review Uses")
        alert.addButton(withTitle: "Choose Global Replacement…")
        let response = alert.runModal()
        if response == .alertSecondButtonReturn { revealImageUsage(assetID); return }
        guard response == .alertThirdButtonReturn else {
            lastAssetAnnouncement = "Global replacement cancelled; nothing changed"
            announcementPoster.post(lastAssetAnnouncement); return
        }
        guard let url = NativeImageOpenPanel.chooseReplacement() else {
            lastAssetAnnouncement = "Image replacement cancelled; the project is unchanged"
            announcementPoster.post(lastAssetAnnouncement)
            return
        }
        isImportingImages = true
        Task { [weak self] in
            guard let self else { return }
            defer { isImportingImages = false; announcementPoster.post(lastAssetAnnouncement) }
            do {
                let prepared = try await imageImportWorker.prepare(url: url)
                guard authoringDocument.id == expectedDocumentID,
                      authoringDocument.revision == expectedRevision,
                      transformValidationContext.isLifecycleAvailable,
                      var existing = authoringDocument.imageAssets.first(where: { $0.id == assetID }) else {
                    lastAssetAnnouncement = "Replacement ignored because the document changed"
                    return
                }
                guard existing == original else { lastAssetAnnouncement = "The shared asset changed; review replacement again"; return }
                if existing.contentHash == prepared.asset.contentHash {
                    lastAssetAnnouncement = "This asset already contains those original bytes; nothing changed"
                    return
                }
                if authoringDocument.imageAssets.contains(where: {
                    $0.id != assetID && $0.contentHash == prepared.asset.contentHash
                }) {
                    lastAssetAnnouncement = "That image is already imported as another asset"
                    return
                }
                existing.resourceID = prepared.asset.resourceID
                existing.originalFilename = prepared.asset.originalFilename
                existing.format = prepared.asset.format
                existing.pixelWidth = prepared.asset.pixelWidth
                existing.pixelHeight = prepared.asset.pixelHeight
                existing.byteCount = prepared.asset.byteCount
                existing.contentHash = prepared.asset.contentHash
                _ = try lifecycle.installingProjectResource(prepared.descriptor, data: prepared.data) {
                    try documentSession.execute(.updateImageAsset(.init(asset: existing)))
                }
                imageThumbnailData[assetID] = nil
                refreshImageThumbnails(for: authoringDocument)
                lastAssetAnnouncement = "Replaced image asset and updated \(imageAssetUsageCount(assetID)) use\(imageAssetUsageCount(assetID) == 1 ? "" : "s")"
            } catch let error as ImageImportError {
                lastAssetAnnouncement = error.localizedDescription
            } catch {
                lastAssetAnnouncement = "The image could not be replaced"
            }
        }
    }

    // MARK: SF-0805 project fonts (OD-045, ADR-0051)

    /// SF-0804-008 / SF-0805-008: bounded, content-free media diagnostics.
    private(set) var mediaAssetDiagnostics = BoundedDiagnosticBuffer<MediaAssetDiagnosticRecord>()
    var mediaAssetDiagnosticRecords: [MediaAssetDiagnosticRecord] { mediaAssetDiagnostics.snapshot() }

    private func recordMediaAsset(_ record: MediaAssetDiagnosticRecord) {
        mediaAssetDiagnostics.append(record)
    }

    /// SF-0804-006 / SF-0805-006: the Site menu, Assets buttons and row
    /// menus all open these through the same state.
    @Published var isProjectFontsPresented = false
    @Published var svgRecolorAssetID: AssetID?

    var canManageProjectFonts: Bool { transformValidationContext.isLifecycleAvailable && !isImportingFonts }

    func presentProjectFonts() {
        guard canManageProjectFonts, prepareForWorkspaceAction(.context) else { return }
        isProjectFontsPresented = true
    }

    /// SF-0803-006: File ▸ Video & Audio… and the Assets button open the same
    /// sheet. It stays reachable during an import so its progress is visible.
    @Published var isProjectMediaPresented = false

    var canManageProjectMedia: Bool { transformValidationContext.isLifecycleAvailable }

    func presentProjectMedia() {
        guard canManageProjectMedia, prepareForWorkspaceAction(.context) else { return }
        isProjectMediaPresented = true
    }

    /// The selected asset when no identity is given.
    func canRecolorSVG(_ assetID: AssetID? = nil) -> Bool {
        guard let id = assetID ?? selectedAssetID, transformValidationContext.isLifecycleAvailable, !isImportingImages else { return false }
        return authoringDocument.imageAssets.contains { $0.id == id && $0.format == .svg }
    }

    func presentSVGRecolor(_ assetID: AssetID? = nil) {
        guard let id = assetID ?? selectedAssetID, canRecolorSVG(id), prepareForWorkspaceAction(.context) else {
            lastAssetAnnouncement = "Select an SVG asset to recolor"
            announcementPoster.post(lastAssetAnnouncement)
            return
        }
        svgRecolorAssetID = id
    }

    /// SF-0805-003/007: this window's canvas faces. Updates run one after
    /// another, in document order, off the main actor.
    private let fontCanvasSession = ProjectFontCanvasSession()
    private var fontCanvasTask: Task<Void, Never>?
    /// The content hashes last handed to `fontCanvasSession`.
    private var canvasFontHashes = Set<String>()

    /// SF-0805-003: project faces are registered for this process so the
    /// canvas resolves them like installed fonts, and released when they
    /// leave the document so their text shows the fallback fonts. Bytes are
    /// read, verified and registered off the main actor; the scene is
    /// prepared again whenever the registered faces change. A face Core Text
    /// refuses shows the system font and is not retried for the same bytes.
    private func registerProjectFontsForCanvas(_ document: CanonicalDocument) {
        let fonts = document.fontAssets
        let hashes = Set(fonts.map(\.contentHash))
        guard hashes != canvasFontHashes else { return }
        canvasFontHashes = hashes
        let session = fontCanvasSession, package = lifecycle.staticBuildResourceSnapshot(), previous = fontCanvasTask
        fontCanvasTask = Task { [weak self] in
            await previous?.value
            guard await session.update(fonts: fonts, package: package) else { return }
            self?.scheduleScenePreparation()
        }
    }

    var fontAssets: [FontAsset] { documentSession.document.fontAssets }

    func fontUsageCount(_ family: String) -> Int {
        ProjectFontResolver.usageCount(family: family, in: documentSession.document)
    }

    func importFonts() {
        guard prepareForWorkspaceAction(.context) else { return }
        guard let urls = NativeFontOpenPanel.chooseFonts(), !urls.isEmpty else {
            lastFontAnnouncement = "Font import cancelled; the project is unchanged"
            announcementPoster.post(lastFontAnnouncement)
            return
        }
        importFontURLs(urls)
    }

    /// SF-0805-002/004/005: each new face is installed with its original bytes
    /// and added in one undoable edit. Duplicate files and faces are refused.
    func importFontURLs(_ urls: [URL]) {
        guard !urls.isEmpty, !isImportingFonts else { return }
        let expectedDocumentID = documentSession.document.id
        isImportingFonts = true
        lastFontAnnouncement = "Importing \(urls.count) font\(urls.count == 1 ? "" : "s")…"
        Task { [weak self] in
            guard let self else { return }
            defer { isImportingFonts = false; announcementPoster.post(lastFontAnnouncement) }
            var imported = 0, restricted = 0
            var lastFailure: FontImportError?
            for url in urls {
                let started = DispatchTime.now().uptimeNanoseconds
                var recordedID: AssetID?
                var failure: FontImportError?
                defer {
                    recordMediaAsset(.init(operation: .fontImport, assetID: recordedID, startedAt: started,
                                           failureCategory: failure?.diagnosticCategory))
                }
                do {
                    let prepared = try await fontImportWorker.prepare(url: url)
                    recordedID = prepared.font.id
                    let document = documentSession.document
                    guard document.id == expectedDocumentID, transformValidationContext.isLifecycleAvailable else {
                        failure = .cancelled
                        lastFontAnnouncement = "Font import stopped because the document changed or is busy; completed imports remain."
                        return
                    }
                    if document.fontAssets.contains(where: { $0.contentHash == prepared.font.contentHash }) {
                        failure = .duplicateFile; lastFailure = .duplicateFile; continue
                    }
                    if document.fontAssets.contains(where: { $0.faceKey == prepared.font.faceKey }) {
                        failure = .duplicateFace; lastFailure = .duplicateFace; continue
                    }
                    let command = try FontAssetEditing.prepare(document.fontAssets + [prepared.font], document: document)
                    _ = try lifecycle.installingProjectResource(prepared.descriptor, data: prepared.data) {
                        try documentSession.execute(command)
                    }
                    imported += 1
                    if prepared.font.rights == .editorOnly { restricted += 1 }
                } catch is CancellationError {
                    failure = .cancelled; lastFailure = .cancelled
                } catch let error as FontImportError {
                    failure = error; lastFailure = error
                } catch {
                    failure = .ioFailure; lastFailure = .ioFailure
                }
            }
            if imported == 0, let lastFailure {
                lastFontAnnouncement = lastFailure.errorDescription ?? "The font could not be imported."
                return
            }
            var parts = ["Imported \(imported) font face\(imported == 1 ? "" : "s"); confirm web embedding rights before export"]
            if restricted > 0 { parts.append("\(restricted) declare restricted embedding and are marked editing only") }
            if let lastFailure { parts.append("last failure: " + (lastFailure.errorDescription ?? "")) }
            lastFontAnnouncement = parts.joined(separator: "; ")
        }
    }

    /// SF-0805-002/005: one undoable edit. A fallback change applies to every
    /// face of the family, so faces never disagree silently.
    @discardableResult
    func updateFontAsset(_ font: FontAsset) -> Bool {
        let document = documentSession.document
        guard transformValidationContext.isLifecycleAvailable, !isImportingFonts,
              let index = document.fontAssets.firstIndex(where: { $0.id == font.id }) else {
            lastFontAnnouncement = "The font can't be changed right now; the project is unchanged"
            announcementPoster.post(lastFontAnnouncement)
            return false
        }
        var fonts = document.fontAssets
        let previous = fonts[index]
        fonts[index] = font
        if font.fallback != previous.fallback {
            for other in fonts.indices where fonts[other].family.caseInsensitiveCompare(font.family) == .orderedSame {
                fonts[other].fallback = font.fallback
            }
        }
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            _ = try documentSession.execute(try FontAssetEditing.prepare(fonts, document: document))
            recordMediaAsset(.init(operation: .fontUpdate, assetID: font.id, startedAt: started, failureCategory: nil))
            lastFontAnnouncement = "Updated font \(font.family) \(font.weight) \(font.style.rawValue)"
                + (font.family != previous.family ? "; text that used the old family name keeps it" : "")
            announcementPoster.post(lastFontAnnouncement)
            return true
        } catch {
            recordMediaAsset(.init(operation: .fontUpdate, assetID: font.id, startedAt: started, failureCategory: "invalid-input"))
            lastFontAnnouncement = "The font change was not applied: \(error.localizedDescription)"
            announcementPoster.post(lastFontAnnouncement)
            return false
        }
    }

    /// The file stays in the project so Undo restores the face exactly; text
    /// keeps its family name and uses the fallback fonts.
    @discardableResult
    func removeFontAsset(_ id: AssetID) -> Bool {
        let document = documentSession.document
        guard transformValidationContext.isLifecycleAvailable, !isImportingFonts,
              let font = document.fontAssets.first(where: { $0.id == id }) else { return false }
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            _ = try documentSession.execute(try FontAssetEditing.prepare(document.fontAssets.filter { $0.id != id }, document: document))
            recordMediaAsset(.init(operation: .fontRemove, assetID: id, startedAt: started, failureCategory: nil))
            let uses = fontUsageCount(font.family)
            lastFontAnnouncement = "Removed font face \(font.family) \(font.weight) \(font.style.rawValue)"
                + (uses > 0 ? "; \(uses) text use\(uses == 1 ? "" : "s") keep the family name" : "")
            announcementPoster.post(lastFontAnnouncement)
            return true
        } catch {
            recordMediaAsset(.init(operation: .fontRemove, assetID: id, startedAt: started, failureCategory: "invalid-input"))
            lastFontAnnouncement = "The font was not removed: \(error.localizedDescription)"
            announcementPoster.post(lastFontAnnouncement)
            return false
        }
    }

    // MARK: SF-0803 video and audio (OD-045, ADR-0100)

    var mediaAssets: [MediaAsset] { documentSession.document.mediaAssets }

    func mediaUsageCount(_ id: AssetID) -> Int {
        MediaAssetEditing.usageCount(id, in: documentSession.document)
    }

    /// SF-0803-004: whether the file's bytes are in the open project. Looks up
    /// the content-addressed member only; it never reads or hashes the bytes.
    func mediaResourceIsAvailable(_ media: MediaAsset) -> Bool {
        let path = ProjectResourceIndex.blobMemberPath(for: media.contentHash)
        return lifecycle.staticBuildResourceSnapshot().optionalMembers.contains { $0.path == path }
    }

    func importMedia() {
        guard prepareForWorkspaceAction(.context) else { return }
        guard let urls = NativeMediaOpenPanel.chooseMedia(), !urls.isEmpty else {
            lastMediaAnnouncement = "Video and audio import cancelled; the project is unchanged"
            announcementPoster.post(lastMediaAnnouncement)
            return
        }
        importMediaURLs(urls)
    }

    /// SF-0803-002/004/005: each file is installed with its original bytes and
    /// added in one undoable edit. Duplicate files are refused.
    func importMediaURLs(_ urls: [URL]) {
        guard !urls.isEmpty, !isImportingMedia else { return }
        let expectedDocumentID = documentSession.document.id
        isImportingMedia = true
        lastMediaAnnouncement = "Importing \(urls.count) file\(urls.count == 1 ? "" : "s")…"
        Task { [weak self] in
            guard let self else { return }
            defer { isImportingMedia = false; announcementPoster.post(lastMediaAnnouncement) }
            var imported = 0
            var lastFailure: MediaImportError?
            for url in urls {
                // SF-0803-008: one content-free record per file, like font imports.
                let started = DispatchTime.now().uptimeNanoseconds
                var recordedID: AssetID?
                var failure: MediaImportError?
                defer {
                    recordMediaAsset(.init(operation: .mediaImport, assetID: recordedID, startedAt: started,
                                           failureCategory: failure?.diagnosticCategory))
                }
                do {
                    let prepared = try await mediaImportWorker.prepare(url: url)
                    recordedID = prepared.media.id
                    let document = documentSession.document
                    guard document.id == expectedDocumentID, transformValidationContext.isLifecycleAvailable else {
                        failure = .cancelled
                        lastMediaAnnouncement = "Import stopped because the document changed or is busy; completed imports remain."
                        return
                    }
                    if document.mediaAssets.contains(where: { $0.contentHash == prepared.media.contentHash }) {
                        failure = .duplicateFile; lastFailure = .duplicateFile; continue
                    }
                    let command = try MediaAssetEditing.prepare(document.mediaAssets + [prepared.media], document: document)
                    _ = try lifecycle.installingProjectResource(prepared.descriptor, data: prepared.data) {
                        try documentSession.execute(command)
                    }
                    imported += 1
                } catch is CancellationError {
                    failure = .cancelled; lastFailure = .cancelled
                } catch let error as MediaImportError {
                    failure = error; lastFailure = error
                } catch {
                    failure = .ioFailure; lastFailure = .ioFailure
                }
            }
            if imported == 0, let lastFailure {
                lastMediaAnnouncement = lastFailure.errorDescription ?? "The file could not be imported."
                return
            }
            var parts = ["Imported \(imported) file\(imported == 1 ? "" : "s"); choose one for an Image in the Inspector"]
            if let lastFailure { parts.append("last failure: " + (lastFailure.errorDescription ?? "")) }
            lastMediaAnnouncement = parts.joined(separator: "; ")
        }
    }

    func replaceMediaFile(_ id: AssetID) {
        guard prepareForWorkspaceAction(.context) else { return }
        guard let url = NativeMediaOpenPanel.chooseMedia(allowsMultiple: false)?.first else {
            lastMediaAnnouncement = "Replace cancelled; the project is unchanged"
            announcementPoster.post(lastMediaAnnouncement)
            return
        }
        replaceMediaURL(url, for: id)
    }

    /// SF-0803-004: recovery for a missing or wrong file. The entry keeps its
    /// identity, name and captions language, so every Image that plays it
    /// keeps working; one undoable edit. Re-importing the same file restores
    /// missing bytes.
    func replaceMediaURL(_ url: URL, for id: AssetID) {
        guard !isImportingMedia else { return }
        let expectedDocumentID = documentSession.document.id
        isImportingMedia = true
        lastMediaAnnouncement = "Replacing the file…"
        Task { [weak self] in
            guard let self else { return }
            let started = DispatchTime.now().uptimeNanoseconds
            var failure: String? = MediaImportError.cancelled.diagnosticCategory
            defer {
                recordMediaAsset(.init(operation: .mediaReplace, assetID: id, startedAt: started, failureCategory: failure))
                isImportingMedia = false; announcementPoster.post(lastMediaAnnouncement)
            }
            do {
                let prepared = try await mediaImportWorker.prepare(url: url)
                let document = documentSession.document
                guard document.id == expectedDocumentID, transformValidationContext.isLifecycleAvailable,
                      let index = document.mediaAssets.firstIndex(where: { $0.id == id }) else {
                    lastMediaAnnouncement = "The file was not replaced because the document changed or is busy."
                    return
                }
                let existing = document.mediaAssets[index]
                guard prepared.media.kind == existing.kind else { throw MediaImportError.wrongKind }
                guard !document.mediaAssets.contains(where: { $0.id != id && $0.contentHash == prepared.media.contentHash }) else {
                    throw MediaImportError.duplicateFile
                }
                var media = document.mediaAssets
                media[index] = MediaAsset(id: existing.id, resourceID: prepared.media.resourceID, displayName: existing.displayName,
                                          originalFilename: prepared.media.originalFilename, format: prepared.media.format,
                                          byteCount: prepared.media.byteCount, contentHash: prepared.media.contentHash,
                                          language: existing.language)
                let command = try MediaAssetEditing.prepare(media, document: document)
                _ = try lifecycle.installingProjectResource(prepared.descriptor, data: prepared.data) {
                    try documentSession.execute(command)
                }
                failure = nil
                let uses = mediaUsageCount(id)
                lastMediaAnnouncement = "Replaced the file; \(uses) Image use\(uses == 1 ? "" : "s") keep\(uses == 1 ? "s" : "") playing it"
            } catch is CancellationError {
                lastMediaAnnouncement = MediaImportError.cancelled.errorDescription ?? "Cancelled."
            } catch let error as MediaImportError {
                failure = error.diagnosticCategory
                lastMediaAnnouncement = error.errorDescription ?? "The file could not be replaced."
            } catch {
                failure = "invalid-input"
                lastMediaAnnouncement = "The file was not replaced: \(error.localizedDescription)"
            }
        }
    }

    /// SF-0803-002/005: rename or set the captions language; one undoable edit.
    @discardableResult
    func updateMediaAsset(_ media: MediaAsset) -> Bool {
        let document = documentSession.document
        guard transformValidationContext.isLifecycleAvailable, !isImportingMedia,
              let index = document.mediaAssets.firstIndex(where: { $0.id == media.id }) else {
            lastMediaAnnouncement = "The file can't be changed right now; the project is unchanged"
            announcementPoster.post(lastMediaAnnouncement)
            return false
        }
        var all = document.mediaAssets
        all[index] = media
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            _ = try documentSession.execute(try MediaAssetEditing.prepare(all, document: document))
            recordMediaAsset(.init(operation: .mediaUpdate, assetID: media.id, startedAt: started, failureCategory: nil))
            lastMediaAnnouncement = "Updated \(media.kind.title.lowercased()) file \(media.displayName)"
            announcementPoster.post(lastMediaAnnouncement)
            return true
        } catch {
            recordMediaAsset(.init(operation: .mediaUpdate, assetID: media.id, startedAt: started, failureCategory: "invalid-input"))
            lastMediaAnnouncement = "The change was not applied: \(error.localizedDescription)"
            announcementPoster.post(lastMediaAnnouncement)
            return false
        }
    }

    /// The bytes stay in the project so Undo restores the entry exactly. A
    /// file that an Image still plays is not removed.
    @discardableResult
    func removeMediaAsset(_ id: AssetID) -> Bool {
        let document = documentSession.document
        guard transformValidationContext.isLifecycleAvailable, !isImportingMedia,
              let media = document.mediaAssets.first(where: { $0.id == id }) else { return false }
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            _ = try documentSession.execute(try MediaAssetEditing.prepare(document.mediaAssets.filter { $0.id != id }, document: document))
            recordMediaAsset(.init(operation: .mediaRemove, assetID: id, startedAt: started, failureCategory: nil))
            lastMediaAnnouncement = "Removed \(media.kind.title.lowercased()) file \(media.displayName)"
            announcementPoster.post(lastMediaAnnouncement)
            return true
        } catch {
            recordMediaAsset(.init(operation: .mediaRemove, assetID: id, startedAt: started, failureCategory: "invalid-input"))
            lastMediaAnnouncement = "The file was not removed: \(error.localizedDescription)"
            announcementPoster.post(lastMediaAnnouncement)
            return false
        }
    }

    /// SF-0803-002/005: one grouped undoable edit on the single selected
    /// Image. `nil` turns media mode off; the Image and its poster stay.
    @discardableResult
    func setMediaPlayback(_ playback: CanonicalMediaPlayback?, nodeID: NodeID) -> Bool {
        guard prepareForWorkspaceAction(.context), transformValidationContext.isLifecycleAvailable,
              let pageID = effectiveSelectedPageID,
              selectedCanonicalNodes.count == 1, selectedCanonicalNodes[0].id == nodeID,
              !selectedCanonicalNodes[0].selectionBooleanProperty("locked") else {
            lastMediaAnnouncement = "Select one unlocked Image to change its video or audio; the project is unchanged"
            announcementPoster.post(lastMediaAnnouncement)
            return false
        }
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            let command = try MediaPlaybackEditing.prepare(playback, nodeID: nodeID, pageID: pageID,
                                                           document: documentSession.document)
            _ = try documentSession.execute(command)
            recordMediaAsset(.init(operation: .mediaPlayback, assetID: playback?.assetID, startedAt: started, failureCategory: nil))
            lastMediaAnnouncement = playback == nil ? "Video or audio turned off; the Image stays" : "Updated the Image's video or audio"
            announcementPoster.post(lastMediaAnnouncement)
            return true
        } catch {
            recordMediaAsset(.init(operation: .mediaPlayback, assetID: playback?.assetID, startedAt: started,
                                   failureCategory: "invalid-input"))
            lastMediaAnnouncement = "The change was not applied: \(error.localizedDescription)"
            announcementPoster.post(lastMediaAnnouncement)
            return false
        }
    }

    /// SF-0804-001/003: derived facts for an SVG asset (never stored). Reads
    /// the stored sanitized bytes; nil for raster or missing resources.
    func svgAssetReport(_ assetID: AssetID) -> SVGSanitizationReport? {
        guard let asset = authoringDocument.imageAssets.first(where: { $0.id == assetID }), asset.format == .svg,
              let bytes = try? lifecycle.projectResourceData(for: asset.resourceID) else { return nil }
        return try? SVGAssetSanitizer.sanitize(bytes).report
    }

    /// SF-0804-002: preview bytes only. Nothing is installed or committed.
    func svgRecolorPreview(_ assetID: AssetID, hex: String) -> Data? {
        guard let asset = authoringDocument.imageAssets.first(where: { $0.id == assetID }), asset.format == .svg,
              let bytes = try? lifecycle.projectResourceData(for: asset.resourceID) else { return nil }
        return try? SVGAssetSanitizer.recolor(bytes, to: hex).data
    }

    /// SF-0804-002/005: recolors a compatible SVG icon everywhere it is used.
    /// The recolored bytes become a new sanitized resource for the same asset
    /// identity in one undoable edit; Undo restores the previous resource,
    /// whose bytes stay in the project.
    @discardableResult
    func recolorSVGAsset(_ assetID: AssetID, hex: String) -> Bool {
        guard prepareForWorkspaceAction(.context) else { return false }
        var committed = false
        var failure: String? = "unavailable"
        let started = DispatchTime.now().uptimeNanoseconds
        defer {
            recordMediaAsset(.init(operation: .svgRecolor, assetID: assetID, startedAt: started,
                                   failureCategory: committed ? nil : failure))
            announcementPoster.post(lastAssetAnnouncement)
        }
        guard !isImportingImages, transformValidationContext.isLifecycleAvailable,
              var asset = authoringDocument.imageAssets.first(where: { $0.id == assetID }) else {
            lastAssetAnnouncement = "The SVG can't be recolored right now; the project is unchanged"
            return false
        }
        guard asset.format == .svg else {
            failure = "unsupported-format"
            lastAssetAnnouncement = "Only SVG assets can be recolored"
            return false
        }
        do {
            let bytes = try lifecycle.projectResourceData(for: asset.resourceID)
            let recolored = try SVGAssetSanitizer.recolor(bytes, to: hex)
            let hash = ProjectResourceStore.digest(recolored.data)
            guard hash != asset.contentHash else {
                failure = "unchanged"
                lastAssetAnnouncement = "This SVG already uses that color; nothing changed"
                return false
            }
            guard !authoringDocument.imageAssets.contains(where: { $0.id != assetID && $0.contentHash == hash }) else {
                failure = "duplicate-resource"
                lastAssetAnnouncement = "Another asset already has exactly these colors; nothing changed"
                return false
            }
            let resourceID = ResourceID()
            let descriptor = ProjectResourceDescriptor(
                id: resourceID, filename: asset.originalFilename, mediaType: ImageAssetFormat.svg.mediaType,
                byteCount: recolored.data.count, sha256: hash
            )
            asset.resourceID = resourceID
            asset.byteCount = recolored.data.count
            asset.contentHash = hash
            _ = try lifecycle.installingProjectResource(descriptor, data: recolored.data) {
                try documentSession.execute(.updateImageAsset(.init(asset: asset)))
            }
            imageThumbnailData[assetID] = nil
            refreshImageThumbnails(for: authoringDocument)
            let uses = imageAssetUsageCount(assetID)
            lastAssetAnnouncement = "Recolored SVG asset; \(uses) use\(uses == 1 ? "" : "s") changed. Undo restores the previous colors."
            committed = true
        } catch ImageImportError.unsupportedSVG {
            failure = ImageImportError.unsupportedSVG.diagnosticCategory
            lastAssetAnnouncement = "This SVG uses gradients, embedded images or several colors, so it can't be recolored as one icon; nothing changed"
        } catch let error as ImageImportError {
            failure = error.diagnosticCategory
            lastAssetAnnouncement = error.localizedDescription
        } catch {
            failure = "io-failure"
            lastAssetAnnouncement = "The SVG could not be recolored; the project is unchanged"
        }
        return committed
    }

    func convertQRCodeToImage(nodeID: NodeID) {
        guard !isAddingFooterContent, prepareForWorkspaceAction(.context), let pageID = effectiveSelectedPageID,
              selectedCanonicalNodes.count == 1, selectedCanonicalNodes[0].id == nodeID,
              !selectedCanonicalNodes[0].selectionBooleanProperty("locked") else { return }
        let commands = selectedCanonicalNodes[0].properties.filter { $0.key.rawValue.hasPrefix("content.qr.") }.map {
            DocumentCommand.removeProperty(.init(pageID: pageID, nodeID: nodeID, propertyID: $0.id))
        }
        do {
            _ = try documentSession.execute(.batch(commands))
            lastFooterContentAnnouncement = "Converted to an ordinary Image. Its bytes, alt text and independent adjacent link are retained. Undo restores QR editing."
        } catch { lastFooterContentAnnouncement = error.localizedDescription }
    }

    func regenerateQRCode(nodeID: NodeID, payload: String) {
        guard !isAddingFooterContent, prepareForWorkspaceAction(.context), let pageID = effectiveSelectedPageID,
              selectedCanonicalNodes.count == 1, selectedCanonicalNodes[0].id == nodeID,
              transformValidationContext.isLifecycleAvailable else { return }
        let document = authoringDocument
        isAddingFooterContent = true; lastFooterContentAnnouncement = "Generating and decoding the QR code locally…"
        footerContentTask = Task { [weak self] in
            guard let self else { return }
            defer { isAddingFooterContent = false; footerContentTask = nil }
            do {
                let prepared = try await footerContentWorker.prepareQRUpdate(nodeID: nodeID, pageID: pageID, document: document, payload: payload)
                try Task.checkCancellation()
                guard authoringDocument.id == document.id, authoringDocument.revision == document.revision,
                      effectiveSelectedPageID == pageID, selectionState.orderedIDs == [nodeID],
                      transformValidationContext.isLifecycleAvailable else { throw DesignInspectorError.stale }
                if let resource = prepared.resource {
                    _ = try lifecycle.installingProjectResource(resource.descriptor, data: resource.data) { try documentSession.execute(prepared.command) }
                } else { _ = try documentSession.execute(prepared.command) }
                refreshImageThumbnails(for: authoringDocument)
                lastFooterContentAnnouncement = "QR regenerated and decoded successfully. Other uses of the previous image are unchanged."
            } catch is CancellationError { lastFooterContentAnnouncement = "QR generation cancelled; content is unchanged." }
            catch { lastFooterContentAnnouncement = error.localizedDescription }
        }
    }

    func cancelFooterContent() { footerContentTask?.cancel() }

    func addFooterContent(preset: FooterGroupPreset, footerID: NodeID, selectedGridID: NodeID?,
                          createColumnsConfirmed: Bool, payload: String) {
        addFooterGroup(FooterGroupDraft(preset: preset, qrPayload: payload), footerID: footerID,
                       selectedGridID: selectedGridID, createColumnsConfirmed: createColumnsConfirmed)
    }

    /// SF-0502-002/005: the Add Footer Section sheet's entry point for presets,
    /// custom heading/address/contact lines and an optional QR. The content is
    /// built from the document after pending edits commit, prepared off the
    /// main actor by the one typed operation, cancellable until it commits,
    /// and committed as one undoable change.
    func addFooterGroup(_ draft: FooterGroupDraft, footerID: NodeID, selectedGridID: NodeID?,
                        createColumnsConfirmed: Bool) {
        guard !isAddingFooterContent, prepareForWorkspaceAction(.context),
              let pageID = effectiveSelectedPageID, transformValidationContext.isLifecycleAvailable else { return }
        let document = authoringDocument, selection = selectionState.orderedIDs
        let content = draft.content(in: document)
        isAddingFooterContent = true; lastFooterContentAnnouncement = "Preparing editable Footer content…"
        footerContentTask = Task { [weak self] in
            guard let self else { return }
            defer { isAddingFooterContent = false; footerContentTask = nil }
            do {
                let prepared = try await footerContentWorker.prepareGroup(content: content, footerID: footerID,
                    selectedGridID: selectedGridID, createColumnsConfirmed: createColumnsConfirmed,
                    document: document, pageID: pageID)
                try Task.checkCancellation()
                guard authoringDocument.id == document.id, authoringDocument.revision == document.revision,
                      effectiveSelectedPageID == pageID, selectionState.orderedIDs == selection,
                      transformValidationContext.isLifecycleAvailable else {
                    lastFooterContentAnnouncement = "The document or selection changed. Review the Footer and add again."; return
                }
                if let resource = prepared.resource {
                    _ = try lifecycle.installingProjectResource(resource.descriptor, data: resource.data) {
                        try documentSession.execute(prepared.command)
                    }
                } else { _ = try documentSession.execute(prepared.command) }
                pendingSelectionAfterInsertion = prepared.groupID
                refreshImageThumbnails(for: authoringDocument)
                lastFooterContentAnnouncement = "Added editable Footer section. Select its elements to rename, reorder, duplicate or change links and layout."
                footerContentCompletion = UUID()
                announcementPoster.post(lastFooterContentAnnouncement)
            } catch is CancellationError { lastFooterContentAnnouncement = "Footer insertion cancelled; content is unchanged." }
            catch { lastFooterContentAnnouncement = error.localizedDescription }
        }
    }

    func importImages(insertFirst: Bool = false) {
        guard prepareForWorkspaceAction(.context) else { return }
        guard !isImportingImages else { return }
        let documentID = authoringDocument.id, revision = authoringDocument.revision
        guard let urls = NativeImageOpenPanel.chooseImages(insertFirst: insertFirst) else {
            lastAssetAnnouncement = "Image import cancelled; the project is unchanged"
            announcementPoster.post(lastAssetAnnouncement)
            return
        }
        guard authoringDocument.id == documentID, authoringDocument.revision == revision else {
            lastAssetAnnouncement = "The document changed during file selection. Import again for the active document."
            announcementPoster.post(lastAssetAnnouncement); return
        }
        importImageURLs(urls, insertFirst: insertFirst)
    }

    /// Production import boundary shared by the native panel and document
    /// reopen/recovery tests. URLs are consumed only while importing and are
    /// never retained in canonical state or diagnostics.
    func importImageURLs(_ urls: [URL], insertFirst: Bool = false) {
        guard !urls.isEmpty, !isImportingImages else { return }
        let expectedDocumentID = authoringDocument.id
        var expectedRevision = authoringDocument.revision
        isImportingImages = true
        lastAssetAnnouncement = "Importing \(urls.count) image\(urls.count == 1 ? "" : "s")…"
        Task { [weak self] in
            guard let self else { return }
            var insertedAssetID: AssetID?
            var imported = 0
            var duplicate = 0
            var lastFailure: ImageImportError?
            var interrupted = false
            var sanitizedSVGParts = 0
            for url in urls {
                let started = DispatchTime.now().uptimeNanoseconds
                let isSVG = url.pathExtension.lowercased() == "svg"
                do {
                    let prepared = try await imageImportWorker.prepare(url: url)
                    guard authoringDocument.id == expectedDocumentID,
                          authoringDocument.revision == expectedRevision else {
                        lastAssetAnnouncement = "Import stopped because the document changed"
                        interrupted = true
                        break
                    }
                    if let existing = authoringDocument.imageAssets.first(where: {
                        $0.contentHash == prepared.asset.contentHash
                    }) {
                        duplicate += 1
                        selectedAssetID = existing.id
                        insertedAssetID = insertedAssetID ?? existing.id
                        continue
                    }
                    _ = try lifecycle.installingProjectResource(prepared.descriptor, data: prepared.data) {
                        try documentSession.execute(.insertImageAsset(.init(
                            asset: prepared.asset,
                            index: authoringDocument.imageAssets.count
                        )))
                    }
                    expectedRevision = authoringDocument.revision
                    refreshImageThumbnails(for: authoringDocument)
                    selectedAssetID = prepared.asset.id
                    insertedAssetID = insertedAssetID ?? prepared.asset.id
                    imported += 1
                    sanitizedSVGParts += prepared.svgReport?.removedPartCount ?? 0
                    if let report = prepared.svgReport {
                        recordMediaAsset(.init(operation: .svgImport, assetID: prepared.asset.id, startedAt: started,
                                               failureCategory: nil, detail: "removed-parts=\(report.removedPartCount)"))
                    }
                } catch is CancellationError {
                    lastFailure = .cancelled
                } catch let error as ImageImportError {
                    lastFailure = error
                    // SF-0801-004 (review R3): raster failures are recorded too.
                    recordMediaAsset(.init(operation: isSVG || error == .unsupportedSVG ? .svgImport : .imageImport,
                                           assetID: nil, startedAt: started, failureCategory: error.diagnosticCategory))
                } catch {
                    lastFailure = .ioFailure
                }
            }
            isImportingImages = false
            if interrupted {
                lastAssetAnnouncement = "Import stopped because the document changed. Completed imports remain in their originating document; no image was inserted into the new selection."
                announcementPoster.post(lastAssetAnnouncement); return
            }
            if let lastFailure, imported == 0, duplicate == 0 {
                lastAssetAnnouncement = lastFailure.localizedDescription
            } else {
                var parts = ["Imported \(imported) image\(imported == 1 ? "" : "s")"]
                if duplicate > 0 { parts.append("reused \(duplicate) duplicate") }
                if sanitizedSVGParts > 0 {
                    parts.append("removed \(sanitizedSVGParts) unsafe SVG part\(sanitizedSVGParts == 1 ? "" : "s")")
                }
                if let lastFailure { parts.append("last failure: \(lastFailure.localizedDescription)") }
                lastAssetAnnouncement = parts.joined(separator: "; ")
            }
            announcementPoster.post(lastAssetAnnouncement)
            if insertFirst, let insertedAssetID {
                selectedAssetID = insertedAssetID
                performDefaultInsertion(.image, provenance: .accessibility)
            }
        }
    }

    func renameImageAsset(_ assetID: AssetID, to rawName: String) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.utf8.count <= ImageAsset.maximumDisplayNameBytes,
              var asset = authoringDocument.imageAssets.first(where: { $0.id == assetID }) else {
            lastAssetAnnouncement = "Asset names cannot be empty"
            return
        }
        asset.displayName = name
        do {
            _ = try documentSession.execute(.updateImageAsset(.init(asset: asset)))
            lastAssetAnnouncement = "Renamed image asset"
            announcementPoster.post(lastAssetAnnouncement)
        } catch { lastAssetAnnouncement = error.localizedDescription }
    }

    func requestDeleteImageAsset(_ assetID: AssetID) {
        // OD-035: delete is refused while a collection item shows the image,
        // so say so before asking to detach uses that would not be enough.
        if imageAssetReferences(assetID).contains(where: { $0.kind == .collectionItem }) {
            lastAssetAnnouncement = "Collection items use this image. Change or clear those image fields in Collections, or choose Use Another Asset Instead, before deleting this asset."
            announcementPoster.post(lastAssetAnnouncement)
            return
        }
        let uses = imageAssetUsageCount(assetID)
        if uses > 0 {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Delete this image and its uses?"
            alert.informativeText = "This asset has \(uses) image or website use\(uses == 1 ? "" : "s"). Detach those uses and remove the asset in one undoable edit, or leave the project unchanged."
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Detach Uses and Delete")
            guard alert.runModal() == .alertSecondButtonReturn else {
                lastAssetAnnouncement = "Asset deletion cancelled; the project is unchanged"
                announcementPoster.post(lastAssetAnnouncement)
                return
            }
        }
        deleteImageAssetAndUses(assetID)
    }

    /// Explicit safe resolution for an in-use asset. Referencing Image nodes
    /// are leaves by canonical validation, so their removals and the asset
    /// removal form one exact-inverse batch transaction.
    func deleteImageAssetAndUses(_ assetID: AssetID) {
        let reference = assetID.description
        let nodeRemovals = authoringDocument.pages.flatMap { page in
            page.nodes.filter {
                $0.kind == .image && $0.insertionStringProperty(CanonicalImageStyle.namespace + "assetID") == reference
            }.map { DocumentCommand.removeNode(.init(pageID: page.id, nodeID: $0.id)) }
        }
        let fillRemovals: [DocumentCommand] = authoringDocument.pages.flatMap { page in
            page.nodes.filter { $0.insertionStringProperty(CanonicalImageFill.assetKey) == reference }
                .flatMap { node in
                    [CanonicalImageFill.assetKey, CanonicalImageFill.modeKey].compactMap { key in
                        node.insertionProperty(key).map {
                            .removeProperty(.init(pageID: page.id, nodeID: node.id, propertyID: $0.id))
                        }
                    }
                }
        }
        let mediaOverrideRemovals: [DocumentCommand] = authoringDocument.pages.flatMap { page in
            page.nodes.flatMap { node in node.properties.compactMap { property in
                guard CanonicalComponentMedia.overrideID(property.key.rawValue) != nil,
                      property.value == .string(reference) else { return nil }
                return .removeProperty(.init(pageID: page.id, nodeID: node.id, propertyID: property.id))
            } }
        }
        var removals = nodeRemovals + fillRemovals + mediaOverrideRemovals
        if var metadata = authoringDocument.websiteMetadata,
           metadata.faviconAssetID == assetID || metadata.socialImageAssetID == assetID {
            if metadata.faviconAssetID == assetID { metadata.faviconAssetID = nil }
            if metadata.socialImageAssetID == assetID { metadata.socialImageAssetID = nil }
            removals.append(.setWebsiteMetadata(.init(documentID: authoringDocument.id,
                metadata: metadata.isEmpty ? nil : metadata)))
        }
        let command: DocumentCommand = removals.isEmpty
            ? .removeImageAsset(.init(assetID: assetID))
            : .batch(removals + [.removeImageAsset(.init(assetID: assetID))])
        do {
            _ = try documentSession.execute(command)
            if selectedAssetID == assetID { selectedAssetID = nil }
            imageThumbnailData[assetID] = nil
            lastAssetAnnouncement = removals.isEmpty
                ? "Deleted unused image asset"
                : "Detached image uses and deleted asset"
            announcementPoster.post(lastAssetAnnouncement)
        } catch {
            lastAssetAnnouncement = error.localizedDescription
            announcementPoster.post(lastAssetAnnouncement)
        }
    }

    var selectedLinkControls: [DocumentNode] { selectedCanonicalNodes.filter { $0.kind.isLinkControl } }
    var selectedFormFields: [DocumentNode] {
        guard let page = activeAuthoringPage else { return [] }
        let nodesByID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
        return selectedCanonicalNodes.filter { node in
            node.kind == .text && {
                guard case .node(let parentID) = node.parent else { return false }
                return nodesByID[parentID]?.kind == .form
            }()
        }
    }
    var selectedFormContainer: DocumentNode? {
        selectedCanonicalNodes.count == 1 && selectedCanonicalNodes[0].kind == .form ? selectedCanonicalNodes[0] : nil
    }
    var hasFormInspectorContext: Bool { !selectedFormFields.isEmpty || selectedFormContainer != nil }
    var formFieldInspectorPresentation: FormFieldInspectorPresentation {
        .resolve(fields: selectedFormFields, totalSelectionCount: selectionState.count)
    }
    var formContainerAccessibilityPresentation: FormContainerAccessibilityPresentation? {
        guard let form = selectedFormContainer, let page = activeAuthoringPage else { return nil }
        return .resolve(form: form, page: page)
    }
    var formInspectorIdentity: FormInspectorOperationIdentity? {
        guard let identity = linkInspectorIdentity else { return nil }
        return .init(documentID: identity.documentID, pageID: identity.pageID,
                     revision: identity.revision, sceneID: identity.sceneID,
                     rendererGeneration: identity.rendererGeneration,
                     selectedNodeIDs: identity.selectedNodeIDs)
    }
    var formInspectorIsEnabled: Bool {
        !selectedFormFields.isEmpty && transformValidationContext.isLifecycleAvailable
            && selectedFormFields.allSatisfy {
                !$0.insertionBooleanProperty("locked") && !$0.insertionBooleanProperty("hidden")
                    && transformValidationContext.availableNodeIDs.contains($0.id)
            }
    }
    @discardableResult
    func commitFormInspectorEdit(_ edit: FormInspectorEdit, identity: FormInspectorOperationIdentity?, cancelled: Bool = false) -> Bool {
        do {
            guard let identity, formInspectorIdentity != nil else { throw FormInspectorError.stale }
            let priorSelection = selectionState
            let prepared = try formInspectorRegistry.prepare(.init(identity: identity, edit: edit, cancelled: cancelled),
                in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.command)
            pendingSelectionAfterInspectorEdit = priorSelection
            lastFormInspectorAnnouncement = "Form field metadata committed for \(prepared.applicableNodeIDs.count) object\(prepared.applicableNodeIDs.count == 1 ? "" : "s"); skipped \(prepared.skippedNodeIDs.count) incompatible object\(prepared.skippedNodeIDs.count == 1 ? "" : "s")."
            announcementPoster.post(lastFormInspectorAnnouncement)
            return true
        } catch let error as FormInspectorError {
            lastFormInspectorAnnouncement = error.localizedDescription
        } catch {
            lastFormInspectorAnnouncement = "Form field metadata could not commit; committed properties are unchanged."
        }
        announcementPoster.post(lastFormInspectorAnnouncement)
        return false
    }
    var linkInspectorIdentity: ImageInspectorOperationIdentity? {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else { return nil }
        return .init(documentID: authoringDocument.id, pageID: pageID,
            revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration, selectedNodeIDs: selectionState.orderedIDs)
    }
    var linkInspectorIsEnabled: Bool {
        !selectedLinkControls.isEmpty && transformValidationContext.isLifecycleAvailable
            && selectedLinkControls.allSatisfy {
                !$0.insertionBooleanProperty("locked") && !$0.insertionBooleanProperty("hidden")
                    && transformValidationContext.availableNodeIDs.contains($0.id)
            }
    }
    @discardableResult
    func commitLinkEdit(_ edit: LinkInspectorEdit, identity: ImageInspectorOperationIdentity?, provenance: String) -> Bool {
        let start = DispatchTime.now().uptimeNanoseconds
        let operation: String = switch edit { case .label: "label"; case .target: "target"; case .context: "context" }
        var succeeded = false
        defer {
            linkInspectorDiagnostics.append(.init(requirementID: "SF-1102-008", operation: operation,
                provenance: ["return", "focus-loss", "picker", "reset", "escape"].contains(provenance) ? provenance : "control",
                identifiers: (identity?.selectedNodeIDs ?? []).map { String($0.description.prefix(8)) },
                durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000, succeeded: succeeded))
            if linkInspectorDiagnostics.count > 128 { linkInspectorDiagnostics.removeFirst(linkInspectorDiagnostics.count - 128) }
        }
        do {
            guard let identity, linkInspectorIdentity != nil else { throw LinkInspectorError.staleRenderer }
            let prepared = try LinkInspectorCommandRegistry().prepare(edit, identity: identity,
                in: authoringDocument, context: transformValidationContext, cancelled: provenance == "escape")
            _ = try documentSession.execute(prepared.command)
            lastLinkInspectorAnnouncement = "Control \(operation) committed for \(prepared.applicableNodeIDs.count) object(s); skipped \(prepared.skippedNodeIDs.count) incompatible object(s)."
            succeeded = true
        } catch {
            lastLinkInspectorAnnouncement = error.localizedDescription
        }
        announcementPoster.post(lastLinkInspectorAnnouncement)
        return succeeded
    }

    func imageInspectorPresentation() -> ImageInspectorPresentation {
        guard let pageID = effectiveSelectedPageID,
              let page = authoringDocument.pages.first(where: { $0.id == pageID }),
              !selectionState.orderedIDs.isEmpty else {
            return .unavailable("Select an Image to edit image properties.")
        }
        let selected = selectionState.orderedIDs.compactMap { id in page.nodes.first(where: { $0.id == id }) }
        let applicable = selected.filter { $0.kind == .image }
        guard !applicable.isEmpty else { return .unavailable("Image controls apply only to Image elements.") }
        let styles = applicable.compactMap(CanonicalImageStyle.resolve)
        guard styles.count == applicable.count else { return .unavailable("A selected Image has invalid or missing metadata.") }
        if styles.allSatisfy({ $0 == styles[0] }),
           let asset = authoringDocument.imageAssets.first(where: { $0.id == styles[0].assetID }) {
            return .single(styles[0], asset)
        }
        return .mixed(applicable: applicable.count, skipped: selected.count - applicable.count)
    }

    var imageInspectorSelection: ImageInspectorSelection? {
        ImageInspectorSelection(nodes: selectedCanonicalNodes)
    }

    var imageInspectorResourceStatus: String {
        let images = selectedCanonicalNodes.filter { $0.kind == .image }
        guard !images.isEmpty else { return "Select an Image to inspect its resource." }
        guard layoutInspectorHasCurrentScene, let plan = canvasRenderPlan else {
            return "Preparing current image resources…"
        }
        let assetIDs = Set(authoringDocument.imageAssets.map(\.id))
        let unavailable = images.filter { node in
            guard let style = CanonicalImageStyle.resolve(node), assetIDs.contains(style.assetID) else { return true }
            // No filesystem reads or thumbnail guesses on the main actor. An
            // off-breakpoint node has no painted object and is not called missing.
            guard let object = plan.authoredObjects.first(where: { $0.id == node.id }) else { return false }
            return object.imageAssetID == style.assetID && object.imageData == nil
        }.count
        if unavailable > 0 {
            return "\(unavailable) Image resource\(unavailable == 1 ? " is" : "s are") unavailable. Authored identity and placement are retained. Choose or import for selected uses only; Replace Asset Everywhere repairs all references after confirmation."
        }
        if !images.contains(where: { node in plan.authoredObjects.contains(where: { $0.id == node.id }) }) {
            return "Selected Images are not painted at this breakpoint. Resource availability is not confirmed here; references and placement are retained."
        }
        return "Project images retained. Fit and focal point are non-destructive; original bytes are unchanged."
    }

    @discardableResult
    func commitImageInspectorEdit(_ edit: ImageInspectorEdit,
                                  expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        if let expectedContext,
           (expectedContext != responsiveInspectorEditContext || !layoutInspectorHasCurrentScene) {
            imageInspectorFailure = .staleRevision
            lastImageInspectorAnnouncement = "Image draft belongs to an earlier selection or revision. Press Escape and try again."
            announcementPoster.post(lastImageInspectorAnnouncement)
            return false
        }
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            imageInspectorFailure = .staleRenderer
            return false
        }
        let identity = ImageInspectorOperationIdentity(
            documentID: authoringDocument.id, pageID: pageID,
            revision: authoringDocument.revision,
            sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration,
            selectedNodeIDs: selectionState.orderedIDs
        )
        do {
            let prepared = try imageInspectorRegistry.prepare(
                ImageInspectorCommand(identity: identity, edit: edit),
                in: authoringDocument, context: transformValidationContext
            )
            if case .batch(let commands) = prepared.command, commands.isEmpty {
                imageInspectorFailure = nil
                lastImageInspectorAnnouncement = "Image properties unchanged"
                return true
            }
            _ = try documentSession.execute(prepared.command)
            imageInspectorFailure = nil
            lastImageInspectorAnnouncement = "Image properties committed for \(prepared.applicableNodeIDs.count) object\(prepared.applicableNodeIDs.count == 1 ? "" : "s")"
            if !prepared.skippedNodeIDs.isEmpty {
                lastImageInspectorAnnouncement += "; skipped \(prepared.skippedNodeIDs.count) incompatible object\(prepared.skippedNodeIDs.count == 1 ? "" : "s")"
            }
            announcementPoster.post(lastImageInspectorAnnouncement)
            return true
        } catch let error as ImageInspectorError {
            imageInspectorFailure = error
            lastImageInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastImageInspectorAnnouncement)
            return false
        } catch {
            imageInspectorFailure = .missingTarget
            return false
        }
    }

    func cancelImageInspectorDraft() {
        imageInspectorFailure = nil
        lastImageInspectorAnnouncement = "Image draft cancelled; committed placement, resource and description are unchanged."
        announcementPoster.post(lastImageInspectorAnnouncement)
    }

    func selectTool(_ tool: CanvasTool) {
        guard prepareForWorkspaceAction(.context) else { return }
        if selectedTool != tool {
            cancelDragDrop()
            cancelInsertion(resetTool: false)
            cancelTransform()
            cancelGuideEditing()
            cancelTextEditing()
        }
        selectedTool = tool
        switch tool {
        case .section: armInsertion(.section)
        case .stack: armInsertion(.stack)
        case .grid: armInsertion(.grid)
        case .frame: armInsertion(.frame)
        case .text: armInsertion(.text)
        case .button: armInsertion(.button)
        case .link: armInsertion(.link)
        case .form: armInsertion(.form)
        case .image:
            if selectedAssetID != nil {
                armInsertion(.image)
            } else {
                // Tool selection is a scene-local state transition. Opening a
                // modal import panel here would make programmatic, keyboard,
                // and accessibility tool selection unexpectedly blocking.
                // The visible Assets and Insert commands own native import.
                insertionSession.deactivate()
                navigatorTab = .assets
                lastAssetAnnouncement = "Import or select an image before placing an Image"
                announcementPoster.post(lastAssetAnnouncement)
            }
        default: insertionSession.deactivate()
        }
    }

    var pages: [DocumentPage] { authoringDocument.websitePages }
    var filteredPages: [DocumentPage] { PageSearchPolicy.results(in: pages, query: pageSearchText) }
    var recentQuickOpenPages: [DocumentPage] {
        guard recentPageDocumentID == authoringDocument.id else { return [] }
        return QuickOpenRecentPagePolicy.available(recentPageIDs, in: pages)
    }
    var recentQuickOpenLayers: [SelectionTargetSnapshot] {
        guard recentLayerDocumentID == authoringDocument.id else { return [] }
        return QuickOpenRecentLayerPolicy.available(recentLayerIDs, in: layerTargets)
    }
    var pageSearchSummary: String {
        let count = filteredPages.count
        return pageSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "\(count) pages"
            : "\(count) of \(pages.count) pages match"
    }
    func openFirstMatchingPage() {
        if let page = filteredPages.first { selectPage(page.id) }
    }
    func clearPageSearch() { pageSearchText = "" }
    // Website navigation excludes definitions, but authoring commands must
    // resolve the currently edited canonical graph, including definitions.
    var activeAuthoringPage: DocumentPage? {
        authoringDocument.pages.first { $0.id == effectiveSelectedPageID }
    }
    var artboardTitle: String { activeAuthoringPage?.name ?? "" }

    func showResponsiveComparison() {
        guard prepareForWorkspaceAction(.context) else { return }
        isResponsiveComparisonPresented = true
    }
    private func scheduleResponsiveComparison() {
        responsiveReviewTask?.cancel()
        let request = UUID(); responsiveReviewRequestID = request
        preparedResponsiveReviews = []
        responsiveReviewContext = nil; responsiveReviewGeneration = nil
        guard isResponsiveComparisonPresented, let page = activeAuthoringPage else {
            if !isResponsiveComparisonPresented { pendingResponsiveLayoutReview = nil }
            isPreparingResponsiveComparison = false
            return
        }
        isPreparingResponsiveComparison = true
        responsiveComparisonFailureCategory = "none"
        responsiveComparisonStatus = "Resolving shared layout at four widths…"
        let context = responsiveInspectorEditContext
        let generation = viewportState.generation
        let document = authoringDocument
        let started = DispatchTime.now().uptimeNanoseconds
        let worker = responsiveReviewWorker
        responsiveReviewTask = Task(priority: .userInitiated) { @MainActor [weak self] in
            do {
                let reviews = try await worker.prepare(document: document, pageID: page.id,
                    selectedNodeIDs: context.scope.orderedNodeIDs, width: context.scope.viewportWidth)
                guard let self, !Task.isCancelled, self.isResponsiveComparisonPresented,
                      self.responsiveReviewRequestID == request,
                      self.responsiveInspectorEditContext == context,
                      self.viewportState.generation == generation else { return }
                self.responsiveReviewContext = context
                self.responsiveReviewGeneration = generation
                self.preparedResponsiveReviews = reviews
                self.isPreparingResponsiveComparison = false
                self.responsiveComparisonStatus = "\(reviews.reduce(0) { $0 + $1.totalLayoutFindingCount }) horizontal boundary reviews across four samples. Other checks are not evaluated."
                self.recordResponsiveLayoutReview("compare", documentID: document.id, pageID: page.id,
                    started: started, failure: "none")
                self.announcementPoster.post(self.responsiveComparisonStatus)
            } catch {
                guard let self, self.responsiveReviewRequestID == request else { return }
                self.isPreparingResponsiveComparison = false
                self.responsiveComparisonFailureCategory = Task.isCancelled || error is CancellationError ? "cancelled" : "comparison-failed"
                self.responsiveComparisonStatus = self.responsiveComparisonFailureCategory == "cancelled"
                    ? "Comparison cancelled. Refresh to review the current context."
                    : "Comparison unavailable for this context. Refresh after the document and layout are ready; no content changed."
                self.recordResponsiveLayoutReview("compare", documentID: document.id, pageID: page.id,
                    started: started, failure: self.responsiveComparisonFailureCategory)
            }
        }
    }
    func refreshResponsiveComparison() {
        guard prepareForWorkspaceAction(.context) else { return }
        scheduleResponsiveComparison()
    }
    private func recordResponsiveLayoutReview(_ operation: String, documentID: DocumentID,
                                             pageID: PageID, nodeID: NodeID? = nil, started: UInt64, failure: String) {
        lastResponsiveLayoutReviewDiagnostic = .init(operation: operation,
            documentIdentifier: DiagnosticStableIdentifier.sanitize(documentID.description, domain: .viewport, kind: "document"),
            pageIdentifier: DiagnosticStableIdentifier.sanitize(pageID.description, domain: .viewport, kind: "page"),
            nodeIdentifier: nodeID.map { DiagnosticStableIdentifier.sanitize($0.description, domain: .viewport, kind: "node") },
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000,
            failureCategory: failure)
    }
    func cancelResponsiveComparison() {
        responsiveReviewTask?.cancel(); responsiveReviewRequestID = UUID()
        responsivePresentationRequestID = UUID()
        if pendingResponsiveLayoutReview != nil {
            pendingResponsiveLayoutReview = nil
            responsiveLayoutReviewStatus = "Review navigation cancelled; no content or history changed."
        }
        preparedResponsiveReviews = []; responsiveReviewContext = nil; responsiveReviewGeneration = nil
        isPreparingResponsiveComparison = false
        responsiveComparisonFailureCategory = "cancelled"
        responsiveComparisonStatus = "Comparison cancelled. Refresh to review the current context."
        announcementPoster.post(responsiveComparisonStatus)
    }
    func responsiveFindingName(_ finding: ResponsiveLayoutFinding) -> String {
        guard finding.id.origin.documentID == authoringDocument.id,
              finding.id.origin.revision == authoringDocument.revision,
              finding.id.origin.pageID == effectiveSelectedPageID else { return "Earlier selection" }
        return activeAuthoringPage?.nodes.first { $0.id == finding.id.nodeID }?.name ?? "Unavailable element"
    }
    private func isCurrentResponsiveFinding(_ finding: ResponsiveLayoutFinding) -> Bool {
        finding.id.origin.documentID == authoringDocument.id
            && finding.id.origin.revision == authoringDocument.revision
            && finding.id.origin.pageID == effectiveSelectedPageID
            && responsiveBreakpointReviews.contains { $0.layoutFindings.contains(finding) }
            && activeAuthoringPage?.nodes.contains { $0.id == finding.id.nodeID } == true
    }
    @discardableResult
    func reviewResponsiveLayoutFinding(_ finding: ResponsiveLayoutFinding) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        responsiveLayoutReviewStatusContext = nil
        var failure = "stale-context"
        defer { recordResponsiveLayoutReview("review-element", documentID: finding.id.origin.documentID,
            pageID: finding.id.origin.pageID, nodeID: finding.id.nodeID, started: started, failure: failure) }
        guard isCurrentResponsiveFinding(finding) else {
            responsiveLayoutReviewStatus = "This review belongs to an earlier document, revision or scope. Refresh comparison; no content changed."
            announcementPoster.post(responsiveLayoutReviewStatus); return false
        }
        guard prepareForWorkspaceAction(.context, requiresCleanEditors: true), isCurrentResponsiveFinding(finding) else {
            failure = "pending-or-changed-context"
            responsiveLayoutReviewStatus = "Finish or cancel the pending draft/composition, then refresh this review. No layout fix was applied."
            announcementPoster.post(responsiveLayoutReviewStatus); return false
        }
        let context = responsiveInspectorEditContext
        guard commitViewportWidth(finding.id.width, expectedContext: context) else {
            failure = "width-not-adopted"
            responsiveLayoutReviewStatus = viewportWidthStatus
            return false
        }
        pendingResponsiveLayoutReview = .init(finding: finding, sceneID: viewportState.sceneID,
            generation: viewportState.generation, openingSelection: selectionState.orderedIDs)
        responsiveLayoutReviewStatus = "Opening the exact sampled width; waiting for its live selection/layout snapshot."
        if let plan = canvasRenderPlan { completeResponsiveLayoutReview(from: plan) }
        failure = pendingResponsiveLayoutReview != nil ? "navigation-requested"
            : responsiveLayoutReviewStatusContext == responsiveInspectorEditContext ? "none" : "navigation-not-completed"
        return true
    }
    private func completeResponsiveLayoutReview(from plan: CanvasRenderPlan) {
        guard let pending = pendingResponsiveLayoutReview else { return }
        let finding = pending.finding
        guard finding.id.origin.documentID == authoringDocument.id,
              finding.id.origin.revision == authoringDocument.revision,
              finding.id.origin.pageID == effectiveSelectedPageID,
              pending.sceneID == viewportState.sceneID, pending.generation == viewportState.generation,
              finding.id.width == viewportLayoutWidth,
              pending.openingSelection == selectionState.orderedIDs,
              isResponsiveComparisonPresented else {
            pendingResponsiveLayoutReview = nil
            responsiveLayoutReviewStatus = "Review context changed before adoption. Refresh comparison to choose the element again."
            return
        }
        guard plan.identity.documentID == finding.id.origin.documentID,
              plan.identity.revision == finding.id.origin.revision,
              plan.identity.sceneID == pending.sceneID,
              plan.identity.viewportGeneration == pending.generation else { return }
        pendingResponsiveLayoutReview = nil
        let started = DispatchTime.now().uptimeNanoseconds
        var failure = "navigation-not-completed"
        defer { recordResponsiveLayoutReview("adopt-review-selection", documentID: finding.id.origin.documentID,
            pageID: finding.id.origin.pageID, nodeID: finding.id.nodeID, started: started, failure: failure) }
        guard prepareForWorkspaceAction(.context, requiresCleanEditors: true),
              finding.id.origin.documentID == authoringDocument.id,
              finding.id.origin.revision == authoringDocument.revision,
              finding.id.origin.pageID == effectiveSelectedPageID,
              pending.sceneID == viewportState.sceneID, pending.generation == viewportState.generation,
              pending.openingSelection == selectionState.orderedIDs else {
            responsiveLayoutReviewStatus = "Finish the pending edit, then choose Review element again."
            return
        }
        selectLayer(finding.id.nodeID)
        guard selectionState.primaryID == finding.id.nodeID, selectInspectorTab(.layout) else {
            responsiveLayoutReviewStatus = "Element is unavailable or locked for selection. Inspect its Layers state; no substitute was selected."
            return
        }
        navigatorTab = .layers
        inspectorSectionQuery = ""
        isResponsiveComparisonPresented = false
        responsiveLayoutInspectorRequestID = UUID()
        // Reuse viewport reveal without Reveal Selection's optional widening.
        // The reviewed sample must stay exact, including fully off-page intent.
        var revealUnavailable = false
        if let object = plan.authoredObjects.first(where: { $0.id == finding.id.nodeID }) {
            let bounds = viewportState.contentBounds
            let x = max(bounds.minX, object.frame.minX), y = max(bounds.minY, object.frame.minY)
            let maxX = min(bounds.maxX, object.frame.maxX), maxY = min(bounds.maxY, object.frame.maxY)
            if maxX > x, maxY > y {
                do {
                    var next = viewportState
                    try next.reveal(.init(origin: .init(x: x, y: y), size: .init(width: maxX - x, height: maxY - y)))
                    viewportState = next
                    scheduleScenePreparation()
                } catch { revealUnavailable = true }
            }
        }
        responsiveLayoutReviewStatus = "Review at \(GeometryInspectorNumberParser.format(viewportLayoutWidth)) CSS px. "
            + finding.contextDescription + " " + sizingModeSource(for: .width)
            + (selectionOutsideActiveArtboard ? " Selection is outside this artboard; Layout remains available without a canvas ghost." : "")
            + (revealUnavailable ? " Canvas reveal is unavailable; the exact width and Layout selection are retained." : "")
        responsiveLayoutReviewStatusContext = responsiveInspectorEditContext
        failure = "none"
        announcementPoster.post(responsiveLayoutReviewStatus)
    }
    func reviewBreakpoint(_ breakpoint: ResponsiveBreakpoint) {
        guard let preset = ViewportPreset.allCases.first(where: { $0.responsiveBreakpoint == breakpoint }) else { return }
        guard commitViewportWidth(Double(preset.width)) else { return }
        lastViewportAnnouncement = "Reviewing \(breakpoint.title) at \(preset.width) points; document content is unchanged"
        announcementPoster.post(lastViewportAnnouncement)
    }

    @discardableResult
    func commitViewportWidthDraft(_ text: String, expectedContext: ResponsiveInspectorEditContext,
                                  locale: Locale = .current) -> Bool {
        guard let width = ViewportWidthPolicy.parse(text, locale: locale) else {
            viewportWidthStatus = "SF-0602-004: Enter a complete finite CSS width from 1 to 1,000,000,000. The current viewport is unchanged."
            lastViewportWidthDiagnostic = .init(sceneIdentifier: DiagnosticStableIdentifier.sanitize(
                viewportState.sceneID.description, domain: .viewport, kind: "scene"),
                durationMilliseconds: 0, failureCategory: "invalid-width")
            announcementPoster.post(viewportWidthStatus)
            return false
        }
        return commitViewportWidth(width, expectedContext: expectedContext)
    }

    @discardableResult
    func commitViewportWidth(_ width: Double, expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        func finish(_ category: String, _ message: String) -> Bool {
            viewportWidthStatus = message
            lastViewportWidthDiagnostic = .init(sceneIdentifier: DiagnosticStableIdentifier.sanitize(
                viewportState.sceneID.description, domain: .viewport, kind: "scene"),
                durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000,
                failureCategory: category)
            if category != "none" { announcementPoster.post(message) }
            return category == "none"
        }
        guard ViewportWidthPolicy.isValid(width) else {
            return finish("invalid-width", "SF-0602-004: Enter a finite width from 1 to 1,000,000,000 CSS px. The current width is unchanged.")
        }
        guard expectedContext == nil || expectedContext == responsiveInspectorEditContext else {
            return finish("stale-context", "SF-0602-004: Width draft belongs to an earlier page, selection or viewport. Escape to restore the current width.")
        }
        guard textEditingSession.draft?.markedRange == nil,
              (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() != true,
              prepareForWorkspaceAction(.context) else {
            return finish("pending-edit", "SF-0602-004: Finish composition or the pending editor draft, then retry width. The viewport is unchanged.")
        }
        guard expectedContext == nil || expectedContext == responsiveInspectorEditContext else {
            return finish("stale-context", "SF-0602-004: Another edit changed the context. Escape to restore the current width and retry.")
        }
        guard width != viewportLayoutWidth else { return finish("none", "Inspection width is unchanged.") }
        do {
            try updateViewportContentBounds(width: width)
            let message = "\(viewportPreset.title) at \(GeometryInspectorNumberParser.format(width)) CSS px; scene only, document unchanged."
            lastViewportAnnouncement = message
            announcementPoster.post(message)
            return finish("none", message)
        } catch {
            return finish("viewport-budget", "SF-0602-004: That width cannot fit the current canvas budget. The last valid viewport is retained.")
        }
    }
    var componentDefinitions: [DocumentPage] { authoringDocument.componentDefinitions }
    var filteredComponentDefinitions: [DocumentPage] {
        ComponentSearchPolicy.organizedResults(
            in: componentDefinitions, snapshot: currentComponentDependencySnapshot,
            query: componentSearchText, filter: componentCollectionFilter, sort: componentCollectionSort
        )
    }

    var currentComponentDependencySnapshot: ComponentDependencySnapshot? {
        guard let snapshot = componentDependencySnapshot,
              snapshot.documentID == authoringDocument.id,
              snapshot.revision == authoringDocument.revision else { return nil }
        return snapshot
    }

    func componentDependencyEntry(_ id: PageID) -> ComponentDependencySnapshot.Entry? {
        currentComponentDependencySnapshot?.entry(for: id)
    }

    func presentComponentDetails(_ id: PageID, fromInstance instanceID: NodeID? = nil) {
        if let instanceID {
            guard let instance = selectedComponent, instance.id == instanceID,
                  CanonicalComponentReference.definitionID(for: instance) == id else { return }
        }
        guard componentDefinitions.contains(where: { $0.id == id }) else { return }
        componentDetailsRequest = .init(id: id, documentID: authoringDocument.id, instanceID: instanceID)
        refreshComponentDependencies()
    }

    func componentDefinitionForDetails(_ request: ComponentDetailsRequest) -> DocumentPage? {
        guard request.documentID == authoringDocument.id else { return nil }
        return componentDefinitions.first { $0.id == request.id }
    }

    func componentUsageNotesDraftIdentity(_ request: ComponentDetailsRequest) -> DesignInspectorOperationIdentity? {
        guard componentDetailsRequest == request, transformValidationContext.isLifecycleAvailable,
              request.documentID == authoringDocument.id, let identity = componentTextDraftIdentity,
              (try? ComponentCommandRegistry.editableDefinition(request.id, activePageID: identity.pageID,
                document: authoringDocument)) != nil else { return nil }
        if let instanceID = request.instanceID {
            guard let instance = selectedComponent, instance.id == instanceID,
                  CanonicalComponentReference.definitionID(for: instance) == request.id else { return nil }
        }
        return identity
    }

    func commitComponentUsageNotes(_ draft: String?, request: ComponentDetailsRequest,
                                   identity: DesignInspectorOperationIdentity, openingSelection: [NodeID]) -> Bool {
        guard componentDetailsRequest == request, request.documentID == identity.documentID else {
            componentAnnouncement = "This Details sheet no longer owns the draft. Close it and reopen the current component."
            announcementPoster.post(componentAnnouncement)
            return false
        }
        guard effectiveSelectedPageID != nil, canvasRenderPlan != nil else {
            componentAnnouncement = "Wait for the current page to load, then reopen the notes editor."
            announcementPoster.post(componentAnnouncement)
            return false
        }
        return performComponentEdit(.setUsageNotes(definitionID: request.id,
            openingSelection: openingSelection, draft: draft), draftIdentity: identity)
    }

    func cancelComponentUsageNotes(_ request: ComponentDetailsRequest) {
        guard authoringDocument.id == request.documentID else { return }
        documentSession.diagnostics.recordComponentUsageNotesOperation(definitionID: request.id,
            command: .setProperty, result: .cancelled, durationMilliseconds: 0)
    }

    func componentDefinitionName(_ id: PageID) -> String {
        componentDefinitions.first(where: { $0.id == id })?.name ?? "Missing component"
    }

    func revealComponentUsage(_ usage: ComponentDependencySnapshot.Usage) {
        guard let snapshot = currentComponentDependencySnapshot,
              snapshot.entry(for: usage.definitionID)?.usages.contains(usage) == true,
              let page = authoringDocument.websitePages.first(where: { $0.id == usage.pageID }),
              let node = page.nodes.first(where: { $0.id == usage.nodeID }),
              CanonicalComponentReference.definitionID(for: node) == usage.definitionID else {
            componentAnnouncement = "That usage changed. Refresh Component Dependencies and try again."
            announcementPoster.post(componentAnnouncement)
            return
        }
        selectPage(page.id)
        navigatorTab = .layers
        if node.selectionBooleanProperty("hidden") {
            componentAnnouncement = "Opened \(usage.locationLabel). The instance is hidden and remains unselected; show it in Layers to reveal it on canvas."
        } else {
            pendingSelectionAfterInsertion = node.id
            scheduleScenePreparation()
            componentAnnouncement = "Opened \(usage.locationLabel) and selected the linked instance."
        }
        announcementPoster.post(componentAnnouncement)
    }

    func removeUnusedComponent(_ id: PageID) {
        guard componentDependencyEntry(id)?.canRemoveWithoutDetach == true else {
            componentAnnouncement = "This component still has usages, dependents, or unresolved dependencies. Review Where Used before removing it."
            announcementPoster.post(componentAnnouncement)
            return
        }
        deleteComponent(id, detachUses: false)
    }

    func detachUsesAndDeleteComponent(_ id: PageID) {
        guard componentDependencyEntry(id)?.canDetachUses == true else {
            componentAnnouncement = "Detach is unavailable until every dependency is valid."
            announcementPoster.post(componentAnnouncement)
            return
        }
        deleteComponent(id, detachUses: true)
    }

    func refreshComponentDependencies() { scheduleComponentDependencyPreparation() }

    private func scheduleComponentDependencyPreparation() {
        let document = authoringDocument
        if componentDependencySnapshot?.documentID == document.id,
           componentDependencySnapshot?.revision == document.revision { return }
        if componentDependencyTask != nil,
           componentDependencyRequestedDocumentID == document.id,
           componentDependencyRequestedRevision == document.revision { return }
        componentDependencyTask?.cancel()
        guard componentDependencyRequestID < UInt64.max else { return }
        componentDependencyRequestID += 1
        let requestID = componentDependencyRequestID
        componentDependencyRequestedDocumentID = document.id
        componentDependencyRequestedRevision = document.revision
        isComponentDependencyIndexing = true
        componentDependencyTask = Task(priority: .utility) { @MainActor [weak self] in
            guard let self else { return }
            do {
                let snapshot = try await componentDependencyWorker.build(document: document)
                guard !Task.isCancelled, componentDependencyRequestID == requestID,
                      authoringDocument.id == snapshot.documentID,
                      authoringDocument.revision == snapshot.revision else { return }
                componentDependencySnapshot = snapshot
                isComponentDependencyIndexing = false
            } catch is CancellationError {
                if componentDependencyRequestID == requestID,
                   authoringDocument.id == document.id,
                   authoringDocument.revision == document.revision { isComponentDependencyIndexing = false }
            } catch {
                guard componentDependencyRequestID == requestID,
                      authoringDocument.id == document.id,
                      authoringDocument.revision == document.revision else { return }
                componentDependencySnapshot = nil
                isComponentDependencyIndexing = false
                componentAnnouncement = error.localizedDescription
            }
            if componentDependencyRequestID == requestID {
                componentDependencyTask = nil
                componentDependencyRequestedDocumentID = nil
                componentDependencyRequestedRevision = nil
            }
        }
    }

    func revealImageAsset(_ id: AssetID) -> Bool {
        guard authoringDocument.imageAssets.contains(where: { $0.id == id }) else { return false }
        clearImageAssetFilters()
        selectedAssetID = id
        navigatorTab = .assets
        return true
    }

    /// Quick Open selects the canonical AssetID only long enough to enter the
    /// existing Image insertion command. A rejected command restores the
    /// previous scene selection; no resource path becomes authored content.
    func insertImageAssetFromQuickOpen(_ id: AssetID) -> Bool {
        guard authoringDocument.imageAssets.contains(where: { $0.id == id }) else { return false }
        let previousAssetID = selectedAssetID
        selectedAssetID = id
        guard insertionAvailability(.image).isEnabled else {
            selectedAssetID = previousAssetID
            return false
        }
        let previousRevision = authoringDocument.revision
        performDefaultInsertion(.image, provenance: .accessibility)
        guard authoringDocument.revision != previousRevision else {
            selectedAssetID = previousAssetID
            return false
        }
        return true
    }

    func revealComponentDefinition(_ id: PageID) -> Bool {
        guard componentDefinitions.contains(where: { $0.id == id }) else { return false }
        componentSearchText = ""
        highlightedComponentDefinitionID = id
        navigatorTab = .components
        return true
    }

    /// OD-034: why an instance of `id` cannot be inserted where Insert
    /// Component would place it now (the page or the open definition), using
    /// the insert command's own graph rule; `nil` when it can.
    func componentInsertionUnavailableReason(_ id: PageID) -> String? {
        guard componentDefinitions.contains(where: { $0.id == id }) else { return "The component is unavailable." }
        if id == editingComponentID { return "A component cannot contain itself." }
        return componentInsertionReasons()[id]
    }

    /// SF-0901-007: the Component menu and Components panel ask for every
    /// definition on each refresh. One graph pass answers all of them and is
    /// reused until the document or the open definition changes.
    private var componentInsertionReasonCache: (document: DocumentID, revision: UInt64, page: PageID?, reasons: [PageID: String])?

    private func componentInsertionReasons() -> [PageID: String] {
        let document = authoringDocument, pageID = activeAuthoringPage?.id
        if let cache = componentInsertionReasonCache, cache.document == document.id,
           cache.revision == document.revision, cache.page == pageID { return cache.reasons }
        var reasons: [PageID: String] = [:]
        if let pageID, activeAuthoringPage?.role == .componentDefinition {
            let definitions = document.componentDefinitions
            for (id, violation) in CanonicalComponentGraph(definitions: definitions)
                .insertionViolations(into: pageID, definitions: definitions) {
                reasons[id] = violation.localizedDescription
            }
        }
        componentInsertionReasonCache = (document.id, document.revision, pageID, reasons)
        return reasons
    }

    func insertComponentFromQuickOpen(_ id: PageID) -> Bool {
        guard componentDefinitions.contains(where: { $0.id == id }),
              componentInsertionIsAvailable, componentInsertionUnavailableReason(id) == nil,
              insertionParentID != nil else { return false }
        let previousRevision = authoringDocument.revision
        insertComponent(id)
        return authoringDocument.revision != previousRevision
    }
    var selectedComponent: DocumentNode? {
        selectedCanonicalNodes.count == 1 && selectedCanonicalNodes[0].kind == .component ? selectedCanonicalNodes[0] : nil
    }
    var selectedDefinitionText: DocumentNode? {
        guard editingComponentID != nil, selectedCanonicalNodes.count == 1,
              selectedCanonicalNodes[0].kind == .text else { return nil }
        return selectedCanonicalNodes[0]
    }
    var selectedDefinitionVisibilityChild: DocumentNode? {
        guard let definitionID = editingComponentID, selectedCanonicalNodes.count == 1,
              let node = selectedCanonicalNodes.first,
              CanonicalComponentVisibility.eligibleKinds.contains(node.kind),
              let definition = componentDefinitions.first(where: { $0.id == definitionID }),
              !definition.rootNodeIDs.contains(node.id) else { return nil }
        return node
    }
    var selectedDefinitionChoiceImage: DocumentNode? {
        guard editingComponentID != nil, selectedCanonicalNodes.count == 1,
              selectedCanonicalNodes[0].kind == .image else { return nil }
        return selectedCanonicalNodes[0]
    }
    var selectedDefinitionMediaImage: DocumentNode? { selectedDefinitionChoiceImage }
    var selectedDefinitionActionControl: DocumentNode? {
        guard editingComponentID != nil, selectedCanonicalNodes.count == 1,
              selectedCanonicalNodes[0].kind.isLinkControl else { return nil }
        return selectedCanonicalNodes[0]
    }
    var selectedDefinitionSlotContainer: DocumentNode? {
        guard let definitionID = editingComponentID, selectedCanonicalNodes.count == 1,
              let node = selectedCanonicalNodes.first, CanonicalComponentSlot.supportedKinds.contains(node.kind),
              let definition = componentDefinitions.first(where: { $0.id == definitionID }),
              !definition.rootNodeIDs.contains(node.id) else { return nil }
        return node
    }
    var hasComponentTextInspectorContext: Bool {
        editingComponentID != nil || selectedCanonicalNodes.contains { $0.kind == .component }
    }
    var componentOrganizationDefinition: DocumentPage? {
        let id = editingComponentID ?? selectedComponent.flatMap { CanonicalComponentReference.definitionID(for: $0) }
        return componentDefinitions.first { $0.id == id }
    }
    var componentOrganizationEntries: [CanonicalComponentOrganization.Entry] {
        componentOrganizationDefinition.map { CanonicalComponentOrganization.entries(in: $0) } ?? []
    }
    var componentAuthoredPropertyIdentities: Set<ComponentOverridePropertyIdentity> {
        guard let instance = selectedComponent else { return [] }
        var result = Set<ComponentOverridePropertyIdentity>()
        result.formUnion(CanonicalComponentText.overrides(on: instance).keys.map { .text($0) })
        result.formUnion(CanonicalComponentVisibility.overrides(on: instance).keys.map { .visibility($0) })
        result.formUnion(CanonicalComponentChoice.overrides(on: instance).keys.map { .choice($0) })
        result.formUnion(CanonicalComponentMedia.overrides(on: instance).keys.map { .media($0) })
        result.formUnion(CanonicalComponentAction.overrides(on: instance).keys.map { .action($0) })
        return result
    }
    var selectedPageStructureNode: DocumentNode? {
        guard editingComponentID == nil, selectedCanonicalNodes.count == 1, let node = selectedCanonicalNodes.first,
              node.kind == .section else { return nil }
        return node
    }
    var hasMixedPageStructureSelection: Bool { selectedCanonicalNodes.count > 1 && selectedCanonicalNodes.contains(where: CanonicalPageFlow.isManaged) }
    var hasManagedPageStructureSelection: Bool {
        selectedCanonicalNodes.contains { node in
            CanonicalPageFlow.isManaged(node) || activeAuthoringPage.map { CanonicalPageChrome.ownsFrame(of: node, in: $0) } == true
        }
    }
    var selectedPageChromeOwner: DocumentNode? {
        guard selectedCanonicalNodes.count == 1, let node = selectedCanonicalNodes.first, let page = activeAuthoringPage else { return nil }
        return CanonicalPageChrome.owner(of: node, in: page)
    }
    func revealPageChromeOwner() {
        guard let owner = selectedPageChromeOwner else { return }
        selectLayer(owner.id); _ = selectInspectorTab(.content)
    }
    var hasPageNavigationSelection: Bool { selectedCanonicalNodes.contains(where: CanonicalPageFlow.isNavigationLink) }
    func revealPageNavigationOwner() {
        guard pageEditingIsAvailable, selectedCanonicalNodes.count == 1,
              let child = selectedCanonicalNodes.first, CanonicalPageFlow.isNavigationLink(child),
              let page = activeAuthoringPage,
              let owner = CanonicalPageChrome.navigationOwner(of: child, in: page) else { return }
        selectLayer(owner.id)
        _ = selectInspectorTab(.content)
    }
    /// U3 (owner 11:59, handle-drag lag): the Header/Footer Inspector reads this
    /// several times per body, and each read can lay the whole page out. A
    /// height drag republishes the shell state per tick without changing the
    /// document, so reuse the value while the document, selection, breakpoint
    /// and width are unchanged (array equality is O(1) for unchanged storage).
    private var pageStructureNavigationCache: (document: CanonicalDocument, pageID: PageID, nodeID: NodeID,
        breakpoint: ResponsiveBreakpoint, width: Double, value: PageNavigationSnapshot?)?
    var pageStructureNavigation: PageNavigationSnapshot? {
        guard let node = selectedPageStructureNode, let page = activeAuthoringPage else { return nil }
        let document = authoringDocument, breakpoint = viewportPreset.responsiveBreakpoint
        let width = viewportState.contentBounds.size.width
        if let cache = pageStructureNavigationCache, cache.nodeID == node.id, cache.pageID == page.id,
           cache.breakpoint == breakpoint, cache.width == width, cache.document == document {
            return cache.value
        }
        let surface = CanonicalPageChrome.reference(CanonicalPageChrome.navigationKey, on: node)
            .flatMap { id in page.nodes.first { $0.id == id } } ?? node
        let value = CanonicalPageFlow.navigation(owner: surface, page: page, document: document,
            breakpoint: breakpoint, width: width)
        pageStructureNavigationCache = (document, page.id, node.id, breakpoint, width, value)
        return value
    }
    @discardableResult
    func commitPageStructureHeight(_ nodeID: NodeID, value: Double, scope: LayoutInspectorDraftScope,
                                   identity: DesignInspectorOperationIdentity) -> Bool {
        commitPageStructure(.height(nodeID, value, scope.breakpoint), identity: identity, draftScope: scope)
    }

    @discardableResult
    func commitPageStructure(_ edit: PageStructureEdit, identity: DesignInspectorOperationIdentity,
                             draftScope: LayoutInspectorDraftScope? = nil) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        var succeeded = false
        defer {
            documentSession.diagnostics.recordPageStructureOperation(pageID: identity.pageID, nodeIDs: selectionState.orderedIDs,
                succeeded: succeeded, durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
        }
        if let draftScope, draftScope != layoutInspectorDraftScope || !layoutInspectorHasCurrentScene {
            componentAnnouncement = AuthoringLanguage.staleDraft
            announcementPoster.post(componentAnnouncement)
            return false
        }
        do {
            let command = try PageStructureCommandRegistry().prepare(edit, identity: identity, document: authoringDocument,
                context: transformValidationContext, viewportWidth: viewportState.contentBounds.size.width, breakpoint: viewportPreset.responsiveBreakpoint)
            if case .batch(let commands) = command, commands.isEmpty {
                succeeded = true; componentAnnouncement = "No page structure value changed."
                announcementPoster.post(componentAnnouncement); return true
            }
            _ = try documentSession.execute(command)
            succeeded = true
            componentAnnouncement = "Page structure committed. Canonical identity and geometry intent are preserved."
            announcementPoster.post(componentAnnouncement); scheduleScenePreparation(); return true
        } catch {
            componentAnnouncement = error.localizedDescription; announcementPoster.post(componentAnnouncement); return false
        }
    }
    var componentOverrideConflicts: [ComponentOverrideConflictFinding] {
        guard let instance = selectedComponent else { return [] }
        return (try? CanonicalComponentOverrides.conflicts(instance: instance, document: authoringDocument)) ?? []
    }
    @discardableResult
    func resetComponentOverrideConflicts(instanceID: NodeID, expectedPropertyIDs: [PropertyID],
                                        identity: DesignInspectorOperationIdentity) -> Bool {
        let revision = authoringDocument.revision
        performComponentEdit(.resetOverrideConflicts(instanceID: instanceID, expectedPropertyIDs: expectedPropertyIDs,
            confirmed: true), draftIdentity: identity)
        guard authoringDocument.revision != revision else { return false }
        componentAnnouncement = "Removed \(expectedPropertyIDs.count) affected custom value(s). Missing original data is not restored. Undo restores exact values and identities."
        announcementPoster.post(componentAnnouncement)
        return true
    }
    func revealComponentRecoverySource(instanceID: NodeID, property: ComponentOverridePropertyIdentity?,
                                       identity: DesignInspectorOperationIdentity) {
        guard identity == componentTextDraftIdentity, selectionState.orderedIDs == [instanceID],
              let instance = selectedComponent, instance.id == instanceID,
              let definitionID = CanonicalComponentReference.definitionID(for: instance),
              let definition = componentDefinitions.first(where: { $0.id == definitionID }) else {
            componentAnnouncement = "The original definition is unavailable or the selection changed. Restore the original project data and retry."
            announcementPoster.post(componentAnnouncement); return
        }
        let sourceID: NodeID
        if let property {
            guard let entry = CanonicalComponentOrganization.entries(in: definition).first(where: { $0.id == property }) else {
                componentAnnouncement = "The original binding source is unavailable. No replacement was selected."
                announcementPoster.post(componentAnnouncement); return
            }
            sourceID = entry.sourceNodeID
        } else {
            guard let root = definition.rootNodeIDs.first else { return }; sourceID = root
        }
        guard editComponentDefinition(definitionID) else { return }
        pendingSelectionAfterInsertion = sourceID
        navigatorTab = .layers; inspectorTab = .content; revealInspectorSection(.type)
        componentAnnouncement = "Inspecting original properties. Missing property data must be recovered with Undo or the original saved project; no replacement was selected."
        announcementPoster.post(componentAnnouncement)
    }
    @discardableResult
    func revealComponentPropertySource(instanceID: NodeID, property: ComponentOverridePropertyIdentity,
                                       expectedContext: ResponsiveInspectorEditContext) -> Bool {
        guard expectedContext == responsiveInspectorEditContext, layoutInspectorHasCurrentScene,
              selectionState.orderedIDs == [instanceID], let pageID = effectiveSelectedPageID,
              let destination = ComponentPropertySourceDestination(document: authoringDocument,
                pageID: pageID, instanceID: instanceID, property: property) else {
            componentAnnouncement = "The property source is unavailable or the selection changed. No replacement source was selected."
            announcementPoster.post(componentAnnouncement); return false
        }
        guard editComponentDefinition(destination.definitionID) else { return false }
        guard let definition = componentDefinitions.first(where: { $0.id == destination.definitionID }),
              CanonicalComponentOrganization.entries(in: definition).contains(where: {
                  $0.id == property && $0.sourceNodeID == destination.sourceNodeID
              }) else {
            componentAnnouncement = "The property binding changed. Return to the instance and choose its current source."
            announcementPoster.post(componentAnnouncement); return false
        }
        pendingSelectionAfterInsertion = destination.sourceNodeID
        navigatorTab = .layers
        inspectorTab = .content
        revealInspectorSection(.type)
        componentAnnouncement = "Editing the property on the original component. Linked copies use its default unless changed separately. Back to this copy restores your exact selection."
        announcementPoster.post(componentAnnouncement)
        return true
    }
    @discardableResult
    func commitComponentOrganization(_ edit: ComponentEdit, identity: DesignInspectorOperationIdentity) -> Bool {
        let revision = authoringDocument.revision
        performComponentEdit(edit, draftIdentity: identity)
        return authoringDocument.revision != revision
    }
    var componentTextEditingAvailable: Bool {
        guard selectedCanonicalNodes.count == 1, let node = selectedCanonicalNodes.first else { return false }
        return componentTextDraftIdentity != nil && transformValidationContext.isLifecycleAvailable && transformValidationContext.availableNodeIDs.contains(node.id)
            && !node.selectionBooleanProperty("locked") && !node.selectionBooleanProperty("hidden")
    }
    var componentDefinitionTextDraftingAvailable: Bool {
        guard editingComponentID != nil, selectedCanonicalNodes.count == 1,
              let node = selectedDefinitionText else { return false }
        return transformValidationContext.isLifecycleAvailable
            && !node.selectionBooleanProperty("locked") && !node.selectionBooleanProperty("hidden")
    }
    var componentTextProperties: [ExposedComponentTextProperty] {
        guard let node = selectedComponent, let id = CanonicalComponentReference.definitionID(for: node),
              let definition = componentDefinitions.first(where: { $0.id == id }) else { return [] }
        return CanonicalComponentText.properties(in: definition)
    }
    var componentVisibilityProperties: [ExposedComponentVisibilityProperty] {
        guard let node = selectedComponent, let id = CanonicalComponentReference.definitionID(for: node),
              let definition = componentDefinitions.first(where: { $0.id == id }) else { return [] }
        return CanonicalComponentVisibility.properties(in: definition)
    }
    var componentChoiceProperties: [ExposedComponentChoiceProperty] {
        guard let node = selectedComponent, let id = CanonicalComponentReference.definitionID(for: node),
              let definition = componentDefinitions.first(where: { $0.id == id }) else { return [] }
        return CanonicalComponentChoice.properties(in: definition)
    }
    var componentMediaProperties: [ExposedComponentMediaProperty] {
        guard let node = selectedComponent, let id = CanonicalComponentReference.definitionID(for: node),
              let definition = componentDefinitions.first(where: { $0.id == id }) else { return [] }
        return CanonicalComponentMedia.properties(in: definition)
    }
    var componentActionProperties: [ExposedComponentActionProperty] {
        guard let node = selectedComponent, let id = CanonicalComponentReference.definitionID(for: node),
              let definition = componentDefinitions.first(where: { $0.id == id }) else { return [] }
        return CanonicalComponentAction.properties(in: definition)
    }
    var componentSlotProperties: [ExposedComponentSlotProperty] {
        guard let node = selectedComponent, let id = CanonicalComponentReference.definitionID(for: node),
              let definition = componentDefinitions.first(where: { $0.id == id }) else { return [] }
        return CanonicalComponentSlot.properties(in: definition)
    }
    var componentVisibilityEditingAvailable: Bool {
        guard selectedCanonicalNodes.count == 1, let node = selectedCanonicalNodes.first else { return false }
        return componentTextDraftIdentity != nil && transformValidationContext.isLifecycleAvailable
            && transformValidationContext.availableNodeIDs.contains(node.id)
            && !node.selectionBooleanProperty("locked")
            && (editingComponentID != nil || !node.selectionBooleanProperty("hidden"))
    }
    var componentTextDraftIdentity: DesignInspectorOperationIdentity? {
        ComponentCommandRegistry.draftIdentity(document: authoringDocument,
            pageID: effectiveSelectedPageID, renderer: canvasRenderPlan?.identity)
    }
    var componentTextInspectorKey: String {
        // Canonical publication can precede immutable renderer adoption. A
        // draft must capture the adopted identity, never the intervening plan.
        authoringDocument.id.description + ":" + geometryInspectorSelectionKey
            + ":" + (componentTextDraftIdentity.map { String($0.rendererGeneration) } ?? "adopting")
    }
    @discardableResult
    func commitComponentText(_ edit: ComponentEdit, identity: DesignInspectorOperationIdentity) -> Bool {
        performComponentEdit(edit, draftIdentity: identity)
    }

    /// OD-141 (lane E2U, ADR-0168): which inner copy of a selected copy the
    /// Inspector edits (`steps` empty = the copy itself). View state only
    /// (ADR-0087): never saved or undone; a scope for another copy is ignored.
    struct ComponentOverrideScope: Equatable, Sendable {
        let instanceID: NodeID
        let steps: [NodeID]
    }
    @Published var componentOverrideScope: ComponentOverrideScope?

    func componentOverrideSteps(for instanceID: NodeID) -> [NodeID] {
        guard let scope = componentOverrideScope, scope.instanceID == instanceID else { return [] }
        return scope.steps
    }

    /// OD-141 (lane E2U): Layers › inner component row and the Inspector
    /// breadcrumb. Selects the outer copy when needed (the inner copy is
    /// virtual, ADR-0018) and opens its Properties at that inner copy.
    func editInnerComponent(_ steps: [NodeID], of instanceID: NodeID) {
        if selectionState.orderedIDs != [instanceID] { selectLayer(instanceID) }
        componentOverrideScope = .init(instanceID: instanceID, steps: steps)
        revealInspectorSection(.type)
    }

    // MARK: Lane E2U — per-instance Fill / Border & Corners / Shadow & Effects (ADR-0168 §B)

    private var presentedComponentRootCache: (documentID: DocumentID, revision: UInt64, pageID: PageID,
                                              instanceID: NodeID, root: DocumentNode?)?

    /// The selected copy's outer element as the canvas shows it (variant and
    /// this copy's appearance applied); cached per revision.
    var presentedSelectedComponentRoot: DocumentNode? {
        guard let instance = selectedComponent, let pageID = effectiveSelectedPageID else { return nil }
        let document = authoringDocument
        if let cache = presentedComponentRootCache, cache.documentID == document.id, cache.revision == document.revision,
           cache.pageID == pageID, cache.instanceID == instance.id {
            return cache.root
        }
        var root: DocumentNode?
        if let page = document.pages.first(where: { $0.id == pageID }),
           let resolved = try? ComponentGraphResolver.resolvedPage(page, in: document, breakpoint: .desktop) {
            root = resolved.nodes.first { $0.id == instance.id }
        }
        presentedComponentRootCache = (document.id, document.revision, pageID, instance.id, root)
        return root
    }

    /// The selected copy's definition root ("the original").
    var selectedComponentDefinitionRoot: DocumentNode? {
        guard let instance = selectedComponent, let id = CanonicalComponentReference.definitionID(for: instance),
              let definition = componentDefinitions.first(where: { $0.id == id }),
              let rootID = definition.rootNodeIDs.first else { return nil }
        return definition.nodes.first { $0.id == rootID }
    }

    /// Why the selected copy's appearance can't be changed now, or nil.
    var instanceAppearanceUnavailableReason: String? {
        guard let instance = selectedComponent else { return "Select a component copy." }
        guard transformValidationContext.isLifecycleAvailable else { return "Appearance editing is unavailable right now." }
        guard variantEditingTarget == nil else { return "Finish editing the variant first." }
        guard !instance.selectionBooleanProperty("locked"), !instance.selectionBooleanProperty("hidden") else {
            return "Unlock and show this copy to change its appearance."
        }
        return nil
    }

    /// R11-F3 (lane E3U, E1 §B3): why the selected copy's `group` is read-only
    /// because its original's outer element can't show it, or nil. Reset to
    /// Original stays available so a stored, undrawn value can be cleared.
    func instanceAppearanceGroupUnavailableReason(_ group: CanonicalInstanceAppearance.Group) -> String? {
        guard let root = selectedComponentDefinitionRoot else { return nil }
        return InstanceAppearanceAvailability.unsupportedReason(group, rootKind: root.kind)
    }

    /// One edit (`values` = the whole group as edited on the presented root)
    /// or Reset to original (`values == nil`) of the selected copy's `group`;
    /// one undo entry. Values equal to the original reset the group.
    @discardableResult
    func commitInstanceAppearance(_ group: CanonicalInstanceAppearance.Group, values: [String: PropertyValue]?) -> Bool {
        if let reason = instanceAppearanceUnavailableReason {
            componentAnnouncement = reason + " Nothing changed."
            announcementPoster.post(componentAnnouncement)
            return false
        }
        guard let instance = selectedComponent, let pageID = effectiveSelectedPageID else { return false }
        let command: DocumentCommand?
        if let values {
            if let reason = instanceAppearanceGroupUnavailableReason(group) {
                componentAnnouncement = reason + " Nothing changed."
                announcementPoster.post(componentAnnouncement)
                return false
            }
            guard let root = selectedComponentDefinitionRoot else { return false }
            command = CanonicalInstanceAppearance.editCommand(group, values: values, definitionRoot: root,
                                                              instance: instance, pageID: pageID)
        } else {
            command = CanonicalInstanceAppearance.resetCommand(group, instance: instance, pageID: pageID)
        }
        guard let command else {
            componentAnnouncement = "No \(group.title.lowercased()) value changed"
            announcementPoster.post(componentAnnouncement)
            return true
        }
        do {
            _ = try documentSession.execute(command)
            scheduleScenePreparation()
            componentAnnouncement = values == nil ? "\(group.title) uses the original again on this copy"
                : "\(group.title) changed on this copy only"
        } catch {
            componentAnnouncement = error.localizedDescription
            announcementPoster.post(componentAnnouncement)
            return false
        }
        announcementPoster.post(componentAnnouncement)
        return true
    }
    func commitComponentVisibility(_ edit: ComponentEdit, identity: DesignInspectorOperationIdentity) {
        performComponentEdit(edit, draftIdentity: identity)
    }
    func commitComponentChoice(_ edit: ComponentEdit, identity: DesignInspectorOperationIdentity) {
        performComponentEdit(edit, draftIdentity: identity)
    }
    func commitComponentMedia(_ edit: ComponentEdit, identity: DesignInspectorOperationIdentity) {
        performComponentEdit(edit, draftIdentity: identity)
    }
    @discardableResult
    func commitComponentAction(_ edit: ComponentEdit, identity: DesignInspectorOperationIdentity) -> Bool {
        let revision = authoringDocument.revision
        performComponentEdit(edit, draftIdentity: identity)
        return authoringDocument.revision != revision
    }
    @discardableResult
    func commitComponentSlot(_ edit: ComponentEdit, identity: DesignInspectorOperationIdentity) -> Bool {
        let revision = authoringDocument.revision
        performComponentEdit(edit, draftIdentity: identity)
        return authoringDocument.revision != revision
    }
    func editComponentSlotFallback(_ propertyID: ComponentSlotPropertyID, instanceID: NodeID,
                                   identity: DesignInspectorOperationIdentity) {
        guard componentTextEditingAvailable, componentTextDraftIdentity == identity,
              let instance = selectedComponent, instance.id == instanceID,
              let definitionID = CanonicalComponentReference.definitionID(for: instance),
              let slot = componentSlotProperties.first(where: { $0.id == propertyID }) else {
            componentAnnouncement = "The slot context changed. Select the current instance and try again."
            announcementPoster.post(componentAnnouncement)
            return
        }
        editComponentDefinition(definitionID)
        pendingSelectionAfterInsertion = slot.sourceNodeID
        _ = selectInspectorTab(.content)
        componentAnnouncement = "Editing default contents on the original component; linked copies use these contents. Back to this copy restores your selection."
        announcementPoster.post(componentAnnouncement)
    }
    var canCreateComponent: Bool {
        componentCreationUnavailableReason == nil
    }
    var componentCreationUnavailableReason: String? {
        guard editingComponentID == nil else { return "Return to the page before creating a component." }
        guard pageEditingIsAvailable, componentTextDraftIdentity != nil else { return "Wait for the current document and canvas to finish adopting." }
        guard selectedCanonicalNodes.count == 1, let node = selectedCanonicalNodes.first,
              let page = activeAuthoringPage else { return "Select one authored Frame, Section, Stack or Grid." }
        guard !node.selectionBooleanProperty("locked"), !node.selectionBooleanProperty("hidden"),
              transformValidationContext.availableNodeIDs.contains(node.id) else { return "Select an unlocked, available container." }
        do {
            _ = try ComponentCommandRegistry.creationSourceIDs(node.id, page: page, document: authoringDocument)
            return nil
        } catch { return error.localizedDescription }
    }
    /// OD-034: instances of `id` inside other definitions.
    func componentNestedUsageCount(_ id: PageID) -> Int {
        authoringDocument.componentDefinitions.filter { $0.id != id }.reduce(0) { total, definition in
            total + definition.nodes.filter { CanonicalComponentReference.definitionID(for: $0) == id }.count
        }
    }
    /// Names of existing definitions, in the given order (missing ones skipped).
    func componentDefinitionNames(_ ids: [PageID]) -> [String] {
        guard !ids.isEmpty else { return [] }
        let names = Dictionary(componentDefinitions.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { names[$0] }
    }
    func componentUsageCount(_ id: PageID) -> Int {
        authoringDocument.websitePages.reduce(0) { total, page in
            total + page.nodes.filter { CanonicalComponentReference.definitionID(for: $0) == id }.count
        }
    }
    func createComponent() {
        guard let id = selectionState.primaryID else { return }
        performComponentEdit(.create(id))
    }
    @discardableResult
    func createComponent(named name: String, nodeID: NodeID, identity: DesignInspectorOperationIdentity) -> Bool {
        performComponentEdit(.createNamed(nodeID, name: name), draftIdentity: identity)
    }
    func insertComponent(_ id: PageID) {
        if let unavailable = componentInsertionUnavailableReason(id) {
            componentAnnouncement = unavailable
            announcementPoster.post(unavailable)
            return
        }
        guard let definition = componentDefinitions.first(where: { $0.id == id }),
              let rootID = definition.rootNodeIDs.first,
              let root = definition.nodes.first(where: { $0.id == rootID }),
              let geometry = root.insertionGeometry, let parent = insertionParentID else { return }
        var parentFrame = activeAuthoringPage?.resolvedStructuralGeometry(
            breakpoint: viewportPreset.responsiveBreakpoint)[parent]?.frame
        // OD-018: a parent inside a copy's slot contents stores slot-local
        // geometry; place against the world frame the canvas shows.
        if let page = activeAuthoringPage, let frame = parentFrame,
           let offset = CanonicalSlotGeometry.offsets(in: page, document: authoringDocument,
                                                      breakpoint: viewportPreset.responsiveBreakpoint)[parent] {
            parentFrame = .init(origin: .init(x: frame.origin.x + offset.dx, y: frame.origin.y + offset.dy), size: frame.size)
        }
        guard let placement = ComponentGraphResolver.insertionGeometry(source: geometry,
            parentFrame: parentFrame, artboard: viewportState.contentBounds) else {
            componentAnnouncement = "The selected container has no visible insertion area. Reveal it or choose another parent."
            return
        }
        performComponentEdit(.insert(definitionID: id, parentID: parent, geometry: placement))
    }
    func detachComponent() {
        guard let id = selectedComponent?.id else { return }
        performComponentEdit(.detach(id))
    }

    // MARK: OD-018 slot contents of the selected copy

    /// The selected copy's state for `slot`, or nil when no copy is selected.
    func selectedComponentSlotState(_ slot: ComponentSlotPropertyID) -> CanonicalSlotState? {
        guard let instance = selectedComponent, let page = activeAuthoringPage else { return nil }
        return CanonicalComponentSlot.state(of: slot, on: instance,
            nodesByID: Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) }))
    }

    /// OD-018: the single selected object is (inside) a copy's own slot contents.
    var selectionIsSlotContent: Bool {
        guard selectedCanonicalNodes.count == 1, let node = selectedCanonicalNodes.first,
              let page = activeAuthoringPage else { return false }
        return slotContentLabels(on: page)[node.id] != nil
    }

    /// OD-018: the selected object when it is a top-level item of a copy's
    /// slot: its slot, owner and position among the slot's items.
    struct SelectedSlotItem: Equatable {
        let nodeID: NodeID
        let ownerName: String
        let slotLabel: String
        let position: Int
        let count: Int
    }
    var selectedSlotItem: SelectedSlotItem? {
        guard selectedCanonicalNodes.count == 1, let node = selectedCanonicalNodes.first,
              let slotID = CanonicalComponentSlot.suppliedSlotID(node), case .node(let ownerID) = node.parent,
              let page = activeAuthoringPage else { return nil }
        let byID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
        guard let owner = byID[ownerID], owner.kind == .component,
              let items = CanonicalComponentSlot.suppliedRoots(of: owner, nodesByID: byID)[slotID],
              let position = items.firstIndex(where: { $0.id == node.id }) else { return nil }
        let label = CanonicalComponentReference.definitionID(for: owner)
            .flatMap { id in componentDefinitions.first { $0.id == id } }
            .flatMap { CanonicalComponentSlot.properties(in: $0).first { $0.id == slotID }?.label } ?? "Removed slot"
        return .init(nodeID: node.id, ownerName: owner.name, slotLabel: label, position: position, count: items.count)
    }

    /// Selects the copy that owns a top-level slot item.
    func selectSlotItemOwner(_ itemID: NodeID) {
        guard let page = activeAuthoringPage, let item = page.nodes.first(where: { $0.id == itemID }),
              case .node(let ownerID) = item.parent else { return }
        selectLayer(ownerID)
    }

    /// C7 (SF-1101-002, ADR-0066): the page interactions overview selects the
    /// object an interaction belongs to and says whether that worked. The
    /// announcement names no authored content.
    @discardableResult
    func revealInteractionObject(_ id: NodeID) -> Bool {
        selectLayer(id)
        let selected = selectionState.orderedIDs == [id]
        lastDesignInspectorAnnouncement = selected ? "Selected the object with this interaction."
            : "This object cannot be selected now. It may be locked, hidden or inside a component; check Layers."
        announcementPoster.post(lastDesignInspectorAnnouncement)
        return selected
    }

    /// OD-018: "Content of Card" for every object inside a copy's own slot
    /// contents on the active page (Layers caption, Inspector context).
    /// One pass per document revision and page.
    func slotContentLabel(_ id: NodeID) -> String? {
        guard let page = activeAuthoringPage else { return nil }
        return slotContentLabels(on: page)[id]
    }
    private var slotContentLabelCache: (document: DocumentID, revision: UInt64, page: PageID, labels: [NodeID: String])?
    private func slotContentLabels(on page: DocumentPage) -> [NodeID: String] {
        let document = authoringDocument
        if let cache = slotContentLabelCache, cache.document == document.id, cache.revision == document.revision,
           cache.page == page.id { return cache.labels }
        var labels: [NodeID: String] = [:]
        if page.nodes.contains(where: { $0.kind == .component && !$0.childIDs.isEmpty }) {
            let byID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
            for owner in page.nodes where owner.kind == .component && !owner.childIDs.isEmpty {
                let slots = CanonicalComponentReference.definitionID(for: owner)
                    .flatMap { id in document.componentDefinitions.first { $0.id == id } }
                    .map(CanonicalComponentSlot.properties) ?? []
                for (slotID, roots) in CanonicalComponentSlot.suppliedRoots(of: owner, nodesByID: byID) {
                    let label = "\(slots.first { $0.id == slotID }?.label ?? "Removed slot") of \(owner.name)"
                    var pending = roots.map(\.id)
                    while let id = pending.popLast() {
                        guard labels[id] == nil, let node = byID[id] else { continue }
                        labels[id] = label
                        if node.kind != .component { pending += node.childIDs }
                    }
                }
            }
        }
        slotContentLabelCache = (document.id, document.revision, page.id, labels)
        return labels
    }

    /// One slot action on the selected copy (Customize, Make Empty, Use
    /// Default, Add Frame/Text); the result is announced.
    @discardableResult
    func performSlotEdit(_ edit: ComponentEdit) -> Bool {
        // One announcement per edit: the specific result replaces the generic
        // commit text instead of following it (VoiceOver would read both).
        let announcement: String
        switch edit {
        case .customizeSlot: announcement = "This copy now has its own slot contents, starting from the defaults."
        case .makeSlotEmpty: announcement = "This copy's slot is now empty."
        case .useSlotDefault: announcement = "This copy uses the slot's default contents again."
        case .addToSlot: announcement = "Added to this copy's slot."
        case .moveSlotItem(_, let offset): announcement = offset < 0 ? "Slot item moved up." : "Slot item moved down."
        default: return false
        }
        return performComponentEdit(edit, successAnnouncement: announcement)
    }

    /// Same registry validation as the commit, for enabling a slot action.
    /// The registry validates the whole candidate project, so results are
    /// cached per revision, scene and selection: a redraw of the Inspector
    /// never repeats that work (SF-0903-007).
    func slotEditAvailability(_ edit: ComponentEdit) -> TransformAvailability {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            return .disabled("Wait for the current canvas before editing slot contents.")
        }
        let document = authoringDocument
        let context = transformValidationContext
        let key = SlotAvailabilityKey(document: document.id, revision: document.revision, page: pageID,
                                      sceneGeneration: plan.identity.sceneGeneration,
                                      selection: context.selectedNodeIDs, lifecycleAvailable: context.isLifecycleAvailable,
                                      lifecycleReason: context.lifecycleDisabledReason, edit: String(describing: edit))
        if let cached = slotAvailabilityCache[key] { return cached }
        let result: TransformAvailability
        do {
            _ = try ComponentCommandRegistry().prepare(edit, identity: .init(
                documentID: document.id, pageID: pageID, revision: document.revision,
                sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration),
                in: document, context: context)
            result = .enabled
        } catch { result = .disabled(error.localizedDescription) }
        if slotAvailabilityCache.keys.contains(where: { !$0.sameState(as: key) }) { slotAvailabilityCache.removeAll() }
        slotAvailabilityCache[key] = result
        return result
    }

    private struct SlotAvailabilityKey: Hashable {
        let document: DocumentID
        let revision: UInt64
        let page: PageID
        let sceneGeneration: UInt64
        let selection: [NodeID]
        let lifecycleAvailable: Bool
        let lifecycleReason: String?
        let edit: String

        func sameState(as other: Self) -> Bool {
            document == other.document && revision == other.revision && page == other.page
                && sceneGeneration == other.sceneGeneration && selection == other.selection
                && lifecycleAvailable == other.lifecycleAvailable && lifecycleReason == other.lifecycleReason
        }
    }
    private var slotAvailabilityCache: [SlotAvailabilityKey: TransformAvailability] = [:]

    func duplicateComponentDefinition(_ id: PageID) {
        guard prepareForWorkspaceAction(.context, requiresCleanEditors: true) else { return }
        performComponentEdit(.duplicateDefinition(id))
    }

    func deleteComponent(_ id: PageID, detachUses: Bool) {
        performComponentEdit(.delete(definitionID: id, detachUses: detachUses))
    }
    @discardableResult
    func renameComponent(_ id: PageID, to name: String,
                         expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        if let expectedContext,
           (expectedContext != responsiveInspectorEditContext || !layoutInspectorHasCurrentScene) {
            componentAnnouncement = "The component rename is stale. Cancel and reopen Rename; the definition and linked instances are unchanged."
            announcementPoster.post(componentAnnouncement); return false
        }
        return performComponentEdit(.rename(definitionID: id, name: name))
    }
    @discardableResult
    private func performComponentEdit(_ edit: ComponentEdit, draftIdentity: DesignInspectorOperationIdentity? = nil,
                                      successAnnouncement: String? = nil) -> Bool {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else { return false }
        let started = DispatchTime.now().uptimeNanoseconds
        var succeeded = false
        defer {
            let duration = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
            if case .setUsageNotes(let definitionID, _, let draft) = edit {
                documentSession.diagnostics.recordComponentUsageNotesOperation(definitionID: definitionID,
                    command: draft == nil ? .removeProperty : .setProperty,
                    result: succeeded ? .success : .failure, durationMilliseconds: duration)
            } else {
                documentSession.diagnostics.recordComponentOperation(pageID: pageID,
                    nodeIDs: selectionState.orderedIDs, succeeded: succeeded, durationMilliseconds: duration,
                    slotOperation: edit.isSlotEdit)
            }
        }
        do {
            let prepared = try ComponentCommandRegistry().prepare(edit, identity: draftIdentity ?? .init(
                documentID: authoringDocument.id, pageID: pageID, revision: authoringDocument.revision,
                sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration),
                in: authoringDocument, context: transformValidationContext)
            if case .batch(let commands) = prepared.command, commands.isEmpty {
                succeeded = true
                componentAnnouncement = "No component value changed"
                announcementPoster.post(componentAnnouncement)
                return true
            }
            _ = try documentSession.execute(prepared.command)
            succeeded = true
            pendingSelectionAfterInsertion = prepared.selectedNodeID
            scheduleScenePreparation()
            if case .setUsageNotes = edit { componentAnnouncement = "Usage notes saved." }
            else { componentAnnouncement = successAnnouncement ?? "Component change committed" }
        } catch { componentAnnouncement = error.localizedDescription }
        announcementPoster.post(componentAnnouncement)
        return succeeded
    }
    var componentReturnActionTitle: String {
        guard let context = componentReturnContext,
              context.resolve(in: authoringDocument)?.reason == .restored,
              context.returnsToInstance else { return "Return to Page" }
        return AuthoringLanguage.backToCopy
    }
    @discardableResult
    func editComponentDefinition(_ id: PageID) -> Bool {
        guard prepareForWorkspaceAction(.context) else { return false }
        if let current = editingComponentID, current != id { return adoptInnerComponentDefinition(id) }
        return adoptComponentDefinition(id)
    }

    /// OD-034: Edit Original on an inner instance while a definition is open
    /// opens the inner definition in place. Return keeps the original page
    /// and selection from when definition editing began.
    @discardableResult
    private func adoptInnerComponentDefinition(_ id: PageID) -> Bool {
        guard let definition = componentDefinitions.first(where: { $0.id == id }),
              componentReturnContext != nil else { return false }
        editingComponentID = id
        adoptSelectedPage(id)
        pendingSelectionAfterInsertion = definition.rootNodeIDs.first
        componentAnnouncement = "Editing \(definition.name); changes update every linked copy, including copies inside other components"
        return true
    }
    @discardableResult
    private func adoptComponentDefinition(_ id: PageID) -> Bool {
        guard let definition = componentDefinitions.first(where: { $0.id == id }),
              let pageID = effectiveSelectedPageID, editingComponentID == nil,
              let context = ComponentDefinitionReturnContext(document: authoringDocument,
                  pageID: pageID, selection: selectionState) else { return false }
        componentReturnContext = context
        editingComponentID = id
        adoptSelectedPage(id)
        pendingSelectionAfterInsertion = definition.rootNodeIDs.first
        componentAnnouncement = "Editing component definition; changes update linked instances"
        return true
    }
    func exitComponentDefinition() {
        guard prepareForWorkspaceAction(.context) else { return }
        guard let context = componentReturnContext else { return }
        editingComponentID = nil
        componentReturnContext = nil
        pendingAssetUsageReveal = nil
        pendingSelectionAfterInsertion = nil
        guard let destination = context.resolve(in: authoringDocument) else {
            componentAnnouncement = "The document changed; the previous component selection was not restored."
            announcementPoster.post(componentAnnouncement)
            return
        }
        adoptSelectedPage(destination.pageID)
        // Reuse identity-checked scene adoption, including ordered IDs/primary
        // and Layers inspection of hidden nodes, rather than inventing a target.
        pendingSelectionAfterInspectorEdit = destination.selection
        switch destination.reason {
        case .restored: componentAnnouncement = context.returnsToInstance
            ? "Back to this copy; its custom values are unchanged."
            : "Returned to the original page and selection."
        case .selectionUnavailable: componentAnnouncement = "Returned to the original page. The previous selection is no longer available."
        case .pageUnavailable: componentAnnouncement = "The original page is unavailable. Returned to an existing page without selecting a substitute."
        }
        announcementPoster.post(componentAnnouncement)
    }

    // MARK: ADR-0165 shared site header and footer (lane C3b, S4 steps 7-8)

    /// The open Header & Footer confirmation or promote sheet (editor-only).
    @Published var siteChromeSheet: SiteChromeSheetRequest?
    /// The last mode-change result or refusal (shown in the sheets, announced).
    @Published private(set) var siteChromeStatus = ""
    /// D2: the one-time "N pages have the same header" hint; nil once dismissed.
    @Published private(set) var siteChromeHint: SiteChromeHint?

    /// The active page as the canvas shows it (shared Header/Footer spliced in).
    private var activeDisplayedPage: DocumentPage? {
        activeAuthoringPage.map { SiteChromeProjection.composed($0, in: authoringDocument) }
    }

    var siteChromeGraphID: PageID? { CanonicalSiteChrome.graph(in: authoringDocument)?.id }

    /// The shared role of the first shared object in `ids` on the active page
    /// (nil in Edit Site Header, while a component definition is open, or
    /// when the page shows no shared object).
    func sharedChromeRole(of ids: [NodeID]) -> PageFlowRole? {
        guard editingComponentID == nil, !editingSiteChrome, !ids.isEmpty,
              let page = activeAuthoringPage else { return nil }
        let document = authoringDocument
        guard CanonicalSiteChrome.graph(in: document) != nil else { return nil }
        for id in ids {
            if let role = EditingGraphResolver.sharedRole(of: id, on: page, in: document) { return role }
        }
        return nil
    }

    var selectedSharedChromeRole: PageFlowRole? { sharedChromeRole(of: selectionState.orderedIDs) }

    func siteChromeUsageCount(_ role: PageFlowRole) -> Int {
        CanonicalSiteChrome.usage(authoringDocument)[role]?.count ?? 0
    }

    /// "Site header · used on N pages · edits change every page" while shared objects are selected.
    var siteChromeBannerText: String? {
        guard let role = selectedSharedChromeRole else { return nil }
        return EditingGraphResolver.bannerText(role, usedOn: siteChromeUsageCount(role))
    }

    private func sharedChromeDirectManipulationRefusal(_ ids: [NodeID]) -> String? {
        guard let role = sharedChromeRole(of: ids) else { return nil }
        return EditingGraphResolver.sharedDirectManipulationMessage(role, usedOn: siteChromeUsageCount(role))
    }

    /// Edit Site Header (D4 first slice): the site chrome graph becomes the
    /// active page and its `role` section is selected; Done returns.
    @discardableResult
    func editSiteChrome(selecting role: PageFlowRole = .header) -> Bool {
        guard editingComponentID == nil, let graphID = siteChromeGraphID,
              prepareForWorkspaceAction(.context) else { return false }
        if !editingSiteChrome {
            siteChromeReturnPageID = effectiveSelectedPageID
            editingSiteChrome = true
        }
        adoptSelectedPage(graphID)
        let document = authoringDocument
        let other: PageFlowRole = role == .footer ? .header : .footer
        pendingSelectionAfterInsertion = (CanonicalSiteChrome.siteRoot(role, in: document)
            ?? CanonicalSiteChrome.siteRoot(other, in: document))?.id
        siteChromeStatus = "Editing the site header and footer. Changes update every page that uses them."
        announcementPoster.post(siteChromeStatus)
        return true
    }

    func exitSiteChromeEditing() {
        guard editingSiteChrome, prepareForWorkspaceAction(.context) else { return }
        let destination = siteChromeReturnPageID
        editingSiteChrome = false
        siteChromeReturnPageID = nil
        pendingSelectionAfterInsertion = nil
        if let destination, pages.contains(where: { $0.id == destination }) {
            adoptSelectedPage(destination)
        } else if let first = pages.first?.id {
            adoptSelectedPage(first)
        }
        siteChromeStatus = "Returned to the page."
        announcementPoster.post(siteChromeStatus)
    }

    /// One Header & Footer mode change (Make site, Use site, Detach, None,
    /// Delete site) as ONE undoable transaction (ADR-0165). `revision` makes
    /// a sheet opened at an older revision fail as stale instead of guessing.
    @discardableResult
    func performSiteChromeEdit(_ edit: SiteChromeEdit, revision: UInt64? = nil) -> Bool {
        guard editingComponentID == nil, pageEditingIsAvailable,
              prepareForWorkspaceAction(.context, requiresCleanEditors: true) else {
            siteChromeStatus = "Finish the current edit, then try again. Nothing changed."
            announcementPoster.post(siteChromeStatus)
            return false
        }
        let document = authoringDocument
        do {
            let prepared = try SiteChromeCommandRegistry().prepare(edit, document: document,
                                                                   revision: revision ?? document.revision)
            pendingSelectionAfterInspectorEdit = selectionState
            do { _ = try documentSession.execute(prepared.command) }
            catch { pendingSelectionAfterInspectorEdit = nil; throw error }
            let count = prepared.affectedPageIDs.count
            siteChromeStatus = "\(prepared.title): \(count) \(count == 1 ? "page" : "pages") changed."
            announcementPoster.post(siteChromeStatus)
            return true
        } catch {
            siteChromeStatus = error.localizedDescription
            announcementPoster.post(siteChromeStatus)
            return false
        }
    }

    /// A picker choice in Inspector › Page › Header & Footer.
    /// Returns false when nothing was done or the choice was refused (R7-F14).
    @discardableResult
    func chooseSiteChromeMode(_ choice: SiteChromeModeChoice, role: PageFlowRole, pageID: PageID) -> Bool {
        guard let page = authoringDocument.pages.first(where: { $0.id == pageID }) else { return false }
        let document = authoringDocument
        switch SiteChromeModeAction.resolve(from: CanonicalSiteChrome.mode(role, page: page, document: document),
                                            to: choice, role: role, pageID: pageID,
                                            hasSite: CanonicalSiteChrome.siteRoot(role, in: document) != nil) {
        case .nothing: return false
        case .perform(let edit): performSiteChromeEdit(edit)
        case .confirm(let kind): presentSiteChromeSheet(kind)
        case .refuse(let reason):
            siteChromeStatus = reason
            announcementPoster.post(siteChromeStatus)
            return false
        }
        return true
    }

    func presentSiteChromeSheet(_ kind: SiteChromeSheetKind) {
        guard editingComponentID == nil else { return }
        let document = authoringDocument
        siteChromeStatus = ""
        var request = SiteChromeSheetRequest(kind: kind, documentID: document.id, revision: document.revision)
        if case .promote(let role, let source) = kind {
            request.promoteCandidates = SiteChromePromotePlan.candidates(role, source: source, document: document)
            if CanonicalSiteChrome.siteRoot(role, in: document) != nil {
                request.siteUsageCount = CanonicalSiteChrome.usage(document)[role]?.count ?? 0
            }
        }
        siteChromeSheet = request
    }

    func dismissSiteChromeHint() {
        guard let hint = siteChromeHint else { return }
        UserDefaults.standard.set(true, forKey: SiteChromeHintPolicy.defaultsKey(hint.documentID))
        siteChromeHint = nil
    }

    func reviewSiteChromeHint() {
        guard let hint = siteChromeHint else { return }
        dismissSiteChromeHint()
        presentSiteChromeSheet(.promote(hint.role, from: hint.sourcePageID))
    }

    /// D2: computed once when a document opens (bounded; never in UI-test launches).
    private func refreshSiteChromeHint(for document: CanonicalDocument) {
        guard DebugTestComposition.current().boolValue(after: "-SiteForgeUITestMode") != true,
              !UserDefaults.standard.bool(forKey: SiteChromeHintPolicy.defaultsKey(document.id)) else {
            siteChromeHint = nil
            return
        }
        siteChromeHint = SiteChromeHintPolicy.hint(for: document)
    }

    // MARK: SF-0807 asset dependencies

    /// One reference index for the current authoring document. The Assets
    /// list asks for every row on each render; building the index once per
    /// revision and looking each asset up keeps large libraries responsive
    /// (SF-0807-007), and Uses, Reveal Usage, Replace Asset Everywhere and
    /// Delete all read the same uses, collection items included (SF-0807-003).
    private var imageAssetReferenceCache: (key: String, index: ImageAssetReferenceIndex)?

    func imageAssetReferenceIndex() -> ImageAssetReferenceIndex {
        let document = authoringDocument
        // The authoring document of a variant has the project's identity and
        // revision, so the open definition and variant are part of the key.
        let key = "\(document.id):\(document.revision):\(editingComponentID?.description ?? "-"):\(String(describing: variantEditingTarget))"
        if let cache = imageAssetReferenceCache, cache.key == key { return cache.index }
        let index = ImageAssetReferenceIndex(document: document)
        imageAssetReferenceCache = (key, index)
        return index
    }

    /// Every use of an asset, for the Uses list (SF-0807-001/003).
    func imageAssetReferences(_ assetID: AssetID) -> [ImageAssetReference] {
        imageAssetReferenceIndex().references(to: assetID)
    }

    /// The Uses menu title of one use; a collection item use names its
    /// collection and item, so two item uses can be told apart.
    func imageAssetReferenceTitle(_ reference: ImageAssetReference) -> String {
        // OD-080 part A (lane E2U): a field default is a use without an item.
        if reference.kind == .collectionItem, reference.itemID == nil, let collectionID = reference.collectionID,
           let collection = documentSession.document.collections.first(where: { $0.id == collectionID }) {
            return "\(reference.kind.rawValue): \(collection.name) \u{203A} field default"
        }
        guard reference.kind == .collectionItem, let collectionID = reference.collectionID, let itemID = reference.itemID,
              let collection = documentSession.document.collections.first(where: { $0.id == collectionID }),
              let item = collection.items.first(where: { $0.id == itemID }) else { return reference.kind.rawValue }
        return "\(reference.kind.rawValue): \(collection.name) › \(CollectionEditing.displayTitle(item, in: collection))"
    }

    /// OD-035: opens Collections on the item whose image field uses the asset.
    private func revealCollectionItemImageUse(_ reference: ImageAssetReference) {
        // OD-080 part A (lane E2U): a field default (no item) opens the Fields pane.
        if reference.itemID == nil, let collectionID = reference.collectionID,
           documentSession.document.collections.contains(where: { $0.id == collectionID }) {
            presentCollectionsEditor(revealing: (collectionID: collectionID, itemID: nil))
            guard isCollectionsEditorPresented else { return }
            collectionsEditorRevealPane = .fields
            lastAssetAnnouncement = "Opened the collection's fields; a field default uses this image."
            announcementPoster.post(lastAssetAnnouncement)
            return
        }
        guard let collectionID = reference.collectionID, let itemID = reference.itemID,
              documentSession.document.collections.contains(where: { collection in
                  collection.id == collectionID && collection.items.contains { $0.id == itemID }
              }) else {
            lastAssetAnnouncement = "This use no longer exists."
            announcementPoster.post(lastAssetAnnouncement); return
        }
        presentCollectionsEditor(revealing: (collectionID: collectionID, itemID: itemID))
        guard isCollectionsEditorPresented else { return }
        lastAssetAnnouncement = "Opened the collection item that uses this image in Collections."
        announcementPoster.post(lastAssetAnnouncement)
    }

    /// Reveals one specific use (Reveal Usage reveals the first).
    func revealImageAssetReference(_ reference: ImageAssetReference) {
        guard prepareForWorkspaceAction(.context) else { return }
        if reference.kind == .favicon || reference.kind == .socialImage { presentWebsiteSettings(); return }
        if reference.kind == .collectionItem { revealCollectionItemImageUse(reference); return }
        guard let pageID = reference.pageID, let nodeID = reference.nodeID,
              let page = authoringDocument.pages.first(where: { $0.id == pageID }),
              page.nodes.contains(where: { $0.id == nodeID }) else {
            lastAssetAnnouncement = "This use no longer exists."
            announcementPoster.post(lastAssetAnnouncement); return
        }
        if let editingComponentID, editingComponentID != pageID {
            lastAssetAnnouncement = "Return to the page before opening another asset reference. No selection changed."
            announcementPoster.post(lastAssetAnnouncement); return
        }
        if page.role == .componentDefinition && editingComponentID == nil { editComponentDefinition(pageID) }
        else if effectiveSelectedPageID != pageID { selectPage(pageID) }
        navigatorTab = .layers
        performSelectionCommand(.clear, provenance: .layersNavigator)
        pendingSelectionAfterInsertion = nil
        pendingAssetUsageReveal = (authoringDocument.id, pageID, nodeID)
        scheduleScenePreparation()
        lastAssetAnnouncement = "Opened \(reference.kind.rawValue.lowercased()) use in Layers."
        announcementPoster.post(lastAssetAnnouncement)
    }

    /// SF-0807-002: every use of `source` takes `target` instead, in one undoable step.
    @discardableResult
    func useOtherImageAsset(instead source: AssetID, target: AssetID) -> Bool {
        guard prepareForWorkspaceAction(.context) else { return false }
        let document = documentSession.document
        let started = DispatchTime.now().uptimeNanoseconds
        var succeeded = false
        defer {
            documentSession.diagnostics.recordAssetDependencyOperation(assetIDs: [source, target], succeeded: succeeded,
                durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
        }
        do {
            let prepared = try ImageAssetDependencies.retarget(from: source, to: target, in: document,
                expectedRevision: document.revision, isLifecycleAvailable: transformValidationContext.isLifecycleAvailable)
            _ = try documentSession.execute(prepared.command)
            succeeded = true
            let name = document.imageAssets.first { $0.id == target }?.displayName ?? "the other asset"
            lastAssetAnnouncement = "\(prepared.count) use\(prepared.count == 1 ? "" : "s") now show \(name). The original asset is kept, now unused; Undo restores every use."
            selectedAssetID = target
            announcementPoster.post(lastAssetAnnouncement)
            return true
        } catch {
            lastAssetAnnouncement = error.localizedDescription
            announcementPoster.post(lastAssetAnnouncement)
            return false
        }
    }

    var unusedImageAssetCount: Int { ImageAssetDependencies.unusedAssetIDs(in: authoringDocument).count }

    /// SF-0807-004/005: removes every unused asset in one undoable step.
    @discardableResult
    func removeUnusedImageAssets() -> Bool {
        guard prepareForWorkspaceAction(.context) else { return false }
        let document = documentSession.document
        let started = DispatchTime.now().uptimeNanoseconds
        var succeeded = false
        let unused = ImageAssetDependencies.unusedAssetIDs(in: document)
        defer {
            documentSession.diagnostics.recordAssetDependencyOperation(assetIDs: unused, succeeded: succeeded,
                durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
        }
        do {
            let prepared = try ImageAssetDependencies.removeUnused(in: document, expectedRevision: document.revision,
                isLifecycleAvailable: transformValidationContext.isLifecycleAvailable)
            _ = try documentSession.execute(prepared.command)
            succeeded = true
            if let selected = selectedAssetID, !documentSession.document.imageAssets.contains(where: { $0.id == selected }) {
                selectedAssetID = nil
            }
            lastAssetAnnouncement = "Removed \(prepared.count) unused asset\(prepared.count == 1 ? "" : "s"). Undo restores them."
            announcementPoster.post(lastAssetAnnouncement)
            return true
        } catch {
            lastAssetAnnouncement = error.localizedDescription
            announcementPoster.post(lastAssetAnnouncement)
            return false
        }
    }

    // MARK: SF-0704 computed value and provenance

    @Published private(set) var valueTraceAnnouncement = ""

    /// The single selected stored object, when its values can be traced.
    private var valueTraceNode: DocumentNode? {
        guard selectionState.count == 1, let id = selectionState.primaryID, let pageID = effectiveSelectedPageID else { return nil }
        return authoringDocument.pages.first { $0.id == pageID }?.nodes.first { $0.id == id }
    }

    /// SF-0704-001/003: the trace of `setting` for the selected object at the
    /// canvas breakpoint and width, from the same container-query evaluation
    /// the canvas draws.
    func valueTrace(_ setting: ValueTraceSetting) -> ValueTrace? {
        guard let node = valueTraceNode, ValueTraceSetting.applicable(to: node).contains(setting) else { return nil }
        // Geometry that layout places (Fill, Hug, a Stack or Grid) wins over
        // stored values on the canvas; it is read from the same adopted frame
        // the Geometry fields show. While that frame is still being prepared
        // there is no trace rather than a stale one (SF-0704 invariant).
        var layout: (value: Double, source: String)?
        if let field = setting.geometryField,
           let page = authoringDocument.pages.first(where: { $0.id == effectiveSelectedPageID }), page.hasAutomaticSizing,
           CanonicalSizingConstraints.isLayoutResolved(field, node: node, page: page,
               breakpoint: viewportPreset.responsiveBreakpoint, width: viewportState.contentBounds.size.width) {
            guard case .computed(let value, let source) = geometryInspectorValue(for: field) else { return nil }
            layout = (value, source)
        }
        return CanonicalValueTrace.trace(setting, node: node, breakpoint: viewportPreset.responsiveBreakpoint,
            viewportWidth: viewportLayoutWidth, containerQueries: containerQueryEvaluation, styles: currentReusableStyleIndex(),
            layout: layout)
    }

    var valueTraceSettings: [ValueTraceSetting] { valueTraceNode.map(ValueTraceSetting.applicable(to:)) ?? [] }

    /// OD-157 (lane F2): on a page with page flow a container's opacity fades
    /// it together with its contents, as one group (canvas and export agree).
    var valueTraceOpacityAppliesToContents: Bool {
        guard let node = valueTraceNode, !node.childIDs.isEmpty, let pageID = effectiveSelectedPageID,
              let page = authoringDocument.pages.first(where: { $0.id == pageID }) else { return false }
        return CanvasGroupOpacityPlan.groupsOpacity(page)
    }

    /// SF-0704-002: removes the winning value so the next source shows.
    @discardableResult
    func clearWinningValue(_ setting: ValueTraceSetting) -> Bool {
        guard let trace = valueTrace(setting), let pageID = effectiveSelectedPageID else { return false }
        let previous = trace.steps.dropLast().last
        let started = DispatchTime.now().uptimeNanoseconds
        var succeeded = false
        defer {
            documentSession.diagnostics.recordValueSourceOperation(pageID: pageID, nodeID: trace.nodeID, succeeded: succeeded,
                durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
        }
        do {
            let command = try CanonicalValueTrace.clearWinner(trace, pageID: pageID, document: documentSession.document,
                expectedRevision: documentSession.document.revision, isLifecycleAvailable: transformValidationContext.isLifecycleAvailable)
            _ = try documentSession.execute(command)
            succeeded = true
            valueTraceAnnouncement = previous.map {
                "\(setting.title) now comes from \($0.sourceTitle): \(CanonicalValueTrace.describe($0.value, setting: setting))."
            } ?? "\(setting.title) cleared."
            announcementPoster.post(valueTraceAnnouncement)
            return true
        } catch {
            valueTraceAnnouncement = error.localizedDescription
            announcementPoster.post(valueTraceAnnouncement)
            return false
        }
    }

    func clearWinningValueAvailability(_ setting: ValueTraceSetting) -> TransformAvailability {
        guard let trace = valueTrace(setting), let pageID = effectiveSelectedPageID else { return .disabled("Select one object.") }
        do {
            _ = try CanonicalValueTrace.clearWinner(trace, pageID: pageID, document: documentSession.document,
                expectedRevision: documentSession.document.revision, isLifecycleAvailable: transformValidationContext.isLifecycleAvailable)
            return .enabled
        } catch { return .disabled(error.localizedDescription) }
    }

    /// SF-0704-002: jump to where a step's value is set: its breakpoint, the
    /// container a rule queries, or the Design tab for a linked style.
    @discardableResult
    func revealValueSource(_ step: ValueTraceStep) -> Bool {
        switch step.source {
        case .breakpoint(let breakpoint):
            reviewBreakpoint(breakpoint)
            valueTraceAnnouncement = "Showing \(breakpoint.title), where this value is set."
        case .containerQuery(_, let containerID?):
            selectLayer(containerID)
            valueTraceAnnouncement = selectionState.primaryID == containerID
                ? "Selected the container this rule queries." : "The container is unavailable for selection."
        case .linkedStyle(_, let name):
            // R5-F6 (lane F2): reusable styles live in Properties › Styles & States.
            _ = selectInspectorTab(.design)
            revealInspectorSection(.stylesStates)
            valueTraceAnnouncement = "\(name) is listed in Properties › Styles & States."
        case .containerQuery(_, nil):
            valueTraceAnnouncement = "This rule has no container above it, so it never applies."
        case .defaultValue, .desktop, .local, .fluid, .layout:
            return false
        }
        announcementPoster.post(valueTraceAnnouncement)
        return true
    }

    // MARK: SF-0606 responsive audit

    @Published private(set) var responsiveAuditReport: ResponsiveAuditReport?
    @Published private(set) var isRunningResponsiveAudit = false
    @Published private(set) var responsiveAuditStatus = ""
    @Published var isResponsiveAuditPresented = false
    /// SF-0605-008 / SF-0606-008: the last container-query or audit operation.
    @Published private(set) var lastResponsiveAuthoringDiagnostic: ResponsiveAuthoringDiagnostic?
    private var responsiveAuditTask: Task<Void, Never>?

    /// The report, only while it belongs to the current project revision and page.
    var currentResponsiveAuditReport: ResponsiveAuditReport? {
        guard let report = responsiveAuditReport, report.documentID == authoringDocument.id,
              report.revision == authoringDocument.revision, report.pageID == effectiveSelectedPageID else { return nil }
        return report
    }

    /// Runs the audit for the current page at Desktop, Tablet and Mobile. A
    /// new run cancels the previous one; the last report stays until replaced.
    func runResponsiveAudit() {
        guard let pageID = effectiveSelectedPageID else {
            responsiveAuditStatus = "Open a page to audit it."
            announcementPoster.post(responsiveAuditStatus)
            return
        }
        responsiveAuditTask?.cancel()
        let document = authoringDocument
        let started = DispatchTime.now().uptimeNanoseconds
        isRunningResponsiveAudit = true
        responsiveAuditStatus = "Checking Desktop, Tablet and Mobile…"
        announcementPoster.post(responsiveAuditStatus)
        responsiveAuditTask = Task { [weak self] in
            do {
                let report = try await ResponsiveAuditRunner.run(document: document, pageID: pageID)
                guard !Task.isCancelled, let self else { return }
                self.responsiveAuditReport = report
                self.isRunningResponsiveAudit = false
                self.recordResponsiveAuthoringDiagnostic("SF-0606-003", operation: "responsive-audit.run",
                    identifiers: [pageID.description], findingCount: report.findings.count, started: started, error: nil)
                let count = report.activeFindings.count
                self.responsiveAuditStatus = count == 0
                    ? "No responsive problems found at Desktop, Tablet or Mobile\(report.suppressedCount > 0 ? " (\(report.suppressedCount) suppressed)" : "")."
                    : "\(count) finding\(count == 1 ? "" : "s") to review\(report.suppressedCount > 0 ? "; \(report.suppressedCount) suppressed" : "")."
                self.announcementPoster.post(self.responsiveAuditStatus)
            } catch is CancellationError {
                return
            } catch {
                // A superseded or cancelled run can also end with the scene
                // worker's own cancellation error; it must not change the
                // state of the run that replaced it.
                guard !Task.isCancelled, let self else { return }
                self.isRunningResponsiveAudit = false
                self.responsiveAuditStatus = "The audit couldn't finish: \(error.localizedDescription) The last report is kept."
                self.announcementPoster.post(self.responsiveAuditStatus)
                self.recordResponsiveAuthoringDiagnostic("SF-0606-003", operation: "responsive-audit.run",
                    identifiers: [pageID.description], started: started, error: error)
            }
        }
    }

    func cancelResponsiveAudit() {
        responsiveAuditTask?.cancel()
        responsiveAuditTask = nil
        if isRunningResponsiveAudit {
            isRunningResponsiveAudit = false
            responsiveAuditStatus = "Audit cancelled. The last report is kept."
            announcementPoster.post(responsiveAuditStatus)
            recordResponsiveAuthoringDiagnostic("SF-0606-003", operation: "responsive-audit.cancel",
                identifiers: effectiveSelectedPageID.map { [$0.description] } ?? [],
                started: DispatchTime.now().uptimeNanoseconds, error: CancellationError())
        }
    }

    private func recordResponsiveAuthoringDiagnostic(_ requirementID: String, operation: String, identifiers: [String],
                                                     findingCount: Int = 0, started: UInt64, error: Error?) {
        lastResponsiveAuthoringDiagnostic = ResponsiveAuthoringDiagnostic(requirementID: requirementID, operation: operation,
            identifiers: identifiers, findingCount: findingCount,
            durationMilliseconds: Int(Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000), error: error)
    }

    /// Opens the finding's width and selects its object for the Layout tab.
    @discardableResult
    func revealResponsiveAuditFinding(_ finding: ResponsiveAuditFinding) -> Bool {
        guard currentResponsiveAuditReport?.findings.contains(finding) == true else {
            responsiveAuditStatus = "This finding is from an earlier version of the page. Run the audit again."
            announcementPoster.post(responsiveAuditStatus)
            return false
        }
        guard commitViewportWidth(finding.sample.width) else {
            responsiveAuditStatus = viewportWidthStatus
            return false
        }
        selectLayer(finding.nodeID)
        guard selectionState.primaryID == finding.nodeID else {
            responsiveAuditStatus = "Showing \(finding.sample.breakpoint.title). This object is inside a component copy; open the original component to change it."
            announcementPoster.post(responsiveAuditStatus)
            return true
        }
        _ = selectInspectorTab(.layout)
        responsiveAuditStatus = "Showing \(finding.kind.title.lowercased()) at \(finding.sample.breakpoint.title)."
        announcementPoster.post(responsiveAuditStatus)
        return true
    }

    /// SF-0606-002/005: mark a kind of finding intentional for its object (or
    /// undo that), as one undoable change stored in the project.
    @discardableResult
    func setResponsiveAuditFinding(_ finding: ResponsiveAuditFinding, suppressed: Bool) -> Bool {
        let document = documentSession.document
        let started = DispatchTime.now().uptimeNanoseconds
        let operation = suppressed ? "responsive-audit.suppress" : "responsive-audit.report-again"
        do {
            let command = try ResponsiveAuditSuppressionRegistry().prepare(nodeID: finding.nodeID, pageID: finding.pageID,
                kind: finding.kind, suppressed: suppressed, expectedDocumentID: document.id, expectedRevision: document.revision,
                document: document, isLifecycleAvailable: transformValidationContext.isLifecycleAvailable)
            _ = try documentSession.execute(command)
            responsiveAuditStatus = suppressed
                ? "Marked as intentional. Run the audit again to refresh the list; Undo restores it."
                : "This finding is reported again."
            announcementPoster.post(responsiveAuditStatus)
            recordResponsiveAuthoringDiagnostic("SF-0606-002", operation: operation,
                                                identifiers: [finding.nodeID.description], started: started, error: nil)
            return true
        } catch {
            responsiveAuditStatus = error.localizedDescription
            announcementPoster.post(responsiveAuditStatus)
            recordResponsiveAuthoringDiagnostic("SF-0606-002", operation: operation,
                                                identifiers: [finding.nodeID.description], started: started, error: error)
            return false
        }
    }

    func responsiveAuditSuppressionAvailability(_ finding: ResponsiveAuditFinding, suppressed: Bool) -> TransformAvailability {
        let document = documentSession.document
        do {
            _ = try ResponsiveAuditSuppressionRegistry().prepare(nodeID: finding.nodeID, pageID: finding.pageID,
                kind: finding.kind, suppressed: suppressed, expectedDocumentID: document.id, expectedRevision: document.revision,
                document: document, isLifecycleAvailable: transformValidationContext.isLifecycleAvailable)
            return .enabled
        } catch { return .disabled(error.localizedDescription) }
    }

    // MARK: SF-0605 container queries

    @Published private(set) var containerQueryAnnouncement = ""
    private var containerQueryCache: (key: String, evaluation: ContainerQueryEvaluation)?

    /// The active page's container-query results at the canvas breakpoint and
    /// width, from the same evaluation the canvas draws (cached per revision).
    var containerQueryEvaluation: ContainerQueryEvaluation {
        let document = authoringDocument
        guard let pageID = effectiveSelectedPageID,
              let page = document.pages.first(where: { $0.id == pageID })
                  .map({ SiteChromeProjection.composed($0, in: document) }) else { return .empty }
        let breakpoint = viewportPreset.responsiveBreakpoint
        let key = "\(document.id):\(document.revision):\(pageID):\(breakpoint.id):\(viewportLayoutWidth)"
        if let cache = containerQueryCache, cache.key == key { return cache.evaluation }
        // Most projects have no rules: don't expand components on the main actor for them.
        guard document.pages.contains(where: { $0.nodes.contains(where: CanonicalContainerQueries.hasRules) }) else {
            containerQueryCache = (key, .empty)
            return .empty
        }
        let expanded = (try? ComponentGraphResolver.resolvedPage(page, in: document, breakpoint: breakpoint)) ?? page
        let evaluation = CanonicalContainerQueries.evaluated(expanded, breakpoint: breakpoint, viewportWidth: viewportLayoutWidth,
            availablePageIDs: Set(document.websitePages.map(\.id)), styleSource: document).evaluation
        containerQueryCache = (key, evaluation)
        return evaluation
    }

    /// The single selected object, when container queries can be edited on it.
    var containerQueryTarget: DocumentNode? {
        guard selectionState.count == 1, let id = selectionState.primaryID, let pageID = effectiveSelectedPageID else { return nil }
        return authoringDocument.pages.first { $0.id == pageID }?.nodes.first { $0.id == id }
    }

    private func prepareContainerQueryEdit(_ edit: ContainerQueryEdit) throws -> PreparedContainerQueryEdit {
        let document = documentSession.document
        let context = transformValidationContext
        guard let pageID = effectiveSelectedPageID else {
            throw CommandExecutionError.disabled("Select an object on a page first.")
        }
        return try ContainerQueryCommandRegistry().prepare(edit, pageID: pageID, expectedDocumentID: document.id,
            expectedRevision: document.revision, document: document, isLifecycleAvailable: context.isLifecycleAvailable,
            lifecycleDisabledReason: context.lifecycleDisabledReason)
    }

    @discardableResult
    func performContainerQueryEdit(_ edit: ContainerQueryEdit) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            let prepared = try prepareContainerQueryEdit(edit)
            _ = try documentSession.execute(prepared.command)
            containerQueryAnnouncement = prepared.announcement
            announcementPoster.post(containerQueryAnnouncement)
            recordResponsiveAuthoringDiagnostic("SF-0605-002", operation: edit.diagnosticOperation,
                                                identifiers: [edit.nodeID.description], started: started, error: nil)
            return true
        } catch {
            containerQueryAnnouncement = error.localizedDescription
            announcementPoster.post(containerQueryAnnouncement)
            recordResponsiveAuthoringDiagnostic("SF-0605-002", operation: edit.diagnosticOperation,
                                                identifiers: [edit.nodeID.description], started: started, error: error)
            return false
        }
    }

    func containerQueryEditAvailability(_ edit: ContainerQueryEdit) -> TransformAvailability {
        do { _ = try prepareContainerQueryEdit(edit); return .enabled } catch { return .disabled(error.localizedDescription) }
    }

    // MARK: OD-033 component variants (SF-0904-002/003/006)

    /// The variant being edited while a component definition is open; nil is
    /// the base component.
    @Published private(set) var variantEditingTarget: CanonicalVariantTarget?
    @Published private(set) var variantAnnouncement = ""
    private var authoringDocumentCache: (documentID: DocumentID, revision: UInt64, definitionID: PageID,
                                         target: CanonicalVariantTarget, document: CanonicalDocument)?

    /// What editing, the canvas and the Inspector work on: the project, or,
    /// while a variant is edited, the project with the open definition shown as
    /// that variant. Identities are unchanged; commands prepared from it are
    /// converted by the session's one conversion point before they commit.
    var authoringDocument: CanonicalDocument {
        let document = documentSession.document
        guard let target = variantEditingTarget, let definitionID = editingComponentID else { return document }
        if let cache = authoringDocumentCache, cache.documentID == document.id, cache.revision == document.revision,
           cache.definitionID == definitionID, cache.target == target { return cache.document }
        let presented = CanonicalComponentVariants.presentedDocument(document, definitionID: definitionID, target: target)
        authoringDocumentCache = (document.id, document.revision, definitionID, target, presented)
        return presented
    }

    /// The open definition's variants, if it has any.
    var editingComponentVariantSet: CanonicalVariantSet? {
        guard let definitionID = editingComponentID,
              let definition = documentSession.document.componentDefinitions.first(where: { $0.id == definitionID }) else { return nil }
        return try? CanonicalComponentVariants.variantSet(in: definition)
    }

    /// Edit `target` of the open definition (nil returns to Base). Pending
    /// editor drafts are committed first, as for any other context change.
    @discardableResult
    func editVariant(_ target: CanonicalVariantTarget?) -> Bool {
        guard let definitionID = editingComponentID else { return false }
        let started = DispatchTime.now().uptimeNanoseconds
        if let target {
            guard let set = editingComponentVariantSet, CanonicalComponentVariants.isEditable(target, in: set) else { return false }
        }
        guard target != variantEditingTarget, prepareForWorkspaceAction(.context) else { return target == variantEditingTarget }
        variantEditingTarget = target
        installVariantAuthoringTransform()
        if let target, let set = editingComponentVariantSet {
            variantAnnouncement = "Editing \(set.name(of: target)). Changes are saved for this variant only; add, remove or move objects in Base."
        } else {
            variantAnnouncement = "Editing the base component."
        }
        announcementPoster.post(variantAnnouncement)
        recordVariantDiagnostic(target == nil ? "variant.edit.base" : "variant.edit.begin", requirementID: "SF-0904-002",
                                definitionID: definitionID, started: started, error: nil)
        scheduleScenePreparation()
        return true
    }

    /// SF-0904-008: the last variant operation, sanitized (identities hashed,
    /// no names or values).
    private(set) var lastVariantDiagnostic: ComponentVariantDiagnostic?

    private func recordVariantDiagnostic(_ operation: String, requirementID: String, definitionID: PageID,
                                         started: UInt64, error: Error?) {
        lastVariantDiagnostic = ComponentVariantDiagnostic(requirementID: requirementID, operation: operation,
            documentID: documentSession.document.id, definitionID: definitionID, error: error,
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
    }

    /// SF-0904-004: Undo, Redo, a history jump or a revert can remove the
    /// variant being edited. Editing then returns to Base and says so; until
    /// it does, the conversion point refuses edits of the definition.
    private func reconcileVariantEditingTarget() {
        guard let target = variantEditingTarget, let definitionID = editingComponentID else { return }
        if let set = editingComponentVariantSet, CanonicalComponentVariants.isEditable(target, in: set) { return }
        let started = DispatchTime.now().uptimeNanoseconds
        endVariantEditing()
        variantAnnouncement = "The variant you were editing no longer exists. Editing the base component."
        announcementPoster.post(variantAnnouncement)
        recordVariantDiagnostic("variant.edit.ended", requirementID: "SF-0904-004", definitionID: definitionID,
                                started: started, error: ComponentVariantError.stale)
        scheduleScenePreparation()
    }

    private func endVariantEditing() {
        guard variantEditingTarget != nil || documentSession.authoringTransform != nil else { return }
        variantEditingTarget = nil
        authoringDocumentCache = nil
        documentSession.authoringTransform = nil
    }

    private func installVariantAuthoringTransform() {
        authoringDocumentCache = nil
        guard let target = variantEditingTarget, let definitionID = editingComponentID else {
            documentSession.authoringTransform = nil
            return
        }
        documentSession.authoringTransform = { command, document in
            try CanonicalComponentVariants.rewrite(command, definitionID: definitionID, target: target, document: document)
        }
    }

    /// One variant edit through the registry; its result is announced.
    @discardableResult
    func performVariantEdit(_ edit: ComponentVariantEdit, definitionID: PageID) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        let document = documentSession.document
        let context = transformValidationContext
        do {
            let prepared = try ComponentVariantCommandRegistry().prepare(edit, definitionID: definitionID,
                expectedDocumentID: document.id, expectedRevision: document.revision, document: document,
                isLifecycleAvailable: context.isLifecycleAvailable, lifecycleDisabledReason: context.lifecycleDisabledReason)
            // Variant edits are already in storage terms; they never pass
            // through the editing conversion point.
            let transform = documentSession.authoringTransform
            documentSession.authoringTransform = nil
            do { _ = try documentSession.execute(prepared.command) } catch {
                documentSession.authoringTransform = transform
                throw error
            }
            documentSession.authoringTransform = transform
            // The variant being edited may no longer exist.
            if let target = variantEditingTarget {
                let stillValid = editingComponentVariantSet.map { CanonicalComponentVariants.isEditable(target, in: $0) } ?? false
                if !stillValid { variantEditingTarget = nil; documentSession.authoringTransform = nil; authoringDocumentCache = nil }
            }
            variantAnnouncement = prepared.copiesNeedingRepair == 0 ? prepared.announcement
                : prepared.announcement + " \(prepared.copiesNeedingRepair) cop\(prepared.copiesNeedingRepair == 1 ? "y keeps its" : "ies keep their") choice and shows the default until repaired."
            announcementPoster.post(variantAnnouncement)
            recordVariantDiagnostic(edit.diagnosticOperation, requirementID: edit.requirementID, definitionID: definitionID,
                                    started: started, error: nil)
            return true
        } catch {
            variantAnnouncement = error.localizedDescription
            announcementPoster.post(variantAnnouncement)
            recordVariantDiagnostic(edit.diagnosticOperation, requirementID: edit.requirementID, definitionID: definitionID,
                                    started: started, error: error)
            return false
        }
    }

    /// The registry's rules for enabling a variant control; the whole-document
    /// validation runs on commit only (`forCommit: false`, SF-0904-007).
    func variantEditAvailability(_ edit: ComponentVariantEdit, definitionID: PageID) -> TransformAvailability {
        let document = documentSession.document
        let context = transformValidationContext
        do {
            _ = try ComponentVariantCommandRegistry().prepare(edit, definitionID: definitionID,
                expectedDocumentID: document.id, expectedRevision: document.revision, document: document,
                isLifecycleAvailable: context.isLifecycleAvailable, lifecycleDisabledReason: context.lifecycleDisabledReason,
                forCommit: false)
            return .enabled
        } catch { return .disabled(error.localizedDescription) }
    }

    /// The selected copy's variant set, resolution and definition, if its
    /// definition has variants.
    var selectedComponentVariants: (definitionID: PageID, set: CanonicalVariantSet, resolution: CanonicalVariantResolution)? {
        guard let instance = selectedComponent,
              let definitionID = CanonicalComponentReference.definitionID(for: instance),
              let definition = documentSession.document.componentDefinitions.first(where: { $0.id == definitionID }),
              let set = try? CanonicalComponentVariants.variantSet(in: definition) else { return nil }
        return (definitionID, set, CanonicalComponentVariants.resolution(for: instance, set: set))
    }

    /// Which variant supplies `key` on a definition node while editing.
    func variantSource(of key: String, nodeID: NodeID) -> CanonicalVariantTarget? {
        guard let target = variantEditingTarget, let definitionID = editingComponentID,
              let definition = documentSession.document.componentDefinitions.first(where: { $0.id == definitionID }),
              let set = try? CanonicalComponentVariants.variantSet(in: definition),
              let node = definition.nodes.first(where: { $0.id == nodeID }) else { return nil }
        return CanonicalComponentVariants.source(of: key, on: node,
            set: set, combination: CanonicalComponentVariants.previewCombination(for: target, in: set))
    }

    var pageEditingIsAvailable: Bool { editingComponentID == nil && transformValidationContext.isLifecycleAvailable }
    /// OD-034: inserting a component instance is authoring on the page or in
    /// the open definition; the graph rule decides per component.
    /// OD-033: objects are the same in every variant, so inserting happens in Base.
    var componentInsertionIsAvailable: Bool { transformValidationContext.isLifecycleAvailable && variantEditingTarget == nil }

    func queueQuickOpenNewPage() -> Bool {
        guard pageEditingIsAvailable else { return false }
        pendingQuickOpenPageCreationDocumentID = authoringDocument.id
        return true
    }

    func completeQuickOpenDismissal() {
        // ADR-0166: a registry command chosen in Quick Open runs once the sheet has closed.
        if let pending = pendingQuickOpenCommand {
            pendingQuickOpenCommand = nil
            if authoringDocument.id == pending.documentID { WorkspaceCommandRegistry.perform(pending.id, in: self) }
        }
        guard let expectedDocumentID = pendingQuickOpenPageCreationDocumentID else { return }
        pendingQuickOpenPageCreationDocumentID = nil
        guard authoringDocument.id == expectedDocumentID,
              pageEditingIsAvailable else { return }
        presentPageEditor(.create)
    }

    func presentPageEditor(_ mode: PageEditorRequest.Mode, pageID: PageID? = nil) {
        guard pageEditingIsAvailable, let id = pageID ?? effectiveSelectedPageID,
              let page = pages.first(where: { $0.id == id }) else { return }
        navigatorTab = .pages
        pageEditorRequest = .init(identity: .init(documentID: authoringDocument.id,
            revision: authoringDocument.revision, pageID: id), mode: mode,
            name: mode == .create ? "New Page" : page.name,
            route: mode == .create ? StaticPagePolicy.uniqueRoute(stem: "/new-page", in: authoringDocument) : page.route.rawValue,
            inboundLinks: PageCommandRegistry().inboundLinkCount(to: id, in: authoringDocument),
            objects: max(0, page.nodes.count - 1))
    }

    var canCopyPageChrome: Bool {
        pageEditingIsAvailable && editingComponentID == nil && formattingActionCapture != nil
            && activeAuthoringPage.map { $0.role != .notFound && !PageChromeCopyRegistry.sourceRoles($0).isEmpty } == true
    }
    func presentPageChromeCopy(role: PageFlowRole? = nil) {
        guard canCopyPageChrome, prepareForWorkspaceAction(.context, requiresCleanEditors: true),
              let page = activeAuthoringPage, let capture = formattingActionCapture else { return }
        cancelPageChromeCopyPreparation()
        let roles = PageChromeCopyRegistry.sourceRoles(page)
        pageChromeCopiedTargets = []
        pageChromeCopyStatus = "Independent editable copies. Later source edits do not propagate. Existing chrome is kept."
        pageChromeCopySheet = .init(capture: capture, sourcePageID: page.id, sourceName: page.name,
            sourceRoles: roles, initialRoles: role.flatMap { roles[$0] != nil ? Set([$0]) : nil } ?? Set(roles.keys),
            targets: PageChromeCopyRegistry.targets(document: authoringDocument, sourcePageID: page.id))
    }
    func preparePageChromeCopy(sheet: PageChromeCopySheetRequest, roles: Set<PageFlowRole>, targets: [PageID]) {
        guard !isPreparingPageChromeCopy, !isAwaitingPageChromeCopyAdoption,
              pageChromeCopySheet?.id == sheet.id, formattingActionCapture == sheet.capture,
              pageEditingIsAvailable, prepareForWorkspaceAction(.context, requiresCleanEditors: true),
              formattingActionCapture == sheet.capture else {
            pageChromeCopyStatus = PageChromeCopyError.stale.localizedDescription
            recordPageChromeCopyDiagnostic(targets.count, category: "stale")
            announcementPoster.post(pageChromeCopyStatus); return
        }
        let document = authoringDocument, package = lifecycle.staticBuildResourceSnapshot()
        let request = PageChromeCopyRequest(documentID: document.id, revision: document.revision,
            sourcePageID: sheet.sourcePageID, sourceRoles: sheet.sourceRoles, roles: roles, targetPageIDs: targets)
        let operationID = UUID(); pageChromeCopyOperationID = operationID
        pageChromeCopyStarted = DispatchTime.now().uptimeNanoseconds
        isPreparingPageChromeCopy = true
        pageChromeCopyStatus = "Preparing selected pages; no content has committed. Cancel leaves every page unchanged."
        let worker = pageChromeCopyWorker
        pageChromeCopyTask = Task(priority: .userInitiated) { @MainActor [weak self] in
            do {
                let prepared = try await worker.prepare(request, document: document, package: package)
                guard let self, !Task.isCancelled, self.pageChromeCopyOperationID == operationID else { return }
                guard self.pageChromeCopySheet?.id == sheet.id, self.formattingActionCapture == sheet.capture,
                      self.pageEditingIsAvailable, self.prepareForWorkspaceAction(.context, requiresCleanEditors: true),
                      self.formattingActionCapture == sheet.capture else { throw PageChromeCopyError.stale }
                self.pendingSelectionAfterInspectorEdit = self.selectionState
                do { try self.documentSession.execute(prepared.command) }
                catch { self.pendingSelectionAfterInspectorEdit = nil; throw error }
                self.isPreparingPageChromeCopy = false; self.isAwaitingPageChromeCopyAdoption = true
                self.pageChromeCopiedTargets = prepared.copiedPageIDs
                let summary = "Copied \(prepared.copiedRoleCount) Header/Footer roles to \(prepared.copiedPageIDs.count) pages; skipped \(prepared.skipped.count) existing/ineligible roles. Copies are independent; source and body content are unchanged."
                self.pendingPageChromeCopyAdoption = (document.id, self.authoringDocument.revision, summary)
                self.pageChromeCopyStatus = "One transaction committed; waiting for the matching canvas revision."
                self.recordPageChromeCopyDiagnostic(targets.count, category: "committed-awaiting-render")
            } catch {
                guard let self, self.pageChromeCopyOperationID == operationID else { return }
                self.isPreparingPageChromeCopy = false
                let category = (error as? PageChromeCopyError) ?? (error is CancellationError ? .cancelled : .invalidGraph)
                self.pageChromeCopyStatus = category.localizedDescription
                self.recordPageChromeCopyDiagnostic(targets.count, category: category.rawValue)
                self.announcementPoster.post(self.pageChromeCopyStatus)
            }
        }
    }
    func cancelPageChromeCopyPreparation() {
        guard isPreparingPageChromeCopy else { return }
        pageChromeCopyTask?.cancel(); pageChromeCopyOperationID = UUID(); isPreparingPageChromeCopy = false
        pageChromeCopyStatus = PageChromeCopyError.cancelled.localizedDescription
        recordPageChromeCopyDiagnostic(0, category: "cancelled")
        announcementPoster.post(pageChromeCopyStatus)
    }
    private func recordPageChromeCopyDiagnostic(_ count: Int, category: String) {
        let now = DispatchTime.now().uptimeNanoseconds
        lastPageChromeCopyDiagnostic = .init(documentIdentifier: DiagnosticStableIdentifier.sanitize(
            authoringDocument.id.description, domain: .viewport, kind: "chrome-document"),
            sourcePageIdentifier: DiagnosticStableIdentifier.sanitize(pageChromeCopySheet?.sourcePageID.description ?? "unavailable",
                domain: .viewport, kind: "chrome-page"), targetCount: count, failureCategory: category,
            durationMilliseconds: Double(now - (pageChromeCopyStarted ?? now)) / 1_000_000)
    }
    private func adoptPageChromeCopyStatus(from plan: CanvasRenderPlan) {
        guard let pending = pendingPageChromeCopyAdoption else { return }
        guard authoringDocument.id == pending.documentID, authoringDocument.revision == pending.revision else {
            pendingPageChromeCopyAdoption = nil; isAwaitingPageChromeCopyAdoption = false
            pageChromeCopyStatus = "Copies committed at an earlier revision. The document has since changed; inspect target pages before continuing."
            return
        }
        guard plan.identity.documentID == pending.documentID, plan.identity.revision == pending.revision else { return }
        pendingPageChromeCopyAdoption = nil; isAwaitingPageChromeCopyAdoption = false
        pageChromeCopyStatus = pending.message; pageAnnouncement = pending.message
        recordPageChromeCopyDiagnostic(pageChromeCopiedTargets.count, category: "none")
        announcementPoster.post(pending.message)
    }

    @discardableResult
    func commitPageEdit(_ edit: PageEdit, identity: PageEditIdentity) -> Bool {
        let start = DispatchTime.now().uptimeNanoseconds
        do {
            let prepared = try PageCommandRegistry().prepare(edit, identity: identity,
                in: authoringDocument, isAvailable: pageEditingIsAvailable)
            _ = try documentSession.execute(prepared.command)
            if prepared.selectedPageID != identity.pageID { selectPage(prepared.selectedPageID) }
            pageAnnouncement = "Page change committed. \(pages.count) pages."
            announcementPoster.post(pageAnnouncement)
            return true
        } catch {
            documentSession.diagnostics.recordPagePreparationFailure(edit, pageID: identity.pageID,
                durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
            pageAnnouncement = error.localizedDescription
            announcementPoster.post(pageAnnouncement)
            return false
        }
    }

    func performPageEdit(_ edit: PageEdit, pageID: PageID) {
        let identity = PageEditIdentity(documentID: authoringDocument.id,
            revision: authoringDocument.revision, pageID: pageID)
        if !commitPageEdit(edit, identity: identity) { workspaceActionStatus = pageAnnouncement }
    }

    var effectiveSelectedPageID: PageID? {
        if let editingComponentID, componentDefinitions.contains(where: { $0.id == editingComponentID }) {
            return editingComponentID
        }
        if editingSiteChrome, let graph = CanonicalSiteChrome.graph(in: authoringDocument) { return graph.id }
        guard let selectedPageID, pages.contains(where: { $0.id == selectedPageID }) else {
            return pages.first?.id
        }
        return selectedPageID
    }

    func selectPage(_ pageID: PageID) {
        guard prepareForWorkspaceAction(.context) else { return }
        adoptSelectedPage(pageID)
    }

    /// Navigation has one edit/IME boundary. Component entry/return have
    /// already completed it; do not ask old SwiftUI fields to commit again
    /// after the active graph has changed.
    private func adoptSelectedPage(_ pageID: PageID) {
        let siteChromeGraphID = editingSiteChrome ? CanonicalSiteChrome.graph(in: authoringDocument)?.id : nil
        guard pages.contains(where: { $0.id == pageID }) || editingComponentID == pageID
                || (siteChromeGraphID != nil && siteChromeGraphID == pageID) else { return }
        // Choosing a website page ends Edit Site Header.
        if editingSiteChrome, siteChromeGraphID != pageID {
            editingSiteChrome = false
            siteChromeReturnPageID = nil
        }
        cancelDragDrop()
        cancelInsertion(resetTool: true)
        cancelTransform()
        cancelGuideEditing()
        cancelTextEditing()
        // SF-0306-005: a page switch ends any coalescing run (keyboard nudges).
        documentSession.endCoalescing()
        selectedGuideID = nil
        selectedPageID = pageID
        refreshSelectionScene(boundary: .pageSwitch)
        let documentID = authoringDocument.id
        if recentPageDocumentID != documentID {
            recentPageIDs = []
            recentPageDocumentID = documentID
        }
        recentPageIDs = QuickOpenRecentPagePolicy.recording(pageID, in: recentPageIDs)
    }

    func adjacentPage(to pageID: PageID, offset: Int) -> PageID? {
        guard let index = pages.firstIndex(where: { $0.id == pageID }) else {
            return pages.first?.id
        }
        let destination = min(max(0, index + offset), pages.count - 1)
        return pages[destination].id
    }

    var zoomPercent: Int { viewportState.zoom.percent }

    var viewportAccessibilityValue: String {
        String(
            format: "Zoom %d percent; origin %.1f, %.1f; interactions %d",
            zoomPercent,
            viewportState.worldOrigin.x,
            viewportState.worldOrigin.y,
            canvasInteractionCount
        )
    }

    func adjustZoom(by delta: Int) {
        let command: CanvasViewportCommandName = delta < 0 ? .zoomOut : .zoomIn
        let steps = max(1, abs(delta) / 25)
        for _ in 0..<steps { performViewportCommand(CanvasViewportCommand(command)) }
    }

    func performViewportCommand(_ command: CanvasViewportCommand) {
        let start = DispatchTime.now().uptimeNanoseconds
        let committed = viewportState
        do {
            try viewportRegistry.apply(command, to: &viewportState)
            viewportFailure = nil
            announceViewport(command.name)
            recordViewportDiagnostic(command.name, start: start, result: .success, failure: nil)
            cancelDragDrop()
            scheduleScenePreparation()
        } catch let error as CanvasViewportError {
            viewportState = committed
            viewportFailure = error
            recordViewportDiagnostic(command.name, start: start, result: .failure, failure: String(describing: error))
        } catch {
            viewportState = committed
        }
    }

    func zoom(to value: Double, around anchor: ViewportPoint) {
        let start = DispatchTime.now().uptimeNanoseconds
        let committed = viewportState
        let operation: CanvasViewportCommandName = value >= committed.zoom.value ? .zoomIn : .zoomOut
        do {
            try viewportState.zoom(to: value, around: anchor)
            viewportFailure = nil
            announceViewport(operation)
            recordViewportDiagnostic(operation, start: start, result: .success, failure: nil)
            cancelDragDrop()
            scheduleScenePreparation()
        } catch let error as CanvasViewportError {
            viewportState = committed
            viewportFailure = error
            recordViewportDiagnostic(operation, start: start, result: .failure, failure: String(describing: error))
        } catch {
            viewportState = committed
        }
    }

    func magnify(by factor: Double, around anchor: ViewportPoint) {
        zoom(to: viewportState.zoom.value * factor, around: anchor)
    }

    func panViewport(by delta: ViewportVector) {
        let committed = viewportState
        do {
            try viewportState.pan(by: delta)
            viewportFailure = nil
            cancelDragDrop()
            scheduleScenePreparation()
        } catch let error as CanvasViewportError {
            viewportState = committed
            viewportFailure = error
        } catch {
            viewportState = committed
        }
    }

    func resizeViewport(to size: ViewportSize, pixelRatio: Double) {
        guard size != viewportState.viewportSize || pixelRatio != viewportState.pixelRatio.value else { return }
        let committed = viewportState
        do {
            try viewportState.resize(to: size, pixelRatio: pixelRatio)
            if shouldInitialFitViewport {
                // New documents begin with the actual preset artboard fitted
                // inside the usable canvas. This leaves an honest surrounding
                // pasteboard/grid gutter instead of presenting an oversized
                // Desktop artboard as if it were the entire canvas.
                try viewportState.fit(.fitDocument)
                shouldInitialFitViewport = false
            }
            viewportFailure = nil
            cancelDragDrop()
            scheduleScenePreparation()
        } catch let error as CanvasViewportError {
            viewportState = committed
            viewportFailure = error
        } catch {
            viewportState = committed
        }
    }

    func cancelViewportPreparation() {
        preparationTask?.cancel()
        preparationTask = nil
        responsiveReviewTask?.cancel()
        responsiveReviewRequestID = UUID()
        responsivePresentationRequestID = UUID()
        pendingResponsiveLayoutReview = nil
        preparedResponsiveReviews = []
        responsiveReviewContext = nil; responsiveReviewGeneration = nil
        isPreparingResponsiveComparison = false
    }

    func prepareViewportScene(objects: [CanvasViewportSceneObject]) async throws -> PreparedCanvasViewportScene {
        let identity = currentViewportOperationIdentity
        let request = CanvasViewportPreparationRequest(identity: identity, viewport: viewportState, objects: objects)
        let result = try await viewportPreparer.prepare(
            request,
            cancellation: CanvasViewportCancellation(isCancelled: { Task.isCancelled })
        )
        try CanvasViewportAdoptionGate().validate(result, expected: currentViewportOperationIdentity)
        preparedViewportScene = result
        return result
    }

    var currentViewportOperationIdentity: CanvasViewportOperationIdentity {
        CanvasViewportOperationIdentity(
            documentID: authoringDocument.id,
            revision: authoringDocument.revision,
            sceneID: viewportState.sceneID,
            generation: viewportState.generation
        )
    }

    func noteCanvasInteraction() {
        canvasInteractionCount += 1
    }

    var layerTargets: [SelectionTargetSnapshot] {
        guard let scene = selectionScene else { return [] }
        // Lane C2 (S1 §1.6): same filter and paint-order sort as before
        // (NavigatorOutlineIndex.layerOrder), computed once per selection scene
        // instead of on every access (NavigatorView read it several times per body).
        return navigatorOutline.layerTargets(for: scene)
    }

    var isCurrentPageGenuinelyEmpty: Bool {
        guard let page = authoringDocument.pages.first(where: { $0.id == effectiveSelectedPageID }) else { return false }
        // Hidden, clipped and temporarily unavailable elements are still
        // authored content; renderer virtualization must not redefine blank.
        guard page.rootNodeIDs.count == 1, page.nodes.count == 1, let root = page.nodes.first else { return false }
        return root.id == page.rootNodeIDs[0] && root.kind == .frame
            && root.parent == .page(page.id) && root.childIDs.isEmpty && root.properties.isEmpty
    }

    var filteredLayerTargets: [SelectionTargetSnapshot] {
        LayerSearchPolicy.results(in: layerTargets, query: layerSearchText, kind: layerKindFilter)
    }

    var layerSearchSummary: String {
        let count = filteredLayerTargets.count
        return layerSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && layerKindFilter == nil
            ? "\(count) layers"
            : "\(count) of \(layerTargets.count) layers match"
    }

    func selectFirstMatchingLayer() {
        if let target = filteredLayerTargets.first { selectLayer(target.id) }
    }

    func clearLayerSearch() { layerSearchText = "" }

    func clearLayerFilters() {
        layerSearchText = ""
        layerKindFilter = nil
    }

    var selectionSummary: String {
        switch selectionState.count {
        case 0: "Nothing selected"
        case 1:
            layerTargets.first(where: { $0.id == selectionState.primaryID })?.name ?? "One object selected"
        default: "\(selectionState.count) objects selected"
        }
    }

    var selectionPath: String {
        guard let page = activeAuthoringPage else { return "No selection" }
        guard !selectionState.isEmpty else { return "\(page.name) / No selection" }
        if selectionState.count > 1 { return "\(page.name) / \(selectionState.count) objects" }
        return "\(page.name) / \(selectionSummary)"
    }

    /// A stable, content-independent accessibility value for the status bar.
    /// The visible path remains useful context, while assistive clients can
    /// query the actual selection cardinality without parsing page or layer
    /// names. This is editor convenience state derived solely from the
    /// scene-owned selection model.
    var selectionAccessibilityValue: String {
        guard !selectionState.isEmpty else { return "0 selected" }
        let artboardStatus = selectionOutsideActiveArtboard
            ? "; selection outside \(viewportPreset.title) artboard"
            : ""
        return "\(selectionState.count) selected; primary selection present\(artboardStatus)"
    }

    /// Breakpoint clipping is a renderer-presentation boundary, not a reason
    /// to mutate or clear an otherwise valid active-page selection.
    var selectionOutsideActiveArtboard: Bool {
        guard !selectionState.isEmpty, let plan = canvasRenderPlan else { return false }
        let artboard = viewportState.contentBounds
        return selectionState.orderedIDs.contains { id in
            guard let object = plan.authoredObjects.first(where: { $0.id == id }) else { return false }
            return object.frame.maxX <= artboard.minX || object.frame.minX >= artboard.maxX
                || object.frame.maxY <= artboard.minY || object.frame.minY >= artboard.maxY
        }
    }

    var selectionArtboardStatus: String? {
        selectionOutsideActiveArtboard
            ? "Selection outside \(viewportPreset.title) artboard"
            : nil
    }

    func revealSelection() {
        guard prepareForWorkspaceAction(.context) else { return }
        guard let plan = canvasRenderPlan,
              let primaryID = selectionState.primaryID,
              let object = plan.authoredObjects.first(where: { $0.id == primaryID }) else { return }
        // Reveal may widen inspection, never move fixed canonical geometry.
        // Negative/off-top content cannot be exposed by inventing page origin.
        if selectionOutsideActiveArtboard {
            guard object.frame.maxX > 0, object.frame.maxY > 0 else {
                lastViewportAnnouncement = "Selection is before the artboard origin. Inspect X/Y in Properties › Position & Size to place it on the page."
                announcementPoster.post(lastViewportAnnouncement)
                return
            }
            let width = max(viewportLayoutWidth, max(Double(ViewportPreset.desktop.width), object.frame.maxX))
            guard commitViewportWidth(width) else { return }
        }
        do {
            try viewportState.reveal(object.frame)
            lastViewportAnnouncement = "Revealed selection without changing authored geometry"
            scheduleScenePreparation()
        } catch {
            viewportFailure = .invalidSize
        }
    }

    var transformGeometrySummary: String {
        if authoringDocument.pages.first(where: { $0.id == effectiveSelectedPageID })?.hasAutomaticSizing == true {
            return resolvedSelectedGeometrySummary ?? "Resolving automatic geometry"
        }
        guard let primaryID = selectionState.primaryID,
              let geometry = authoringDocument.pages
                .flatMap(\.nodes)
                .first(where: { $0.id == primaryID })?
                .insertionGeometry else {
            return "Geometry unavailable"
        }
        return String(
            format: "X %.0f, Y %.0f, Width %.0f, Height %.0f",
            geometry.origin.x,
            geometry.origin.y,
            geometry.size.width,
            geometry.size.height
        )
    }

    /// Computed flow/container geometry is the adopted immutable render frame,
    /// not the stored insertion default. Never label a stale frame as resolved.
    var resolvedSelectedGeometrySummary: String? {
        guard let primaryID = selectionState.primaryID, let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision,
              plan.identity.sceneID == viewportState.sceneID,
              plan.identity.viewportGeneration == viewportState.generation,
              authoringDocument.pages.first(where: { $0.id == effectiveSelectedPageID })?
                .nodes.contains(where: { $0.id == primaryID }) == true,
              let object = plan.authoredObjects.first(where: { $0.id == primaryID }) else { return nil }
        return String(format: "X %.0f, Y %.0f, Width %.0f, Height %.0f",
                      object.frame.origin.x, object.frame.origin.y,
                      object.frame.size.width, object.frame.size.height)
    }

    /// Fixed Inspector fields read the same authored values consumed by the
    /// transform, renderer, selection, and package pipelines. Draft strings
    /// remain in the view and never enter this state or the canonical model.
    func geometryInspectorValue(for field: GeometryInspectorField) -> GeometryInspectorValue {
        if let pageID = effectiveSelectedPageID,
           let page = authoringDocument.pages.first(where: { $0.id == pageID }), page.hasAutomaticSizing {
            let dimension: SizingDimension = field == .width ? .width : .height
            let nodes = selectedCanonicalNodes
            let automatic = nodes.filter { CanonicalSizingConstraints.isLayoutResolved(field, node: $0, page: page,
                breakpoint: viewportPreset.responsiveBreakpoint, width: viewportState.contentBounds.size.width) }
            if !automatic.isEmpty {
                guard automatic.count == nodes.count else { return .mixed }
                // Shaping/reflow belongs to the off-main scene worker. The
                // Inspector consumes only its adopted immutable frame, exactly
                // like selection/hit testing; body evaluation never reshapes
                // the page or labels a stale generation as current geometry.
                guard let plan = canvasRenderPlan,
                      plan.identity.documentID == authoringDocument.id,
                      plan.identity.revision == authoringDocument.revision,
                      plan.identity.sceneID == viewportState.sceneID,
                      plan.identity.viewportGeneration == viewportState.generation else {
                    return .unavailable("Waiting for the current responsive layout")
                }
                let frames = Dictionary(uniqueKeysWithValues: plan.authoredObjects.map { ($0.id, $0.frame) })
                let values = nodes.compactMap { node in frames[node.id].map { frame -> Double in
                    switch field { case .x: frame.origin.x; case .y: frame.origin.y
                    case .width: frame.size.width; case .height: frame.size.height }
                } }
                guard let first = values.first, values.count == nodes.count,
                      values.allSatisfy({ abs($0 - first) < 0.000_001 }) else { return .mixed }
                let source = field == .x || field == .y ? "responsive layout" : sizingMode(for: dimension)?.rawValue.capitalized ?? "mixed sizing"
                return .computed(value: first, source: SiteRightToLeftCanvasLayout.computedSource(
                    "Computed by \(source)", field: field, isMirrored: canvasRenderPlanMirrors))
            }
        }
        return geometryInspectorRegistry.value(
            for: field,
            in: authoringDocument,
            context: transformValidationContext,
            breakpoint: viewportPreset.responsiveBreakpoint
        )
    }

    var discoveredInspectorSections: [InspectorTab] {
        InspectorSectionDiscovery.sections(matching: inspectorSectionQuery, pinned: pinnedInspectorSections)
    }
    func toggleInspectorPin() {
        if pinnedInspectorSections.contains(inspectorTab) { pinnedInspectorSections.remove(inspectorTab) }
        else { pinnedInspectorSections.insert(inspectorTab) }
        inspectorWorkflowAnnouncement = pinnedInspectorSections.contains(inspectorTab)
            ? "\(inspectorTab.title) pinned in this window." : "\(inspectorTab.title) unpinned."
        announcementPoster.post(inspectorWorkflowAnnouncement)
    }
    var canCopyInspectorGeometry: Bool {
        if case .single = geometryInspectorValue(for: inspectorTransferField) { return true }
        return false
    }
    func copyInspectorGeometry() {
        guard case .single(let value, _) = geometryInspectorValue(for: inspectorTransferField),
              let data = try? InspectorGeometryTransfer(field: inspectorTransferField, value: value).encoded() else {
            inspectorWorkflowAnnouncement = "Copy requires one consistent applicable value; mixed values are not borrowed from the primary object."
            announcementPoster.post(inspectorWorkflowAnnouncement); return
        }
        NSPasteboard.general.clearContents()
        let written = NSPasteboard.general.setData(data, forType: .siteForgeInspectorGeometry)
        inspectorWorkflowAnnouncement = written
            ? "Copied resolved \(inspectorTransferField.title) in points. Paste authors this value at the destination breakpoint."
            : "Property clipboard unavailable. Copy again when clipboard access is available."
        announcementPoster.post(inspectorWorkflowAnnouncement)
    }

    var formattingActionCapture: FormattingActionCapture? {
        guard layoutInspectorHasCurrentScene, let plan = canvasRenderPlan,
              plan.identity.viewportGeneration == viewportState.generation else { return nil }
        return .init(edit: responsiveInspectorEditContext, renderer: plan.identity,
            styleState: forcedStyleState, componentDefinitionID: editingComponentID)
    }
    func prepareFormattingCopies() async {
        guard let capture = formattingActionCapture else { return }
        guard preparedFormattingCapture != capture else { return }
        let request = UUID(); formattingCopyRequestID = request
        isPreparingFormattingCopy = true
        defer { if formattingCopyRequestID == request { isPreparingFormattingCopy = false } }
        guard capture.styleState == .default else { return }
        let document = authoringDocument
        let package = lifecycle.staticBuildResourceSnapshot()
        guard let pageID = capture.edit.scope.pageID else { return }
        do {
            let result = try await formattingWorker.copyCandidates(document: document, pageID: pageID,
                nodeIDs: capture.edit.scope.orderedNodeIDs, package: package)
            guard !Task.isCancelled, formattingCopyRequestID == request, formattingActionCapture == capture else { return }
            preparedFormattingCopies = result; preparedFormattingCapture = capture
            isPreparingFormattingCopy = false
        } catch {
            guard formattingCopyRequestID == request else { return }
            isPreparingFormattingCopy = false
        }
    }
    func formattingCopyAvailability(_ family: FormattingFamily) -> TransformAvailability {
        guard forcedStyleState == .default else { return .disabled("Return to Default state to reuse base formatting; state variants are not transferred.") }
        guard let capture = formattingActionCapture, !capture.edit.scope.orderedNodeIDs.isEmpty else { return .disabled("Select compatible ordinary elements and wait for the current canvas.") }
        guard !isPastingFormatting else { return .disabled("Wait for or cancel the pending formatting paste.") }
        guard preparedFormattingCapture == capture else { return .disabled("Checking the common canonical formatting bundle…") }
        switch preparedFormattingCopies[family] {
        case .ready: return .enabled
        case .unavailable(let error): return .disabled(error.localizedDescription)
        case nil: return .disabled("Formatting is unavailable for this selection.")
        }
    }
    func formattingPasteAvailability(_ family: FormattingFamily) -> TransformAvailability {
        guard forcedStyleState == .default else { return .disabled("Paste edits base formatting, not Hover/Pressed/Focus variants. Return to Default first.") }
        guard formattingActionCapture != nil, transformValidationContext.isLifecycleAvailable, !isPastingFormatting else { return .disabled("Wait for the live editable canvas or cancel the pending paste.") }
        let visible = Set(selectionScene?.targets.filter { $0.isVisible && $0.isAvailable && !$0.isLocked }.map(\.id) ?? [])
        guard selectedCanonicalNodes.contains(where: { family.supports($0) && visible.contains($0.id) }) else { return .disabled("Select a visible, unlocked compatible \(family == .textStyle ? "Text, Button or Link" : "Frame, Section, Stack, Grid or Button").") }
        guard NSPasteboard.general.availableType(from: [.siteForgeFormatting]) != nil else { return .disabled("Copy \(family.title) in this project first. Ordinary text clipboard contents are not formatting.") }
        if let copied = copiedFormattingClipboard, copied.changeCount == NSPasteboard.general.changeCount, copied.family != family {
            return .disabled("Clipboard contains \(copied.family.title). Choose Paste \(copied.family.title), or copy \(family.title) first.")
        }
        return .enabled
    }
    func formattingTargetSummary(_ family: FormattingFamily) -> String {
        let applicable = selectedCanonicalNodes.filter { family.supports($0) && !$0.selectionBooleanProperty("locked") && !$0.selectionBooleanProperty("hidden") }.count
        return "Base \(family.title): \(applicable) potentially applicable; \(selectedCanonicalNodes.count - applicable) incompatible/hidden/locked. Payload and references are validated before one atomic paste."
    }
    func copyFormatting(_ family: FormattingFamily) {
        let started = DispatchTime.now().uptimeNanoseconds
        var category = "pending-or-unavailable"
        defer { recordFormattingDiagnostic("copy", family: family, started: started, category: category) }
        guard formattingCopyAvailability(family).isEnabled,
              prepareForWorkspaceAction(.context, requiresCleanEditors: true),
              preparedFormattingCapture == formattingActionCapture,
              case .ready(let data) = preparedFormattingCopies[family] else {
            formattingTransferStatus = formattingCopyAvailability(family).disabledReason ?? "Finish or cancel the pending draft before copying formatting."
            announcementPoster.post(formattingTransferStatus); return
        }
        NSPasteboard.general.clearContents()
        guard NSPasteboard.general.setData(data, forType: .siteForgeFormatting) else {
            formattingTransferStatus = "Formatting clipboard is unavailable. Retry Copy; no document changed."
            lastFormattingFailureCategory = "clipboard-unavailable"
            category = "clipboard-unavailable"
            announcementPoster.post(formattingTransferStatus); return
        }
        lastFormattingFailureCategory = "none"
        category = "none"
        copiedFormattingClipboard = (NSPasteboard.general.changeCount, family)
        formattingTransferStatus = "Copied base \(family.title). Defaults, token/style links and fluid intent remain canonical; source content is unchanged."
        announcementPoster.post(formattingTransferStatus)
    }
    func pasteFormatting(_ family: FormattingFamily) {
        guard formattingPasteAvailability(family).isEnabled,
              prepareForWorkspaceAction(.context, requiresCleanEditors: true),
              let capture = formattingActionCapture, let pageID = capture.edit.scope.pageID,
              let data = NSPasteboard.general.data(forType: .siteForgeFormatting) else {
            formattingTransferStatus = formattingPasteAvailability(family).disabledReason ?? "Finish or cancel the pending draft before pasting formatting."
            announcementPoster.post(formattingTransferStatus); return
        }
        let clipboardChange = NSPasteboard.general.changeCount
        formattingPasteTask?.cancel()
        let request = UUID(); formattingPasteRequestID = request
        let document = authoringDocument, context = transformValidationContext
        let package = lifecycle.staticBuildResourceSnapshot()
        let worker = formattingWorker
        let started = DispatchTime.now().uptimeNanoseconds
        isPastingFormatting = true
        formattingTransferStatus = "Preparing one base \(family.title) paste; no formatting has committed yet."
        formattingPasteTask = Task(priority: .userInitiated) { @MainActor [weak self] in
            do {
                let prepared = try await worker.paste(data, family: family,
                    identity: .init(documentID: document.id, pageID: pageID, revision: document.revision,
                        sceneID: capture.edit.scope.sceneID, rendererGeneration: capture.renderer.sceneGeneration),
                    nodeIDs: capture.edit.scope.orderedNodeIDs, document: document, context: context, package: package,
                    breakpoint: capture.edit.scope.breakpoint)
                guard let self, !Task.isCancelled, self.formattingPasteRequestID == request else { return }
                defer { self.isPastingFormatting = false }
                guard self.transformValidationContext.isLifecycleAvailable, self.formattingActionCapture == capture, NSPasteboard.general.changeCount == clipboardChange,
                      self.prepareForWorkspaceAction(.context, requiresCleanEditors: true), self.formattingActionCapture == capture else {
                    self.formattingTransferStatus = FormattingTransferError.stale.localizedDescription
                    self.lastFormattingFailureCategory = "stale-context"
                    self.recordFormattingDiagnostic("paste", family: family, started: started, category: "stale-context")
                    self.announcementPoster.post(self.formattingTransferStatus); return
                }
                self.pendingSelectionAfterInspectorEdit = self.selectionState
                do { try self.documentSession.execute(prepared.documentCommand) }
                catch { self.pendingSelectionAfterInspectorEdit = nil; throw error }
                let reasons = Set(prepared.skippedReasons.values).sorted().joined(separator: " ")
                let message = "Pasted base \(family.title) across \(prepared.applicableNodeIDs.count) compatible targets (already-matching intent retained); skipped \(prepared.skippedNodeIDs.count). Undo restores the complete paste. " + reasons
                self.pendingFormattingAdoption = (document.id, self.authoringDocument.revision, message)
                self.lastFormattingFailureCategory = "none"
                self.recordFormattingDiagnostic("paste", family: family, started: started, category: "committed-awaiting-render")
                self.formattingTransferStatus = "Base formatting committed in one transaction; waiting for the matching canvas revision."
            } catch {
                guard let self, self.formattingPasteRequestID == request else { return }
                self.isPastingFormatting = false
                let category = (error as? FormattingTransferError) ?? (error is CancellationError ? .cancelled : .invalidPayload)
                self.lastFormattingFailureCategory = category == .noChanges ? "none" : category.rawValue
                self.recordFormattingDiagnostic("paste", family: family, started: started, category: category.rawValue)
                self.formattingTransferStatus = category.localizedDescription
                self.announcementPoster.post(self.formattingTransferStatus)
            }
        }
    }
    func cancelFormattingTransfer() {
        formattingPasteTask?.cancel(); formattingPasteRequestID = UUID(); isPastingFormatting = false
        formattingTransferStatus = "Pending formatting transfer cancelled; committed formatting and history are unchanged."
        lastFormattingFailureCategory = "cancelled"
        announcementPoster.post(formattingTransferStatus)
    }
    func cancelFormattingTransferIfPending() {
        guard isPastingFormatting else { return }
        cancelFormattingTransfer()
    }
    private func recordFormattingDiagnostic(_ operation: String, family: FormattingFamily, started: UInt64, category: String) {
        lastFormattingDiagnostic = .init(operation: operation, family: family,
            documentIdentifier: DiagnosticStableIdentifier.sanitize(authoringDocument.id.description, domain: .viewport, kind: "formatting-document"),
            selectedCount: selectionState.count, failureCategory: category,
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
    }
    private func adoptFormattingStatus(from plan: CanvasRenderPlan) {
        guard let pending = pendingFormattingAdoption else { return }
        guard authoringDocument.id == pending.documentID, authoringDocument.revision == pending.revision else {
            pendingFormattingAdoption = nil
            formattingTransferStatus = "Formatting committed at an earlier revision; the current document has since changed."
            return
        }
        guard plan.identity.documentID == pending.documentID, plan.identity.revision == pending.revision else { return }
        pendingFormattingAdoption = nil
        formattingTransferStatus = pending.message
        announcementPoster.post(formattingTransferStatus)
    }
    func pasteInspectorGeometry() {
        guard pageEditingIsAvailable, canvasRenderPlan != nil, effectiveSelectedPageID != nil else {
            inspectorWorkflowAnnouncement = "Layout paste unavailable until the active document and canvas are ready. No value changed."
            announcementPoster.post(inspectorWorkflowAnnouncement); return
        }
        guard let data = NSPasteboard.general.data(forType: .siteForgeInspectorGeometry),
              let transfer = try? InspectorGeometryTransfer.decode(data) else {
            inspectorWorkflowAnnouncement = "No valid SiteForge geometry value. Copy X, Y, Width or Height first; other clipboard formats are not executed."
            announcementPoster.post(inspectorWorkflowAnnouncement); return
        }
        // The same typed registry owns native fields and paste. It captures the
        // current scene/selection/revision synchronously, before canonical edits.
        if commitGeometryInspectorValue(transfer.value, field: transfer.field, provenance: .keyboard) {
            inspectorTransferField = transfer.field
            inspectorWorkflowAnnouncement = "Pasted \(transfer.field.title) at \(viewportPreset.responsiveBreakpoint.title). " + lastGeometryInspectorAnnouncement
        } else { inspectorWorkflowAnnouncement = lastGeometryInspectorAnnouncement }
        announcementPoster.post(inspectorWorkflowAnnouncement)
    }

    func sizingMode(for dimension: SizingDimension) -> CanonicalSizingMode? {
        let nodes = selectedCanonicalNodes
        guard !nodes.isEmpty, nodes.allSatisfy({ CanonicalSizingConstraints.supportedKinds.contains($0.kind) }) else { return nil }
        let modes = nodes.map { CanonicalSizingConstraints.resolved(for: $0).mode(dimension) }
        guard let first = modes.first, modes.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    func sizingModeSource(for dimension: SizingDimension) -> String {
        guard let resolution = sizingDimensionResolution(dimension) else { return "Mixed sizing or incompatible selection; inspect each object separately." }
        if let numeric = resolution.numericSource {
            return "\(AuthoringLanguage.sizing(.fixed)) · \(numeric.label). Base \(AuthoringLanguage.sizing(resolution.declaredMode)) is retained."
        }
        return "\(AuthoringLanguage.sizing(resolution.effectiveMode)) · \(resolution.modeOrigin == .authored ? "Set here · Desktop" : "Default · Desktop")"
    }

    func sizingDimensionResolution(_ dimension: SizingDimension) -> SizingDimensionResolution? {
        let nodes = selectedCanonicalNodes
        guard !nodes.isEmpty, nodes.allSatisfy({ CanonicalSizingConstraints.supportedKinds.contains($0.kind) }) else { return nil }
        let values = nodes.map { CanonicalSizingConstraints.dimensionResolution(dimension, node: $0,
            breakpoint: viewportPreset.responsiveBreakpoint, width: viewportState.contentBounds.size.width) }
        guard let first = values.first, values.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    func sizingModeAvailability(_ dimension: SizingDimension, _ mode: CanonicalSizingMode) -> TransformAvailability {
        guard sizingModeAvailability.isEnabled, let page = activeAuthoringPage,
              selectedCanonicalNodes.contains(where: { node in
                  !node.insertionBooleanProperty("locked") && !node.insertionBooleanProperty("hidden")
                      && transformValidationContext.availableNodeIDs.contains(node.id)
                      && SizingConstraintCommandRegistry.supportsMode(dimension, mode, node: node, page: page)
              }) else { return .disabled("This sizing mode is not supported by the current selection.") }
        return .enabled
    }

    var responsiveConversionScope: SizingConstraintCommandRegistry.ConversionScope? {
        guard let page = activeAuthoringPage else { return nil }
        return SizingConstraintCommandRegistry.conversionScope(page: page, context: transformValidationContext)
    }
    var responsiveConversionSummary: String {
        guard let scope = responsiveConversionScope else { return "Select an ordinary layout subtree." }
        return "\(scope.applicableNodeIDs.count) objects will use automatic sizing; \(scope.removedDimensionPropertyCount) explicit dimension overrides will be removed; \(scope.skippedNodeIDs.count) unsupported or unavailable objects will stay unchanged."
    }

    var layoutInspectorDraftScope: LayoutInspectorDraftScope {
        .init(documentID: authoringDocument.id, pageID: effectiveSelectedPageID,
            sceneID: viewportState.sceneID, orderedNodeIDs: selectionState.orderedIDs,
            breakpoint: viewportPreset.responsiveBreakpoint, viewportWidth: viewportState.contentBounds.size.width)
    }
    var responsiveInspectorEditContext: ResponsiveInspectorEditContext {
        .init(scope: layoutInspectorDraftScope, revision: authoringDocument.revision)
    }
    var fluidValueInspectorIdentity: String {
        layoutInspectorViewIdentity + ":" + (effectiveSelectedPageID?.description ?? "no-page")
            + ":" + selectionState.orderedIDs.map(\.description).joined(separator: ",")
    }
    var layoutInspectorViewIdentity: String {
        authoringDocument.id.description + ":" + viewportState.sceneID.description
    }
    var responsiveConversionContext: String {
        geometryInspectorSelectionKey + ":" + layoutInspectorViewIdentity + ":" +
            (effectiveSelectedPageID?.description ?? "none") + ":" + viewportPreset.responsiveBreakpoint.rawValue +
            ":" + String(viewportState.contentBounds.size.width)
    }
    private var layoutInspectorHasCurrentScene: Bool {
        guard let plan = canvasRenderPlan else { return false }
        return plan.identity.documentID == authoringDocument.id
            && plan.identity.revision == authoringDocument.revision
            && plan.identity.sceneGeneration == authoringDocument.revision
            && plan.identity.sceneID == viewportState.sceneID
            && plan.identity.viewportGeneration == viewportState.generation
    }

    @discardableResult
    func resetSizingDimensionOverride(_ dimension: SizingDimension, expectedScope: LayoutInspectorDraftScope) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        var succeeded = false
        defer {
            documentSession.diagnostics.recordSizingOperation(pageID: expectedScope.pageID, nodeIDs: expectedScope.orderedNodeIDs,
                succeeded: succeeded, durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
        }
        guard expectedScope == layoutInspectorDraftScope, layoutInspectorHasCurrentScene,
              let source = sizingDimensionResolution(dimension)?.numericSource,
              let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else { return false }
        do {
            let command = try sizingConstraintRegistry.prepareDimensionReset(dimension, source: source,
                identity: .init(editID: GeometryInspectorEditID(), documentID: authoringDocument.id,
                    pageID: pageID, revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
                    rendererGeneration: plan.identity.sceneGeneration), orderedNodeIDs: selectionState.orderedIDs,
                breakpoint: viewportPreset.responsiveBreakpoint, in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(command)
            succeeded = true
            lastSizingConstraintAnnouncement = "Removed only the winning \(dimension.rawValue) override. Inherited sizing is restored; other dimensions are unchanged."
            announcementPoster.post(lastSizingConstraintAnnouncement)
            return true
        } catch {
            lastSizingConstraintAnnouncement = "Dimension reset did not commit. Review the current selection and retry."
            announcementPoster.post(lastSizingConstraintAnnouncement)
            return false
        }
    }

    var sizingModeAvailability: TransformAvailability {
        guard viewportPreset == .desktop else { return .disabled("Set base sizing at Desktop. Screen-size overrides or Smooth scaling can take priority; the base value is retained.") }
        guard selectedCanonicalNodes.contains(where: {
            CanonicalSizingConstraints.supportedKinds.contains($0.kind) && $0.insertionGeometry != nil
                && !$0.insertionBooleanProperty("locked") && !$0.insertionBooleanProperty("hidden")
        }) else { return .disabled("Select an unlocked object with geometry to edit sizing modes.") }
        return .enabled
    }

    func sizingConstraintValue(for field: SizingConstraintField) -> SizingConstraintPresentation {
        let nodes = selectedCanonicalNodes.filter { CanonicalSizingConstraints.boundsSupportedKinds.contains($0.kind) }
        guard let first = nodes.first else { return .unavailable("Select a Frame, Image or structural container to edit sizing bounds.") }
        func resolved(_ node: DocumentNode) -> (Double?, PropertyOrigin) {
            let property = node.insertionProperty(CanonicalSizingConstraints.prefix + field.rawValue)
            let sizing = CanonicalSizingConstraints.resolved(for: node)
            let number: Double? = switch field {
            case .minWidth: sizing.minWidth
            case .minHeight: sizing.minHeight
            case .maxWidth: sizing.maxWidth
            case .maxHeight: sizing.maxHeight
            case .aspectRatio: sizing.aspectRatio
            }
            return (number, property?.origin ?? .defaulted)
        }
        let initial = resolved(first)
        return nodes.dropFirst().allSatisfy {
            let other = resolved($0)
            return other.0 == initial.0 && other.1 == initial.1
        }
            ? .single(initial.0, initial.1) : .mixed
    }

    var sizingAspectEnabled: Bool? {
        let values = selectedCanonicalNodes.filter { CanonicalSizingConstraints.boundsSupportedKinds.contains($0.kind) }
            .map { CanonicalSizingConstraints.resolved(for: $0).aspectEnabled }
        guard let first = values.first, values.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    var sizingConstraintAvailability: TransformAvailability {
        guard viewportPreset == .desktop else { return .disabled("Edit base sizing limits at Desktop. Screen-size-specific sizing limits are not available.") }
        let applicable = selectedCanonicalNodes.filter { node in
            CanonicalSizingConstraints.boundsSupportedKinds.contains(node.kind) && !node.insertionBooleanProperty("locked")
                && !node.insertionBooleanProperty("hidden") && node.insertionGeometry != nil
        }
        guard !applicable.isEmpty else {
            return .disabled("Select a Frame, Image or structural container with geometry.")
        }
        return .enabled
    }

    @discardableResult
    func commitSizingConstraint(_ edit: SizingConstraintEdit, expectedContext: String? = nil,
                                draftScope: LayoutInspectorDraftScope? = nil) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        var succeeded = false
        defer {
            documentSession.diagnostics.recordSizingOperation(pageID: effectiveSelectedPageID,
                nodeIDs: selectionState.orderedIDs, succeeded: succeeded,
                durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000)
        }
        if (expectedContext != nil && expectedContext != responsiveConversionContext)
            || (draftScope != nil && draftScope != layoutInspectorDraftScope) {
            lastSizingConstraintAnnouncement = "Selection or document changed. Review the conversion again; no geometry changed."
            announcementPoster.post(lastSizingConstraintAnnouncement)
            return false
        }
        let availability: TransformAvailability
        switch edit { case .setMode, .reset, .convertContent: availability = sizingModeAvailability
        case .set, .setAspectEnabled: availability = sizingConstraintAvailability }
        guard availability.isEnabled, layoutInspectorHasCurrentScene,
              let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            lastSizingConstraintAnnouncement = availability.disabledReason ?? "Sizing is unavailable until the canvas is ready."
            return false
        }
        let command = SizingConstraintCommand(identity: .init(editID: GeometryInspectorEditID(),
            documentID: authoringDocument.id, pageID: pageID,
            revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration),
            orderedNodeIDs: selectionState.orderedIDs, edit: edit, cancelled: false)
        do {
            let prepared = try sizingConstraintRegistry.prepare(command,
                in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            succeeded = true
            lastSizingConstraintAnnouncement = "Sizing committed for \(prepared.applicableNodeIDs.count) object\(prepared.applicableNodeIDs.count == 1 ? "" : "s")"
                + (prepared.skippedNodeIDs.isEmpty ? "" : "; skipped \(prepared.skippedNodeIDs.count) incompatible object\(prepared.skippedNodeIDs.count == 1 ? "" : "s")")
            announcementPoster.post(lastSizingConstraintAnnouncement)
            return true
        } catch SizingConstraintError.unchanged {
            // The registry has validated the live identity and value. Finishing
            // an unchanged native draft is successful without a new transaction.
            succeeded = true
            lastSizingConstraintAnnouncement = "Sizing is unchanged."
            announcementPoster.post(lastSizingConstraintAnnouncement)
            return true
        } catch {
            lastSizingConstraintAnnouncement = (error as? SizingConstraintError)?.localizedDescription
                ?? "Sizing edit could not commit; geometry is unchanged."
            announcementPoster.post(lastSizingConstraintAnnouncement)
            return false
        }
    }

    func geometryInspectorResponsiveSource(for field: GeometryInspectorField) -> String? {
        if viewportPreset.responsiveBreakpoint == .desktop {
            if case .single(_, let origin) = geometryInspectorValue(for: field) {
                return origin == .authored ? "Set here · Desktop" : "Default · Desktop"
            }
            return geometryInspectorValue(for: field) == .mixed ? "Mixed Desktop values" : nil
        }
        guard let pageID = effectiveSelectedPageID,
              let page = authoringDocument.pages.first(where: { $0.id == pageID }) else { return nil }
        let nodes = selectionState.orderedIDs.compactMap { id in page.nodes.first(where: { $0.id == id }) }
            .filter { GeometryInspectorCommandRegistry.supportsFixedGeometry($0.kind) }
        guard !nodes.isEmpty else { return nil }
        let sources = nodes.compactMap {
            ResponsiveGeometryResolver.value(for: field, node: $0, breakpoint: viewportPreset.responsiveBreakpoint,
                viewportWidth: viewportLayoutWidth)?.2
        }
        guard sources.count == nodes.count, let first = sources.first,
              sources.dropFirst().allSatisfy({ $0 == first }) else { return "Mixed screen-size sources" }
        return first.label
    }

    var hasGeometryOverridesAtCurrentBreakpoint: Bool {
        let breakpoint = viewportPreset.responsiveBreakpoint
        guard breakpoint != .desktop else { return false }
        return selectedCanonicalNodes.contains { node in
            GeometryInspectorField.allCases.contains {
                node.insertionProperty(ResponsiveGeometryResolver.key($0, breakpoint: breakpoint)) != nil
            }
        }
    }

    var geometryInspectorSelectionKey: String {
        authoringDocument.id.description + ":" + (effectiveSelectedPageID?.description ?? "no-page") + ":"
            + selectionState.orderedIDs.map(\.description).joined(separator: ",")
            + ":\(authoringDocument.revision)"
    }

    var hasContainerLayoutSelection: Bool {
        // OD-167 (lane E2U): content boxes (Frames) edit their one Inner
        // spacing value in the same Layout field.
        selectedCanonicalNodes.contains {
            [.section, .stack, .grid].contains($0.kind)
                || ContainerLayoutCommandRegistry.usesContentBoxInnerSpacing(.padding, node: $0)
        }
    }

    /// Operation feedback belongs to the exact selection and breakpoint that
    /// produced it. The Inspector recomputes this presentation instead of
    /// publishing another state mutation while a SwiftUI selection/preset
    /// update is in flight.
    var currentContainerLayoutAnnouncement: String {
        containerLayoutAnnouncementContext?.matches(
            breakpoint: viewportPreset.responsiveBreakpoint,
            orderedNodeIDs: selectionState.orderedIDs
        ) == true ? lastContainerLayoutAnnouncement : "Container layout inactive"
    }

    var currentResponsiveVisibilityAnnouncement: String {
        responsiveVisibilityAnnouncementContext?.matches(
            breakpoint: viewportPreset.responsiveBreakpoint,
            orderedNodeIDs: selectionState.orderedIDs
        ) == true ? lastResponsiveVisibilityAnnouncement : "Breakpoint visibility inactive"
    }

    func containerLayoutValue(for field: ContainerLayoutField) -> ContainerLayoutInspectorValue {
        containerLayoutRegistry.value(
            for: field,
            in: authoringDocument,
            context: transformValidationContext,
            breakpoint: viewportPreset.responsiveBreakpoint,
            viewportWidth: viewportLayoutWidth
        )
    }

    func fluidValue(for target: FluidValueTarget) -> FluidValueInspectorValue {
        fluidValueRegistry.value(for: target, in: authoringDocument,
                                 context: transformValidationContext)
    }

    func fluidFixedValue(for target: FluidValueTarget) -> Double? {
        let values = selectedCanonicalNodes.filter { target.supports($0.kind) }.compactMap { node in
            switch target {
            case .width: return node.insertionNumberProperty("layout.width")
            case .height: return node.insertionNumberProperty("layout.height")
            case .fontSize: return CanonicalTypography.resolved(for: node)?.size
            case .lineHeight: return CanonicalTypography.resolved(for: node)?.lineHeight
            case .padding:
                return ResponsiveContainerLayoutResolver.value(for: .padding, node: node, breakpoint: .desktop)
                    .flatMap { if case .number(let value) = $0.0 { value } else { nil } }
            case .gap:
                return ResponsiveContainerLayoutResolver.value(for: .gap, node: node, breakpoint: .desktop)
                    .flatMap { if case .number(let value) = $0.0 { value } else { nil } }
            }
        }
        guard let first = values.first, values.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    func currentResolvedFluidValue(for target: FluidValueTarget) -> Double? {
        let applicable = selectedCanonicalNodes.filter { target.supports($0.kind) }
        let values = applicable.compactMap {
            FluidValueCommandRegistry.effectiveValue(for: target, node: $0,
                breakpoint: viewportPreset.responsiveBreakpoint, viewportWidth: viewportLayoutWidth)?.0
        }
        guard let first = values.first, values.count == applicable.count,
              values.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    func fluidValueEffectiveSummary(for target: FluidValueTarget) -> String {
        let selected = selectedCanonicalNodes
        let applicable = selected.filter { target.supports($0.kind) }
        let values = applicable.compactMap {
            FluidValueCommandRegistry.effectiveValue(for: target, node: $0,
                breakpoint: viewportPreset.responsiveBreakpoint, viewportWidth: viewportLayoutWidth)
        }
        let prefix = "Current \(viewportPreset.title) \(GeometryInspectorNumberParser.format(viewportLayoutWidth)) px"
        guard !applicable.isEmpty, values.count == applicable.count, let first = values.first else {
            return "\(prefix): no applicable resolved value"
        }
        let skipped = selected.count - applicable.count
        let subset = "\(applicable.count) applicable" + (skipped == 0 ? "" : " · \(skipped) skipped")
        guard values.dropFirst().allSatisfy({ $0.0 == first.0 && $0.1 == first.1 }) else {
            return "\(prefix): Mixed values or sources · \(subset)"
        }
        let source = first.1 == .baseDesktop ? "Fixed Desktop fallback" : first.1.label
        return "\(prefix): \(GeometryInspectorNumberParser.format(first.0)) · \(source) · \(subset)"
    }

    func currentFluidValueAnnouncement(for target: FluidValueTarget) -> String {
        guard fluidValueAnnouncementContext == responsiveInspectorEditContext,
              fluidValueAnnouncementTarget == target else { return "Fluid values inactive" }
        return lastFluidValueAnnouncement
    }

    var supportedFluidValueTargets: [FluidValueTarget] {
        let selected = selectedCanonicalNodes
        let managed = hasManagedPageStructureSelection
        return FluidValueTarget.allCases.filter { target in
            // Connected flow owns dimensions, not its containers' spacing.
            // Keep the existing spacing editor reachable without exposing
            // misleading width/height edits on managed page structure.
            if managed && target != .padding && target != .gap { return false }
            return selected.contains { target.supports($0.kind) }
        }
    }

    @discardableResult
    func commitFluidValue(_ value: CanonicalFluidValue?, target: FluidValueTarget,
                          provenance: FluidValueProvenance,
                          expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        defer {
            fluidValueAnnouncementContext = responsiveInspectorEditContext
            fluidValueAnnouncementTarget = target
        }
        if let expectedContext, expectedContext != responsiveInspectorEditContext || !layoutInspectorHasCurrentScene {
            fluidValueFailure = .stale
            lastFluidValueAnnouncement = FluidValueCommandError.stale.localizedDescription
            announcementPoster.post(lastFluidValueAnnouncement)
            return false
        }
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            fluidValueFailure = .stale
            lastFluidValueAnnouncement = FluidValueCommandError.stale.localizedDescription
            announcementPoster.post(lastFluidValueAnnouncement)
            return false
        }
        let command = FluidValueCommand(
            identity: .init(editID: GeometryInspectorEditID(), documentID: authoringDocument.id,
                            pageID: pageID, revision: authoringDocument.revision,
                            sceneID: plan.identity.sceneID,
                            rendererGeneration: plan.identity.sceneGeneration),
            orderedNodeIDs: selectionState.orderedIDs, target: target, value: value,
            provenance: provenance, cancelled: false)
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            let prepared = try fluidValueRegistry.prepare(
                command, in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            fluidValueFailure = nil
            let skipped = prepared.skippedNodeIDs.isEmpty ? "" : "; \(prepared.skippedNodeIDs.count) incompatible object(s) unchanged"
            lastFluidValueAnnouncement = value == nil
                ? "Smooth scaling for \(target.title.lowercased()) removed; uses the base exact value unless a screen-size override wins\(skipped). \(fluidValueEffectiveSummary(for: target))"
                : "Smooth scaling for \(target.title.lowercased()) applied to \(prepared.applicableNodeIDs.count) object(s)\(skipped)"
            announcementPoster.post(lastFluidValueAnnouncement)
            recordFluidValueDiagnostic(command, started: started, result: .success,
                                       resultRevision: authoringDocument.revision, failure: nil)
            return true
        } catch let error as FluidValueCommandError {
            fluidValueFailure = error
            lastFluidValueAnnouncement = error.localizedDescription
            announcementPoster.post(lastFluidValueAnnouncement)
            let result: FluidValueDiagnosticResult = switch error {
            case .cancelled: .cancelled
            case .stale: .stale
            default: .failure
            }
            recordFluidValueDiagnostic(command, started: started, result: result,
                                       resultRevision: nil, failure: error)
            return false
        } catch {
            fluidValueFailure = .stale
            lastFluidValueAnnouncement = FluidValueCommandError.stale.localizedDescription
            announcementPoster.post(lastFluidValueAnnouncement)
            recordFluidValueDiagnostic(command, started: started, result: .failure,
                                       resultRevision: nil, failure: .stale)
            return false
        }
    }

    private func recordFluidValueDiagnostic(_ command: FluidValueCommand, started: UInt64,
                                            result: FluidValueDiagnosticResult,
                                            resultRevision: UInt64?, failure: FluidValueCommandError?) {
        let elapsed = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
        let record = FluidValueDiagnosticFactory.make(
            command: command, durationMilliseconds: elapsed, resultRevision: resultRevision,
            result: result, failure: failure)
        Task { await fluidValueDiagnostics.append(record) }
    }

    func cancelFluidValueDraft(target: FluidValueTarget? = nil) {
        fluidValueFailure = nil
        fluidValueAnnouncementContext = responsiveInspectorEditContext
        fluidValueAnnouncementTarget = target
        lastFluidValueAnnouncement = "Smooth-scaling draft cancelled; saved content is unchanged"
        announcementPoster.post(lastFluidValueAnnouncement)
    }

    func containerLayoutResponsiveSource(for field: ContainerLayoutField) -> String? {
        // OD-167 (lane E2U): a content box has one Inner spacing at every screen size.
        if selectedCanonicalNodes.contains(where: { ContainerLayoutCommandRegistry.usesContentBoxInnerSpacing(field, node: $0) }) {
            return CanonicalInnerSpacing.oneValueNote
        }
        let values = selectedCanonicalNodes.filter { ContainerLayoutCommandRegistry.supports(field, kind: $0.kind) }
            .compactMap { ResponsiveContainerLayoutResolver.value(for: field, node: $0,
                breakpoint: viewportPreset.responsiveBreakpoint,
                viewportWidth: viewportLayoutWidth)?.2 }
        guard let first = values.first, values.dropFirst().allSatisfy({ $0 == first }) else {
            return values.isEmpty ? nil : "Mixed layout sources"
        }
        return first == .baseDesktop && viewportPreset == .desktop ? "Desktop base" : first.label
    }

    func containerLayoutHasFluidValue(for field: ContainerLayoutField) -> Bool {
        let target: FluidValueTarget? = switch field {
        case .padding: .padding
        case .gap: .gap
        default: nil
        }
        guard let target else { return false }
        return selectedCanonicalNodes.contains {
            ContainerLayoutCommandRegistry.supports(field, kind: $0.kind)
                && !ContainerLayoutCommandRegistry.usesContentBoxInnerSpacing(field, node: $0)
                && CanonicalFluidValueCodec.value(for: target, node: $0) != nil
        }
    }

    func hasContainerLayoutOverride(_ field: ContainerLayoutField) -> Bool {
        let breakpoint = viewportPreset.responsiveBreakpoint
        guard breakpoint != .desktop else { return false }
        return selectedCanonicalNodes.contains {
            $0.insertionProperty(ResponsiveContainerLayoutResolver.key(field, breakpoint: breakpoint)) != nil
        }
    }

    func containerLayoutAvailability(for field: ContainerLayoutField) -> TransformAvailability {
        guard let plan = canvasRenderPlan, let pageID = effectiveSelectedPageID else {
            return .disabled("Wait for the canvas, then select a Section, Stack, or Grid.")
        }
        let sample: ContainerLayoutValue = switch field {
        case .padding, .gap: .number(0)
        case .columns: .number(1)
        case .axis: .axis(.vertical)
        case .alignment: .alignment(.start)
        }
        do {
            _ = try containerLayoutRegistry.prepare(.init(
                identity: .init(editID: GeometryInspectorEditID(), documentID: authoringDocument.id,
                    pageID: pageID, revision: authoringDocument.revision,
                    sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration),
                orderedNodeIDs: selectionState.orderedIDs, field: field, value: sample,
                provenance: .automation, cancelled: false,
                breakpoint: viewportPreset.responsiveBreakpoint
            ), in: authoringDocument, context: transformValidationContext)
            return .enabled
        } catch ContainerLayoutError.noChanges {
            return .enabled
        } catch {
            return .disabled(error.localizedDescription)
        }
    }

    @discardableResult
    func commitContainerLayout(
        field: ContainerLayoutField,
        value: ContainerLayoutValue?,
        provenance: ContainerLayoutProvenance,
        draftScope: LayoutInspectorDraftScope? = nil
    ) -> Bool {
        if let draftScope, draftScope != layoutInspectorDraftScope || !layoutInspectorHasCurrentScene {
            containerLayoutFailure = draftScope == layoutInspectorDraftScope ? .staleRenderer : .selectionMismatch
            return false
        }
        guard let plan = canvasRenderPlan, let pageID = effectiveSelectedPageID else { return false }
        let started = DispatchTime.now().uptimeNanoseconds
        let command = ContainerLayoutCommand(
            identity: .init(editID: GeometryInspectorEditID(), documentID: authoringDocument.id,
                pageID: pageID, revision: authoringDocument.revision,
                sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration),
            orderedNodeIDs: selectionState.orderedIDs,
            field: field,
            value: value,
            provenance: provenance,
            cancelled: false,
            breakpoint: viewportPreset.responsiveBreakpoint,
            removesOverride: value == nil && viewportPreset.responsiveBreakpoint != .desktop
        )
        do {
            let priorSelection = selectionState
            let prepared = try containerLayoutRegistry.prepare(
                command, in: authoringDocument, context: transformValidationContext
            )
            _ = try documentSession.execute(prepared.documentCommand)
            pendingSelectionAfterInspectorEdit = priorSelection
            containerLayoutFailure = nil
            let reset = value == nil
                ? (viewportPreset.responsiveBreakpoint == .desktop ? " reset to default" : " override removed")
                : " committed for \(viewportPreset.title)"
            let skipped = prepared.skippedNodeIDs.isEmpty
                ? ""
                : "; \(prepared.skippedNodeIDs.count) incompatible selection\(prepared.skippedNodeIDs.count == 1 ? "" : "s") unchanged"
            lastContainerLayoutAnnouncement = "\(field.title)\(reset) for \(prepared.applicableNodeIDs.count) container\(prepared.applicableNodeIDs.count == 1 ? "" : "s")\(skipped)"
            containerLayoutAnnouncementContext = .init(
                breakpoint: command.breakpoint,
                orderedNodeIDs: command.orderedNodeIDs
            )
            announcementPoster.post(lastContainerLayoutAnnouncement)
            recordContainerLayoutDiagnostic(command, started: started, result: .success, failure: nil)
            return true
        } catch let error as ContainerLayoutError {
            containerLayoutFailure = error
            lastContainerLayoutAnnouncement = error.localizedDescription
            containerLayoutAnnouncementContext = .init(
                breakpoint: command.breakpoint,
                orderedNodeIDs: command.orderedNodeIDs
            )
            announcementPoster.post(lastContainerLayoutAnnouncement)
            let result: ContainerLayoutDiagnosticResult = error == .cancelled ? .cancelled
                : [.staleDocument, .staleRevision, .staleRenderer, .selectionMismatch].contains(error) ? .stale : .failure
            recordContainerLayoutDiagnostic(command, started: started, result: result, failure: error)
            return false
        } catch {
            containerLayoutFailure = .staleRevision
            lastContainerLayoutAnnouncement = ContainerLayoutError.staleRevision.localizedDescription
            containerLayoutAnnouncementContext = .init(
                breakpoint: command.breakpoint,
                orderedNodeIDs: command.orderedNodeIDs
            )
            announcementPoster.post(lastContainerLayoutAnnouncement)
            recordContainerLayoutDiagnostic(command, started: started, result: .stale, failure: .staleRevision)
            return false
        }
    }

    private func recordContainerLayoutDiagnostic(
        _ command: ContainerLayoutCommand,
        started: UInt64,
        result: ContainerLayoutDiagnosticResult,
        failure: ContainerLayoutError?
    ) {
        let record = ContainerLayoutDiagnosticFactory.make(
            command: command,
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000,
            resultRevision: result == .success ? authoringDocument.revision : nil,
            result: result,
            failure: failure
        )
        Task { await containerLayoutDiagnostics.append(record) }
    }

    func cancelContainerLayoutDraft(field: ContainerLayoutField) {
        containerLayoutFailure = nil
        lastContainerLayoutAnnouncement = "Container layout draft cancelled; committed layout is unchanged"
        containerLayoutAnnouncementContext = .init(
            breakpoint: viewportPreset.responsiveBreakpoint,
            orderedNodeIDs: selectionState.orderedIDs
        )
        announcementPoster.post(lastContainerLayoutAnnouncement)
        guard let plan = canvasRenderPlan, let pageID = effectiveSelectedPageID else { return }
        let command = ContainerLayoutCommand(
            identity: .init(
                editID: GeometryInspectorEditID(), documentID: authoringDocument.id,
                pageID: pageID, revision: authoringDocument.revision,
                sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration
            ),
            orderedNodeIDs: selectionState.orderedIDs,
            field: field,
            value: nil,
            provenance: .keyboard,
            cancelled: true,
            breakpoint: viewportPreset.responsiveBreakpoint
        )
        recordContainerLayoutDiagnostic(
            command,
            started: DispatchTime.now().uptimeNanoseconds,
            result: .cancelled,
            failure: .cancelled
        )
    }

    var responsiveVisibilityValue: ResponsiveVisibilityInspectorValue {
        responsiveVisibilityRegistry.value(in: authoringDocument, context: transformValidationContext,
                                           breakpoint: viewportPreset.responsiveBreakpoint)
    }

    var hasVisibilityOverrideAtCurrentBreakpoint: Bool {
        let breakpoint = viewportPreset.responsiveBreakpoint
        guard breakpoint != .desktop else { return false }
        return selectedCanonicalNodes.contains { $0.insertionProperty(ResponsiveVisibilityResolver.key(breakpoint)) != nil }
    }

    @discardableResult
    func commitResponsiveVisibility(_ visible: Bool?, provenance: ResponsiveVisibilityProvenance,
                                    expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        if let expectedContext, expectedContext != responsiveInspectorEditContext || !layoutInspectorHasCurrentScene {
            responsiveVisibilityFailure = .selectionMismatch
            lastResponsiveVisibilityAnnouncement = "Visibility context changed; review the current selection and breakpoint before trying again."
            responsiveVisibilityAnnouncementContext = .init(breakpoint: viewportPreset.responsiveBreakpoint,
                orderedNodeIDs: selectionState.orderedIDs)
            announcementPoster.post(lastResponsiveVisibilityAnnouncement)
            return false
        }
        guard let plan = canvasRenderPlan, let pageID = effectiveSelectedPageID else { return false }
        let started = DispatchTime.now().uptimeNanoseconds
        let command = ResponsiveVisibilityCommand(identity: .init(editID: GeometryInspectorEditID(),
            documentID: authoringDocument.id, pageID: pageID,
            revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration), orderedNodeIDs: selectionState.orderedIDs,
            breakpoint: viewportPreset.responsiveBreakpoint, visible: visible,
            provenance: provenance, cancelled: false)
        do {
            let prepared = try responsiveVisibilityRegistry.prepare(command, in: authoringDocument,
                                                                     context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            responsiveVisibilityFailure = nil
            let action = visible.map { $0 ? "shown" : "hidden" } ?? "reset to inherited visibility"
            lastResponsiveVisibilityAnnouncement = "\(prepared.applicableNodeIDs.count) object\(prepared.applicableNodeIDs.count == 1 ? "" : "s") \(action) at \(viewportPreset.title)"
            responsiveVisibilityAnnouncementContext = .init(
                breakpoint: viewportPreset.responsiveBreakpoint,
                orderedNodeIDs: selectionState.orderedIDs
            )
            announcementPoster.post(lastResponsiveVisibilityAnnouncement)
            recordResponsiveVisibilityDiagnostic(command, started: started, result: .success, failure: nil)
            return true
        } catch let error as ResponsiveVisibilityError {
            responsiveVisibilityFailure = error
            lastResponsiveVisibilityAnnouncement = error.localizedDescription
            responsiveVisibilityAnnouncementContext = .init(
                breakpoint: viewportPreset.responsiveBreakpoint,
                orderedNodeIDs: selectionState.orderedIDs
            )
            announcementPoster.post(lastResponsiveVisibilityAnnouncement)
            let result: ResponsiveVisibilityDiagnosticResult = error == .cancelled ? .cancelled
                : [.staleDocument, .staleRevision, .staleRenderer, .selectionMismatch].contains(error) ? .stale : .failure
            recordResponsiveVisibilityDiagnostic(command, started: started, result: result, failure: error)
            return false
        } catch {
            responsiveVisibilityFailure = .staleRevision
            lastResponsiveVisibilityAnnouncement = ResponsiveVisibilityError.staleRevision.localizedDescription
            responsiveVisibilityAnnouncementContext = .init(
                breakpoint: viewportPreset.responsiveBreakpoint,
                orderedNodeIDs: selectionState.orderedIDs
            )
            announcementPoster.post(lastResponsiveVisibilityAnnouncement)
            recordResponsiveVisibilityDiagnostic(command, started: started, result: .stale, failure: .staleRevision)
            return false
        }
    }

    /// Lane C4 (owner 2026-12-01 3:14 PM EST): Rename / Lock / Unlock from the
    /// layer context menu and the Inspector. One history entry; a refusal is
    /// announced and changes nothing. `pageID` defaults to the effective page; a
    /// shared site header/footer object resolves to its graph in the registry.
    @discardableResult
    func commitLayerEdit(_ edit: LayerEdit, pageID: PageID? = nil) -> Bool {
        guard let pageID = pageID ?? effectiveSelectedPageID else {
            lastLayerEditAnnouncement = LayerEditError.missingPage.localizedDescription
            announcementPoster.post(lastLayerEditAnnouncement)
            return false
        }
        do {
            let prepared = try LayerCommandRegistry().prepare(edit, pageID: pageID, in: authoringDocument)
            _ = try documentSession.execute(prepared.command)
            lastLayerEditAnnouncement = prepared.announcement
        } catch {
            lastLayerEditAnnouncement = error.localizedDescription
            announcementPoster.post(lastLayerEditAnnouncement)
            return false
        }
        announcementPoster.post(lastLayerEditAnnouncement)
        return true
    }

    // MARK: Lane E1U (ADR-0166 / OD-166): workspace command hooks

    /// Rename… (Layers/Pages rows, canvas, Selection menu, Quick Open); the
    /// sheet is hosted by `LayerRenameSheetHost`. Editor state only.
    @Published var layerRenameRequest: LayerRenameRequest?
    /// A registry command chosen in Quick Open; it runs after the sheet closes.
    private var pendingQuickOpenCommand: (id: WorkspaceCommandID, documentID: DocumentID)?

    /// The one selected object as the Layers list shows it (name, owning page).
    var renamableSelectionTarget: SelectionTargetSnapshot? {
        guard selectionState.count == 1, let id = selectionState.primaryID else { return nil }
        return layerTargets.first { $0.id == id }
    }

    /// C4's refusal (navigation links, page structure, instances, shared
    /// content from a page that does not use it) or "select one object".
    func layerRenameAvailability(_ target: SelectionTargetSnapshot? = nil) -> CommandAvailability {
        guard let target = target ?? renamableSelectionTarget else {
            return .disabled(reason: "Select one object to rename it.")
        }
        if let refusal = LayerCommandRegistry.renameRefusal(nodeID: target.id, pageID: target.pageID, in: authoringDocument) {
            return .disabled(reason: refusal)
        }
        return .enabled
    }

    /// Opens the Rename Layer sheet; a refusal is announced and nothing opens.
    @discardableResult
    func requestLayerRename(_ target: SelectionTargetSnapshot? = nil) -> Bool {
        let availability = layerRenameAvailability(target)
        guard let target = target ?? renamableSelectionTarget, availability.isEnabled else {
            lastLayerEditAnnouncement = availability.disabledReason ?? "Select one object to rename it."
            announcementPoster.post(lastLayerEditAnnouncement)
            return false
        }
        lastLayerEditAnnouncement = ""
        layerRenameRequest = LayerRenameRequest(nodeID: target.id, pageID: target.pageID, currentName: target.name)
        return true
    }

    /// The selected objects in selection order as the Layers list shows them.
    private var selectedLayerTargets: [SelectionTargetSnapshot] {
        let byID = Dictionary(layerTargets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return selectionState.orderedIDs.compactMap { byID[$0] }
    }

    /// Every selected object is locked (the Lock command then reads Unlock).
    var selectionIsLocked: Bool {
        let targets = selectedLayerTargets
        return !targets.isEmpty && targets.allSatisfy(\.isLocked)
    }

    func layerLockAvailability() -> CommandAvailability {
        let targets = selectedLayerTargets
        guard let pageID = targets.first?.pageID else { return .disabled(reason: "Select an object to lock it.") }
        let locked = !targets.allSatisfy(\.isLocked)
        if let refusal = LayerCommandRegistry.lockRefusal(nodeIDs: targets.map(\.id), locked: locked,
                                                          pageID: pageID, in: authoringDocument) {
            return .disabled(reason: refusal)
        }
        return .enabled
    }

    /// Lock, or Unlock when every selected object is locked (one history entry).
    @discardableResult
    func toggleSelectionLock() -> Bool {
        let targets = selectedLayerTargets
        guard let pageID = targets.first?.pageID else { return false }
        return commitLayerEdit(.setLocked(targets.map(\.id), locked: !targets.allSatisfy(\.isLocked)), pageID: pageID)
    }

    func selectParentAvailability() -> CommandAvailability {
        guard selectionState.count == 1, let id = selectionState.primaryID else {
            return .disabled(reason: "Select one object first.")
        }
        return navigatorOutlineIndex.row(id)?.outlineParentID == nil
            ? .disabled(reason: "This object is not inside another object.") : .enabled
    }

    @discardableResult
    func selectParentOfSelection() -> Bool {
        guard selectionState.count == 1, let id = selectionState.primaryID,
              let parentID = navigatorOutlineIndex.row(id)?.outlineParentID else { return false }
        selectLayer(parentID)
        return true
    }

    /// Quick Open queues a command and closes; `completeQuickOpenDismissal` runs it.
    func queueQuickOpenCommand(_ id: WorkspaceCommandID) -> Bool {
        guard WorkspaceCommandRegistry.availability(id, in: self).isEnabled else { return false }
        pendingQuickOpenCommand = (id: id, documentID: authoringDocument.id)
        return true
    }

    /// Page › Header/Footer commands (ADR-0165): availability from the page's
    /// current mode; the edits go through `chooseSiteChromeMode` / the sheets.
    func siteChromeCommandAvailability(_ action: WorkspaceSiteChromeAction, role: PageFlowRole) -> CommandAvailability {
        guard pageEditingIsAvailable, !editingSiteChrome else {
            return .disabled(reason: "Finish editing the component or the site header and footer first.")
        }
        guard let pageID = effectiveSelectedPageID, let page = pages.first(where: { $0.id == pageID }) else {
            return .disabled(reason: "Choose a page first.")
        }
        let document = authoringDocument
        let noun = role == .footer ? "footer" : "header"
        let current = SiteChromeModeChoice(CanonicalSiteChrome.mode(role, page: page, document: document))
        let hasSite = CanonicalSiteChrome.siteRoot(role, in: document) != nil
        switch action {
        case .make:
            return current == .thisPageOnly ? .enabled : .disabled(reason: "This page has no \(noun) of its own to share.")
        case .use:
            if current == .site { return .disabled(reason: "This page already uses the site \(noun).") }
            return hasSite ? .enabled : .disabled(reason: "There is no site \(noun) yet. Make this page's \(noun) the site \(noun) first.")
        case .detach:
            return current == .site ? .enabled : .disabled(reason: "This page does not use the site \(noun).")
        case .removeFromPage:
            return current == .none ? .disabled(reason: "This page already has no \(noun).") : .enabled
        case .delete:
            return hasSite ? .enabled : .disabled(reason: "There is no site \(noun).")
        }
    }

    @discardableResult
    func performSiteChromeCommand(_ action: WorkspaceSiteChromeAction, role: PageFlowRole) -> Bool {
        guard siteChromeCommandAvailability(action, role: role).isEnabled, let pageID = effectiveSelectedPageID else { return false }
        switch action {
        case .make: presentSiteChromeSheet(.promote(role, from: pageID))
        // R7-F14 (lane F2): a refused choice (announced, nothing changed) is not a success.
        case .use: return chooseSiteChromeMode(.site, role: role, pageID: pageID)
        case .detach: return chooseSiteChromeMode(.thisPageOnly, role: role, pageID: pageID)
        case .removeFromPage: return chooseSiteChromeMode(.none, role: role, pageID: pageID)
        case .delete: presentSiteChromeSheet(.removeSite(role))
        }
        return true
    }

    /// LANE-PD-C3b remaining work: a selection that mixes shared site header/
    /// footer objects with objects of this page only can't take one property
    /// edit (the shared part changes every page). Shown in the canvas banner.
    var mixedSiteChromeSelectionMessage: String? {
        guard selectionState.count > 1, let role = sharedChromeRole(of: selectionState.orderedIDs),
              let page = activeAuthoringPage else { return nil }
        let document = authoringDocument
        guard selectionState.orderedIDs.contains(where: {
            EditingGraphResolver.sharedRole(of: $0, on: page, in: document) == nil
        }) else { return nil }
        let noun = role == .footer ? "footer" : "header"
        return "This selection mixes the site \(noun), shared by every page that uses it, with objects on this page only. "
            + "Select them separately to change their properties. Nothing changed."
    }

    private func recordResponsiveVisibilityDiagnostic(
        _ command: ResponsiveVisibilityCommand,
        started: UInt64,
        result: ResponsiveVisibilityDiagnosticResult,
        failure: ResponsiveVisibilityError?
    ) {
        let record = ResponsiveVisibilityDiagnosticFactory.make(
            command: command,
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000,
            resultRevision: result == .success ? authoringDocument.revision : nil,
            result: result,
            failure: failure
        )
        Task { await responsiveVisibilityDiagnostics.append(record) }
    }

    // Read-only projection shared with native Inspector groups, never a write path.
    var selectedCanonicalNodes: [DocumentNode] {
        guard let pageID = effectiveSelectedPageID,
              let stored = authoringDocument.pages.first(where: { $0.id == pageID }) else { return [] }
        // ADR-0165: shared site Header/Footer objects are read from the composed page.
        let page = SiteChromeProjection.composed(stored, in: authoringDocument)
        return selectionState.orderedIDs.compactMap { id in page.nodes.first(where: { $0.id == id }) }
    }

    var pageBackgroundUnavailableReason: String? {
        PageBackgroundPolicy.unavailableReason(in: activeAuthoringPage)
    }

    var isInspectingPageBackground: Bool {
        guard let root = PageBackgroundPolicy.root(in: activeAuthoringPage) else { return false }
        return selectionState.orderedIDs == [root.id]
    }

    var pageBackgroundSummary: String { pageBackgroundAppearance.summary }

    var pageBackgroundAppearance: (summary: String, color: CanonicalSolidColor?) {
        guard let root = PageBackgroundPolicy.root(in: activeAuthoringPage) else {
            return (pageBackgroundUnavailableReason ?? "Page Background unavailable", nil)
        }
        let document = authoringDocument
        let layers = LocalColorTokenResolver.resolvedLayers(for: root, in: document).filter(\.isEnabled)
        let solid = layers.count == 1 ? layers.first?.solidColor : nil
        if let status = LocalColorTokenResolver.status(for: root, in: document, target: .fill) {
            return (status, solid)
        }
        if layers.isEmpty {
            if !CanonicalReusableStyleIndex.appliedIDs(root).isEmpty,
               let index = try? CanonicalReusableStyleIndex(document: document),
               let appearance = try? CanonicalResolvedAppearance.resolve(node: root, index: index),
               let color = appearance.fill {
                return ("Inherited solid \(color.hexadecimalRGBA)", color)
            }
            return ("Transparent / None", nil)
        }
        if let solid { return ("Solid \(solid.hexadecimalRGBA)", solid) }
        if layers.count == 1 { return ("Linear gradient", nil) }
        return ("\(layers.count) enabled fill layers", nil)
    }

    /// Navigation only. Existing Design controls retain ownership of drafts,
    /// tokens and canonical transactions after the exact Root is selected.
    func revealPageBackground(pageID: PageID) {
        guard pageID == effectiveSelectedPageID, pageEditingIsAvailable,
              prepareForWorkspaceAction(.context) else { return }
        guard let root = PageBackgroundPolicy.root(in: activeAuthoringPage),
              pageBackgroundUnavailableReason == nil else {
            lastDesignInspectorAnnouncement = pageBackgroundUnavailableReason ?? "Page Background is unavailable."
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return
        }
        selectLayer(root.id)
        guard selectionState.orderedIDs == [root.id] else { return }
        inspectorTab = .design
    }

    func designInspectorFillValue() -> DesignInspectorValue {
        let nodes = selectedCanonicalNodes
        let local = LocalColorTokenResolver.fillValue(nodes: nodes, in: authoringDocument)
        guard let index = currentReusableStyleIndex() else { return local }
        let applicable = nodes.filter { AdvancedStyleCommandRegistry.appearanceKinds.contains($0.kind) }
        let values = applicable.map { node -> (CanonicalSolidColor?, PropertyOrigin) in
            if case .single(let color, let origin) = LocalColorTokenResolver.fillValue(nodes: [node], in: authoringDocument) {
                return (color, origin)
            }
            return ((try? CanonicalResolvedAppearance.resolve(node: node, index: index))?.fill, .authored)
        }
        guard let first = values.first, values.contains(where: { $0.0 != nil }) else { return local }
        guard values.allSatisfy({ $0.0 == first.0 }) else { return .mixed }
        guard let color = first.0 else { return local }
        return .single(color, first.1)
    }

    /// Applicability is a node capability, not the presence of an existing
    /// solid color. Omitted/None appearance must still allow authoring a fill.
    var canEditDesignSolidFill: Bool {
        selectedCanonicalNodes.contains { DesignInspectorCommandRegistry.fillKinds.contains($0.kind) }
    }

    func designInspectorOpacityValue() -> DesignInspectorOpacityValue {
        DesignInspectorCommandRegistry.opacityValue(nodes: selectedCanonicalNodes,
            reusableStyles: currentReusableStyleIndex())
    }

    func reusableAppearanceSource(_ property: ReusableAppearanceProperty) -> String {
        guard let index = currentReusableStyleIndex() else { return "Appearance source unavailable" }
        let nodes = selectedCanonicalNodes.filter {
            property == .fill ? AdvancedStyleCommandRegistry.appearanceKinds.contains($0.kind)
                : DesignInspectorCommandRegistry.resolvedOpacity(for: $0) != nil
        }
        let sources = nodes.map { node -> String in
            if property == .fill {
                if LocalColorTokenBinding.id(for: node) != nil { return "Base fill token binding" }
                if CanonicalImageFill.resolve(node) != nil { return "Base local image fill" }
                if let layers = CanonicalFillLayerCodec.layers(for: node) {
                    return layers.contains(where: \.isEnabled) ? "Base local fill layers" : "Explicit Transparent / None"
                }
                if CanonicalFillLayerCodec.legacySolidLayer(for: node) != nil { return "Base local solid fill" }
            } else if node.insertionProperty("style.opacity") != nil { return "Base local opacity" }
            let source = CanonicalReusableStyleIndex.appliedIDs(node).reversed().compactMap { index.byID[$0] }
                .first { property == .fill ? $0.fill != nil : $0.opacity != nil }
            return source.map { "Base linked \(property.rawValue): \($0.name)" } ?? "Default / omitted \(property.rawValue)"
        }
        guard let first = sources.first else { return "No applicable \(property.rawValue) source" }
        return sources.allSatisfy({ $0 == first }) ? first : "Mixed \(property.rawValue) sources"
    }

    func designInspectorBoxStyleValue() -> DesignBoxStyleValue {
        let nodes = selectedCanonicalNodes
        let base = DesignBoxStyleCommandRegistry.selectionValue(nodes: nodes)
        guard !nodes.isEmpty else { return base }
        let applicable = nodes.filter { DesignBoxStyleCommandRegistry.applicableKinds.contains($0.kind) }
        // SF-0510-003: show what the canvas draws, including linked
        // border/corners/shadow. Editing a shown linked value writes an
        // explicit override on the object; `reusableBoxSource` names the rule.
        let styleIndex = currentReusableStyleIndex()
        let values = applicable.compactMap { LocalColorTokenResolver.resolvedBoxStyle(for: $0,
            tokens: authoringDocument.colorTokens, reusableStyles: styleIndex) }
        guard let first = values.first else { return base }
        guard values.dropFirst().allSatisfy({ $0 == first }) else {
            return .mixed(applicableCount: applicable.count, skippedCount: nodes.count - applicable.count)
        }
        let origin: PropertyOrigin = applicable.contains { node in
            node.properties.contains { DesignBoxStyleCommandRegistry.isBoxAppearanceKey($0.key.rawValue)
                || $0.key.rawValue.hasPrefix(LocalColorTokenBinding.prefix) }
        } ? .authored : .defaulted
        return .single(first, origin)
    }

    /// Padding and content clipping are a deliberately bounded Frame/Section
    /// contract. Existing Stack/Grid/Button box appearance remains available
    /// through the same registry without being silently reclassified.
    var hasContentBoxSelection: Bool {
        selectedCanonicalNodes.contains { DesignBoxStyleCommandRegistry.contentBoxKinds.contains($0.kind) }
    }

    func typographyInspectorValue() -> TypographyInspectorValue {
        TypographyCommandRegistry.selectionValue(nodes: selectedCanonicalNodes)
    }

    var effectiveTypographySummary: String {
        let value = TypographyCommandRegistry.selectionValue(nodes: selectedCanonicalNodes,
            viewportWidth: viewportLayoutWidth)
        switch value {
        case .single(let typography, _):
            return "Rendered at \(viewportPreset.title) \(GeometryInspectorNumberParser.format(viewportLayoutWidth)) px: size \(GeometryInspectorNumberParser.format(typography.size)), line height \(GeometryInspectorNumberParser.format(typography.lineHeight))"
        case .mixed(let applicable, let skipped):
            return "Rendered typography: Mixed · \(applicable) applicable · \(skipped) skipped"
        case .unavailable(let reason): return reason
        }
    }

    var typographyRoleSummary: String {
        switch semanticElementInspectorValue() {
        case .single(let element, _):
            switch element {
            case .h1, .h2, .h3, .h4, .h5, .h6:
                return "Heading \(element.rawValue.dropFirst()) · <\(element.rawValue)> · font edits preserve heading level"
            case .p: return "Paragraph · <p> · font edits preserve authored text and sizing intent"
            default: return "Semantic HTML <\(element.rawValue)> · font edits do not change element semantics"
            }
        case .mixed: return "Mixed semantic roles · typography preserves each object's role"
        case .unavailable: return "Semantic role unavailable · no heading level is inferred from font size"
        }
    }

    func textForegroundInspectorStatus() -> String {
        let selected = selectedCanonicalNodes
        let nodes = selected.filter { $0.kind.isTextual }
        guard !nodes.isEmpty else { return "Select Text, Button, or Link to edit foreground color." }
        let skipped = selected.count - nodes.count
        let suffix = skipped == 0 ? "" : " · \(skipped) incompatible object\(skipped == 1 ? "" : "s") skipped"
        let values = nodes.map { node -> String in
            if let id = LocalColorTokenBinding.id(for: node, target: .textForeground) {
                return "token:\(id.description)"
            }
            return CanonicalTextForeground.literal(for: node)?.hexadecimalRGBA ?? "automatic"
        }
        guard let first = values.first, values.dropFirst().allSatisfy({ $0 == first }) else { return "Mixed foreground colors\(suffix)" }
        if first == "automatic" { return "Automatic foreground · defaulted\(suffix)" }
        if first.hasPrefix("token:") {
            return (LocalColorTokenResolver.status(for: nodes[0], in: authoringDocument, target: .textForeground)
                ?? "Bound text foreground token") + suffix
        }
        return "Authored foreground \(first)\(suffix)"
    }

    func textForegroundInspectorColor() -> CanonicalSolidColor? {
        let nodes = selectedCanonicalNodes.filter { $0.kind.isTextual }
        guard let firstNode = nodes.first else { return nil }
        let first = LocalColorTokenResolver.textForeground(for: firstNode, tokens: authoringDocument.colorTokens)
        guard nodes.dropFirst().allSatisfy({ LocalColorTokenResolver.textForeground(for: $0, tokens: authoringDocument.colorTokens) == first }) else { return nil }
        return first
    }

    func semanticElementInspectorValue() -> SemanticElementInspectorValue {
        SemanticElementCommandRegistry.selectionValue(nodes: selectedCanonicalNodes)
    }

    func accessibilityMetadataInspectorValue(
        _ field: CanonicalAccessibilityMetadata.Field
    ) -> AccessibilityMetadataInspectorValue {
        AccessibilityMetadataCommandRegistry.selectionValue(field: field, nodes: selectedCanonicalNodes)
    }

    @discardableResult
    func commitAccessibilityMetadata(
        _ edit: AccessibilityMetadataEdit,
        operation: String,
        provenance: DesignInspectorProvenance = .keyboard
    ) -> Bool {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else {
            lastDesignInspectorAnnouncement = AccessibilityMetadataCommandError.stale.localizedDescription
            return false
        }
        do {
            let prepared = try accessibilityMetadataRegistry.prepare(.init(
                identity: .init(documentID: authoringDocument.id, pageID: pageID,
                    revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
                    rendererGeneration: plan.identity.sceneGeneration),
                orderedNodeIDs: selectionState.orderedIDs, edit: edit,
                provenance: provenance, cancelled: false
            ), in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            let applied = prepared.applicableNodeIDs.count, skipped = prepared.skippedNodeIDs.count
            lastDesignInspectorAnnouncement = skipped == 0
                ? "Accessibility \(operation) committed for \(applied) object\(applied == 1 ? "" : "s")"
                : "Accessibility \(operation) committed for \(applied) object\(applied == 1 ? "" : "s"); skipped \(skipped) dedicated-schema object\(skipped == 1 ? "" : "s")"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch let error as AccessibilityMetadataCommandError {
            lastDesignInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        } catch {
            lastDesignInspectorAnnouncement = "Accessibility \(operation) could not commit; metadata is unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
    }

    @discardableResult
    func commitSemanticElement(_ edit: SemanticElementEdit, operation: String, provenance: DesignInspectorProvenance = .keyboard) -> Bool {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else {
            lastDesignInspectorAnnouncement = SemanticElementCommandError.stale.localizedDescription
            return false
        }
        do {
            let prepared = try semanticElementRegistry.prepare(.init(
                identity: .init(documentID: authoringDocument.id, pageID: pageID,
                    revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
                    rendererGeneration: plan.identity.sceneGeneration),
                orderedNodeIDs: selectionState.orderedIDs, edit: edit,
                provenance: provenance, cancelled: false
            ), in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            let applied = prepared.applicableNodeIDs.count, skipped = prepared.skippedNodeIDs.count
            lastDesignInspectorAnnouncement = skipped == 0
                ? "Semantic element (operation) committed for (applied) object\(applied == 1 ? "" : "s")"
                : "Semantic element (operation) committed for (applied) object\(applied == 1 ? "" : "s"); skipped (skipped) incompatible object\(skipped == 1 ? "" : "s")"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch let error as SemanticElementCommandError {
            lastDesignInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        } catch {
            lastDesignInspectorAnnouncement = "Semantic element (operation) could not commit; metadata is unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
    }

    var typographyResolutionStatus: String? {
        guard let plan = canvasRenderPlan, plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else { return "Waiting for current font resolution" }
        let selected = Set(selectionState.orderedIDs)
        let missing = plan.authoredObjects.compactMap { object -> String? in
            guard selected.contains(object.id), let typography = object.typography,
                  typography.usesFallback else { return nil }
            return typography.authoredFamily
        }
        guard !missing.isEmpty else { return nil }
        return "Font unavailable: \(missing.sorted().joined(separator: ", ")). Using the system fallback; authored family is preserved."
    }

    @discardableResult
    func commitTypography(_ edit: TypographyEdit, operation: String, provenance: DesignInspectorProvenance = .keyboard,
                          draftScope: LayoutInspectorDraftScope? = nil,
                          expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        if let expectedContext, expectedContext != responsiveInspectorEditContext || !layoutInspectorHasCurrentScene {
            lastDesignInspectorAnnouncement = TypographyCommandError.stale.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
        if let draftScope, draftScope != layoutInspectorDraftScope {
            lastDesignInspectorAnnouncement = "Typography context changed. Draft retained; Escape cancels before editing the new context."
            return false
        }
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else {
            lastDesignInspectorAnnouncement = TypographyCommandError.stale.localizedDescription
            return false
        }
        do {
            let prepared = try typographyRegistry.prepare(.init(
                identity: .init(documentID: authoringDocument.id, pageID: pageID,
                    revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
                    rendererGeneration: plan.identity.sceneGeneration),
                orderedNodeIDs: selectionState.orderedIDs, edit: edit,
                provenance: provenance, cancelled: false
            ), in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            let applied = prepared.applicableNodeIDs.count, skipped = prepared.skippedNodeIDs.count
            lastDesignInspectorAnnouncement = skipped == 0
                ? "Typography \(operation) committed for \(applied) object\(applied == 1 ? "" : "s")"
                : "Typography \(operation) committed for \(applied) object\(applied == 1 ? "" : "s"); skipped \(skipped) incompatible object\(skipped == 1 ? "" : "s")"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch TypographyCommandError.noChanges {
            // Native focus loss may reconcile an already committed draft.
            // It is a successful no-op, not a red validation failure or a
            // second history entry.
            lastDesignInspectorAnnouncement = "Typography unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch let error as TypographyCommandError {
            lastDesignInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        } catch {
            lastDesignInspectorAnnouncement = "Typography \(operation) could not commit; text style is unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
    }

    // SF-0508-002/004/005: one owned, revision/selection-bound paint preview.
    // The cloned document is used only by scene preparation, never persistence.
    private struct DesignStylePreview {
        let owner: UUID
        let context: ResponsiveInspectorEditContext
        let document: CanonicalDocument
        let command: DocumentCommand
        let operation: String
        let applicable: Int
        let skipped: Int
        /// Case labels of the edit ("box.cornerRadius"), never its values.
        let field: String
    }
    let designStyleCancellation = PassthroughSubject<Void, Never>()
    private var designStylePreview: DesignStylePreview?

    var previewedDesignStyleNode: DocumentNode? {
        guard selectionState.orderedIDs.count == 1, let pageID = effectiveSelectedPageID else { return nil }
        return (designStylePreview?.document ?? authoringDocument).pages.first { $0.id == pageID }?.nodes.first { $0.id == selectionState.orderedIDs[0] }
    }

    @discardableResult
    func previewDesignStyle(_ edit: DesignStylePreviewEdit, owner: UUID,
                            expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        if let expectedContext, expectedContext != responsiveInspectorEditContext {
            lastDesignInspectorAnnouncement = "The color edit belongs to an earlier context. Press Escape and retry."
            return false
        }
        if let previous = designStylePreview, previous.owner != owner {
            guard finishDesignStylePreview(owner: previous.owner) else { return false }
        }
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else {
            lastDesignInspectorAnnouncement = "Wait for the current canvas before editing appearance."
            return false
        }
        let identity = DesignInspectorOperationIdentity(documentID: authoringDocument.id,
            pageID: pageID, revision: authoringDocument.revision,
            sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration)
        do {
            let command: DocumentCommand
            let applicable: Int, skipped: Int
            switch edit {
            case .fill(let value):
                let prepared = try designInspectorRegistry.prepare(.init(identity: identity,
                    orderedNodeIDs: selectionState.orderedIDs, edit: value,
                    provenance: .picker, cancelled: false), in: authoringDocument,
                    context: transformValidationContext)
                command = prepared.documentCommand
                applicable = prepared.applicableNodeIDs.count; skipped = prepared.skippedNodeIDs.count
            case .opacity(let value):
                let prepared = try designInspectorRegistry.prepare(.init(identity: identity,
                    orderedNodeIDs: selectionState.orderedIDs, edit: .opacity(value),
                    provenance: .picker, cancelled: false), in: authoringDocument,
                    context: transformValidationContext)
                command = prepared.documentCommand
                applicable = prepared.applicableNodeIDs.count; skipped = prepared.skippedNodeIDs.count
            case .typography(let value):
                let prepared = try typographyRegistry.prepare(.init(identity: identity,
                    orderedNodeIDs: selectionState.orderedIDs, edit: value,
                    provenance: .picker, cancelled: false), in: authoringDocument,
                    context: transformValidationContext)
                command = prepared.documentCommand
                applicable = prepared.applicableNodeIDs.count; skipped = prepared.skippedNodeIDs.count
            case .effect(let value):
                let prepared = try DecorativeEffectCommandRegistry.prepare(value, identity: identity,
                    orderedNodeIDs: selectionState.orderedIDs, document: authoringDocument,
                    context: transformValidationContext)
                command = prepared.documentCommand
                applicable = prepared.applicableNodeIDs.count; skipped = prepared.skippedNodeIDs.count
            case .box(let value):
                let prepared = try designBoxStyleRegistry.prepare(.init(identity: identity,
                    orderedNodeIDs: selectionState.orderedIDs, edit: value,
                    provenance: .picker, cancelled: false), in: authoringDocument,
                    context: transformValidationContext)
                command = prepared.documentCommand
                applicable = prepared.applicableNodeIDs.count; skipped = prepared.skippedNodeIDs.count
            }
            var draft = authoringDocument
            _ = try documentSession.registry.apply(command, to: &draft)
            try draft.validate()
            let operation: String
            switch edit {
            case .fill(.replaceSolid), .fill(.setSolidColor): operation = "solid-fill"
            case .opacity: operation = "opacity"
            case .effect(.motion): operation = "motion"
            case .effect(.events): operation = "interaction"
            case .effect(.overlay): operation = "overlay"
            case .effect(.visibility): operation = "visibility"
            case .effect(.pageVariables): operation = "page-variables"
            case .effect(.textBinding): operation = "text-binding"
            default: operation = "appearance"
            }
            objectWillChange.send()
            designStylePreview = .init(owner: owner, context: responsiveInspectorEditContext,
                                       document: draft, command: command, operation: operation, applicable: applicable, skipped: skipped,
                                       field: Self.designStyleFieldName(edit))
            scheduleScenePreparation()
            return true
        } catch DesignInspectorError.noChanges {
            cancelDesignStylePreview(owner: owner); return true
        } catch TypographyCommandError.noChanges {
            cancelDesignStylePreview(owner: owner); return true
        } catch DesignBoxStyleError.noChanges {
            cancelDesignStylePreview(owner: owner); return true
        } catch {
            lastDesignInspectorAnnouncement = error.localizedDescription
            // SF-1101-006 / SF-1106-006 (ADR-0066): a refused motion, interaction, overlay,
            // visibility, variable or text-value edit is spoken, like a committed one.
            if case .effect = edit { announcementPoster.post(lastDesignInspectorAnnouncement) }
            return false
        }
    }

    @discardableResult
    func finishDesignStylePreview(owner: UUID) -> Bool {
        guard let preview = designStylePreview, preview.owner == owner else { return true }
        designStylePreview = nil
        guard preview.context == responsiveInspectorEditContext else {
            scheduleScenePreparation(); return false
        }
        do {
            // SF-0306-005 (ADR-0133): repeated stepper clicks or slider
            // adjustments of one field of one selection are one undo step.
            // Another field, a selection or page change, Undo/Redo and saving
            // all end the run.
            _ = try documentSession.executeCoalescing(preview.command, key: TransactionCoalescingKey(
                kind: "design-style." + preview.field,
                identifiers: [preview.owner.uuidString] + selectionState.orderedIDs.map(\.description)),
                at: coalescingNow())
            lastDesignInspectorAnnouncement = "Design \(preview.operation) committed for \(preview.applicable) object\(preview.applicable == 1 ? "" : "s")"
                + (preview.skipped == 0 ? "" : "; skipped \(preview.skipped) incompatible object\(preview.skipped == 1 ? "" : "s")")
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch {
            scheduleScenePreparation()
            lastDesignInspectorAnnouncement = error.localizedDescription
            return false
        }
    }

    /// Names the edited field so only repeated adjustments of that field
    /// coalesce. Uses enum case labels only, so no authored value is kept.
    private static func designStyleFieldName(_ edit: DesignStylePreviewEdit) -> String {
        let outer = Mirror(reflecting: edit).children.first
        let inner = outer.flatMap { child -> String? in
            let mirror = Mirror(reflecting: child.value)
            guard mirror.displayStyle == .enum else { return nil }
            return mirror.children.first?.label ?? String(describing: child.value)
        }
        return [outer?.label ?? String(describing: edit), inner].compactMap { $0 }.joined(separator: ".")
    }

    func cancelDesignStylePreview(owner: UUID) {
        guard designStylePreview?.owner == owner else { return }
        designStylePreview = nil
        scheduleScenePreparation()
    }

    @discardableResult
    func commitDesignBoxStyle(_ edit: DesignBoxStyleEdit, operation: String, provenance: DesignInspectorProvenance = .keyboard) -> Bool {
        guard let pageID = effectiveSelectedPageID,
              let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else {
            lastDesignInspectorAnnouncement = DesignBoxStyleError.stale.localizedDescription
            return false
        }
        do {
            let prepared = try designBoxStyleRegistry.prepare(.init(
                identity: .init(
                    documentID: authoringDocument.id, pageID: pageID,
                    revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
                    rendererGeneration: plan.identity.sceneGeneration
                ),
                orderedNodeIDs: selectionState.orderedIDs,
                edit: edit,
                provenance: provenance,
                cancelled: false
            ), in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            let applied = prepared.applicableNodeIDs.count, skipped = prepared.skippedNodeIDs.count
            lastDesignInspectorAnnouncement = skipped == 0
                ? "Design \(operation) committed for \(applied) object\(applied == 1 ? "" : "s")"
                : "Design \(operation) committed for \(applied) object\(applied == 1 ? "" : "s"); skipped \(skipped) incompatible object\(skipped == 1 ? "" : "s")"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch DesignBoxStyleError.noChanges {
            lastDesignInspectorAnnouncement = "Appearance unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch let error as DesignBoxStyleError {
            lastDesignInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        } catch {
            lastDesignInspectorAnnouncement = "Design \(operation) could not commit; appearance is unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
    }

    var reusableStyleDefinitions: [CanonicalReusableStyleDefinition] {
        currentReusableStyleIndex()?.orderedDefinitions ?? []
    }

    var reusableStyleCapture: Result<ReusableStyleSelectionCapture, AdvancedStyleCommandError> {
        do {
            return .success(try AdvancedStyleCommandRegistry.captureSelection(selectedCanonicalNodes,
                in: authoringDocument, styleIndex: currentReusableStyleIndex()))
        }
        catch let error as AdvancedStyleCommandError { return .failure(error) }
        catch { return .failure(.unavailable("The current appearance cannot be captured safely.")) }
    }

    var reusableStyleUsage: [ReusableStyleID: (objects: Int, pages: Int)] {
        var counts: [ReusableStyleID: Int] = [:]
        var pages: [ReusableStyleID: Set<PageID>] = [:]
        for page in authoringDocument.pages {
            for node in page.nodes {
                for id in CanonicalReusableStyleIndex.appliedIDs(node) {
                    counts[id, default: 0] += 1
                    pages[id, default: []].insert(page.id)
                }
            }
        }
        return Dictionary(uniqueKeysWithValues: counts.map {
            ($0.key, (objects: $0.value, pages: pages[$0.key]?.count ?? 0))
        })
    }

    var selectedReusableStyleLinkCounts: [ReusableStyleID: Int] {
        var result: [ReusableStyleID: Int] = [:]
        for node in selectedCanonicalNodes where AdvancedStyleCommandRegistry.appearanceKinds.contains(node.kind) {
            for id in CanonicalReusableStyleIndex.appliedIDs(node) { result[id, default: 0] += 1 }
        }
        return result
    }

    // MARK: SF-0510 linked border / corners / shadow (Inspector)

    /// SF-0510-007: one style index per document value. A single Inspector
    /// refresh reads box sources, linked-only state, availability and capture
    /// many times; rebuilding the index for each read scans every node of the
    /// project. Keyed by the exact document value: the comparison is cheap
    /// while the document is unchanged and exact when it is not.
    private var reusableStyleIndexCache: (document: CanonicalDocument, index: CanonicalReusableStyleIndex?)?

    /// The current document's reusable-style index, or nil when it is invalid.
    func currentReusableStyleIndex() -> CanonicalReusableStyleIndex? {
        let document = authoringDocument
        if let cache = reusableStyleIndexCache, cache.document == document { return cache.index }
        let index = try? CanonicalReusableStyleIndex(document: document)
        reusableStyleIndexCache = (document: document, index: index)
        return index
    }

    private func linkedBoxResolutions() -> [CanonicalBoxStyleResolution] {
        guard let index = currentReusableStyleIndex() else { return [] }
        return selectedCanonicalNodes.filter { AdvancedStyleCommandRegistry.appearanceKinds.contains($0.kind) }
            .compactMap { CanonicalLinkedBoxStyleResolver.resolve(node: $0, tokens: authoringDocument.colorTokens, index: index) }
    }

    nonisolated private static func source(_ property: ReusableBoxProperty, of resolution: CanonicalBoxStyleResolution) -> CanonicalBoxAppearanceSource {
        switch property {
        case .border: resolution.borderSource
        case .cornerRadius: resolution.cornerRadiusSource
        case .shadow: resolution.shadowSource
        }
    }

    /// Pure text; callable from non-isolated contexts (Inspector confirmations).
    nonisolated static func boxPropertyTitle(_ property: ReusableBoxProperty) -> String {
        switch property {
        case .border: "border"
        case .cornerRadius: "corner radius"
        case .shadow: "shadow"
        }
    }

    /// SF-0510-003: which rule supplies the selection's border, corner radius
    /// or shadow, in the same wording as the fill/opacity sources.
    func reusableBoxSource(_ property: ReusableBoxProperty) -> String {
        let title = Self.boxPropertyTitle(property)
        guard let index = currentReusableStyleIndex() else {
            return "Appearance source unavailable"
        }
        let sources = linkedBoxResolutions().map { resolution -> String in
            switch Self.source(property, of: resolution) {
            case .local: return "Base local \(title)"
            case .linked(let id): return "Base linked \(title): \(index.byID[id]?.name ?? "missing style")"
            case .unset: return "Default / omitted \(title)"
            }
        }
        guard let first = sources.first else { return "No applicable \(title) source" }
        return sources.allSatisfy({ $0 == first }) ? first : "Mixed \(title) sources"
    }

    /// True when every applicable selected object takes this group only from
    /// a linked style, so removing it here would change nothing. The Inspector
    /// disables Remove and explains how to override or unlink instead.
    func selectionBoxGroupIsLinked(_ property: ReusableBoxProperty) -> Bool {
        let resolutions = linkedBoxResolutions()
        return !resolutions.isEmpty && resolutions.allSatisfy {
            if case .linked = Self.source(property, of: $0) { return true }
            return false
        }
    }

    var reusableBoxCapture: Result<ReusableBoxSelectionCapture, AdvancedStyleCommandError> {
        do {
            return .success(try AdvancedStyleCommandRegistry.captureBoxSelection(selectedCanonicalNodes,
                in: authoringDocument, styleIndex: currentReusableStyleIndex()))
        }
        catch let error as AdvancedStyleCommandError { return .failure(error) }
        catch { return .failure(.unavailable("The current border, corners and shadow cannot be captured safely.")) }
    }

    /// Same registry validation as the commit, so the button is enabled only
    /// when "Use Linked …" would succeed for the whole selection.
    func linkedBoxAvailability(_ property: ReusableBoxProperty) -> TransformAvailability {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            return .disabled("Wait for the current canvas before resetting appearance.")
        }
        let command = AdvancedStyleCommand(identity: .init(documentID: authoringDocument.id,
            pageID: pageID, revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration), orderedNodeIDs: selectionState.orderedIDs,
            edit: .useLinkedBox(property), provenance: .accessibility, cancelled: false)
        do {
            _ = try advancedStyleRegistry.prepare(command, in: authoringDocument, context: transformValidationContext,
                                                  styleIndex: currentReusableStyleIndex())
            return .enabled
        } catch AdvancedStyleCommandError.noChanges {
            return .disabled("No local \(Self.boxPropertyTitle(property)) override remains to reset.")
        } catch { return .disabled(error.localizedDescription) }
    }

    func linkedAppearanceAvailability(_ property: ReusableAppearanceProperty) -> TransformAvailability {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            return .disabled("Wait for the current canvas before resetting appearance.")
        }
        let command = AdvancedStyleCommand(identity: .init(documentID: authoringDocument.id,
            pageID: pageID, revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration), orderedNodeIDs: selectionState.orderedIDs,
            edit: .useLinkedAppearance(property), provenance: .accessibility, cancelled: false)
        do {
            _ = try advancedStyleRegistry.prepare(command, in: authoringDocument, context: transformValidationContext,
                                                  styleIndex: currentReusableStyleIndex())
            return .enabled
        } catch AdvancedStyleCommandError.noChanges {
            return .disabled("No local \(property.rawValue) override remains to reset.")
        } catch { return .disabled(error.localizedDescription) }
    }

    var selectedPositioning: CanonicalPositioning? {
        let values = selectedCanonicalNodes.compactMap(CanonicalPositioning.resolve)
        guard values.count == selectedCanonicalNodes.count, let first = values.first,
              values.dropFirst().allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    var selectedPositioningContainingBlock: String {
        guard let node = selectedCanonicalNodes.first else { return "No selection" }
        switch node.parent {
        case .page: return "Page artboard"
        case .node(let id): return activeAuthoringPage?.nodes.first(where: { $0.id == id })?.name ?? "Unavailable container"
        }
    }

    var selectedReusableStyleIDs: [ReusableStyleID]? {
        let values = selectedCanonicalNodes.compactMap { try? CanonicalReusableStyleIndex.strictlyDecodedAppliedIDs($0) }
        guard values.count == selectedCanonicalNodes.count, let first = values.first,
              values.dropFirst().allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    func selectedStateVariant(
        _ state: CanonicalInteractionStyleState
    ) -> (id: UUID, fill: CanonicalSolidColor?, opacity: Double?)? {
        guard state != .default else { return nil }
        let prefix = CanonicalReusableStyleIndex.stateNamespace + state.rawValue + "."
        let values = selectedCanonicalNodes.compactMap { node -> (UUID, CanonicalSolidColor?, Double?)? in
            guard let raw = node.insertionStringProperty(prefix + "id"), let id = UUID(uuidString: raw) else { return nil }
            return (id, node.insertionStringProperty(prefix + "fill").flatMap { CanonicalSolidColor.parse(hexadecimal: $0) },
                    node.insertionNumberProperty(prefix + "opacity"))
        }
        guard values.count == selectedCanonicalNodes.count, let first = values.first,
              values.dropFirst().allSatisfy({ $0.0 == first.0 && $0.1 == first.1 && $0.2 == first.2 }) else { return nil }
        return (id: first.0, fill: first.1, opacity: first.2)
    }

    @discardableResult
    func commitAdvancedStyle(
        _ edit: AdvancedStyleEdit,
        operation: String,
        provenance: DesignInspectorProvenance = .keyboard,
        cancelled: Bool = false,
        expectedContext: ResponsiveInspectorEditContext? = nil
    ) -> Bool {
        if let expectedContext, expectedContext != responsiveInspectorEditContext || !layoutInspectorHasCurrentScene {
            lastDesignInspectorAnnouncement = AdvancedStyleCommandError.stale.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else {
            lastDesignInspectorAnnouncement = AdvancedStyleCommandError.stale.localizedDescription
            return false
        }
        let command = AdvancedStyleCommand(
            identity: .init(documentID: authoringDocument.id, pageID: pageID,
                revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
                rendererGeneration: plan.identity.sceneGeneration),
            orderedNodeIDs: selectionState.orderedIDs, edit: edit,
            provenance: provenance, cancelled: cancelled
        )
        do {
            let prepared = try advancedStyleRegistry.prepare(
                command, in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            let record = AdvancedStyleDiagnosticFactory.make(
                command: command, resultRevision: authoringDocument.revision,
                result: .success, failure: nil)
            Task { await advancedStyleDiagnostics.append(record) }
            let skipped = prepared.skippedNodeIDs.count
            lastDesignInspectorAnnouncement = skipped == 0
                ? "\(operation) committed for \(prepared.applicableNodeIDs.count) object\(prepared.applicableNodeIDs.count == 1 ? "" : "s")"
                : "\(operation) committed; \(skipped) incompatible object\(skipped == 1 ? " was" : "s were") unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch let error as AdvancedStyleCommandError {
            if error == .noChanges {
                lastDesignInspectorAnnouncement = "\(operation) unchanged"
                announcementPoster.post(lastDesignInspectorAnnouncement)
                return true
            }
            let result: AdvancedStyleDiagnosticResult = switch error {
            case .cancelled: .cancelled
            case .stale: .stale
            default: .failure
            }
            let record = AdvancedStyleDiagnosticFactory.make(
                command: command, resultRevision: nil, result: result, failure: error)
            Task { await advancedStyleDiagnostics.append(record) }
            lastDesignInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        } catch {
            lastDesignInspectorAnnouncement = "\(operation) could not commit; positioning and styles are unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
    }

    func cancelAdvancedStyleDraft() {
        lastDesignInspectorAnnouncement = "Style draft cancelled; committed positioning and styles are unchanged"
        announcementPoster.post(lastDesignInspectorAnnouncement)
    }

    /// A scene-facing projection of canonical v1 layers across the complete
    /// selection. Exact shared stacks remain addressable by stable IDs;
    /// differing stacks are presented as mixed instead of borrowing rows from
    /// the primary selection.
    func designInspectorFillLayerSelectionValue() -> DesignFillLayerSelectionValue {
        DesignInspectorCommandRegistry.fillLayerSelectionValue(nodes: selectedCanonicalNodes)
    }

    func designInspectorFillLayers() -> [CanonicalFillLayer] {
        guard case .shared(let layers, _, _) = designInspectorFillLayerSelectionValue() else {
            return []
        }
        return layers
    }

    var designInspectorLayerEditingReason: String? {
        switch designInspectorFillLayerSelectionValue() {
        case .unavailable(let reason):
            return reason
        case .mixed(let count, let skipped):
            let skippedText = skipped == 0
                ? ""
                : " \(skipped) incompatible selection\(skipped == 1 ? " is" : "s are") unchanged."
            return "\(count) selected object\(count == 1 ? " has" : "s have") different fill-layer stacks. Select one object or make their stacks identical before editing ordered rows.\(skippedText)"
        case .shared(_, _, _):
            return nil
        }
    }

    var designInspectorLayerSelectionSummary: String? {
        guard case .shared(_, let applicable, let skipped) = designInspectorFillLayerSelectionValue(),
              applicable > 1 || skipped > 0 else { return nil }
        let shared = "Shared fill-layer stack across \(applicable) compatible object\(applicable == 1 ? "" : "s")."
        guard skipped > 0 else { return shared }
        return "\(shared) \(skipped) incompatible selection\(skipped == 1 ? " remains" : "s remain") unchanged."
    }

    @discardableResult
    func commitDesignFillLayer(_ edit: DesignFillLayerEdit, operation: String, provenance: DesignInspectorProvenance = .picker) -> Bool {
        guard let pageID = effectiveSelectedPageID,
              let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else {
            designInspectorFailure = .stale
            return false
        }
        do {
            let prepared = try designInspectorRegistry.prepare(.init(
                identity: .init(
                    documentID: authoringDocument.id,
                    pageID: pageID,
                    revision: authoringDocument.revision,
                    sceneID: plan.identity.sceneID,
                    rendererGeneration: plan.identity.sceneGeneration
                ),
                orderedNodeIDs: selectionState.orderedIDs,
                edit: edit,
                provenance: provenance,
                cancelled: false
            ), in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            designInspectorFailure = nil
            let applied = prepared.applicableNodeIDs.count
            let skipped = prepared.skippedNodeIDs.count
            if skipped == 0 {
                lastDesignInspectorAnnouncement = "Design \(operation) committed for \(applied) object\(applied == 1 ? "" : "s")"
            } else {
                let reasons = Set(prepared.skippedReasons.values).sorted().joined(separator: ", ")
                lastDesignInspectorAnnouncement = "Design \(operation) committed for \(applied) object\(applied == 1 ? "" : "s"); skipped \(skipped) incompatible object\(skipped == 1 ? "" : "s"): \(reasons)"
            }
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch DesignInspectorError.noChanges {
            designInspectorFailure = nil
            lastDesignInspectorAnnouncement = "Design appearance is unchanged."
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch let error as DesignInspectorError {
            designInspectorFailure = error
            lastDesignInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        } catch {
            designInspectorFailure = .stale
            lastDesignInspectorAnnouncement = "Design \(operation) could not commit; appearance is unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
    }

    @discardableResult
    func commitDesignFill(_ color: CanonicalSolidColor?, provenance: DesignInspectorProvenance = .picker) -> Bool {
        // The established colour well and hexadecimal path now compile to the
        // v1 layer registry as well. That atomically adapts legacy fill data
        // on first edit and never leaves v4 channels as a competing source.
        commitDesignFillLayer(.replaceSolid(color), operation: "solid-fill", provenance: provenance)
    }

    var localColorTokens: [LocalColorToken] { authoringDocument.colorTokens }
    var localColorTokenRevision: UInt64 { authoringDocument.revision }

    func selectedColorTokenStatus(target: LocalColorTarget = .fill) -> String? {
        let nodes = selectedCanonicalNodes
        let bound = nodes.compactMap { LocalColorTokenBinding.id(for: $0, target: target) }
        guard let first = bound.first else { return nil }
        guard bound.count == nodes.count, bound.allSatisfy({ $0 == first }) else {
            return "Mixed color-token bindings · \(bound.count) of \(nodes.count) selected objects bound"
        }
        return nodes.first.flatMap { LocalColorTokenResolver.status(for: $0, in: authoringDocument, target: target) }
    }

    func colorTokenTargetStatus(_ target: LocalColorTarget) -> String {
        let nodes = selectedCanonicalNodes
        guard !nodes.isEmpty else { return "Select an object to bind a color token." }
        let applicable = nodes.filter { node in
            guard !node.selectionBooleanProperty("locked"), !node.selectionBooleanProperty("hidden") else { return false }
            switch target {
            case .fill: return [.frame, .section, .stack, .grid].contains(node.kind)
                && DesignInspectorCommandRegistry.resolvedLayers(for: node).contains { $0.kind == .solid && $0.isEnabled }
            case .border: return DesignBoxStyleCommandRegistry.resolvedStyle(for: node)?.border != nil
            case .outerShadow: return DesignBoxStyleCommandRegistry.resolvedStyle(for: node)?.shadow != nil
            case .textForeground: return node.kind.isTextual && CanonicalTextForeground.literal(for: node) != nil
            }
        }
        if applicable.isEmpty { return "No applicable \(target.displayName.lowercased()) color; add the authored appearance first." }
        let skipped = nodes.count - applicable.count
        return "\(applicable.count) applicable" + (skipped == 0 ? "" : "; \(skipped) incompatible or unavailable")
    }

    var hasBoundColorTokenSelection: Bool {
        selectedCanonicalNodes.contains { LocalColorTokenBinding.id(for: $0) != nil }
    }

    func hasBoundColorTokenSelection(target: LocalColorTarget) -> Bool {
        selectedCanonicalNodes.contains { LocalColorTokenBinding.id(for: $0, target: target) != nil }
    }

    @discardableResult
    func commitLocalColorToken(_ edit: LocalColorTokenEdit, expectedRevision: UInt64) -> Bool {
        let document = authoringDocument
        guard let plan = canvasRenderPlan,
              plan.identity.documentID == document.id,
              plan.identity.revision == document.revision else {
            lastDesignInspectorAnnouncement = LocalColorTokenCommandError.stale.localizedDescription
            return false
        }
        do {
            let command = try LocalColorTokenCommandRegistry.prepare(
                edit, in: document, expectedDocumentID: document.id,
                expectedRevision: expectedRevision, pageID: effectiveSelectedPageID,
                selectedNodeIDs: selectionState.orderedIDs
            )
            _ = try documentSession.execute(command)
            lastDesignInspectorAnnouncement = "Color token edit committed"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch let error as LocalColorTokenCommandError {
            lastDesignInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        } catch {
            lastDesignInspectorAnnouncement = "Color token edit could not commit; project colors are unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
    }

    @discardableResult
    func commitDesignOpacity(percent: Double, provenance: DesignInspectorProvenance = .keyboard,
                             expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        guard percent.isFinite, (0...100).contains(percent) else {
            designInspectorFailure = .invalidOpacity
            lastDesignInspectorAnnouncement = DesignInspectorError.invalidOpacity.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
        return commitDesignEdit(.opacity(percent / 100), operation: "opacity", provenance: provenance,
                                expectedContext: expectedContext)
    }

    func cancelDesignInspectorDraft() {
        designStyleCancellation.send()
        if let preview = designStylePreview { cancelDesignStylePreview(owner: preview.owner) }
        designInspectorFailure = nil
        lastDesignInspectorAnnouncement = "Design Inspector draft cancelled; committed appearance is unchanged"
        announcementPoster.post(lastDesignInspectorAnnouncement)
    }

    private func commitDesignEdit(_ edit: DesignInspectorEdit, operation: String, provenance: DesignInspectorProvenance,
                                  expectedContext: ResponsiveInspectorEditContext? = nil) -> Bool {
        if let expectedContext,
           (expectedContext != responsiveInspectorEditContext || !layoutInspectorHasCurrentScene) {
            designInspectorFailure = .stale
            lastDesignInspectorAnnouncement = DesignInspectorError.stale.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
        guard let pageID = effectiveSelectedPageID,
              let plan = canvasRenderPlan,
              plan.identity.documentID == authoringDocument.id,
              plan.identity.revision == authoringDocument.revision else {
            designInspectorFailure = .stale
            return false
        }
        do {
            let prepared = try designInspectorRegistry.prepare(.init(identity: .init(documentID: authoringDocument.id, pageID: pageID, revision: authoringDocument.revision, sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration), orderedNodeIDs: selectionState.orderedIDs, edit: edit, provenance: provenance, cancelled: false), in: authoringDocument, context: transformValidationContext)
            _ = try documentSession.execute(prepared.documentCommand)
            designInspectorFailure = nil
            let skipped = prepared.skippedNodeIDs.count
            if skipped == 0 {
                lastDesignInspectorAnnouncement = "Design \(operation) committed for \(prepared.applicableNodeIDs.count) object\(prepared.applicableNodeIDs.count == 1 ? "" : "s")"
            } else {
                // The view owns no canonical styling policy: the registry has
                // already validated and named the inapplicable subset.  Keep
                // the announcement count/reason based (never authored names
                // or values) so mixed selection is truthful and redacted.
                let reasons = Set(prepared.skippedReasons.values)
                    .sorted()
                    .joined(separator: ", ")
                lastDesignInspectorAnnouncement = "Design \(operation) committed for \(prepared.applicableNodeIDs.count) object\(prepared.applicableNodeIDs.count == 1 ? "" : "s"); skipped \(skipped) incompatible object\(skipped == 1 ? "" : "s"): \(reasons)"
            }
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return true
        } catch let error as DesignInspectorError {
            if error == .noChanges {
                designInspectorFailure = nil
                lastDesignInspectorAnnouncement = "Design \(operation) unchanged"
                return true
            }
            designInspectorFailure = error
            lastDesignInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        } catch {
            designInspectorFailure = .stale
            lastDesignInspectorAnnouncement = "Design \(operation) could not commit; appearance is unchanged"
            announcementPoster.post(lastDesignInspectorAnnouncement)
            return false
        }
    }

    var geometryInspectorApplicabilityMessage: String? {
        guard let pageID = effectiveSelectedPageID,
              let page = authoringDocument.pages.first(where: { $0.id == pageID }) else {
            return nil
        }
        let unsupported = selectionState.orderedIDs.compactMap { id in
            page.nodes.first(where: { $0.id == id })
        }.filter { !GeometryInspectorCommandRegistry.supportsFixedGeometry($0.kind) }
        guard !unsupported.isEmpty else { return nil }
        return "\(unsupported.count) selected object\(unsupported.count == 1 ? "" : "s") do not support fixed geometry and will remain unchanged."
    }

    func geometryInspectorAvailability(for field: GeometryInspectorField) -> TransformAvailability {
        // Owner 2026-12-01 2:18 PM (lane C1): X/Y of an object its container
        // lays out would write layout.x/y the layout ignores.
        if field == .x || field == .y, geometryPositionIsContainerLaidOut {
            return .disabled(Self.containerLaidOutMoveExplanation)
        }
        guard let plan = canvasRenderPlan,
              let pageID = effectiveSelectedPageID,
              !selectionState.isEmpty else {
            return .disabled("Select an object with editable geometry after the canvas is ready.")
        }
        let command = GeometryInspectorCommand(
            identity: .init(
                editID: GeometryInspectorEditID(),
                documentID: authoringDocument.id,
                pageID: pageID,
                revision: authoringDocument.revision,
                sceneID: plan.identity.sceneID,
                rendererGeneration: plan.identity.sceneGeneration
            ),
            orderedNodeIDs: selectionState.orderedIDs,
            field: field,
            value: field.requiresPositiveValue ? TransformPolicy.minimumDimension : 0,
            provenance: .automation,
            breakpoint: viewportPreset.responsiveBreakpoint
        )
        let document = authoringDocument
        let context = transformValidationContext
        let registry = geometryInspectorRegistry
        let key = GeometryInspectorAvailabilityCache.Key(scope: layoutInspectorDraftScope,
            revision: document.revision, renderer: plan.identity, context: context)
        return geometryInspectorAvailabilityCache.resolve(field, key: key) {
            do {
                _ = try registry.prepare(command, in: document, context: context)
                return .enabled
            } catch {
                return .disabled(error.localizedDescription)
            }
        }
    }

    @discardableResult
    func commitGeometryInspectorValue(
        _ value: Double,
        field: GeometryInspectorField,
        provenance: GeometryInspectorProvenance,
        draftScope: LayoutInspectorDraftScope? = nil,
        relativeDelta: Double? = nil
    ) -> Bool {
        // Owner 2026-12-01 2:18 PM (lane C1): refused, announced, nothing written.
        if field == .x || field == .y, geometryPositionIsContainerLaidOut {
            lastGeometryInspectorAnnouncement = Self.containerLaidOutMoveExplanation
            announcementPoster.post(lastGeometryInspectorAnnouncement)
            return false
        }
        if let draftScope, draftScope != layoutInspectorDraftScope || !layoutInspectorHasCurrentScene {
            geometryInspectorFailure = draftScope == layoutInspectorDraftScope ? .staleRenderer : .selectionMismatch
            lastGeometryInspectorAnnouncement = draftScope == layoutInspectorDraftScope
                ? "Waiting for the current layout. Your draft is retained; retry when it is ready."
                : "Layout context changed. Escape cancels the retained draft; no value changed."
            announcementPoster.post(lastGeometryInspectorAnnouncement)
            return false
        }
        guard let plan = canvasRenderPlan, let pageID = effectiveSelectedPageID else { return false }
        let command = GeometryInspectorCommand(
            identity: .init(
                editID: GeometryInspectorEditID(),
                documentID: authoringDocument.id,
                pageID: pageID,
                revision: authoringDocument.revision,
                sceneID: plan.identity.sceneID,
                rendererGeneration: plan.identity.sceneGeneration
            ),
            orderedNodeIDs: selectionState.orderedIDs,
            field: field,
            value: value,
            provenance: provenance,
            breakpoint: viewportPreset.responsiveBreakpoint,
            relativeDelta: relativeDelta
        )
        let started = DispatchTime.now().uptimeNanoseconds
        do {
            let prepared = try geometryInspectorRegistry.prepare(
                command, in: authoringDocument, context: transformValidationContext
            )
            _ = try documentSession.execute(prepared.documentCommand)
            geometryInspectorFailure = nil
            let skippedCount = prepared.skippedNodeIDs.count
            // SF-0703-004: a relative edit also skips objects whose own result
            // would be out of range, so its message says so.
            let subset = skippedCount == 0 ? ""
                : relativeDelta == nil ? "; \(skippedCount) unsupported selection\(skippedCount == 1 ? "" : "s") unchanged"
                : "; \(skippedCount) unchanged (out of range or not editable)"
            // SF-0703-002/005: a relative edit names its change and how many objects it changed.
            let changedCount = selectionState.orderedIDs.count - prepared.skippedNodeIDs.count
            lastGeometryInspectorAnnouncement = relativeDelta.map { delta in
                "\(field.title) changed by \(delta > 0 ? "+" : "−")\(GeometryInspectorNumberParser.format(abs(delta))) on \(changedCount) object\(changedCount == 1 ? "" : "s")\(subset)"
            } ?? "\(field.title) committed\(subset)"
            announcementPoster.post(lastGeometryInspectorAnnouncement)
            recordGeometryInspectorDiagnostic(command, started: started, success: true, failure: nil)
            return true
        } catch let error as GeometryInspectorError {
            geometryInspectorFailure = error
            lastGeometryInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastGeometryInspectorAnnouncement)
            recordGeometryInspectorDiagnostic(command, started: started, success: false, failure: error)
            return false
        } catch let error as CommandExecutionError {
            let mapped: GeometryInspectorError = switch error {
            case .cancelled: .cancelled
            case .revisionExhausted: .revisionExhausted
            case .disabled: .staleRevision
            case .invalidResult: .invalidValue
            }
            geometryInspectorFailure = mapped
            lastGeometryInspectorAnnouncement = mapped.localizedDescription
            announcementPoster.post(lastGeometryInspectorAnnouncement)
            recordGeometryInspectorDiagnostic(command, started: started, success: false, failure: mapped)
            return false
        } catch {
            return false
        }
    }

    @discardableResult
    func resetGeometryOverrides(provenance: GeometryInspectorProvenance = .keyboard) -> Bool {
        guard viewportPreset != .desktop, let plan = canvasRenderPlan, let pageID = effectiveSelectedPageID else { return false }
        let commands = GeometryInspectorField.allCases.map { field in
            GeometryInspectorCommand(identity: .init(editID: GeometryInspectorEditID(), documentID: authoringDocument.id,
                pageID: pageID, revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
                rendererGeneration: plan.identity.sceneGeneration), orderedNodeIDs: selectionState.orderedIDs,
                field: field, value: 0, provenance: provenance,
                breakpoint: viewportPreset.responsiveBreakpoint, removesOverride: true)
        }
        do {
            let prepared = try commands.compactMap { command -> DocumentCommand? in
                do { return try geometryInspectorRegistry.prepare(command, in: authoringDocument,
                    context: transformValidationContext).documentCommand }
                catch GeometryInspectorError.noApplicableTargets { return nil }
            }
            guard !prepared.isEmpty else { throw GeometryInspectorError.noApplicableTargets }
            _ = try documentSession.execute(.batch(prepared))
            geometryInspectorFailure = nil
            lastGeometryInspectorAnnouncement = "Removed custom size and position for \(viewportPreset.title); uses Smooth scaling where set, otherwise Desktop values"
            announcementPoster.post(lastGeometryInspectorAnnouncement)
            return true
        } catch let error as GeometryInspectorError {
            geometryInspectorFailure = error; lastGeometryInspectorAnnouncement = error.localizedDescription
            announcementPoster.post(lastGeometryInspectorAnnouncement); return false
        } catch { return false }
    }

    func cancelGeometryInspectorDraft() {
        geometryInspectorFailure = nil
        lastGeometryInspectorAnnouncement = "Layout Inspector edit cancelled"
        announcementPoster.post(lastGeometryInspectorAnnouncement)
    }

    private func recordGeometryInspectorDiagnostic(
        _ command: GeometryInspectorCommand,
        started: UInt64,
        success: Bool,
        failure: GeometryInspectorError?
    ) {
        let result: GeometryInspectorDiagnosticResult = success ? .success : failure == .cancelled
            ? .cancelled
            : [.staleDocument, .staleRevision, .staleRenderer].contains(failure ?? .invalidValue)
                ? .stale
                : .failure
        let record = GeometryInspectorDiagnosticFactory.make(
            command: command,
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000,
            resultRevision: success ? authoringDocument.revision : nil,
            result: result,
            failure: failure
        )
        Task { await geometryInspectorDiagnostics.append(record) }
    }

    func selectionAvailability(_ name: SelectionCommandName) -> SelectionCommandAvailability {
        guard let scene = selectionScene else { return .disabled("The canvas scene is not ready.") }
        return selectionRegistry.availability(
            for: SelectionCommand(name, expectedIdentity: scene.identity, provenance: .menu),
            state: selectionState,
            scene: scene
        )
    }

    func performSelectionCommand(
        _ name: SelectionCommandName,
        targetID: NodeID? = nil,
        provenance: SelectionProvenance
    ) {
        guard prepareForWorkspaceAction(.context) else { return }
        adoptSelectionCommand(name, targetID: targetID, provenance: provenance)
    }
    private func adoptSelectionCommand(
        _ name: SelectionCommandName, targetID: NodeID? = nil, provenance: SelectionProvenance
    ) {
        guard let scene = selectionScene else { return }
        cancelTransform()
        let start = DispatchTime.now().uptimeNanoseconds
        let prior = selectionState
        do {
            let command = SelectionCommand(
                name, targetID: targetID,
                expectedIdentity: scene.identity,
                provenance: provenance
            )
            _ = try selectionRegistry.apply(command, to: &selectionState, scene: scene)
            selectionFailure = nil
            if selectionState != prior {
                resetDesignInspectorContextForSelectionChange()
                // SF-0306-005: a new selection starts a new undo step.
                documentSession.endCoalescing()
            }
            rebuildSelectionOverlay()
            announceSelection()
            recordSelectionDiagnostic(name, start: start, result: .success, repair: nil, failure: nil)
        } catch let error as SelectionCommandError {
            selectionState = prior
            selectionFailure = error
            let result: SelectionDiagnosticResult = error == .staleScene ? .stale : .failure
            recordSelectionDiagnostic(name, start: start, result: result, repair: nil, failure: String(describing: error))
        } catch {
            selectionState = prior
        }
    }

    /// Inspector operation feedback is scoped to the exact selection that
    /// produced it. Retaining a mixed-edit announcement after a replacement
    /// selection makes the visible inspector contradict its disabled state.
    /// This is editor presentation state only; it never affects history or
    /// canonical document data.
    private func resetDesignInspectorContextForSelectionChange() {
        designInspectorFailure = nil
        lastDesignInspectorAnnouncement = DesignInspectorSelectionPresentation.contextAnnouncement(
            selectionCount: selectionState.count
        )
    }

    @discardableResult
    func beginCanvasSelectionGesture(_ point: WorldPoint, modifier: SelectionPointerModifier) -> Bool {
        if textEditingSession.isActive {
            commitTextEditing()
        }
        if let kind = InsertionKind(rawValue: selectedTool.rawValue), kind != .image {
            commitInsertion(kind, at: point, provenance: .pointer, keepsToolArmed: true)
            return false
        }
        guard selectedTool == .select, let plan = canvasRenderPlan, let scene = selectionScene,
              plan.identity == scene.identity else { return false }
        // Owner 2026-12-01 11:58 (U4): a plain click passes through a Header's or
        // Footer's structural row; the click then selects the Header/Footer on
        // mouse-up (commitCanvasSelectionMarquee). Shift/Command are unchanged.
        let passThrough: Set<NodeID> = modifier == .replace ? canvasClickThroughChromeRowIDs : []
        let eligible = Set(scene.orderedSelectableTargets.map(\.id)).subtracting(passThrough)
        if let id = CanvasRendererCore().hitTest(point, in: plan, eligibleIDs: eligible) {
            let command: SelectionCommandName = switch modifier {
            case .replace: .replace
            case .add: .add
            case .toggle: .toggle
            }
            performSelectionCommand(command, targetID: id, provenance: .pointer)
            return false
        }
        selectionMarqueeDraft = .init(identity: scene.identity, start: point, current: point,
                                       modifier: modifier)
        selectionMarqueePresentation = .init(frame: selectionMarqueeDraft!.frame,
                                              rule: selectionMarqueeDraft!.rule,
                                              candidateCount: 0)
        lastSelectionAnnouncement = modifier == .replace
            ? "Marquee selection started" : "Additive marquee selection started"
        return true
    }

    func updateCanvasSelectionMarquee(to point: WorldPoint) {
        explainRefusedPointerDrag(to: point)
        guard var draft = selectionMarqueeDraft, let scene = selectionScene,
              draft.identity == scene.identity else { cancelCanvasSelectionMarquee(); return }
        draft.current = point
        selectionMarqueeDraft = draft
        let command = SelectionMarqueeCommand(identity: draft.identity, frame: draft.frame,
            rule: draft.rule, modifier: draft.modifier, cancelled: false)
        let count = (try? SelectionMarqueeResolver.targetIDs(for: command, in: scene).count) ?? 0
        selectionMarqueePresentation = .init(frame: draft.frame, rule: draft.rule,
                                              candidateCount: count)
    }

    /// Owner decision 2026-12-01 11:58 (U4): a Header's or Footer's managed
    /// Content row and automatic Navigation stack (`CanonicalPageChrome.ownsFrame`)
    /// are structure, not objects to click: a plain canvas click passes through
    /// them to their Header/Footer. Layers can still select them.
    private var canvasClickThroughChromeRowIDs: Set<NodeID> {
        // ADR-0165: a shared site Header/Footer is spliced into the displayed page.
        guard let page = activeDisplayedPage else { return [] }
        var rows = Set<NodeID>()
        for owner in page.nodes where [PageFlowRole.header, .footer].contains(CanonicalPageFlow.role(owner)) {
            if let content = CanonicalPageChrome.reference(CanonicalPageChrome.contentKey, on: owner) {
                rows.insert(content)
            }
            if !CanonicalPageChrome.isCustom(owner),
               let navigation = CanonicalPageChrome.reference(CanonicalPageChrome.navigationKey, on: owner) {
                rows.insert(navigation)
            }
        }
        return rows
    }

    func commitCanvasSelectionMarquee() {
        guard let draft = selectionMarqueeDraft, let scene = selectionScene else {
            cancelCanvasSelectionMarquee(); return
        }
        // Lane PBM / U4 (SF-0402-002/003): a click (no drag) that missed every
        // object of a drilled-in container selects the enclosing object under the
        // pointer, so a Header/Footer/Section/Frame's empty area selects it. It
        // never climbs past the isolation root. Shift/Command clicks, real
        // marquee drags and page-level clicks are unchanged.
        let clickSlop = 2 / viewportState.zoom.value
        if draft.modifier == .replace, draft.identity == scene.identity,
           draft.frame.size.width <= clickSlop, draft.frame.size.height <= clickSlop,
           let plan = canvasRenderPlan, plan.identity == scene.identity,
           let id = scene.enclosingHit(ceiling: isolationRootID, passThrough: canvasClickThroughChromeRowIDs, hit: { eligible in
               CanvasRendererCore().hitTest(draft.start, in: plan, eligibleIDs: eligible)
           }) {
            selectionMarqueeDraft = nil
            selectionMarqueePresentation = nil
            adoptSelectionScope(for: id)
            performSelectionCommand(.replace, targetID: id, provenance: .pointer)
            return
        }
        let prior = selectionState
        let start = DispatchTime.now().uptimeNanoseconds
        let operation: SelectionCommandName = switch draft.modifier {
        case .replace: .replace
        case .add: .add
        case .toggle: .toggle
        }
        do {
            _ = try selectionRegistry.applyMarquee(
                .init(identity: draft.identity, frame: draft.frame, rule: draft.rule,
                      modifier: draft.modifier, cancelled: false),
                to: &selectionState, scene: scene)
            selectionFailure = nil
            selectionMarqueeDraft = nil
            selectionMarqueePresentation = nil
            if selectionState != prior { resetDesignInspectorContextForSelectionChange() }
            rebuildSelectionOverlay()
            announceSelection()
            recordSelectionDiagnostic(operation, start: start,
                result: .success, repair: nil, failure: nil)
        } catch let error as SelectionCommandError {
            selectionState = prior
            selectionFailure = error
            selectionMarqueeDraft = nil
            selectionMarqueePresentation = nil
            lastSelectionAnnouncement = error.localizedDescription
            announcementPoster.post(lastSelectionAnnouncement)
            recordSelectionDiagnostic(operation, start: start, result: .failure,
                                      repair: nil, failure: String(describing: error))
        } catch {
            selectionState = prior
            cancelCanvasSelectionMarquee()
        }
    }

    func cancelCanvasSelectionMarquee() {
        guard selectionMarqueeDraft != nil || selectionMarqueePresentation != nil else { return }
        selectionMarqueeDraft = nil
        selectionMarqueePresentation = nil
        lastSelectionAnnouncement = "Marquee selection cancelled; prior selection unchanged"
        announcementPoster.post(lastSelectionAnnouncement)
    }

    func selectCanvasPoint(_ point: WorldPoint, modifier: SelectionPointerModifier) {
        if beginCanvasSelectionGesture(point, modifier: modifier) {
            commitCanvasSelectionMarquee()
        }
    }

    var textEditingPresentation: InlineTextEditorPresentation? {
        guard let draft = textEditingSession.draft else { return nil }
        let renderObject = canvasRenderPlan?.authoredObjects.first(where: {
            $0.id == draft.activation.identity.nodeID
        })
        guard let frame = renderObject?.frame ?? retainedTextEditingFrame else { return nil }
        return InlineTextEditorPresentation(
            identity: draft.activation.identity,
            text: draft.text,
            selection: draft.selection,
            frame: frame,
            typography: renderObject?.typography,
            baseDirection: canvasDefaultReadsRightToLeft ? .rightToLeft : .natural
        )
    }

    var textEditingStatus: String {
        switch textEditingSession.phase {
        case .inactive: "Text editing inactive"
        case .drafting:
            "Editing text (\(textEditingSession.draft?.text.utf8.count ?? 0) bytes)"
        case .previewing:
            "Previewing text edit (\(textEditingSession.draft?.text.utf8.count ?? 0) bytes)"
        case .composing:
            "Composing text (\(textEditingSession.draft?.text.utf8.count ?? 0) bytes)"
        case .committing: "Committing text edit…"
        case .cancelled: "Text edit cancelled"
        case .failed(let error, _): error.localizedDescription
        }
    }

    func textEditingAvailability(
        nodeID: NodeID,
        provenance: TextEditProvenance = .menu
    ) -> TextEditAvailability {
        guard canvasRenderPlan != nil else {
            return .disabled("The rendered canvas is not ready.")
        }
        return textEditingRegistry.availability(
            nodeID: nodeID,
            provenance: provenance,
            in: authoringDocument,
            context: textEditingValidationContext
        )
    }

    @discardableResult
    func beginTextEditing(
        nodeID: NodeID,
        provenance: TextEditProvenance
    ) -> Bool {
        // OD-038 part 4c (ADR-0085): the canvas shows a translation, not the
        // text this editor would change.
        if canvasShownLocaleID != nil {
            lastTextEditingAnnouncement = SiteCanvasLanguage.textEditingRefusal
            announcementPoster.post(lastTextEditingAnnouncement)
            return false
        }
        // ADR-0165 (D4 first slice): shared text is edited in Edit Site Header.
        if let refusal = sharedChromeDirectManipulationRefusal([nodeID]) {
            lastTextEditingAnnouncement = refusal
            announcementPoster.post(lastTextEditingAnnouncement)
            return false
        }
        // OD-090 part 1b (D-090-c A): text is edited on the mirrored default too;
        // the editor sits at the drawn frame with the exported alignment and the
        // default language's base direction (`textEditingPresentation`).
        if textEditingSession.isActive {
            guard textEditingSession.draft?.activation.identity.nodeID != nodeID else {
                return true
            }
            commitTextEditing()
            guard !textEditingSession.isActive else { return false }
        }
        cancelInsertion(resetTool: true)
        cancelTransform()
        cancelGuideEditing()
        let start = DispatchTime.now().uptimeNanoseconds
        do {
            let activation = try textEditingRegistry.activate(
                nodeID: nodeID,
                provenance: provenance,
                in: authoringDocument,
                context: textEditingValidationContext
            )
            if selectionState.orderedIDs != [nodeID] {
                adoptSelectionScope(for: nodeID)
                performSelectionCommand(.replace, targetID: nodeID, provenance: .lifecycleRepair)
            }
            guard selectionState.orderedIDs == [nodeID] else { return false }
            // Selection crosses the workspace edit boundary. Establish it
            // before opening the draft, otherwise that boundary immediately
            // commits the just-created session before NSTextView can compose.
            retainedTextEditingFrame = canvasRenderPlan?.authoredObjects.first(where: {
                $0.id == nodeID
            })?.frame
            textEditingSession.begin(activation)
            textEditingFailure = nil
            lastTextEditingAnnouncement = "Editing plain text"
            announcementPoster.post(lastTextEditingAnnouncement)
            return true
        } catch let error as TextEditError {
            textEditingFailure = error
            lastTextEditingAnnouncement = error.localizedDescription
            announcementPoster.post(lastTextEditingAnnouncement)
            if let draft = textEditingSession.draft {
                recordTextEditingDiagnostic(
                    "activate",
                    draft: draft,
                    start: start,
                    result: [.staleDocument, .stalePage, .staleRevision, .staleRenderer]
                        .contains(error) ? .stale : .failure,
                    failure: error
                )
            } else {
                let record = TextEditDiagnosticFactory.makeActivationFailure(
                    nodeID: nodeID,
                    pageID: effectiveSelectedPageID ?? textEditingValidationContext.activePageID,
                    durationMilliseconds: Double(
                        DispatchTime.now().uptimeNanoseconds - start
                    ) / 1_000_000,
                    failure: error
                )
                Task { await textEditingDiagnostics.append(record) }
            }
            return false
        } catch {
            return false
        }
    }

    @discardableResult
    func beginTextEditing(
        at point: WorldPoint,
        provenance: TextEditProvenance
    ) -> Bool {
        guard let plan = canvasRenderPlan,
              let id = CanvasRendererCore().hitTest(point, in: plan),
              authoringDocument.pages
                .flatMap(\.nodes)
                .first(where: { $0.id == id })?.kind == .text else {
            return false
        }
        return beginTextEditing(nodeID: id, provenance: provenance)
    }

    func updateTextEditingDraft(
        text: String,
        selection: TextEditRange,
        markedRange: TextEditRange?
    ) {
        guard textEditingSession.isActive else { return }
        guard text.utf8.count <= InlineTextEditingPolicy.maximumTextBytes,
              InlineTextEditingPolicy.validatesContent(text),
              selection.isValid(in: text),
              markedRange?.isValid(in: text) != false else {
            textEditingFailure = text.utf8.count > InlineTextEditingPolicy.maximumTextBytes
                ? .textLimitExceeded : .invalidText
            return
        }
        // NSTextView can report both text and selection notifications for
        // one edit, including a duplicate selection after layout adoption.
        // Publishing the same struct again redraws the whole workspace and
        // its native command menus without changing the scene-local draft.
        if let current = textEditingSession.draft,
           current.text == text, current.selection == selection, current.markedRange == markedRange {
            if textEditingFailure != nil { textEditingFailure = nil }
            return
        }
        textEditingSession.update(text: text, selection: selection, markedRange: markedRange)
        textEditingFailure = nil
    }

    func commitTextEditing() {
        guard let draft = textEditingSession.draft else { return }
        let start = DispatchTime.now().uptimeNanoseconds
        do {
            let prepared = try textEditingRegistry.prepare(
                draft,
                in: authoringDocument,
                context: textEditingValidationContext
            )
            textEditingSession.beginCommit()
            if let command = prepared.command {
                _ = try documentSession.execute(command)
            }
            textEditingSession.complete()
            retainedTextEditingFrame = nil
            textEditingFailure = nil
            lastTextEditingAnnouncement = prepared.command == nil
                ? "Text editing ended with no changes"
                : "Text edit committed"
            announcementPoster.post(lastTextEditingAnnouncement)
            recordTextEditingDiagnostic(
                "commit", draft: draft, start: start, result: .success, failure: nil
            )
        } catch let error as TextEditError {
            textEditingSession.fail(error)
            textEditingFailure = error
            let result: TextEditDiagnosticResult =
                [.staleDocument, .stalePage, .staleRevision, .staleRenderer].contains(error)
                ? .stale : error == .cancelled ? .cancelled : .failure
            recordTextEditingDiagnostic(
                "commit", draft: draft, start: start, result: result, failure: error
            )
        } catch let error as CommandExecutionError {
            let mapped: TextEditError = switch error {
            case .cancelled: .cancelled
            case .revisionExhausted: .revisionExhausted
            case .disabled: .staleRevision
            case .invalidResult: .invalidResult
            }
            textEditingSession.fail(mapped)
            textEditingFailure = mapped
            recordTextEditingDiagnostic(
                "commit", draft: draft, start: start,
                result: mapped == .cancelled ? .cancelled : .failure,
                failure: mapped
            )
        } catch {}
    }

    func cancelTextEditing() {
        guard let draft = textEditingSession.draft else { return }
        let start = DispatchTime.now().uptimeNanoseconds
        textEditingSession.cancel()
        retainedTextEditingFrame = nil
        textEditingFailure = nil
        lastTextEditingAnnouncement = "Text edit cancelled; committed text restored"
        announcementPoster.post(lastTextEditingAnnouncement)
        recordTextEditingDiagnostic(
            "cancel", draft: draft, start: start, result: .cancelled, failure: .cancelled
        )
    }

    private var textEditingValidationContext: TextEditValidationContext {
        let plan = canvasRenderPlan
        let lifecycleAvailable: Bool
        let reason: String?
        if isPreviewPresented {
            lifecycleAvailable = false
            reason = "Close Preview before editing text."
        } else {
            switch lifecycle.phase {
            case .saving, .autosaving:
                lifecycleAvailable = true
                reason = nil
            case .conflicted:
                lifecycleAvailable = false
                reason = "Resolve the file conflict before editing text."
            case .clean, .modified, .failed, .recovered:
                lifecycleAvailable = true
                reason = nil
            }
        }
        return TextEditValidationContext(
            activePageID: effectiveSelectedPageID ?? PageID(),
            sceneID: plan?.identity.sceneID ?? viewportState.sceneID,
            rendererGeneration: plan?.identity.sceneGeneration ?? authoringDocument.revision,
            availableNodeIDs: plan.map { Set($0.authoredObjects.map(\.id)) },
            isLifecycleAvailable: lifecycleAvailable,
            lifecycleDisabledReason: reason
        )
    }

    private func recordTextEditingDiagnostic(
        _ operation: String,
        draft: TextEditDraft,
        start: UInt64,
        result: TextEditDiagnosticResult,
        failure: TextEditError?
    ) {
        let record = TextEditDiagnosticFactory.make(
            operation: operation,
            draft: draft,
            durationMilliseconds: Double(
                DispatchTime.now().uptimeNanoseconds - start
            ) / 1_000_000,
            result: result,
            failure: failure
        )
        Task { await textEditingDiagnostics.append(record) }
    }

    func selectLayer(_ id: NodeID, modifier: SelectionPointerModifier = .replace) {
        guard prepareForWorkspaceAction(.context) else { return }
        adoptLayerSelection(id, modifier: modifier)
    }
    private func adoptLayerSelection(_ id: NodeID, modifier: SelectionPointerModifier = .replace) {
        adoptSelectionScope(for: id)
        let command: SelectionCommandName = switch modifier {
        case .replace: .replace
        case .add: .add
        case .toggle: .toggle
        }
        adoptSelectionCommand(command, targetID: id, provenance: .layersNavigator)
        if selectionState.primaryID == id {
            let documentID = authoringDocument.id
            if recentLayerDocumentID != documentID {
                recentLayerIDs = []
                recentLayerDocumentID = documentID
            }
            recentLayerIDs = QuickOpenRecentLayerPolicy.recording(id, in: recentLayerIDs)
        }
    }

    private func adoptSelectionScope(for id: NodeID) {
        if let scene = selectionScene,
           let target = scene.targets.first(where: { $0.id == id }),
           target.parentID != scene.activeContainerID {
            let scoped = SelectionSceneSnapshot(
                identity: scene.identity,
                activePageID: scene.activePageID,
                activeContainerID: target.parentID,
                targets: scene.targets
            )
            _ = try? selectionRegistry.adopt(scoped, boundary: .rendererGeneration, state: &selectionState)
            selectionScene = scoped
        }
    }

    var transformStatus: String {
        switch transformSession.phase {
        case .inactive: "Transform inactive"
        case .drafting: "Preparing transform"
        case .previewing(let preview): "Previewing \(preview.operation.name)"
        case .committing(let preview): "Committing \(preview.operation.name)…"
        case .cancelled: "Transform cancelled"
        case .failed(let error): error.localizedDescription
        }
    }

    var activeGuides: [AuthoredGuide] {
        guard let pageID = effectiveSelectedPageID else { return [] }
        return authoringDocument.guides.filter { $0.pageID == pageID }
    }

    var snappingStatus: String {
        if isSnappingSuppressed { return "Snapping suppressed" }
        guard let snapResolution, !snapResolution.winners.isEmpty else {
            return "Snapping ready"
        }
        return snapResolution.winners
            .sorted { $0.key.rawValue < $1.key.rawValue }
            .map(\.value.explanation)
            .joined(separator: "; ")
    }

    var selectedGuideSummary: String {
        guard let selectedGuideID,
              let guide = activeGuides.first(where: { $0.id == selectedGuideID }) else {
            return activeGuides.isEmpty
                ? "No authored guides"
                : "\(activeGuides.count) authored guide\(activeGuides.count == 1 ? "" : "s")"
        }
        return String(
            format: "%@ guide at %.0f",
            guide.axis.rawValue.capitalized,
            guide.position
        )
    }

    func setSnappingSuppressed(_ value: Bool) {
        guard value != isSnappingSuppressed else { return }
        isSnappingSuppressed = value
        if value {
            snapResolution = nil
            lastTransformAnnouncement = "Snapping suppressed"
        } else {
            lastTransformAnnouncement = "Snapping enabled"
        }
        announcementPoster.post(lastTransformAnnouncement)
    }

    func toggleSnappingSuppression() {
        setSnappingSuppressed(!isSnappingSuppressed)
    }

    var guidePreview: GuidePreview? {
        switch guideEditingSession.phase {
        case .previewing(let value), .committing(let value): value
        default: nil
        }
    }

    func selectGuide(_ guideID: GuideID?) {
        guard guideID == nil || activeGuides.contains(where: { $0.id == guideID }) else {
            return
        }
        selectedGuideID = guideID
        lastGuideAnnouncement = guideID == nil ? "No authored guide selected" : selectedGuideSummary
        announcementPoster.post(lastGuideAnnouncement)
    }

    func addGuide(
        axis: GuideAxis,
        position: Double,
        provenance: GuideCommandProvenance
    ) {
        let name: GuideCommandName = axis == .horizontal ? .addHorizontal : .addVertical
        performGuideCommand(
            name,
            guideID: GuideID(),
            position: position,
            provenance: provenance
        )
    }

    func moveSelectedGuide(by delta: Double, provenance: GuideCommandProvenance) {
        guard let selectedGuideID,
              let guide = activeGuides.first(where: { $0.id == selectedGuideID }) else {
            guideFailure = .missingGuide
            return
        }
        performGuideCommand(
            .move,
            guideID: selectedGuideID,
            position: guide.position + delta,
            provenance: provenance
        )
    }

    func removeSelectedGuide(provenance: GuideCommandProvenance) {
        guard let selectedGuideID else {
            guideFailure = .missingGuide
            return
        }
        performGuideCommand(
            .remove,
            guideID: selectedGuideID,
            position: nil,
            provenance: provenance
        )
    }

    func performGuideCommand(
        _ name: GuideCommandName,
        guideID: GuideID,
        position: Double?,
        provenance: GuideCommandProvenance
    ) {
        guard let identity = makeGuideIdentity() else {
            guideFailure = .staleRenderer
            return
        }
        let command = GuideCommand(
            identity: identity,
            name: name,
            guideID: guideID,
            position: position,
            provenance: provenance
        )
        let start = DispatchTime.now().uptimeNanoseconds
        do {
            let prepared = try guideRegistry.prepare(
                command,
                in: authoringDocument,
                context: guideValidationContext
            )
            let axis: GuideAxis
            switch name {
            case .addHorizontal: axis = .horizontal
            case .addVertical: axis = .vertical
            case .move, .remove:
                axis = activeGuides.first(where: { $0.id == guideID })?.axis ?? .horizontal
            }
            guideEditingSession.begin(identity: identity)
            if let position {
                let preview = GuidePreview(
                    identity: identity,
                    guideID: guideID,
                    axis: axis,
                    position: position
                )
                guideEditingSession.preview(preview)
                guideEditingSession.beginCommit(preview)
            }
            _ = try documentSession.execute(prepared.documentCommand)
            guideEditingSession.complete()
            guideFailure = nil
            selectedGuideID = name == .remove ? nil : guideID
            lastGuideAnnouncement = switch name {
            case .addHorizontal, .addVertical: "\(axis.rawValue.capitalized) guide added"
            case .move: "\(axis.rawValue.capitalized) guide moved"
            case .remove: "Guide removed"
            }
            announcementPoster.post(lastGuideAnnouncement)
            Task {
                await snapDiagnostics.append(SnapDiagnosticFactory.make(
                    operation: "guide.\(name.rawValue)",
                    identities: [guideID.description, identity.pageID.description],
                    durationMilliseconds: Double(
                        DispatchTime.now().uptimeNanoseconds - start
                    ) / 1_000_000,
                    candidateCount: 0,
                    winnerCount: 0,
                    result: .success
                ))
            }
        } catch let error as GuideCommandError {
            guideEditingSession.fail(error)
            guideFailure = error
            Task {
                await snapDiagnostics.append(SnapDiagnosticFactory.make(
                    operation: "guide.\(name.rawValue)",
                    identities: [guideID.description],
                    durationMilliseconds: Double(
                        DispatchTime.now().uptimeNanoseconds - start
                    ) / 1_000_000,
                    candidateCount: 0,
                    winnerCount: 0,
                    result: [.staleDocument, .stalePage, .staleRevision, .staleRenderer]
                        .contains(error) ? .stale : .failure,
                    failureCategory: String(describing: error)
                ))
            }
        } catch let error as CommandExecutionError {
            let mapped: GuideCommandError = switch error {
            case .cancelled: .cancelled
            case .revisionExhausted: .revisionExhausted
            case .disabled, .invalidResult: .staleRevision
            }
            guideEditingSession.fail(mapped)
            guideFailure = mapped
        } catch {}
    }

    func cancelGuideEditing() {
        switch guideEditingSession.phase {
        case .inactive, .cancelled: return
        case .drafting, .previewing, .committing, .failed:
            guideEditingSession.cancel()
            guideFailure = nil
            lastGuideAnnouncement = "Guide operation cancelled"
            announcementPoster.post(lastGuideAnnouncement)
        }
    }

    private func makeGuideIdentity() -> GuideOperationIdentity? {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            return nil
        }
        return GuideOperationIdentity(
            operationID: GuideEditID(),
            documentID: authoringDocument.id,
            pageID: pageID,
            revision: authoringDocument.revision,
            sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration
        )
    }

    private var guideValidationContext: GuideValidationContext {
        let transform = transformValidationContext
        return GuideValidationContext(
            activePageID: transform.activePageID,
            sceneID: transform.currentSceneID,
            rendererGeneration: transform.rendererGeneration,
            isLifecycleAvailable: transform.isLifecycleAvailable,
            lifecycleDisabledReason: transform.lifecycleDisabledReason
        )
    }

    var transformOverlays: [CanvasEditorOverlay] {
        guard let plan = canvasRenderPlan else { return [] }
        let preview: TransformPreview? = switch transformSession.phase {
        case .previewing(let value), .committing(let value): value
        default: nil
        }
        let page = activeAuthoringPage
        // U2: selectedCanonicalNodes composes the site chrome projection on every
        // read; read it once per overlay pass, not once per handle.
        let selectedNodes = selectedCanonicalNodes
        // U6 (owner 2026-12-01 12:52): a child its container places keeps only
        // the handles that layout honors. Handles exist for one selection only.
        let laidOutIDs: Set<NodeID> = selectionState.count == 1 ? Set(page.map { page in
            selectedNodes.filter { containerLaysOutPosition(of: $0, in: page) }.map(\.id)
        } ?? []) : []
        // OD-090 part 1b: on the mirrored canvas those handles are drawn on the left.
        let honoredDrawnHandles = !laidOutIDs.isEmpty && (currentRightToLeftTransformMapping()?.sign ?? 1) < 0
            ? Self.layoutHonoredHandles.map(RightToLeftTransformMapping.mirroredHorizontally) : Self.layoutHonoredHandles
        return TransformOverlayPlanner.overlays(
            selection: selectionState,
            renderPlan: plan,
            preview: preview,
            handleWorldSize: 8 / viewportState.zoom.value
        ).filter { overlay in
            guard overlay.kind.hasPrefix("transform-handle-"), let node = selectedNodes.first(where: { $0.id == overlay.objectID }) else { return true }
            if let page, CanonicalPageChrome.ownsFrame(of: node, in: page) { return false }
            guard CanonicalPageFlow.isManaged(node) else {
                return !laidOutIDs.contains(node.id)
                    || honoredDrawnHandles.contains { overlay.kind == "transform-handle-\($0.rawValue)" }
            }
            return CanonicalPageFlow.role(node) != nil && overlay.kind == "transform-handle-bottom"
                && !pageFlowHeightFitsContent(node)
        }
    }

    func transformAvailability(_ operation: TransformOperation) -> TransformAvailability {
        guard let plan = canvasRenderPlan,
              let pageID = effectiveSelectedPageID,
              !selectionState.isEmpty else {
            return .disabled("Select a transformable object after the canvas is ready.")
        }
        // Owner 2026-12-01 1:43 PM (lane PB2M): the menu nudges follow the
        // pointer rule for an object its container lays out, so they are
        // disabled with the same explanation.
        if containerLayoutRefuses(operation) { return .disabled(Self.containerLaidOutMoveExplanation) }
        // OD-090 part 1b: a mixed-direction selection can't move on the mirrored canvas.
        if canvasRenderPlanMirrors, currentRightToLeftTransformMapping() == nil {
            return .disabled(RightToLeftTransformMapping.mixedDirectionRefusal)
        }
        if let refusal = sharedChromeDirectManipulationRefusal(selectionState.orderedIDs) { return .disabled(refusal) }
        let identity = TransformOperationIdentity(
            sessionID: TransformSessionID(),
            documentID: authoringDocument.id,
            pageID: pageID,
            revision: authoringDocument.revision,
            sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration
        )
        let command = GeometryTransformCommand(
            identity: identity,
            orderedNodeIDs: selectionState.orderedIDs,
            operation: operation,
            provenance: .menu
        )
        let document = authoringDocument, context = transformValidationContext
        let registry = transformRegistry
        let key = GeometryInspectorAvailabilityCache.Key(scope: layoutInspectorDraftScope,
            revision: document.revision, renderer: plan.identity, context: context)
        return transformAvailabilityCache.resolve(operation, key: key) {
            registry.availability(for: command, in: document, context: context)
        }
    }

    @discardableResult
    func beginPointerTransform(at point: WorldPoint) -> Bool {
        // R16-F1 / R19-F2: every press starts with no pending or shown refusal.
        refusedPointerPress = nil
        if canvasPointerRefusal != nil { canvasPointerRefusal = nil }
        guard selectedTool == .select,
              let plan = canvasRenderPlan,
              let primaryID = selectionState.primaryID,
              let frame = plan.authoredObjects.first(where: { $0.id == primaryID })?.frame else {
            return false
        }
        let radius = TransformPolicy.handleHitRadius / viewportState.zoom.value
        // OD-038 part 4c (ADR-0086): every canvas press asks here first, so only
        // a press that would move or resize the selection is refused aloud; any
        // other press goes on to selection without an announcement.
        // OD-090 part 1b (lane E1U): the mirrored canvas maps pointer deltas to
        // authored values; only a mixed-direction selection is refused, aloud
        // only for a press that would move or resize it.
        guard let rightToLeft = currentRightToLeftTransformMapping() else {
            let pressesSelection = TransformOverlayPlanner.hitHandle(at: point, frame: frame, worldRadius: radius) != nil
                || (point.x >= frame.minX && point.x <= frame.maxX && point.y >= frame.minY && point.y <= frame.maxY)
            if pressesSelection {
                lastTransformAnnouncement = RightToLeftTransformMapping.mixedDirectionRefusal
                announcementPoster.post(lastTransformAnnouncement)
            }
            return false
        }
        if let node = selectedPageStructureNode, let role = CanonicalPageFlow.role(node), node.id == primaryID {
            guard let identity = componentTextDraftIdentity else { return false }
            // Lane PBM / U3: a page-flow Section resizes from its bottom handle
            // only. Test that handle directly: on a short Section the top handle
            // is also within the radius, wins the first-match test and would
            // start a reorder instead.
            let nearBottomHandle = abs(point.x - (frame.minX + frame.maxX) / 2) <= radius
                && abs(point.y - frame.maxY) <= radius
            // Owner 2026-12-01 12:52 (U3): a height that fits its content at
            // Desktop has no handle; a press there says why.
            let fitsContent = nearBottomHandle && pageFlowHeightFitsContent(node)
            let resizing = nearBottomHandle && !fitsContent
            // R18-F2 / ADR-0165 (D4 first slice) / U3: a shared Header/Footer is
            // resized in Edit Site Header. A press on its handle is refused aloud
            // instead of starting a gesture that can't find the node on this page.
            if resizing, let refusal = sharedChromeDirectManipulationRefusal([node.id]) {
                lastTransformAnnouncement = refusal
                canvasPointerRefusal = refusal
                announcementPoster.post(refusal)
                return false
            }
            // Lane PBM / U4 (SF-0402-002, SF-0403-002): a selected body Section is
            // dragged only from its own frame. A press anywhere else goes on to
            // selection, so another Section or a Header/Footer can be clicked.
            let pressesFrame = point.x >= frame.minX && point.x <= frame.maxX
                && point.y >= frame.minY && point.y <= frame.maxY
            guard resizing || (role == .body && pressesFrame) else {
                // R16-F1 / R19-F2: explained once this press drags (explainRefusedPointerDrag).
                if fitsContent {
                    refusedPointerPress = (start: point, explanation: Self.pageFlowFitsContentExplanation(role))
                } else if role != .body, pressesFrame {
                    refusedPointerPress = (start: point,
                        explanation: "Header/Footer are page anchors. Edit Height; they cannot be freely moved.")
                }
                return false
            }
            guard !resizing || layoutInspectorHasCurrentScene else { return false }
            var gesture = PageFlowGesture(nodeID: node.id, identity: identity, frame: frame,
                heightScope: resizing ? layoutInspectorDraftScope : nil,
                target: resizing ? frame.size.height : frame.minY + frame.size.height / 2)
            if resizing, let page = activeAuthoringPage,
               let minimum = CanonicalPageFlow.minimumHeight(for: node, in: page, editing: layoutInspectorDraftScope.breakpoint) {
                // Never above the current height: a drag never grows a value it
                // cannot shrink back.
                gesture.minimumHeight = max(1, min(frame.size.height, minimum))
            }
            pageFlowGesture = gesture
            return true
        }
        if selectedCanonicalNodes.contains(where: CanonicalPageFlow.isNavigationLink) { return false }
        // U6 (owner 2026-12-01 12:52): a container places these children, so
        // only their width/height handles apply and a move is refused.
        let laidOut = activeAuthoringPage.map { page in
            selectedCanonicalNodes.contains { containerLaysOutPosition(of: $0, in: page) }
        } ?? false
        let operation: TransformOperation
        if let drawnHandle = laidOut
            ? Self.layoutHonoredHandle(at: point, frame: frame, worldRadius: radius, mirrored: rightToLeft.sign < 0)
            : TransformOverlayPlanner.hitHandle(at: point, frame: frame, worldRadius: radius) {
            // OD-090 part 1b: the drawn handle becomes the authored one (left <-> right for -1).
            operation = .resize(
                handle: rightToLeft.handle(drawnHandle),
                delta: WorldVector(dx: 0, dy: 0),
                constraint: .none
            )
        } else if point.x >= frame.minX, point.x <= frame.maxX,
                  point.y >= frame.minY, point.y <= frame.maxY {
            guard !laidOut else {
                // R16-F1 / R19-F2: explained once this press drags (explainRefusedPointerDrag).
                refusedPointerPress = (start: point, explanation: Self.containerLaidOutMoveExplanation)
                return false
            }
            operation = .move(
                delta: WorldVector(dx: 0, dy: 0),
                constraint: .none
            )
        } else {
            return false
        }
        return beginTransform(operation, provenance: .pointer)
    }

    func updatePointerTransform(
        delta: WorldVector,
        constrainAxis: Bool,
        suppressSnapping: Bool = false
    ) {
        if var gesture = pageFlowGesture, let page = activeAuthoringPage,
           let node = page.nodes.first(where: { $0.id == gesture.nodeID }) {
            guard delta.dy.isFinite else { return }
            if gesture.resizesHeight {
                let requested = gesture.frame.size.height + delta.dy
                gesture.target = max(gesture.minimumHeight, min(LayoutPolicy.maximumDimension, requested))
                gesture.reachedMinimum = requested < gesture.minimumHeight
                // Lane PBM / U3 (SF-0404-007): publish only a changed preview. A drag
                // held at the floor (or a repeated tick) no longer republishes the
                // shell state, which re-renders the Inspector and every canvas input.
                let marker = WorldRect(origin: gesture.frame.origin,
                                       size: .init(width: gesture.frame.size.width, height: gesture.target))
                if pageFlowMarker != marker { pageFlowMarker = marker }
            } else if case .node(let parentID) = node.parent, let parent = page.nodes.first(where: { $0.id == parentID }) {
                gesture.target = gesture.frame.minY + gesture.frame.size.height / 2 + delta.dy
                let index = CanonicalPageFlow.insertionIndex(role: .body, parent: parent, page: page, pointerY: gesture.target,
                    breakpoint: viewportPreset.responsiveBreakpoint, width: viewportState.contentBounds.size.width, excluding: node.id)
                let boundary = CanonicalPageFlow.boundaryFrame(parent: parent, page: page, index: index,
                    breakpoint: viewportPreset.responsiveBreakpoint, width: viewportState.contentBounds.size.width, excluding: node.id)
                let marker = WorldRect(origin: boundary.origin,
                                       size: .init(width: boundary.size.width, height: 3 / viewportState.zoom.value))
                if pageFlowMarker != marker { pageFlowMarker = marker }
            }
            pageFlowGesture = gesture; return
        }
        let operation: TransformOperation
        let constraint: TransformAxisConstraint = constrainAxis
            ? (abs(delta.dx) >= abs(delta.dy) ? .horizontal : .vertical)
            : .none
        // OD-090 part 1b: the pointer delta is on screen; the session's handle is authored.
        let authoredDelta = rightToLeftTransformMapping?.vector(delta) ?? delta
        switch transformSession.phase {
        case .previewing(let preview):
            switch preview.operation {
            case .move:
                operation = .move(delta: authoredDelta, constraint: constraint)
            case .resize(let handle, _, _):
                operation = .resize(handle: handle, delta: authoredDelta, constraint: constraint)
            }
        case .drafting:
            return
        default:
            return
        }
        updateTransformPreview(
            operation,
            provenance: .pointer,
            temporarilySuppressSnapping: suppressSnapping
        )
    }

    /// R16-F1 / R19-F2 (owner 2026-12-01 12:52, U3/U6; 1:43 PM "announced"): the
    /// canvas reports a drag no gesture took (or a marquee drag). After a refused
    /// press it shows and posts the refusal once, past the click slop.
    func explainRefusedPointerDrag(to point: WorldPoint) {
        guard let press = refusedPointerPress else { return }
        let slop = 2 / viewportState.zoom.value
        guard abs(point.x - press.start.x) > slop || abs(point.y - press.start.y) > slop else { return }
        refusedPointerPress = nil
        lastTransformAnnouncement = press.explanation
        canvasPointerRefusal = press.explanation
        announcementPoster.post(press.explanation)
    }

    /// The press ended: a refusal its drag never explained is dropped.
    func endRefusedPointerPress() {
        refusedPointerPress = nil
    }

    /// Lane PBM / U3 (SF-0404, SF-0606): why a Header/Footer height drag stopped.
    private func announcePageFlowMinimumHeight(_ nodeID: NodeID, scope: LayoutInspectorDraftScope) {
        guard let page = activeAuthoringPage, let node = page.nodes.first(where: { $0.id == nodeID }),
              let minimum = CanonicalPageFlow.minimumHeight(for: node, in: page, editing: scope.breakpoint) else { return }
        componentAnnouncement = CanonicalPageFlow.minimumHeightExplanation(node, minimum: minimum)
        announcementPoster.post(componentAnnouncement)
    }

    /// Owner 2026-12-01 12:52 (U3): `PageStructureCommandRegistry` refuses a
    /// Desktop height edit unless the height is Exact size, so a Hug (or Fill)
    /// height shows no canvas handle there and a press explains it.
    private func pageFlowHeightFitsContent(_ node: DocumentNode) -> Bool {
        viewportPreset.responsiveBreakpoint == .desktop
            && CanonicalSizingConstraints.effectiveMode(.height, node: node, breakpoint: .desktop,
                                                        width: viewportState.contentBounds.size.width) != .fixed
    }

    static func pageFlowFitsContentExplanation(_ role: PageFlowRole) -> String {
        let name: String = switch role {
        case .header: "Header"
        case .footer: "Footer"
        case .body: "Section"
        }
        return "\(name) height fits its content at Desktop. Choose Exact size for its height, or set a Tablet or Mobile height."
    }

    func commitPointerTransform() {
        if let gesture = pageFlowGesture {
            pageFlowGesture = nil; pageFlowMarker = nil
            if let scope = gesture.heightScope {
                // An inherited value is not authored simply by touching its resize handle.
                guard gesture.target != gesture.frame.size.height else {
                    if gesture.reachedMinimum { announcePageFlowMinimumHeight(gesture.nodeID, scope: scope) }
                    return
                }
                // One commit on mouse-up; a clamped drag then names the floor.
                if commitPageStructureHeight(gesture.nodeID, value: gesture.target, scope: scope, identity: gesture.identity),
                   gesture.reachedMinimum {
                    announcePageFlowMinimumHeight(gesture.nodeID, scope: scope)
                }
            } else {
                _ = commitPageStructure(.reorder(gesture.nodeID, pointerY: gesture.target), identity: gesture.identity)
            }
            return
        }
        commitTransform(provenance: .pointer)
    }

    func performTransform(_ operation: TransformOperation, provenance: TransformProvenance) {
        guard beginTransform(operation, provenance: provenance) else { return }
        commitTransform(provenance: provenance)
    }

    func cancelTransform() {
        if pageFlowGesture != nil { pageFlowGesture = nil; pageFlowMarker = nil; lastTransformAnnouncement = "Page-flow edit cancelled; document unchanged." }
        let active: Bool
        switch transformSession.phase {
        case .drafting, .previewing, .committing, .failed: active = true
        case .inactive, .cancelled: active = false
        }
        guard active else { return }
        transformSession.cancel()
        snapResolution = nil
        transformFailure = nil
        lastTransformAnnouncement = "Transform cancelled"
        announcementPoster.post(lastTransformAnnouncement)
        objectWillChange.send()
    }

    private var transformValidationContext: TransformValidationContext {
        let lifecycleAvailable: Bool
        let reason: String?
        if isPreviewPresented {
            lifecycleAvailable = false
            reason = "Close Preview before transforming content."
        } else {
            switch lifecycle.phase {
            case .saving, .autosaving:
                // Saves own immutable snapshots. Later edits advance the
                // revision and remain Modified when that snapshot finishes.
                // Disabling Inspector controls here also drops native field
                // focus when autosave starts between pointer and key events.
                lifecycleAvailable = true
                reason = nil
            case .conflicted:
                lifecycleAvailable = false
                reason = "Resolve the file conflict before transforming content."
            case .clean, .modified, .failed, .recovered:
                lifecycleAvailable = true
                reason = nil
            }
        }
        let rendererAvailableIDs = Set(selectionScene?.targets.filter(\.isAvailable).map(\.id) ?? [])
        let selectedCanonicalIDs: Set<NodeID>
        if let pageID = effectiveSelectedPageID,
           let page = authoringDocument.pages.first(where: { $0.id == pageID }) {
            // Viewport clipping controls hit-test/accessibility virtualization,
            // not canonical editability. A retained active-page selection may
            // author or reset breakpoint geometry while temporarily outside a
            // narrower artboard without creating a fabricated visible target.
            selectedCanonicalIDs = Set(selectionState.orderedIDs.filter { id in
                page.nodes.contains(where: { $0.id == id })
            })
        } else {
            selectedCanonicalIDs = []
        }
        return TransformValidationContext(
            activePageID: effectiveSelectedPageID ?? PageID(),
            currentSceneID: canvasRenderPlan?.identity.sceneID ?? CanvasViewportSceneID(),
            rendererGeneration: canvasRenderPlan?.identity.sceneGeneration ?? UInt64.max,
            selectedNodeIDs: selectionState.orderedIDs,
            availableNodeIDs: rendererAvailableIDs.union(selectedCanonicalIDs),
            isLifecycleAvailable: lifecycleAvailable,
            lifecycleDisabledReason: reason,
            // ADR-0165 (S4 step 7): Inspector edits of shared objects mutate the site chrome graph.
            editableGraphIDs: editingComponentID == nil && !editingSiteChrome
                ? EditingGraphResolver.editableGraphIDs(activePage: effectiveSelectedPageID ?? PageID(), document: authoringDocument)
                : []
        )
    }

    private func snapContext(
        identity: TransformOperationIdentity,
        temporarilySuppress: Bool
    ) -> SnapResolutionContext {
        let pageID = effectiveSelectedPageID ?? PageID()
        let page = authoringDocument.pages.first(where: { $0.id == pageID })
        let nodesByID = Dictionary(uniqueKeysWithValues: (page?.nodes ?? []).map { ($0.id, $0) })
        // U2-E5: one lookup table per drag tick instead of a target scan per
        // object (O(n^2) per pointer event); the first target for an ID wins.
        let availabilityByID = Dictionary((selectionScene?.targets ?? []).map { ($0.id, $0.isAvailable) },
                                          uniquingKeysWith: { first, _ in first })
        let objects = (canvasRenderPlan?.authoredObjects ?? []).map { object in
            let node = nodesByID[object.id]
            let clipped: Bool
            if let clip = object.clipRect {
                clipped = object.frame.minX < clip.minX
                    || object.frame.maxX > clip.maxX
                    || object.frame.minY < clip.minY
                    || object.frame.maxY > clip.maxY
            } else {
                clipped = false
            }
            return SnapSceneObject(
                id: object.id,
                pageID: pageID,
                frame: object.frame,
                isVisible: object.isVisible,
                isLocked: node?.insertionBooleanProperty("locked") ?? false,
                isClipped: clipped,
                isAvailable: availabilityByID[object.id] ?? false
            )
        }
        return SnapResolutionContext(
            identity: identity,
            activePageID: pageID,
            selectedNodeIDs: selectionState.orderedIDs,
            objects: objects,
            guides: activeGuides,
            zoom: viewportState.zoom,
            pixelRatio: viewportState.pixelRatio,
            previousWinners: snapResolution?.winners ?? [:],
            isSuppressed: isSnappingSuppressed || temporarilySuppress
        )
    }

    @discardableResult
    private func beginTransform(
        _ operation: TransformOperation,
        provenance: TransformProvenance
    ) -> Bool {
        // OD-090 part 1b (lane E1U): on the mirrored canvas a keyboard, menu or
        // accessibility move goes where the arrow points on screen; pointer
        // operations arrive already in authored space.
        guard prepareRightToLeftTransformMapping() else { return false }
        let spatialOperation = provenance == .pointer ? operation
            : (rightToLeftTransformMapping?.mapSpatialMove(operation) ?? operation)
        // ADR-0165 (D4 first slice): shared objects move and resize in Edit Site Header.
        if let refusal = sharedChromeDirectManipulationRefusal(selectionState.orderedIDs) {
            lastTransformAnnouncement = refusal
            announcementPoster.post(lastTransformAnnouncement)
            return false
        }
        // Owner 2026-12-01 1:43 PM (lane PB2M): a keyboard, menu or accessibility
        // nudge of an object its container lays out is refused aloud, like the
        // pointer move: nothing changes and no undo entry is added.
        if provenance != .pointer, provenance != .automation, refuseContainerLaidOutTransform(spatialOperation) { return false }
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            transformFailure = .staleRenderer
            return false
        }
        let identity = transformSession.begin(
            documentID: authoringDocument.id,
            pageID: pageID,
            revision: authoringDocument.revision,
            sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration
        )
        return prepareTransformPreview(
            spatialOperation,
            identity: identity,
            provenance: provenance
        )
    }

    private func updateTransformPreview(
        _ operation: TransformOperation,
        provenance: TransformProvenance,
        temporarilySuppressSnapping: Bool = false
    ) {
        guard let identity = transformSession.currentIdentity else { return }
        _ = prepareTransformPreview(
            operation,
            identity: identity,
            provenance: provenance,
            temporarilySuppressSnapping: temporarilySuppressSnapping
        )
    }

    /// U6 (owner 2026-12-01 12:52, SF-0403-002): a Section, Stack, Form, Grid or
    /// padded Frame places its children (`DocumentPage.resolvedStructuralGeometry`),
    /// so their stored x/y never reach the canvas; a Frame that holds page flow
    /// places only that flow. Pointer transforms keep such a child's width and
    /// height handles and do not move it.
    private func containerLaysOutPosition(of node: DocumentNode, in page: DocumentPage) -> Bool {
        guard case .node(let parentID) = node.parent,
              let parent = page.nodes.first(where: { $0.id == parentID }) else { return false }
        switch parent.kind {
        case .section, .stack, .form, .grid:
            return true
        case .frame:
            let childIDs = Set(parent.childIDs)
            if page.nodes.contains(where: { childIDs.contains($0.id) && CanonicalPageFlow.role($0) != nil }) {
                return CanonicalPageFlow.role(node) != nil
            }
            // OD-167 (lane E2U): a content-box Frame lays out its children.
            return CanonicalInnerSpacing.isContentBox(parent)
        default:
            return false
        }
    }

    /// The handles a container's layout honors: they change width and height
    /// and keep the origin the layout owns. Bottom-right wins on small objects.
    private static let layoutHonoredHandles: [TransformHandle] = [.bottomRight, .right, .bottom]
    static let containerLaidOutMoveExplanation =
        "Its container's layout places this object, so it can't be dragged to a new position. Drag its right or bottom handle to resize it."

    /// Owner 2026-12-01 1:43 PM (lane PB2M): keyboard arrows, the View and
    /// contextual Move commands and the accessibility Move actions follow the
    /// pointer rule. When the selection holds an object its container lays out,
    /// a move (or a resize from a handle that layout does not honor) is
    /// refused: announced, nothing changed, no undo entry. Returns true when refused.
    @discardableResult
    func refuseContainerLaidOutTransform(_ operation: TransformOperation) -> Bool {
        guard containerLayoutRefuses(operation) else {
            // R4-F9 (lane F2): a mixed-direction selection on the mirrored canvas
            // says why (announced, nothing changed) instead of panning silently.
            guard !selectionState.isEmpty, canvasRenderPlanMirrors, currentRightToLeftTransformMapping() == nil else { return false }
            lastTransformAnnouncement = RightToLeftTransformMapping.mixedDirectionRefusal
            announcementPoster.post(lastTransformAnnouncement)
            return true
        }
        lastTransformAnnouncement = Self.containerLaidOutMoveExplanation
        announcementPoster.post(lastTransformAnnouncement)
        return true
    }

    /// Any selected object counts, as for the pointer (a selection shares one
    /// container). Page-flow and Header/Footer-owned objects keep the transform
    /// registry's own refusal and reason.
    private func containerLayoutRefuses(_ operation: TransformOperation) -> Bool {
        guard let page = activeAuthoringPage,
              selectedCanonicalNodes.contains(where: { node in
                  !CanonicalPageFlow.isManaged(node) && !CanonicalPageChrome.ownsFrame(of: node, in: page)
                      && containerLaysOutPosition(of: node, in: page)
              }) else { return false }
        switch operation {
        case .move: return true
        case .resize(let handle, _, _): return !Self.layoutHonoredHandles.contains(handle)
        }
    }

    /// Owner 2026-12-01 2:18 PM (lane C1): the Geometry Inspector's X/Y fields
    /// follow the pointer rule above (any selected object counts).
    var geometryPositionIsContainerLaidOut: Bool {
        guard let page = activeAuthoringPage else { return false }
        return selectedCanonicalNodes.contains { node in
            !CanonicalPageFlow.isManaged(node) && !CanonicalPageChrome.ownsFrame(of: node, in: page)
                && containerLaysOutPosition(of: node, in: page)
        }
    }

    /// The drawn honored handle under `point`. `mirrored` (OD-090 part 1b): a
    /// child of a mirrored parent shows them on the left (bottom-left, left, bottom).
    private static func layoutHonoredHandle(at point: WorldPoint, frame: WorldRect, worldRadius: Double,
                                            mirrored: Bool = false) -> TransformHandle? {
        let handles = mirrored ? layoutHonoredHandles.map(RightToLeftTransformMapping.mirroredHorizontally) : layoutHonoredHandles
        return handles.first { handle in
            let x = handle == .bottom ? (frame.minX + frame.maxX) / 2 : (mirrored ? frame.minX : frame.maxX)
            let y = handle == .right || handle == .left ? (frame.minY + frame.maxY) / 2 : frame.maxY
            return abs(point.x - x) <= worldRadius && abs(point.y - y) <= worldRadius
        }
    }

    /// U6 (SF-0403-002, SF-0404): a Section, Stack, Form or Header/Footer row
    /// lays its children out, and breakpoint overrides, sizing and positioning
    /// move objects too, so a stored frame can differ from the frame the canvas
    /// draws. The live outline, handles and snapping use the drawn frame plus
    /// the stored change, as OD-018 slot contents already do; the document
    /// command still applies to the stored values.
    private func canvasSpaceTransform(_ prepared: PreparedTransform) -> PreparedTransform {
        guard let plan = canvasRenderPlan else { return prepared }
        let drawn = Dictionary(plan.authoredObjects.map { ($0.id, $0.frame) }, uniquingKeysWith: { first, _ in first })
        // OD-090 part 1b: on the mirrored canvas a -1 object keeps its right
        // (start) edge, and snapping measures the canvas operation.
        let mapping = rightToLeftTransformMapping ?? .identity
        let geometries = prepared.geometries.map { geometry -> TransformGeometry in
            guard let frame = drawn[geometry.nodeID], frame != geometry.original || mapping.sign < 0 else { return geometry }
            return TransformGeometry(nodeID: geometry.nodeID, original: frame,
                preview: mapping.drawn(original: geometry.original, preview: geometry.preview, drawnFrame: frame))
        }
        let operation = mapping.map(prepared.operation)
        guard geometries != prepared.geometries || operation != prepared.operation else { return prepared }
        return PreparedTransform(identity: prepared.identity, operation: operation,
            geometries: geometries, documentCommand: prepared.documentCommand)
    }

    /// U6 (owner 2026-12-01 12:52, SF-0601/SF-0602): at Tablet and Mobile a
    /// pointer move or resize writes the current breakpoint's override keys, as
    /// the Geometry inspector does, instead of the Desktop `layout.*` values the
    /// canvas does not draw there. Each changed field is one relative Geometry
    /// inspector edit (each object keeps its own starting value); the batch is
    /// one undoable transaction. nil at Desktop.
    private func breakpointScopedPointerTransformCommand(_ prepared: PreparedTransform) throws -> DocumentCommand? {
        let breakpoint = viewportPreset.responsiveBreakpoint
        guard breakpoint != .desktop, let first = prepared.geometries.first else { return nil }
        func changes(_ geometry: TransformGeometry) -> [(field: GeometryInspectorField, delta: Double)] {
            [(.x, geometry.preview.origin.x - geometry.original.origin.x),
             (.y, geometry.preview.origin.y - geometry.original.origin.y),
             (.width, geometry.preview.size.width - geometry.original.size.width),
             (.height, geometry.preview.size.height - geometry.original.size.height)]
        }
        let deltas = changes(first)
        // One relative edit per field needs the same change for every object (a
        // pointer move; a resize has one object).
        guard prepared.geometries.allSatisfy({ geometry in
            zip(changes(geometry), deltas).allSatisfy { $0.delta == $1.delta }
        }) else { throw TransformError.invalidResult }
        let identity = GeometryInspectorOperationIdentity(editID: GeometryInspectorEditID(),
            documentID: prepared.identity.documentID, pageID: prepared.identity.pageID,
            revision: prepared.identity.revision, sceneID: prepared.identity.sceneID,
            rendererGeneration: prepared.identity.rendererGeneration)
        var commands: [DocumentCommand] = []
        for change in deltas where change.delta != 0 {
            let edit: PreparedGeometryInspectorEdit
            do {
                edit = try geometryInspectorRegistry.prepare(GeometryInspectorCommand(identity: identity,
                    orderedNodeIDs: selectionState.orderedIDs, field: change.field, value: 0, provenance: .pointer,
                    breakpoint: breakpoint, relativeDelta: change.delta), in: authoringDocument, context: transformValidationContext)
            } catch {
                throw TransformError.invalidResult
            }
            // Never a partial drag: every selected object takes the change.
            guard edit.skippedNodeIDs.isEmpty else { throw TransformError.invalidResult }
            if case .batch(let inner) = edit.documentCommand { commands += inner } else { commands.append(edit.documentCommand) }
        }
        return .batch(commands)
    }

    @discardableResult
    private func prepareTransformPreview(
        _ operation: TransformOperation,
        identity: TransformOperationIdentity,
        provenance: TransformProvenance,
        temporarilySuppressSnapping: Bool = false
    ) -> Bool {
        let snapStart = DispatchTime.now().uptimeNanoseconds
        let command = GeometryTransformCommand(
            identity: identity,
            orderedNodeIDs: selectionState.orderedIDs,
            operation: operation,
            provenance: provenance
        )
        do {
            let document = authoringDocument
            let context = transformValidationContext
            // U6: snap and preview in the space the canvas draws.
            let raw = try canvasSpaceTransform(transformRegistry.prepare(
                command,
                in: document,
                context: context
            ))
            let snap = try snapResolver.resolve(
                raw: raw,
                context: snapContext(
                    identity: identity,
                    temporarilySuppress: temporarilySuppressSnapping
                )
            )
            // An unchanged operation already has validated geometry. Avoid a
            // second page/slot projection on each unsnapped pointer event.
            // OD-090 part 1b: snapping measured the canvas operation; map it back
            // so the session (and the commit) keeps the authored operation.
            let snapped = rightToLeftTransformMapping?.map(snap.operation) ?? snap.operation
            let prepared = if snapped == operation {
                raw
            } else {
                try canvasSpaceTransform(transformRegistry.prepare(
                    GeometryTransformCommand(identity: identity, orderedNodeIDs: command.orderedNodeIDs,
                        operation: snapped, provenance: provenance),
                    in: document, context: context))
            }
            transformSession.preview(TransformPreview(
                identity: identity,
                operation: snapped,
                geometries: prepared.geometries
            ))
            snapResolution = snap
            recordSnapDiagnostic(
                operation: operation.name,
                identity: identity,
                start: snapStart,
                candidateCount: snap.candidateCount,
                winnerCount: snap.winners.count,
                result: temporarilySuppressSnapping || isSnappingSuppressed
                    ? .suppressed : .success
            )
            transformFailure = nil
            return true
        } catch let error as TransformError {
            transformSession.fail(error)
            snapResolution = nil
            recordSnapDiagnostic(
                operation: operation.name,
                identity: identity,
                start: snapStart,
                candidateCount: 0,
                winnerCount: 0,
                result: [.staleDocument, .staleRevision, .staleRenderer].contains(error)
                    ? .stale : error == .cancelled ? .cancelled : .failure,
                failure: "transform-validation"
            )
            transformFailure = error
            return false
        } catch let error as SnapError {
            transformSession.fail(error == .cancelled ? .cancelled : .invalidResult)
            snapResolution = nil
            recordSnapDiagnostic(
                operation: operation.name,
                identity: identity,
                start: snapStart,
                candidateCount: 0,
                winnerCount: 0,
                result: error == .cancelled ? .cancelled
                    : error == .staleTransform ? .stale : .failure,
                failure: String(describing: error)
            )
            return false
        } catch {
            return false
        }
    }

    private func recordSnapDiagnostic(
        operation: String,
        identity: TransformOperationIdentity,
        start: UInt64,
        candidateCount: Int,
        winnerCount: Int,
        result: SnapDiagnosticResult,
        failure: String? = nil
    ) {
        let record = SnapDiagnosticFactory.make(
            operation: "transform.\(operation)",
            identities: selectionState.orderedIDs.map(\.description)
                + [identity.pageID.description, identity.sessionID.description],
            durationMilliseconds: Double(
                DispatchTime.now().uptimeNanoseconds - start
            ) / 1_000_000,
            candidateCount: candidateCount,
            winnerCount: winnerCount,
            result: result,
            failureCategory: failure
        )
        Task { await snapDiagnostics.append(record) }
    }

    private func commitTransform(provenance: TransformProvenance) {
        guard case .previewing(let preview) = transformSession.phase else { return }
        let command = GeometryTransformCommand(
            identity: preview.identity,
            orderedNodeIDs: selectionState.orderedIDs,
            operation: preview.operation,
            provenance: provenance
        )
        let start = DispatchTime.now().uptimeNanoseconds
        do {
            let prepared = try transformRegistry.prepare(
                command,
                in: authoringDocument,
                context: transformValidationContext
            )
            // U6 (owner 2026-12-01 12:52): at Tablet/Mobile a pointer drag writes
            // the current breakpoint's override keys, like the Geometry inspector.
            var documentCommand = prepared.documentCommand
            if provenance == .pointer, let scoped = try breakpointScopedPointerTransformCommand(prepared) {
                documentCommand = scoped
            }
            transformSession.beginCommit(preview)
            if provenance == .keyboard, case .move = preview.operation {
                // SF-0306-002: repeated arrow-key nudges of one selection are one undo step.
                _ = try documentSession.executeCoalescing(prepared.documentCommand, key: TransactionCoalescingKey(
                    kind: "keyboard-move", identifiers: selectionState.orderedIDs.map(\.description)), at: coalescingNow())
            } else {
                _ = try documentSession.execute(documentCommand)
            }
            transformSession.complete()
            snapResolution = nil
            transformFailure = nil
            lastTransformAnnouncement = "\(preview.operation.name.capitalized) committed"
            announcementPoster.post(lastTransformAnnouncement)
            recordTransformDiagnostic(
                command, start: start, revision: authoringDocument.revision,
                result: .success, failure: nil
            )
        } catch let error as TransformError {
            transformSession.fail(error)
            snapResolution = nil
            transformFailure = error
            recordTransformDiagnostic(
                command, start: start, revision: nil,
                result: error == .cancelled ? .cancelled
                    : [.staleDocument, .staleRevision, .staleRenderer].contains(error) ? .stale : .failure,
                failure: error
            )
        } catch let error as CommandExecutionError {
            let mapped: TransformError = switch error {
            case .cancelled: .cancelled
            case .revisionExhausted: .revisionExhausted
            case .disabled: .staleRevision
            case .invalidResult: .invalidResult
            }
            transformSession.fail(mapped)
            snapResolution = nil
            transformFailure = mapped
            recordTransformDiagnostic(
                command, start: start, revision: nil,
                result: error == .cancelled ? .cancelled : .failure,
                failure: mapped
            )
        } catch {}
    }

    private func recordTransformDiagnostic(
        _ command: GeometryTransformCommand,
        start: UInt64,
        revision: UInt64?,
        result: TransformDiagnosticResult,
        failure: TransformError?
    ) {
        let record = TransformDiagnosticFactory.make(
            command: command,
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
            resultRevision: revision,
            result: result,
            failure: failure
        )
        Task { await transformDiagnostics.append(record) }
    }

    var insertionPreviewOverlay: CanvasEditorOverlay? {
        if let gesture = pageFlowGesture, let frame = pageFlowMarker {
            return .init(id: .init(gesture.nodeID.rawValue), objectID: gesture.nodeID, frame: frame,
                         kind: gesture.resizesHeight ? "flow-height-preview" : "flow-insertion-boundary")
        }
        let preview: InsertionPreview
        switch insertionSession.phase {
        case .previewing(let value), .committing(let value): preview = value
        default: return nil
        }
        if preview.kind == .section, let page = activeAuthoringPage, page.role != .componentDefinition,
           let requestedID = insertionParentID, let requested = page.nodes.first(where: { $0.id == requestedID }) {
            let redirect = CanonicalPageFlow.role(requested).map { $0 != .body } ?? false
            let parentID = redirect ? page.rootNodeIDs.first : requestedID
            if let parent = page.nodes.first(where: { $0.id == parentID }) {
                let index = CanonicalPageFlow.insertionIndex(role: .body, parent: parent, page: page,
                    pointerY: preview.geometry.origin.y, breakpoint: viewportPreset.responsiveBreakpoint,
                    width: viewportState.contentBounds.size.width)
                let boundary = CanonicalPageFlow.boundaryFrame(parent: parent, page: page, index: index,
                    breakpoint: viewportPreset.responsiveBreakpoint, width: viewportState.contentBounds.size.width)
                return .init(id: .init(preview.nodeID.rawValue), objectID: preview.nodeID,
                    frame: .init(origin: boundary.origin, size: .init(width: boundary.size.width, height: 3 / viewportState.zoom.value)),
                    kind: "flow-insertion-boundary")
            }
        }
        return CanvasEditorOverlay(
            id: CanvasOverlayID(preview.nodeID.rawValue),
            objectID: preview.nodeID,
            frame: preview.geometry.frame,
            kind: "insertion-preview-\(preview.kind.rawValue)"
        )
    }

    var insertionStatus: String {
        switch insertionSession.phase {
        case .inactive: "Insertion inactive"
        case .armed(let kind): "\(kind.rawValue.capitalized) tool armed"
        case .previewing(let value): "Previewing \(value.kind.rawValue)"
        case .committing(let value): "Inserting \(value.kind.rawValue)…"
        case .cancelled: "Insertion cancelled"
        case .failed(let error): error.localizedDescription
        }
    }

    func insertionAvailability(_ kind: InsertionKind,
                               template: AuthoringElementTemplate? = nil) -> InsertionAvailability {
        guard let command = makeInsertionCommand(
            kind,
            at: defaultInsertionPoint(for: kind),
            provenance: .menu,
            nodeID: NodeID(),
            useCurrentIdentity: true
        ) else { return .disabled("The active page has no valid frame destination.") }
        let document = authoringDocument, context = insertionValidationContext
        let registry = insertionRegistry
        let key = InsertionAvailabilityKey(identity: command.identity, viewport: viewportState,
            renderer: canvasRenderPlan?.identity, context: context, parentID: command.parentID,
            index: command.index, assetID: command.imageAssetID)
        return insertionAvailabilityCache.resolve(.init(kind: kind, template: template), key: key) {
            registry.availability(for: command, in: document, context: context, template: template)
        }
    }

    func previewInsertion(at point: WorldPoint) {
        guard selectedTool != .select && selectedTool != .image && selectedTool != .component,
              insertionValidationContext.isLifecycleAvailable else { return }
        insertionSession.preview(at: point)
        objectWillChange.send()
    }

    func performDefaultInsertion(_ kind: InsertionKind, provenance: InsertionProvenance,
                                 template: AuthoringElementTemplate? = nil) {
        guard prepareForWorkspaceAction(.context) else { return }
        let visible = viewportState.visibleWorldRect
        let insertionPoint: WorldPoint
        if let template {
            insertionPoint = .init(
                x: visible.origin.x + max(0, (visible.size.width - template.size.width) / 2),
                y: visible.origin.y + max(0, (visible.size.height - template.size.height) / 2)
            )
        } else {
            insertionPoint = defaultInsertionPoint(for: kind)
        }
        let tool = CanvasTool(rawValue: kind.rawValue) ?? .select
        selectedTool = tool
        armInsertion(kind)
        // Named header/menu/accessibility actions are one-shot commands. Do
        // not leave an armed tool behind to create a ghost preview on a later
        // pointer move; explicit canvas tools retain repeat insertion below.
        commitInsertion(kind, at: insertionPoint, provenance: provenance,
                        keepsToolArmed: false, template: template)
    }

    func cancelInsertion(resetTool: Bool) {
        let wasActive: Bool
        switch insertionSession.phase {
        case .inactive, .cancelled: wasActive = false
        default: wasActive = true
        }
        insertionSession.cancel()
        insertionFailure = nil
        if resetTool, InsertionKind(rawValue: selectedTool.rawValue) != nil { selectedTool = .select }
        if wasActive {
            lastInsertionAnnouncement = "Insertion cancelled"
            announcementPoster.post(lastInsertionAnnouncement)
        }
        objectWillChange.send()
    }

    func performEscape() {
        if selectionMarqueeDraft != nil {
            cancelCanvasSelectionMarquee()
            return
        }
        switch dragDropSession.phase {
        case .drafting, .previewing, .committing, .failed:
            cancelDragDrop(); return
        case .inactive, .cancelled: break
        }
        if textEditingSession.isActive {
            cancelTextEditing()
            return
        }
        switch guideEditingSession.phase {
        case .drafting, .previewing, .committing, .failed:
            cancelGuideEditing()
            return
        case .inactive, .cancelled:
            break
        }
        switch transformSession.phase {
        case .drafting, .previewing, .committing, .failed:
            cancelTransform()
            return
        case .inactive, .cancelled:
            break
        }
        switch insertionSession.phase {
        case .armed, .previewing, .committing, .failed:
            cancelInsertion(resetTool: true)
        case .inactive, .cancelled:
            performSelectionCommand(.escape, provenance: .keyboard)
        }
    }

    var canCopySelection: Bool {
        guard clipboardOperationIdentity != nil, !selectionState.isEmpty,
              !textEditingSession.isActive,
              let page = activeAuthoringPage else { return false }
        return selectedCanonicalNodes.count == selectionState.count
            && selectedCanonicalNodes.allSatisfy { !page.rootNodeIDs.contains($0.id) }
    }

    var canCutSelection: Bool {
        canCopySelection && clipboardValidationContext.lifecycleAvailable
            && selectedCanonicalNodes.allSatisfy { !$0.selectionBooleanProperty("locked") }
    }

    var canPasteSiteForgeObjects: Bool {
        guard !textEditingSession.isActive,
              clipboardValidationContext.lifecycleAvailable else { return false }
        // Keep synchronous menu validation cheap. The action performs bounded
        // decoding and complete dependency validation before any mutation.
        return NSPasteboard.general.availableType(from: [.siteForgeObjects]) != nil
    }

    /// Copy prepares every dependency before replacing the pasteboard. A
    /// failed read or validation therefore preserves both canonical content
    /// and the user's prior clipboard contents.
    @discardableResult
    func copySelection(provenance: ClipboardOperationProvenance) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        guard let identity = clipboardOperationIdentity else {
            rejectClipboard(.emptySelection, operation: "copy", count: 0, started: started)
            return false
        }
        do {
            let envelope = try clipboardRegistry.prepareCopy(
                identity: identity, document: authoringDocument,
                resourceData: { [lifecycle] resourceID in
                    (try lifecycle.projectResourceDescriptor(for: resourceID),
                     try lifecycle.projectResourceData(for: resourceID))
                }
            )
            let data = try SiteForgeClipboardCodec.encode(envelope)
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            guard pasteboard.setData(data, forType: .siteForgeObjects) else {
                throw ClipboardTransferError.clipboardUnavailable
            }
            lastClipboardAnnouncement = "Copied \(envelope.roots.count) object\(envelope.roots.count == 1 ? "" : "s")"
            announcementPoster.post(lastClipboardAnnouncement)
            recordClipboard(operation: "copy", ids: envelope.roots, count: envelope.nodes.count, failure: nil, started: started)
            return true
        } catch let error as ClipboardTransferError {
            rejectClipboard(error, operation: "copy", ids: identity.selectedNodeIDs, count: identity.selectedNodeIDs.count, started: started)
            return false
        } catch {
            rejectClipboard(.invalidDependency, operation: "copy", ids: identity.selectedNodeIDs, count: identity.selectedNodeIDs.count, started: started)
            return false
        }
    }

    /// Cut never mutates until the complete, validated payload is on the
    /// native pasteboard. Removal is one existing atomic batch transaction.
    @discardableResult
    func cutSelection(provenance: ClipboardOperationProvenance) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        guard let identity = clipboardOperationIdentity else {
            rejectClipboard(.emptySelection, operation: "cut", count: 0, started: started)
            return false
        }
        do {
            let envelope = try clipboardRegistry.prepareCopy(
                identity: identity, document: authoringDocument,
                resourceData: { [lifecycle] resourceID in
                    (try lifecycle.projectResourceDescriptor(for: resourceID),
                     try lifecycle.projectResourceData(for: resourceID))
                }
            )
            let data = try SiteForgeClipboardCodec.encode(envelope)
            let removal = try clipboardRegistry.prepareCutRemoval(
                envelope: envelope, identity: identity,
                document: authoringDocument, context: clipboardValidationContext
            )
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            guard pasteboard.setData(data, forType: .siteForgeObjects) else {
                throw ClipboardTransferError.clipboardUnavailable
            }
            _ = try documentSession.execute(removal)
            refreshSelectionScene(boundary: .rendererGeneration)
            lastClipboardAnnouncement = "Cut \(envelope.roots.count) object\(envelope.roots.count == 1 ? "" : "s")"
            announcementPoster.post(lastClipboardAnnouncement)
            recordClipboard(operation: "cut", ids: envelope.roots, count: envelope.nodes.count, failure: nil, started: started)
            return true
        } catch let error as ClipboardTransferError {
            rejectClipboard(error, operation: "cut", ids: identity.selectedNodeIDs, count: identity.selectedNodeIDs.count, started: started)
            return false
        } catch {
            rejectClipboard(.invalidSelection, operation: "cut", ids: identity.selectedNodeIDs, count: identity.selectedNodeIDs.count, started: started)
            return false
        }
    }

    @discardableResult
    func pasteSiteForgeObjects(
        placement: ClipboardPastePlacement = .offset,
        provenance: ClipboardOperationProvenance,
        intoSlot slotID: ComponentSlotPropertyID? = nil
    ) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        guard let identity = clipboardOperationIdentity else {
            rejectClipboard(.unavailable("The active page is not ready for Paste."), operation: "paste", count: 0, started: started)
            return false
        }
        do {
            guard let data = NSPasteboard.general.data(forType: .siteForgeObjects) else {
                throw ClipboardTransferError.clipboardUnavailable
            }
            let envelope = try SiteForgeClipboardCodec.decode(data)
            var context = clipboardValidationContext
            if let slotID {
                // OD-018: paste as top-level items of the selected copy's slot.
                guard let instance = selectedComponent else { throw ClipboardTransferError.invalidTarget }
                context = .init(liveIdentity: context.liveIdentity, activeContainerID: instance.id,
                                lifecycleAvailable: context.lifecycleAvailable, disabledReason: context.disabledReason,
                                slotID: slotID)
            }
            let prepared = try clipboardRegistry.preparePaste(
                envelope: envelope, identity: identity, document: authoringDocument,
                context: context, placement: placement
            )
            if let summary = prepared.componentSummary, !summary.entries.isEmpty {
                pendingClipboardTransfer = prepared
                pendingClipboardEnvelopeNodeCount = envelope.nodes.count
                pendingClipboardOperation = placement == .inPlace ? "paste-in-place" : "paste"
                pendingClipboardStarted = started
                pendingClipboardComponentSummary = summary
                isClipboardComponentPreflightPresented = true
                lastClipboardAnnouncement = summary.accessibilitySummary + " Review before importing."
                announcementPoster.post(lastClipboardAnnouncement)
                return true
            }
            try executeClipboardTransfer(prepared)
            pendingSelectionAfterClipboard = prepared.insertedRootIDs
            refreshSelectionScene(boundary: .rendererGeneration)
            lastClipboardAnnouncement = "Pasted \(prepared.insertedRootIDs.count) object\(prepared.insertedRootIDs.count == 1 ? "" : "s")"
            announcementPoster.post(lastClipboardAnnouncement)
            recordClipboard(operation: placement == .inPlace ? "paste-in-place" : "paste",
                            ids: prepared.insertedRootIDs, count: envelope.nodes.count, failure: nil, started: started)
            return true
        } catch let error as ClipboardTransferError {
            rejectClipboard(error, operation: "paste", ids: [], count: 0, started: started)
            return false
        } catch {
            rejectClipboard(.invalidDependency, operation: "paste", ids: [], count: 0, started: started)
            return false
        }
    }

    /// Duplicate uses the identical remap/transaction compiler but deliberately
    /// leaves the user's system clipboard unchanged.
    @discardableResult
    func duplicateSelection(provenance: ClipboardOperationProvenance) -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        guard let identity = clipboardOperationIdentity else {
            rejectClipboard(.emptySelection, operation: "duplicate", count: 0, started: started)
            return false
        }
        do {
            let envelope = try clipboardRegistry.prepareCopy(
                identity: identity, document: authoringDocument,
                resourceData: { [lifecycle] resourceID in
                    (try lifecycle.projectResourceDescriptor(for: resourceID),
                     try lifecycle.projectResourceData(for: resourceID))
                }
            )
            let duplicateContext = try duplicateClipboardContext(for: envelope)
            let prepared = try clipboardRegistry.preparePaste(
                envelope: envelope, identity: identity, document: authoringDocument,
                context: duplicateContext, placement: .offset
            )
            try executeClipboardTransfer(prepared)
            pendingSelectionAfterClipboard = prepared.insertedRootIDs
            refreshSelectionScene(boundary: .rendererGeneration)
            lastClipboardAnnouncement = "Duplicated \(prepared.insertedRootIDs.count) object\(prepared.insertedRootIDs.count == 1 ? "" : "s")"
            announcementPoster.post(lastClipboardAnnouncement)
            recordClipboard(operation: "duplicate", ids: prepared.insertedRootIDs, count: envelope.nodes.count, failure: nil, started: started)
            return true
        } catch let error as ClipboardTransferError {
            rejectClipboard(error, operation: "duplicate", ids: identity.selectedNodeIDs, count: identity.selectedNodeIDs.count, started: started)
            return false
        } catch {
            rejectClipboard(.invalidDependency, operation: "duplicate", ids: identity.selectedNodeIDs, count: identity.selectedNodeIDs.count, started: started)
            return false
        }
    }

    private var clipboardOperationIdentity: ClipboardOperationIdentity? {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else { return nil }
        return .init(
            documentID: authoringDocument.id, pageID: pageID,
            revision: authoringDocument.revision, sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration,
            selectedNodeIDs: selectionState.orderedIDs
        )
    }

    private var pendingClipboardTransfer: PreparedClipboardTransfer?
    private var pendingClipboardEnvelopeNodeCount = 0
    private var pendingClipboardOperation = "paste"
    private var pendingClipboardStarted: UInt64 = 0

    func confirmCrossProjectComponentPaste() {
        guard let prepared = pendingClipboardTransfer else {
            cancelCrossProjectComponentPaste(); return
        }
        do {
            try executeClipboardTransfer(prepared)
            pendingSelectionAfterClipboard = prepared.insertedRootIDs
            refreshSelectionScene(boundary: .rendererGeneration)
            lastClipboardAnnouncement = "Imported component dependencies and pasted \(prepared.insertedRootIDs.count) object\(prepared.insertedRootIDs.count == 1 ? "" : "s")"
            announcementPoster.post(lastClipboardAnnouncement)
            recordClipboard(operation: pendingClipboardOperation, ids: prepared.insertedRootIDs,
                            count: pendingClipboardEnvelopeNodeCount, failure: nil, started: pendingClipboardStarted)
            clearPendingComponentPaste()
        } catch let error as ClipboardTransferError {
            rejectClipboard(error, operation: pendingClipboardOperation, count: pendingClipboardEnvelopeNodeCount,
                            started: pendingClipboardStarted)
            clearPendingComponentPaste()
        } catch {
            rejectClipboard(.invalidDependency, operation: pendingClipboardOperation,
                            count: pendingClipboardEnvelopeNodeCount, started: pendingClipboardStarted)
            clearPendingComponentPaste()
        }
    }

    func cancelCrossProjectComponentPaste() {
        if pendingClipboardTransfer != nil {
            lastClipboardAnnouncement = ClipboardTransferError.cancelled.localizedDescription
            announcementPoster.post(lastClipboardAnnouncement)
        }
        clearPendingComponentPaste()
    }

    private func clearPendingComponentPaste() {
        pendingClipboardTransfer = nil
        pendingClipboardComponentSummary = nil
        pendingClipboardEnvelopeNodeCount = 0
        pendingClipboardOperation = "paste"
        pendingClipboardStarted = 0
        isClipboardComponentPreflightPresented = false
    }

    private var clipboardValidationContext: ClipboardValidationContext {
        let reason: String?
        // OD-034: copy, cut, paste and duplicate also work inside the
        // definition being edited; paste refuses a component inside itself.
        if isPreviewPresented { reason = "Close Preview before editing clipboard content."
        } else {
            switch lifecycle.phase {
            case .saving, .autosaving: reason = "Wait for the current save operation to finish."
            case .conflicted: reason = "Resolve the file conflict before transferring content."
            case .clean, .modified, .failed, .recovered: reason = nil
            }
        }
        let fallback = ClipboardOperationIdentity(
            documentID: authoringDocument.id,
            pageID: effectiveSelectedPageID ?? PageID(), revision: authoringDocument.revision,
            sceneID: canvasRenderPlan?.identity.sceneID ?? CanvasViewportSceneID(),
            rendererGeneration: canvasRenderPlan?.identity.sceneGeneration ?? UInt64.max,
            selectedNodeIDs: selectionState.orderedIDs
        )
        return .init(liveIdentity: clipboardOperationIdentity ?? fallback,
                     activeContainerID: insertionParentID,
                     lifecycleAvailable: reason == nil, disabledReason: reason)
    }

    private func duplicateClipboardContext(
        for envelope: SiteForgeClipboardEnvelope
    ) throws -> ClipboardValidationContext {
        guard let page = activeAuthoringPage else { throw ClipboardTransferError.invalidTarget }
        let byID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
        let parents = try envelope.roots.map { root -> NodeID in
            guard let node = byID[root], case .node(let parent) = node.parent else {
                throw ClipboardTransferError.invalidTarget
            }
            return parent
        }
        guard let parent = parents.first, parents.allSatisfy({ $0 == parent }) else {
            throw ClipboardTransferError.invalidTarget
        }
        let base = clipboardValidationContext
        return .init(
            liveIdentity: base.liveIdentity,
            activeContainerID: parent,
            lifecycleAvailable: base.lifecycleAvailable,
            disabledReason: base.disabledReason
        )
    }

    private func executeClipboardTransfer(_ prepared: PreparedClipboardTransfer) throws {
        guard prepared.documentID == authoringDocument.id,
              prepared.revision == authoringDocument.revision else {
            throw ClipboardTransferError.stale
        }
        func install(_ index: Int) throws {
            guard index < prepared.resources.count else {
                _ = try documentSession.execute(prepared.command)
                return
            }
            let dependency = prepared.resources[index]
            try lifecycle.installingProjectResource(dependency.descriptor, data: dependency.bytes) {
                try install(index + 1)
            }
        }
        try install(0)
    }

    private func rejectClipboard(_ error: ClipboardTransferError, operation: String, ids: [NodeID] = [], count: Int, started: UInt64) {
        lastClipboardAnnouncement = error.localizedDescription
        announcementPoster.post(lastClipboardAnnouncement)
        recordClipboard(operation: operation, ids: ids, count: count, failure: error, started: started)
    }

    private func recordClipboard(operation: String, ids: [NodeID], count: Int, failure: ClipboardTransferError?, started: UInt64) {
        let duration = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
        let record = ClipboardDiagnosticRecord(
            requirementID: "SF-0308-008", operation: operation,
            sanitizedObjectIdentifiers: ClipboardDiagnosticSanitizer.identifiers(for: ids), objectCount: count,
            durationMilliseconds: duration,
            resultRevision: failure == nil ? authoringDocument.revision : nil,
            failureCategory: failure?.diagnosticCategory
        )
        Task { await clipboardDiagnostics.append(record) }
    }

    var dragDropStatus: String {
        switch dragDropSession.phase {
        case .inactive: "Drag and drop inactive"
        case .drafting: "Preparing move"
        case .previewing: "Previewing move"
        case .committing: "Committing move"
        case .cancelled: "Drag cancelled"
        case .failed(let error): error.localizedDescription
        }
    }

    /// Drag previews belong only to this workspace scene. They are deliberately
    /// exposed as a rendering hint rather than a document mutation.
    var activeDragDropPreview: DragDropPreview? {
        if case .previewing(let preview) = dragDropSession.phase { return preview }
        if case .committing(let preview) = dragDropSession.phase { return preview }
        return nil
    }

    func isDragInsertionPreview(before targetID: NodeID) -> Bool {
        guard let preview = activeDragDropPreview,
              let destination = dragDestination(before: targetID) else { return false }
        // This is a pre-commit hierarchy view, so the visible marker belongs
        // to the requested row boundary. `committedDestination` is the
        // post-removal index used only by the canonical move command.
        return preview.destination == destination
    }

    func isDragNestingPreview(in targetID: NodeID) -> Bool {
        guard let preview = activeDragDropPreview else { return false }
        if case .container(let parentID, _) = preview.destination { return parentID == targetID }
        return false
    }

    func dragDropAvailability(sourceID: NodeID, destination: DragDestination, provenance: DragDropProvenance = .menu) -> DragDropAvailability {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else {
            return .disabled(.pageUnavailable)
        }
        if let selectionError = dragDropSelectionError(for: sourceID) {
            return .disabled(selectionError)
        }
        let identity = DragOperationIdentity(sessionID: DragSessionID(), documentID: authoringDocument.id, pageID: pageID, revision: authoringDocument.revision, sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration)
        let document = authoringDocument, context = dragDropValidationContext
        let registry = dragDropRegistry
        let key = DragDropAvailabilityKey(scope: layoutInspectorDraftScope, revision: document.revision,
            renderer: plan.identity, context: context)
        return dragDropAvailabilityCache.resolve(.init(sourceID: sourceID, destination: destination, provenance: provenance), key: key) {
            registry.availability(for: .init(identity: identity, sourceNodeID: sourceID,
                destination: destination, provenance: provenance), in: document, context: context)
        }
    }

    /// Named accessibility actions remain discoverable when a row is focused,
    /// but an unavailable action must explain its typed reason rather than
    /// silently doing nothing. This only changes editor convenience state.
    func announceDragDropUnavailable(_ reason: String) {
        lastDragDropAnnouncement = reason
        announcementPoster.post(reason)
    }

    /// Opens the only scene-local capability accepted from an asynchronous
    /// AppKit drag provider. Cancellation and every document boundary clear it.
    func beginPointerDrag(sourceID: NodeID) -> LocalLayerDragTransfer? {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else { return nil }
        cancelDragDrop()
        if let selectionError = dragDropSelectionError(for: sourceID) {
            rejectDragDropStart(
                sourceID: sourceID,
                pageID: pageID,
                plan: plan,
                error: selectionError,
                provenance: .pointer
            )
            return nil
        }
        let identity = dragDropSession.begin(
            documentID: authoringDocument.id,
            pageID: pageID,
            revision: authoringDocument.revision,
            sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration
        )
        let transfer = LocalLayerDragTransfer(sessionID: identity.sessionID, sourceNodeID: sourceID)
        activePointerDragTransfer = transfer
        activePointerDropCallback = nil
        dragDropFailure = nil
        lastDragDropAnnouncement = "Dragging object"
        announcementPoster.post(lastDragDropAnnouncement)
        return transfer
    }

    @discardableResult
    func beginPointerDropCallback() -> LocalLayerDragCallbackToken? {
        guard let transfer = activePointerDragTransfer,
              pointerDragMatchesActiveSession(transfer) else { return nil }
        pointerDragCallbackGeneration &+= 1
        let token = LocalLayerDragCallbackToken(
            sessionID: transfer.sessionID,
            generation: pointerDragCallbackGeneration
        )
        activePointerDropCallback = token
        return token
    }

    @discardableResult
    func previewPointerDrag(
        _ transfer: LocalLayerDragTransfer,
        destination: DragDestination,
        callback: LocalLayerDragCallbackToken
    ) -> Bool {
        guard pointerDragMatchesActiveSession(transfer),
              activePointerDropCallback == callback,
              callback.sessionID == transfer.sessionID,
              let identity = dragDropSession.identity else {
            return false
        }
        return previewDragDrop(DragDropCommand(
            identity: identity,
            sourceNodeID: transfer.sourceNodeID,
            destination: destination,
            provenance: .pointer
        ))
    }

    /// Synchronous automation and unit tests use the same capability path but
    /// acquire their callback token at the call boundary.
    @discardableResult
    func previewPointerDrag(_ transfer: LocalLayerDragTransfer, destination: DragDestination) -> Bool {
        guard let callback = beginPointerDropCallback() else { return false }
        return previewPointerDrag(transfer, destination: destination, callback: callback)
    }

    @discardableResult
    func commitPointerDrag(
        _ transfer: LocalLayerDragTransfer,
        destination: DragDestination,
        callback: LocalLayerDragCallbackToken
    ) -> Bool {
        guard pointerDragMatchesActiveSession(transfer),
              activePointerDropCallback == callback,
              callback.sessionID == transfer.sessionID else { return false }
        if case .drafting = dragDropSession.phase,
           !previewPointerDrag(transfer, destination: destination, callback: callback) {
            return false
        }
        guard case .previewing(let preview) = dragDropSession.phase,
              preview.sourceNodeID == transfer.sourceNodeID,
              preview.destination == destination else {
            return false
        }
        activePointerDragTransfer = nil
        invalidatePointerDropCallbacks()
        return commitDragDrop(provenance: .pointer)
    }

    @discardableResult
    func commitPointerDrag(_ transfer: LocalLayerDragTransfer, destination: DragDestination) -> Bool {
        guard let callback = beginPointerDropCallback() else { return false }
        return commitPointerDrag(transfer, destination: destination, callback: callback)
    }

    /// Moving between layer-row drop targets clears only the visual insertion
    /// hint. The source capability remains valid until explicit cancellation,
    /// completion, or a lifecycle/document boundary.
    func clearPointerDragPreview() {
        guard activePointerDragTransfer != nil else { return }
        invalidatePointerDropCallbacks()
        dragDropSession.clearPreview()
    }

    @discardableResult
    func previewDragDrop(sourceID: NodeID, destination: DragDestination, provenance: DragDropProvenance) -> Bool {
        guard let pageID = effectiveSelectedPageID, let plan = canvasRenderPlan else { return false }
        if let selectionError = dragDropSelectionError(for: sourceID) {
            cancelDragDrop()
            rejectDragDropStart(
                sourceID: sourceID,
                pageID: pageID,
                plan: plan,
                error: selectionError,
                provenance: provenance
            )
            return false
        }
        let identity = dragDropSession.begin(documentID: authoringDocument.id, pageID: pageID, revision: authoringDocument.revision, sceneID: plan.identity.sceneID, rendererGeneration: plan.identity.sceneGeneration)
        let command = DragDropCommand(identity: identity, sourceNodeID: sourceID, destination: destination, provenance: provenance)
        return previewDragDrop(command)
    }

    @discardableResult
    private func previewDragDrop(_ command: DragDropCommand) -> Bool {
        do {
            let prepared = try dragDropRegistry.prepare(command, in: authoringDocument, context: dragDropValidationContext)
            dragDropSession.preview(prepared.preview)
            dragDropFailure = nil
            lastDragDropAnnouncement = "Valid drop position"
            announcementPoster.post(lastDragDropAnnouncement)
            recordDragDropDiagnostic(command, start: DispatchTime.now().uptimeNanoseconds, result: .success, failure: nil)
            return true
        } catch let error as DragDropError {
            dragDropSession.fail(error); dragDropFailure = error
            lastDragDropAnnouncement = error.localizedDescription; announcementPoster.post(lastDragDropAnnouncement)
            recordDragDropDiagnostic(command, start: DispatchTime.now().uptimeNanoseconds, result: error == .cancelled ? .cancelled : .failure, failure: error)
            return false
        } catch { return false }
    }

    @discardableResult
    func commitDragDrop(provenance: DragDropProvenance) -> Bool {
        guard let preview = dragDropSession.commit() else { return false }
        let command = DragDropCommand(identity: preview.identity, sourceNodeID: preview.sourceNodeID, destination: preview.destination, provenance: provenance)
        let start = DispatchTime.now().uptimeNanoseconds
        do {
            let prepared = try dragDropRegistry.prepare(command, in: authoringDocument, context: dragDropValidationContext)
            let priorSelection = selectionState
            _ = try documentSession.execute(prepared.command)
            restoreSurvivingSelection(priorSelection)
            pendingSelectionAfterInspectorEdit = selectionState
            dragDropFailure = nil
            lastDragDropAnnouncement = "Moved object"
            announcementPoster.post(lastDragDropAnnouncement)
            recordDragDropDiagnostic(command, start: start, result: .success, failure: nil)
            dragDropSession.deactivate()
            activePointerDragTransfer = nil
            invalidatePointerDropCallbacks()
            refreshSelectionScene(boundary: .rendererGeneration)
            return true
        } catch let error as DragDropError {
            dragDropSession.fail(error); dragDropFailure = error
            recordDragDropDiagnostic(command, start: start, result: error == .cancelled ? .cancelled : .failure, failure: error)
        } catch { dragDropSession.fail(.staleRevision); dragDropFailure = .staleRevision }
        activePointerDragTransfer = nil
        invalidatePointerDropCallbacks()
        return false
    }

    func performDragDrop(sourceID: NodeID, destination: DragDestination, provenance: DragDropProvenance) {
        guard previewDragDrop(sourceID: sourceID, destination: destination, provenance: provenance) else { return }
        commitDragDrop(provenance: provenance)
    }

    func dragDestination(before targetID: NodeID) -> DragDestination? {
        guard let pageID = effectiveSelectedPageID,
              let page = authoringDocument.pages.first(where: { $0.id == pageID }),
              let target = page.nodes.first(where: { $0.id == targetID }) else { return nil }
        switch target.parent {
        case .page:
            guard let index = page.rootNodeIDs.firstIndex(of: targetID) else { return nil }
            return .root(pageID, index: index)
        case .node(let parentID):
            guard let parent = page.nodes.first(where: { $0.id == parentID }),
                  let index = parent.childIDs.firstIndex(of: targetID) else { return nil }
            return .container(parentID, index: index)
        }
    }

    func dragDestination(nestingIn targetID: NodeID) -> DragDestination? {
        guard let pageID = effectiveSelectedPageID,
              let page = authoringDocument.pages.first(where: { $0.id == pageID }),
              let target = page.nodes.first(where: { $0.id == targetID }) else { return nil }
        return .container(targetID, index: target.childIDs.count)
    }

    func cancelDragDrop() {
        let wasActive = dragDropSession.identity != nil || activePointerDragTransfer != nil
        activePointerDragTransfer = nil
        invalidatePointerDropCallbacks()
        guard wasActive else { return }
        dragDropSession.cancel(); dragDropFailure = nil
        lastDragDropAnnouncement = "Drag cancelled; document unchanged"
        announcementPoster.post(lastDragDropAnnouncement)
    }

    private func pointerDragMatchesActiveSession(_ transfer: LocalLayerDragTransfer) -> Bool {
        guard activePointerDragTransfer == transfer,
              let identity = dragDropSession.identity else { return false }
        return identity.sessionID == transfer.sessionID
    }

    /// Dragging is a single-object operation in this slice. The canonical
    /// drag registry remains selection-agnostic; this scene-owned bridge
    /// applies the noncanonical selection contract uniformly to pointer,
    /// keyboard, menu, contextual, accessibility, and automation entry paths.
    private func dragDropSelectionError(for sourceID: NodeID) -> DragDropError? {
        guard selectionState.orderedIDs.contains(sourceID) else {
            return .sourceNotSelected
        }
        guard selectionState.count == 1 else {
            return .multipleSelectionUnsupported
        }
        return nil
    }

    private func rejectDragDropStart(
        sourceID: NodeID,
        pageID: PageID,
        plan: CanvasRenderPlan,
        error: DragDropError,
        provenance: DragDropProvenance
    ) {
        let identity = dragDropSession.begin(
            documentID: authoringDocument.id,
            pageID: pageID,
            revision: authoringDocument.revision,
            sceneID: plan.identity.sceneID,
            rendererGeneration: plan.identity.sceneGeneration
        )
        let command = DragDropCommand(
            identity: identity,
            sourceNodeID: sourceID,
            destination: .root(pageID, index: 0),
            provenance: provenance
        )
        dragDropSession.fail(error)
        dragDropFailure = error
        lastDragDropAnnouncement = error.localizedDescription
        announcementPoster.post(lastDragDropAnnouncement)
        recordDragDropDiagnostic(
            command,
            start: DispatchTime.now().uptimeNanoseconds,
            result: .failure,
            failure: error
        )
    }

    private func invalidatePointerDropCallbacks() {
        pointerDragCallbackGeneration &+= 1
        activePointerDropCallback = nil
    }

    private var dragDropValidationContext: DragDropValidationContext {
        let disabled: String?
        if isPreviewPresented {
            disabled = "Close Preview before moving content."
        } else {
            switch lifecycle.phase {
            case .saving, .autosaving:
                disabled = "Wait for the current save operation to finish."
            case .conflicted:
                disabled = "Resolve the file conflict before moving content."
            case .clean, .modified, .failed, .recovered:
                disabled = nil
            }
        }
        // Layers/drag ownership is canonical and may include nonvisual
        // structural containers. Rendering still excludes geometry-less blank
        // roots, but they must remain valid parents for a typed move command.
        let canonicalIDs = Set(
            authoringDocument.pages
                .first(where: { $0.id == effectiveSelectedPageID })?
                .nodes.map(\.id) ?? []
        )
        return .init(activePageID: effectiveSelectedPageID ?? PageID(), sceneID: canvasRenderPlan?.identity.sceneID ?? CanvasViewportSceneID(), rendererGeneration: canvasRenderPlan?.identity.sceneGeneration ?? UInt64.max, availableNodeIDs: canonicalIDs, isLifecycleAvailable: disabled == nil, lifecycleDisabledReason: disabled)
    }

    private func recordDragDropDiagnostic(_ command: DragDropCommand, start: UInt64, result: DragDropDiagnosticResult, failure: DragDropError?) {
        let record = DragDropDiagnosticFactory.make(command: command, durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000, result: result, failure: failure)
        Task { await dragDropDiagnostics.append(record) }
    }

    private func defaultInsertionPoint(for kind: InsertionKind) -> WorldPoint {
        let visible = viewportState.visibleWorldRect
        // Default insertion is a canonical command input, so its placement
        // must use the same v1 dimensions as the eventual node. In
        // particular, a Section is 960×320 rather than the legacy Frame
        // fallback; otherwise the apparent "centre" is its top-left corner.
        let size = InsertionGeometry.defaultValue(for: kind, at: .init(x: 0, y: 0)).size
        return WorldPoint(
            x: visible.origin.x + max(0, (visible.size.width - size.width) / 2),
            y: visible.origin.y + max(0, (visible.size.height - size.height) / 2)
        )
    }

    private var insertionValidationContext: InsertionValidationContext {
        let page = activeAuthoringPage
        // Structural page roots intentionally do not produce render objects,
        // but they remain valid canonical insertion destinations for an empty
        // page. A newly inserted canonical container can also become the
        // selected insertion parent one publication before the selection
        // scene adopts its render target. Eligibility therefore comes from
        // the active page's responsive visibility for that exact parent,
        // while every other target continues to use the adopted scene. This
        // keeps menu validation deterministic without making hidden
        // containers or stale nodes available.
        let available = selectionScene.map { scene in
            var result = Set(scene.targets.filter(\.isAvailable).map(\.id))
                .union(page?.rootNodeIDs ?? [])
            if let page,
               let parentID = insertionParentID,
               page.effectiveVisibleNodeIDs(breakpoint: viewportPreset.responsiveBreakpoint).contains(parentID) {
                result.insert(parentID)
            }
            return result
        }
        let lifecycleAvailable: Bool
        let reason: String?
        if isPreviewPresented {
            lifecycleAvailable = false
            reason = "Close Preview before inserting content."
        } else {
            switch lifecycle.phase {
            case .saving, .autosaving:
                // Durable saves and recovery autosaves operate on immutable
                // document/history snapshots. A later canonical transaction
                // advances the revision, causing the completed write to
                // publish Modified rather than overwriting or claiming the
                // newer state. Insertion therefore remains available just as
                // inline text editing does; blocking it makes ordinary native
                // menu commands timing-dependent on background I/O.
                lifecycleAvailable = true
                reason = nil
            case .conflicted:
                lifecycleAvailable = false
                reason = "Resolve the file conflict before inserting content."
            case .clean, .modified, .failed, .recovered:
                lifecycleAvailable = true
                reason = nil
            }
        }
        return InsertionValidationContext(
            activePageID: page?.id ?? PageID(),
            activeRoute: page?.route ?? PageRoute(rawValue: "/unavailable"),
            operationGeneration: insertionSession.generation,
            availableNodeIDs: available,
            isLifecycleAvailable: lifecycleAvailable,
            lifecycleDisabledReason: reason,
            breakpoint: viewportPreset.responsiveBreakpoint,
            viewportWidth: viewportState.contentBounds.size.width
        )
    }

    private func armInsertion(_ kind: InsertionKind) {
        guard let pageID = effectiveSelectedPageID else { return }
        insertionSession.arm(
            kind: kind,
            documentID: authoringDocument.id,
            pageID: pageID,
            revision: authoringDocument.revision
        )
        insertionFailure = nil
        lastInsertionAnnouncement = "\(kind.rawValue.capitalized) tool armed. Click the canvas or use Insert at Center."
        announcementPoster.post(lastInsertionAnnouncement)
    }

    private var insertionParentID: NodeID? {
        // OD-033: no insertion while a variant is edited (structure is shared).
        guard variantEditingTarget == nil, let page = activeAuthoringPage else { return nil }
        if let primaryID = selectionState.primaryID,
           page.nodes.first(where: { $0.id == primaryID })?.kind.acceptsAuthoredChildren == true {
            return primaryID
        }
        return page.rootNodeIDs.first
    }

    private func makeInsertionCommand(
        _ kind: InsertionKind,
        at point: WorldPoint,
        provenance: InsertionProvenance,
        nodeID: NodeID,
        useCurrentIdentity: Bool = false
    ) -> AuthoringInsertionCommand? {
        guard let pageID = effectiveSelectedPageID,
              let parentID = insertionParentID,
              let page = activeAuthoringPage,
              let parent = page.nodes.first(where: { $0.id == parentID }) else { return nil }
        // Availability queries occur before a tool is armed. They must model
        // the same current document/page/revision boundary as the eventual
        // session, without mutating editor state or falsely disabling a real
        // visible insertion action on an empty canvas.
        let identity = (useCurrentIdentity ? nil : insertionSession.identity) ?? InsertionOperationIdentity(
            documentID: authoringDocument.id,
            pageID: pageID,
            revision: authoringDocument.revision,
            generation: insertionSession.generation
        )
        guard page.id == identity.pageID else { return nil }
        let geometry = InsertionGeometry.defaultValue(for: kind, at: point)
        if kind == .frame {
            return .frame(FrameInsertionCommand(
                identity: identity,
                nodeID: nodeID,
                parentID: parentID,
                index: parent.childIDs.count,
                geometry: geometry,
                provenance: provenance
            ))
        }
        if kind == .text {
            return .text(TextInsertionCommand(
                identity: identity,
                nodeID: nodeID,
                parentID: parentID,
                index: parent.childIDs.count,
                geometry: geometry,
                text: InsertionPolicy.defaultText,
                provenance: provenance
            ))
        }
        if kind == .image {
            guard let assetID = selectedAssetID,
                  authoringDocument.imageAssets.contains(where: { $0.id == assetID }) else {
                return nil
            }
            return .image(ImageInsertionCommand(
                identity: identity, nodeID: nodeID, parentID: parentID,
                index: parent.childIDs.count, geometry: geometry,
                assetID: assetID, provenance: provenance
            ))
        }
        if kind == .button || kind == .link {
            return .control(ControlInsertionCommand(
                kind: kind, identity: identity, nodeID: nodeID, parentID: parentID,
                index: parent.childIDs.count, geometry: geometry, provenance: provenance
            ))
        }
        return .container(ContainerInsertionCommand(
            kind: kind, identity: identity, nodeID: nodeID, parentID: parentID,
            index: parent.childIDs.count, geometry: geometry, provenance: provenance
        ))
    }

    private func commitInsertion(
        _ kind: InsertionKind,
        at point: WorldPoint,
        provenance: InsertionProvenance,
        keepsToolArmed: Bool,
        template: AuthoringElementTemplate? = nil
    ) {
        if insertionSession.identity == nil { armInsertion(kind) }
        let nodeID: NodeID
        let geometry: InsertionGeometry
        if template == nil, case .previewing(let preview) = insertionSession.phase, preview.kind == kind {
            nodeID = preview.nodeID
            geometry = preview.geometry
        } else {
            nodeID = NodeID()
            geometry = template.map { InsertionGeometry(origin: point, size: $0.size) }
                ?? .defaultValue(for: kind, at: point)
        }
        guard var command = makeInsertionCommand(kind, at: geometry.origin, provenance: provenance, nodeID: nodeID) else {
            insertionSession.fail(.missingParent)
            insertionFailure = .missingParent
            return
        }
        // Preserve the exact preview geometry rather than regenerating it after a gesture.
        if kind == .frame, case .frame(let value) = command {
            command = .frame(FrameInsertionCommand(
                identity: value.identity, nodeID: value.nodeID, parentID: value.parentID,
                index: value.index, geometry: geometry, provenance: value.provenance
            ))
        } else if kind == .text, case .text(let value) = command {
            command = .text(TextInsertionCommand(
                identity: value.identity, nodeID: value.nodeID, parentID: value.parentID,
                index: value.index, geometry: geometry, text: value.text, provenance: value.provenance
            ))
        } else if kind == .image, case .image(let value) = command {
            command = .image(ImageInsertionCommand(
                identity: value.identity, nodeID: value.nodeID, parentID: value.parentID,
                index: value.index, geometry: geometry, assetID: value.assetID,
                provenance: value.provenance
            ))
        } else if case .container(let value) = command {
            command = .container(ContainerInsertionCommand(
                kind: value.kind, identity: value.identity, nodeID: value.nodeID, parentID: value.parentID,
                index: value.index, geometry: geometry, provenance: value.provenance
            ))
        }
        let parentRevision = authoringDocument.revision
        let start = DispatchTime.now().uptimeNanoseconds
        let preview = InsertionPreview(kind: kind, nodeID: nodeID, geometry: geometry)
        insertionSession.beginCommit(preview)
        let signpost = OSSignpostID(log: InsertionSignposts.log)
        os_signpost(.begin, log: InsertionSignposts.log, name: "InsertionCommit", signpostID: signpost)
        defer { os_signpost(.end, log: InsertionSignposts.log, name: "InsertionCommit", signpostID: signpost) }
        do {
            let prepared = try insertionRegistry.prepare(
                command,
                in: authoringDocument,
                context: insertionValidationContext,
                template: template
            )
            _ = try documentSession.execute(prepared.documentCommand)
            insertionFailure = nil
            pendingSelectionAfterInsertion = prepared.node.id
            // Combine publication is intentionally asynchronous with respect
            // to this synchronous transaction. Start the next render request
            // here as well so post-commit selection adoption is deterministic
            // and never depends on a structural-root fallback scene.
            scheduleScenePreparation()
            lastInsertionAnnouncement = "Inserted \(template?.displayName ?? kind.rawValue.capitalized)"
            announcementPoster.post(lastInsertionAnnouncement)
            recordInsertionDiagnostic(
                command, start: start, parentRevision: parentRevision,
                resultRevision: authoringDocument.revision, result: .success, failure: nil
            )
            if keepsToolArmed {
                armInsertion(kind)
            } else {
                // This is only scene-local tool state. The canonical mutation
                // and pending selection above remain intact.
                insertionSession.deactivate()
                selectedTool = .select
            }
        } catch let error as InsertionError {
            insertionSession.fail(error)
            insertionFailure = error
            recordInsertionDiagnostic(
                command, start: start, parentRevision: parentRevision,
                resultRevision: nil,
                result: error == .cancelled ? .cancelled : error == .staleDocument || error == .staleRevision || error == .staleGeneration ? .stale : .failure,
                failure: error
            )
        } catch let error as CommandExecutionError {
            let insertionError: InsertionError = error == .cancelled ? .cancelled : .staleRevision
            insertionSession.fail(insertionError)
            insertionFailure = insertionError
            recordInsertionDiagnostic(
                command, start: start, parentRevision: parentRevision,
                resultRevision: nil, result: error == .cancelled ? .cancelled : .failure,
                failure: insertionError
            )
        } catch {}
    }

    private func recordInsertionDiagnostic(
        _ command: AuthoringInsertionCommand,
        start: UInt64,
        parentRevision: UInt64,
        resultRevision: UInt64?,
        result: InsertionDiagnosticResult,
        failure: InsertionError?
    ) {
        let record = InsertionDiagnosticFactory.make(
            kind: command.kind,
            nodeID: command.nodeID,
            parentID: command.parentID,
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
            parentRevision: parentRevision,
            resultRevision: resultRevision,
            result: result,
            failure: failure
        )
        Task { await insertionDiagnostics.append(record) }
    }

    /// SF-0307-002/003: the named history list and the last jump failure.
    @Published private(set) var historyJumpFailure: String?
    var historyItems: [HistoryListItem] { documentSession.historyList() }
    /// SF-0307-006: Edit > Show History… (Command-Y) and the status-bar
    /// History button present the same list.
    @Published var isHistoryListPresented = false
    /// The clock for coalescing windows (SF-0306-005); tests pin it so the
    /// one-second window does not depend on how fast the machine renders.
    var coalescingNow: () -> Date = { Date() }

    /// Opens the history list after the usual edit boundary, so an unfinished
    /// Inspector draft commits (or keeps the list closed) first.
    func presentHistoryList() {
        guard prepareForWorkspaceAction(.context) else { return }
        // The list hangs on the status-bar History button, which Focus Mode
        // hides; leave Focus Mode so the command never opens nothing.
        if isFocusModeEnabled { toggleFocusMode() }
        isHistoryListPresented = true
    }

    /// Moves to the state after `id` (nil: the oldest reachable state) with the
    /// same edit boundaries as Undo. Nothing is deleted, so Redo comes back.
    @discardableResult
    func jumpToHistory(_ id: TransactionID?) -> Bool {
        let priorSelection = selectionForHistoryOperation
        cancelDragDrop()
        cancelTextEditing()
        cancelInsertion(resetTool: true)
        cancelTransform()
        cancelGuideEditing()
        let affectedPages = historyJumpPageIDs(to: id)
        do {
            try documentSession.jump(toStateAfter: id)
            historyJumpFailure = nil
        } catch {
            historyJumpFailure = error.localizedDescription
            announcementPoster.post(error.localizedDescription)
            return false
        }
        let currentName = documentSession.historyList().last(where: \.isCurrent)?.name
        announcementPoster.post("Moved to \(currentName.map { "after \($0)" } ?? "the oldest available state")")
        if followHistoryPage(affectedPages) { return true }
        restoreSurvivingSelection(priorSelection)
        repairSelectedGuide()
        refreshSelectionScene(boundary: .undo)
        return true
    }

    /// SF-0307-005: Undo, Redo or a history jump that changes another page
    /// shows that page, so the change is never invisible. Returns true when it
    /// switched pages (the page switch already repaired selection).
    private func followHistoryPage(_ affected: [PageID]) -> Bool {
        // While a component definition is open its page is shown instead of
        // `selectedPageID`; switching the website page underneath it would
        // only discard the selection, so the definition stays in front.
        // ADR-0165: a site chrome graph entry follows the current page when it
        // shows the shared content, else the first page using it.
        let followed = EditingGraphResolver.historyFollowPageIDs(affected, current: effectiveSelectedPageID,
                                                                 document: authoringDocument)
        guard editingComponentID == nil, !editingSiteChrome,
              let current = effectiveSelectedPageID, !followed.isEmpty, !followed.contains(current),
              let pageID = followed.first(where: { id in pages.contains { $0.id == id } }) else {
            return false
        }
        adoptSelectedPage(pageID)
        return true
    }

    /// The pages a jump to the state after `id` changes: every step it undoes
    /// or redoes, the last step taken first (not only the target row, whose
    /// change stays applied when jumping back to it).
    private func historyJumpPageIDs(to id: TransactionID?) -> [PageID] {
        let items = documentSession.historyList()
        let current = items.lastIndex(where: \.isApplied) ?? -1
        let target: Int
        if let id {
            guard let index = items.firstIndex(where: { $0.id == id }) else { return [] }
            target = index
        } else {
            target = -1
        }
        let changed: [HistoryListItem]
        if target < current {
            changed = Array(items[(target + 1)...current])
        } else if target > current {
            changed = Array(items[(current + 1)...target].reversed())
        } else {
            changed = []
        }
        var seen = Set<PageID>()
        return changed.flatMap(\.pageIDs).filter { seen.insert($0).inserted }
    }

    func undo() {
        let priorSelection = selectionForHistoryOperation
        cancelDragDrop()
        cancelTextEditing()
        cancelInsertion(resetTool: true)
        cancelTransform()
        cancelGuideEditing()
        let affectedPages = documentSession.nextUndoPageIDs
        let undone = (try? documentSession.undo()) != nil
        if undone, followHistoryPage(affectedPages) { return }
        restoreSurvivingSelection(priorSelection)
        pendingSelectionAfterInspectorEdit = selectionState.isEmpty ? priorSelection : selectionState
        repairSelectedGuide()
        refreshSelectionScene(boundary: .undo)
    }

    func redo() {
        let priorSelection = selectionForHistoryOperation
        cancelDragDrop()
        cancelTextEditing()
        cancelInsertion(resetTool: true)
        cancelTransform()
        cancelGuideEditing()
        let affectedPages = documentSession.nextRedoPageIDs
        let redone = (try? documentSession.redo()) != nil
        if redone, followHistoryPage(affectedPages) { return }
        restoreSurvivingSelection(priorSelection)
        pendingSelectionAfterInspectorEdit = selectionState.isEmpty ? priorSelection : selectionState
        repairSelectedGuide()
        refreshSelectionScene(boundary: .redo)
    }

    /// Undo and redo publish a new document revision synchronously, before the
    /// matching immutable renderer scene can adopt. A sole surviving selection
    /// follows its canonical parent after an explicit move/history operation,
    /// without leaving an active isolation root. Removal, hidden/locked nodes,
    /// page replacement and incompatible multiple scopes still repair normally.
    private func restoreSurvivingSelection(_ prior: SelectionState) {
        guard !prior.isEmpty,
              let activePageID = effectiveSelectedPageID,
              // ADR-0165: shared site Header/Footer objects survive like page objects.
              let page = authoringDocument.pages.first(where: { $0.id == activePageID })
                  .map({ SiteChromeProjection.composed($0, in: authoringDocument) }) else {
            return
        }
        let structuralRootIDs = Set(page.rootNodeIDs.filter { rootID in
            page.nodes.first(where: { $0.id == rootID })?.insertionGeometry == nil
        })
        var normalizedPriorContainer = prior.activeContainerID.flatMap {
            structuralRootIDs.contains($0) ? nil : $0
        }
        if prior.orderedIDs.count == 1, let id = prior.primaryID,
           let node = page.nodes.first(where: { $0.id == id }) {
            var staysInIsolation = true
            if let root = isolationRootID {
                staysInIsolation = false
                let byID = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
                var parent = node.parent, visited = Set<NodeID>()
                while case .node(let parentID) = parent, visited.insert(parentID).inserted {
                    if parentID == root { staysInIsolation = true; break }
                    guard let ancestor = byID[parentID] else { break }
                    parent = ancestor.parent
                }
            }
            if staysInIsolation {
                let parent: NodeID? = if case .node(let id) = node.parent { id } else { nil }
                normalizedPriorContainer = parent.flatMap { structuralRootIDs.contains($0) ? nil : $0 }
            }
        }
        let retained = prior.orderedIDs.filter { id in
            guard let node = page.nodes.first(where: { $0.id == id }) else { return false }
            let canonicalParentID: NodeID? = if case .node(let value) = node.parent { value } else { nil }
            let parentID = canonicalParentID.flatMap {
                structuralRootIDs.contains($0) ? nil : $0
            }
            return parentID == normalizedPriorContainer
                && !node.selectionBooleanProperty("hidden")
                && !node.selectionBooleanProperty("locked")
        }
        guard retained == prior.orderedIDs else { return }
        selectionState.setContainer(normalizedPriorContainer)
        selectionState.setSelection(
            retained,
            primary: prior.primaryID,
            anchor: prior.anchorID,
            provenance: prior.provenance,
            repair: .none
        )
    }

    /// A rapid Undo followed by Redo can arrive before the renderer scene for
    /// Undo adopts. During that bounded transition `selectionState` may be
    /// empty even though the prior canonical selection is still eligible for
    /// restoration. Reuse the guarded pending snapshot instead of replacing
    /// it with an empty transient state.
    private var selectionForHistoryOperation: SelectionState {
        if !selectionState.isEmpty { return selectionState }
        if let pendingSelectionAfterInspectorEdit, !pendingSelectionAfterInspectorEdit.isEmpty {
            return pendingSelectionAfterInspectorEdit
        }
        return selectionState
    }

    private func repairSelectedGuide() {
        if let selectedGuideID, !activeGuides.contains(where: { $0.id == selectedGuideID }) {
            self.selectedGuideID = nil
            lastGuideAnnouncement = "Authored guide selection cleared because the guide is unavailable"
            announcementPoster.post(lastGuideAnnouncement)
        }
    }

    private func updateViewportContentBounds(width: Double) throws {
        // The prior selection plan is expressed in the prior immutable
        // viewport snapshot. Do not reinterpret it with the newly selected
        // artboard while asynchronous renderer preparation is in flight: that
        // would draw a stale Desktop outline over the Mobile pasteboard.
        // Canonical selection identity stays intact and is rebuilt only when
        // the matching renderer plan adopts.
        var next = viewportState
        let bounds = WorldRect(
            origin: WorldPoint(x: 0, y: 0),
            size: WorldSize(width: width, height: CanonicalPageFlow.contentHeight(activeDisplayedPage,
                breakpoint: ResponsiveBreakpoint.resolving(width: width), width: width))
        )
        try next.setContentBounds(bounds)
        // A preset is presentation state. Fit with a pasteboard gutter so the
        // real artboard boundary remains visible; authored coordinates and
        // selection identity stay unchanged.
        try next.fit(.fitDocument)
        cancelInsertion(resetTool: true)
        cancelTransform()
        cancelCanvasSelectionMarquee()
        cancelGuideEditing()
        selectionOverlayPlan = nil
        viewportState = next
        cancelDragDrop()
        scheduleScenePreparation()
    }

    private func synchronizeViewportDocumentBoundary(_ document: CanonicalDocument) {
        refreshImageThumbnails(for: document)
        if case .committing = dragDropSession.phase {
            // The synchronous drag transaction owns this exact revision transition.
        } else if let identity = dragDropSession.identity,
                  identity.documentID != document.id || identity.revision != document.revision {
            cancelDragDrop()
        }
        if case .committing = textEditingSession.phase {
            // The synchronous text transaction owns this exact revision transition.
        } else if let identity = textEditingSession.draft?.activation.identity,
                  identity.documentID != document.id || identity.revision != document.revision {
            cancelTextEditing()
        }
        if case .committing = insertionSession.phase {
            // The synchronous transaction owns this revision transition.
        } else if let identity = insertionSession.identity,
                  identity.documentID != document.id || identity.revision != document.revision {
            cancelInsertion(resetTool: true)
        }
        if case .committing = transformSession.phase {
            // The synchronous transform transaction owns this exact revision transition.
        } else if let identity = transformSession.currentIdentity,
                  identity.documentID != document.id || identity.revision != document.revision {
            cancelTransform()
        }
        if case .committing = guideEditingSession.phase {
            // The synchronous guide transaction owns this exact revision transition.
        } else if let identity = guideEditingSession.currentIdentity,
                  identity.documentID != document.id || identity.revision != document.revision {
            cancelGuideEditing()
        }
        repairSelectedGuide()
        guard document.id != viewportDocumentID else {
            let bounds = WorldRect(origin: .init(x: 0, y: 0), size: .init(width: viewportLayoutWidth,
                height: CanonicalPageFlow.contentHeight(activeDisplayedPage, breakpoint: viewportPreset.responsiveBreakpoint,
                    width: viewportLayoutWidth)))
            if bounds != viewportState.contentBounds { try? viewportState.setContentBounds(bounds) }
            scheduleScenePreparation()
            return
        }
        cancelViewportPreparation()
        if isPreviewPresented { closePreview() }
        viewportDocumentID = document.id
        editingSiteChrome = false
        siteChromeReturnPageID = nil
        refreshSiteChromeHint(for: document)
        viewportState = try! CanvasViewportState(
            viewportSize: viewportState.viewportSize,
            contentBounds: WorldRect(
                origin: WorldPoint(x: 0, y: 0),
                size: WorldSize(width: viewportLayoutWidth, height: CanonicalPageFlow.contentHeight(activeDisplayedPage,
                    breakpoint: viewportPreset.responsiveBreakpoint, width: viewportLayoutWidth))
            ),
            pixelRatio: viewportState.pixelRatio
        )
        shouldInitialFitViewport = true
        preparedViewportScene = nil
        canvasRenderPlan = nil
        canvasRenderPlanLocaleID = nil
        canvasLanguageLocaleID = nil
        canvasRenderPlanMirrors = false
        defaultMirrorTurnedOffInWindow = false
        canvasLanguageStatusCache = nil
        previousRenderScene = nil
        selectionState = SelectionState()
        selectionScene = nil
        selectionOverlayPlan = nil
        selectionMarqueeDraft = nil
        selectionMarqueePresentation = nil
        insertionSession.deactivate()
        insertionFailure = nil
        transformSession.deactivate()
        transformFailure = nil
        snapResolution = nil
        guideEditingSession.deactivate()
        guideFailure = nil
        textEditingSession = InlineTextEditingSession()
        retainedTextEditingFrame = nil
        textEditingFailure = nil
        selectedGuideID = nil
        pendingSelectionAfterInsertion = nil
        pendingSelectionAfterClipboard = nil
        pendingSelectionAfterInspectorEdit = nil
        pendingAssetUsageReveal = nil
        pendingSelectionLifecycleBoundary = nil
        editingComponentID = nil
        componentReturnContext = nil
        componentAnnouncement = ""
        canvasRendererFailure = nil
        viewportFailure = nil
        lastViewportAnnouncement = "Canvas viewport reset for the opened document"
        announcementPoster.post(lastViewportAnnouncement)
        scheduleScenePreparation()
    }

    /// U2-E4 (SF-1601-007, SF-0802-007): canvas image bytes for one package
    /// generation and asset list. Each lookup decodes the resource index and
    /// SHA-256-verifies the whole blob, so a pan, zoom or unrelated edit must
    /// not repeat it on the main actor. The key is exact: an unchanged package
    /// generation (`DocumentLifecycleController.projectGeneration`) and asset
    /// list resolve to the same bytes, and the same absences.
    private var canvasImageResourceCache: (documentID: DocumentID, projectGeneration: UInt64,
        assets: [ImageAsset], images: [AssetID: Data])?

    private func canvasImageResourceData() -> [AssetID: Data] {
        let document = authoringDocument
        let generation = lifecycle.projectGeneration
        if let cache = canvasImageResourceCache, cache.documentID == document.id,
           cache.projectGeneration == generation, cache.assets == document.imageAssets {
            return cache.images
        }
        let images: [AssetID: Data] = Dictionary(uniqueKeysWithValues: document.imageAssets.compactMap { asset -> (AssetID, Data)? in
            guard let data = try? lifecycle.projectResourceData(for: asset.resourceID) else { return nil }
            return (asset.id, data)
        })
        canvasImageResourceCache = (document.id, generation, document.imageAssets, images)
        return images
    }

    private func scheduleScenePreparation() {
        if let context = responsiveLayoutReviewStatusContext, context != responsiveInspectorEditContext {
            responsiveLayoutReviewStatus = ""; responsiveLayoutReviewStatusContext = nil
        }
        if isResponsiveComparisonPresented { scheduleResponsiveComparison() }
        scheduleComponentDependencyPreparation()
        preparationTask?.cancel()
        let imageResources = canvasImageResourceData()
        if let preview = designStylePreview, preview.context != responsiveInspectorEditContext { designStylePreview = nil }
        let request = WorkspaceScenePreparationRequest(
            // OD-038 (ADR-0085/0087): the worker shows it in `displayedLocaleID`, off the main actor.
            document: designStylePreview?.document ?? authoringDocument,
            activePageID: effectiveSelectedPageID,
            activeContainerID: selectionState.activeContainerID,
            isolationRootID: isolationRootID,
            forcedStyleState: forcedStyleState,
            viewport: viewportState,
            surfaceID: renderSurfaceID,
            breakpoint: viewportPreset.responsiveBreakpoint,
            viewportWidth: viewportLayoutWidth,
            imageResourceData: imageResources,
            mirrorsLayoutRightToLeft: canvasMirrorsRightToLeft,
            displayedLocaleID: canvasShownLocaleID
        )
        let expectedIdentity = CanvasRenderRequestIdentity(
            documentID: request.document.id,
            revision: request.document.revision,
            sceneID: request.viewport.sceneID,
            sceneGeneration: request.document.revision,
            viewportGeneration: request.viewport.generation,
            scale: request.viewport.pixelRatio
        )
        let previous = previousRenderScene
        let selectionBoundary = pendingSelectionLifecycleBoundary ?? .rendererGeneration
        let requestLocaleID = canvasShownLocaleID
        let requestMirrors = request.mirrorsLayoutRightToLeft
        let start = DispatchTime.now().uptimeNanoseconds
        let signpostID = OSSignpostID(log: CanvasRendererSignposts.log)
        os_signpost(
            .begin,
            log: CanvasRendererSignposts.log,
            name: "CanvasRenderPrepare",
            signpostID: signpostID,
            "generation=%{public}llu",
            expectedIdentity.viewportGeneration
        )
        // The task remains main-actor owned only for state adoption. Snapshot
        // projection, viewport preparation, and renderer planning each execute
        // on their dedicated actors at user-initiated priority.
        preparationTask = Task(priority: .userInitiated) { @MainActor [weak self] in
            defer {
                os_signpost(
                    .end,
                    log: CanvasRendererSignposts.log,
                    name: "CanvasRenderPrepare",
                    signpostID: signpostID
                )
            }
            guard let self else { return }
            do {
                let prepared = try await scenePreparationWorker.prepare(request)
                async let viewportPreparation = viewportPreparer.prepare(
                    prepared.viewportRequest,
                    cancellation: CanvasViewportCancellation(isCancelled: { Task.isCancelled })
                )

                do {
                    let plan = try await renderWorker.prepare(
                        scene: prepared.renderScene,
                        overlays: prepared.overlays,
                        viewport: request.viewport,
                        previous: previous
                    )
                    let currentIdentity = CanvasRenderRequestIdentity(
                        documentID: authoringDocument.id,
                        revision: authoringDocument.revision,
                        sceneID: viewportState.sceneID,
                        sceneGeneration: authoringDocument.revision,
                        viewportGeneration: viewportState.generation,
                        scale: viewportState.pixelRatio
                    )
                    // A plan of the language shown before is stale.
                    guard canvasShownLocaleID == requestLocaleID, canvasMirrorsRightToLeft == requestMirrors else {
                        throw CanvasRendererError.staleResult
                    }
                    try CanvasRenderAdoptionGate().validate(plan, expected: currentIdentity)
                    previousRenderScene = prepared.renderScene
                    canvasRenderPlan = plan
                    canvasRenderPlanLocaleID = requestLocaleID
                    canvasRenderPlanMirrors = requestMirrors
                    canvasRendererFailure = nil
                    validatePendingBuildFindingReveal()
                    adoptSelectionScene(
                        prepared.selectionScene,
                        from: plan,
                        boundary: selectionBoundary
                    )
                    pendingSelectionLifecycleBoundary = nil
                    completeBuildFindingReveal(from: plan)
                    completeResponsiveLayoutReview(from: plan)
                    adoptFormattingStatus(from: plan)
                    adoptPageChromeCopyStatus(from: plan)
                    await canvasRenderDiagnostics.append(CanvasRenderDiagnosticFactory.make(
                        operation: "prepare",
                        plan: plan,
                        identity: expectedIdentity,
                        surfaceID: renderSurfaceID,
                        durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
                        result: .success
                    ))
                } catch CanvasRendererError.cancelled {
                    await canvasRenderDiagnostics.append(CanvasRenderDiagnosticFactory.make(
                        operation: "prepare", plan: nil, identity: expectedIdentity, surfaceID: renderSurfaceID,
                        durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
                        result: .cancelled, failureCategory: "cancelled"
                    ))
                } catch CanvasRendererError.staleResult {
                    await canvasRenderDiagnostics.append(CanvasRenderDiagnosticFactory.make(
                        operation: "adopt", plan: nil, identity: expectedIdentity, surfaceID: renderSurfaceID,
                        durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
                        result: .stale, failureCategory: "stale-result"
                    ))
                } catch let error as CanvasRendererError {
                    canvasRendererFailure = error
                    failBuildFindingReveal(for: request)
                    await canvasRenderDiagnostics.append(CanvasRenderDiagnosticFactory.make(
                        operation: "prepare", plan: nil, identity: expectedIdentity, surfaceID: renderSurfaceID,
                        durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
                        result: .failure, failureCategory: String(describing: error)
                    ))
                } catch {}

                do {
                    let viewportResult = try await viewportPreparation
                    try CanvasViewportAdoptionGate().validate(
                        viewportResult,
                        expected: currentViewportOperationIdentity
                    )
                    preparedViewportScene = viewportResult
                    viewportFailure = nil
                } catch CanvasViewportError.cancelled {
                    // Cancellation and stale completion are state neutral.
                } catch CanvasViewportError.staleResult {
                    // A newer generation owns adoption.
                } catch let error as CanvasViewportError {
                    viewportFailure = error
                } catch {}
            } catch WorkspaceScenePreparationError.cancelled {
                await canvasRenderDiagnostics.append(CanvasRenderDiagnosticFactory.make(
                    operation: "prepare", plan: nil, identity: expectedIdentity, surfaceID: renderSurfaceID,
                    durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
                    result: .cancelled, failureCategory: "cancelled"
                ))
            } catch {
                if !Task.isCancelled { failBuildFindingReveal(for: request) }
            }
        }
    }

    private func adoptSelectionScene(
        _ preparedScene: SelectionSceneSnapshot?,
        from plan: CanvasRenderPlan,
        boundary: SelectionLifecycleBoundary
    ) {
        guard var scene = preparedScene, scene.identity == plan.identity else { return }
        if let pending = pendingSelectionAfterInsertion,
           let target = scene.targets.first(where: { $0.id == pending }) {
            scene = SelectionSceneSnapshot(
                identity: scene.identity,
                activePageID: scene.activePageID,
                activeContainerID: target.parentID,
                targets: scene.targets
            )
        } else if let pending = pendingSelectionAfterClipboard,
                  let target = scene.targets.first(where: { $0.id == pending.first }) {
            scene = SelectionSceneSnapshot(
                identity: scene.identity,
                activePageID: scene.activePageID,
                activeContainerID: target.parentID,
                targets: scene.targets
            )
        }
        let prior = selectionState
        do {
            let repair = try selectionRegistry.adopt(scene, boundary: boundary, state: &selectionState)
            if let marquee = selectionMarqueeDraft, marquee.identity != scene.identity {
                cancelCanvasSelectionMarquee()
            }
            selectionScene = scene
            selectionFailure = nil
            rebuildSelectionOverlay()
            if let pending = pendingSelectionAfterInsertion,
               scene.orderedSelectableTargets.contains(where: { $0.id == pending }) {
                _ = try selectionRegistry.apply(
                    SelectionCommand(
                        .replace,
                        targetID: pending,
                        expectedIdentity: scene.identity,
                        provenance: .lifecycleRepair
                    ),
                    to: &selectionState,
                    scene: scene
                )
                pendingSelectionAfterInsertion = nil
                rebuildSelectionOverlay()
                announceSelection()
            }
            if let pending = pendingSelectionAfterClipboard {
                let available = pending.filter { id in
                    scene.orderedSelectableTargets.contains(where: { $0.id == id })
                }
                if !available.isEmpty {
                    selectionState.setSelection(
                        available, primary: available.last, anchor: available.first,
                        provenance: .lifecycleRepair
                    )
                    pendingSelectionAfterClipboard = nil
                    rebuildSelectionOverlay()
                    announceSelection()
                }
            }
            if let pending = pendingSelectionAfterInspectorEdit {
                defer { pendingSelectionAfterInspectorEdit = nil }
                let currentIDs = selectionState.orderedIDs
                if currentIDs.isEmpty || currentIDs == pending.orderedIDs {
                    let targets = Dictionary(uniqueKeysWithValues: scene.targets.map { ($0.id, $0) })
                    let retained = pending.orderedIDs.filter { id in
                        guard let target = targets[id], target.pageID == scene.activePageID,
                              target.parentID == pending.activeContainerID,
                              target.isAvailable, !target.isLocked else { return false }
                        return target.isVisible || pending.provenance == .layersNavigator
                    }
                    if retained == pending.orderedIDs {
                        selectionState.setContainer(pending.activeContainerID)
                        selectionState.setSelection(
                            retained,
                            primary: pending.primaryID,
                            anchor: pending.anchorID,
                            provenance: pending.provenance,
                            repair: .none
                        )
                        rebuildSelectionOverlay()
                    }
                }
            }
            if let pending = pendingAssetUsageReveal, pending.documentID == authoringDocument.id,
               scene.activePageID == pending.pageID, scene.targets.contains(where: { $0.id == pending.nodeID }) {
                pendingAssetUsageReveal = nil
                let identity = scene.identity
                // Wait for actual adopted targets, not one guessed event turn
                // after selectPage. Existing Layers selection owns parent scope,
                // hidden-node inspection and overlay suppression.
                DispatchQueue.main.async { [weak self] in
                    guard let self, authoringDocument.id == pending.documentID,
                          effectiveSelectedPageID == pending.pageID, selectionScene?.identity == identity,
                          selectionState.isEmpty || selectionState.orderedIDs == [pending.nodeID] else { return }
                    selectLayer(pending.nodeID)
                }
            }
            if selectionState != prior || repair != .none {
                // Renderer adoption advances scene/generation identity even
                // when the user's selected objects have not changed. Design
                // feedback belongs to the semantic selection, not to that
                // transient renderer identity; otherwise a successful style
                // transaction immediately overwrites its own announcement.
                if !hasSameSelectionPresentation(prior, selectionState) {
                    resetDesignInspectorContextForSelectionChange()
                }
                announceSelection()
            }
        } catch let error as SelectionCommandError {
            selectionState = prior
            selectionFailure = error
        } catch {
            selectionState = prior
        }
    }

    private func hasSameSelectionPresentation(
        _ lhs: SelectionState,
        _ rhs: SelectionState
    ) -> Bool {
        lhs.orderedIDs == rhs.orderedIDs
            && lhs.primaryID == rhs.primaryID
            && lhs.anchorID == rhs.anchorID
            && lhs.activePageID == rhs.activePageID
            && lhs.activeContainerID == rhs.activeContainerID
    }

    private func refreshSelectionScene(boundary: SelectionLifecycleBoundary) {
        pendingSelectionLifecycleBoundary = boundary
        let activePageID = effectiveSelectedPageID
        if selectionState.activePageID != nil,
           selectionState.activePageID != activePageID {
            selectionState.setSelection(
                [], primary: nil, anchor: nil,
                provenance: .lifecycleRepair,
                repair: .pageChanged
            )
            selectionState.setContainer(nil)
        } else if let activePageID,
                  let page = authoringDocument.pages.first(where: { $0.id == activePageID })
                      .map({ SiteChromeProjection.composed($0, in: authoringDocument) }) {
            // Keep the synchronous lifecycle repair proportional to the
            // current selection, not to the whole document. The complete
            // target catalog and renderer projection are rebuilt off-main.
            // The implicit structural root is deliberately projected as the
            // page-level (nil) selection container by scene preparation. Use
            // that same projection here so undo/redo cannot misclassify a
            // surviving page-level node as removed before async adoption.
            let structuralRootIDs = Set(page.rootNodeIDs.filter { rootID in
                page.nodes.first(where: { $0.id == rootID })?.insertionGeometry == nil
            })
            let retained = selectionState.orderedIDs.filter { id in
                guard let node = page.nodes.first(where: { $0.id == id }) else { return false }
                let canonicalParentID: NodeID? = if case .node(let value) = node.parent { value } else { nil }
                let parentID = canonicalParentID.flatMap {
                    structuralRootIDs.contains($0) ? nil : $0
                }
                return parentID == selectionState.activeContainerID
                    && !node.selectionBooleanProperty("hidden")
                    && !node.selectionBooleanProperty("locked")
            }
            let primary = selectionState.primaryID.flatMap { retained.contains($0) ? $0 : nil } ?? retained.last
            let anchor = selectionState.anchorID.flatMap { retained.contains($0) ? $0 : nil } ?? retained.first
            selectionState.setSelection(
                retained,
                primary: primary,
                anchor: anchor,
                provenance: retained == selectionState.orderedIDs ? selectionState.provenance : .lifecycleRepair,
                repair: retained == selectionState.orderedIDs ? .none : .removed
            )
        }
        selectionScene = nil
        selectionOverlayPlan = nil
        selectionMarqueeDraft = nil
        selectionMarqueePresentation = nil
        scheduleScenePreparation()
    }

    private func rebuildSelectionOverlay() {
        guard let scene = selectionScene, let plan = canvasRenderPlan else {
            selectionOverlayPlan = nil
            return
        }
        do {
            selectionOverlayPlan = try selectionOverlayPlanner.plan(
                selection: selectionState,
                scene: scene,
                renderPlan: plan,
                previous: selectionOverlayPlan
            )
        } catch let error as SelectionCommandError {
            selectionFailure = error
        } catch {}
    }

    private func announceSelection() {
        if let context = responsiveLayoutReviewStatusContext, context != responsiveInspectorEditContext {
            responsiveLayoutReviewStatus = ""; responsiveLayoutReviewStatusContext = nil
        }
        if isResponsiveComparisonPresented { scheduleResponsiveComparison() }
        lastSelectionAnnouncement = selectionState.isEmpty
            ? "Selection cleared"
            : selectionState.count == 1
                ? "Selected \(selectionSummary)"
                : "Selected \(selectionState.count) objects"
        announcementPoster.post(lastSelectionAnnouncement)
    }

    private func recordSelectionDiagnostic(
        _ operation: SelectionCommandName,
        start: UInt64,
        result: SelectionDiagnosticResult,
        repair: SelectionRepairCategory?,
        failure: String?
    ) {
        let record = SelectionDiagnosticFactory.make(
            operation: operation,
            state: selectionState,
            durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
            result: result,
            repair: repair,
            failure: failure
        )
        Task { await selectionDiagnostics.append(record) }
    }

    private func announceViewport(_ operation: CanvasViewportCommandName) {
        switch operation {
        case .zoomIn, .zoomOut, .actualSize, .fitDocument, .fitWidth:
            lastViewportAnnouncement = String(format: "Canvas zoom %d percent", zoomPercent)
        case .panLeft, .panRight, .panUp, .panDown:
            lastViewportAnnouncement = "Canvas panned " + operation.rawValue
        }
        announcementPoster.post(lastViewportAnnouncement)
    }

    private func recordViewportDiagnostic(
        _ operation: CanvasViewportCommandName,
        start: UInt64,
        result: CanvasViewportDiagnosticResult,
        failure: String?
    ) {
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        let sceneIdentifier = DiagnosticStableIdentifier.sanitize(
            viewportState.sceneID.description,
            domain: .viewport,
            kind: "scene"
        )
        let record = CanvasViewportDiagnosticRecord(
            requirementID: "SF-0401-008",
            operation: operation,
            sceneIdentifier: sceneIdentifier,
            generation: viewportState.generation,
            durationMilliseconds: Double(elapsed) / 1_000_000,
            result: result,
            failureCategory: failure.map {
                DiagnosticErrorCategory.closedCategory(forUntrustedValue: $0).rawValue
            }
        )
        Task { await viewportDiagnostics.append(record) }
    }

}
