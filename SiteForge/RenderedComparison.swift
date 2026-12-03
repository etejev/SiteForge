import AppKit
import CoreGraphics
import Foundation
import SwiftUI
import WebKit

// OD-050b (ADR-0169), SF-1306: a rendered (visual) comparison of one page of
// two versions. Each version is built with the Local Preview compiler
// (development profile, custom code never included, SF-1107), served from
// memory to an off-screen WebKit view with page scripts and animation off,
// captured at scale 1, and compared pixel by pixel off the main actor. Renders
// are transient: nothing is written to the project or the website.

// MARK: - Pixels and the pure difference engine

/// RGBA, 8 bits per channel, premultiplied alpha, sRGB, rows top to bottom.
struct RenderedBitmap: Equatable, Sendable {
    let width: Int
    let height: Int
    let pixels: [UInt8]

    init(width: Int, height: Int, pixels: [UInt8]) throws {
        guard width >= 0, height >= 0, pixels.count == width * height * 4 else {
            throw RenderedComparisonError.renderFailed
        }
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// Draws `cgImage` scaled to exactly `width` × `height` over white, so
    /// both versions are compared in the same pixel grid and color space.
    init(cgImage: CGImage, width: Int, height: Int) throws {
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            throw RenderedComparisonError.renderFailed
        }
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(
                data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            context.interpolationQuality = .medium
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { throw RenderedComparisonError.renderFailed }
        self.width = width
        self.height = height
        pixels = buffer
    }

    func makeCGImage() -> CGImage? {
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}

/// One changed area in page pixels (origin top left).
struct RenderedDiffRegion: Equatable, Sendable {
    let x: Int
    let y: Int
    let width: Int
    let height: Int

    var accessibilityDescription: String {
        "top \(y)–\(y + height) px, left \(x)–\(x + width) px"
    }
}

struct RenderedDiffResult: Equatable, Sendable {
    /// The compared size: the larger of both renders in each direction.
    let width: Int
    let height: Int
    let changedPixelCount: Int
    /// At most `RenderedDiff.maximumRegions`, ordered top to bottom, then left to right.
    let regions: [RenderedDiffRegion]

    var totalPixelCount: Int { width * height }
    var changedFraction: Double {
        totalPixelCount == 0 ? 0 : Double(changedPixelCount) / Double(totalPixelCount)
    }
    /// The approved stated tolerance: 1 % of the page.
    var hasVisibleDifferences: Bool { changedFraction > RenderedDiff.visibleChangeFraction }

    var summary: String {
        if changedPixelCount == 0 { return "No visible differences." }
        guard hasVisibleDifferences else {
            return "No visible differences. At most 1 % of the page differs, within the comparison's tolerance."
        }
        let percent = max(1, Int((changedFraction * 100).rounded()))
        return "About \(percent) % of the page differs in \(regions.count) area\(regions.count == 1 ? "" : "s")."
    }
}

/// Deterministic: the same two bitmaps always give the same result.
enum RenderedDiff {
    /// A channel difference up to this is anti-aliasing, not a change.
    static let channelTolerance = 24
    static let cellSize = 32
    static let maximumRegions = 64
    static let visibleChangeFraction = 0.01

    /// Pixels outside one render (different heights or widths) count as
    /// changed. `checkpoint` runs once per row of cells (cancellation).
    static func compare(
        _ baseline: RenderedBitmap,
        _ target: RenderedBitmap,
        checkpoint: () throws -> Void = {}
    ) throws -> RenderedDiffResult {
        let width = max(baseline.width, target.width)
        let height = max(baseline.height, target.height)
        guard width > 0, height > 0 else {
            return RenderedDiffResult(width: width, height: height, changedPixelCount: 0, regions: [])
        }
        let columns = (width + cellSize - 1) / cellSize
        let rows = (height + cellSize - 1) / cellSize
        var cells = [Bool](repeating: false, count: columns * rows)
        var changed = 0
        let tolerance = channelTolerance
        try baseline.pixels.withUnsafeBufferPointer { a in
            try target.pixels.withUnsafeBufferPointer { b in
                for y in 0..<height {
                    if y % cellSize == 0 { try checkpoint() }
                    let cellRow = (y / cellSize) * columns
                    let inA = y < baseline.height
                    let inB = y < target.height
                    for x in 0..<width {
                        var same = false
                        if inA, inB, x < baseline.width, x < target.width {
                            let i = (y * baseline.width + x) * 4
                            let j = (y * target.width + x) * 4
                            same = abs(Int(a[i]) - Int(b[j])) <= tolerance
                                && abs(Int(a[i + 1]) - Int(b[j + 1])) <= tolerance
                                && abs(Int(a[i + 2]) - Int(b[j + 2])) <= tolerance
                                && abs(Int(a[i + 3]) - Int(b[j + 3])) <= tolerance
                        }
                        if !same {
                            changed += 1
                            cells[cellRow + x / cellSize] = true
                        }
                    }
                }
            }
        }
        try checkpoint()
        return RenderedDiffResult(width: width, height: height, changedPixelCount: changed,
                                  regions: regions(cells: cells, columns: columns, rows: rows, width: width, height: height))
    }

    /// Changed cells joined into connected areas; while there are more than
    /// `maximumRegions`, the grid is coarsened (2 × 2 cells become one) and
    /// joined again, so the count is bounded and the result deterministic.
    static func regions(cells: [Bool], columns: Int, rows: Int, width: Int, height: Int) -> [RenderedDiffRegion] {
        var grid = cells
        var gridColumns = columns
        var gridRows = rows
        var size = cellSize
        var found = components(grid, columns: gridColumns, rows: gridRows, size: size, width: width, height: height)
        while found.count > maximumRegions, gridColumns > 1 || gridRows > 1 {
            let coarseColumns = (gridColumns + 1) / 2
            let coarseRows = (gridRows + 1) / 2
            var coarse = [Bool](repeating: false, count: coarseColumns * coarseRows)
            for row in 0..<gridRows {
                for column in 0..<gridColumns where grid[row * gridColumns + column] {
                    coarse[(row / 2) * coarseColumns + column / 2] = true
                }
            }
            grid = coarse
            gridColumns = coarseColumns
            gridRows = coarseRows
            size *= 2
            found = components(grid, columns: gridColumns, rows: gridRows, size: size, width: width, height: height)
        }
        return found
    }

    private static func components(
        _ grid: [Bool], columns: Int, rows: Int, size: Int, width: Int, height: Int
    ) -> [RenderedDiffRegion] {
        var visited = [Bool](repeating: false, count: grid.count)
        var result: [RenderedDiffRegion] = []
        for start in grid.indices where grid[start] && !visited[start] {
            var stack = [start]
            visited[start] = true
            var minColumn = start % columns, maxColumn = start % columns
            var minRow = start / columns, maxRow = start / columns
            while let index = stack.popLast() {
                let row = index / columns, column = index % columns
                minColumn = min(minColumn, column); maxColumn = max(maxColumn, column)
                minRow = min(minRow, row); maxRow = max(maxRow, row)
                var neighbours: [Int] = []
                if column > 0 { neighbours.append(index - 1) }
                if column + 1 < columns { neighbours.append(index + 1) }
                if row > 0 { neighbours.append(index - columns) }
                if row + 1 < rows { neighbours.append(index + columns) }
                for next in neighbours where grid[next] && !visited[next] {
                    visited[next] = true
                    stack.append(next)
                }
            }
            let x = minColumn * size
            let y = minRow * size
            result.append(RenderedDiffRegion(
                x: x, y: y,
                width: min(width, (maxColumn + 1) * size) - x,
                height: min(height, (maxRow + 1) * size) - y
            ))
        }
        return result.sorted { ($0.y, $0.x) < ($1.y, $1.x) }
    }
}

enum RenderedComparisonError: Error, Equatable, LocalizedError, Sendable {
    case renderFailed
    case timedOut

    var errorDescription: String? {
        switch self {
        case .renderFailed: "The page could not be rendered for comparison. Nothing changed."
        case .timedOut: "Rendering took longer than 20 seconds and was stopped. Nothing changed."
        }
    }

    var diagnosticCategory: String {
        switch self {
        case .renderFailed: "render-failed"
        case .timedOut: "timed-out"
        }
    }
}

/// Representative viewport widths for the three product breakpoints.
enum RenderedComparisonViewport {
    /// Bounds memory: each render holds at most this many pixels (4 bytes each).
    static let maximumPixelCount = 1_280 * 8_192
    static let maximumHeight = 16_384

    static func width(for breakpoint: ResponsiveBreakpoint) -> Int {
        switch breakpoint {
        case .desktop: 1_280
        case .tablet: 768
        case .mobile: 390
        }
    }

    static func maximumHeight(forWidth width: Int) -> Int {
        max(1, min(maximumHeight, maximumPixelCount / max(1, width)))
    }
}

// MARK: - Building one version

/// One version's website files, kept in memory, and the page to open.
struct RenderedSite: Equatable, Sendable {
    let files: [String: Data]
    let entryPath: String
}

enum RenderedSideOutcome: Equatable, Sendable {
    case site(RenderedSite)
    case unavailable(String)
}

enum RenderedSitePreparation {
    /// Off the main actor. Resources come from the current package (unused
    /// files are kept, OD-101), each version with its own document's fonts,
    /// collections and languages. A collection template opens its first
    /// published item page, as Preview does.
    static func prepare(
        _ document: CanonicalDocument,
        versionName: String,
        pageID: PageID,
        localeID: SiteLocaleID?,
        package: ProjectPackage
    ) -> RenderedSideOutcome {
        guard let page = document.pages.first(where: { $0.id == pageID }) else {
            return .unavailable("This page does not exist in \u{201C}\(versionName)\u{201D}.")
        }
        let compilation = StaticBuildCompiler.compile(
            document: document, profileSelection: LocalBuildProfileSelection(profile: .development),
            package: package, includesCustomCode: false
        )
        guard let plan = compilation.plan else {
            let failure = compilation.findings.first(where: { $0.severity == .error })
            // Review R1-F10 (E3 design OD-050b): name a version image whose file is gone.
            if failure?.code == "resource-snapshot-invalid" {
                return .unavailable("\u{201C}\(versionName)\u{201D} uses an image that is no longer in the project.")
            }
            let reason = failure?.explanation ?? "The website could not be built."
            return .unavailable("\u{201C}\(versionName)\u{201D} could not be rendered: \(reason)")
        }
        let path: String
        do { path = try WebsitePreviewEntry.path(for: page, document: document, plan: plan) }
        catch { return .unavailable("\u{201C}\(versionName)\u{201D} has no website page for this page.") }
        var entry = path
        if let localeID,
           let pass = SiteLanguageOutput.passes(document).first(where: { $0.localeID == localeID }), !pass.isDefault {
            let localized = pass.pathPrefix + path
            guard plan.files.contains(where: { $0.path == localized }) else {
                return .unavailable("\u{201C}\(versionName)\u{201D} has no \(pass.language) version of this page.")
            }
            entry = localized
        }
        var files: [String: Data] = [:]
        for file in plan.files { files[file.path] = Data(file.contents.utf8) }
        for file in plan.binaryFiles { files[file.path] = file.contents }
        return .site(RenderedSite(files: files, entryPath: entry))
    }
}

// MARK: - Rendering (WebKit, main actor)

struct RenderedCapture: Equatable, Sendable {
    let bitmap: RenderedBitmap
    /// The page is taller than the bounded capture height.
    let isTruncated: Bool
}

/// Renders one in-memory site page in an off-screen WebKit view: a private
/// non-persistent data store, page scripts off, only `siteforge-compare:`
/// navigation, and a style that stops animations and transitions so two
/// renders of the same page are identical.
@MainActor
final class RenderedPageRenderer: NSObject, WKNavigationDelegate, WKURLSchemeHandler {
    static let scheme = "siteforge-compare"
    static let host = "site"
    static let timeoutSeconds: TimeInterval = 20
    static let viewportHeight = 900
    static let stabilizingStyle =
        "<style>*,*::before,*::after{animation:none!important;transition:none!important;caret-color:transparent!important;scroll-behavior:auto!important}</style>"

    private enum LoadState { case loading, finished, failed }
    private var files: [String: Data] = [:]
    private var loadState = LoadState.loading

    func render(_ site: RenderedSite, width: Int, maximumHeight: Int) async throws -> RenderedCapture {
        files = site.files
        loadState = .loading
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.setURLSchemeHandler(self, forURLScheme: Self.scheme)
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.suppressesIncrementalRendering = true
        let frame = NSRect(x: 0, y: 0, width: width, height: Self.viewportHeight)
        let webView = WKWebView(frame: frame, configuration: configuration)
        webView.navigationDelegate = self
        // Hosted in a window that is never shown, so WebKit lays out and paints.
        let window = NSWindow(contentRect: NSRect(x: -20_000, y: -20_000, width: width, height: Self.viewportHeight),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let container = NSView(frame: frame)
        container.addSubview(webView)
        window.contentView = container
        defer {
            webView.stopLoading()
            webView.navigationDelegate = nil
            webView.removeFromSuperview()
            window.close()
            files = [:]
        }
        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = Self.host
        components.path = "/" + site.entryPath
        guard let url = components.url else { throw RenderedComparisonError.renderFailed }
        webView.load(URLRequest(url: url))
        // Review R1-F3: one deadline for loading and readiness, as the message says.
        let deadline = Date().addingTimeInterval(Self.timeoutSeconds)
        try await waitUntilLoaded(until: deadline)
        try await waitUntilReady(webView, until: deadline)
        let measured = try await evaluateNumber(
            "Math.ceil(Math.max(document.documentElement.scrollHeight, document.body ? document.body.scrollHeight : 0))",
            in: webView
        )
        let contentHeight = max(1, Int(measured))
        let height = min(contentHeight, maximumHeight)
        webView.setFrameSize(NSSize(width: width, height: height))
        // Let layout settle at the capture size.
        try await Task.sleep(for: .milliseconds(150))
        let bitmap = try await snapshot(webView, width: width, height: height)
        return RenderedCapture(bitmap: bitmap, isTruncated: contentHeight > maximumHeight)
    }

    private func waitUntilLoaded(until deadline: Date) async throws {
        while loadState == .loading {
            try Task.checkCancellation()
            guard Date() < deadline else { throw RenderedComparisonError.timedOut }
            try await Task.sleep(for: .milliseconds(50))
        }
        guard loadState == .finished else { throw RenderedComparisonError.renderFailed }
    }

    /// The document and its web fonts have finished loading.
    private func waitUntilReady(_ webView: WKWebView, until deadline: Date) async throws {
        while true {
            try Task.checkCancellation()
            let ready = try await evaluateNumber(
                "(document.readyState === 'complete' && (!document.fonts || document.fonts.status === 'loaded')) ? 1 : 0",
                in: webView
            )
            if ready == 1 { return }
            guard Date() < deadline else { throw RenderedComparisonError.timedOut }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    /// App-evaluated script (page scripts stay off).
    private func evaluateNumber(_ script: String, in webView: WKWebView) async throws -> Double {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Double, Error>) in
            webView.evaluateJavaScript(script) { value, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let number = value as? NSNumber {
                    continuation.resume(returning: number.doubleValue)
                } else {
                    continuation.resume(throwing: RenderedComparisonError.renderFailed)
                }
            }
        }
    }

    private func snapshot(_ webView: WKWebView, width: Int, height: Int) async throws -> RenderedBitmap {
        let configuration = WKSnapshotConfiguration()
        configuration.rect = CGRect(x: 0, y: 0, width: width, height: height)
        configuration.snapshotWidth = NSNumber(value: width)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<RenderedBitmap, Error>) in
            webView.takeSnapshot(with: configuration) { image, error in
                guard let image, let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                    continuation.resume(throwing: error ?? RenderedComparisonError.renderFailed)
                    return
                }
                continuation.resume(with: Result { try RenderedBitmap(cgImage: cgImage, width: width, height: height) })
            }
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { loadState = .finished }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { loadState = .failed }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        loadState = .failed
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        decisionHandler(navigationAction.request.url?.scheme == Self.scheme ? .allow : .cancel)
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url, url.host == Self.host else {
            urlSchemeTask.didFailWithError(URLError(.resourceUnavailable))
            return
        }
        var path = url.path
        if path.hasPrefix("/") { path.removeFirst() }
        if path.isEmpty || path.hasSuffix("/") { path += "index.html" }
        guard var data = files[path] else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let type = Self.mimeType(for: path)
        if type == "text/html" { data = Self.stabilized(data) }
        urlSchemeTask.didReceive(URLResponse(url: url, mimeType: type, expectedContentLength: data.count,
                                             textEncodingName: type.hasPrefix("text/") ? "utf-8" : nil))
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {}

    static func mimeType(for path: String) -> String {
        switch (path as NSString).pathExtension.lowercased() {
        case "html", "htm": "text/html"
        case "css": "text/css"
        case "js", "mjs": "text/javascript"
        case "json", "webmanifest": "application/json"
        case "xml": "application/xml"
        case "txt": "text/plain"
        case "svg": "image/svg+xml"
        case "png": "image/png"
        case "jpg", "jpeg": "image/jpeg"
        case "gif": "image/gif"
        case "webp": "image/webp"
        case "woff2": "font/woff2"
        case "ttf": "font/ttf"
        case "mp4", "m4v": "video/mp4"
        case "webm": "video/webm"
        case "mp3": "audio/mpeg"
        case "m4a": "audio/mp4"
        case "ogg", "oga": "audio/ogg"
        case "wav": "audio/wav"
        case "vtt": "text/vtt"
        default: "application/octet-stream"
        }
    }

    /// Inserts the stabilizing style before `</head>` (or at the start).
    static func stabilized(_ html: Data) -> Data {
        guard var text = String(data: html, encoding: .utf8) else { return html }
        if let range = text.range(of: "</head>", options: .caseInsensitive) {
            text.insert(contentsOf: stabilizingStyle, at: range.lowerBound)
        } else {
            text = stabilizingStyle + text
        }
        return Data(text.utf8)
    }
}

// MARK: - Model

enum RenderedComparisonViewMode: String, CaseIterable, Identifiable, Sendable {
    case sideBySide, overlay, differences
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sideBySide: "Side by Side"
        case .overlay: "Overlay"
        case .differences: "Differences"
        }
    }
}

struct RenderedComparisonSide: Equatable, Sendable {
    let name: String
    let capture: RenderedCapture?
    /// Why there is no render, or that it was cut at the maximum height.
    let message: String?
}

struct RenderedComparisonOutcome: Equatable, Sendable {
    let baseline: RenderedComparisonSide
    let target: RenderedComparisonSide
    /// nil when one side has no render (the page is missing or not built).
    let diff: RenderedDiffResult?

    var summary: String {
        diff?.summary ?? "These versions can't be compared visually for this page."
    }
}

/// SF-1306-008: value-free.
struct RenderedComparisonDiagnosticRecord: Equatable, Sendable {
    let requirementID: String
    let durationNanoseconds: UInt64
    let breakpoint: String
    let changedPermille: Int?
    let regionCount: Int?
    let result: ProjectPackageDiagnosticResult
    let failureCategory: String?
}

/// One visual run at a time with the Compare Versions generation rules:
/// changing the page, breakpoint, language or either version discards the
/// shown images and cancels a run still rendering them.
@MainActor
final class RenderedComparisonModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case rendering
        case ready(RenderedComparisonOutcome)
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var status = ""
    @Published var pageID: PageID? = nil { didSet { if oldValue != pageID { discard() } } }
    @Published var breakpoint: ResponsiveBreakpoint = .desktop { didSet { if oldValue != breakpoint { discard() } } }
    @Published var localeID: SiteLocaleID? = nil { didSet { if oldValue != localeID { discard() } } }
    @Published var mode: RenderedComparisonViewMode = .sideBySide
    @Published var overlayOpacity = 0.5
    @Published private(set) var baselineImage: NSImage? = nil
    @Published private(set) var targetImage: NSImage? = nil
    private(set) var baselineID: ProjectSnapshotID? = nil
    private(set) var targetID: ProjectSnapshotID? = nil

    let lifecycle: DocumentLifecycleController
    private let announcer: AccessibilityAnnouncementPoster
    private var task: Task<Void, Never>?
    private var generation = 0
    private(set) var diagnostics = BoundedDiagnosticBuffer<RenderedComparisonDiagnosticRecord>()
    var diagnosticRecords: [RenderedComparisonDiagnosticRecord] { diagnostics.snapshot() }

    init(
        lifecycle: DocumentLifecycleController,
        baseline: ProjectSnapshotID?,
        target: ProjectSnapshotID?,
        pageID: PageID?,
        breakpoint: ResponsiveBreakpoint,
        announcer: AccessibilityAnnouncementPoster = .native
    ) {
        self.lifecycle = lifecycle
        self.announcer = announcer
        baselineID = baseline
        targetID = target
        self.breakpoint = breakpoint
        let pages = lifecycle.session.document.pages.filter { $0.role.isWebsiteRoute }
        self.pageID = pages.contains(where: { $0.id == pageID }) ? pageID : pages.first?.id
    }

    /// Pages the website writes, in the Pages sidebar order.
    var pages: [DocumentPage] { lifecycle.session.document.pages.filter { $0.role.isWebsiteRoute } }
    var locales: [SiteLocale] { lifecycle.session.document.localization?.locales ?? [] }
    var readyOutcome: RenderedComparisonOutcome? {
        if case .ready(let outcome) = phase { return outcome }
        return nil
    }

    func setVersions(baseline: ProjectSnapshotID?, target: ProjectSnapshotID?) {
        guard baseline != baselineID || target != targetID else { return }
        baselineID = baseline
        targetID = target
        discard()
    }

    func render() {
        cancel(silently: true)
        guard let pageID else {
            phase = .failed("Choose a page to compare.")
            post("Choose a page to compare.")
            return
        }
        guard baselineID != targetID else {
            phase = .failed(ProjectComparisonError.sameSource.localizedDescription)
            post(ProjectComparisonError.sameSource.localizedDescription)
            return
        }
        generation += 1
        let requestGeneration = generation
        let package = lifecycle.staticBuildResourceSnapshot()
        let head = lifecycle.session.document
        let baseline = baselineID
        let target = targetID
        let localeID = self.localeID
        let breakpoint = self.breakpoint
        let width = RenderedComparisonViewport.width(for: breakpoint)
        let maximumHeight = RenderedComparisonViewport.maximumHeight(forWidth: width)
        let started = ContinuousClock.now
        phase = .rendering
        status = "Rendering both versions…"
        task = Task { [weak self] in
            do {
                let pair = try await RenderedComparisonModel.prepare(
                    baseline: baseline, target: target, head: head, package: package, pageID: pageID, localeID: localeID)
                let left = try await RenderedComparisonModel.capture(pair.baseline, name: pair.baselineName,
                                                                     width: width, maximumHeight: maximumHeight)
                let right = try await RenderedComparisonModel.capture(pair.target, name: pair.targetName,
                                                                      width: width, maximumHeight: maximumHeight)
                let diff = try await RenderedComparisonModel.difference(left.capture?.bitmap, right.capture?.bitmap)
                self?.finish(RenderedComparisonOutcome(baseline: left, target: right, diff: diff),
                             generation: requestGeneration, breakpoint: breakpoint, started: started)
            } catch is CancellationError {
                self?.finishCancelled(generation: requestGeneration, breakpoint: breakpoint, started: started)
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? "The versions could not be rendered. Nothing changed."
                let category = (error as? RenderedComparisonError)?.diagnosticCategory
                    ?? (error as? ProjectSnapshotError)?.diagnosticCategory ?? "render"
                self?.finishFailure(message, category: category, generation: requestGeneration,
                                    breakpoint: breakpoint, started: started)
            }
        }
    }

    func cancel() { cancel(silently: false) }

    private struct PreparedPair: Sendable {
        let baselineName: String
        let targetName: String
        let baseline: RenderedSideOutcome
        let target: RenderedSideOutcome
    }

    /// Off the main actor: read both versions and build both sites.
    nonisolated private static func prepare(
        baseline: ProjectSnapshotID?, target: ProjectSnapshotID?, head: CanonicalDocument,
        package: ProjectPackage, pageID: PageID, localeID: SiteLocaleID?
    ) async throws -> PreparedPair {
        let work = Task.detached(priority: .userInitiated) { () throws -> PreparedPair in
            let checkpoint: () throws -> Void = { try Task.checkCancellation() }
            let old = try ProjectComparisonSource.resolve(baseline, head: head, package: package, checkpoint: checkpoint)
            let new = try ProjectComparisonSource.resolve(target, head: head, package: package, checkpoint: checkpoint)
            try Task.checkCancellation()
            let left = RenderedSitePreparation.prepare(old.document, versionName: old.name, pageID: pageID,
                                                       localeID: localeID, package: package)
            try Task.checkCancellation()
            let right = RenderedSitePreparation.prepare(new.document, versionName: new.name, pageID: pageID,
                                                        localeID: localeID, package: package)
            try Task.checkCancellation()
            return PreparedPair(baselineName: old.name, targetName: new.name, baseline: left, target: right)
        }
        return try await withTaskCancellationHandler {
            try await work.value
        } onCancel: {
            work.cancel()
        }
    }

    private static func capture(
        _ outcome: RenderedSideOutcome, name: String, width: Int, maximumHeight: Int
    ) async throws -> RenderedComparisonSide {
        switch outcome {
        case .unavailable(let message):
            return RenderedComparisonSide(name: name, capture: nil, message: message)
        case .site(let site):
            let renderer = RenderedPageRenderer()
            let capture = try await renderer.render(site, width: width, maximumHeight: maximumHeight)
            return RenderedComparisonSide(
                name: name, capture: capture,
                message: capture.isTruncated ? "Only the top \(maximumHeight) px of this page are compared." : nil
            )
        }
    }

    nonisolated private static func difference(
        _ baseline: RenderedBitmap?, _ target: RenderedBitmap?
    ) async throws -> RenderedDiffResult? {
        guard let baseline, let target else { return nil }
        let work = Task.detached(priority: .userInitiated) { () throws -> RenderedDiffResult in
            try RenderedDiff.compare(baseline, target, checkpoint: { try Task.checkCancellation() })
        }
        return try await withTaskCancellationHandler {
            try await work.value
        } onCancel: {
            work.cancel()
        }
    }

    private func discard() {
        let hadResult = phase != .idle
        cancel(silently: true)
        guard hadResult else { return }
        phase = .idle
        baselineImage = nil
        targetImage = nil
        status = ""
        announcer.post("The visual comparison was cleared because you changed what to compare. Choose Render to render it again.")
    }

    private func cancel(silently: Bool) {
        guard let running = task else { return }
        running.cancel()
        task = nil
        generation += 1
        guard phase == .rendering else { return }
        phase = .idle
        if silently { status = "" } else { post("Visual comparison cancelled. Nothing changed.") }
    }

    private func finish(_ outcome: RenderedComparisonOutcome, generation finished: Int,
                        breakpoint: ResponsiveBreakpoint, started: ContinuousClock.Instant) {
        guard finished == generation else { return }
        task = nil
        baselineImage = Self.image(outcome.baseline.capture?.bitmap)
        targetImage = Self.image(outcome.target.capture?.bitmap)
        phase = .ready(outcome)
        record(started: started, breakpoint: breakpoint, diff: outcome.diff, failure: nil)
        post(outcome.summary)
    }

    private func finishCancelled(generation finished: Int, breakpoint: ResponsiveBreakpoint, started: ContinuousClock.Instant) {
        record(started: started, breakpoint: breakpoint, diff: nil, failure: "cancelled")
        guard finished == generation else { return }
        task = nil
        phase = .idle
        status = ""
    }

    private func finishFailure(_ message: String, category: String, generation finished: Int,
                               breakpoint: ResponsiveBreakpoint, started: ContinuousClock.Instant) {
        guard finished == generation else { return }
        task = nil
        phase = .failed(message)
        record(started: started, breakpoint: breakpoint, diff: nil, failure: category)
        post(message)
    }

    private static func image(_ bitmap: RenderedBitmap?) -> NSImage? {
        guard let bitmap, let cgImage = bitmap.makeCGImage() else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: bitmap.width, height: bitmap.height))
    }

    private func record(started: ContinuousClock.Instant, breakpoint: ResponsiveBreakpoint,
                        diff: RenderedDiffResult?, failure: String?) {
        let elapsed = started.duration(to: .now).components
        let nanoseconds = UInt64(max(0, elapsed.seconds)) * 1_000_000_000
            + UInt64(max(0, elapsed.attoseconds / 1_000_000_000))
        diagnostics.append(RenderedComparisonDiagnosticRecord(
            requirementID: "SF-1306-008", durationNanoseconds: nanoseconds, breakpoint: breakpoint.rawValue,
            changedPermille: diff.map { Int(($0.changedFraction * 1_000).rounded()) },
            regionCount: diff?.regions.count,
            result: failure == nil ? .success : .failure, failureCategory: failure
        ))
    }

    private func post(_ message: String) {
        status = message
        announcer.post(message)
    }
}

// MARK: - Visual pane (embedded in Compare Versions by lane E1U)

/// The Visual view of Compare Versions (flag `versions.rendered-compare`).
/// The sheet passes the two chosen versions; nil is the current document.
struct RenderedComparisonPane: View {
    @StateObject private var model: RenderedComparisonModel
    private let baseline: ProjectSnapshotID?
    private let target: ProjectSnapshotID?

    init(lifecycle: DocumentLifecycleController, baseline: ProjectSnapshotID?, target: ProjectSnapshotID?,
         initialPageID: PageID?, initialBreakpoint: ResponsiveBreakpoint) {
        self.baseline = baseline
        self.target = target
        _model = StateObject(wrappedValue: RenderedComparisonModel(
            lifecycle: lifecycle, baseline: baseline, target: target,
            pageID: initialPageID, breakpoint: initialBreakpoint))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RenderedComparisonControls(model: model)
            RenderedComparisonResults(model: model)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: [baseline, target]) { _, versions in
            model.setVersions(baseline: versions[0], target: versions[1])
        }
        .onDisappear { model.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Visual comparison")
        .accessibilityIdentifier("comparison.visual")
    }
}

private struct RenderedComparisonControls: View {
    @ObservedObject var model: RenderedComparisonModel

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Picker("Page", selection: $model.pageID) {
                ForEach(model.pages) { page in
                    Text(page.name).tag(PageID?.some(page.id))
                }
            }
            .frame(maxWidth: 220)
            .accessibilityIdentifier("comparison.visual.page")
            Picker("Breakpoint", selection: $model.breakpoint) {
                ForEach(ResponsiveBreakpoint.allCases, id: \.self) { breakpoint in
                    Text("\(breakpoint.title) (\(RenderedComparisonViewport.width(for: breakpoint)) px)").tag(breakpoint)
                }
            }
            .frame(maxWidth: 220)
            .accessibilityIdentifier("comparison.visual.breakpoint")
            if model.locales.count > 1 {
                Picker("Language", selection: $model.localeID) {
                    Text("Default language").tag(SiteLocaleID?.none)
                    ForEach(model.locales) { locale in
                        Text(locale.name).tag(SiteLocaleID?.some(locale.id))
                    }
                }
                .frame(maxWidth: 200)
                .accessibilityIdentifier("comparison.visual.language")
            }
            Spacer(minLength: 0)
            if model.phase == .rendering {
                ProgressView().controlSize(.small).accessibilityLabel("Rendering")
                Button("Cancel") { model.cancel() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("comparison.visual.cancel")
            } else {
                Button("Render") { model.render() }
                    .disabled(model.pageID == nil || model.baselineID == model.targetID)
                    .help("Render this page of both versions and compare them")
                    .accessibilityIdentifier("comparison.visual.render")
            }
        }
    }
}

private struct RenderedComparisonResults: View {
    @ObservedObject var model: RenderedComparisonModel

    var body: some View {
        switch model.phase {
        case .idle:
            Text("Choose a page, a breakpoint and a language, then choose Render. Both versions are built like Local Preview, with page scripts and animations off; differences under 1 % of the page are not reported.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("comparison.visual.idle")
        case .rendering:
            Text(model.status).foregroundStyle(.secondary)
                .accessibilityIdentifier("comparison.visual.status")
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("comparison.visual.failure")
        case .ready(let outcome):
            RenderedComparisonReady(model: model, outcome: outcome)
        }
    }
}

private struct RenderedComparisonReady: View {
    @ObservedObject var model: RenderedComparisonModel
    let outcome: RenderedComparisonOutcome

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Text(outcome.summary)
                    .font(.callout.weight(.semibold))
                    .accessibilityIdentifier("comparison.visual.summary")
                Spacer(minLength: 0)
                Picker("View", selection: $model.mode) {
                    ForEach(RenderedComparisonViewMode.allCases) { mode in Text(mode.title).tag(mode) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 320)
                .accessibilityIdentifier("comparison.visual.mode")
            }
            if model.mode == .overlay {
                Slider(value: $model.overlayOpacity, in: 0...1) { Text("Compared version opacity") }
                    .frame(maxWidth: 320)
                    .accessibilityIdentifier("comparison.visual.opacity")
            }
            ScrollView {
                RenderedComparisonCanvas(model: model, outcome: outcome)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            if let diff = outcome.diff, diff.hasVisibleDifferences {
                RenderedComparisonAreaList(diff: diff)
            }
        }
    }
}

private struct RenderedComparisonCanvas: View {
    @ObservedObject var model: RenderedComparisonModel
    let outcome: RenderedComparisonOutcome

    var body: some View {
        switch model.mode {
        case .sideBySide:
            HStack(alignment: .top, spacing: 12) {
                RenderedComparisonColumn(side: outcome.baseline, image: model.baselineImage)
                    .accessibilityIdentifier("comparison.visual.baseline")
                RenderedComparisonColumn(side: outcome.target, image: model.targetImage)
                    .accessibilityIdentifier("comparison.visual.target")
            }
        case .overlay:
            if let baseline = model.baselineImage, let target = model.targetImage {
                ZStack(alignment: .topLeading) {
                    Image(nsImage: baseline).resizable().aspectRatio(contentMode: .fit)
                    Image(nsImage: target).resizable().aspectRatio(contentMode: .fit).opacity(model.overlayOpacity)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(outcome.target.name) over \(outcome.baseline.name)")
                .accessibilityIdentifier("comparison.visual.overlay")
            } else {
                RenderedComparisonColumn(side: outcome.baseline.capture == nil ? outcome.baseline : outcome.target,
                                         image: nil)
            }
        case .differences:
            if let target = model.targetImage, let diff = outcome.diff {
                Image(nsImage: target).resizable().aspectRatio(contentMode: .fit)
                    .overlay(alignment: .topLeading) { RenderedComparisonHighlights(diff: diff) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(outcome.target.name) with \(diff.regions.count) changed areas marked")
                    .accessibilityIdentifier("comparison.visual.differences")
            } else {
                RenderedComparisonColumn(side: outcome.baseline.capture == nil ? outcome.baseline : outcome.target,
                                         image: nil)
            }
        }
    }
}

private struct RenderedComparisonColumn: View {
    let side: RenderedComparisonSide
    let image: NSImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(side.name).font(.caption.weight(.semibold))
            if let message = side.message {
                Text(message).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
                    .accessibilityLabel("Rendered page of \(side.name)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
    }
}

private struct RenderedComparisonHighlights: View {
    let diff: RenderedDiffResult

    var body: some View {
        GeometryReader { proxy in
            let scale = diff.width > 0 ? proxy.size.width / CGFloat(diff.width) : 1
            ForEach(Array(diff.regions.enumerated()), id: \.offset) { _, region in
                Rectangle()
                    .stroke(Color(nsColor: .systemRed), lineWidth: 2)
                    .frame(width: max(2, CGFloat(region.width) * scale), height: max(2, CGFloat(region.height) * scale))
                    .position(x: (CGFloat(region.x) + CGFloat(region.width) / 2) * scale,
                              y: (CGFloat(region.y) + CGFloat(region.height) / 2) * scale)
            }
        }
        .accessibilityHidden(true)
    }
}

/// VoiceOver reads the changed areas as a focusable list.
private struct RenderedComparisonAreaList: View {
    let diff: RenderedDiffResult

    var body: some View {
        DisclosureGroup("Changed areas (\(diff.regions.count))") {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(diff.regions.enumerated()), id: \.offset) { index, region in
                    Text("Area \(index + 1): \(region.accessibilityDescription)")
                        .font(.caption)
                        .accessibilityIdentifier("comparison.visual.area.\(index + 1)")
                }
            }
        }
        .accessibilityIdentifier("comparison.visual.areas")
    }
}
