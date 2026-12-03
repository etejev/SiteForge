import CoreGraphics
import XCTest
@testable import SiteForge

/// OD-050b (ADR-0169), SF-1306: the pure, deterministic difference engine and
/// the in-memory site preparation. WebKit rendering itself is a Mac check
/// (docs/reviews/LANE-PE-E1S-2026-12-01.md, "Mac verification").
@MainActor
final class RenderedDiffTests: XCTestCase {
    private func solidRendered(_ width: Int, _ height: Int, _ rgba: [UInt8] = [255, 255, 255, 255]) throws -> RenderedBitmap {
        try RenderedBitmap(width: width, height: height, pixels: Array((0..<(width * height)).map { _ in rgba }.joined()))
    }

    private func paintingRendered(
        _ bitmap: RenderedBitmap, x: Int, y: Int, width: Int, height: Int, _ rgba: [UInt8] = [0, 0, 0, 255]
    ) throws -> RenderedBitmap {
        var pixels = bitmap.pixels
        for row in y..<(y + height) {
            for column in x..<(x + width) {
                let index = (row * bitmap.width + column) * 4
                pixels.replaceSubrange(index..<(index + 4), with: rgba)
            }
        }
        return try RenderedBitmap(width: bitmap.width, height: bitmap.height, pixels: pixels)
    }

    func testIdenticalRendersHaveNoDifferences() throws {
        let page = try paintingRendered(solidRendered(64, 64), x: 4, y: 4, width: 8, height: 8)
        let result = try RenderedDiff.compare(page, page)
        XCTAssertEqual(result.changedPixelCount, 0)
        XCTAssertEqual(result.regions, [])
        XCTAssertFalse(result.hasVisibleDifferences)
        XCTAssertEqual(result.summary, "No visible differences.")
        XCTAssertEqual(result.width, 64)
        XCTAssertEqual(result.height, 64)
    }

    func testChannelToleranceIgnoresAntiAliasingOnly() throws {
        let white = try solidRendered(16, 16)
        XCTAssertEqual(try RenderedDiff.compare(white, solidRendered(16, 16, [231, 255, 255, 255])).changedPixelCount, 0,
                       "A difference of 24/255 is anti-aliasing")
        XCTAssertEqual(try RenderedDiff.compare(white, solidRendered(16, 16, [230, 255, 255, 255])).changedPixelCount, 256,
                       "25/255 is a change")
    }

    func testOnePercentToleranceBoundaryAndSummary() throws {
        let white = try solidRendered(100, 100)
        let exactlyOnePercent = try paintingRendered(white, x: 0, y: 0, width: 10, height: 10)
        let atTolerance = try RenderedDiff.compare(white, exactlyOnePercent)
        XCTAssertEqual(atTolerance.changedPixelCount, 100)
        XCTAssertEqual(atTolerance.changedFraction, 0.01, accuracy: 1e-12)
        XCTAssertFalse(atTolerance.hasVisibleDifferences, "1 % is the approved stated tolerance")
        XCTAssertEqual(atTolerance.summary,
                       "No visible differences. At most 1 % of the page differs, within the comparison's tolerance.")

        let overTolerance = try paintingRendered(exactlyOnePercent, x: 50, y: 50, width: 1, height: 1)
        let visible = try RenderedDiff.compare(white, overTolerance)
        XCTAssertEqual(visible.changedPixelCount, 101)
        XCTAssertTrue(visible.hasVisibleDifferences)
        XCTAssertEqual(visible.regions, [RenderedDiffRegion(x: 0, y: 0, width: 32, height: 32),
                                         RenderedDiffRegion(x: 32, y: 32, width: 32, height: 32)])
        XCTAssertEqual(visible.summary, "About 1 % of the page differs in 2 areas.")
    }

    func testDifferentHeightsArePaddedAndThePaddingCountsAsChanged() throws {
        let short = try solidRendered(40, 40)
        let tall = try solidRendered(40, 60)
        let result = try RenderedDiff.compare(short, tall)
        XCTAssertEqual(result.width, 40)
        XCTAssertEqual(result.height, 60)
        XCTAssertEqual(result.changedPixelCount, 40 * 20)
        XCTAssertEqual(result.regions, [RenderedDiffRegion(x: 0, y: 32, width: 40, height: 28)])
        XCTAssertEqual(try RenderedDiff.compare(tall, short), result, "Order does not change the result")
    }

    func testRegionsAreBoundedToSixtyFourAndDeterministic() throws {
        let white = try solidRendered(640, 640)
        var sparse = white
        for row in stride(from: 0, to: 20, by: 4) {
            for column in stride(from: 0, to: 20, by: 4) {
                sparse = try paintingRendered(sparse, x: column * 32, y: row * 32, width: 1, height: 1)
            }
        }
        let separate = try RenderedDiff.compare(white, sparse)
        XCTAssertEqual(separate.regions.count, 25, "Isolated cells stay separate areas")
        XCTAssertEqual(separate.regions.first, RenderedDiffRegion(x: 0, y: 0, width: 32, height: 32))
        XCTAssertEqual(separate.regions.last, RenderedDiffRegion(x: 512, y: 512, width: 32, height: 32))

        var dense = white
        for row in stride(from: 0, to: 20, by: 2) {
            for column in stride(from: 0, to: 20, by: 2) {
                dense = try paintingRendered(dense, x: column * 32, y: row * 32, width: 1, height: 1)
            }
        }
        let merged = try RenderedDiff.compare(white, dense)
        XCTAssertLessThanOrEqual(merged.regions.count, RenderedDiff.maximumRegions)
        XCTAssertEqual(merged.regions, [RenderedDiffRegion(x: 0, y: 0, width: 640, height: 640)],
                       "100 isolated cells are coarsened into one area")
        XCTAssertEqual(try RenderedDiff.compare(white, dense), merged, "Deterministic")
    }

    func testCancellationStopsTheComparison() throws {
        let white = try solidRendered(64, 64)
        XCTAssertThrowsError(try RenderedDiff.compare(white, white, checkpoint: { throw CancellationError() })) {
            XCTAssertTrue($0 is CancellationError)
        }
    }

    func testBitmapsAreStrictAndRoundTripThroughCoreGraphics() throws {
        XCTAssertThrowsError(try RenderedBitmap(width: 2, height: 2, pixels: [0, 0, 0, 255])) {
            XCTAssertEqual($0 as? RenderedComparisonError, .renderFailed)
        }
        let page = try paintingRendered(solidRendered(48, 24, [10, 120, 200, 255]), x: 5, y: 3, width: 9, height: 7)
        let image = try XCTUnwrap(page.makeCGImage())
        XCTAssertEqual(image.width, 48)
        XCTAssertEqual(image.height, 24)
        let redrawn = try RenderedBitmap(cgImage: image, width: 48, height: 24)
        XCTAssertEqual(try RenderedDiff.compare(page, redrawn).changedPixelCount, 0, "Rows stay top to bottom")
    }

    func testViewportWidthsAndTheMemoryBoundedCaptureHeight() {
        XCTAssertEqual(RenderedComparisonViewport.width(for: .desktop), 1_280)
        XCTAssertEqual(RenderedComparisonViewport.width(for: .tablet), 768)
        XCTAssertEqual(RenderedComparisonViewport.width(for: .mobile), 390)
        XCTAssertEqual(RenderedComparisonViewport.maximumHeight(forWidth: 1_280), 8_192)
        XCTAssertEqual(RenderedComparisonViewport.maximumHeight(forWidth: 390), 16_384)
    }

    func testServedPagesAreStabilizedAndTyped() {
        let html = Data("<html><head><title>Home</title></head><body></body></html>".utf8)
        let stabilized = String(decoding: RenderedPageRenderer.stabilized(html), as: UTF8.self)
        XCTAssertTrue(stabilized.contains(RenderedPageRenderer.stabilizingStyle + "</head>"))
        XCTAssertTrue(RenderedPageRenderer.stabilizingStyle.contains("animation:none!important"))
        XCTAssertEqual(RenderedPageRenderer.mimeType(for: "about/index.html"), "text/html")
        XCTAssertEqual(RenderedPageRenderer.mimeType(for: "assets/site.css"), "text/css")
        XCTAssertEqual(RenderedPageRenderer.mimeType(for: "assets/inter.woff2"), "font/woff2")
        XCTAssertEqual(RenderedPageRenderer.mimeType(for: "assets/unknown.bin"), "application/octet-stream")
    }

    func testSitePreparationBuildsTheEntryPageInMemoryAndNamesAMissingPage() throws {
        let document = DocumentSession().document
        let package = ProjectPackage(document: document)
        let missing = RenderedSitePreparation.prepare(document, versionName: "Launch", pageID: PageID(),
                                                      localeID: nil, package: package)
        XCTAssertEqual(missing, .unavailable("This page does not exist in \u{201C}Launch\u{201D}."))
        let home = try XCTUnwrap(document.pages.first { $0.role == .home })
        guard case .site(let site) = RenderedSitePreparation.prepare(document, versionName: "Current Document",
                                                                       pageID: home.id, localeID: nil, package: package) else {
            return XCTFail("A new document's home page builds")
        }
        XCTAssertEqual(site.entryPath, "index.html")
        XCTAssertNotNil(site.files["index.html"])
    }
}
