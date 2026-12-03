# SiteForge coding handoff for AWS Quick

> **Mac first (Dec 1, 2026):** before building, follow
> [CODEX_MAC_CHECKS-2026-12-01.md](CODEX_MAC_CHECKS-2026-12-01.md): verify `.git/index`
> (iCloud renamed it), add the new Swift files to `SiteForge.xcodeproj`, then build and test.
> Review every file in [CODEX_REVIEW_MANIFEST.md](CODEX_REVIEW_MANIFEST.md) before committing (owner rule, Dec 1).

This file holds substantial implementation work for Quick when the owner
hands off the shared checkout. The [work queue](CODEX_QUEUE.md) owns routine
fixes and scheduling. [Testing](TESTING.md) and the
[implementation status](IMPLEMENTATION_STATUS.md) own verification and
delivery. [Historical handoffs](coordination/archive/CODEX_HANDOFF_HISTORY.md)
are archived.

**Keep this file current.** Whenever Codex or Quick changes code for a listed
prompt, update its status, remaining implementation work and evidence before
handing back or ending the session. Record partial progress even if testing is
pending. Cite the changed symbols, exact test selectors and any available run
ID or fingerprint. Move completed details to the implementation status or
existing review, and remove the finished prompt from the active list. Keep the
remaining prompt IDs stable.

Before coding, check the current queue, applicable
[specification](SiteForge-Specification.md), ADRs and
[owner decisions](OPEN_DECISIONS.md). Use one writer per file and start with
the earliest ready dependency. Reuse current models and entry points, preserve
on-disk compatibility and stable IDs, and keep edits transactional with exact
undo. Add focused regressions for changed behavior. Record which checks ran and
which are pending on the Mac. The current stabilization commit's failed-test
scope is recorded in the queue.

## December 1 AWS Quick Mac verification

Mac arm64 Xcode 27.2 build-for-testing passed after fixing the SVG
delimiter, private geometry helper, test actor isolation and locale
ID references. Full Verification `20261203-061911-fadf3d3a` started from
native Testing against frozen source fingerprint
`aa5ac5b6dd00bf4340a0024a67727c57a2031674e65c44c3209a9c8f56f54d30`.
Repository and 1,338 regular cases passed, with nine regular failures
recorded in the report. UI discovery timed out at Enable UI Automation.
The owner approved it and UI-only retry `20261203-062912-c2cc8900`
completed 185 journeys on the same source snapshot: 162 passed,
20 failed and three skipped. The
[queue](CODEX_QUEUE.md#in-progress--december-1-aws-quick-mac-review)
tracks the post-freeze compatibility, resource and scope corrections.
The replay app and source mirror are signed and fingerprint-matched
at `853385539774f60a55983b0570b48cad29a3e30c5e79256b13864be9be93cd7d`.
Regular replay `20261203-105352-9578d4c4` passed all nine failed selectors.
UI replay `20261203-105630-467c3149` started with the 20 failed selectors.
It finished with 12 passed and eight failed. Exact eight-case replay
`20261203-112958-4d32923d` at fingerprint `6c27e9281461…` passed heading
semantics, image import, page identifiers and shared Header editing. Four
UI cases remain. The receipts isolate compact control width, focus on a
native segment, and an unsupported positioned-flow fixture in Safari.
Exact four-case replay `20261203-115637-2049045b` cleared keyboard traversal
and practical-minimum layout. Compact Fill and Safari title parity passed
in `20261203-120746-1a89fd87` at fingerprint `3cf262e4fa84…`. Each of the
nine regular and 20 UI failures now has a focused passing receipt.

## Dec 1 lane Q summary (AWS Quick, unverified — not compiled)

On 2026-12-01 (9:35 AM–9:46 PM EST, incl. addendum lane QZ for OD-189/OD-190, then final review5 R14–R21 and fix wave G to
~11:59 PM) AWS Quick ran the prompts below with agents in waves, one owner per file: lane Q
(prompts 02–13, audit P1 #1 lane QA, follow-ups lane QU), Phase A/B UI bug fixes (PB*), Phase C/D Inspector, Navigator
and shared site header/footer (C1, C2, C3a, C3b, C4), the approved backlog waves E1–E3 (E1D, E1S, E1U, E2M, E2U, E3M,
E3U), fix wave F (F1, F2) after three read-only review rounds, addendum lane QZ, a final read-only review (R14–R21) and
the final fix wave G (G1 model/export/storage + docs, G2 UI/tests). Nothing was compiled or run (Windows PC, no Swift
toolchain) and Quick committed nothing. **Codex reviews all of it before committing** (owner, 3:20 PM EST).

- Start with [CODEX_MAC_CHECKS-2026-12-01.md](CODEX_MAC_CHECKS-2026-12-01.md): git index, the 23 new Swift files to add to
  the Xcode targets, build, riskiest regions, focused suites, schema 28→29 checks, the R10-F3 golden comparison, lag
  measurements and the visual pass.
- Every changed file, with lanes and reports: [CODEX_REVIEW_MANIFEST.md](CODEX_REVIEW_MANIFEST.md) (generated; do not edit).
- Decisions: OD-050–OD-190 in [OPEN_DECISIONS.md](OPEN_DECISIONS.md) (still Open: OD-070, OD-071, OD-120, OD-170; OD-189 and
  OD-190 were approved 9:35 PM EST and built by lane QZ, unverified). Document schema is now 29 (28 = shared site header/footer, 29 = all additive backlog keys; clipboard v9).
- New ADRs: 0153, 0165–0171 (0171 = component library file version 2, written by the docs lane in wave G). Lane reports: `docs/reviews/LANE-Q*`, `LANE-PB-*`, `LANE-PC-*`, `LANE-PD-*`, `LANE-PE-*`,
  `LANE-PF-*` (dated 2026-12-01); lane QD's doc pass and OD mapping: [LANE-QD](reviews/LANE-QD-2026-12-01.md).
- Work outside the numbered prompts (each unverified):
  - UI fixes (owner 11:31 AM): accent colors and native toolbar (PB2V, OD-173/178), canvas lag change checks, stale
    inline text and Object Outlines (PBV, OD-175), header/footer floor, empty-row clicks and laid-out-child resizing
    (PBC, PBM, PB2M, OD-174/176/177).
  - Inspector panes Properties | Interactions | Accessibility with Page scope (C1, OD-180); Navigator outline (C2, OD-181);
    shared site header/footer (C3a, C3b, ADR-0165, OD-165); Layer Rename/Lock (C4, OD-182); command registry and RTL
    canvas editing (E1U, ADR-0166, OD-166/OD-090).
  - Design-level findings left for Codex: [CODEX_QUEUE](CODEX_QUEUE.md#design-level-findings-for-codex-dec-1-reviews).

## November 27 stabilization checkpoint

The focused regular replays cover all 14 failures from the frozen baseline.
The last regular run, `20261127-151559-9508dcf9`, passed all three selected
methods. Native run `20261127-152034-6a7f2402` passed 11 of the 24
exact selectors. The Mac restart cleared the desktop obstruction. After
automation authorization, run `20261127-215622-86b1f7fd` passed nine
more methods. Container query status and the Snapshots-to-Compare flow
passed in `20261127-221824-6546a6d7`. Mixed fill and the minimum-width
fill Inspector passed on the final source in `20261127-223727-68efdf0a`. All original failed
selectors have passing receipts, and owner-local build `26.11.28` is
installed with the exact final source fingerprint.
[Focused delivery evidence](reviews/QUICK-INTEGRATION-2026-11-26.md#november-27-focused-delivery-scope).

## Active implementation prompts

### IN PROGRESS — Review the entire project document structure

Use SF-0301 through SF-0309 and the applicable component, asset, CMS and
versioning requirements. Cover the canonical document graph, the .siteforge
file format, and every path that writes or reconstructs the graph. Start
with the [Quick review manifest](CODEX_REVIEW_MANIFEST.md), the
[Mac review checklist](CODEX_MAC_CHECKS-2026-12-01.md), and prompts
02, 04, 05, 07, 08, 10 and 13 below. Work in bounded slices and cite the
exact requirement IDs for each repair.

1. **Map the source of truth.** Trace `CanonicalDocument`, its website
   pages and routes, node/layer ownership and order, Project and Website
   Settings, shared header/footer graphs, component definitions and
   instances, bindings and tokens, reusable styles, responsive and locale
   overrides, and asset references. For each, record the owner, stable ID,
   validation boundary, command and history path, and canvas/Preview/export
   projection. Check that scene-only state and derived graphs never leak
   into persisted authoring state.
2. **Map the entire .siteforge package.** Trace `DocumentSerializer`,
   `ProjectPackageStore`, `ProjectResourceStore`,
   `PersistedHistoryStore` and `DocumentLifecycleBackend`. Cover v1
   and v2 archive layout, manifest and page members, resource index and
   content-addressed sidecar, history, named and automatic snapshots,
   component libraries and compatibility metadata. Check unique member
   paths, roles, ordering, hashes, size limits and owner-bound replacement.
   Separate invalid canonical data, corrupt optional data, and genuinely
   absent or unavailable members using existing contracts and diagnostics.
3. **Review migrations and cross-project transfer together.** Verify schema
   28 shared site chrome and schema 29 additions, clipboard versions 2–9,
   history schema 4 and library formats v1/v2. Check identity and reference
   remapping, style and locale inheritance, resources, undo and future-schema
   refusal. Compare old fixture output before and after migration. Cover
   ordinary open, recovery, snapshot restore, duplication, Save As and
   clipboard separately. Keep original files and recovery artifacts intact.
4. **Prove atomic lifecycle behavior.** Exercise save, autosave, open,
   revert, recovery, replacement, resource import, conflict and cancellation
   at real commit boundaries. Check that an edit during a save preserves
   the committed fingerprint and independently retains later changes.
   Verify a second open of a saved or migrated copy has the same valid
   graph, routes, identities, resources and expected history. Record any
   owner decision needed for incompatible migrations or a policy change.
5. **Close confirmed gaps with regressions.** Start with the nine failures
   in `20261203-061911-fadf3d3a` and the prepared 15-selector replay.
   Prioritize shared site chrome, clipboard and recovery migration, save
   races and library protection, then snapshots, localization and page
   reuse. Distinguish defective implementation from stale fixtures. Preserve
   existing assertions, compatibility guarantees and performance budgets.
   After the current native collector releases the desktop, rerun only the
   failed regular and native UI cases through Testing for the December 3
   owner-authorized commit. Record passing receipts against the corrected
   source and leave the hosted gate intact.

**State:** Mac compilation is green for the prepared follow-up. The
post-freeze candidate includes clipboard, recovery-history, save/resource
and schema fixes. Their focused replay and the full document-structure
review are pending. Keep completed evidence in the
[Mac review queue](CODEX_QUEUE.md#in-progress--december-1-aws-quick-mac-review)
and update this task as the structural gaps close.

**First structural slice — snapshot resource ownership (SF-0301-004,
SF-0306-004, SF-1301-004/005).** The package resource index describes
expected files. Ordinary open may keep a descriptor while omitting
missing or corrupt bytes, so an index entry alone cannot authorize
restoring an absent asset from a snapshot. Trace restore through
`DocumentLifecycleController.restoreProjectSnapshot` and the existing
resource attachment checks. Reproduce with a real saved package and
missing sidecar bytes, then check that restore leaves the head, journal
and snapshot list intact. Preserve the established path for restoring
non-resource edits to a project with an already-missing asset.

The [document structure review](evidence/SF-PROJECT-DOCUMENT-STRUCTURE-REVIEW.md)
records the initial ownership map, confirmed faults, and receipt boundaries.
The latest compiled and signed candidate
`8124eab0cb28cc5f2359e46cf5feb466b0a4265830291c26dc18a767eba55b3a`
includes the indexed-resource restore guard and underscore-route parity
across page authoring, Preview and export. Its prepared replay covers
17 methods, including the earlier 15. Select only recorded failed methods
for the December 3 pre-commit replay after the current collector completes.
Keep the remaining checks in the requirement audit.

### 02 — Make project storage and recovery safe under interruption

**State:** Snapshot reopen repairs passed in `20261127-145357-166f25e7`. **Dec 1 (AWS Quick, unverified — not compiled):**
- Lane Q02 fixed late cancellation after a committed write: `FoundationProjectFileCoordinator.coordinate(at:intent:operation:)` delivers a writing operation's result instead of a CancellationError, and `DocumentLifecycleController.performSave` keeps the committed fingerprint for the same destination and restores presentation instead of leaving `.saving`. Selectors: `SiteForgeTests/FileAccessBoundaryTests/testFoundationCoordinatorDeliversCommittedWriteResultAfterLateCancellation`, `SiteForgeTests/DocumentLifecycleRaceTests/testPostCommitSaveCancellationRetainsCommittedOwnershipForNextSave`, plus the DocumentLifecycle/FileAccessBoundary/IdentityBoundFileSystem/ProjectPackage classes ([lane Q02](reviews/LANE-Q02-2026-12-01.md); see its correction note for the class of the four regression selectors).
- Lane PB-PBF: `save(to:userSelected:)` normalises a drained `.autosaving` phase (review R1 finding 1); `DocumentLifecycleController.projectGeneration` keys the canvas image cache. Selectors: `DocumentLifecycleTests/testSnapshotAndResourceSidecarRoundTripThroughSaveReopenRestoreAndSaveAs`, `DocumentLifecycleRaceTests/testInterruptedSaveKeepsSnapshotAndResourceSidecarRoundTripExact`, `DocumentLifecycleRaceTests/testCancelledSaveAfterDrainingExecutingAutosaveLeavesModifiedPhase` ([lane PBF](reviews/LANE-PB-PBF-2026-12-01.md)).
- Automatic snapshots on Save (OD-050 a, lane E1S) changed `DocumentLifecycle.save` — read that save path first (see prompt 13).
- Remaining: transfer, external-replacement and older-package coverage; design-level R1-F9 (resource install racing a save) in [CODEX_QUEUE](CODEX_QUEUE.md#design-level-findings-for-codex-dec-1-reviews).

Use SF-0301-004/005, SF-0306-004/005, SF-0307, SF-0309 and SF-1504.
Start with `DocumentLifecycle.swift`, `ProjectPackage.swift`,
`PersistedHistory.swift` and the file/resource-access paths. Trace reads
and writes from the native command through coordinated I/O and adoption.
Close confirmed gaps for transfer, Save As, external replacement,
revert/recovery, interrupted writes and supported older packages. Reuse the
existing identity-bound filesystem and migration rules. Review unknown
schema handling and corrupt optional members independently. Prove that
cancellation and invalid inputs preserve the previous document, history and
owned recovery state. Test round trips with snapshots and resource sidecars.

### 03 — Guard export destination identity and cancellation

**State:** Implemented by AWS Quick lane Q03 on 2026-12-01, unverified — not compiled. `StaticExportDestinationIdentity` (CanvasRendererCore.swift) records the confirmed item by device, inode and type. `LocalStaticBuildWriter.write` and `writeZipArchive` take `approvedDestination` and a `beforePromotion` test seam and re-check the identity just before promotion (`approvedItem`, `promote`); they commit with `renamex_np` `RENAME_EXCL`/`RENAME_SWAP` and remove the displaced item only when it is the approved one (OD-153). Website Preview's Export… and Export Zip… pass the identity through `BrowserPreviewController.export(approvedDestination:)`; the main Build window binds the panel confirmation too (`WorkspaceShellView.chooseDestination` → `WorkspaceShellState.writeStaticBuild` → `StaticBuildWorker.write`, applied before RP-2026-12-01-Q01; no test drives that path yet). `WebsitePreviewHTTPContent.byteRange` requires digits and saturates past `Int.max`. Later lanes: PB2M — a race after the final check reports `destinationChanged(retainedItemPath:)` and keeps the foreign item (ADR-0153 Amendment 1); PB-PBO — `fileWriteFileExists` → `destinationExists` in `promote`; PF-F1 — volumes without RENAME_SWAP never delete a raced-in item and a vanished destination creates the website (Amendment 2). Run `scripts/check-architecture-boundaries.py`, the `SiteForgeTests/CanvasRendererTests/testStaticExport…` selectors (9), `…/testBrowserPreviewExportRefusesDestinationChangedSinceConfirmation`, `…/testWebsitePreviewByteRangeClampsExtremeSuffixAndOpenEndedBounds` and the export regressions in the [lane Q03 report](reviews/LANE-Q03-2026-12-01.md); add an exFAT/SMB check. Remaining: a failed removal of the approved displaced item is still silent (R2-F4b, design-level). [ADR-0153](architecture-decisions/ADR-0153-export-destination-identity.md).

Use SF-1206-004, SF-1209-004 and ADR-0007. Start with folder/ZIP promotion in
`CanvasRendererCore.swift` and the destination handoff in
`BrowserPreview.swift`. Carry the selected target's identity from confirmation
to promotion. Reuse the established replacement boundary where applicable
and otherwise require a fresh decision when the destination changes. Test an
ordinary external replacement between staging and promotion, an initially
empty destination that becomes occupied, cancellation, failure and successful
replacement for both targets. Verify the foreign item and its contents survive
rejection. Retain only app-owned staging artifacts under OD-014.

### 04 — Protect component libraries and finish local reuse

**State:** Source exists. **Dec 1 (AWS Quick, unverified — not compiled):**
- Lane Q04 (audit finding 5): `ComponentLibraries.protection(in:documentID:)` returns `.copies` for readable or absent records and `.unverifiable(error)` for damaged, unsupported or foreign ones; `DocumentLifecycleController.checkLibraryCopies` checks every `libraries/` member and `ComponentLibraries.readOnlyViolationMessage(from:to:under:)` refuses any change to an existing definition or color token until File › Component Libraries… › Remove All Library Records. Selectors: `SiteForgeTests/ProjectPackageTests/testUnreadableComponentLibraryRecordsKeepDefinitionsAndTokensProtectedUntilRemoved`, `SiteForgeTests/DocumentLifecycleTests/testDamagedComponentLibraryRecordsKeepCopiesReadOnlyAfterReopenUntilRemoveAll` ([lane Q04](reviews/LANE-Q04-2026-12-01.md)).
- Lane QU: retained library damage is announced on open and shown in Components with a recovery button (`componentLibraryDamageMessage`, `ComponentLibraryDamageNotice`; `InsertionModelTests/testDamagedComponentLibraryRecordsAreAnnouncedWhenAProjectOpensUntilRemoved`). Lane PBF: snapshot restore stays refused meanwhile (OD-179; `DocumentLifecycleTests/testDamagedLibraryRecordsRefuseSnapshotRestoreThatChangesAComponentUntilRemoveAll`).
- OD-141 nested override paths (ADR-0168, schema 29): model by lane E2M (`ComponentOverridePaths.swift`), Inspector breadcrumb and Layers rows by lane E2U, asset-use/Detach fixes by lane PF-F1. Per-instance Fill/Border/Effects (OD-183): E2M/E2U compact editors, token references E3M. OD-142 variant text translations: E2M model, F1 validation fix, E3U cascade. OD-050 (c) library file version 2 with images/fonts: E3M core, E3U sheet listing. Selectors: the `CommandKernelTests/testOverridePath…`, `…testPageValueOnInnerInstance…`, `…testBrokenOverridePath…`, `…testComponentPathOverrideEdits…`, `…testInstanceAppearance…`, `…testDefinitionWithVariantsKeepsAVariantTextTranslationValid`, `ProjectPackageTests/testComponentLibraryVersion2CarriesImagesAndFontsWithLicenseAndFaceRules`, `TransformModelTests/testVariantTranslationCascade…` and `TransformModelTests/testInstanceAppearanceGroupIsReadOnly…` methods (full list in [TESTING](TESTING.md#december-1-2026--new-tests-from-aws-quick-unverified)).
- Remaining: the native customized-instance journey, scale budgets and update copy/paste/undo checks on the Mac; OD-141 choice/media/action/variant values from the UI, path slot supply and canvas drill-in; full appearance editors; variant translation editing UI; read-only protection of library-owned images/fonts (index v2). Reports: [E2M](reviews/LANE-PE-E2M-2026-12-01.md), [E2U](reviews/LANE-PE-E2U-2026-12-01.md), [E3M](reviews/LANE-PE-E3M-2026-12-01.md), [E3U](reviews/LANE-PE-E3U-2026-12-01.md).

Use SF-0901–SF-0907, OD-018/019/033/046. Inspect `ProjectPackage.swift`,
the `DocumentLifecycle.swift` library guard, the component command registry,
and the Components/Inspector entry points. First, distinguish absent records
from unreadable or unsupported records so imported read-only content stays
protected until explicit repair. Then close proven gaps in exposed properties,
nested instances, slot contents, variants, override reset and library
import/update/compare/detach. Extend only approved resource/dependency
representations. Verify old and new package schemas, rejection of cycles,
preserved instance intent, copy/paste and undo of a library update. Check
scale budgets and a native journey with independently customized instances.

### 05 — Unify asset usage, replacement and collection output routes

**State:** Partial — non-Mac slice built by lane Q05 on 2026-12-01, unverified — not compiled ([review](reviews/LANE-Q05-2026-12-01.md)). One reference index: `ImageAssetReferenceIndex` (ProjectResources) lists every use in one pass, collection items included as `ImageAssetReference.Kind.collectionItem` with `collectionID`/`itemID`/`fieldID`; the shell caches one index per authoring revision (`WorkspaceShellState.imageAssetReferenceIndex()`) for Uses, `imageAssetUsageSummary`, Reveal Usage (Collections opens on the item), Replace Asset Everywhere and `requestDeleteImageAsset`. `MultiPageStaticBuildPlanner.plan` drops the route of a template with no published item; `StaticBuildCompiler.compile` reports `collection-no-published-items`; Preview opens `WebsitePreviewEntry.path(for:document:plan:)`. Lane PB-PBO made collection findings name the collection by stable identity (`StaticBuildFinding.affectedCollectionID`) and lane PB2V opens Collections preselected from the finding; lane E2M counts collection field defaults and lane F1 path media values as asset uses. Selectors: `ProjectResourceTests/testReferenceIndexListsCollectionItemUsesWithStableIdentityAcrossUsesRevealAndReplacement`, `ProjectResourceTests/testReferenceIndexStaysWithinBoundsForManyAssetsObjectsAndCollectionItems`, `PersistedHistoryTests/testCollectionTemplateWithoutPublishedItemsLeavesNoDeadLinkAndIsReported`. Remaining: SF-1003-004 stays Partial (no diagnostic record, no UI test — review R3-F5/R8); the manual Assets/Collections/Preview check and timing of the scale fixture against the existing budgets; site-chrome image references labelled `.image` (R2-F10, design-level).

Use SF-0807-001–003/007, SF-1003-003/004 and SF-1201-007. Build on
`ProjectResources.swift` and the compiler's existing per-build reference
index. Reuse one revision-scoped lookup for Uses, Reveal Usage and replacement
disclosure, including collection-only assets with stable IDs. In the static
planner and Preview router, resolve links from emitted destinations and
surface the existing no-published-items finding for a template with zero
emitted pages. Test empty and unpublished collections, item routes, translated
and collection-only assets, replacement undo, missing items and many-asset
fixtures. Measure existing time and memory budgets without widening them.

### 06 — Implement transactional native style controls

**State:** The native mixed and inapplicable fill journey and six-stop minimum-width Inspector passed for the installed stabilization build in `20261127-223727-68efdf0a`; the one painted ramp per fill passed in `20261127-234016-1b7181ad`, `20261128-002320-2df2e3d1` and `20261128-004044-c93248cf` (the exact-source full run `20261127-235410-4d147154` was stopped under the owner's failed-only instruction; the two corrected metadata cases passed in `20261128-002056-9a8e3287`; owner-local build `26.11.28` is installed; the earlier failed-only gate applied to stabilization commit `0e61ec2`) ([queue](CODEX_QUEUE.md#done--one-gradient-ramp-per-fill), [evidence](evidence/SF-FAST-STYLE-AUTHORING.md#one-gradient-ramp-per-fill)). **Dec 1 (AWS Quick, unverified — not compiled):**
- Lane Q06: every style keyboard field uses one headless grammar, `StyleFieldNumberGrammar` (TransformModel.swift); `DesignStyleNumberText.parse` delegates to it; shadow text uses `ShadowInspectorDraftParser.text(for:)` (SF-0702-002/004, SF-0506-001). Selectors: `TransformModelTests/testStyleFieldNumberGrammarSharesOneStrictKeyboardGrammarAcrossStyleFields`, `TransformModelTests/testShadowInspectorDraftTextRoundTripsFractionalComponentsWithoutDrift` ([lane Q06](reviews/LANE-Q06-2026-12-01.md)).
- Lane PB-PBC (review R4-F1): in '.'-grouping locales '1.000'-style text is refused (`StyleFieldNumberGrammar.isAmbiguousGrouping`; `TransformModelTests/testStyleFieldNumberGrammarRefusesAmbiguousGroupingAndDisplaysUnambiguousText`). Lane QU: `hasUnchangedStyleNumericValue(locale:)` makes opacity/typography no-ops locale-safe (`TransformModelTests/testStyleNumericNoOpUsesTheStyleGrammarInACommaDecimalLocale`). Lane PB2V: container-query width/setting fields use the same grammar.
- OD-167 inner spacing is one value at schema 29 (lanes E2M/E2U): Properties › Layout › Inner spacing (`inspector.layout.container.padding`) also edits content boxes, the Design padding field is gone (`TransformModelTests/testInnerSpacingFieldMakesFrameAContentBoxEditsOneValueAndResetKeepsHistoryExact`). The Inspector itself was reorganized into Properties | Interactions | Accessibility by lane C1 (OD-180).
- Remaining: the architecture-boundary type-check, the style UI journeys in the Q06 report and a large-selection main-thread check; dead padding-draft code in `DesignInspectorFieldsView` to delete when compiling (R11-F14).

Use SF-0506–SF-0511 and SF-0701–SF-0705. Trace the controls in
`FastStyleControls.swift`, `WorkspaceShellView.swift` and the existing
style command registry. Consolidate draft/preview/commit behavior for fill,
stroke width, corner radii, gradient stops, spacing and typography where
existing controls diverge. Keep sliders live and make a completed edit one
history entry. Reuse the same numeric parsing and validation for keyboard
input, handle mixed and inapplicable selections correctly, and ensure an
external selection or revision change invalidates a stale draft safely.
Test precise repeatable values, Escape, scope change, mixed applicability,
reopen and exact undo/redo. Check large selections for main-thread work.

### 07 — Complete responsive authoring and resolver parity

**State:** Partial. Keep the passing regular scale evidence. Native width comparison, audit findings and value provenance passed in `20261127-215622-86b1f7fd`, and the container-query journey passed in `20261127-221824-6546a6d7`. **Dec 1 (AWS Quick, unverified — not compiled):**
- Lane Q07 closed three container-query parity cases: the responsive audit keeps breakpoint settings of an object a Show rule can reveal (`CanonicalResponsiveAudit.findings`); Compare Widths takes geometry and visibility from the drawn page (`ResponsiveBreakpointReviewPolicy.drawnPage`, `ResponsiveLayoutReviewPolicy.inspect(…drawnPage:)`, `ResponsiveBreakpointReviewWorker.prepare`); the value trace lists only applied rules (`CanonicalValueTrace.trace`). Selectors: `CommandKernelTests/testResponsiveAuditKeepsBreakpointSettingsOfARevealableObject`, `…/testCompareWidthsAppliesContainerQueryRulesLikeTheCanvas`, `…/testValueTraceOmitsAShowRuleThatPageFlowCannotApply`, then the CommandKernelTests, CanvasRendererTests, CanvasViewportTests and TransformModelTests classes ([lane Q07](reviews/LANE-Q07-2026-12-01.md)).
- OD-157 group opacity on page-flow pages built in fix wave F (lanes PF-F1 `CanvasOpacityGrouping`, PF-F2 tile/text draw + Value Sources note): verify the canvas draw against Preview on a page-flow page (`CanvasTextRenderingTests/testPageFlowContainerOpacityPaintsItsSubtreeAsOneGroupLikeBrowsers`, `CanvasRendererTests/testOpacityGroupingPaintsATranslucentContainerWithItsContentsOnlyOnPageFlowPages`, Mac check 4 in [LANE-PF-F2](reviews/LANE-PF-F2-2026-12-01.md)).
- Lanes PBM/PB2M/C1 (OD-177): laid-out children get size handles only and refuse moves; Tablet/Mobile pointer drags write breakpoint overrides (`TransformModelTests/testTabletPointerMoveWritesTabletOverrideKeysAsOneUndoableTransaction`).
- Remaining: real-browser geometry comparison, scale timing, OD-157 on automatic-sizing pages (owner), keyboard nudges at Tablet/Mobile still write Desktop keys (R4-F4, owner). Use the queue for remaining resolver work.

Use SF-0501–SF-0505 and SF-0601–SF-0606. Follow the existing resolver from
canonical fields through the scene, Inspector value trace, Compare Widths,
responsive audit and connected export. Fix one remaining cascade or
containment case at a time. Test boundary widths, inheritance/reset,
container queries, nested slots, fluid values, fixed/sticky output and
intentional overflow. Check explicit CSS-width changes, Escape, selection
identity, and undo/redo survival. Compare native canvas geometry with the
same authored content and widths in a real browser. Keep sampled or
unsupported cases identifiable in findings and pursue current scale budgets.

### 08 — Finish media, fonts and resource failure handling

**State:** Partial. **Dec 1 (AWS Quick, unverified — not compiled):**
- Lane Q08: image, SVG, font and media import refuse oversized files before reading and name a missing original (`ImageImportError`, `FontImportError`, `MediaImportError.unavailable`, category `file-unavailable`); CSS `image-set()` external references are removed (`SVGAssetSanitizer.hasOnlyFragmentURLs`); pasted SVG must be canonical sanitized bytes (`ClipboardImageDependency.validate`). Selectors: `ProjectResourceTests/testImportRefusesOversizedAndUnavailableOriginalsWithSpecificRecovery`, `ProjectResourceTests/testSVGSanitizerRemovesImageSetExternalReferences`, `ClipboardTransferTests/testClipboardSVGDependencyRequiresCanonicalSanitizedBytes`, then both classes ([lane Q08](reviews/LANE-Q08-2026-12-01.md)).
- OD-158 GIF website output built by lanes Q12 and PB-PBO (images, fills, video posters; `ProjectResourceTests/testGIFImportKeepsOriginalBytesAndPlansWebsiteOutput`, `…/testGIFVideoPosterIsExportedAndReferenced`); PB-PBO also reports intact SVGs cleaned by an older rule as `asset-svg-outdated` and records raster import failures (`MediaAssetOperation.imageImport`, `ProjectResourceTests/testRasterImageImportFailureRecordNamesItsRequirement`).
- OD-130 staged File › Import Assets… (files and folders, one undoable import) built by lane E1S (`AssetImportStaging.swift`, `AssetImportSheet.swift`, ADR-0170), reachable from the File menu/Quick Open by lane F2; `AssetImportStagingTests` (5).
- Remaining: the TIFF/HEIC editor-only message at import (OD-158; GIF export is built), UI tests for the font, media and SVG sheets, larger media behind OD-100.

Use SF-0801–SF-0807 and OD-045/100. Inspect `ProjectResources.swift`, its
import/export adapters and the native asset controls. Close approved
organization, replacement, image/SVG/vector, font and audio/video workflows
within documented format and size limits. Preserve originals and content
hashes. Review external SVG references, font license notes, fallback fonts,
poster/caption routes, missing/unavailable assets and sidecar save/reopen.
Test malformed or oversized files, duplicate import, unavailable originals,
an undoable replacement and supported-browser output. Keep larger media
behind OD-100 until a storage decision is approved.

### 09 — Complete footer composition and interactive effects

**State:** Partial (source only, unverified — not compiled). **Dec 1:**
- Lane Q09: footer groups go through one typed operation — `FooterGroupContent` (heading plus `.link`, `.contact`, `.address` and at most one `.qrCode`, validated by `problem(in:)`), `FooterContentCommandRegistry.prepareGroup(content:…)`, `FooterContentWorker.prepareGroup(content:…)`; presets (`FooterGroupPreset`, new `.address` "Visit Us") are starting values. Flow bounds are one set of constants (`CanonicalFlowGradient.radiusRange`, `strengthRange`, `strengthPercentRange`, `responseRange`, `returnSecondsRange`); the live preview's resting gradient is `FlowOutputConfiguration.staticBackgroundImage`. Selectors: `InsertionModelTests/testFooterTypedGroupContentCreatesOrdinaryNodesAndResourceWithExactUndo`, `…/testFooterTypedGroupContentRejectsInvalidContentAndCancellationWithoutMutation`, `…/testFooterPresetsUseTypedGroupContentAndKeepTheirStartingContent`, `…/testFlowBoundsAreSharedByModelControlsAndRuntime`, `…/testFlowPreviewStaticGradientMatchesCompiledFallbackForUnsortedStops` ([lane Q09](reviews/LANE-Q09-2026-12-01.md)).
- Lane QU: the Add Footer Section sheet adds custom heading, address and contact lines and an optional QR on any preset (`FooterGroupDraft`, `WorkspaceShellState.addFooterGroup`; `InsertionModelTests/testFooterGroupDraftBuildsPresetCustomAndOptionalQRContentForOneUndoableOperation`). Lane PB-PBC: links to removed sections and blank labels are refused; the QR URL message is exact (R4-F4/F5). Lane PF-F1: Add Footer Section explains how to edit the site footer.
- OD-159 closed (option A: contact lines stay plain Text). Remaining: the actual-browser Flow harness and the sample recipe's desktop/mobile, dark/light and reduced-motion/transparency parity; QR regeneration retargets sibling links equal to the old payload (R8-F11, owner).

Use SF-0508/0509, SF-0802, SF-1103/1104 and SF-1201. Start with
`FooterContent.swift`, `DecorativeEffects.swift` and
`DecorativeEffectsInspector.swift`. Unify pointer-reactive Flow radius,
direction, speed and pull so editor preview and generated runtime use the
same bounded parameters. Keep continuous gradients and alpha/theme
resolution consistent. Build one reusable typed operation for editable
footer groups, link/contact/address content and optional QR that creates
ordinary responsive nodes and assets. Verify QR payload, quiet zone, scannable
pixels and resource/undo integrity. Use the existing sample recipe and fixtures
to prove desktop/mobile, dark/light and reduced-motion/transparency output
parity. Leave sample art direction and manual review to the existing queue.

### 10 — Complete local CMS and authored-site localization

**State:** Partial. **Dec 1 (AWS Quick, unverified — not compiled):**
- Lane Q10: `CollectionImport.readBounded(_:limit:)` bounds the import read by bytes; item pages inside a language's address are reported (`CollectionTemplateFinding.Kind.languageRouteCollision`, `CollectionTemplates.findings`); lane QU warns in the Languages sheet and lane PB-PBO in Check Website (`collection-inside-language-address`). Selectors: `PersistedHistoryTests/testCollectionImportReadStopsAtTheSizeLimitWhateverTheFileReports`, `…/testCollectionItemAddressesInsideALanguageAddressAreReportedBeforePublish`, `…/testLanguagesSheetNamesCollectionsInsideADraftLanguageAddressWithTheFix` ([lane Q10](reviews/LANE-Q10-2026-12-01.md), [lane QU](reviews/LANE-QU-2026-12-01.md)).
- OD-080 part A (lanes E1D, E1U, E2M, E2U): collection CSV/JSON export (`CollectionExport.swift`), canvas binding chips, field defaults live at schema 29 with the Fields editor and Inspector "Value from collection"; import UI journey `SiteForgeLaunchTests/testCollectionsImportFixtureAddToDraftApplyAndCancelJourney`. Part B (lanes E3M, E3U): `CollectionItem.translations`, lists ordered on default values, Items-pane Language picker and translation form. Part C deferred.
- OD-090 part 1b (lane E1U): move, resize and inline text editing on the mirrored canvas (`RightToLeftTransformMapping`), Mirror Layout on at every open for a right-to-left default. Part 2 (lanes E3M, E3U): page name/title/description translations on the page root. OD-091 (lane E3M, ADR-0167): `SiteValueFormatting.swift` table, `formatNumber()`; samples in Languages (lane E3U).
- Website Preview already opens the shown language's address (ADR-0087). Remaining: UI journeys for Languages/Collections, OD-090 part 3 and the instance text-override translations, the OD-189 Website Settings › page › Translations box (decided 9:35 PM EST, built by lane QZ, unverified), CLDR check of the format table (R12-F8), canvas previews keep English formats; forms backends and connectors need decisions. Reports: [E1D](reviews/LANE-PE-E1D-2026-12-01.md), [E1U](reviews/LANE-PE-E1U-2026-12-01.md), [E3M](reviews/LANE-PE-E3M-2026-12-01.md), [E3U](reviews/LANE-PE-E3U-2026-12-01.md).

Use SF-1001–SF-1007 and OD-035–038. Reuse the collection schema, editor,
template routes, list pages, expression engine and local CSV/JSON import
implementation already in the checkout. Provide a native local import path
where missing, with preview/errors and atomic apply. Verify failed/partial
imports, stable item/route identity, empty and unpublished data, tokenized
expressions and guarded built-in functions, escaping, import size limits,
fallback locale, default RTL and language-specific Preview/output. Keep
forms authored and usable within the documented submission boundary.
Connectors or a real submission backend require the applicable service,
credential and data-handling decisions. Keep local acceptance independent.

### 11 — Complete authored interactions, motion and generated runtime

**State:** Partial. The browser-runtime journey passed all eleven behavior checks in `20261127-151559-9508dcf9` at fingerprint `31fbf5fea43c` after the Chrome test driver corrected key-event encoding. The hashed generated runtime is built as an unverified Code Forge candidate (lane V12b, Nov 26; ADR-0124 Proposed, OD-123). Lane Q11 (2026-12-01, unverified — not compiled) added three browser cases and Static Release parity to `TransformModelTests/testInteractionAndMotionRuntimesActualBrowserFocusTrapEscapePlacementAndReveal`: a "Broken action" fixture button whose only action lost its target stays disabled and inert (`interaction-target-missing`), a menu cleans up after item use and an outside click, and the same journey runs from `interactions-release/`, whose one `siteforge-runtime.<sha256>.js` names `motion events`, is repeatable and immutable, and is absent from pages without interactions. Helper checks (`Tests/Tooling/test_interaction_runtime_browser.py`) passed 8/8 in the cloud Python sandbox; the Swift test and the Chrome run (14 cases) are pending on the Mac. Remaining: page-flow browser parity, editor-side keyboard/command-registry evidence and the VoiceOver pass (SF-1101-006, SF-1105-002/-006 stay Partial), OD-070 and OD-071. [Lane Q11 report](reviews/LANE-Q11-2026-12-01.md).

Use SF-1101–SF-1107, SF-1205 and OD-039–042. Reuse the event/motion model
and runtime emitters, retaining bounded variables, no-script behavior,
reduced motion and keyboard access. Verify click and key paths, initial
and updated binding text, modal focus restoration, scroll reveal, disabled
or missing targets, cleanup, expressiveness supported by the approved slice
and connected/static-output parity. Finish the approved hashed generated
runtime bundle when ready. Prove repeatability, local route resolution,
cache identity and script absence where unused. Keep authored scripting,
later timeline/scroll effects and expanded variable scopes behind their
documented decisions. Test in real browsers with all relevant user assertions.

### 12 — Finish portable static builds and diagnostics

**State:** Partial. Prompt 03 is implemented, unverified (LANE-Q03, ADR-0153). **Dec 1 (AWS Quick, unverified — not compiled):**
- Lane Q12 built OD-158: `StaticAssetExportPlanner.plan(index:blobs:)` exports GIF with its original bytes as `assets/<sha256>.gif` behind the same size and SHA-256 checks, manifest, report and budgets as PNG/JPEG; TIFF and HEIC stay `asset-unsupported` with a specific explanation and repair (`StaticBuildCompiler.compile`). Lane PB-PBO fixed the two GIF gates (`isVerifiedAssetPath`, `StaticFillLayerStyleOutputEmitter.rule(for:)`) and made collection findings carry `affectedCollectionID`. Selectors: `CanvasRendererTests/testStaticBuildExportsGIFOriginalBytesAndNamesTIFFAndHEICUnsupported`, `CanvasRendererTests/testStaticOutputIntegrityManifestCachePolicyAndReferenceAudit`, `ProjectResourceTests/testGIFImportKeepsOriginalBytesAndPlansWebsiteOutput`, `CanvasRendererTests/testStaticBuildNamesIntactSVGFromAnOlderCleaningRuleInsteadOfCorrupt` ([lane Q12](reviews/LANE-Q12-2026-12-01.md), [lane PBO](reviews/LANE-PB-PBO-2026-12-01.md)).
- Shared site header/footer output (OD-165, lane C3a): `SiteChromeProjection` writes the site header/footer on every page that uses it in static builds, Browser Preview and every language tree with deterministic per-page identities (`SiteChromeTests/testStaticBuildOfSitePagesEqualsIndependentDeterministicCopies`, `…/testAPageThatDoesNotUseTheSiteChromeWritesByteIdenticalOutput`). OD-167 (schema 29) must keep export byte-identical for box-only and container-only documents — golden check R10-F3 in [CODEX_MAC_CHECKS](CODEX_MAC_CHECKS-2026-12-01.md).
- Remaining: extract the ZIP and open it offline in real browsers, verify links to nested/localized pages there; SF-1211-003 report → live editing target stays Partial.

Use SF-1201–SF-1211 and OD-042/120. Review `CanvasRendererCore.swift`,
`BrowserPreview.swift` and Check Website. Verify output from one immutable
plan through Preview, folder and ZIP after Prompt 03. Close supported
semantic HTML/CSS, metadata, SEO routes, sitemaps, profiles, build checks,
asset integrity and checksums, local serving, reproducibility and explicit
unsupported-feature findings. Use agreed limits and label any temporary
default. Build equivalent projects twice, compare file bytes/paths, extract
ZIP and open offline, verify links to nested/localized pages, and simulate
cancellation and failure. Verify the report points back to the right live
editing target and that invalid builds cannot publish or replace valid output.

### 13 — Finish local version inspection and review

**State:** Partial. Snapshot reopen and native File → Snapshots and Compare Versions passed in `20261127-145357-166f25e7` and `20261127-221824-6546a6d7`; retain those receipts. **Dec 1 (AWS Quick, unverified — not compiled):**
- Lane Q13: `DocumentLifecycleController.deleteProjectSnapshot`/`deleteAllProjectSnapshots` withdraw Restore Original (`forgetMigrationBackup()`) when the kept upgrade original is deleted; `ProjectComparisonModel` `baselineID`/`targetID` `didSet` → `discardResult(ifChangedFrom:to:)` (applied by lane QU 11:14 AM); lane PB2V announces the cleared result (`clearedForOtherVersionsAnnouncement`). Selectors: `DocumentLifecycleTests/testCompareVersionsComparesTwoStoredVersionsAndDiscardsResultsForAnotherPair`, `…/testSnapshotRestoreRefusesAMissingImageFileAndKeepsHeadHistoryAndSnapshots`, `…/testDeletingTheKeptUpgradeOriginalWithdrawsRestoreOriginal`, `…/testCompareVersionsAnnouncesAClearedResultWhenOtherVersionsAreChosen` ([lane Q13](reviews/LANE-Q13-2026-12-01.md)).
- OD-050 (a) automatic snapshots (`ProjectAutoSnapshots`/`ProjectAutoSnapshotIndex`, Save hook in `DocumentLifecycle.save`, flag `versions.automatic-snapshots`) and (b) rendered comparison (`RenderedComparison.swift`, Compare Versions › Visual, flag `versions.rendered-compare`) built by lane E1S (ADR-0169); File › Turn On/Off Automatic Snapshots and Compare Versions Visually… by lane F2; one 20-second deadline and the missing-image message by lane F1. Selectors: `RenderedDiffTests` (10), `ProjectPackageTests/testAutomaticSnapshots…` (2), `DocumentLifecycleTests/testAutomaticSnapshotsAreRecordedBySaveOncePerWindowAndRestoreAsOneUndoableChange` ([lane E1S](reviews/LANE-PE-E1S-2026-12-01.md)).
- Remaining: WebKit capture geometry and blank-capture checks on the Mac (R1-F2/R9-F6), the flag hides only the sheet section (R1-F4), index decode cost when off (R1-F7).

Use SF-1301/1306 and OD-043. Reuse `ProjectSnapshotsSheet.swift`,
`DocumentLifecycle.swift` and the current comparison view. Close named
create/rename/delete, reopen, comparison between two stored versions or current
and stored, and undoable restore that offers to keep the current head. Extend
visual comparison only through approved immutable snapshots and existing
renderer paths. Test exact identity, missing/corrupt records or resources,
asynchronous cancellation and stale results, and accessibility of both
structural and visual review. Keep network collaboration out of this slice.

### 15 — Remove measured hot paths and reliability hazards

**State:** Start from retained profiles and scale receipts. Advance one confirmed hotspot at a time. **Dec 1 (AWS Quick, unverified — not compiled; owner: the lag is felt while panning/zooming and dragging the header/footer handle):**
- Lane PB-PBV: `NativeCanvasViewport.updateNSView` single pass; `renderPlan` equal-and-composed skip; equality-guarded overlay inputs; `viewDidChangeEffectiveAppearance` plus accent/Increase Contrast observers; `viewDidChangeBackingProperties` → resize; U7 `applyInlineEditingTextVisibility()`; U5 `renderer.editor-outlines` (`CanvasObjectOutlinePlanner`). Selectors: `CanvasTextRenderingTests/testNativeViewportReassignedUnchangedPlanKeepsComposedTileLayers`, `…/testNativeViewportUnchangedOverlayInputsKeepOverlayLayers`, `…/testNativeObjectOutlinesAreEditorOnlyLayersThatFollowViewport`, `…/testNativeObjectOutlinesSkipOnlyObjectsUnderLiveTransform`, `…/testNativeInlineEditingHidesOnlyEditedCommittedTextLayer`, `…/testNativeTransformPreviewLayersFollowEachTickWithoutStaleOutlineAtZoom` ([lane PBV](reviews/LANE-PB-PBV-2026-12-01.md)).
- Lane PB-PBM: canvas image bytes cached per `projectGeneration` (`ProjectResourceTests/testCanvasImageBytesFollowPackageGenerationAcrossPans`); the first read per generation is still on the main actor (U2-E4 needs a Sendable API).
- Status: built, unverified, partial — not measured (review R4-F2). Measure Animation Hitches for pan/zoom on an image page and for the header/footer handle drag, before and after (steps in [CODEX_MAC_CHECKS](CODEX_MAC_CHECKS-2026-12-01.md)); also profile menu validation (~30 registry availabilities per Commands render, R7-F6) and OD-157 transparency layers during pan/zoom.

Use SF-1601/1602/1607 and SF-1902-007. Profile package open/save, active edits,
large component rendering, responsive audit and export on the approved
hardware/OS matrix under OD-001. Find repeated graph traversals, cache
invalidation gaps, unnecessary decoding and oversized retained results before
altering algorithms. Prefer revision-scoped indexes and bounded,
cancellable off-main work where they preserve deterministic output and
current-state checks. Verify original budgets, cancellation, stale results,
memory growth and macOS responsiveness on reproducible fixtures. Publish
before/after evidence to the existing review.

### 18 — Connect approved data sources and form destinations

**State:** Owner decision required for connected sources and destinations. Dec 1 (AWS Quick lane Q): no work on this prompt; still waiting for the owner decision.

Use SF-1005/1006, SF-1603/1604 and OD-037. Proceed after approval of the
provider, credential store, consent, retention and revocation design.
Start with the existing collections/import and form schema. Build explicit
adapter contracts and local fixtures first. Preserve stable bindings when
a source is offline or changes schema. Verify permission denial, revocation,
request cancellation, failed and retried submissions, duplicate submissions,
and the user's ability to see and correct a mapping or destination error.
Keep account creation, live credentials and deployment with the owner.

### 19 — Add owner-approved publishing, domains and rollback

**State:** Owner decision required for provider and deployment policy. Dec 1 (AWS Quick lane Q): no work on this prompt; still waiting for the owner decision.

Use SF-1210, SF-1208/1209 and OD-042. Begin after provider, credential and
deployment policy approval. Reuse the tested build artifact and integrity
manifest from Prompt 12. Define immutable releases, explicit preview versus
production destinations, promotion and rollback state transitions before
adding the provider adapter. Use a local fixture adapter to verify interrupted
uploads, a failed promotion, stale credentials and rollback to an intact
release. Add truthful native status and history. Leave live infrastructure
changes and production publication to the owner.

### 20 — Add approved collaboration and conflict resolution

**State:** Owner decision required for collaboration architecture and service. Dec 1 (AWS Quick lane Q): no work on this prompt; still waiting for the owner decision.

Use SF-1302/1303, SF-0306 and OD-043. Begin after approval of the sync,
offline, identity and merge architecture. Start with two local replicas,
the existing stable object IDs, transactions and checkpoints. Define merge
and replay semantics for edits, deletion, reconnect, duplicate operations
and incompatible schema before adding a service transport. Exercise
competing edits, repeat delivery, lost connection and conflict recovery.
Keep unsynced edits recoverable, surface conflicts, and verify that presence
does not mutate or overwrite canonical content.

### 21 — Finish approved review, roles and permissions

**State:** Depends on the approved authorization and collaboration contracts in Prompt 20. Dec 1 (AWS Quick lane Q): no work on this prompt; still waiting for the owner decision.

Use SF-1304/1305, SF-1603/1604 and OD-043. Reuse approved collaboration
identity and authorization contracts from Prompt 20. Add comments,
annotations, review states and approval records in bounded slices. Define
anchors to stable project, revision and node identities, plus behavior
for moved or deleted items. Verify read-only and revoked access, concurrent
review updates, approval transitions, and project-content redaction.
Network and account testing depend on the approved roles and service model.

### 22 — Implement the approved post-release extension system

**State:** Post-release milestone under OD-044; owner architecture review required. Dec 1 (AWS Quick lane Q): no work on this prompt; still waiting for the owner decision.

Use SF-1401–SF-1406 and OD-044. Begin after the approved post-release
milestone and permission/API review. Implement the declared-capability
manifest and out-of-process lifecycle, then a versioned read-only document
API, then approved mutation and export hooks through existing validated
entry points. Keep no-network defaults, capability revocation and clear
crash recovery. Use local extensions to verify the denied and allowed
paths, API compatibility, cancellation, timeout, undo and deterministic
output. Defer marketplace/account work until its policy and owner
permissions are settled.
