# Lane PB — PBM (editor model: handle drag, click selection, resize preview, caching) — 2026-12-01

> **Correction note — 2026-12-01, lane QD (AWS Quick docs lane).** Added after the read-only reviews; the report below is unchanged history except where stated. Review R4 (review2 claims 6 and 14) and lane PF-F2: the changelog's lag line is **partial, unverified** (not measured, R4-F2); U2-E4 caching is partial (first read per generation on the main actor). Design-level follow-ups R4-F3/F4/F5 (mouse-down refusal noise; Tablet/Mobile nudges write Desktop keys; Tablet/Mobile pointer clamping) are listed in CODEX_QUEUE.

Phase B wave B1, owner tag `lane-PBM`. Files owned: `SiteForge\WorkspaceShellModel.swift`, `SiteForge\SelectionModel.swift`,
`Tests\SiteForgeTests\SelectionModelTests.swift`. Everything was done by reading on the Windows PC (no Swift toolchain): **nothing was compiled or run**.
After every edit `check([file]) == []`; `foreign_changes(30) == []` before the first write and at ~14:10; `icloud_duplicates() == []`.

## Items

| Source | Status | Files / symbols | Summary |
|---|---|---|---|
| U4-E1 (RC1) | adapted | WSM `beginPointerTransform(at:)` page-structure branch | A selected body Section starts its page-flow drag only when the press is inside its frame (or on its bottom handle); any other press returns false and goes to selection. Header/Footer anchor message only for Header/Footer. Merged with U3 (same lines). |
| U4-E2 | adapted | SelectionModel `SelectionSceneSnapshot.enclosingHit(ceiling:passThrough:hit:)` | Pure climb, nearest level first, never past the isolation root. Added `passThrough` (owner 11:58) — those IDs are never returned and the climb continues past them. |
| U4-E3 (RC2) | adapted | WSM `commitCanvasSelectionMarquee()`, `beginCanvasSelectionGesture(_:modifier:)`, new `canvasClickThroughChromeRowIDs` | A zero-size Replace click (≤ 2 view pt) that hits nothing in scope selects the enclosing object under the pointer (adopts its scope). Owner 11:58: a plain click never selects a Header/Footer managed Content row or automatic Navigation stack (same set as `CanonicalPageChrome.ownsFrame`): they are excluded from the in-scope hit and skipped by the climb, so the empty part of the row (incl. the Navigation stack) selects the Header/Footer. Shift/Command unchanged (owner: kept as-is), drag marquees unchanged, Layers can still select rows. |
| U3 (WSM part) | adapted | WSM `PageFlowGesture` (+`minimumHeight`, `reachedMinimum`), `beginPointerTransform`, `updatePointerTransform`, `commitPointerTransform`, new `announcePageFlowMinimumHeight`, `pageFlowHeightFitsContent`, `pageFlowFitsContentExplanation(_:)` | Floor computed once at begin from PBC's `CanonicalPageFlow.minimumHeight(for:in:editing:)` as `max(1, min(current, floor))`; preview clamps; ONE commit on mouse-up; a clamped drag announces `CanonicalPageFlow.minimumHeightExplanation` via `componentAnnouncement` + VoiceOver (also when the drag changed nothing). Bottom handle tested directly (wins over top on short sections). `pageFlowMarker` republished only when it changes (height drag and reorder). Owner 12:52 Hug default: at Desktop a non-Exact height shows no bottom handle (`transformOverlays`) and a press there sets `lastTransformAnnouncement` = "<Header/Footer/Section> height fits its content at Desktop. Choose Exact size for its height, or set a Tablet or Mobile height." |
| U3 lag (Inspector) | applied (new) | WSM `pageStructureNavigation` + `pageStructureNavigationCache` | The Header/Footer Inspector reads this several times per body and each read can lay the page out; it is now cached on (document equality, page, node, breakpoint, width), so per-tick republishes during a handle drag reuse it. |
| U6-E1 | applied | WSM new `canvasSpaceTransform(_:)`, both `transformRegistry.prepare` calls in `prepareTransformPreview` | Live outline, handles and snapping start from the drawn frame plus the stored change (duplicate outline fix). Verbatim. |
| U6 owner 12:52 handles/move | adapted (no PBC edit needed) | WSM `transformOverlays`, `beginPointerTransform`, new `containerLaysOutPosition(of:in:)`, `layoutHonoredHandles`, `layoutHonoredHandle(at:frame:worldRadius:)`, `static let containerLaidOutMoveExplanation` | `transformOverlays` (my file) already filters the planner's handles, so the filter lives there instead of a queued TransformOverlayPlanner edit (smaller; recorded in contracts.md, PBC agreed). A child whose parent is a Section/Stack/Form/Grid, or a Frame with box padding (a Frame holding page flow places only flow), keeps only right/bottom/bottomRight handles; a pointer press inside it is refused (returns false; `lastTransformAnnouncement` = "Its container's layout places this object, so it can't be dragged to a new position. Drag its right or bottom handle to resize it."). Page-level objects (children of the root Frame) are unchanged. |
| U6 owner 12:52 breakpoints | applied (new) | WSM `commitTransform(provenance:)`, new `breakpointScopedPointerTransformCommand(_:)` | At Tablet/Mobile a POINTER move/resize commit writes the current breakpoint's override keys: one relative `GeometryInspectorCommand` per changed field (x/y/width/height) at `viewportPreset.responsiveBreakpoint`, flattened into one `.batch` → one undo entry; any skipped object refuses the whole drag (`TransformError.invalidResult`). Desktop, keyboard and menu transforms unchanged. |
| U2-E4 | adapted | WSM `canvasImageResourceCache`, `canvasImageResourceData()` | Cache verified image bytes per (document ID, `lifecycle.projectGeneration` (PBF), asset list). Pan/zoom/unrelated edits no longer re-decode/re-hash on the main actor. NOT moved off the main thread: the first read after a package change is still on main (needs a Sendable package snapshot API; remaining work). |
| U2-E5 | applied | WSM `snapContext(identity:temporarilySuppress:)` | One ID→availability table per tick. |
| R5-F4 | adapted | WSM `synchronizeComponentLibraryDamage(_:)`, `refreshComponentLibraryDamage(announce:)`, + `componentLibraryDamageGeneration`, `componentLibraryDamageMembers` | Same document ID: re-read (and announce new damage) when `projectGeneration` changed AND `componentLibraryRecordMembers` (PBF) differ. Generation gate keeps ordinary edits O(1) (R5's version compared members on every publication). |
| Queued by PBO #1 (R3 F3, SF-0801-004) | applied | WSM Assets import loop | Raster import failures record `.imageImport` (SVG keeps `.svgImport`). Verified `MediaAssetOperation.imageImport` in ProjectResources.swift. |
| Queued by PBO #2 (R3 F5 / R5 F1, SF-1003-004, SF-1007-004) | applied | WSM `buildFindingRevealAvailability`, `revealBuildFinding` | Findings with `affectedCollectionID` and no node offer "Open Collections" (receipt ownership checked) and open `presentCollectionsEditor()`, closing the report. Verified `StaticBuildFinding.affectedCollectionID`, `canEditCollections`, `CollectionEditError.busy`, `isCollectionsEditorPresented`. |

Rejected: none. Not done here (other owners): U2-E1..E3/U5/U7 view (PBV), U3 DocumentModel/TransformModel (PBC), projectGeneration (PBF).

## Tests
Added (my file):
- `SiteForgeTests/SelectionModelTests/testEnclosingHitSelectsContainerEmptyAreaAndKeepsChildrenFirst` (U4 + pass-through + isolation ceiling).

Queued (pending_edit, owner applies):
- `Tests\SiteForgeTests\InsertionModelTests.swift` → PBC: `SiteForgeTests/InsertionModelTests/testSelectedBodySectionPressOutsideItsFrameLeavesSelectionToTheClick`,
  `SiteForgeTests/InsertionModelTests/testDrilledInHeaderRowClickOnEnclosingEmptyAreaSelectsEnclosingObject` (adds the Navigation-stack pass-through check).
- `Tests\SiteForgeTests\TransformModelTests.swift` → PBC: `SiteForgeTests/TransformModelTests/testPointerTransformPreviewStartsFromDrawnFrameInsideSectionAtZoom`
  (U6, ADAPTED: honored handles only, move refused, no top-left handle), `SiteForgeTests/TransformModelTests/testTabletPointerMoveWritesTabletOverrideKeysAsOneUndoableTransaction`.
- `Tests\SiteForgeTests\ProjectResourceTests.swift` → PBO: `SiteForgeTests/ProjectResourceTests/testCanvasImageBytesFollowPackageGenerationAcrossPans`.
- U3 drag tests (`testConnectedHeightDragStopsAtHeaderFooterFloorAndExplainsIt`, `testShortConnectedSectionBottomHandleResizesInsteadOfReordering`) come with U3's InsertionModelTests pair, which PBC applies; they rely on the behavior above.

Regression suites to run with these: `SiteForgeTests/SelectionModelTests`, `SiteForgeTests/TransformModelTests`, `SiteForgeTests/SnappingGuideModelTests`,
`SiteForgeTests/InsertionModelTests/testConnectedHeightGestureAndDraftKeepResponsiveScopeAndExactHistory`,
`SiteForgeTests/InsertionModelTests/testConnectedPageFlowAnchorsOrderDynamicWidthHeightAndHistory`, `SiteForgeTests/PersistedHistoryTests`, `SiteForgeTests/DragDropModelTests`,
`SiteForgeTests/ProjectResourceTests`, `SiteForgeTests/CanvasTextRenderingTests` (with PBV's U2/U6/U7 view tests), UI journey
`SiteForgeUITests/SiteForgeLaunchTests/testGeometryTransformPointerKeyboardNumericUndoRedoAndAccessibilityJourney` (check it does not pointer-MOVE an object inside a Section — that is now refused by owner decision).
Existing tests using `beginPointerTransform` (grep): TransformModelTests `testWorkspaceTransactionKeepsSelectionAndSynchronizesLayoutRendererAndUndo` (page-level Frame: unaffected),
InsertionModelTests `testConnectedHeightGestureAndDraftKeepResponsiveScopeAndExactHistory` (grows heights: unaffected), PersistedHistoryTests RTL test (RTL path runs first: unaffected).

## Mac verification
1. Compile (Xcode 26.6, Swift 6) and run the selectors above.
2. Click selection: select a Section, click the Header's/Footer's empty area → Header/Footer selected (no "Page-flow edit cancelled"); a small drag starting on the Header does not reorder the Section. Double-click the Header title, Escape/Return, click the Header padding or the empty part of its navigation row → Header selected. Shift-click there keeps the selection.
3. Header/Footer handle: on a new Header (24-pt spacing, floor 72) and an old one (48, floor 120) drag up past the floor → preview stops; release → one Undo step; status/VoiceOver says "Header can't be shorter than N points…". Tablet and Mobile too. Footer with columns (Hug) at Desktop: no bottom handle; press at its bottom edge → "Footer height fits its content at Desktop…".
4. Resize preview: Text inside a Section or the Header's Site title at zoom 0.5/1/2 → handles only right/bottom/bottom-right on the box itself, no duplicate outline; dragging the box shows the explanation and does not move it. Light/Dark/Increase Contrast: the outline is the existing accent (no color change here).
5. Tablet/Mobile: drag a page-level object → Geometry inspector shows a Tablet (or Mobile) override; Desktop unchanged; one Undo.
6. Lag measurements (owner 11:59), Instruments Time Profiler before/after: (a) pan/zoom on a page with several images — `canvasImageResourceData` should not appear after the first frame; (b) Header/Footer handle drag held at the floor — no `pageFlowMarker` republish, `CanonicalPageFlow.navigation` called once per document change.
7. Revert damage: open a project with damaged library records, Remove All Library Records, close the sheet, File > Revert to Saved → Components notice and one announcement return.
8. Check Website: a "collection-no-published-items" / "collection-inside-language-address" row offers "Open Collections" and opens the Collections sheet.

## Pending edits
Queued: InsertionModelTests → PBC (U4 tests); TransformModelTests → PBC (U6 adapted + Tablet); ProjectResourceTests → PBO (U2-E4 test).
Applied for my files: 2 (from PBO, both verified and marked). `pending_for` for my three files is empty at the end.

## Remaining work
- U2-E4 off the main thread (first read after a package change still verifies on main); needs a Sendable resource snapshot API in DocumentLifecycle.
- U3 reorder drag still runs two full page layouts per tick (`insertionIndex` + `boundaryFrame`); needs a begin-time layout snapshot (signature change in DocumentModel, PBC).
- Laid-out children: keyboard/menu nudges still write `layout.x/y` that the container ignores; centred/stretch alignment makes a right-handle resize grow both sides on commit while the preview grows right. Owner decision needed (refuse nudges like the pointer?).
- No unit test for the Hug-at-Desktop handle (needs a Hug Footer fixture); manual check 3.

## Lines for lane QD
- CODEX_HANDOFF (Phase B state): "PBM (lane-PBM, 2026-12-01): canvas clicks pass through Header/Footer structural rows and climb out of drilled-in containers (SelectionSceneSnapshot.enclosingHit); selected body Section drags only from its frame; Header/Footer height drag clamps at CanonicalPageFlow.minimumHeight with one commit and an announced explanation, no handle for Hug heights at Desktop; pointer previews use drawn frames (canvasSpaceTransform), laid-out children offer only right/bottom handles and refuse pointer moves, Tablet/Mobile pointer drags write breakpoint overrides; canvas image bytes cached per projectGeneration; library damage re-read on Revert. Unverified: run the selectors in docs/reviews/LANE-PB-PBM-2026-12-01.md."
- IMPLEMENTATION_STATUS: "SF-0402-002/003 canvas selection of container empty areas — Built (lane PBM), unverified." "SF-0404 Header/Footer height floor on canvas — Built (PBM + PBC), unverified." "SF-0403-002 resize preview in drawn space; laid-out child handles — Built (PBM), unverified." "SF-1601-007 image-bytes cache — Partial (cache, not off-main)."
- CHANGELOG: "Canvas: clicking a Header's or Footer's empty area selects it; Header/Footer can be shortened to their minimum height with a clear message; resizing a text box no longer shows a duplicate outline; objects placed by a container can be resized but not dragged; Tablet/Mobile drags change only that screen size; less lag while panning pages with images and dragging the Header/Footer handle."
- OPEN_DECISIONS: record owner 12:52 U6 as built: "Laid-out children: right/bottom/bottom-right handles only; pointer move refused with explanation; Tablet/Mobile pointer drags write the current breakpoint's overrides."

## Suggested first checks for Codex (compile risk)
1. `breakpointScopedPointerTransformCommand`: `[(field: GeometryInspectorField, delta: Double)]` built from unlabeled `(.x, …)` literals; `zip(...).allSatisfy { $0.delta == $1.delta }`; `GeometryInspectorCommand(... breakpoint:relativeDelta:)` memberwise order.
2. `transformOverlays`: `let laidOutIDs: Set<NodeID> = selectionState.count == 1 ? Set(page.map { … } ?? []) : []` (type-check time; split if slow) and `if let page, …` inside the filter closure.
3. `beginPointerTransform`: `if let handle = laidOut ? Self.layoutHonoredHandle(…) : TransformOverlayPlanner.hitHandle(…) {`.
4. `let name: String = switch role { … }` in `pageFlowFitsContentExplanation`.
5. Stored tuple caches mutated from computed getters (`pageStructureNavigationCache`, `canvasImageResourceCache`) on the @MainActor class.
6. `[PageFlowRole.header, .footer].contains(CanonicalPageFlow.role(owner))` (Optional element; same pattern as DocumentModel `owner(of:in:)`).
7. `SelectionSceneSnapshot.enclosingHit`: `while let current = container, current != ceiling, visited.insert(current).inserted, let owner = byID[current]`.
8. `static let containerLaidOutMoveExplanation` on the @MainActor class used from @MainActor tests.

## Write problems
None (no foreign changes, no iCloud duplicates, no ICloudRenameError). Device reads timed out a few times around 13:40; retried, nothing applied twice.
