import XCTest
@testable import SiteForge

@MainActor
final class ArchitectureBoundaryTests: XCTestCase {
    // SF-1801-001, SF-1801-002, SF-1801-003, SF-1801-004, SF-1801-008
    func testEachWorkspaceContextOwnsIndependentCanonicalAndConvenienceState() throws {
        let firstSession = DocumentSession()
        let firstHome = try XCTUnwrap(firstSession.document.pages.first)
        _ = try firstSession.execute(
            .renamePage(RenamePageCommand(pageID: firstHome.id, name: "First Window Home"))
        )
        let first = WorkspaceDocumentContext(session: firstSession)
        let second = WorkspaceDocumentContext(session: DocumentSession())

        XCTAssertFalse(first.shellState === second.shellState)
        XCTAssertFalse(first.shellState.lifecycle === second.shellState.lifecycle)
        XCTAssertFalse(first.shellState.documentSession === second.shellState.documentSession)
        XCTAssertNotEqual(first.shellState.documentSession.document.id, second.shellState.documentSession.document.id)

        first.shellState.selectTool(.text)
        first.shellState.adjustZoom(by: 25)

        XCTAssertEqual(first.shellState.documentSession.document.pages.first?.name, "First Window Home")
        XCTAssertEqual(first.shellState.selectedTool, .text)
        XCTAssertEqual(first.shellState.zoomPercent, 125)
        XCTAssertEqual(second.shellState.documentSession.document.pages.first?.name, "Home")
        XCTAssertEqual(second.shellState.selectedTool, .select)
        XCTAssertEqual(second.shellState.zoomPercent, 100)
        XCTAssertNil(first.shellState.lifecycle.fileURL)
        XCTAssertNil(second.shellState.lifecycle.fileURL)
    }

    // SF-1801-008, SF-1802-008
    func testDisabledCompositionIgnoresEveryDebugOverride() {
        let disabled = DebugTestComposition(
            arguments: [
                "SiteForge", "-SiteForgeWorkspaceFixture", "large",
                "-SiteForgeWindowSize", "minimum", "-SiteForgeStartModified",
                "-SiteForgeUITestMode", "YES",
                "-SiteForgeUITestWindowAlignment", "right",
            ],
            enabled: false
        )

        XCTAssertNil(disabled.value(after: "-SiteForgeWorkspaceFixture"))
        XCTAssertFalse(disabled.contains("-SiteForgeStartModified"))
        XCTAssertNil(WorkspaceFixtureScale.from(composition: disabled))
        XCTAssertNil(WorkspaceMetrics.requestedWindowSize(composition: disabled))
        XCTAssertFalse(WorkspaceMetrics.usesDeterministicUITestPlacement(composition: disabled))
        XCTAssertNil(WorkspaceMetrics.requestedUITestWindowPlacement(composition: disabled))
        XCTAssertNil(LaunchPreviewScenario.from(composition: disabled))
    }

    // SF-1801-008, SF-1802-008
    func testEnabledCompositionProvidesOneExplicitDebugInjectionBoundary() {
        let enabled = DebugTestComposition(
            arguments: [
                "SiteForge", "-SiteForgeWorkspaceFixture", "standard",
                "-SiteForgeWindowSize", "minimum",
                "-SiteForgeUITestMode", "YES",
                "-SiteForgeUITestWindowAlignment", "right",
                "-SiteForgeLaunchScenario", "loadingDeterminate",
            ],
            enabled: true
        )

        XCTAssertEqual(WorkspaceFixtureScale.from(composition: enabled), .standard)
        XCTAssertEqual(WorkspaceMetrics.requestedWindowSize(composition: enabled), WorkspaceMetrics.minimumWindowSize)
        XCTAssertTrue(WorkspaceMetrics.usesDeterministicUITestPlacement(composition: enabled))
        XCTAssertEqual(
            WorkspaceMetrics.requestedUITestWindowPlacement(composition: enabled),
            WorkspaceUITestWindowPlacement(horizontal: .right, vertical: .top)
        )
        XCTAssertEqual(LaunchPreviewScenario.from(composition: enabled), .loadingDeterminate)
    }

    // ADR-0165 (lane C3a): "is this a website page" is `PageRole.isWebsiteRoute`
    // (or `allowsPageFlow` for page-flow rules), so the shared site header and
    // footer graph is never mistaken for a page by a new raw comparison. The
    // remaining call sites may only go down.
    func testNoNewRawComponentDefinitionPageFilters() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let allowed: [String: Int] = [
            "InsertionModel.swift": 3, "TransformModel.swift": 4,
            "WorkspaceShellModel.swift": 2, "WorkspaceShellView.swift": 2,
        ]
        let sources = root.appendingPathComponent("SiteForge", isDirectory: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: sources.path).filter { $0.hasSuffix(".swift") }
        XCTAssertTrue(names.contains("DocumentModel.swift"))
        for name in names {
            let text = try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
            let raw = text.components(separatedBy: "!= .componentDefinition").count - 1
            let qualified = text.components(separatedBy: "!= PageRole.componentDefinition").count - 1
            XCTAssertLessThanOrEqual(raw + qualified, allowed[name] ?? 0,
                                     "\(name): use PageRole.isWebsiteRoute or PageRole.allowsPageFlow")
        }
    }
}
