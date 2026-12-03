import AppKit

enum LaunchLifecycleReadinessHandshake {
    /// All current window-presentation paths emit one of these phases after
    /// an AppKit window is usable. Keep this set in lockstep with
    /// `WorkspaceWindowPresentationOwner` so launch tests fail loudly when
    /// the diagnostic vocabulary changes instead of timing out opaquely.
    static let supportedPhaseFields: Set<Substring> = [
        "phase=window-became-usable",
        "phase=configuration-succeeded-constrained",
        "phase=configuration-succeeded-minimum",
        "phase=window-ready",
    ]

    static func reportsUsableWindow(in records: String) -> Bool {
        records.split(separator: "\n").contains { record in
            !supportedPhaseFields.isDisjoint(with: record.split(separator: ";"))
        }
    }
}

enum PointerTargetGeometry {
    // Align the *live target* to the usable display. The production window may
    // intentionally exceed a narrow display, so window-edge alignment alone
    // cannot guarantee a control in its obscured strip becomes hittable.
    static func horizontalTranslation(target: CGRect, visible: CGRect) -> CGFloat {
        if target.minX < visible.minX { return visible.minX - target.minX }
        if target.maxX > visible.maxX { return visible.maxX - target.maxX }
        return 0
    }
}
