# Lane PB — PBV (canvas view: lag, stale text, editor outlines) — 2026-12-01

> **Correction note — 2026-12-01, lane QD (AWS Quick docs lane).** Added after the read-only reviews; the report below is unchanged history except where stated. Review R4 (review2 claims 6 and 14) and lane PF-F2: "less lag while panning … and dragging the Header/Footer handle" is **built, unverified, partial** — not measured; residual per-update costs remain (R4-F2); the image-bytes cache exists but the first read per generation is still on the main actor and failed reads are cached (R4-F10). Codex measures the two owner interactions before any lag claim.

Agent PBV (owner tag `lane-PBV`), Phase B wave B1, ~12:58 PM–1:20 PM EST, Windows PC SEA124-DUJL56QN. I read the code and changed it with no Swift toolchain, so **nothing was compiled or run**. Every changed region was re-read against the real declarations in the tree.

Files I own and changed:
- `SiteForge\WorkspaceShellView.swift` (WSV)
- `SiteForge\WorkspaceMaterialPolicy.swift` (WMP)
- `Tests\SiteForgeTests\CanvasTextRenderingTests.swift`

Checks after the last write:
- `check()` returned [] for all three files.
- `foreign_changes(30)` returned [] and `icloud_duplicates()` returned [], both at the start and at the end.
- There were no queued pending edits for my files, at the start or at the end.

Inputs:
- PHASE_B_BRIEF, QUICK_BRIEF, OWNER_DECISIONS_LANE_Q (through 12:52)
- my manifest `scope_PBV.json`
- phaseA U2, U5, U6 and U7 (reports and `_edits.json`), plus U1, U1b and U3 to check overlaps
- `tmp/phaseB/contracts.md` (PBF, PBC, PBM and PBO entries)

## Scope
- **U2 (lag, owner priority: pan/zoom and the header/footer handle drag).**
  - E1: set canvas inputs once per SwiftUI update.
  - E2: skip re-adopting a render plan that is identical and already composed.
  - E3: rebuild overlay and accessibility layers only when their inputs change.
  - The change checks include every input U6/U7 named: transform preview geometry, inline-editing presentation, viewport/overlay origin, plus appearance, accent color and Increase Contrast.
- **U7 (stale text while editing inline):** hide the edited node's committed text layer while it is being edited.
- **U5, view parts:** always-on editor-only outlines for unselected objects, a View menu toggle, the outline color token, and the fix for the half-clipped 1-px outline.
- **U6:** the view-level regression test. The model fix belongs to PBM, which recorded it in contracts.md.
- Not done here: U1, U1b, R1, R4 and R5 view items, and the UI test file. Those belong to Phase B2.

SF IDs: SF-1601-007 (pointer-to-canvas ≤ 16 ms), SF-0407-001/003/006 (render passes, editor overlays, accessible operation), SF-0406-001/002/004 (inline text: committed state is authoritative, the preview is clearly separate), SF-0405-006, SF-0403-002, SF-0201-009 (adaptive chrome).

## Per source item

| Source | Status | Files / symbols | What changed / why |
|---|---|---|---|
| U2-E1 | applied | WSV `NativeCanvasViewport.updateNSView` | Removed the second assignment of all 14 inputs. `configure(view)` assigns each input once. `accessibilityViewportValue`, `needsDisplay` and the focus request stay as they were. |
| U2-E2 | applied | WSV `NativeCanvasViewportView.renderPlan` didSet | Returns early only when `renderPlan == oldValue` **and** `rasterViewportState == renderPlan.viewport`. A plan that was dropped, discarded or composed for another viewport is adopted again. I traced this against `testNativeViewportRetainsWorldAlignedRasterDuringZoomAndClearsAtArtboardChange` L977/985/990. `CanvasRenderPlan` is Equatable. |
| U2-E3 | adapted | WSV `viewportState`, `selectionOverlayPlan`, `selectionMarqueePresentation`, `insertionPreviewOverlay`, `transformOverlays`, `authoredGuides`, `guidePreview`, `snapResolution`, `selectedGuideID` didSets; `becomeFirstResponder`/`resignFirstResponder`; `adoptRenderPlan` | Equality guards on every input (all are Equatable; `GuideID` = `StableIdentifier`). `viewportState` recomposes only on change, but still refreshes accessibility on every delivery. Focus-ring refresh is now async after first-responder changes. A mismatched plan now calls `rebuildOverlay()` instead of only clearing. **Added beyond U2:** the `.compositorOnly` retained-tile path also calls `rebuildOverlay()`, because a new plan identity can make an earlier-delivered selection plan current, and overlays no longer rebuild as a side effect. |
| U2 appearance invalidation (manifest; = U1-E6 adapted) | adapted | WSV `viewDidChangeEffectiveAppearance`, `canvasSystemAppearanceDidChange(_:)`, `refreshAppearanceDependentLayers()` | Redisplays tiles, then rebuilds outlines and overlays inside `effectiveAppearance.performAsCurrentDrawingAppearance`. It is also triggered by observers for `NSColor.systemColorsDidChangeNotification` (accent) and `NSWorkspace.accessibilityDisplayOptionsDidChangeNotification` (Increase Contrast). **B2: U1-E6 is done here.** Its anchor no longer matches (count 0), so skip it. |
| U2 extra (backing scale) | adapted | WSV `viewDidChangeBackingProperties` → `notifyResize()` | Before, unchanged plans were re-adopted on every update. That incidentally rebuilt text layers at the new backing scale after a move to another display. Now the model gets the new scale and prepares a matching plan. |
| U2-E4, E4-DL, E5 | not mine | — | DocumentLifecycle (PBF, applied) and WorkspaceShellModel (PBM). |
| U7-E1 | adapted | WSV `applyInlineEditingTextVisibility()`; `textEditingPresentation` didSet; `adoptRenderPlan` | Hides (does not remove) the `renderer.authored-text.<editedNodeID>` layer while `textEditingPresentation != nil` and shows every other text layer. It runs in a CATransaction with actions disabled and only assigns on change. It is driven by the presentation didSet (begin, every draft change, end, Escape) and re-applied right after text layers are rebuilt. So it works with U2-E2's skip, as U7 required. I adapted only where it is placed in `adoptRenderPlan`. |
| U5 (outlines, view) | adapted | WSV `CanvasObjectOutlinePlanner`, `outlineContainer`, `rebuildObjectOutlines()`, `showsObjectOutlines`, `outlinedObjects`, `outlineSuppressedObjectIDs`; the container is handled in init / `setFrameSize` / `adoptRenderPlan` / `discardRaster` / `applyCompositorTransformIfPossible` / `applyArtboardClipMask` | **Owner rule: cheap, rebuilt only on change.** U5 proposed rebuilding the paths in `rebuildOverlay()`, which runs on every pan/zoom frame. I built them instead in a dedicated editor container `renderer.editor-outlines`, placed above authored text and below editor overlays. Paths are built **once per adopted plan** in that plan's raster viewport. During pan/zoom they get the same compositor transform as the tiles, the text and the artboard mask. They are rebuilt only on: plan adoption, toggle change, a change in the set of transformed objects, and appearance changes. Solid 1-pt outlines for containers, dashed 3/3 for text and links (`.textPlaceholder`). Hidden objects and `.canvas` style are skipped. Each outline is clipped to the object's `clipRect`, and the container's artboard mask and bounds clip the rest. Never drawn in tiles, Preview, export or page snapshots (Preview and export use their own renderers). |
| U5 "moving" set (U6 note) | adapted | WSV `transformOverlays` didSet | Keyed on `kind == "transform-preview"`, not on "any transform overlay exists". So the settled selection keeps its outline, and only objects under a live transform drop theirs, **together with their descendants** (via `parentNodeID`). This way no outline is left at the pre-drag frame. Later ticks of the same drag don't rebuild outlines. |
| U5 color token | applied | WMP `SiteForgeVisualSystem.canvasObjectOutlineNSColor` | Verbatim U5 pair: slate 0.33/0.38/0.47, alpha 0.5, or 0.9 with Increase Contrast. It is a paper-relative color, independent of the editor appearance. |
| U5 always-on + View toggle (owner 11:58) | built | WSV `CanvasObjectOutlinePreference.storageKey`; `@AppStorage` in `NativeCanvasViewport` and `SiteForgeCommands`; `Toggle("Object Outlines")` with `.accessibilityIdentifier("menu.view.objectOutlines")` right after the View menu's "Grid" toggle | App/view preference `SiteForge.application.canvas.objectOutlinesVisible.v1`, default **on**, no shortcut, not document state. I used the label "Object Outlines" to match the sibling "Grid" checkmark item. "Show Object Outlines" would also fit; it's a one-word change if the owner prefers it. |
| U5 half-clipped 1-px outline | adapted | planner insets each rect by 0.5 pt | The new outline's whole 1-pt stroke lies inside the object instead of being half clipped. **I did not change the tile `baseStroke` hairline** in `CanvasContentTileLayer.draw(in:)`, for two reasons. (1) U1-E3 (B2) recolors the same lines. (2) Doubling its width changes authored-tile pixels at object edges, which pixel-parity tests sample (e.g. `testNativeGradientDirectionAndContinuityMatchPhysicalCSSGeometry`), and that can't be verified here. B2/Codex can drop or fix that hairline now that outlines exist. |
| U5 Header/Footer fill | not mine | InsertionModel (PBC) | PBC built `pageChromeFill` #E2E7EF (contracts.md). |
| U6 view test | applied | CanvasTextRenderingTests | Verbatim. It passes on today's code and guards U2-E3: one preview layer and the handle follow each tick, including an identical re-delivered tick. The model fix (drawn-frame previews, laid-out-child handles, breakpoint scope) is PBM's. The view draws whatever handles the model lists, so no view change is needed (contract recorded). |
| U2 tests | applied | CanvasTextRenderingTests | Both verbatim (tile-layer identity; overlay-layer identity). |
| U7 test | applied | CanvasTextRenderingTests | Verbatim. One test, 5 scenarios: begin, Backspace, typing, re-delivered and rebuilt plans, Escape, commit. |
| U5 tests | adapted (new) | CanvasTextRenderingTests | U5's proposed test expects outlines inside `renderer.editor-overlays`, rebuilt per frame. I replaced it with two tests for the built design (below). |

## Tests (exact selectors; all new, in `Tests\SiteForgeTests\CanvasTextRenderingTests.swift`)
- `SiteForgeTests/CanvasTextRenderingTests/testNativeViewportReassignedUnchangedPlanKeepsComposedTileLayers` (U2-E1/E2)
- `SiteForgeTests/CanvasTextRenderingTests/testNativeViewportUnchangedOverlayInputsKeepOverlayLayers` (U2-E3)
- `SiteForgeTests/CanvasTextRenderingTests/testNativeObjectOutlinesAreEditorOnlyLayersThatFollowViewport` (U5)
  - Solid vs dashed outlines.
  - Each outline lies fully inside its object (0.5-pt inset).
  - Hidden objects are excluded.
  - At zoom 0.5 and 2, pan/zoom reprojects the **same** layer instances, and a new plan re-bases them.
  - The toggle off/on removes and restores them.
  - No outline layer appears in the authored-content, authored-text or editor-overlay containers.
- `SiteForgeTests/CanvasTextRenderingTests/testNativeObjectOutlinesSkipOnlyObjectsUnderLiveTransform` (U5 + U6)
  - A settled selection keeps the same layers.
  - A transform preview drops the container's outline and its child's outline.
  - Later ticks keep the layers.
  - Clearing restores everything.
- `SiteForgeTests/CanvasTextRenderingTests/testNativeInlineEditingHidesOnlyEditedCommittedTextLayer` (U7)
- `SiteForgeTests/CanvasTextRenderingTests/testNativeTransformPreviewLayersFollowEachTickWithoutStaleOutlineAtZoom` (U6 with U2)

Regression suites to run in the same run (owner rule 12:01: U6/U7 together with U2):
- `SiteForgeTests/CanvasTextRenderingTests` (all), especially:
  - `testNativeViewportRetainsWorldAlignedRasterDuringZoomAndClearsAtArtboardChange`
  - `testNativeViewportResizePreservesReprojectedRasterAndTextCoordinates`
  - `testNativeViewportArtboardMaskSharesLiveViewportDuringReprojection`
  - `testNativePointerPreviewAndOwnedLayersShareUnreflectedViewportCoordinates`
  - `testCommittedPlainTextHasTransparentNonGlyphPixelsAtBothBackingScales`
  - `testAuthoredTextForegroundSharesLiveLayerAndInlineEditorWithoutGeometryChange`
- `SiteForgeTests/CanvasViewportTests`, `SiteForgeTests/CanvasRendererTests`, `SiteForgeTests/SelectionModelTests`, `SiteForgeTests/SnappingGuideModelTests`, `SiteForgeTests/TransformModelTests`, `SiteForgeTests/InlineTextEditingModelTests`, `SiteForgeTests/WorkspaceMaterialPolicyTests`
- UI: `SiteForgeUITests/SiteForgeLaunchTests/testGeometryTransformPointerKeyboardNumericUndoRedoAndAccessibilityJourney` and the canvas pointer/focus journeys. Outlines are on by default, so check any UI screenshot baselines.

## Mac verification (exact)
1. **Compile under Xcode 26.6 / Swift 6.** Then run the 6 new selectors and the regression suites above.
2. **Lag measurement A: pan/zoom on a page with images.** Use a Release build and a page with 3–5 multi-MB photos and about 100 objects. Run Instruments → Animation Hitches during a 5-s two-finger pan plus a 5-s pinch, before and after. Record the hitch ratio and the longest hitch (target ≤ 16 ms P95, SF-1601-007).
3. **Lag measurement B: dragging the header/footer handle.** Same build, 5-s drag, same metrics.
4. **Call counts per tick** (Debug, auto-continue breakpoints): `br set -n "NativeCanvasViewportView.adoptRenderPlan" -C continue -G1`, and the same for `rebuildOverlay`, `rebuildAccessibility`, `rebuildObjectOutlines` and `CanvasContentTileLayer.draw(in:)`. Drag about 60 ticks, then `br list`.
   - Expected after: `adoptRenderPlan` 0 per drag tick.
   - `rebuildOverlay` 1–2 per tick.
   - `rebuildAccessibility` about 1 per update.
   - `rebuildObjectOutlines` 0 per pan frame and 1 per adopted plan.
   - Tile draws 0 per tick unless a new plan arrives.
5. **Visual checks, in Light, Dark and Increase Contrast, at 1× and 2×:**
   - Unselected container outlines are solid and quiet; text and link outlines are dashed; both are stronger with Increase Contrast.
   - Outlines follow pan and pinch, with no ghost at the pre-drag frame while dragging or resizing. A child inside a dragged Section also loses its outline until release.
   - View ▸ Object Outlines turns them off and on and persists across relaunch. They are never in Preview, exported HTML or page snapshots.
   - Switching appearance, accent color or Increase Contrast with an object selected updates the selection, handles, outlines and tiles at once.
   - The keyboard focus ring appears and disappears on Tab into and out of the canvas.
   - Selection and handles stay visible during continuous trackpad pan.
   - The insertion preview follows the pointer.
   - Images appear after add, replace, remove, or restore via Undo/Redo.
6. **Inline text (U7).** Double-click a text box with "Hello old sentence", Backspace 8 characters, then type " new".
   - The deleted glyphs disappear at once, with no overlap.
   - Escape restores the original text at once.
   - Cmd-Return, clicking elsewhere and File ▸ Save show the new text only.
   - Pan and zoom during editing: no committed copy reappears.
   - With a 60 fps recording, look for a 1–3-frame flash of the old text after commit (U7 follow-up F1; not fixed here).
7. **U6 (with PBM's model change).** Resize the Header's Site title, or a Text inside a Section, at zoom 2. There must be only one dashed outline, on the box itself.

## Pending edits
- Queued by me: none. All my changes are in files I own. The UI test for the View toggle belongs to B2, which owns the frozen UI test file. Suggested journey for it: open View ▸ Object Outlines, toggle it, and assert the menu item's checked state.
- Applied for my files: none were queued, either at the start or at the end. The two older WSV entries, from Q03 and Q13, had already been applied before this wave.

## Conflicts / notes for Phase B2 (same files)
- **U1-E6:** built here (appearance invalidation). Its `old` no longer matches, so **skip it**.
- I re-counted every other U1 and U1b pair for WSV and WMP after my edits. Each still matches exactly once: U1-E1–E5, E7, E8, E11; U1b-E1–E3.
- R4 and R5's WSV pairs also still match once.
- U1-E3 recolors the tile `baseStroke`. Compatible. After the outlines exist, B2 may decide to remove that tile hairline.
- U1-E2 adds `paperOutlineNSColor` near `gridMajorNSColor`. No conflict: `canvasObjectOutlineNSColor` sits before `gridMinorNSColor`.

## Contracts (also in tmp/phaseB/contracts.md, PBV entry)
- `SiteForgeVisualSystem.canvasObjectOutlineNSColor: NSColor`
- `CanvasObjectOutlinePreference.storageKey = "SiteForge.application.canvas.objectOutlinesVisible.v1"` (Bool, default true)
- `@MainActor enum CanvasObjectOutlinePlanner { static func paths(for: [CanvasRenderObject], viewport: CanvasViewportState, excluding: Set<NodeID>) -> (containers: CGPath, text: CGPath) }`
- `NativeCanvasViewportView.showsObjectOutlines: Bool`
- Layers: `renderer.editor-outlines`, with shapes `renderer.editor-outline.containers` and `renderer.editor-outline.text`.
- Relies on PBM:
  - Live previews keep overlay kind `"transform-preview"`.
  - Handles keep the `"transform-handle-<name>"` prefix.
  - `state.transformOverlays`, `state.textEditingPresentation` and `state.canvasRenderPlan` keep their types.

## Remaining work (Mac-only or decisions)
- Compile and run everything above (Mac only).
- Take the two lag measurements and decide whether more work is needed:
  - U2 S1: make `needsDisplay` conditional.
  - S4: split transient gesture state into a separate observable.
  - S3: cache decoded tile images.
  - S2: digest inputs (needs a decision).
- U7 F1, the possible flash of old text after commit: only if seen on the Mac. It would be a model-side bridge in WorkspaceShellModel (PBM/Q07).
- The tile `baseStroke` hairline: B2/Codex decide whether to drop it.
- Menu label: "Object Outlines" vs "Show Object Outlines". Owner's choice; I recommend keeping it consistent with "Grid".

## Doc updates for lane QD (exact lines)
- **CHANGELOG:**
  - "Canvas: SwiftUI no longer re-adopts an unchanged render plan or rebuilds unchanged overlays on every update (pan/zoom and handle drags) (U2, lane PBV)."
  - "Canvas: inline text editing hides the committed text of the box being edited, so deleted characters disappear immediately and new typing no longer overlaps old glyphs (U7)."
  - "Canvas: unselected objects show editor-only outlines (solid for containers, dashed for text/links; stronger with Increase Contrast); View ▸ Object Outlines turns them off (U5)."
  - "Canvas colors refresh on Light/Dark, accent color and Increase Contrast changes."
- **IMPLEMENTATION_STATUS (SF-1601-007 / SF-0407 / SF-0406):** "Canvas view change checks (plan, overlays, appearance), inline-edit committed-text hiding and editor-only object outlines with View ▸ Object Outlines: Built (lane PBV, 2026-12-01), unverified until Codex runs `SiteForgeTests/CanvasTextRenderingTests` (6 new tests) and the two lag measurements."
- **CODEX_HANDOFF (prompt 15 / performance):** "PBV (2026-12-01) built:
  - `NativeCanvasViewport.updateNSView` single pass
  - `renderPlan` equal-and-composed skip
  - equality-guarded overlay inputs
  - `viewDidChangeEffectiveAppearance` plus accent/Increase Contrast observers
  - `viewDidChangeBackingProperties` → resize
  - U7 `applyInlineEditingTextVisibility()`
  - U5 `renderer.editor-outlines` (`CanvasObjectOutlinePlanner`, `showsObjectOutlines`, `CanvasObjectOutlinePreference.storageKey`, `SiteForgeVisualSystem.canvasObjectOutlineNSColor`)

  Selectors: `SiteForgeTests/CanvasTextRenderingTests/testNativeViewportReassignedUnchangedPlanKeepsComposedTileLayers`, `…/testNativeViewportUnchangedOverlayInputsKeepOverlayLayers`, `…/testNativeObjectOutlinesAreEditorOnlyLayersThatFollowViewport`, `…/testNativeObjectOutlinesSkipOnlyObjectsUnderLiveTransform`, `…/testNativeInlineEditingHidesOnlyEditedCommittedTextLayer`, `…/testNativeTransformPreviewLayersFollowEachTickWithoutStaleOutlineAtZoom`.

  Nothing compiled on Windows. Pending on the Mac: compile, these selectors with the regression suites, and Animation Hitches for pan/zoom on an image page and for the header/footer handle drag, before and after."
- **OPEN_DECISIONS:** none new. The outline toggle implements the 11:58 decision; the menu label is a wording choice.

## Suggested first checks for Codex (most likely compile issues)
1. `@AppStorage(CanvasObjectOutlinePreference.storageKey) private var showsObjectOutlines = true` in the private `NativeCanvasViewport` (NSViewRepresentable).
   - The memberwise init must stay usable from `NativeCanvasViewport(state:isKeyboardFocused:onTabTraversal:)` at WSV ~L8304.
   - Same pattern as the file's `@State private var` / `@ScaledMetric(relativeTo:) private var` views.
   - If not, drop `private`.
2. `effectiveAppearance.performAsCurrentDrawingAppearance { rebuildObjectOutlines(); rebuildOverlay() }`: closure isolation under Swift 6.
3. `@objc private func canvasSystemAppearanceDidChange(_:)` with the `#selector` observers added in `init(frame:)`, including `NSWorkspace.shared.notificationCenter`.
4. `CanvasObjectOutlinePlanner` (`@MainActor` enum):
   - `while let node = current, depth <= parents.count`
   - `return (containers as CGPath, text as CGPath)` into the labeled tuple
   - `let passes: [(name: String, path: CGPath, dash: [NSNumber]?)]` literal
5. `Set(transformOverlays.filter { $0.kind == "transform-preview" }.map(\.objectID))` compared with `Set<NodeID>`.
6. `if let renderPlan, renderPlan == oldValue, rasterViewportState == renderPlan.viewport { return }` inside `renderPlan.didSet`.
7. Tests:
   - `CanvasRenderObject(…, accessibilityLabel:, plainText:, parentNodeID:)` label order.
   - `CanvasRendererCore.prepare` keeping `parentNodeID` and accepting `isVisible: false` objects.
   - `try rect(section).union(rect(frame))`.
   - Nested `assertPainted(... line: UInt = #line) throws`.

## Write problems
None. There was no AnchorError, ICloudRenameError or OwnershipError; `foreign_changes(30)` and `icloud_duplicates()` were [] throughout. One dry run caught an overlap in my own pair list (two anchors sharing a line), which I fixed before writing. Nothing was applied twice: `check()` returned [], and each new test name occurs exactly once.
