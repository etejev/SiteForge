import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import SiteForge

/// OD-130 (ADR-0170), SF-0309: staged Import Assets — files and folders are
/// read by the existing importers with their refusal and limit rules,
/// duplicates and capacity are projected over the batch, and the included
/// items commit as one undoable change.
@MainActor
final class AssetImportStagingTests: XCTestCase {
    private var fixtures: [ApplicationOwnedTestFixture] = []

    override func tearDownWithError() throws {
        for fixture in fixtures.reversed() { try fixture.cleanup() }
        fixtures.removeAll()
        try super.tearDownWithError()
    }

    private func importFixtureFolder(_ name: String) throws -> URL {
        let fixture = try ApplicationOwnedTestFixture.create(name)
        fixtures.append(fixture)
        return fixture.url
    }

    private func importPNG(red: CGFloat) throws -> Data {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 8,
                                              space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: red, green: 0.2, blue: 0.3, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        let image = try XCTUnwrap(context.makeImage())
        let output = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return output as Data
    }

    private func writeImportFile(_ data: Data, _ relativePath: String, in folder: URL) throws -> URL {
        let url = folder.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }

    private let importSVG = Data(##"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16"><path d="M0 0h16v16z" fill="#000000"/></svg>"##.utf8)
    private let importCaptions = Data("WEBVTT\n\n00:00.000 --> 00:01.000\nHello\n".utf8)
    private let emptyImportCapacity = AssetImportCapacity(images: 0, fonts: 0, media: 0, resources: 0, resourceBytes: 0)

    /// An intact 48-byte WOFF2 header whose tables Core Text can't read.
    private var unreadableWOFF2: Data {
        var bytes = [UInt8](repeating: 0, count: 48)
        bytes.replaceSubrange(0..<4, with: [0x77, 0x4F, 0x46, 0x32])
        bytes[11] = 48
        bytes[13] = 1
        return Data(bytes)
    }

    func testStagingClassifiesRefusesAndMarksDuplicatesWithTheExistingImporterRules() async throws {
        let folder = try importFixtureFolder("asset-import-kinds")
        let red = try importPNG(red: 0.9)
        let first = try writeImportFile(red, "hero.png", in: folder)
        let copy = try writeImportFile(red, "hero copy.png", in: folder)
        let other = try writeImportFile(try importPNG(red: 0.1), "other.png", in: folder)
        let icon = try writeImportFile(importSVG, "icon.svg", in: folder)
        let captions = try writeImportFile(importCaptions, "captions.vtt", in: folder)
        let woff2 = try writeImportFile(unreadableWOFF2, "broken.woff2", in: folder)
        let notes = try writeImportFile(Data("just text".utf8), "notes.txt", in: folder)
        let large = try writeImportFile(Data(count: ProjectResourceIndex.maximumResourceBytes + 1), "large.mp4", in: folder)

        var document = DocumentSession().document
        let existing = try await ImageImportWorker().prepare(url: other)
        document.imageAssets = [existing.asset]
        let capacity = AssetImportCapacity(images: 1, fonts: 0, media: 0, resources: 1, resourceBytes: existing.data.count)
        let plan = try await AssetImportStager.stage(
            [first, copy, other, icon, captions, woff2, notes, large], against: document, capacity: capacity)

        XCTAssertEqual(plan.items.map(\.displayName),
                       ["hero.png", "hero copy.png", "other.png", "icon.svg", "captions.vtt", "broken.woff2", "notes.txt", "large.mp4"],
                       "File names only, in the chosen order")
        let statuses = plan.statuses
        XCTAssertEqual(statuses[0], .ready)
        XCTAssertEqual(plan.items[0].kind, .image)
        XCTAssertEqual(statuses[1], .duplicateInBatch("hero.png"))
        XCTAssertEqual(statuses[2], .duplicateInProject(existing.asset.displayName))
        XCTAssertEqual(statuses[3], .ready)
        XCTAssertEqual(plan.items[3].kind, .svg)
        XCTAssertEqual(statuses[4], .ready)
        XCTAssertEqual(plan.items[4].kind, .captions)
        XCTAssertEqual(statuses[5], .refused(FontImportError.unreadableWOFF2.errorDescription ?? ""), "OD-060 message")
        XCTAssertEqual(statuses[6], .refused(AssetImportStager.unsupportedMessage))
        XCTAssertNil(plan.items[6].kind)
        XCTAssertEqual(statuses[7], .refused(MediaImportError.tooLarge.errorDescription ?? ""), "OD-100 16 MB rule")
        XCTAssertTrue(plan.items.filter { $0.assessment != .ready }.allSatisfy { $0.payload == nil && !$0.include },
                      "Skipped and refused files hold no bytes and are not selected")
        XCTAssertEqual(plan.importableCount, 3)
        XCTAssertEqual(plan.summary, "3 ready · 2 duplicates skipped · 3 refused")
        XCTAssertEqual(plan.documentID, document.id)
        XCTAssertEqual(plan.revision, document.revision)
    }

    func testFoldersBecomeAssetFoldersSkipHiddenFilesAndLinksAndAreBounded() async throws {
        let root = try importFixtureFolder("asset-import-folders")
        let photos = root.appendingPathComponent("Photos", isDirectory: true)
        let red = try importPNG(red: 0.5)
        _ = try writeImportFile(red, "Team/alice.png", in: photos)
        _ = try writeImportFile(try importPNG(red: 0.6), "cover.png", in: photos)
        _ = try writeImportFile(red, ".hidden.png", in: photos)
        try FileManager.default.createSymbolicLink(at: photos.appendingPathComponent("linked.png"),
                                                   withDestinationURL: photos.appendingPathComponent("cover.png"))
        var deep = "a"
        for level in 1...9 { deep += "/l\(level)" }
        _ = try writeImportFile(red, deep + "/too-deep.png", in: photos)

        let expanded = try AssetImportEnumerator.sources(from: [photos])
        XCTAssertEqual(expanded.sources.map(\.displayName), ["alice.png", "cover.png"],
                       "Hidden files, links and files deeper than 8 levels are not read")
        XCTAssertEqual(expanded.sources.map(\.folderPath), ["Photos/Team", "Photos"])

        let document = DocumentSession().document
        let plan = try await AssetImportStager.stage([photos], against: document, capacity: emptyImportCapacity)
        XCTAssertEqual(plan.items.map(\.folderPath), ["Photos/Team", "Photos"])
        let commit = try plan.commit(against: document)
        XCTAssertEqual(commit.imageAssetIDs.count, 2)

        let many = try importFixtureFolder("asset-import-many")
        for number in 0..<(AssetImportPlan.maximumFiles + 2) {
            _ = try writeImportFile(Data("\(number)".utf8), String(format: "file-%04d.txt", number), in: many)
        }
        let bounded = try AssetImportEnumerator.sources(from: [many])
        XCTAssertEqual(bounded.sources.count, AssetImportPlan.maximumFiles)
        XCTAssertEqual(bounded.skipped, 2)
        XCTAssertEqual(bounded.sources.first?.displayName, "file-0000.txt", "Ordered by relative path")

        XCTAssertEqual(AssetImportEnumerator.folderPath(["Photos", "Team", "a", "b", "c"]), "Photos/Team/a/b")
        XCTAssertEqual(AssetImportEnumerator.folderPath([String(repeating: "x", count: 60)]), String(repeating: "x", count: 40))
        XCTAssertNil(AssetImportEnumerator.folderPath(["..", " "]))
        // Review R2-F9: a name that grows past 40 bytes when precomposed (U+0958 → U+0915 U+093C)
        // is shortened in that form; the folder is kept instead of dropped.
        XCTAssertEqual(AssetImportEnumerator.folderPath(["Photos", String(repeating: "\u{0958}", count: 13)]),
                       "Photos/" + String(repeating: "\u{0915}\u{093C}", count: 6))
    }

    func testCapacityIsProjectedOverTheIncludedItemsInOrder() throws {
        func importedImage(_ seed: UInt8) -> AssetImportItem {
            let bytes = Data([seed, 1, 2, 3])
            let descriptor = ProjectResourceDescriptor(id: ResourceID(), filename: "image-\(seed).png", mediaType: "image/png",
                                                       byteCount: bytes.count, sha256: ProjectResourceStore.digest(bytes))
            let asset = ImageAsset(resourceID: descriptor.id, displayName: "Image \(seed)", originalFilename: descriptor.filename,
                                   format: .png, pixelWidth: 1, pixelHeight: 1, byteCount: bytes.count, contentHash: descriptor.sha256)
            return AssetImportItem(id: UUID(), displayName: descriptor.filename, kind: .image, byteCount: bytes.count,
                                   assessment: .ready, include: true,
                                   payload: .image(PreparedImageImport(asset: asset, descriptor: descriptor, data: bytes)),
                                   folderPath: nil, fontRights: nil, failureCategory: nil)
        }
        let nearlyFull = AssetImportCapacity(images: ImageAsset.maximumAssetCount - 1, fonts: 0, media: 0,
                                             resources: ImageAsset.maximumAssetCount - 1, resourceBytes: 0)
        var items = [importedImage(1), importedImage(2)]
        let statuses = AssetImportPlan.resolve(items, capacity: nearlyFull)
        XCTAssertEqual(statuses[0], .ready)
        if case .overCapacity = statuses[1] {} else { XCTFail("The 2,001st image is over the project limit") }
        items[0].include = false
        XCTAssertEqual(AssetImportPlan.resolve(items, capacity: nearlyFull), [.ready, .ready],
                       "Excluding an item frees its place for the next one")
    }

    func testCommitIsOneUndoableChangeAndIsRefusedWhenStaleOrEmpty() async throws {
        let folder = try importFixtureFolder("asset-import-commit")
        let png = try writeImportFile(try importPNG(red: 0.3), "Photos/hero.png", in: folder)
        let captions = try writeImportFile(importCaptions, "captions.vtt", in: folder)
        let controller = DocumentLifecycleController(session: DocumentSession(),
                                                     recoveryDirectory: try importFixtureFolder("asset-import-recovery"))
        let start = controller.session.document
        let capacity = AssetImportCapacity(document: start, package: controller.staticBuildResourceSnapshot())
        var plan = try await AssetImportStager.stage([png, captions], against: start, capacity: capacity)
        XCTAssertEqual(plan.importableCount, 2)

        var nothing = plan
        for index in nothing.items.indices { nothing.items[index].include = false }
        XCTAssertThrowsError(try nothing.commit(against: start)) {
            XCTAssertEqual($0 as? AssetImportError, .nothingToImport)
        }

        let commit = try plan.commit(against: start)
        XCTAssertEqual(commit.importedCount, 2)
        XCTAssertEqual(commit.undoLabel, "Import 2 Assets")
        try controller.installingProjectResources(commit.resources) {
            _ = try controller.session.execute(commit.command, label: commit.undoLabel)
        }
        // R2-F7: Undo/Redo name the step "Import 2 Assets" (session-only label override).
        XCTAssertEqual(controller.session.nextUndoLabel, "Import 2 Assets")
        XCTAssertEqual(controller.session.nextUndoDescription, "Import 2 Assets")
        let imported = controller.session.document
        XCTAssertEqual(imported.imageAssets.count, start.imageAssets.count + 1)
        XCTAssertEqual(imported.mediaAssets.count, start.mediaAssets.count + 1)
        XCTAssertEqual(imported.imageAssets.last?.id, commit.imageAssetIDs.first)
        XCTAssertNil(imported.imageAssets.last?.organization, "A file chosen directly keeps no asset folder")
        XCTAssertEqual(imported.revision, start.revision + 1, "One transaction")

        try controller.session.undo()
        XCTAssertEqual(controller.session.nextRedoLabel, "Import 2 Assets")
        XCTAssertEqual(controller.session.document.imageAssets, start.imageAssets, "One Undo removes every imported asset")
        XCTAssertEqual(controller.session.document.mediaAssets, start.mediaAssets)
        try controller.session.redo()
        XCTAssertEqual(controller.session.document.imageAssets.map(\.id), imported.imageAssets.map(\.id), "Redo keeps identities")

        XCTAssertThrowsError(try plan.commit(against: controller.session.document)) {
            XCTAssertEqual($0 as? AssetImportError, .stale, "The project changed while reviewing")
        }
        plan.items[0].include = false
        XCTAssertEqual(plan.importableCount, 1)
    }

    func testCancellingStagingProducesNoPlan() async throws {
        let folder = try importFixtureFolder("asset-import-cancel")
        let png = try writeImportFile(try importPNG(red: 0.7), "hero.png", in: folder)
        let document = DocumentSession().document
        let capacity = emptyImportCapacity
        // Cancelled before staging reads anything (deterministic, no race).
        let task = Task.detached { () async throws -> AssetImportPlan in
            withUnsafeCurrentTask { $0?.cancel() }
            return try await AssetImportStager.stage([png], against: document, capacity: capacity)
        }
        do {
            _ = try await task.value
            XCTFail("A cancelled review produces no plan")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }
}
