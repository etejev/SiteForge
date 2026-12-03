# Lane PB-PBO (Phase B, wave B1): site output: GIF fix, collision finding, review fixes (2026-12-01)

Agent PBO, owner tag `lane-PBO`. Windows PC SEA124-DUJL56QN. No Swift toolchain, Xcode, git or browser here: nothing was compiled
or run. Every Swift change was re-read against the real declarations in the current tree. All writes went through forge_io `edit()`.
Before the first write and before finishing: `foreign_changes(30) == []` and `icloud_duplicates() == []`. `check()` returned `[]` for
every changed file.

## Scope
Manifest `scope_PBO.json`. Files owned: `SiteForge/CanvasRendererCore.swift`, `BrowserPreview.swift`, `ClipboardTransfer.swift`,
`ProjectResources.swift`; tests `CanvasRendererTests`, `ClipboardTransferTests`, `ProjectResourceTests`, `PersistedHistoryTests`.
Inputs: Phase A R2, R3 and R5 (reports and `_edits.json`), OD-158 (GIF export), OD-045, OD-038, `OWNER_DECISIONS_LANE_Q.md`.

## Items

| Source | Status | Files and symbols | What changed / why |
|---|---|---|---|
| R2-1 (high): GIF never shown | applied | `CanvasRendererCore.swift` `StaticFillLayerStyleOutputEmitter.rule(for:)` (L1308), `SafeHTMLEmitter.isVerifiedAssetPath` (L5426) | Both closed patterns are now `^assets/[a-f0-9]{64}\.(png|jpg|gif|svg)$`. This covers `<img src>`, `<video poster>` and Frame/Section image fills. A grep of `SiteForge/` for `png|jpg`, `"png"`, `image/png`, `.png` found no other output gate. Favicon and social image use the planner's paths directly. Browser Preview already serves `gif` as `image/gif` (BrowserPreview L76). The planner still refuses TIFF and HEIC (`asset-unsupported`). There is no `srcset`/`image-set` output. |
| R2-1 test / manifest "R2 high #2" | applied, strengthened | `CanvasRendererTests.testStaticBuildExportsGIFOriginalBytesAndNamesTIFFAndHEICUnsupported` | The assertion `pages.contains(gifPath)` is replaced by `pages.contains(" src=\"<gifPath>\"")`, plus "no `data-siteforge-asset-state=\"missing\"`". New block: the same GIF as a Frame image fill gives `url("assets/<sha>.gif")` in the stylesheet, no "Missing local image fill", one binary file for both uses, and no `output-reference-unresolved`. The manifest record and Static Release manifest asserts are unchanged. |
| R2-1 poster gap | added | `ProjectResourceTests.testGIFVideoPosterIsExportedAndReferenced` | A GIF poster on a muted autoplay video gives `poster="assets/<sha>.gif"`. The original bytes are written and there are no `asset-*` findings. |
| R2-7 (Q03 fallback mapping) | adapted | `CanvasRendererCore.swift` `LocalStaticBuildWriter.promote(_:to:replacing:stageIsOwned:)` | R2 proposed no edit, because a global `writeError` mapping would also reclassify staging errors. I mapped only the `moveItem` fallback on volumes without `RENAME_EXCL`: `catch let error as CocoaError where error.code == .fileWriteFileExists { throw LocalStaticBuildWriteError.destinationExists }`. Staging errors are unchanged. Both the folder writer and the zip writer use `promote`. No headless test, because it needs a volume without `RENAME_EXCL`. |
| R2-2/3/4/5 (report text) | not mine | — | These are docs-only pairs for `docs/reviews/LANE-Q12/Q03`. Lane QD applies them, per the Phase B brief. |
| R2-6 | not changed | — | Owner's call. It is consistent with OD-153. |
| R5-F1 (medium): `.languageRouteCollision` not in Check Website | applied, extended | `CanvasRendererCore.swift` `CollectionTemplateBuildFindings` (`languageRouteCollisionCode = "collection-inside-language-address"`) | It is a non-blocking warning with `SF-1007-004`. It uses the same condition and message as `.languageRouteCollision` (active template page, published items, slug in `languageRouteSegments`). The repair names File > Collections… > Settings. Unlike R5's pair, both collection findings now carry `affectedCollectionID`, so the report has a stable target (next row). |
| R3-F5 / R5 "stable target" | applied (data) + queued (navigation) | `CanvasRendererCore.swift` `StaticBuildFinding.affectedCollectionID: CollectionID?`, new private `identityToken(node:collection:)` | The init gains `affectedCollectionID: CollectionID? = nil` between `affectedNodeID` and `outputPath`. Every existing call still compiles: the argument is defaulted and the label order is kept. A collection finding's `id` is `<req>:<code>:collection-<sanitized token>:-`, so it no longer embeds the renamable slug. `redactedSummary` uses the same token and never the raw UUID. `outputPath` still shows `/<slug>/`. Navigation lives in `WorkspaceShellModel` (lane-PBM), so it is queued (see Pending edits). |
| R3-F2 / manifest "image-set SVG not corrupt" | applied | `CanvasRendererCore.swift` `StaticBuildCompiler.outdatedSVGCode = "asset-svg-outdated"`, the asset loop's `catch let error as StaticAssetExportError` | If the planner says `.corrupt` for an SVG whose bytes match their descriptor and asset hash and length, the only remaining cause is that today's sanitizer rejects them (for example CSS `image-set()`, which an earlier version kept). It still fails closed (error, never written). The finding now says the SVG is intact and gives the repair "Import the original SVG again in Assets so it is cleaned with the current rules, or replace the image." Damaged bytes stay `asset-corrupt`. No enum case was added to `StaticAssetExportError`, so its exhaustive switches are untouched. Copying such an SVG still refuses with `.invalidDependency` (unchanged). |
| R3-F6: misplaced doc comment | applied verbatim | `BrowserPreview.swift` `WebsitePreviewEntry` / `WebsitePreviewExportRequest` | Comment-only. |
| R3-F1: redundant paste re-clean | applied verbatim | `ClipboardTransfer.swift` `preparePaste` | Removed the per-dependency `try dependency.validate()` in the asset loop. I verified it is redundant: `envelope` is an immutable parameter (`let imageDependencies`). `try envelope.validate()` at L747 runs first, and `SiteForgeClipboardEnvelope.validate()` has no early return before `for dependency in imageDependencies { try dependency.validate() }` (L172). So every input that reached the removed line had already passed the same checks, with the same error. One full SVG parse less per pasted SVG. Copy still validates twice (L726 + encode). |
| R3-F3: SF-0801-004 raster diagnostic | applied (enum) + queued (recording) | `ProjectResources.swift` `MediaAssetOperation.imageImport = "image-import"` → `requirementID "SF-0801-004"` | The only `switch` over `MediaAssetOperation` in the tree (including tests) is its own `requirementID`, and it is updated. The record call in the Assets import loop is in `WorkspaceShellModel` and is queued to lane-PBM. |
| R3-F4, F7, F8 | not mine | — | F4 is doc text (QD). F7 and F8 are `WorkspaceShellModel`/`WorkspaceShellView` (PBM/PBV), and no edit was proposed. |
| PBM's queued U2-E4 test for ProjectResourceTests | applied (queued edit) | `ProjectResourceTests.testCanvasImageBytesFollowPackageGenerationAcrossPans` | PBM queued it at 13:37. I applied it verbatim and marked it `applied`. Checked against the tree first: `ready(_:)`, `twoImageUseFixture()`, `makeFixture().url`, `ManualLifecycleAutosaveDebouncer`, `panViewport(by:)` (`.init(dx:dy:)`, as in DragDropModelTests), `CanvasRenderObject.imageData`, and `DocumentLifecycleController.projectGeneration` (PBF, in the tree). |
| U1 BrowserPreview color pair (U1_edits #8) | left for Phase B2 | — | As the manifest says. |

## Tests (exact selectors)
New:
- `SiteForgeTests/CanvasRendererTests/testStaticBuildNamesIntactSVGFromAnOlderCleaningRuleInsteadOfCorrupt`
- `SiteForgeTests/ProjectResourceTests/testCanvasImageBytesFollowPackageGenerationAcrossPans` (PBM's, applied from the queue)
- `SiteForgeTests/ProjectResourceTests/testGIFVideoPosterIsExportedAndReferenced`
- `SiteForgeTests/ProjectResourceTests/testRasterImageImportFailureRecordNamesItsRequirement`

Changed (strengthened, nothing weakened):
- `SiteForgeTests/CanvasRendererTests/testStaticBuildExportsGIFOriginalBytesAndNamesTIFFAndHEICUnsupported`: exact `src`, no missing state, and a GIF Frame fill.
- `SiteForgeTests/PersistedHistoryTests/testCollectionItemAddressesInsideALanguageAddressAreReportedBeforePublish`: build finding code, `SF-1007-004`, warning, `affectedCollectionID`, `/fr/`, same message, and present in a real `StaticBuildCompiler.compile` result.
- The PersistedHistoryTests test that holds the `collection-no-published-items` asserts (the one at ≈L2118): `affectedCollectionID == posts.id`, no node, the id and redacted summary carry no raw UUID, and the id is unchanged after the slug is renamed (`/articles/`).

Test names are unique in each class: CanvasRendererTests 115/115, ProjectResourceTests 70/70.

## Pending edits
Queued (`PENDING/SiteForge__WorkspaceShellModel.swift.jsonl`, owner lane-PBM; pairs built from text read in the same call, each `old`
matched once):
1. SF-0801-004: in `importImageURLs`, the `catch let error as ImageImportError` records
   `recordMediaAsset(.init(operation: isSVG || error == .unsupportedSVG ? .svgImport : .imageImport, …))` for every image failure.
2. Collection findings: `buildFindingRevealAvailability` returns `.action("Open Collections")` for a finding with
   `affectedCollectionID` (after the receipt-ownership check; busy → `CollectionEditError.busy`). `revealBuildFinding` calls
   `presentCollectionsEditor()` and, if the sheet is presented, closes the report (Preview or Check Website), with an announced status.

Applied for my files: `Tests/SiteForgeTests/ProjectResourceTests.swift` #0 (lane-PBM, U2-E4 test), applied verbatim. No other edits were queued for my files (checked at start and before finishing).

## Mac verification
- Run the 3 new selectors and the 2 changed ones above, plus:
  - `SiteForgeTests/CanvasRendererTests/testStaticOutputIntegrityManifestCachePolicyAndReferenceAudit`
  - `SiteForgeTests/CanvasRendererTests/testStaticBuildCompilerExportsOnlyReferencedVerifiedAssetsAndWriterContainsPaths`
  - `SiteForgeTests/PersistedHistoryTests/testCollectionTemplatePageBuildsOneEscapedPagePerPublishedItem`
  - `SiteForgeTests/ClipboardTransferTests` (whole class, including `testClipboardSVGDependencyRequiresCanonicalSanitizedBytes`)
  - `SiteForgeTests/ProjectResourceTests/testMediaExportsNativeControlsPosterAndCaptionsAndNeverAutoplaysSound`
  - `SiteForgeTests/TransformModelTests/testFrameSectionImageFillIsAtomicScopedAndMissingSafe`
  - every Static Build writer test in `CanvasRendererTests` (the `promote` change)
- Manual checks:
  - Place a GIF as an Image, as a Frame image fill and as a video poster. Export, then open the site offline in Safari: it animates.
  - Check Website shows "collection-inside-language-address" (warning) for a collection whose Address is `fr` on a site with French.
  - After PBM applies queued edit 2: Check Website → the collection warning → "Open Collections" opens the Collections sheet. The report closes, and VoiceOver announces the status once. Verify the sheet hand-off works in Light, Dark and Increase Contrast; this is the main risk.
  - An SVG imported before 2026-12-01 that uses CSS `image-set()`: Check Website names it as intact (not corrupt), with the re-import repair.
- Lag measurements: not affected by this lane (no canvas or pan/zoom code changed). The pan/zoom and header/footer-handle profiles belong to U2/PBM.

## Remaining work
- The Collections sheet opens without selecting the named collection: `presentCollectionsEditor(revealing:)` takes only
  (collection, item). Selecting a collection needs a `CollectionsEditorView`/model change (PBV/PBM or B2).
- No diagnostic record yet for the collection findings or for reveal (R3 SF-1003-004 acceptance).
- R2-6 (race after swap leaves the foreign item under a hidden name): owner decision.
- R3-F1: copy of a multi-MB SVG still parses twice on the main actor. Measure on the Mac; move to a worker if it stalls.
- U1 BrowserPreview color pair: Phase B2.

## Doc updates for lane QD (exact lines)
- IMPLEMENTATION_STATUS (OD-158 row): "Built: GIF Images, GIF Frame/Section image fills and GIF video posters export the original bytes as `assets/<sha256>.gif` and are referenced by `<img src>`, `poster` and the stylesheet (lanes Q12 + PB-PBO; unverified until Codex runs `CanvasRendererTests/testStaticBuildExportsGIFOriginalBytesAndNamesTIFFAndHEICUnsupported` and `ProjectResourceTests/testGIFVideoPosterIsExportedAndReferenced`). TIFF/HEIC stay `asset-unsupported`."
- IMPLEMENTATION_STATUS (SF-1007-004): "Check Website and Publish show `collection-inside-language-address` (warning) when a collection's Address equals a site language's address (lane PB-PBO, unverified)."
- IMPLEMENTATION_STATUS (SF-1003-004): "Collection build findings name the collection by stable identity (`StaticBuildFinding.affectedCollectionID`); opening Collections from the report is queued for WorkspaceShellModel (lane PB-PBO → PBM). Partial: no diagnostic record, collection not preselected."
- IMPLEMENTATION_STATUS (OD-045 note): "An intact SVG sanitized by an earlier rule (e.g. CSS image-set()) is refused for export as `asset-svg-outdated` with a re-import repair, not as corrupt (lane PB-PBO)."
- IMPLEMENTATION_STATUS (SF-0801-004): "`MediaAssetOperation.imageImport` (SF-0801-004) exists; raster import failures record it once PBM applies the queued WorkspaceShellModel edit."
- CHANGELOG: "Exported websites now show GIF images, GIF backgrounds and GIF video posters."
- CHANGELOG: "Check Website warns when a collection's address is also a language's address, and collection warnings stay attached to their collection after you rename its address."
- CHANGELOG: "Older SVGs that today's safety rules no longer allow are reported as needing a fresh import, not as damaged."
- CODEX_HANDOFF prompt 08/12 State addition: "PB-PBO (2026-12-01): GIF gates fixed in `isVerifiedAssetPath` and `StaticFillLayerStyleOutputEmitter.rule(for:)`; R2-7 fallback maps `fileWriteFileExists` → `destinationExists` in `promote`; selectors above; not compiled."

## Suggested first checks for Codex
1. `StaticBuildFinding.init`: calling `Self.identityToken(…)` before `id` is assigned (a static call in a struct init), and `if let node {` shorthand.
2. `catch let error as CocoaError where error.code == .fileWriteFileExists` inside the `guard let expected else { … }` block of `promote`.
3. The `continue` inside `catch let error as StaticAssetExportError` in the `for asset in referencedAssets` loop.
4. `PersistedHistoryTests`: `XCTAssertEqual(built.first?.severity, .warning)` and `built.first?.affectedCollectionID` (Optional flattening).
5. `CanvasRendererTests`: the raw-string SVG literal `#"…"#` and `bytes + Data(" ".utf8)`.
6. The GIF fill block: `DocumentNode(kind: .frame, …)` with `CanonicalImageFill.assetKey/modeKey` properties at page root.
