import XCTest
@testable import SiteForge

/// ADR-0166 / OD-166 (lane E1U, 2026-12-01): the central workspace command
/// registry. Table invariants, shortcut policy, Quick Open reach and
/// availability parity with the existing state methods.
@MainActor
final class WorkspaceCommandRegistryTests: XCTestCase {
    private func registryTestState() -> WorkspaceShellState {
        WorkspaceShellState(documentSession: DocumentSession(document: ProjectCreation.blank()))
    }

    func testEveryCommandHasExactlyOneDescriptorWithAStableRawValue() {
        let ids = WorkspaceCommandTable.descriptors.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "one descriptor per command")
        XCTAssertEqual(Set(ids), Set(WorkspaceCommandID.allCases))
        XCTAssertEqual(Set(WorkspaceCommandID.allCases.map(\.rawValue)).count, WorkspaceCommandID.allCases.count)
        XCTAssertEqual(WorkspaceCommandID.projectFonts.rawValue, "site.fonts.present")
        XCTAssertEqual(WorkspaceCommandID.showHistory.rawValue, "edit.history.present")
        XCTAssertEqual(WorkspaceCommandID.nudgeLeft1.rawValue, "view.nudge.left.1")
        XCTAssertEqual(WorkspaceCommandID.nudgeDown10.rawValue, "view.nudge.down.10")
        XCTAssertEqual(WorkspaceCommandID.renameLayer.rawValue, "layer.rename")
        XCTAssertEqual(WorkspaceCommandID.toggleLayerLock.rawValue, "layer.lock.toggle")
        XCTAssertEqual(WorkspaceCommandID.siteHeaderMake.rawValue, "page.siteHeader.make")
        XCTAssertEqual(WorkspaceCommandID.mirrorRightToLeft.rawValue, "view.mirrorRightToLeft.toggle")
        for descriptor in WorkspaceCommandTable.descriptors {
            XCTAssertFalse(descriptor.title.isEmpty, descriptor.id.rawValue)
            XCTAssertFalse(descriptor.help.isEmpty, descriptor.id.rawValue)
            XCTAssertEqual(WorkspaceCommandTable.descriptor(descriptor.id).title, descriptor.title)
        }
    }

    func testMenuBarShortcutsAreUniqueAcrossTheMenuBarAndNeverSystemReserved() {
        let registry: [(String, WorkspaceShortcut)] = WorkspaceCommandTable.descriptors.compactMap { descriptor in
            descriptor.shortcut.map { (descriptor.title, $0) }
        }
        let handWritten: [(String, WorkspaceShortcut)] = WorkspaceShortcutPolicy.handWrittenMenuShortcuts.map { ($0.key, $0.value) }
        var seen: [WorkspaceShortcut: String] = [:]
        for (title, shortcut) in registry + handWritten where shortcut.scope == .menuBar {
            let chord = shortcut.chord
            XCTAssertNil(seen[chord], "\(title) collides with \(seen[chord] ?? "")")
            seen[chord] = title
            XCTAssertFalse(WorkspaceShortcutPolicy.systemReserved.contains(chord), "\(title) uses a system shortcut")
            XCTAssertFalse(WorkspaceShortcutPolicy.isVoiceOverChord(chord), "\(title) uses the VoiceOver modifiers")
        }
        // Today's registry-owned shortcuts are unchanged.
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.showHistory).shortcut, WorkspaceShortcut(.character("y"), [.command]))
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.newPage).shortcut, WorkspaceShortcut(.character("n"), [.command, .shift]))
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.quickOpen).shortcut, WorkspaceShortcut(.character("o"), [.command, .shift]))
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.compareBreakpoints).shortcut, WorkspaceShortcut(.character("r"), [.command, .option]))
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.buildDiagnostics).shortcut, WorkspaceShortcut(.character("b"), [.command, .option]))
        // D-REG-b A: Rename and Lock have no menu-bar shortcut.
        XCTAssertNil(WorkspaceCommandTable.descriptor(.renameLayer).shortcut)
        XCTAssertNil(WorkspaceCommandTable.descriptor(.toggleLayerLock).shortcut)
        XCTAssertNil(WorkspaceCommandTable.descriptor(.mirrorRightToLeft).shortcut)
    }

    func testNudgeFamilyUsesOptionCommandArrowsAndShiftForTenPixels() {
        let expected: [(WorkspaceCommandID, String, WorkspaceKey, Double, Double)] = [
            (.nudgeLeft1, "Move Selection Left 1 px", .leftArrow, -1, 0),
            (.nudgeRight1, "Move Selection Right 1 px", .rightArrow, 1, 0),
            (.nudgeUp1, "Move Selection Up 1 px", .upArrow, 0, -1),
            (.nudgeDown1, "Move Selection Down 1 px", .downArrow, 0, 1),
            (.nudgeLeft10, "Move Selection Left 10 px", .leftArrow, -10, 0),
            (.nudgeRight10, "Move Selection Right 10 px", .rightArrow, 10, 0),
            (.nudgeUp10, "Move Selection Up 10 px", .upArrow, 0, -10),
            (.nudgeDown10, "Move Selection Down 10 px", .downArrow, 0, 10),
        ]
        XCTAssertEqual(WorkspaceCommandID.nudgeCommands, expected.map { $0.0 })
        for (id, title, key, dx, dy) in expected {
            let descriptor = WorkspaceCommandTable.descriptor(id)
            let modifiers: WorkspaceModifiers = abs(dx + dy) == 10 ? [.command, .option, .shift] : [.command, .option]
            XCTAssertEqual(descriptor.title, title)
            XCTAssertEqual(descriptor.menu, .view)
            XCTAssertEqual(descriptor.shortcut, WorkspaceShortcut(key, modifiers))
            XCTAssertTrue(descriptor.requiresNoTextFocus)
            XCTAssertEqual(WorkspaceCommandTable.transformOperation(id),
                           .move(delta: WorldVector(dx: dx, dy: dy), constraint: dx == 0 ? .vertical : .horizontal))
        }
        XCTAssertEqual(WorkspaceShortcut(.rightArrow, [.command, .option]).displayText, "\u{2325}\u{2318}\u{2192}")
        XCTAssertEqual(WorkspaceShortcut(.leftArrow, [.command, .option, .shift]).displayText, "\u{2325}\u{21E7}\u{2318}\u{2190}")
    }

    func testFileGroupKeepsTodaysTitlesOrderAndFeatureFlags() {
        XCTAssertEqual(WorkspaceCommandTable.menuItems(.file, group: 0).map(\.title), [
            "Website Settings…", "Collections…", "Project Fonts…", "Video & Audio…", "Import Assets…", "Recolor Selected SVG…",
            "Languages…",
        ])
        XCTAssertEqual(WorkspaceCommandTable.menuItems(.file, group: 1).map(\.title), ["Project Upgrade Details…"])
        XCTAssertEqual(WorkspaceCommandTable.menuItems(.file, group: 2).map(\.title),
                       ["Snapshots…", "Turn On Automatic Snapshots", "Compare Versions…", "Compare Versions Visually…",
                        "Component Libraries…"])
        // OD-130 / OD-050a/b (lane F2, R9-F5 / R7-F4): the E1S rows, flagged, no shortcut (D9 A).
        XCTAssertEqual(WorkspaceCommandID.importAssets.rawValue, "assets.import.present")
        XCTAssertEqual(WorkspaceCommandID.automaticSnapshots.rawValue, "snapshots.automatic.toggle")
        XCTAssertEqual(WorkspaceCommandID.compareVersionsVisually.rawValue, "versions.compare.visual")
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.importAssets).featureFlag, .stagedAssetImport)
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.automaticSnapshots).featureFlag, .automaticSnapshots)
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.compareVersionsVisually).featureFlag, .renderedComparison)
        for id in [WorkspaceCommandID.importAssets, .automaticSnapshots, .compareVersionsVisually] {
            XCTAssertNil(WorkspaceCommandTable.descriptor(id).shortcut, id.rawValue)
        }
        // R7-F3: one title for Copy Header/Footer to Pages… (the Page menu item's), not shown twice.
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.copyHeaderFooter).title, "Copy Header/Footer to Pages…")
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.languages).featureFlag, .siteLanguages)
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.snapshots).featureFlag, .namedSnapshots)
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.compareVersions).featureFlag, .versionComparison)
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.componentLibraries).featureFlag, .componentLibraries)
        XCTAssertNil(WorkspaceCommandTable.descriptor(.projectFonts).featureFlag)
        XCTAssertEqual(WorkspaceCommandTable.descriptor(.checkWebsite).title, AuthoringLanguage.checkWebsite)
        XCTAssertEqual(WorkspaceCommandTable.menuItems(.selection, group: 3).map(\.id), [.renameLayer, .toggleLayerLock, .selectParent])
    }

    func testEverySiteSheetAndLayerCommandIsReachableFromQuickOpen() {
        let reach: [(String, WorkspaceCommandID)] = [
            ("website settings", .websiteSettings), ("collections", .collections), ("fonts", .projectFonts),
            ("video", .projectMedia), ("recolor", .recolorSVG), ("languages", .languages), ("upgrade", .projectUpgradeDetails),
            ("snapshots", .snapshots), ("compare versions", .compareVersions), ("component libraries", .componentLibraries),
            ("import assets", .importAssets), ("automatic snapshots", .automaticSnapshots), ("visually", .compareVersionsVisually),
            ("history", .showHistory), ("build diagnostics", .buildDiagnostics), ("check website", .checkWebsite),
            ("header", .siteHeaderMake), ("footer", .siteFooterUse), ("rename", .renameLayer), ("unlock", .toggleLayerLock),
            ("nudge", .nudgeLeft10), ("rtl", .mirrorRightToLeft), ("breakpoints", .compareBreakpoints),
        ]
        for (query, id) in reach {
            XCTAssertTrue(WorkspaceCommandTable.quickOpenMatches(query).contains { $0.id == id }, query)
        }
        // The legacy Quick Open enums keep their own rows; no duplicates.
        let all = Set(WorkspaceCommandTable.quickOpenMatches("").map(\.id))
        for legacy in [.fitDocument, .actualSize, .toggleGrid, .newPage, .quickOpen] as [WorkspaceCommandID] {
            XCTAssertFalse(all.contains(legacy), legacy.rawValue)
        }
        XCTAssertTrue(WorkspaceCommandTable.quickOpenMatches("no matching result").isEmpty,
                      "The Quick Open empty state UI test query still matches nothing")
    }

    func testUnavailableCommandsExplainWhyAndPerformNothing() {
        let state = registryTestState()
        let revision = state.authoringDocument.revision
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.showHistory, in: nil),
                       .disabled(reason: WorkspaceCommandRegistry.noWindowReason))
        XCTAssertFalse(WorkspaceCommandRegistry.perform(.showHistory, in: nil))
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.renameLayer, in: state),
                       .disabled(reason: "Select one object to rename it."))
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.toggleLayerLock, in: state),
                       .disabled(reason: "Select an object to lock it."))
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.mirrorRightToLeft, in: state),
                       .disabled(reason: "Mirror Layout is available while the default language reads right to left."))
        XCTAssertFalse(WorkspaceCommandRegistry.availability(.siteHeaderUse, in: state).isEnabled)
        XCTAssertFalse(WorkspaceCommandRegistry.availability(.siteHeaderDelete, in: state).isEnabled)
        XCTAssertNotNil(WorkspaceCommandRegistry.availability(.siteFooterDetach, in: state).disabledReason)
        XCTAssertFalse(WorkspaceCommandRegistry.perform(.renameLayer, in: state))
        XCTAssertFalse(WorkspaceCommandRegistry.perform(.toggleLayerLock, in: state))
        XCTAssertFalse(WorkspaceCommandRegistry.perform(.siteHeaderDelete, in: state))
        XCTAssertNil(state.layerRenameRequest)
        XCTAssertNil(state.siteChromeSheet)
        XCTAssertEqual(state.authoringDocument.revision, revision, "Refused commands change nothing")
        XCTAssertEqual(WorkspaceCommandRegistry.title(.toggleLayerLock, in: state), "Lock")
    }

    func testAvailabilityMatchesTheStateMethodsTheMenusAndContextMenusUse() {
        let state = registryTestState()
        for id in WorkspaceCommandID.nudgeCommands + [.increaseWidth1] {
            guard let operation = WorkspaceCommandTable.transformOperation(id) else {
                XCTFail(id.rawValue)
                continue
            }
            let direct = state.transformAvailability(operation)
            let registry = WorkspaceCommandRegistry.availability(id, in: state)
            XCTAssertEqual(registry.isEnabled, direct.isEnabled, id.rawValue)
            if !direct.isEnabled { XCTAssertEqual(registry.disabledReason, direct.disabledReason, id.rawValue) }
        }
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.renameLayer, in: state), state.layerRenameAvailability())
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.toggleLayerLock, in: state), state.layerLockAvailability())
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.selectParent, in: state), state.selectParentAvailability())
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.siteHeaderMake, in: state),
                       state.siteChromeCommandAvailability(.make, role: .header))
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.recolorSVG, in: state).isEnabled, state.canRecolorSVG())
        // R7-F3 / R9-F5 (lane F2): the rules the state methods guard on, so an enabled row never does nothing.
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.copyHeaderFooter, in: state).isEnabled, state.canCopyPageChrome)
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.importAssets, in: state).isEnabled, state.canImportAssets)
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.automaticSnapshots, in: state).isEnabled, state.canManageSnapshots)
        XCTAssertEqual(WorkspaceCommandRegistry.title(.automaticSnapshots, in: state),
                       state.automaticSnapshotsEnabled ? "Turn Off Automatic Snapshots" : "Turn On Automatic Snapshots")
    }

    func testTextFocusGateDisablesCanvasCommandsOnly() {
        let state = registryTestState()
        for id in WorkspaceCommandID.nudgeCommands + [.renameLayer, .toggleLayerLock, .selectParent, .increaseWidth1] {
            XCTAssertEqual(WorkspaceCommandRegistry.availability(id, in: state, textFocusIsActive: true),
                           .disabled(reason: WorkspaceCommandRegistry.textFocusReason), id.rawValue)
        }
        XCTAssertEqual(WorkspaceCommandRegistry.availability(.showHistory, in: state, textFocusIsActive: true), .enabled)
        XCTAssertFalse(WorkspaceCommandRegistry.perform(.nudgeRight1, in: state, textFocusIsActive: true))
    }

    func testQuickOpenQueuesOnlyAvailableCommandsAndRunsThemAfterDismissal() {
        let state = registryTestState()
        XCTAssertFalse(state.queueQuickOpenCommand(.renameLayer), "an unavailable command is not queued")
        state.completeQuickOpenDismissal()
        XCTAssertNil(state.layerRenameRequest)
        XCTAssertTrue(state.queueQuickOpenCommand(.toggleGrid))
        let grid = state.isWorldGridVisible
        state.completeQuickOpenDismissal()
        XCTAssertEqual(state.isWorldGridVisible, !grid, "the queued command ran once after the sheet closed")
        state.completeQuickOpenDismissal()
        XCTAssertEqual(state.isWorldGridVisible, !grid, "and only once")
    }
}
