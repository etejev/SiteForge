# Codex: check on the Mac before anything else (Dec 1, 2026)

**Owner rule (2026-12-01 3:20 PM EST): review ALL Quick work before committing anything and make sure nothing breaks.**
Every file Quick changed since `acb56b3` is listed, with lanes and reports, in
[CODEX_REVIEW_MANIFEST.md](CODEX_REVIEW_MANIFEST.md), regenerated at the end of every Quick phase. Quick keeps
working on the approved backlog meanwhile, so re-read the manifest before you commit.

Written by AWS Quick for the owner on 2026-12-01 3:11 PM EST; final new-file table and consolidated checklist by lane QD
at the end of lane Q (2026-12-01 ~9:30 PM EST, after restore point RP-2026-12-01-PE3); addendum lane QZ (OD-189, OD-190)
followed until 9:46 PM (restore point RP-2026-12-01-FINAL2), then the final read-only review R14–R21 and the final fix wave
G (lanes G1 and G2, to ~11:59 PM; reports `docs/reviews/LANE-PG-G1-2026-12-01.md` and G2's). Summary and per-prompt state:
[CODEX_HANDOFF.md](CODEX_HANDOFF.md#dec-1-lane-q-summary-aws-quick-unverified--not-compiled). Nothing from Dec 1 has been
compiled or run. Keep this file (and the pointer at the top of CODEX_HANDOFF) until Codex has done these checks.

## 1. Git index (do this first)

iCloud Drive renamed this checkout's `.git/index` on the Windows PC: it was missing, with
two copies named `index 2` (2026-10-07, 314 entries, stale) and `index(1)` (2026-11-28
00:47:43, the moment of commit `acb56b3` "Use one ramp for gradient stop editing", 544
entries, checksum valid). Quick renamed `index(1)` back to `.git/index` and moved the stale
copy out (backups with SHA-256 on the PC in
`_SiteForge-restore-points\_quick-scratch\git-index-fix-2026-12-01\`).

- Run `ls -la .git | grep -i index` and `git status`.
- Expected: one `.git/index`. **The baseline is Codex's own working tree of Nov 28, not commit `acb56b3`** (restore point
  RP-2026-12-01-Q00 = that tree): four files already held Codex's uncommitted Nov 28 work (CODEX_QUEUE "IN PROGRESS —
  Restore hosted test compilation") before Quick started, so `git status`/`git diff` mix it with Quick's changes there:
  `Tests/SiteForgeTests/CanvasRendererTests.swift` (typed `nested` fixture), `SiteForge/DecorativeEffectsInspector.swift`
  (`InspectorActionLayout` page-interactions button) and the top sections of `docs/CODEX_QUEUE.md` ("IN PROGRESS — Restore
  hosted test compilation") and `docs/IMPLEMENTATION_STATUS.md` ("Hosted test compilation"). Keep that work (no Dec 1
  review covered it); separate it with `git diff acb56b3 -- <file>` before reviewing Quick's hunks.
- What `git status --porcelain` really shows: one line per row of [CODEX_REVIEW_MANIFEST.md](CODEX_REVIEW_MANIFEST.md) plus
  the manifest itself — its "modified" rows as ` M`, its "NEW (untracked)" rows as `??`. At RP-2026-12-01-FINAL2 that was
  129 lines: 60 ` M` (including the four files above) and 69 `??` = the 23 new Swift files of section 2 plus 46 new docs
  (this file, CODEX_REVIEW_MANIFEST.md, ADR-0153, ADR-0165–ADR-0170 and 37 lane reports in `docs/reviews/`). After wave G
  (manifest regenerated 2026-12-01 23:51, 140 rows): **141 lines — 69 ` M` and 72 `??`** (wave G added ADR-0171 and the
  reports LANE-PG-G1/LANE-PG-G2 as `??`, and `scripts/select-test-scope.py` plus ADR-0014, 0018, 0020, 0031, 0041, 0071,
  0073, 0087 as ` M`). Nothing else.
- `SiteForge.xcodeproj` (project.pbxproj, scheme) and ADR-0035/ADR-0036 must NOT show as changed: on the PC they are
  0-byte/unreadable iCloud placeholders that Quick never wrote. If they do, restore them with `git checkout -- <path>`
  before adding files.
- If `.git/index` is missing, or `git status` shows every file as deleted/untracked: look for
  `index 2`, `index 3`, `index(1)` in `.git`, remove those copies, then rebuild the index from
  the last commit without touching the working tree: `git read-tree HEAD` (HEAD = `main` at
  `acb56b3`; no changes were staged), then `git status` again.
- Also check `.git` for any other `" N"` / `"(N)"` names (`find .git -name '* [0-9]*' -o -name '*([0-9])*'`).
- Lasting fix (recommended; the owner chose to keep the checkout in iCloud Drive for now, OD-186, 4:28 PM): move the
  checkout out of iCloud Drive (for example `~/Developer/SiteForge`) and sync through GitHub only.

## 2. New Swift files to add to SiteForge.xcodeproj (final list: 23 files)

`SiteForge.xcodeproj` is a 0-byte iCloud placeholder on the PC and the project uses explicit file references, so these
files are **not** in any target until added on the Mac. This is the final list for Dec 1 (18 app files → **SiteForge**
target, 5 test files → **SiteForgeTests** target); it equals the `new_swift` list of `write_change_manifest()` in
[CODEX_REVIEW_MANIFEST.md](CODEX_REVIEW_MANIFEST.md). Nothing compiles until all 23 are added. Cross-check with
`git status --porcelain | grep '\.swift$'`.

| # | File | Target | Lanes (first, then later writers) | Also in `MODEL_SLICE` |
|---|---|---|---|---|
| 1 | `SiteForge/AssetImportSheet.swift` | SiteForge | E1S (F2) | — |
| 2 | `SiteForge/AssetImportStaging.swift` | SiteForge | E1S (F1, E3M) | — |
| 3 | `SiteForge/CollectionExport.swift` | SiteForge | E1D | — |
| 4 | `SiteForge/ComponentOverridePaths.swift` | SiteForge | E2M (E3M) | yes |
| 5 | `SiteForge/EditingGraph.swift` | SiteForge | C3b | yes |
| 6 | `SiteForge/InspectorScope.swift` | SiteForge | C1 (C3b) | — |
| 7 | `SiteForge/InspectorSection.swift` | SiteForge | C1 (E1U, F2, E3U) | — |
| 8 | `SiteForge/NavigatorOutline.swift` | SiteForge | C2 (QM, C3b, F2) | — |
| 9 | `SiteForge/NavigatorOutlineViews.swift` | SiteForge | C2 (C3b, E1U, E2U, F2) | — |
| 10 | `SiteForge/PageInspectorView.swift` | SiteForge | C1 (C3b, E3U) | — |
| 11 | `SiteForge/RenderedComparison.swift` | SiteForge | E1S (F1) | — |
| 12 | `SiteForge/SiteChrome.swift` | SiteForge | C3a (E2M) | yes |
| 13 | `SiteForge/SiteChromeCommands.swift` | SiteForge | C3a (F1) | yes |
| 14 | `SiteForge/SiteChromeInspectorSection.swift` | SiteForge | C3b (E1U) | — |
| 15 | `SiteForge/SiteChromeProjection.swift` | SiteForge | C3a | yes |
| 16 | `SiteForge/SiteChromeSheets.swift` | SiteForge | C3b | — |
| 17 | `SiteForge/SiteValueFormatting.swift` | SiteForge | E3M | yes |
| 18 | `SiteForge/WorkspaceCommandRegistry.swift` | SiteForge | E1U (F2) | — |
| 19 | `Tests/SiteForgeTests/AssetImportStagingTests.swift` | SiteForgeTests | E1S (F1, E3M) | — |
| 20 | `Tests/SiteForgeTests/NavigatorOutlineTests.swift` | SiteForgeTests | C2 (F2) | — |
| 21 | `Tests/SiteForgeTests/RenderedDiffTests.swift` | SiteForgeTests | E1S | — |
| 22 | `Tests/SiteForgeTests/SiteChromeTests.swift` | SiteForgeTests | C3a (C3b, E2M, F1, E3M) | — |
| 23 | `Tests/SiteForgeTests/WorkspaceCommandRegistryTests.swift` | SiteForgeTests | E1U (F2) | — |

- The six files marked "yes" are also listed in `MODEL_SLICE` of `scripts/check-architecture-boundaries.py` (headless
  Foundation-only type-check together with DocumentModel, CommandKernel, InsertionModel, TransformModel and
  CanvasRendererCore). They must be in the app target AND type-check in that slice.
- No other new files: `InspectorScopeSectionTests` is a new class inside the existing
  `Tests/SiteForgeTests/WorkspaceMaterialPolicyTests.swift`; `DragDropModel.swift`/`DragDropModelTests.swift` are existing
  files. Files that were planned and never created: `NavigatorPageGrouping.swift`, `ObjectPropertiesInspectorView.swift`,
  `InspectorScopeTests.swift`.
- `scripts/check-architecture-boundaries.py` reads `project.pbxproj`; run it after adding the files.

## 3. Consolidated Mac checklist (in this order)

1. **Git index** — section 1 above (`ls -la .git | grep -i index`, `git status`; `git read-tree HEAD` if needed). The
   owner kept the checkout in iCloud Drive (OD-186): run `git status` again before every commit.
2. **Add the 23 files** of section 2 to their targets.
3. **Build** the app and both test targets (Xcode 26.6 / Swift 6), then `python3 scripts/check-architecture-boundaries.py`.
   Nothing has been compiled: expect a first round of compile errors and fix them in the regions below first.
4. **Read the riskiest regions first** (gathered from every report's "Suggested first checks" / "Codex review notes";
   each report has the full numbered list):
   - Save path: `DocumentLifecycle.save(to:userSelected:)` automatic-snapshot hook — must never fail or slow a save when
     the setting is off (E1S 1); `projectGeneration` `didSet` (PBF 1); late-cancellation commit in
     `FoundationProjectFileCoordinator.coordinate` / `performSave` (Q02).
   - Export promotion: `LocalStaticBuildWriter.promote` / `replaceWithoutExchange` / `createAtEmptyDestination`
     (CanvasRendererCore ~1590–1670; F1 1), `StaticExportDestinationIdentity.current(at:)` `lstat`/`renamex_np` (Q03 1–3),
     `.destinationChanged(retainedItemPath:)` and (wave G) `.destinationTakenDuringReplace(movedAsidePath:)` exhaustive
     switches in BrowserPreview/WSM/CRC (PB2M 1–4, G1).
   - Schema 29 decode: `DocumentSerializer.decode` → `decodeReportingConversions`, `CanonicalInnerSpacing.migrateLegacyBoxPadding`
     and `migrateLegacyVariantBoxPadding`, `CanonicalBoxStyleNamespaceValidator` now REFUSES box padding (any leftover
     writer fails with `invalidBoxStyleState`) (E2M 1–3, F1 R10-F2); `CollectionField.init(from:)` key-set check (E1D 1);
     `ComponentLibraryFile` explicit `encode(to:)` must keep v1 output byte-identical (E3M 2).
   - Transform pipeline: WSM `beginTransform`/`beginPointerTransform`/`updatePointerTransform`/`canvasSpaceTransform` — left-to-right
     must stay byte-identical (E1U 1); laid-out-child handles and breakpoint-scoped pointer commands (PBM 1–3, PB2M 5–6).
   - Shared site header/footer: `EditingGraphResolver.editingPage` in 9 TransformModel registries and WSM
     `effectiveSelectedPageID`/`adoptSelectedPage` (C3b 1–3); exhaustive `PageRole` switches and `SiteChromeCommands` enum
     patterns (C3a 2–3; the `SiteChrome.swift:202` parse error was fixed 6:16 PM).
   - Canvas drawing: `CanvasContentTileLayer.draw` transparency-layer balance and `CanvasOpacityGrouping.steps` (F2 2, F1 2);
     `@AppStorage(...) private var showsObjectOutlines` in `NativeCanvasViewport` and `performAsCurrentDrawingAppearance`
     closure isolation (PBV 1–2); `WorkspaceToolbar.body` `ToolbarContentBuilder` with `#available` (PB2V 1).
   - Registry and menus: `WorkspaceCommandRegistry` `@MainActor @ViewBuilder static` builders and the private `Observed*`
     structs (F2 1); new `DocumentCommand.renameNode` case vs every exhaustive switch (C4 2).
   - Inspector and Navigator: `PropertiesPaneSections`, `InspectorSectionPersistence` publishing in `onAppear` (C1 3, 8),
     `InspectorLayerNameField` `.onReceive(editCommitRequests)` (F2 3), `ContainerLayoutCommandRegistry.contentBoxInnerSpacingMutations`
     batch order (E2U 1), `NavigatorView` generic row closures and `LayerDropDelegate` (C2 1–3),
     `CollectionItemTranslationForm` / `PageTranslationFields` builders (E3U 1–2).
   - WebKit: `RenderedPageRenderer` continuations (`evaluateJavaScript`, `takeSnapshot(with:)`) and off-screen window (E1S 2).
   - Lane Q compile risks: `StyleFieldNumberGrammar` (Q06 1), `ImageAssetReference` memberwise init (Q05 1),
     `FooterGroupContent.problem(in:)` patterns (Q09 1), `CollectionImport.readBounded` (Q10 1), `ProjectComparisonModel`
     `didSet` (Q13 1), `scripts/unattended-verification.py` export gate (QA).
   - Lane QZ (OD-189): WSM `websiteSettingsApplyIdentity` rebases Website Settings' Apply identity after a translation
     inside the sheet (no unit test; confirm against the "opening identity stays fixed" rule) and `PageTranslationFields`
     is now internal and hosted from WorkspaceShellView ([LANE-QZ](reviews/LANE-QZ-2026-12-01.md) notes 1–2).
   - Wave G (lane G1): the new `LocalStaticBuildWriteError.destinationTakenDuringReplace(movedAsidePath:)` case in the three
     exhaustive switches (BrowserPreview, CRC `diagnosticCategory`, WSM static build — the WSM arm was queued to lane G2) and
     the `replaceWithoutExchange(… afterMoveAside:)` seam; `DocumentLifecycleBackend.historyAfterUpgrade` (clean history
     baseline after an upgrade that converted Design padding; new `PersistedHistoryError.upgradedDocument`);
     `ComponentLibraries.recordingUpgradedDigests` / `storedContentDocument` (plain `JSONDecoder` of the stored pre-upgrade
     pages, called from `adoptMigration`); `SiteForgeClipboardEnvelope.init(from:)` version 8 → 9 after migration
     ([LANE-PG-G1](reviews/LANE-PG-G1-2026-12-01.md)).
5. **Focused suites** (196 new test methods, 0 removed, listed in [TESTING.md](TESTING.md#december-1-2026--new-tests-from-aws-quick-unverified)):
   - New classes: `SiteChromeTests`, `NavigatorOutlineTests`, `WorkspaceCommandRegistryTests`, `AssetImportStagingTests`,
     `RenderedDiffTests`, `InspectorScopeSectionTests`.
   - Wave G (lane G1) new tests: `CanvasRendererTests/testNoExchangeReplaceWhenTheDestinationIsTakenReportsNotExportedAndKeepsTheUsersItem`,
     `ClipboardTransferTests/testLegacyClipboardWithDesignPaddingMigratesToInnerSpacingAndReencodesAsVersionNine`,
     `DocumentLifecycleTests/testUpgradeThatConvertsDesignPaddingStartsACleanHistoryBaseline`,
     `ProjectPackageTests/testUpgradeRecordsMigratedLibraryDigestsSoPaddedCopiesStayCurrent`; strengthened
     `CommandKernelTests/testInnerSpacingUpgradeConvertsVariantOverrideAndUnsetOfDesignPadding` (summary wording) and
     `InsertionModelTests` header/footer fill pin; `python3 scripts/select-test-scope.py --self-test` (new mapping case).
     Lane G2's report lists its own.
   - Changed classes (run whole): `CommandKernelTests`, `CanvasRendererTests`, `CanvasTextRenderingTests`,
     `ClipboardTransferTests`, `DocumentLifecycleTests`, `DocumentLifecycleRaceTests`,
     `FileAccessBoundaryTests`, `InsertionModelTests`, `LaunchExperienceTests`, `PersistedHistoryTests`,
     `ProjectPackageTests`, `ProjectResourceTests`, `SelectionModelTests`, `TransformModelTests`,
     `WorkspaceMaterialPolicyTests`, `DragDropModelTests`, `BlankProjectTests`, `ArchitectureBoundaryTests`,
     `CanvasSettingsTests`, `AppMetadataTests` (ShellFocus order, three Inspector panes). Also run `CanvasViewportTests` and
     `SupportSettingsTests`: their test files did not change on Dec 1, but app files they cover did.
   - Tooling: `python3 -m unittest discover -s Tests/Tooling -p test_unattended_verification.py -v` (QA) and
     `SiteForgeTests/SupportSettingsTests/testAffectedScopeToolingGitAndInventoryRegressions`; the Chrome journey
     `TransformModelTests/testInteractionAndMotionRuntimesActualBrowserFocusTrapEscapePlacementAndReveal` (14 cases, Q11).
   - UI journeys: the 4 new ones (`testCollectionsImportFixtureAddToDraftApplyAndCancelJourney`,
     `testInspectorPanesOrderedSectionsCollapseRevealAndPageScopeJourney`, `testNavigatorOutlineSiteSectionAndPageOutlineJourney`,
     `testSiteHeaderPromoteEditUndoDetachUseSiteAndReopenJourney`), the strengthened `testToolbarCommandsExposeSelectedDisabledAndPreviewStates`
     and `testWorldGridArtboardHierarchyVisualJourney`, `testGeometryTransformPointerKeyboardNumericUndoRedoAndAccessibilityJourney`,
     every journey that uses `componentMenu("Page", "Copy Header/Footer to Pages…")`, and the Inspector journeys C1 lists
     (they navigate the old tab names).
6. **Full gate**: `./sf verify` (major features; required before the owner-requested commit).
7. **Schema 27/28 → 29** (one bump, clipboard v9; OD-185): open projects saved before Dec 1 (schema 27) and any schema-28
   dev documents; confirm no visible change, save, reopen. Include Design (box) padding cases — box only, container only,
   both equal, both differ, a Section with the defaulted 48 (keeps its Design padding, OD-167 interpretation), and a
   **component with variants that override or unset Design padding** (review R10-F2) — and check the upgrade details list
   each dropped value (lossless variant conversions are listed too; the summary says "Changed N value(s) during the
   upgrade"). Paste a clipboard copied by an older build (v8), copy the pasted objects again and paste (a v9 envelope now,
   R14-F1). Persisted undo history: a project whose upgrade converted Design padding opens with a clean history baseline
   and the notice "This project was upgraded from document schema N…" (wave G, R21-F3); in acb56b3 edit Inner spacing on a
   Section with Design padding, save, open here, press Undo — nothing to undo, Preview padding unchanged. An upgrade that
   converted nothing keeps its history (R10-F9). A project that imported a component library with a padded card shows the
   library as Current after the upgrade, before and after Save (R21-F1); a library exported here and imported into acb56b3
   is refused as a newer schema (R21-F7). Shared site header/footer: old projects open with every page on
   "This page only"; Make this the site header…, save, reopen.
8. **R10-F3 static-build golden comparison** (the source tests compare two schema-29 builds and prove nothing): check out the
   pre-E2 tree (restore point RP-2026-12-01-PE1 or the commit before wave E2), build, and for each legacy fixture used by
   `CommandKernelTests/testInnerSpacingBoxOnlyUpgradeKeepsStaticBuildByteIdentical` and
   `…/testInnerSpacingContainerOnlyUpgradeIsUnchangedAndStaticBuildByteIdentical` (box-only Frame, box-only Section with the
   defaulted 48, container-only Frame and Section) plus one connected page holding a content box, run
   `MultiPageStaticBuildPlanner.plan(document:)` and save every `files[i].path` + `contents` and `binaryFiles` as goldens;
   then at schema 29 decode the same schema-28 bytes and assert the plan equals the goldens byte for byte. Replace the two
   tautological `plan(migrated) == plan(expected)` checks with that comparison.
9. **Two lag measurements** (owner: lag is felt while panning/zooming and dragging the header/footer handle; release build,
   Instruments › Animation Hitches, before and after, target ≤ 16 ms P95, SF-1601-007):
   A — 5-s two-finger pan plus 5-s pinch on a page with 3–5 multi-MB photos and ~100 objects;
   B — 5-s drag of the header/footer height handle. Also the per-tick call counts in LANE-PB-PBV "Mac verification" 4
   (`adoptRenderPlan` 0 per drag tick, `rebuildObjectOutlines` 0 per pan frame), menu validation cost (R7-F6) and an
   OD-157 page-flow page with translucent containers.
10. **Visual pass** (Light, Dark, Increase Contrast; 1× and 2×):
    - accent colors and the native toolbar (Preview the one accent button, More tools selected surface — R5 notes the tint
      may not apply to a borderless `Menu` label), canvas context bars, Check Website warning colors;
    - Object Outlines (solid containers, dashed text/links, follow pan/zoom, never in Preview/export, View › Object Outlines
      persists), inline text editing with no stale glyphs (U7), one outline while resizing (U6);
    - Inspector panes Properties | Interactions | Accessibility, Page scope with nothing selected, scope header and breadcrumb;
    - nested Pages sidebar (Website section, groups, page outline at top level by default, badges, drop markers);
    - the site header banner "Site header · used on N pages · edits change every page", the Edit Site Header bar and the
      one-time hint;
    - right-to-left editing on a mirrored canvas (move, resize, inline text; Mirror Layout on at open) and E1U manual RTL checks 4–5;
    - translations UI (Collections Items Language picker and Missing markers, Page scope translation fields, Languages
      format sample line), Value Sources "Applies to its contents" caption, binding chips (opaque);
    - OD-189 (lane QZ): Website Settings › a page › Translations (title/description per language, Missing markers, fallback
      explanation, Apply / Use Fallback each one Undo step, the form's own Apply still succeeds after a translation, Escape in a
      translation field), Page scope › Search & Sharing "Translations" summary row and "Edit in Website Settings…" opening that page;
    - OD-190 (lane QZ): Collections › Export with CSV chosen shows the formula sentence (`collections.export.formulaNote`), hidden for JSON.
11. **ci-ui-timings**: `scripts/ci-ui-timings.txt` holds reviewer ESTIMATES for the 4 new journeys
    (`testCollectionsImportFixtureAddToDraftApplyAndCancelJourney 25`, `testInspectorPanesOrderedSectionsCollapseRevealAndPageScopeJourney 60`,
    `testNavigatorOutlineSiteSectionAndPageOutlineJourney 40`, `testSiteHeaderPromoteEditUndoDetachUseSiteAndReopenJourney 60`);
    replace them with the measured whole seconds from the first `.xcresult` (discovery now matches 185 UI tests = 185 lines).
12. **New Page picker focus**: the New Page sheet now has a Site/None segmented control above the name field (E3U); check
    `SiteForgeUITests/SiteForgeLaunchTests` New Page journeys, e.g. line ~1690 `waitForKeyboardFocus("page.editor.name")`,
    still get initial focus on the name field (with Full Keyboard Access the segmented control could take it).
13. **Other Mac-only checks named by the reports**: WebKit capture geometry and blank captures for Compare Versions › Visual
    (R1-F2/R9-F6); export on a volume without RENAME_SWAP (exFAT/SMB); offline ZIP in real browsers (Q12); container
    queries on static-layout pages in a browser (V19); OD-157 canvas vs Preview; VoiceOver passes (Q11, C2, E3U).
    Export with replace to an exFAT stick and an SMB share, twice each: the result, hidden `.siteforge-build-*` items, and
    (with a second process creating the destination after the move-aside) the "website was not exported … kept as <path>"
    message with the user's item at that path (R19-F1, R21-F2, R21-F9). From the final review: a Site page's shared header
    — click the empty part of its row (Header selected) and press its bottom handle (refusal with Edit Site Header)
    (R18-F1/F2); Website Settings › page › Translations — Return and Escape in a translation field (expected: Return applies
    that translation only, Escape discards that field only) and the sheet's Apply right after a translation (not refused as
    stale) (R18-F3, R18-F10); per-tick `SiteChromeProjection.composed` calls on a Site page during pan/zoom (R18-F4); Save
    while Import Assets / an image import runs (R21-F12); the Pages-tab keyboard order in
    `testKeyboardFocusTraversesWorkspaceForwardAndReverse` (R17-F1).
14. **ADRs** (wave G, docs lane): the reports' ADR amendment lines were applied (ADR-0014, 0018, 0020, 0031, 0041, 0071, 0073,
    0087, 0153 Amendment 2 + status, 0165 status/D7/Consequences, 0166 Consequences, 0169) and ADR-0171 (component library
    file version 2) was written; check them against the code. `scripts/select-test-scope.py` now maps the Dec 1 source files
    (R17-F7); `InspectorScopeSectionTests` is reached only through `WorkspaceMaterialPolicyTests.swift`.
    Then review every file in the manifest against its lane report before committing.
