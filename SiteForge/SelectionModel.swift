import Foundation
import Dispatch

enum IsolationCommandProvenance: String, Sendable {
    case pointer, keyboard, menu, contextualMenu, accessibility, lifecycleRepair
}

struct IsolationCommandContext: Equatable, Sendable {
    let documentID: DocumentID
    let pageID: PageID
    let revision: UInt64
    let sceneID: CanvasViewportSceneID
    let rendererGeneration: UInt64
    let selectionIDs: [NodeID]
    let availableNodeIDs: Set<NodeID>
}

enum IsolationCommandError: Error, Equatable, LocalizedError, Sendable {
    case cancelled, noSelection, incompatible, unavailable
    case staleDocument, stalePage, staleRevision, staleScene, staleRenderer, staleSelection

    var errorDescription: String? {
        switch self {
        case .cancelled: "Isolation cancelled; the document is unchanged."
        case .noSelection: "Select a container to isolate."
        case .incompatible: "Only an authored Frame, Section, Stack, Grid, or Form can be isolated."
        case .unavailable: "The selected container is unavailable. Reveal it and try again."
        case .staleDocument, .stalePage, .staleRevision, .staleScene, .staleRenderer, .staleSelection:
            "The canvas changed. Review the current selection and try again."
        }
    }
}

/// The only write boundary for SF-0409 isolation. The marker is moved or
/// removed in one batch so history always has an exact inverse.
struct IsolationCommandRegistry {
    func prepare(
        rootID: NodeID?, document: CanonicalDocument,
        expected: IsolationCommandContext, live: IsolationCommandContext,
        cancelled: Bool = false, requiresSelection: Bool = true
    ) throws -> DocumentCommand {
        guard !cancelled else { throw IsolationCommandError.cancelled }
        guard expected.documentID == live.documentID, document.id == live.documentID else { throw IsolationCommandError.staleDocument }
        guard expected.pageID == live.pageID else { throw IsolationCommandError.stalePage }
        guard expected.revision == live.revision, document.revision == live.revision else { throw IsolationCommandError.staleRevision }
        guard expected.sceneID == live.sceneID else { throw IsolationCommandError.staleScene }
        guard expected.rendererGeneration == live.rendererGeneration else { throw IsolationCommandError.staleRenderer }
        guard expected.selectionIDs == live.selectionIDs else { throw IsolationCommandError.staleSelection }

        var commands: [DocumentCommand] = []
        if let existing = CanonicalIsolationRoot.resolved(in: document) {
            commands.append(.removeProperty(.init(pageID: existing.pageID, nodeID: existing.nodeID,
                                                  propertyID: existing.property.id)))
        }
        if let rootID {
            if requiresSelection {
                guard expected.selectionIDs.contains(rootID) else { throw IsolationCommandError.staleSelection }
                guard expected.availableNodeIDs.contains(rootID) else { throw IsolationCommandError.unavailable }
            }
            guard let page = document.pages.first(where: { $0.id == expected.pageID }),
                  let node = page.nodes.first(where: { $0.id == rootID }),
                  CanonicalIsolationRoot.supportedKinds.contains(node.kind),
                  node.insertionGeometry != nil else { throw IsolationCommandError.incompatible }
            if CanonicalIsolationRoot.resolved(in: document)?.nodeID != rootID {
                let id = PropertyID(DocumentPage.deterministicUUID(
                    namespace: rootID.rawValue, label: CanonicalIsolationRoot.key
                ))
                commands.append(.setProperty(.init(pageID: page.id, nodeID: rootID,
                    property: .init(id: id, key: .init(rawValue: CanonicalIsolationRoot.key),
                                    value: .boolean(true), origin: .authored))))
            }
        }
        return .batch(commands)
    }
}

struct IsolationDiagnosticRecord: Codable, Equatable, Sendable {
    let requirementID: String
    let operation: String
    let sanitizedNodeID: String?
    let durationMilliseconds: Double
    let result: String
    let failureCategory: String?
}

actor IsolationDiagnostics {
    private var buffer = BoundedDiagnosticBuffer<IsolationDiagnosticRecord>(
        capacity: DiagnosticRetentionPolicy.defaultCapacity
    )
    func append(_ record: IsolationDiagnosticRecord) { buffer.append(record) }
    func snapshot() -> [IsolationDiagnosticRecord] { buffer.snapshot() }
}

enum IsolationDiagnosticFactory {
    static func make(operation: String, nodeID: NodeID?, started: UInt64,
                     result: String, error: IsolationCommandError? = nil) -> IsolationDiagnosticRecord {
        .init(requirementID: "SF-0409-008", operation: String(operation.prefix(32)),
              sanitizedNodeID: nodeID.map {
                  DiagnosticStableIdentifier.sanitize($0.description, domain: .selection, kind: "node")
              },
              durationMilliseconds: Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000,
              result: result,
              failureCategory: error.map {
                  switch $0 {
                  case .cancelled: "cancelled"
                  case .incompatible: "incompatible"
                  case .unavailable: "unavailable"
                  case .noSelection: "no-selection"
                  default: "stale-identity"
                  }
              })
    }
}

enum SelectionProvenance: String, Sendable {
    case pointer
    case keyboard
    case menu
    case contextualMenu
    case layersNavigator
    case accessibility
    case lifecycleRepair
}

enum SelectionPointerModifier: Equatable, Sendable {
    case replace
    case add
    case toggle
}

enum SelectionMarqueeRule: String, Equatable, Sendable {
    case contains
    case intersects
}

struct SelectionMarqueeDraft: Equatable, Sendable {
    let identity: CanvasRenderRequestIdentity
    let start: WorldPoint
    var current: WorldPoint
    let modifier: SelectionPointerModifier

    var rule: SelectionMarqueeRule { current.x >= start.x ? .contains : .intersects }
    var frame: WorldRect {
        WorldRect(
            origin: .init(x: min(start.x, current.x), y: min(start.y, current.y)),
            size: .init(width: abs(current.x - start.x), height: abs(current.y - start.y))
        )
    }
}

struct SelectionMarqueePresentation: Equatable, Sendable {
    let frame: WorldRect
    let rule: SelectionMarqueeRule
    let candidateCount: Int
}

struct SelectionMarqueeCommand: Equatable, Sendable {
    let identity: CanvasRenderRequestIdentity
    let frame: WorldRect
    let rule: SelectionMarqueeRule
    let modifier: SelectionPointerModifier
    let cancelled: Bool
}

enum SelectionMarqueeResolver {
    static func targetIDs(for command: SelectionMarqueeCommand,
                          in scene: SelectionSceneSnapshot) throws -> [NodeID] {
        guard !command.cancelled else { throw SelectionCommandError.cancelled }
        guard command.identity == scene.identity else { throw SelectionCommandError.staleScene }
        guard command.frame.origin.x.isFinite, command.frame.origin.y.isFinite,
              command.frame.size.width.isFinite, command.frame.size.height.isFinite,
              command.frame.size.width >= 0, command.frame.size.height >= 0 else {
            throw SelectionCommandError.invalidMarquee
        }
        return scene.orderedSelectableTargets.compactMap { target in
            let visible = clipped(target.frame, to: target.clipRect)
            guard let visible else { return nil }
            let matches = switch command.rule {
            case .contains: contains(command.frame, visible)
            case .intersects: intersects(command.frame, visible)
            }
            return matches ? target.id : nil
        }
    }

    private static func clipped(_ frame: WorldRect, to clip: WorldRect?) -> WorldRect? {
        guard let clip else { return frame }
        let minX = max(frame.minX, clip.minX), minY = max(frame.minY, clip.minY)
        let maxX = min(frame.maxX, clip.maxX), maxY = min(frame.maxY, clip.maxY)
        guard maxX > minX, maxY > minY else { return nil }
        return .init(origin: .init(x: minX, y: minY),
                     size: .init(width: maxX - minX, height: maxY - minY))
    }

    private static func contains(_ outer: WorldRect, _ inner: WorldRect) -> Bool {
        inner.minX >= outer.minX && inner.maxX <= outer.maxX
            && inner.minY >= outer.minY && inner.maxY <= outer.maxY
    }

    private static func intersects(_ lhs: WorldRect, _ rhs: WorldRect) -> Bool {
        lhs.maxX > rhs.minX && lhs.minX < rhs.maxX
            && lhs.maxY > rhs.minY && lhs.minY < rhs.maxY
    }
}

extension DocumentNode {
    func selectionBooleanProperty(_ key: String) -> Bool {
        properties.first(where: { $0.key.rawValue == key }).flatMap { property in
            if case .boolean(let value) = property.value { return value }
            return nil
        } ?? false
    }
}

enum SelectionRepairCategory: String, Sendable {
    case none
    case documentChanged
    case pageChanged
    case removed
    case hidden
    case locked
    case clipped
    case unavailable
    case scopeChanged
    case sceneReplaced
}

enum SelectionLifecycleBoundary: String, Sendable {
    case documentAdoption
    case save
    case reopen
    case autosave
    case recovery
    case undo
    case redo
    case pageSwitch
    case rendererGeneration
    case sceneReplacement
}

struct SelectionTargetSnapshot: Equatable, Sendable {
    let id: NodeID
    let pageID: PageID
    let parentID: NodeID?
    let name: String
    let kind: NodeKind
    let parentName: String?
    let frame: WorldRect
    let clipRect: WorldRect?
    let paintOrder: Int
    let isVisible: Bool
    let isLocked: Bool
    let isAvailable: Bool
    /// True only when the immutable renderer snapshot contains this node.
    /// Structural ownership nodes may remain directly selectable from Layers,
    /// but they must never masquerade as visible canvas objects during hit
    /// testing, keyboard cycling, accessibility traversal, or overlay drawing.
    let participatesInCanvasTraversal: Bool
    let isStructuralRoot: Bool

    var layerVisibilityDescription: String? {
        if !isVisible { return "Hidden at current breakpoint" }
        return isStructuralRoot ? "Page structure" : nil
    }

    init(
        id: NodeID,
        pageID: PageID,
        parentID: NodeID?,
        name: String,
        kind: NodeKind = .frame,
        parentName: String? = nil,
        frame: WorldRect,
        clipRect: WorldRect?,
        paintOrder: Int,
        isVisible: Bool,
        isLocked: Bool,
        isAvailable: Bool,
        participatesInCanvasTraversal: Bool = true,
        isStructuralRoot: Bool = false
    ) {
        self.id = id
        self.pageID = pageID
        self.parentID = parentID
        self.name = name
        self.kind = kind
        self.parentName = parentName
        self.frame = frame
        self.clipRect = clipRect
        self.paintOrder = paintOrder
        self.isVisible = isVisible
        self.isLocked = isLocked
        self.isAvailable = isAvailable
        self.participatesInCanvasTraversal = participatesInCanvasTraversal
        self.isStructuralRoot = isStructuralRoot
    }

    var isFullyClipped: Bool {
        guard let clipRect else { return false }
        return frame.maxX <= clipRect.minX || frame.minX >= clipRect.maxX
            || frame.maxY <= clipRect.minY || frame.minY >= clipRect.maxY
    }

    var isSelectable: Bool { isAvailable && isVisible && !isFullyClipped }
}

struct SelectionSceneSnapshot: Equatable, Sendable {
    let identity: CanvasRenderRequestIdentity
    let activePageID: PageID
    let activeContainerID: NodeID?
    let targets: [SelectionTargetSnapshot]

    var orderedSelectableTargets: [SelectionTargetSnapshot] {
        targets.filter { target in
            target.pageID == activePageID
                && target.parentID == activeContainerID
                && target.isSelectable
                && target.participatesInCanvasTraversal
        }.sorted {
            $0.paintOrder == $1.paintOrder
                ? $0.id.description < $1.id.description
                : $0.paintOrder < $1.paintOrder
        }
    }
}

extension SelectionSceneSnapshot {
    /// Lane PBM / U4 (SF-0402-002/003): a pointer click that hits nothing in the
    /// drilled-in container climbs out one level at a time, never past the
    /// ceiling (the isolation root), and returns the first object under the
    /// pointer at an enclosing level, so a container's empty area selects that
    /// container. `passThrough` objects are never returned: a click on them
    /// goes on to the level that encloses them (owner decision 2026-12-01
    /// 11:58: a Header/Footer's structural row selects the Header/Footer). The
    /// hit closure is the renderer's reverse-paint hit test limited to the
    /// given identities. At page level nothing climbs.
    func enclosingHit(ceiling: NodeID?, passThrough: Set<NodeID> = [],
                      hit: (Set<NodeID>) -> NodeID?) -> NodeID? {
        let byID = Dictionary(targets.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var container = activeContainerID
        var visited = Set<NodeID>()
        while let current = container, current != ceiling, visited.insert(current).inserted,
              let owner = byID[current] {
            let level = SelectionSceneSnapshot(identity: identity, activePageID: activePageID,
                                               activeContainerID: owner.parentID, targets: targets)
            let eligible = Set(level.orderedSelectableTargets.map(\.id)).subtracting(passThrough)
            if !eligible.isEmpty, let id = hit(eligible) { return id }
            container = owner.parentID
        }
        return nil
    }
}

struct SelectionState: Equatable, Sendable {
    private(set) var orderedIDs: [NodeID] = []
    private(set) var primaryID: NodeID?
    private(set) var anchorID: NodeID?
    private(set) var activePageID: PageID?
    private(set) var activeContainerID: NodeID?
    private(set) var provenance: SelectionProvenance = .lifecycleRepair
    private(set) var sceneIdentity: CanvasRenderRequestIdentity?
    private(set) var lastRepair: SelectionRepairCategory = .none

    var isEmpty: Bool { orderedIDs.isEmpty }
    var count: Int { orderedIDs.count }

    mutating func establishScene(_ scene: SelectionSceneSnapshot) {
        activePageID = scene.activePageID
        activeContainerID = scene.activeContainerID
        sceneIdentity = scene.identity
    }

    mutating func setSelection(
        _ ids: [NodeID],
        primary: NodeID?,
        anchor: NodeID?,
        provenance: SelectionProvenance,
        repair: SelectionRepairCategory = .none
    ) {
        orderedIDs = ids
        primaryID = primary
        anchorID = anchor
        self.provenance = provenance
        lastRepair = repair
    }

    mutating func setContainer(_ id: NodeID?) { activeContainerID = id }
}

/// A scene-local navigation bookmark, never project or recovery content.
/// Renderer adoption remains responsible for the final selectable-target check.
struct ComponentDefinitionReturnContext: Equatable, Sendable {
    enum Reason: Equatable, Sendable { case restored, selectionUnavailable, pageUnavailable }
    struct Destination: Equatable, Sendable {
        let pageID: PageID
        let selection: SelectionState?
        let reason: Reason
    }
    let documentID: DocumentID
    let pageID: PageID
    let selection: SelectionState
    let componentReferences: [NodeID: PageID]

    init?(document: CanonicalDocument, pageID: PageID, selection: SelectionState) {
        guard let page = document.websitePages.first(where: { $0.id == pageID }) else { return nil }
        self.documentID = document.id; self.pageID = pageID; self.selection = selection
        componentReferences = Dictionary(uniqueKeysWithValues: page.nodes.compactMap { node in
            guard selection.orderedIDs.contains(node.id), node.kind == .component,
                  let definition = CanonicalComponentReference.definitionID(for: node) else { return nil }
            return (node.id, definition)
        })
    }
    var returnsToInstance: Bool { selection.count == 1 && componentReferences.count == 1 }

    func resolve(in document: CanonicalDocument) -> Destination? {
        guard document.id == documentID else { return nil }
        guard let page = document.websitePages.first(where: { $0.id == pageID }) else {
            return document.websitePages.first.map { .init(pageID: $0.id, selection: nil, reason: .pageUnavailable) }
        }
        let nodes = Dictionary(uniqueKeysWithValues: page.nodes.map { ($0.id, $0) })
        let valid = selection.orderedIDs.allSatisfy { id in
            guard let node = nodes[id], !node.selectionBooleanProperty("locked"),
                  !node.selectionBooleanProperty("hidden") || selection.provenance == .layersNavigator else { return false }
            if let expected = componentReferences[id] {
                return node.kind == .component && CanonicalComponentReference.definitionID(for: node) == expected
            }
            return true
        }
        return .init(pageID: page.id, selection: valid ? selection : nil,
                     reason: valid ? .restored : .selectionUnavailable)
    }
}

enum SelectionCommandName: String, CaseIterable, Sendable {
    case replace
    case add
    case toggle
    case clear
    case next
    case previous
    case escape
}

struct SelectionCommand: Equatable, Sendable {
    let name: SelectionCommandName
    let targetID: NodeID?
    let expectedIdentity: CanvasRenderRequestIdentity
    let provenance: SelectionProvenance

    init(
        _ name: SelectionCommandName,
        targetID: NodeID? = nil,
        expectedIdentity: CanvasRenderRequestIdentity,
        provenance: SelectionProvenance
    ) {
        self.name = name
        self.targetID = targetID
        self.expectedIdentity = expectedIdentity
        self.provenance = provenance
    }
}

enum SelectionCommandError: Error, Equatable, LocalizedError, Sendable {
    case staleScene
    case duplicateSceneTarget(NodeID)
    case missingTarget
    case duplicateTarget(NodeID)
    case hiddenTarget(NodeID)
    case clippedTarget(NodeID)
    case unavailableTarget(NodeID)
    case outsideActiveScope(NodeID)
    case invalidMarquee
    case invalidState
    case disabled(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .staleScene: "A newer rendered scene replaced this selection command."
        case .duplicateSceneTarget, .invalidState: "The selection scene is internally inconsistent."
        case .missingTarget: "The selection target no longer exists."
        case .duplicateTarget: "The object is already selected."
        case .hiddenTarget: "Hidden objects cannot be selected from the canvas; use Layers to inspect or restore them."
        case .clippedTarget: "The object is outside the selectable clipped region."
        case .unavailableTarget: "The object is temporarily unavailable."
        case .outsideActiveScope: "The object is outside the active page or container."
        case .invalidMarquee: "The marquee bounds are invalid; the last valid selection is unchanged."
        case .disabled(let reason): reason
        case .cancelled: "Selection was cancelled; the last valid selection remains active."
        }
    }
}

struct SelectionCommandAvailability: Equatable, Sendable {
    let isEnabled: Bool
    let disabledReason: String?
    static let enabled = SelectionCommandAvailability(isEnabled: true, disabledReason: nil)
    static func disabled(_ reason: String) -> Self { Self(isEnabled: false, disabledReason: reason) }
}

enum SelectionCommandResult: Equatable, Sendable {
    case changed
    case unchanged
}

struct SelectionCancellation: Sendable {
    let isCancelled: @Sendable () -> Bool
    static let never = SelectionCancellation(isCancelled: { false })
}

struct SelectionCommandRegistry: Sendable {
    static let requirementIDs: Set<String> = [
        "SF-0402-001", "SF-0402-002", "SF-0402-003", "SF-0402-004",
        "SF-0402-005", "SF-0402-006", "SF-0402-007", "SF-0402-008",
    ]

    func availability(
        for command: SelectionCommand,
        state: SelectionState,
        scene: SelectionSceneSnapshot
    ) -> SelectionCommandAvailability {
        do {
            try validateScene(scene)
            guard command.expectedIdentity == scene.identity,
                  state.sceneIdentity == scene.identity else {
                return .disabled("A newer canvas scene owns selection.")
            }
            switch command.name {
            case .replace, .add, .toggle:
                guard let targetID = command.targetID else { return .disabled("A selection target is required.") }
                do { _ = try target(targetID, in: scene, allowsHiddenInspection: command.provenance == .layersNavigator) }
                catch { return .disabled(error.localizedDescription) }
                if command.name == .add, state.orderedIDs.contains(targetID) {
                    return .disabled("The object is already selected.")
                }
                return .enabled
            case .clear:
                return state.isEmpty ? .disabled("There is no selection to clear.") : .enabled
            case .next, .previous:
                return .enabled
            case .escape:
                return state.isEmpty && state.activeContainerID == nil
                    ? .disabled("There is no selection or container scope to exit.") : .enabled
            }
        } catch {
            return .disabled(error.localizedDescription)
        }
    }

    @discardableResult
    func apply(
        _ command: SelectionCommand,
        to state: inout SelectionState,
        scene: SelectionSceneSnapshot,
        cancellation: SelectionCancellation = .never
    ) throws -> SelectionCommandResult {
        guard !cancellation.isCancelled() else { throw SelectionCommandError.cancelled }
        try validateScene(scene)
        guard command.expectedIdentity == scene.identity,
              state.sceneIdentity == scene.identity else { throw SelectionCommandError.staleScene }
        let availability = availability(for: command, state: state, scene: scene)
        guard availability.isEnabled else {
            throw SelectionCommandError.disabled(availability.disabledReason ?? "Selection is unavailable.")
        }
        var draft = state
        switch command.name {
        case .replace:
            let id = try requiredTarget(command, scene: scene).id
            draft.setSelection([id], primary: id, anchor: id, provenance: command.provenance)
        case .add:
            let id = try requiredTarget(command, scene: scene).id
            guard !draft.orderedIDs.contains(id) else { throw SelectionCommandError.duplicateTarget(id) }
            draft.setSelection(
                draft.orderedIDs + [id], primary: id,
                anchor: draft.anchorID ?? id, provenance: command.provenance
            )
        case .toggle:
            let id = try requiredTarget(command, scene: scene).id
            if let index = draft.orderedIDs.firstIndex(of: id) {
                var ids = draft.orderedIDs
                ids.remove(at: index)
                draft.setSelection(
                    ids, primary: ids.last,
                    anchor: draft.anchorID == id ? ids.first : draft.anchorID,
                    provenance: command.provenance
                )
            } else {
                draft.setSelection(
                    draft.orderedIDs + [id], primary: id,
                    anchor: draft.anchorID ?? id, provenance: command.provenance
                )
            }
        case .clear:
            draft.setSelection([], primary: nil, anchor: nil, provenance: command.provenance)
        case .next, .previous:
            let targets = scene.orderedSelectableTargets
            if targets.isEmpty {
                return .unchanged
            }
            let offset = command.name == .next ? 1 : -1
            let index: Int
            if let primary = draft.primaryID, let current = targets.firstIndex(where: { $0.id == primary }) {
                index = (current + offset + targets.count) % targets.count
            } else {
                index = command.name == .next ? 0 : targets.count - 1
            }
            let id = targets[index].id
            if draft.orderedIDs == [id] {
                return .unchanged
            }
            draft.setSelection([id], primary: id, anchor: id, provenance: command.provenance)
        case .escape:
            if !draft.isEmpty {
                draft.setSelection([], primary: nil, anchor: nil, provenance: command.provenance)
            } else {
                draft.setContainer(nil)
            }
        }
        guard !cancellation.isCancelled() else { throw SelectionCommandError.cancelled }
        try validateState(draft, scene: scene)
        let result: SelectionCommandResult = draft == state ? .unchanged : .changed
        state = draft
        return result
    }

    @discardableResult
    func applyMarquee(
        _ command: SelectionMarqueeCommand,
        to state: inout SelectionState,
        scene: SelectionSceneSnapshot,
        cancellation: SelectionCancellation = .never
    ) throws -> SelectionCommandResult {
        guard !cancellation.isCancelled() else { throw SelectionCommandError.cancelled }
        try validateScene(scene)
        guard state.sceneIdentity == scene.identity,
              command.identity == scene.identity else { throw SelectionCommandError.staleScene }
        let targets = try SelectionMarqueeResolver.targetIDs(for: command, in: scene)
        var ids = state.orderedIDs
        switch command.modifier {
        case .replace:
            ids = targets
        case .add:
            ids.append(contentsOf: targets.filter { !ids.contains($0) })
        case .toggle:
            for id in targets {
                if let index = ids.firstIndex(of: id) { ids.remove(at: index) }
                else { ids.append(id) }
            }
        }
        guard !cancellation.isCancelled() else { throw SelectionCommandError.cancelled }
        var draft = state
        draft.setSelection(ids, primary: ids.last, anchor: ids.first, provenance: .pointer)
        try validateState(draft, scene: scene)
        let result: SelectionCommandResult = draft == state ? .unchanged : .changed
        state = draft
        return result
    }

    @discardableResult
    func adopt(
        _ scene: SelectionSceneSnapshot,
        boundary: SelectionLifecycleBoundary,
        state: inout SelectionState
    ) throws -> SelectionRepairCategory {
        try validateScene(scene)
        let prior = state
        state.establishScene(scene)
        if prior.sceneIdentity?.documentID != nil,
           prior.sceneIdentity?.documentID != scene.identity.documentID {
            state.setSelection([], primary: nil, anchor: nil, provenance: .lifecycleRepair, repair: .documentChanged)
            return .documentChanged
        }
        if prior.activePageID != nil, prior.activePageID != scene.activePageID {
            state.setSelection([], primary: nil, anchor: nil, provenance: .lifecycleRepair, repair: .pageChanged)
            return .pageChanged
        }
        let catalog = Dictionary(uniqueKeysWithValues: scene.targets.map { ($0.id, $0) })
        var repair: SelectionRepairCategory = boundary == .sceneReplacement ? .sceneReplaced : .none
        let retainsHiddenLayersInspection = prior.provenance == .layersNavigator
        let retained = prior.orderedIDs.filter { id in
            guard let value = catalog[id] else { repair = .removed; return false }
            guard value.pageID == scene.activePageID, value.parentID == scene.activeContainerID else {
                repair = .scopeChanged; return false
            }
            guard value.isAvailable else { repair = .unavailable; return false }
            guard value.isVisible || retainsHiddenLayersInspection else { repair = .hidden; return false }
            // A breakpoint or ancestor clip changes where a node can be
            // painted and hit, not whether its existing selection is valid.
            // New canvas selection remains bounded by requiredTarget and
            // orderedSelectableTargets; the overlay planner clips chrome.
            return true
        }
        let primary = prior.primaryID.flatMap { retained.contains($0) ? $0 : nil } ?? retained.last
        let anchor = prior.anchorID.flatMap { retained.contains($0) ? $0 : nil } ?? retained.first
        state.setSelection(
            retained, primary: primary, anchor: anchor,
            provenance: repair == .none ? prior.provenance : .lifecycleRepair,
            repair: repair
        )
        return repair
    }

    private func requiredTarget(
        _ command: SelectionCommand,
        scene: SelectionSceneSnapshot
    ) throws -> SelectionTargetSnapshot {
        guard let id = command.targetID else { throw SelectionCommandError.missingTarget }
        return try target(id, in: scene, allowsHiddenInspection: command.provenance == .layersNavigator)
    }

    private func target(
        _ id: NodeID,
        in scene: SelectionSceneSnapshot,
        allowsHiddenInspection: Bool = false,
        allowsClippedRetention: Bool = false
    ) throws -> SelectionTargetSnapshot {
        guard let target = scene.targets.first(where: { $0.id == id }) else {
            throw SelectionCommandError.missingTarget
        }
        guard target.pageID == scene.activePageID, target.parentID == scene.activeContainerID else {
            throw SelectionCommandError.outsideActiveScope(id)
        }
        guard target.isAvailable else { throw SelectionCommandError.unavailableTarget(id) }
        guard target.isVisible || allowsHiddenInspection else { throw SelectionCommandError.hiddenTarget(id) }
        guard !target.isFullyClipped || allowsHiddenInspection || allowsClippedRetention else {
            throw SelectionCommandError.clippedTarget(id)
        }
        return target
    }

    private func validateScene(_ scene: SelectionSceneSnapshot) throws {
        guard scene.targets.count <= CanvasRendererPolicy.maximumObjects else {
            throw SelectionCommandError.invalidState
        }
        var ids = Set<NodeID>()
        for target in scene.targets {
            guard ids.insert(target.id).inserted else {
                throw SelectionCommandError.duplicateSceneTarget(target.id)
            }
        }
    }

    private func validateState(_ state: SelectionState, scene: SelectionSceneSnapshot) throws {
        guard Set(state.orderedIDs).count == state.orderedIDs.count,
              state.primaryID.map(state.orderedIDs.contains) ?? state.orderedIDs.isEmpty,
              state.anchorID.map(state.orderedIDs.contains) ?? state.orderedIDs.isEmpty else {
            throw SelectionCommandError.invalidState
        }
        // A hidden-at-breakpoint node may remain selected for truthful Layers
        // inspection. Overlay planning still suppresses it because it is not
        // visible and does not participate in canvas traversal.
        let allowsHiddenInspection = state.provenance == .layersNavigator
        for id in state.orderedIDs {
            _ = try target(id, in: scene, allowsHiddenInspection: allowsHiddenInspection,
                           allowsClippedRetention: true)
        }
    }
}

struct SelectionOverlayPlan: Equatable, Sendable {
    let identity: CanvasRenderRequestIdentity
    let overlays: [CanvasEditorOverlay]
    let dirtyWorldRegions: [WorldRect]
    let authoredContentInvalidated: Bool
}

struct SelectionOverlayPlanner: Sendable {
    func plan(
        selection: SelectionState,
        scene: SelectionSceneSnapshot,
        renderPlan: CanvasRenderPlan,
        previous: SelectionOverlayPlan? = nil
    ) throws -> SelectionOverlayPlan {
        guard selection.sceneIdentity == scene.identity,
              renderPlan.identity == scene.identity else { throw SelectionCommandError.staleScene }
        let targets = Dictionary(uniqueKeysWithValues: scene.targets.map { ($0.id, $0) })
        let overlays = selection.orderedIDs.compactMap { id -> CanvasEditorOverlay? in
            guard let target = targets[id],
                  target.isSelectable,
                  target.participatesInCanvasTraversal else { return nil }
            // Selection validity comes from the scene target. Presentation is
            // bounded separately by the adopted renderer's active artboard
            // clip, so an off-artboard node remains selected without drawing
            // a ghost outline or handles on the pasteboard.
            // `authoredObjects` contains only paintable objects. A selected
            // node wholly outside the active artboard is therefore absent
            // from that list, but it remains a valid canonical selection.
            // Use the plan's immutable viewport/artboard snapshot rather
            // than an optional per-object entry, or that absence would turn
            // into an unclipped ghost overlay on the pasteboard.
            guard let frame = clippedFrame(target.frame, to: renderPlan.viewport.contentBounds) else { return nil }
            let primary = selection.primaryID == id
            let kind = primary
                ? (target.isLocked ? "selection-primary-locked" : "selection-primary")
                : (target.isLocked ? "selection-secondary-locked" : "selection-secondary")
            let label: String?
            if primary, target.kind == .frame {
                let parent = target.parentName ?? "Page"
                label = "\(target.name) · \(Int(target.frame.size.width)) × \(Int(target.frame.size.height)) · \(parent)"
            } else {
                label = nil
            }
            return CanvasEditorOverlay(
                id: CanvasOverlayID(id.rawValue),
                objectID: id,
                frame: frame,
                kind: kind,
                label: label
            )
        }
        let oldFrames = previous?.overlays.map(\.frame) ?? []
        let dirty = uniqueRegions(oldFrames + overlays.map(\.frame))
        return SelectionOverlayPlan(
            identity: scene.identity,
            overlays: overlays,
            dirtyWorldRegions: dirty,
            authoredContentInvalidated: false
        )
    }

    private func clippedFrame(_ frame: WorldRect, to clip: WorldRect?) -> WorldRect? {
        guard let clip else { return frame }
        let minX = max(frame.minX, clip.minX)
        let minY = max(frame.minY, clip.minY)
        let maxX = min(frame.maxX, clip.maxX)
        let maxY = min(frame.maxY, clip.maxY)
        guard maxX > minX, maxY > minY else { return nil }
        return WorldRect(
            origin: WorldPoint(x: minX, y: minY),
            size: WorldSize(width: maxX - minX, height: maxY - minY)
        )
    }

    private func uniqueRegions(_ regions: [WorldRect]) -> [WorldRect] {
        var seen = Set<String>()
        return regions.filter { region in
            seen.insert("\(region.minX),\(region.minY),\(region.maxX),\(region.maxY)").inserted
        }
    }
}

enum SelectionDiagnosticResult: String, Codable, Sendable { case success, failure, cancelled, stale }

struct SelectionDiagnosticRecord: Codable, Equatable, Sendable {
    let requirementID: String
    let operation: String
    let sanitizedIdentifiers: [String]
    let durationMilliseconds: Double
    let selectionCount: Int
    let repairCategory: String?
    let failureCategory: String?
    let result: SelectionDiagnosticResult
}

actor SelectionDiagnostics {
    private var buffer: BoundedDiagnosticBuffer<SelectionDiagnosticRecord>

    init(capacity: Int = DiagnosticRetentionPolicy.defaultCapacity) {
        buffer = BoundedDiagnosticBuffer(capacity: capacity)
    }

    func append(_ record: SelectionDiagnosticRecord) { buffer.append(record) }
    func snapshot() -> [SelectionDiagnosticRecord] { buffer.snapshot() }
    func droppedRecordCount() -> UInt64 { buffer.droppedRecordCount }
}

enum SelectionDiagnosticFactory {
    static func make(
        operation: SelectionCommandName,
        state: SelectionState,
        durationMilliseconds: Double,
        result: SelectionDiagnosticResult,
        repair: SelectionRepairCategory? = nil,
        failure: String? = nil
    ) -> SelectionDiagnosticRecord {
        SelectionDiagnosticRecord(
            requirementID: "SF-0402-008",
            operation: operation.rawValue,
            sanitizedIdentifiers: state.orderedIDs.prefix(32).map {
                DiagnosticStableIdentifier.sanitize(
                    $0.description,
                    domain: .selection,
                    kind: "node"
                )
            },
            durationMilliseconds: max(0, durationMilliseconds),
            selectionCount: state.count,
            repairCategory: repair.map(\.rawValue),
            failureCategory: failure.map(sanitizedFailureCategory),
            result: result
        )
    }

    private static func sanitizedFailureCategory(_ value: String) -> String {
        let normalized = value.lowercased()
        if normalized.contains("stale") { return "stale-scene" }
        if normalized.contains("cancel") { return "cancelled" }
        if normalized.contains("hidden") { return "hidden-target" }
        if normalized.contains("clip") { return "clipped-target" }
        if normalized.contains("unavailable") { return "unavailable-target" }
        if normalized.contains("scope") { return "outside-active-scope" }
        if normalized.contains("duplicate") { return "duplicate-target" }
        if normalized.contains("missing") { return "missing-target" }
        return "selection-failure"
    }
}
