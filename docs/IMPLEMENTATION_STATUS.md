# SiteForge Implementation Status

## December 1 — AWS Quick lanes Q, PB–PF (all UNVERIFIED: nothing compiled or run)

Built in source on a Windows PC without a Swift toolchain; every line below stays unverified until Codex adds the 23 new
Swift files, builds and runs the named selectors on the Mac ([Mac checks](CODEX_MAC_CHECKS-2026-12-01.md),
[review manifest](CODEX_REVIEW_MANIFEST.md)). Requirement rows are not Met until a Mac receipt exists. Document schema is
29 (28 = shared site header/footer, 29 = backlog keys; clipboard v9). Lines are taken from each lane report's doc section,
with the reviewers' corrections applied (see the correction note at the top of each report).

**Lane Q (prompts 02–13, audit P1, follow-ups)**
- SF-0301-004/SF-0306-004/SF-1504-004 — late cancellation after a committed Save/autosave/recovery retirement no longer drops
  the ownership proof or strands `.saving` (`FoundationProjectFileCoordinator.coordinate`, `DocumentLifecycleController.performSave`;
  [Q02](reviews/LANE-Q02-2026-12-01.md)). Phase B PBF: a Save that drains a running autosave no longer leaves the phase at
  Autosaving; snapshot + resource-sidecar round trips covered by new tests (not run) ([PBF](reviews/LANE-PB-PBF-2026-12-01.md)).
- SF-1206-004, SF-1209-004, SF-0803-004, SF-1201-004 — export promotion is bound to the confirmed destination identity
  (ADR-0153, OD-153); folder and ZIP writers refuse a changed or newly occupied destination and keep the foreign item; races
  after the final check are reported as destination-changed (PB2M, Amendment 1) and handled on volumes without exchange
  (PF-F1, Amendment 2); Preview byte ranges are digit-only and saturating ([Q03](reviews/LANE-Q03-2026-12-01.md)).
- SF-0906 / OD-046 — unreadable, unsupported or foreign component-library records keep definitions and color tokens
  read-only until Remove All Library Records (audit finding 5, [Q04](reviews/LANE-Q04-2026-12-01.md)); SF-0906-004 the damage
  is announced on open and shown in Components (QU); snapshot restore and Restore Original stay refused meanwhile (PBF, OD-179).
  SF-0906 remains Partial.
- Prompt 05 — one revision-scoped asset reference index incl. collection items for Uses, Reveal Usage, replacement and delete;
  a template without published items leaves no dead link, reports `collection-no-published-items`, Preview opens Home; one-pass
  QR/media lookups ([Q05](reviews/LANE-Q05-2026-12-01.md)). SF-1003-004 Partial: stable identity + Open Collections built
  (PB-PBO, PB2V), diagnostic record and UI test pending.
- SF-0702-002/004, SF-0506-001 — one keyboard number grammar for all style fields (`StyleFieldNumberGrammar`) and drift-free
  shadow text ([Q06](reviews/LANE-Q06-2026-12-01.md)); '1.000' refused in '.'-grouping locales (PBC, R4-F1); locale-safe no-op
  checks for opacity/typography (QU; SF-0702-002 Partial, improved).
- SF-0602-003, SF-0605-003, SF-0606-003, SF-0704-003 — responsive audit, Compare Widths and the value trace follow container
  queries like the canvas ([Q07](reviews/LANE-Q07-2026-12-01.md)).
- Media/fonts/assets — missing originals are named (`file-unavailable`), oversized images/fonts refused before reading, SVG
  `image-set()` removed, pasted SVG must be canonical sanitized ([Q08](reviews/LANE-Q08-2026-12-01.md)); SF-0801-004 Partial
  (raster import failure record added by PB-PBO).
- Prompt 09 — footer groups use one typed operation (`FooterGroupContent`, `prepareGroup(content:)`) with address content and
  validated optional QR; Flow bounds are one set of constants; the live Flow preview's resting gradient equals the compiled
  static CSS ([Q09](reviews/LANE-Q09-2026-12-01.md)); the Add Footer Section sheet offers custom lines and an optional QR
  (QU; SF-0508/SF-0802).
- SF-1001–SF-1007 — `CollectionImport.read` reads at most 5 MB + 1 byte (`readBounded`); a collection whose address is a
  site language's address segment is reported in Collections, the Languages sheet (QU) and Check Website (PB-PBO)
  ([Q10](reviews/LANE-Q10-2026-12-01.md)). SF-1005-007 Partial (scale receipt pending). SF-1001–SF-1007 remain Partial overall.
- SF-1101, SF-1105, SF-1205 — missing-target, menu-cleanup and Static Release parity browser cases (14 total) in
  `TransformModelTests/testInteractionAndMotionRuntimesActualBrowserFocusTrapEscapePlacementAndReveal`; helper checks 8/8 in
  the cloud Python sandbox; Mac run pending ([Q11](reviews/LANE-Q11-2026-12-01.md)). SF-1101-006, SF-1105-002/-006 Partial.
- Website output — GIF images, GIF fills and GIF video posters export their original bytes (`assets/<sha256>.gif`, OD-158,
  lanes Q12 + PB-PBO); TIFF and HEIC are reported as unsupported with a repair; intact SVGs cleaned by an older rule are
  `asset-svg-outdated` ([Q12](reviews/LANE-Q12-2026-12-01.md), [PBO](reviews/LANE-PB-PBO-2026-12-01.md)).
- SF-1301/SF-1306 — deleting the kept upgrade original withdraws Restore Original; changing the compared pair discards the
  shown or running comparison (applied by QU) and is announced (PB2V) ([Q13](reviews/LANE-Q13-2026-12-01.md)).
- SF-1902-008 — local Regular and UI testing passes a stage only when every result bundle, including pause continuations,
  exported its per-test results; every expected selector exactly once, only policy-approved skips; stubbed Linux sandbox
  42/53 passed, 0 failed; macOS replay pending ([QA](reviews/LANE-QA-2026-12-01.md)).

**Phase B — UI bug fixes (owner 11:31 AM)**
- SF-0201-006/009, SF-1505-006, SF-1605-006 — editor colors: system accent and system red in the shared palette,
  paper-relative canvas/Preview decorations, one status-color source, native window toolbar, aligned canvas context bars
  (OD-173, OD-178; [PB2V](reviews/LANE-PB-PB2V-2026-12-01.md)). SF-1306-006 Compare Versions announces a cleared result.
- SF-1601-007 / SF-0407 / SF-0406 — canvas view change checks (plan, overlays, appearance), inline-edit committed-text hiding and
  editor-only Object Outlines with View › Object Outlines ([PBV](reviews/LANE-PB-PBV-2026-12-01.md)); image-bytes cache keyed by
  `projectGeneration` (PBM). Lag work: built, unverified, **partial** — not measured (review R4-F2).
- SF-0402-002/003, SF-0403-002, SF-0404 — canvas selection of header/footer empty areas; header/footer height floor on the
  canvas and in the Inspector (`CanonicalPageFlow.minimumHeight`), new Header/Footer fill #E2E7EF and 24-pt inner spacing
  (floor 72); resize preview in drawn space; laid-out children get size handles only and refuse moves from every input
  (OD-174, OD-176, OD-177; [PBC](reviews/LANE-PB-PBC-2026-12-01.md), [PBM](reviews/LANE-PB-PBM-2026-12-01.md),
  [PB2M](reviews/LANE-PB-PB2M-2026-12-01.md)).

**Phases C/D — Inspector, Navigator, shared site header/footer**
- Inspector: three panes Properties | Interactions | Accessibility with fixed, collapsible, per-window remembered sections;
  Page scope in every pane with nothing selected; scope header with breakpoint chip and breadcrumb; Geometry X/Y disabled for
  container-laid-out objects (OD-180; [C1](reviews/LANE-PC-C1-2026-12-01.md)). Built except site-wide definitions (not yet in
  Website Settings › Colors & Styles) — not Met.
- Navigator outline (OD-181): Website section, grouped pages, the open page's Header/Body/Footer contents, collapsible Layers
  tree with kind icons and badges, drop before/into/after ([C2](reviews/LANE-PC-C2-2026-12-01.md)).
- SF-0303/0304/0308/0806 (shared chrome) — PARTIAL (ADR-0165, OD-165): `PageRole.siteChrome`, `CanonicalSiteChrome`
  validation, schema 28 + no-op migration, `SiteChromeProjection` (static build, Browser Preview, every language, Check
  Website), `SiteChromeCommandRegistry`, new pages default to Site ([C3a](reviews/LANE-PC-C3a-2026-12-01.md)); canvas shows Site
  pages composed, Inspector edits of the site header/footer apply in place (slice C), Edit Site Header for move/resize/insert,
  Page › Header & Footer picker, promote/use/detach/delete sheets, Navigator Site badges, one-time hint
  ([C3b](reviews/LANE-PD-C3b-2026-12-01.md)).
- Layer Rename and Lock/Unlock as typed undoable commands (OD-182; [C4](reviews/LANE-PD-C4-2026-12-01.md)).

**Waves E1–E3 — approved backlog**
- SF-1005 export / SF-1001 field defaults / SF-1003 binding display (OD-080 A) — CSV/JSON export with Import round trip,
  `CollectionBindingDisplays`, canvas chips and import UI journey (applied by E1U), field defaults live at schema 29 with their
  editor ([E1D](reviews/LANE-PE-E1D-2026-12-01.md), E2M, E2U). OD-080 B item translations (E3M, E3U).
- SF-1301 automatic snapshots (OD-050a, ADR-0169: per-project setting, at most one per 30 min, 5 newest, additive
  `autosnapshots/` members); SF-1306 visual comparison (OD-050b, Mac-only WebKit verification); SF-0309 staged asset importer
  (OD-130, ADR-0170; files + folders, one undoable import, reachable from File › Import Assets… since lane F2)
  ([E1S](reviews/LANE-PE-E1S-2026-12-01.md)).
- SF-xxxx-006 command registry — PARTIAL (ADR-0166, OD-166): `WorkspaceCommandRegistry` drives the File-group sheets, Show
  History, New Page, Page › Header/Footer, Selection › Rename/Lock/Select Parent, View nudges (⌥⌘/⇧⌥⌘ arrows), the Mirror
  toggle and Quick Open; menus observe the window state (F2). SF-1007-002 / SF-1506-003 mirrored canvas editing
  (`RightToLeftTransformMapping`, OD-090 part 1b) ([E1U](reviews/LANE-PE-E1U-2026-12-01.md)).
- Document schema 29 (one bump): OD-167 inner spacing merge (one Inner spacing field), OD-080 A defaults, OD-141 nested override
  paths (ADR-0168), per-instance appearance (OD-183), OD-142 variant translations; clipboard v9
  ([E2M](reviews/LANE-PE-E2M-2026-12-01.md), [E2U](reviews/LANE-PE-E2U-2026-12-01.md)).
- Wave E3 (schema 29, no new bump): OD-080 B item translations, OD-090 part 2 page translations, OD-091 site formatting
  (ADR-0167; SF-1506-002 in model, Mac verification pending), OD-050c library file version 2 core, New Page Site/None,
  'Import N Assets' undo name, appearance token references; UI for each ([E3M](reviews/LANE-PE-E3M-2026-12-01.md),
  [E3U](reviews/LANE-PE-E3U-2026-12-01.md)).
- Addendum lane QZ (owner 9:35 PM): OD-189 page title/description translations in Website Settings › page › Translations
  (Page scope › Search & Sharing shows a summary); OD-190 CSV export formula sentence ([QZ](reviews/LANE-QZ-2026-12-01.md)).

**Fix wave F (after review rounds 2 and 3)**
- [F1](reviews/LANE-PF-F1-2026-12-01.md): export fallback never deletes a raced-in item (OD-153), a vanished destination is
  created; OD-157 grouping planner; site chrome determinism with interactions; Import Assets re-review, announcement and
  folder fixes; Compare Versions missing-image message and single timeout; variant Design padding migration (R10-F2) and
  variant translation validation (R10-F1).
- [F2](reviews/LANE-PF-F2-2026-12-01.md): review2 UI findings applied/adapted, OD-157 canvas drawing, registry menus observe
  the window, Import Assets… / automatic snapshots / visual compare commands, `scripts/ci-ui-timings.txt` lines for the 4 new
  journeys (estimates; replace with measured seconds).
- Last fixes by admin lane QM: R12-F1–F3 (library import identity conflict, page-key paste, unused results) and
  R13-F1–F3, F8, F9, F12 (appearance draft identity/scope/Escape, comments, New Page caption).

**Final fix wave G (after final review R14–R21)**
- [G1](reviews/LANE-PG-G1-2026-12-01.md): no-exchange export race now reports "not exported" and where the user's item is
  kept (`destinationTakenDuringReplace`, OD-153 / ADR-0153 Amendment 2); a schema-<29 upgrade that converted Design padding
  starts a clean undo-history baseline (R21-F3); imported library digests re-recorded on upgrade (R21-F1); v8 clipboards
  migrate to v9 envelopes; upgrade summary wording; Undo-label cleanup; ADR amendments + ADR-0171 (library file v2);
  `scripts/select-test-scope.py` maps the Dec 1 files. Unverified. UI/test-side fixes: lane G2 (its own report).

## December 1 AWS Quick Mac verification

Mac arm64 Xcode 27.2 build-for-testing passed after fixing the SVG
delimiter, private geometry helper, test actor isolation and locale
ID references. Full Verification `20261203-061911-fadf3d3a` started from
native Testing against frozen source fingerprint
`aa5ac5b6dd00bf4340a0024a67727c57a2031674e65c44c3209a9c8f56f54d30`.
Repository checks passed. The regular target finished with 1,338 passed,
nine failed and zero skipped. macOS authentication timed out during UI
enumeration. The UI-only retry `20261203-062912-c2cc8900` discovered
185 methods and started execution on the same frozen fingerprint after
the owner approved automation.

Post-freeze changes and pending coverage:

- SF-0308-004, SF-0309-004 — validate legacy clipboard inputs by their
  stored version before re-encoding migrated padding as v9. Require
  schema 29 for variant Inner spacing. Coverage in
  `ClipboardTransferTests` and `CommandKernelTests`.
- SF-0303-004, SF-0306-004, SF-0309-004 — require a fresh undo baseline
  when recovering migrated padding and refuse resource commits that would
  be overwritten by a pending durable save. Coverage in
  `DocumentLifecycleTests` and `DocumentLifecycleRaceTests`.
- SF-1902-007/008 — select `InspectorScopeSectionTests` from the file
  that actually hosts it and for changes to its mapped source. Six
  scope-selector self-tests passed within the 102-check tooling ledger.
- SF-1207-004, OD-189 — only consecutive translations applied from the
  open Website Settings draft advance its revision. A later translation
  cannot make a stale draft current after a separate edit. Coverage in
  `TransformModelTests/testWebsiteSettingsApplyFollowsOnlyTheSheetsOwnPageTranslation`.

The post-freeze build-for-testing and disposable Testing app signature
checks passed for source fingerprint
`27b02b3ca6e9f9f26daa80e6b638b461220024252790ca0bfd7c3dd746893aed`.
The owner authorized a failed-only delivery replay. All nine regular
failures passed in `20261203-105352-9578d4c4` at
`853385539774f60a55983b0570b48cad29a3e30c5e79256b13864be9be93cd7d`.
The baseline UI receipt finished with 162 passed, 20 failed and three
skipped. Exact failed UI replay `20261203-105630-467c3149` finished with
12 passed and eight failed. The next replay, `20261203-112958-4d32923d`, passed heading semantics,
image import, page identifiers and shared Header editing. Replay
`20261203-115637-2049045b` cleared keyboard traversal and practical-minimum
layout. Replay `20261203-120746-1a89fd87` passed compact Fill and Safari
title parity at `3cf262e4fa84bbab24a0af5a5427aef14c81252cd828074968aed28d6779e255`.
Every originally failed selector now has a passing replay. The earlier
passing cases were retained under the owner's failed-only verification
scope.
Build `26.12.03` was installed and signature-verified at that fingerprint.
GitHub Desktop delivered `1de0c0eadbd8e26baaba45e6760c5871278c64f3` to
`main`. [SiteForge CI run 47161869249](https://github.com/etejev/SiteForge/actions/runs/47161869249)
failed at compilation on Xcode 26.6 / Swift 6.3.3 before tests executed.
The fill picker scalar-binding follow-up (SF-0508-002/006, SF-0702-002/006)
passed a fresh arm64 and x86_64 build-for-testing on Xcode 27.2 / Swift
6.4.2. Both native fill and gradient journeys passed in
`20261203-130554-c460465b`. Hosted run 47181540721 on `de7eff7`
subsequently compiled both targets and reached test execution.
The five hosted regular failures passed locally in
`20261203-152410-5732fd9b`, including 25 real Chrome checks. The two
UI replay attempts reached XCTest discovery and were blocked while
enabling UI automation.
The one-case readiness probe `20261203-164123-a072d04a` reproduced the
same pre-execution block. The [hosted failure inventory](evidence/SF-HOSTED-RUN-131.md)
tracks all 38 confirmed UI failures and the remaining verification.
The follow-up noninteractive candidate compiled both test targets on
Xcode 27.2. Its sizing, Inspector, focus and Safari changes target 20
hosted assertions. The other 18 remain open, and all 38 still require
native acceptance. The evidence page records the exact source and local
checks. That stabilization pass left the installed build and hosted gate intact.

The owner-approved [verification profiles](architecture-decisions/ADR-0172-verification-profiles.md)
are implemented for SF-0201-002/008, SF-1605-008 and SF-1902-007/008.
Routine hosted CI selects five native journeys and full regular coverage.
Manual and version-tag CI retain the full eight-shard native coverage.
The Testing window shares the smoke catalog, keeps exact and full native
access, and records the chosen profile in its run history. Both test targets
compiled with Xcode 27.2, all 183 native catalog entries matched the built
test bundle, and eight accounting checks, 48 collector checks, and three
standalone Swift checks passed. The regular XCTest replay timed out before
executing a case. Native acceptance is pending.

[Hosted run #132](https://github.com/etejev/SiteForge/actions/runs/47217601176)
on `2b3d67c` recorded all 1,352 regular and all five smoke outcomes.
The only failure was Pages keyboard focus immediately after closing
Canvas Device Preview. The smoke journey now observes sheet dismissal
and uses the exact native-focus waiter. The focus contract and Preview
refresh checks still apply (SF-0201-006, SF-1201-006/008,
SF-1902-008). [Hosted run #133](https://github.com/etejev/SiteForge/actions/runs/47224051157)
confirmed that the sheet closed while the navigator overflow held
accessibility focus. Pages now has a dedicated native responder using
the existing tab presentation. The workspace router restores it in
the same key window after dismissal and drops stale requests. The
smoke journey now verifies both Done and Escape. Hosted confirmation
of the production repair is pending.

Chapter 3 review has started. A second Mac build-for-testing and strict
disposable signature check passed at
`8124eab0cb28cc5f2359e46cf5feb466b0a4265830291c26dc18a767eba55b3a`.
The candidate checks available snapshot blobs and accepts underscore
routes in Preview and export. See the
[ownership map and exact pending regressions](evidence/SF-PROJECT-DOCUMENT-STRUCTURE-REVIEW.md).

## Hosted test compilation

[GitHub Actions run 46113723458](https://github.com/etejev/SiteForge/actions/runs/46113723458)
at `acb56b3` stopped in compilation on the core job and all eight UI
shards. Xcode 26.6 could not infer the nested-component scale fixture's
property expression. The fixture now builds its coordinates and typed
properties in separate statements (SF-0901-007, SF-1702-008, SF-1802-008).
The app and both test targets compiled locally on arm64 with Xcode 27.2.
Local Full Verification `20261128-110022-d33776f1`
passed repository and build checks and all 1,150 regular tests.
macOS authentication timed out at Enable UI Automation before UI
inventory. Retry `20261128-111949-2fe7bd66` discovered both targets
and passed repository, build and all 1,150 regular tests again. Its
181-case native UI stage is running. The hosted receipt is pending.

## Gradient ramp editing

Owner-local build `26.11.28` delivers a single ramp for the active gradient fill, with native
colored stop buttons, direct Colors ownership, live drag and selected-stop
precision controls (SF-0508-002/005/006 and SF-0702-002/005/006).
Focused native acceptance passed 3/3 in `20261127-234016-1b7181ad`.
Repository and build checks passed. The owner stopped broad verification
and authorized replay of recorded failures. The two corrected website
metadata expectations passed in `20261128-002056-9a8e3287`.
All four native failures passed across `20261128-002320-2df2e3d1` and
`20261128-004044-c93248cf`. The installed app, harness and final replay
match fingerprint
`26604afb7f4792e979f543506539e3265db0dced0e68394a7ffd1ed8af1ee570`.
The metadata escaping checks cover bounded SF-1207-003/004/006.
[Verification and delivery evidence](evidence/SF-FAST-STYLE-AUTHORING.md#one-gradient-ramp-per-fill).

## November 27 — Focused stabilization verified

The frozen run `20261127-092146-994865f2` recorded 14 regular failures and
24 UI failures with three approved skips. The owner requested replays of
the failed selectors for this commit. All 14 regular selectors have passing
receipts across `20261127-142815-da0666b6`, `20261127-145357-166f25e7`, and
`20261127-151559-9508dcf9`. The native replay `20261127-152034-6a7f2402`
finished before the Mac restart with 11 passed and 13 failed. The exact
13-case follow-up `20261127-215622-86b1f7fd` passed nine more methods
after the owner authorized macOS automation. The four-case follow-up
`20261127-221824-6546a6d7` passed container queries and Snapshots-to-Compare.
Both remaining Inspector cases passed in `20261127-222758-966af0e1`.
All 14 regular and 24 native UI failures now have passing receipts.
Owner-local build `26.11.28` is installed and passed strict signature
verification. The app, testing harness and final two-case replay
`20261127-223727-68efdf0a` share fingerprint
`8f1d7ae12b92050568c82339681e26d3355fddc7a046b5fcd065b5650894bff0`.
The owner approved failed-selector verification for this delivery. Module
and release acceptance remain at their existing scope.
[Current queue](CODEX_QUEUE.md) and
[focused evidence](reviews/QUICK-INTEGRATION-2026-11-26.md#november-27-focused-delivery-scope).

## November 27 — Native regression triage (verification in progress)

The local gate reconciles complete XCTest results against the freshly
enumerated methods and uses the existing hosted skip policy (SF-1902-008).
All 43 collector checks passed, including an equal-count selector mismatch,
an unapproved skip, Xcode's bundle-prefixed inventory format, and resumed
segments with duplicate or missing results. The working tree also repairs
toolbar history routing, component self-insertion,
snapshot accessibility, Preview range handling and repeated static build
work. Repository checks and application and test-target compilation passed.
The staged replay build matches source fingerprint `968b33bf25a6`.
Native evidence for this source is pending.
[Affected checks and open failures](reviews/QUICK-INTEGRATION-2026-11-26.md#native-regression-triage).

## November 27 — Regular-suite regression repairs

The follow-up repairs slot detachment, collection title escaping and
interactive button hydration. Package reads reuse the validated migration
payload. Responsive audit consumes the same resolved page as the renderer.
Several fixtures now exercise the correct validation and replacement paths.
The fixed candidate needs an affected replay through Testing. See the
[integration review](reviews/QUICK-INTEGRATION-2026-11-26.md).

## November 27 — Faster local test feedback (SF-1902, SF-0501-007)

The Testing window defaults to affected features and has a native smoke
action for three existing journeys. Local XCTest runs enable per-case
timeouts, with hard limits for selected regular scale checks. The full gate
continues to require both complete targets. Connected export reuses the
navigation-owner index. Build and run evidence is tracked in the
[integration review](reviews/QUICK-INTEGRATION-2026-11-26.md).

## November 27 — Full Verification recovery (SF-1902)

The November 26 candidate passed repository checks and compiled. macOS
required UI automation authorization during discovery, so neither test target
executed. Full Verification now retains results from a ready target even if
the other is blocked, with the full gate still requiring both. The collector
passed all 39 checks. Retry `20261127-092146-994865f2` passed preflight and
repository checks on the frozen fingerprint `ecbc5d638369`. The working
candidate has since changed.
[Integration evidence](reviews/QUICK-INTEGRATION-2026-11-26.md).

## November 26 — Quick candidate integration (verification in progress)

Fixed Swift compilation defects in workspace initialization, rendering access
and test fixtures. Reduced allocation during page-size accounting and avoided
redundant transform validation. Added native snapshot/comparison coverage and
improved diagnosis of blocked test runs. The [integration evidence and coverage
map](reviews/QUICK-INTEGRATION-2026-11-26.md) distinguishes historical receipts
from current verification. Requirement status and the installed build are
unchanged pending full results (SF-0204, SF-0405, SF-1301, SF-1306, SF-1902).

## November 25 — Quick batch integrity repairs (verification in progress)

Corrected responsive slot-coordinate conversion and resized-copy editing origins,
strengthened showcase bounds coverage, declared the browser prerequisite and
repaired a Quick test compilation error. A WebKit delegate signature warning was
also corrected. New regression cases cover inherited coordinates, exact history
and rendered slot origins. App and complete test-target compilation passed for
Apple silicon and Intel, as did syntax/whitespace checks. Desktop access was
restored and the first native 19-selector run completed with 15 passed/four failed.
Failure diagnosis led to clipboard traversal, fixed-output positioning, navigation
sizing and fixture repairs. A separate replay blocked in Git preflight with no
test execution. Later 20-selector runs passed 19/20 while isolating the recipe.
Final affected replay `20261125-201323-26ef8307` passed all four selected methods
including actual-browser acceptance and showcase save/loading. The actual Start
Full Verification button launched `20261125-201801-d8042c0e`. Its UI discovery
stage blocked before either XCTest target ran. Final acceptance and installation
remain pending.
[Bounded requirements, changes and verification checkpoint](evidence/SF-QUICK-BATCH-INTEGRITY.md).

## November 25 — Code Forge batch 01 candidate (unverified)

Owner-requested assistance while Codex was paused. Code Forge added a
reproducible Aurora Flow showcase recipe (test target) with two new core
selectors, `BundledSiteTemplates.auroraFlowID/auroraFlowURL`, a Start choice
that stays hidden until reviewed sample bytes are bundled, two missing UI
entries in the hosted timing manifest and Safari pre-open for the fast-style
gradient journey. A temporary hosted branch of the whole working tree
(`quick/batch-01`, commit `fe77e61`) passed its build step on two UI shards and
was then deleted by the owner with draft PR #1; no test results were kept.
Batch 02 added five core selectors and an actual-browser Flow runtime harness.
Nothing has a native Testing receipt; no installation, local commit on the Mac,
visual acceptance or module-status promotion is claimed.
[Code Forge activity](coordination/CODE_FORGE_ACTIVITY.md).

## November 22 — fast visual styling candidate in progress

The owner-priority styling slice (bounded SF-0506-001–008, SF-0508-001–008,
SF-0701-001–008) has reproduced and corrected compressed native diagonal
geometry. Nine initial focused methods and a later seven-method native boundary
receipt passed at their distinct exact sources. Actual slider/undo/redo/keyboard/
save and gradient/native Preview/Safari/save-reopen journeys passed. Native
reconciliation follow-up found an unchanged displayed hex value opening a hidden
quantized color preview. Its actual native opacity/ordered Undo/Redo journey
passed at source8b7e in `20261122-033811-f11bc3de`. A separate Colors panel
order-out lifecycle case now has an active-session cleanup correction pending
replay. Full acceptance, full verification and replacement install remain pending.
The verified installed baseline is still `9883ae6d6c5f…`.
[Work and exact receipts](evidence/SF-FAST-STYLE-AUTHORING.md).

The owner expanded the assignment to authorable mouse-reactive gradients,
flexible ordinary footer groups, local QR resources and a fresh editable glassy
Aurora showcase. Its first executed Start Regular scope passed seven of eight
methods: typed effects/history/output, responsive ordinary footer groups/copy,
real QR decoding/quiet-zone/regeneration/output checks and nested tooling are
green at their exact source. Colors order-out lifecycle remains in repair.
Native visual/runtime acceptance and showcase completion are still pending.
[Implementation receipts and remaining gates](evidence/SF-INTERACTIVE-GRADIENT-SHOWCASE.md).
Only a verified reviewed local commit is authorized after final acceptance;
remote GitHub actions remain reserved for the owner. No requirement module
status is promoted by this in-progress slice.

## November 22 — native UI consistency verified and installed

Owner-local build 26.11.22 uses semantic macOS gray native surfaces and preserves
approved geometry and authored website data. Testing's peers, stable controls,
concise scope/outcome, selected/live history, exact report routing and helper
appearance are verified. Actual blue-fill contrast is 3.25:1–5.13:1 in sampled
active/inactive Light/Dark states. The final source passed its Settings/Testing
UI replay and 1 XCTest + 88 nested tooling checks through native Start; distinct
unaffected 53-core/five-appearance and nine-journey receipts are retained.
Strict app/helper signatures and matching installed source/harness fingerprint
`9883ae6d6c5f068ff1346ac937918a75fea594ebd050c44067f89d441cfd4606` pass.
Installed Settings/CLI/report smoke and clean native captures pass. Coverage is
bounded to SF-0201-003/006/008, SF-0203-006, SF-0206-003/006/008,
SF-0303-006, SF-0701-006, SF-1503-006, SF-1505-006 and SF-1607-006/008;
module status is unchanged. [Evidence](evidence/SF-NATIVE-UI-CONSISTENCY.md).

## November 21 — affected scope verified and installed

Bounded SF-1902-007/008 correction retains deleted/renamed Git paths, rejects
missing suites and validates every executable method against the new build.
Unresolved UI/CLI review requires explicit choice; headless affected execution
uses the same inventory guard. Native Start passed 87 nested tooling checks;
18 unaffected native methods and the installed affected preview are retained.
Build 26.11.22 has verified signatures and source/harness identity. Module status
is unchanged. [Evidence](evidence/SF-AFFECTED-TEST-SCOPE.md).

## November 21 — local-worker evaluation

OC-001 produced no patch or completed checks after a response timeout and
invalid stream termination. Its unchanged isolated source was verified; no
worker implementation was integrated. Codex continues development, and the
scope-selection issue remains queued. This assessment supports SF-1902-007/008
without expanding module status. [Evaluation evidence](evidence/SF-OPENCODE-EVALUATION.md).

## November 21 — native Testing window verified and installed

Owner-local build 26.11.22 is installed with strict app/helper signatures and
matching source/provision fingerprints. Settings opens a native Testing window
before a run; regular/UI/exact/affected scopes, explicit full verification,
shared history, persistent reports and reviewed local CLI requests are covered.
Preparation uses distinct activity and measured estimates without old counts.
The installed run passed 17 code methods; the Settings replay and retained
Safari journey passed. Forty-nine tooling checks, native controls/click-through,
complete repository checking and installed report retrieval pass. No CUA
permission dependency remains. Bounded SF-0206-002/003/004/006/008,
SF-1607-002/004/008 and SF-1902-007/008 support does not expand module status.
[Receipts, scope reuse and captures](evidence/SF-TESTING-PROGRESS-MONITOR.md).

## November 21 — native interface redesign verified and installed

The full gate passed 895 core and 167 UI tests with three approved skips.
Build 26.11.21 is installed and matches the verified source fingerprint.
The retained xcresult has a missing object. Complete log accounting and
the installation receipt are recorded in the linked evidence.

Source covers the Start lifecycle, workspace navigation, contextual page actions,
Page Background, App Settings, and Website Settings. The focused workspace
replay passed forward and reverse native keyboard traversal and the shared
Page Background fill and history journey. See the exact requirement clauses,
capture receipts, and remaining gates in the
[redesign evidence](evidence/SF-NATIVE-UI-REDESIGN.md).

## November 15 — local component usage notes

Bounded SF-0907-001/002/003/004/005/006/008 coverage adds optional
definition-root usage notes, native inspection and editing, transactional
Apply and Clear, and graph duplication and local transfer. Project schema
20 and clipboard v3 validate the new property. Compatible older content
opens with no authored note. The integrated native Details journey passed.
The full local gate passed 895 core and 167 UI tests, with three approved
owner skips and zero failures or unrun. The broader SF-0907 module remains
Partial.
[Usage notes evidence](evidence/SF-0907-LOCAL-USAGE-NOTES.md)

## November 9 targeted checkpoint

The completed ordinary full run passed 888 non-UI and 163 UI tests, with
four UI failures, three owner opt-in skips, and zero unrun. The exact four
failed UI methods passed replay on the checkpoint candidate after bounded
test-only fixes to native menu targeting and minimum-width dragging.
See [the failure inventory](evidence/SF-LOCAL-BUILDER-FULL-INVENTORY-20261102.md)
for the SF-0406, SF-0501, SF-0507, SF-0806, SF-0902, and SF-0905 evidence.
The owner deferred fresh full local verification for this checkpoint;
no requirement status is promoted by combining the two receipts.

## November 14 — desktop closeout

Page Editor Select All passed exact native replay (SF-0203-006,
SF-0303-006, SF-1503-006). Workspace traversal passed forward and reverse,
including the actual native toolbar and empty-canvas stops (SF-1505-006).
The fresh full local run passed both keyboard journeys, both connected
chrome slices, and all six Safari selectors (SF-0806-006, SF-1203-003/006,
SF-1211-004). It recorded 890 core passes, 167 UI passes, three approved
owner Dark Flow skips, zero failures, and zero unrun. Hosted OD-031
verification remains open (SF-1605-008).
[Desktop evidence](evidence/SF-LOCAL-BUILDER-FULL-INVENTORY-20261102.md#november-14-desktop-closeout-replay)

## November 14 — connected Header/Footer spacing

Model and native selectors passed. Inner Spacing and Link Spacing
retain their originating viewport and recover stale drafts through
Escape/Cancel. Clean values follow the active responsive source.
See the [requirements and exact selectors](evidence/SF-LOCAL-BUILDER-CONNECTED-SPACING.md).

## November 14 — connected Header/Footer height

Model and native selectors passed. The existing bottom-edge and
Inspector paths keep height edits in their originating screen size. An
unchanged drag leaves inherited height and history intact. See the
[requirements and exact selectors](evidence/SF-LOCAL-BUILDER-CONNECTED-HEIGHT.md).

## November 14 — keyboard source pass

Page Editor Select All validation now receives scene-scoped draft focus
(bounded SF-0203-006, SF-0303-006 and SF-1503-006). The exact menu test now
checks that selection preserves the field value and cancel leaves the
existing page identity intact. See the desktop closeout above for native
runtime acceptance and the Pages → Layers Tab result (SF-1505-006).

## November 14 — local verification recovery

Bounded SF-1902-007/008: the repository scanner now prunes its existing
directory exclusions before descent. The traversal regression confirms an
in-scope nested finding and checks that excluded trees are never opened.
An in-scope directory read failure now produces a redacted finding and
causes a nonzero verification result.
SF-LOCAL-BUILDER-012–016 remains Partial. See the
[current acceptance evidence](evidence/SF-LOCAL-BUILDER-FULL-INVENTORY-20261102.md#november-14-resumed-acceptance)
for the local toolchain and OD-031 hosted receipt boundaries.
The full gate reached all 888 core and 170 UI methods. Six Safari
prerequisite failures, two reproduced native keyboard failures, and one
event synthesis failure that passed on exact replay keep the gate non-green.

## Current closeout —2026-11-02, focused repairs pass; final gate pending

All27 original failed methods now have exact passing focused receipts. Both
native selectors pass511.484s/50.786s, including Header geometry, real pointer,
keyboard/Escape/focus,320/430/768 and actual destinations. Final-source checks
pass4 code plus1 UI;19 originals were visually reviewed. The repair uses true
Header/Footer ancestry in the same Preview host and the resolved popup width;
no canonical mutation, fake AX geometry, host or browser-output replacement.
Bounded SF-0806-006, SF-1203-003/006, SF-1211-004 remain Partial outside this
slice. OD-029 approval is recorded; final `./sf verify` and reviewed commit/push
remain pending. The failed inventory and earlier pause notes below are history.

Stable-source full `./sf verify` completed exit65. Repository/build pass;
unit880 passed/6 failed, UI146 passed/21 failed/3 owner-session skips; combined
1026 passed/27 failed/3 skipped of1056. Strict generated-browser pixel journey
passes1011.238s and grid/artboard passes44.329s in this inventory. Native Header
pointer remains unresolved. Component-search overflow and Where Used row
activation now have exact passing focused receipts; other failures are
classified in the [ordered repair receipt](evidence/SF-LOCAL-BUILDER-FULL-INVENTORY-20261102.md).
No collector is active. The original presentation comparison now passes1/1,
972.799s, with matched viewport and all four pixel comparisons zero. Both
storage-backed retries pass2/2,68.844s/255.725s;23 originals were reviewed.
25/27 original failed methods now have passing focused receipts. Only the two
native Header selectors remain paused under OD-029: AppKit reaches the visible
control but XCTest rejects AX hittability; temporary tracing is removed.
11GiB is available. Further native investigation needs separate authorization.
No completion/commit/push claim. Historical notes
below describe prior states, not current running work.

### Pre-inventory receipt

Owner completed Xcode setup; its readiness check and the previously blocked
fixture now pass. Current focused output checks pass2/2 (0.116s). Shared menu
CSS now uses intrinsic details-content grid overlap where supported, preserving
canonical geometry/runtime and keeping the existing positioned fallback for
older engines. Private Header/Footer originals at320/430/550 show closure,
upward Footer placement and real About navigation; this does not replace the
strict real-app pixel gate, which subsequently passed after a diagnostic-only
Inspector readout repair. Native Header ordinary-pointer acceptance remains
unresolved. Repository checks passed before these latest edits; the final
documentation-inclusive full gate is still required. No commit/push yet.
The following candidate/startup entries are historical, not the current state.

## Popup overlay candidate —2026-11-02, not integrated

Private grid-overlay refinement closes the minimal Header popup through pointer
and Space/Escape without Header/document reflow; left panel crop returns0/6300
changed. This is not strict full-panel acceptance. Real Header/Footer fixture
source compiled but executed0 tests: sampled XCTest IDE-session preparation wait,
then scoped cancellation/termination, exit143. Footer, exclusivity, destinations
and320/430/wider proof remain pending; shared production CSS/runtime unchanged.
Eight originals reviewed; exact receipt retained. No new passing test total,
full verification or Git action. Historical strict failures remain authoritative.

## Minimal menu reproduction —2026-11-02, diagnostic only

One new exact compiler-fixture regression passes1/1,0.034s; recorded separately
from historical43-code/7-of8-native evidence. Six native browser cases narrow
the unresolved residue to generated absolute-popup presentation: stock controls
close visibly, while generated unchanged/readout/stable-absolute cases do not.
Static positioning closes but changes popup layout and is not a product fix.
No production rewrite or UI-test startup retry. Eighteen valid originals reviewed;
strict failures remain. See the source-first reproduction section in the current
012–016 focused evidence. Full verification remains required/deferred.

## Same-artifact presentation comparison —2026-11-02, unresolved

Ordinary Safari and RDM were independently inspected on the same cached private
artifact at an actual548×516 CSS viewport, explicit main-page Inspector context,
with no reload or production mutation. Both still show menu panels after trusted
Escape despite closed DOM/AX state. A later RDM capture322s after closure retains
the residue. This rules out an RDM-only explanation, not a specific compositor or
capture cause. No safe production correction is established; stop new speculative
experiments and retain the strict failed pixel gate. The compact comparison UI
method compiles, but two launch attempts executed zero tests (automation-mode
initialization timeout). Native observations are not XCTest passes. Detailed
context, original-image names, metrics and cleanup are in
[the comparison receipt](evidence/SF-LOCAL-BUILDER-012-016-FOCUSED-ACCEPTANCE.md#same-artifact-native-safari-presentation-comparison--2026-11-02).
No runner remains active. Full verification is required but deferred; no Git,
install, owner data or coordinator files changed. Primary native7/8 and distinct
passing code43 remain unchanged. Earlier receipts below are historical.

## Newer013 browser correlation — Partial,2026-11-02

FINAL: the new actual-pixel gate fails1/1,106.962s in
`focused-8bc86f35-54f4-494c-985e-15d9244794b0`:1855/33600 former-panel
pixels differ after Escape (allowed33), while DOM/focus/hit checks pass. A unique
visible fixture prefix rules out an older Home document; the exact recording
frame shows the same residue. Earlier assertion-only passes below are NOT the
current method's acceptance. No active run; no accepted visual fix. Preserve
this failure and the pixel gate. See the focused receipt's Final pixel gate
section for original filenames, interrupted scaling attempt and next bounded
same-artifact/non-RDM investigation. No full gate/Git/install was run.

Actual shared runtime HTTP delivery, trusted Escape, DOM closure/expanded=false,
focus restoration and rendered-frame timing are proven by focused tests.
Visual closure remains failed even with screen capture before Inspector.
Rejected explicit closed CSS is removed; no speculative production runtime fix.
New root/nested HTTP regression passes; accumulated distinct code43/native7of8.
Exact receipts and original images: current012–016 focused evidence. Full
verification remains mandatory/deferred, not passed.

## 012–016 focused acceptance — IN PROGRESS

2026-11-02 boundary update: Header ordinary XCUI click remains failed; Footer
ordinary click, keyboard/focus and About navigation work independently. Native
hit/coordinate observations agree, public remote hit query unavailable-25211;
no further production rewrite retained. Current-control regression1/1 and
independent measured-Safari companion1/1 pass, final test compilation succeeds.
Browser CSS320/430/768 and menu navigation are observed, but after-Escape panels
remain painted in originals despite focus assertions. Closure/complete visual
acceptance remains open. Exact results, all rejected experiments and nine image
names are in the focused receipt.42 code/7 of8 primary native baseline unchanged.
No full gate or delivery; all modules remain Partial. Earlier receipts follow.

Original final direct-neighbor check passes3/3, including real Save/reopen and015
repair after modal dismissal; seven originals inspected. The subsequently approved
AppKit Preview-host experiment did not improve actual013 and has been removed,
including its two dependent diagnostic tests. Cleanup incremental compile and
the existing modal regression pass1/1,0.640s. Original41 code/7 of8 native
evidence remains baseline, not acceptance of the retired host. No active run.
That diagnostic subsequently completed: no Safari action fires, correct Down
reaches a focus proxy without native activation. One native popup/cell corrects
focus and truthful activation metadata; actual Header keyboard/Escape passes,
while initial pointer hittability still fails. Final new-control/modal code
checks2/2, current distinct code42. No active run or full013 acceptance.

Scoped owner approval now permits exact tests/builds and actual visual review,
not full verification/Git/install/new features. Build-for-testing passed after
explicit CGFloat infinity in one test. Initial36 methods31 pass/five fail;
targeted five-method rerun passes5/5 after concrete fixture/one-ULP corrections.
Initial distinct code evidence36/36 (30 new+six neighbors),0 skips. Four extra
direct Preview/Settings regressions pass in3+1 runs. A new window-local modal
accessibility/action regression passes, bringing the historical baseline to41.
The new native-control method brings current distinct code evidence to42,0 skips.
Retired private-control diagnostic probes are historical; real menu
slot/owner geometry is now asserted in the strict native journey.
First native
attempt timed out on new macOS Enable UI Automation authentication before any
UI method executed; the later owner-present continuation initialized without a
new request. All eight distinct native methods executed: four direct neighbors
plus012 formatting,014 Inspector and015 repair pass; only013 native menu interaction remains under repair.
014's compact caption correction passes401.678s and nine originals were inspected. Current
originals are retained and being inspected, not yet package visual acceptance. Exact result/log paths and remaining
cases: [focused receipt](evidence/SF-LOCAL-BUILDER-012-016-FOCUSED-ACCEPTANCE.md).
Modules stay Partial; no DONE/full-gate/installed delivery claim.

## SF-LOCAL-BUILDER-016 — source integration closed, NOT verified

Legacy Design draft ownership now preserves dirty strings and rejects stale/IME
input rather than resetting unrelated fields; valid Save/Preview preflight uses
the existing registry before snapshot, clean-only repair stays noncommitting.
Shadow tuples reject discarded/extra malformed parts. Retained Preview artifact
actions use live project identity; native Check Website reopens active-write
status without cancellation. Equivalent box edits acknowledge no-change without
history rather than leaving a valid field dirty. Seven code methods and one
refined015 native journey are UNRUN. No build/check/visual/verify. Actual fixes exercise bounded
SF-0702-003/004, SF-0202-003, SF-0302-004, SF-1203-004, SF-1204-004 and
SF-1211-004/006; broader inspected workflow requirements remain Partial.
016 IN PROGRESS. [One current acceptance matrix and source receipt](evidence/SF-LOCAL-BUILDER-016-SOURCE-INTEGRATION-CLOSEOUT.md).
Remaining checkpoint work is acceptance-only; no017 or automatic execution.
Silent build dismissal records Cancelled, and completed/cancelled writes clear
the running-only Wait message; the same UNRUN regression covers these transitions.

## SF-LOCAL-BUILDER-015 — output repair source, NOT verified

Independent finding receipts and shared guarded existing-editor navigation now
serve Preview and Check Website. Exact canonical target/context/clean-editor
validation precedes page/original entry; live renderer/selection adoption precedes
panel closure and focus/scroll restoration. Retained successful output remains
distinct from newer failed findings, with explicit Refresh and immutable Export.
Five code methods and one native journey are UNRUN. No compile/check/visual/gate.
Bounded SF-0202-003, SF-0203-006, SF-0701-002/003/006,
SF-1202/1203/1204-003/004/006 and SF-1211-004/006 stay Partial;015 IN PROGRESS.
[Source evidence and limitations](evidence/SF-LOCAL-BUILDER-015-PREVIEW-REPAIR-WORKFLOW.md).

## SF-LOCAL-BUILDER-014 — stable Inspector source, NOT verified

Measured current labels/font inform pane allocation within existing maxima and
500-point canvas budget; actual tab geometry still decides complete-row versus
accessible overflow. Enlarged text gets sufficient row height. Shared leading
cards, label-based adaptive fields and wrapping actions refine the selection
header, Header/Footer, Text and Component Content/recovery without new canonical
state or commit semantics. Four code methods and one native journey added UNRUN;
one existing overflow test refined UNRUN. No build/check/visual/verify result.
Bounded SF-0201-009, SF-0202-003, SF-0203-006, SF-0701-002/003/006 stay Partial.
014 IN PROGRESS; [source matrix/evidence](evidence/SF-LOCAL-BUILDER-014-STABLE-INSPECTOR-LAYOUT.md).

## SF-LOCAL-BUILDER-013 — narrow chrome source, NOT verified

Eligible automatic Header/Footer rows reserve the existing 90-point Menu budget
before default title shrink in shared final geometry and continuous connected
CSS. Custom/authored intent is preserved with existing-Inspector repair guidance.
Menus require usable visible destinations. Nine code methods and one native/
Safari journey are UNRUN. No build/check/visual/full verification exists.
[013 source receipt](evidence/SF-LOCAL-BUILDER-013-NARROW-CHROME-LAYOUT.md)
names requirements/limits. Modules stay Partial;013 IN PROGRESS; execution paused.
The2026-11-01 source continuation aligns width reservation/preflight with real
destination availability across native and output snapshots. Empty navigation
reserves no slot; unavailable links keep disabled intent. Two source-only user
path/language reviews are complete; same9+1 tests remain UNRUN. No current
compilation or visual result exists, including Footer/compact browser acceptance.

## SF-LOCAL-BUILDER-012 — source package, NOT verified

Four source passes implement direct common formatting access, a visible Assets
import action, shared plain-language sizing/spacing/scaling/screen-size and
source labels, searchable aliases, matching site-settings entry names and visible
app-versus-website preference scope. Existing commands, IDs, keys, serialized
values, transaction gates and window geometry are retained. Two model methods
and one native journey were initially added UNRUN. The continuation adds three
more code methods (total5+1, all UNRUN), clarifies component original/copy/reset
and missing-data recovery, fallback-only contents, reusable color/opacity samples,
and responsive count/reset/conversion scope. Original editing is directly
available from Content without a second editor. No compilation, checks, visual review or
verification followed the owner execution pause. Supporting SF-0202-003,
SF-0203-006, SF-0206-002, SF-0701-002, SF-0702-003, SF-0703-003 and SF-0704-003
remain Partial;012 remains IN PROGRESS. [Source evidence and deferred acceptance](evidence/SF-LOCAL-BUILDER-012-USABILITY-AND-LANGUAGE.md).
Supporting SF-0901-003, SF-0902-003, SF-0903-003, SF-0905-004, SF-0510-003 and
SF-0308-004 remain Partial; OD-018/019 are not resolved by wording changes.
The earlier title receipt below is frozen and does not validate these edits.

## Frozen title-overflow focused correction; later012 source is unverified

Six affected code methods and one new matched native/Safari journey pass. Final
run `focused-4cb5a055-d0fc-4c60-b300-8c405153fef0`3/3; UI205.263s. All15
originals inspected at measured1440/430/320CSS widths,scale1. Managed title now
uses a derived complete-line limit with full semantic text and stable identity;
no clipped second title line. General navigation/older-browser/custom fluid-type
parity remains deferred. Earlier receipts below are historical, not current012
proof. Owner pauses all further execution for the usability/language source pass.

## Historical bounded focused acceptance — 007–011, before012

Owner authorized exact new/minimally affected tests only, superseding the
historical execution holds below. Current source builds; all 56 new code methods
pass in the final 70/70 focused group, including all14 existing regressions.
Native automation now works: all eight distinct focused native journeys pass.
Three scoped compositor and three HTTP boundary methods pass. All retained
workflow originals were inspected, including Safari/export cancellation/reopen.
These earlier runs exposed Safari's long fixed-height title mismatch. The frozen
targeted receipt above resolves that measured path; broader parity stays deferred.
No full verification, completion, commit or push is claimed.
All five workflows and normative modules remain IN PROGRESS /
Partial. [Manifest and results](evidence/SF-LOCAL-BUILDER-007-011-FOCUSED-ACCEPTANCE.md).

## Current source workflow — connected fluid output

SF-LOCAL-BUILDER-011 is IMPLEMENTED IN SOURCE — ACCEPTANCE DEFERRED; OWNER TEST
APPROVAL REQUIRED. Bounded SF-0604-003/004/005/006/008; supporting
SF-0501-003/004, SF-0502-003, SF-0503-003, SF-0505-003,
SF-1202-003/004/008, SF-1204-003/004/008, SF-1206-003/004 and
SF-1211-003/004/008 remain Partial. Shared canonical scalar/cascade/container
policy feeds browser flow in the existing compiler; supported Header/body/Footer
and nested layout no longer need fluid intent stripped to pass preflight.
Unrepresented sizing/containing combinations retain precise blocking findings.
Eleven code methods and one native journey are UNRUN; no build/test/check/visual
acceptance. [011 receipt](evidence/SF-LOCAL-BUILDER-011-CONNECTED-FLUID-OUTPUT.md).
Execution/commit/push/install hold remains; mandatory verification and native/
matching-width Safari review are deferred, not waived. Preserve007–010 receipts.

## Preserved010 source workflow — independent Header/Footer reuse

SF-LOCAL-BUILDER-010 is IMPLEMENTED IN SOURCE — ACCEPTANCE DEFERRED; OWNER TEST
APPROVAL REQUIRED. Bounded SF-0303-002/003/004/005/006,
SF-0304-002/003/004/005/006, SF-0308-002/003/004/005/006/008 and
SF-0806-002/003/004/005/006 remain Partial. Native Page/Header/Footer action and
target sheet reuse shared page-duplication cloning and one command batch, with
off-main same-project dependency validation, existing-role skips, cancellation,
identity guards, exact history and adopted target navigation. No replace/merge,
live linking, schema or owner-project mutation. Eleven code methods and two UI
journeys are UNRUN; no new compile/test/visual result is claimed.
[010 source receipt](evidence/SF-LOCAL-BUILDER-010-PAGE-CHROME-REUSE.md).
Execution/commit/push/install hold remains; future verification is deferred, not
waived. Preserve007/008/009 incomplete acceptance and the baseline distinction.

## Preserved009 source workflow — formatting reuse

SF-LOCAL-BUILDER-009 is IN PROGRESS, implemented in source but NOT built/tested
or visually accepted. Bounded SF-0702-002/003/004/005/006/008,
SF-0703-002/003/004/005/006/008 and SF-0308-002/003/004/005/006/008 remain Partial.
Native Edit/Inspector actions transfer common canonical Text Style or Appearance
through one existing atomic registry batch, preserving target geometry/content
and reference intent. Same-project/base Default state only; no primary borrowing
or computed-value flattening. Fifteen code methods plus one UI journey are UNRUN.
[009 source receipt](evidence/SF-LOCAL-BUILDER-009-FORMATTING-REUSE.md).
Owner hold still prohibits execution/commit/push/install. Mandatory verification
and normal/compact original-resolution visual acceptance are deferred, not waived.

## Preserved008 source workflow — responsive layout review

SF-LOCAL-BUILDER-008 is IMPLEMENTED IN SOURCE — ACCEPTANCE DEFERRED; OWNER TEST
APPROVAL REQUIRED. Bounded SF-0606-002/003/004/006/007/008, SF-0602-002/003/004/006,
SF-0402-002/003/006 and SF-0701-003/006. Actor-backed shared-snapshot findings,
bounded/cancellable presentation and exact node/width navigation into existing
Layout controls have ten new model/integration methods plus one native journey,
all UNRUN. No canonical audit/suppression scope (SF-0606-001/005) is claimed.
[008 source receipt](evidence/SF-LOCAL-BUILDER-008-RESPONSIVE-LAYOUT-REVIEW.md).
Renewed owner hold prohibits every build/test/check/UI/verification action;
mandatory future ./sf verify and original-resolution visual acceptance are deferred,
not waived. No commit/push/install. Modules remain Partial.

## Prerequisite007 — partial historical execution, not accepted

SF-LOCAL-BUILDER-007 is IN PROGRESS. Its build succeeded during the prior approval.
Historical focused3133a465 ran9:3 passed/6 failed; fixture rerun d3dafe44 ran6:
4 passed/2 failed. Latest fixture initialization changes are unverified source.
Native width entry, shared actual-width resolution, identity-gated asynchronous
comparison and native Preview propagation have nine new model/integration and
one UI acceptance method (UI UNRUN). Requirements SF-0602-002/003/004/006/008,
SF-0601-003/006, SF-0604-003/006 and supporting SF-0401-003/006 remain Partial.
[Source receipt and future acceptance](evidence/SF-LOCAL-BUILDER-007-CUSTOM-RESPONSIVE-WIDTH.md).
Owner testing/check/build/UI/commit/push hold applies to this workflow; mandatory
./sf verify is deferred, not waived. The verified checkpoint below is baseline
ba342938 and must not be attributed to the changed source.

## Verified bounded source-batch checkpoint — 2026-10-28

Source batches01–10 and the separate Page Background prerequisite pass final
./sf verify:785 non-UI +151 UI =936 passes,0 failures,3 intentional owner-session
skips (939 total). Full-e7ee511e is authoritative; earlier pending/failed receipts
are historical. Focused three-failure correction passes3/3, with nine original
screenshots reviewed. Repository/security/traceability440/architecture/build
checks passed. Exact selectors, artifacts, visual findings and exclusions:
[integration receipt](evidence/SF-SOURCE-BATCH-20261027-10-INTEGRATION.md).
Normative modules remain Partial, not universal browser/export/release acceptance.
The approved checkpoint is local only; no push, installation or owner data edits.

## Historical acceptance progression — superseded by the verified receipt

LATEST: owner authentication retry succeeds; all three remaining corrected UI
journeys pass3/3 with nine originals visually inspected. Exact result07cad6e0
and findings are in the integration receipt. A coherent final ./sf verify is
pending; older authentication/failed receipts below are historical, not a blocker.

Current execution handoff: the three UI corrections compile; focused6c4a1ac5
timed out on a fresh macOS Enable UI Automation authentication request before
any UI method executed. No runner remains. Owner-present native authentication
is required before one isolated retry; no final-gate/commit claim.

Latest completed full run8731db4c: non-UI785 passed; UI148 passed,3 failed,
3 intentional owner-session skips (939 total). Failure artifacts show two
off-scroll controls in older journeys and a stale empty-Layers expectation.
Targeted interaction corrections preserve typed edits, focus, history, rendering
and blank-project assertions. Affected recheck/final gate remain pending;
no completed-gate or local commit claim. See the integration receipt.

Owner approved full local testing, fixes and a local commit for Page Background
and the preserved source batch. [Ten-workflow inventory](evidence/SF-SOURCE-BATCH-20261027-10-INTEGRATION.md)
records 57 new plus two expanded methods, with seven separate prerequisites.
Preview/export pins native-panel intent, cooperatively cancels staged writes and
shares package-backed worker resource resolution. Current-source acceptance is
pending; historical passes do not verify these changes. Modules remain Partial.
No push, installation, publication or scheduled continuation is authorized.

Current acceptance receipt: full attempt exit65 after repository/build checks
passed and 784 non-UI methods ran (781 passed, three failed). All three causes
are now corrected with 3/3 affected passes; five new integration methods pass5/5.
That attempt's UI initialization timed out on macOS automation authentication.
The owner retry succeeded; all twelve changed/prerequisite UI methods have since
passed targeted acceptance. Visual review found and corrected omitted Root
paint and calibrated-RGB conversion: shared structural page paint and explicit
sRGB pass four native renderer checks plus Page Background UI5/5. The final
coherent full gate remains pending; no local commit. Exact evidence and inspected
screenshots are in the linked ten-workflow inventory.

## Archived source-phase plans — all ten bounded slices now locally accepted

The source-only/UNRUN and execution-hold language below records implementation
time. It is superseded by the verified939-method receipt above and the current
integration evidence; normative modules remain Partial.

## SF-SOURCE-BATCH-20261027-09 — Settings/lifecycle usability (historical source phase)

Bounded SF-0204-003/004/006, SF-0206-002/003/005/006,
SF-0301-003/004, SF-0306-003/004: IMPLEMENTED IN SOURCE — NOT BUILT/TESTED;
OWNER TEST APPROVAL REQUIRED. Global Settings has one observed destination owner
and native draft review/cancel notice; Cancel reloads current saved preferences
and old restore history cannot overwrite external values. Per-controller recent
metadata operations are ordered. Launch publication rejects superseded work;
failed Open can return to an untitled workspace. Recovery cancellation/failure
keeps truthful UI and candidate intent. Six new non-UI methods and one native
journey are UNRUN. [Evidence](evidence/SF-SOURCE-BATCH-20261027-09-SETTINGS-LIFECYCLE.md).
Modules remain Partial. Fixed Settings geometry, normal resizable document
windows, crash qualification, manual testing and fail-closed updater trust are
preserved, not newly verified. No execution or visual acceptance claimed.

## SF-SOURCE-BATCH-20261027-08 — Component source workflow (source only)

Bounded SF-0901-002/003/005/006, SF-0902-002/003/005/006,
SF-0905-003/004/005/006: IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER
TEST APPROVAL REQUIRED. Typed source navigation covers the six existing exposed
property types without retargeting; rejected entry does not change pending
selection. Definition entry/return uses one edit boundary and existing selection
restoration. Paired text/default drafts survive adoption and reject replaced
bindings; scoped Rename and conditional instance Apply/Cancel reduce friction.
Five new acceptance methods are UNRUN.
[Evidence](evidence/SF-SOURCE-BATCH-20261027-08-COMPONENT-WORKFLOW.md).
Modules remain Partial. Existing appearance states/Image Fit choices are not
SF-0904 component variants. OD-018/019, supplied content, retargeting, remote
libraries and runtime/visual/recovery acceptance remain unchanged or deferred.

## SF-SOURCE-BATCH-20261027-07 — Local image usability (source only)

Bounded SF-0802-002/003/005/006, SF-0807-002/003/004/005/006;
supporting SF-0801-004/005: IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER
TEST APPROVAL REQUIRED. Image properties project independently for mixed assets;
captured alt/focal drafts commit atomically with exact untouched coordinates,
neutral repeats, native focus-loss/Return/cancel and stale-context rejection.
Reuse search is independent from navigator filters; resource status uses the
current immutable plan and preserves intent. Existing scoped/global replacement,
resource lifecycle, native rendering and static output remain authoritative.
Five new acceptance methods are UNRUN.
[Evidence](evidence/SF-SOURCE-BATCH-20261027-07-LOCAL-IMAGES.md).
Modules remain Partial; visual/compact/200%-scale/VoiceOver, recovery and full
integration acceptance remain future verification, not inferred from source.

## SF-SOURCE-BATCH-20261027-06 — Reusable style links (source only)

Bounded SF-0510-002/003/005/006, supporting SF-0508-003/005/006 and
SF-0509-003/005/006: IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER TEST
APPROVAL REQUIRED. Existing solid/opacity definitions gain ordered link edits,
explicit guarded local-override removal, validated common-solid capture and
confirmed project-wide updates. None, token bindings and image fills are not
silently replaced; effective Inspector values share existing resolution.
Five new acceptance methods are UNRUN, including immutable adoption/output and
native cancel/history coverage. [Evidence](evidence/SF-SOURCE-BATCH-20261027-06-REUSABLE-STYLES.md).
Modules remain Partial; shared gradients/box bundles, token aliases, scale,
localization, recovery and actual runtime/visual acceptance remain unproven here.

## SF-SOURCE-BATCH-20261027-05 — Installed family/weight authoring (source only)

Bounded SF-0507-002/003/004/005/006, supporting SF-0406-005/006 and
SF-0805-003/004/006: IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER TEST
APPROVAL REQUIRED. Native discovered-weight choices now commit family+weight as
one identity-gated property transaction, preserving per-node metrics, role and
fluid intent. Captured chooser context and visible validation protect stale/
failed/cancelled work. Five new methods and expanded package/owned-recovery
coverage are UNRUN. [Evidence](evidence/SF-SOURCE-BATCH-20261027-05-INSTALLED-TYPOGRAPHY.md).
Modules remain Partial; no font imports, rich-text ranges, embedding, browser
font guarantee or actual pixel/visual/native acceptance is claimed.

## SF-SOURCE-BATCH-20261027-04 — Responsive visibility/fluid styling (source only)

Bounded SF-0602-003/006, SF-0603-002/003/005/006, SF-0604-002/003/005/006;
supporting SF-0507-003/006: IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER TEST
APPROVAL REQUIRED. Captured UI scope/revision protects fluid/visibility actions;
the existing cascade supplies effective source/value and typography readouts.
Mixed fallback drafting is explicit, range equality does not collapse stable
identities, and property selection survives revision adoption. Six new methods
cover boundary projection, neutral invalid/stale/cancel, exact history, hidden
flow/compiler output and native single/mixed workflows, all UNRUN.
[Evidence](evidence/SF-SOURCE-BATCH-20261027-04-RESPONSIVE-FLUID.md). Modules remain
Partial; content swaps/custom responsive styling and runtime/visual acceptance
are not implied. Historical cancelled gate does not cover these changes.

## SF-SOURCE-BATCH-20261027-03 — Connected structural layout (source only)

Bounded SF-0501-003/005/006, SF-0502-003/006, SF-0503-003/006,
SF-0505-003/005: IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER TEST APPROVAL
REQUIRED. Container spacing inspection now shares effective viewport resolution
and provenance; ignored Desktop fixed edits are rejected without losing fluid
intent. Existing fluid commands are reachable for connected container spacing;
managed dimensions stay protected. Seven new methods cover registry/history,
nested Hug/constraints/visibility, shared geometry/output and native controls,
all UNRUN. [Evidence](evidence/SF-SOURCE-BATCH-20261027-03-CONTAINER-LAYOUT.md).
Modules remain Partial. No wrapping/distribution/track model, schema or verified
runtime/visual coverage added. Historical partial gate does not cover this source.

## SF-SOURCE-BATCH-20261027-02 — Header/Footer navigation (source only)

Bounded SF-0501-003/005, SF-0601-003, SF-0602-003/006,
SF-0806-002/003/005/006: IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER TEST
APPROVAL REQUIRED. Existing dedicated workflow retained; inline gap now shares
responsive canonical state across registry/layout/CSS, with image visibility for
actual Contents children. Six unrun methods; [evidence](evidence/SF-SOURCE-BATCH-20261027-02-HEADER-FOOTER.md).
No module completion, visual, build or release claim.

## SF-SOURCE-BATCH-20261027-01 — Site and page setup (source only)

SF-1207-001/002/003/004/005/006/008, bounded SF-0303-003/004/005/006:
IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER TEST APPROVAL REQUIRED. Pages
entry and per-page indexing/reset now reach the existing typed metadata command;
opening-snapshot snippet/favicons retain context. Five unrun methods cover
transactions, stale page, resources, route/link/output and native controls.
[Evidence](evidence/SF-SOURCE-BATCH-20261027-01-SITE-SETUP.md). Modules remain Partial;
no visual/runtime/installed acceptance or source-batch verification is claimed.

## Current — SF-LOCAL-BUILDER-006 Dark Flow authoring

Development-only Page Background discoverability (SF-0508-002/003/005/006,
SF-0701-003/006): IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; owner approval required.
Direct Root navigation/shared fill controls, transparent transaction and truthful
structural Layers state; six unrun acceptance methods. Evidence:
[source-only slice](evidence/SF-LOCAL-BUILDER-006-PAGE-BACKGROUND.md). No coverage
upgrade, visual acceptance or completion claim; testing hold remains active.

OWNER HOLD ALL TESTING: exact authoritative run safely cancelled; no runner
remains. 733 non-UI +100 UI passes, three declared skips, one cancelled UI and38
UI not reached. Full acceptance incomplete; no installed refresh. Explicit owner
approval required before any test/automation/verification resumes. Earlier plans
below are historical and superseded, not permission to run during the hold.

Native readiness now passes1/1 after actual owner authentication; ordinary app
launched, no runner remains. Source unchanged. One authoritative final gate is
next; this focused pass does not supersede the failed historical full totals.

Native exact shell-readiness comparison also ended before UI execution: one
automation-mode timeout, no app assertions. No runner/current dialog remains;
owner-present native authentication is the remaining startup boundary. No broad
retry or installed update; milestone stays IN PROGRESS (latest 006 evidence).

2026-10-27: post-cleanup full gate completed NOT green: 733/733 non-UI pass;
XCTest timed out enabling automation before any UI method (one initialization
failure, zero skips). No runner remains. Source unchanged; local install held.
OD-026/027 resolved; older pending-result/permission notes below are historical.

Owner continuation: build-cache cleanup and existing local-only signature scopes
approved (OD-026/027). Seven regenerable ignored cache directories removed, about
1.7 GiB; source/evidence/projects/recovery preserved. One frozen post-cleanup full
gate is next; earlier OS-interrupted gate remains failed. Installed refresh only
after green, no commit/push or distribution signing.

Current boundary: isolated asset rerun passes 1/1, 99.566s, unchanged frozen source.
No runner remains. Full gate still failed solely at OS-issued runner termination;
733 non-UI +138 UI passes and three owner-session skips are not claimed complete.
All nine original product regressions have focused passes. Owner decisions
OD-026/027 hold broad retry/install. Reconciled whitespace/traceability pass.

Latest final gate: 733/733 non-UI and 138 UI pass; one runner SIGKILL by macOS
cache-deletion service before asset authoring, three owner-session skips. Aggregate
871 passed/1 failed/3 skipped, exit65; no product assertion failure, but full gate
is not green. Exact external termination, unchanged source, isolated retry and
owner decisions OD-026/027 are in latest 006 evidence. Installed app unchanged.

Latest: focused repair coverage passes all nine UI failures plus two affected
model methods. Live observed Layers menu hosting and explicit rename-sheet focus
teardown correct production boundaries. Native field Undo is preserved; document
history tests focus a real nonediting control. Original-resolution captures
reviewed. Final accumulated full gate/installed delivery remain pending; this
does not supersede the prior failed gate as though it passed.

2026-10-26: accumulated full gate completed without cancellation, 861 passed,
10 failed, 3 owner-session skips. Non-UI 731/732; UI 130/139 executed. Original
reuse/conversion and previously cancelled Button/Link coverage pass. Privacy
content-independence and exact nesting model regressions pass 2/2; focused nested
layout with explicit real-control document-command focus passes 1/1. Remaining
affected UI group is active. Full verification and installed delivery remain
incomplete; latest 006 evidence supersedes historical totals below.

Native comparison now passes both affected methods: reuse 235.493s; corrected
conversion 97.941s. Off-viewport Inspector readout, not lost Hug state, caused
conversion failure. Driver reveals/re-queries the real field; no weakened
assertions or persistence patch. Original-resolution images reviewed. Fresh full
gate/installed delivery pending; older failed/cancelled totals remain historical.

Gate attempt: repository/build and 732/732 non-UI pass. UI: six pass, two fail,
one cancelled. Diagnostic pair 0/2 has changing AX discovery failures despite a
concurrently healthy native tree. Full verification/installed delivery remain
incomplete; OD-025 and latest 006 evidence retain selectors, recordings/results.
No active runner. Older pending/gate/readiness wording below is historical.

Current 2026-10-25: native Open/Preview/Export succeeded at revision 245 without
another XCTest initialization retry. Real root fill layers bound to the existing
Dark Surface token complete the shared viewport-minimum correction for Contact
and Not Found. Original-resolution 1440/390 captures confirm no white band and
natural Contact scrolling/Footer. Saved/normal Quit confirmed; 26 distinct affected
code methods pass. Full accumulated verification and installed delivery remain
pending. Historical authentication/lock statements below are not current readiness
proof. See the latest 006 evidence for exact accepted/rejected captures.

Latest direct browser review: eight actual Home viewport widths retained; real
Footer Journal navigation and 390-wide menu pointer opening work. A wrapped
320-wide Menu is corrected at the shared output boundary; two code methods and
native export-only journey pass (71.683s). Corrected export visuals await physical
unlock after a fresh lock report. Twenty-five affected code methods pass; current
full gate/installed delivery are still incomplete. Earlier totals below describe
their chronological checkpoints, not final acceptance.

Latest: the owner-ready retry passed; setup/authentication are not current
blockers. Native Home theme/flow authoring passes 1/1 (549.781s) and is saved.
Three directly affected text/gradient pixel methods and two navigation projection
methods pass. The token-row native pointer regression also passes. Other-page
content and browser/output/reopen acceptance remain in progress. These focused
results do not substitute for the required frozen full gate or installed review.
Historical statements immediately below describe the earlier failed first run.

Journal now also passes its confirmed responsive-flow authoring journey
(1/1, 105.475s), with Desktop/Tablet/Mobile captures inspected at original
resolution. Earlier numeric Mobile height overrides were explicitly removed via
Make Content Responsive on this independent copy, not silently rewritten.
About's editorial continuation passes 1/1 (451.458s); Contact/Not Found pass
together 1/1 (1176.261s), with original-resolution Desktop/Mobile review.
Layers expose their parent name through the standard accessibility value, and
the native nesting/insertion/history regression passes 1/1 (40.016s).
Unchanged valid sizing is history-neutral and no longer a false red error
(focused 1/1). Home expansion passes 1/1 (549.457s), with original-resolution
Desktop/Mobile captures reviewed. Twenty-four distinct affected code methods pass,
including retained-history exact replay and generated navigation typography.
The latest review completed history, native close/reopen, exact gradient, Safari
preview and export Cancel/retry, then failed final Safari input while native
inventory reported the Mac locked (exit 65, 265.132s). Browser width review awaits
unlock. No completed website, accumulated full-gate pass or installed update is
claimed.

## Current — SF-LOCAL-BUILDER-005 integration polish

2026-10-24 native Xcode inspection confirms **Install Required** for system-wide
components. Dialog remains open for the owner to choose Install and handle Apple
setup/authentication personally. No install or test/collector retry occurred.
Prior focused evidence stands; full/installed acceptance remains incomplete.

Required accumulated collector attempted once and exited BLOCKED before build/
tests: Xcode first-launch setup preflight returns 69. Repository checks passed;
full verification/installed delivery remain incomplete under OD-025. No active
runner, bypass, global configuration change, ordinary-app replacement or commit.

Latest focused inventory: 13 distinct UI workflows have passing results across
serial runs, plus nine affected code methods. Connected image/typography completes
native editing/history/Save/reopen/preview; native website export Cancel/retry and
normal Quit pass. Safari's mobile menu activation now survives transient document
focus and reaches the real Journal page. Eight-width captures reviewed; fixed
template clipping at 320/1024 is documented, not reflowed or claimed as universal
parity. The accumulated full gate and safe installed delivery remain pending.

Earlier correction passes viewport focus/identity code 3/3 and responsive sizing
UI 1/1, including true refocus, Escape, Tablet and reopen. Twelve distinct UI
methods now have passing focused results. The actual fix is identity-guarded
viewport native-focus publication after AppKit's responder transition, not a
geometry cancellation workaround. Temporary diagnostics/speculative guards are
removed. Connected image/typography, independent eight-width Safari review,
accumulated full gate and safe installed delivery remain pending.

Earlier accumulated acceptance had passing focused results for eleven distinct UI
methods, including native bounds, image/history/reopen, component recovery,
compact controls, seven Settings destinations and actual Safari. Two connected
methods remain under repair: an ambiguous Center menu query and Escape's native
field-editor write-back recreating a discarded geometry draft. The current
build passes compilation; five affected code regressions passed before the last
cancellation correction. Full integrated and installed delivery are still pending;
see the 005 evidence for each retained run and actual visual findings.

Earlier continuation: `testPracticalComponentNamedCreationDesignDraftAndReturnJourney`
passes 1/1 after explicitly selecting the native Design tab before Design-only
provenance checks. Named creation/cancel/identity, Return/focus-loss/Escape and
save/reopen assertions remain intact. Three retained app screenshots inspected;
no clipped/wrapped controls, displaced glyphs or ghost objects in those states.
One QoS warning remains recorded without a source attribution. Other focused
acceptance is running; no completion/full/Safari/installed claim. Authentication
timeout below is historical, not the current blocker.

2026-10-23: newly provisioned current source (`f601b53b…`) passes the COMPLETE
code target 717/717, zero failures/skips. One fresh isolated pending UI selector
executed no method because automation-mode initialization timed out. No product
assertion failure, native pass, new screenshots, Safari, integrated full gate or
installation follows from that result. OD-025 remains open; exact evidence and
single inventory remain in the 005 evidence. Protected fresh hashes match 4/4.
Subsequent read-only trace locates the wait at device-owner authentication for
“Enable UI Automation,” after runner authorization succeeds. No test was rerun,
source fix invented or host repair claimed. Current owner prerequisite is system
authentication, not reopening SiteForge. See OD-025 for alternatives ruled out.

Retained editor commits are coordinated at consuming user events, not by another
draft/history store. Invalid edits pause actions truthfully; native text Undo,
panel origins, current preview adoption and asynchronous feedback are hardened.
The shared writer corrects a demonstrated macOS temporary-path alias failure.
Final focused group passes 24/24 code tests (ten new); app/UI targets compile.
Exact bounded SF-0203/0301/0306/0307/0702/0705 and supporting SF-1201/1206 clauses,
focused results and the single acceptance inventory:
`evidence/SF-LOCAL-BUILDER-005-INTEGRATION.md`. Modules remain Partial. Native/
visual/Safari/Settings/installed and final changed-tree verification remain pending
OD-025; no fresh installed/native/full success is claimed. Prior work is preserved.

## Prior — SF-LOCAL-BUILDER-004 images and typography source checkpoint

Scoped image-use import/choosing, explicit global replacement, shared canonical
reference counts/reveal and resource-aware thumbnails reuse existing registries,
resources and history. Installed-family/discovered-weight controls and retained
typography drafts preserve fallback and fluid intent. Final affected group passes
22/22 code tests, seven new; app/UI targets compile, new native journey is unrun.
Bounded SF-0801/0802/0807/0507/0805 remain Partial; exact clauses/results:
`evidence/SF-LOCAL-BUILDER-004-ASSETS-TYPOGRAPHY.md`. Native/visual/Safari,
002/003/Settings acceptance and final changed-tree full gate remain pending
OD-025. No installed refresh, commit or GitHub action; no current full-pass claim.

## Prior — SF-LOCAL-BUILDER-003 responsive sizing source checkpoint

Layout sizing winner/provenance, exact width/height reset, scoped conversion
disclosure and retained numeric drafts are implemented through existing models
and registries. Grid numeric precedence and connected fluid projection share
the existing resolution. 23 unique affected code tests pass, 11 new; strengthened
height/reset reruns pass 2/2 without increasing coverage count. App/UI targets
compile. Native/visual/Safari acceptance, installed refresh and final changed-tree
full gate remain pending. Bounded SF-0501/0502/0505/0601/0602/0604 modules remain
Partial; exact clauses/results: `evidence/SF-LOCAL-BUILDER-003-RESPONSIVE-SIZING.md`.
Component reuse remains IN PROGRESS and OD-025 Settings remains independent.
No original/recovery changes, commit, GitHub or installation occurred.

## Prior source package — SF-LOCAL-BUILDER-002

Practical component reuse implements named creation/shared eligibility, typed
definition-return context, organized controls on Design and Content, and stable
text drafts across renderer adoption. Bounded SF-0901-003/005/006,
SF-0902-003/005/006, SF-0905-003/005/006 and inspection SF-0907-003/006 remain
Partial. Final focused code group passes 17/17, including seven new tests;
application and UI test targets compile. New native journey is NOT executed.
Native/visual/Safari acceptance and final changed-tree full verification remain
pending. No installed refresh, commit or GitHub action. Evidence and exact
continuation: `evidence/SF-LOCAL-BUILDER-002-COMPONENT-REUSE.md`.
The 815-test result below covers the prior fingerprint only. OD-025 Settings
inspection remains independent; original Aurora and genuine recovery preserved.

## Historical 2026-10-21 verified source checkpoint

Installed visual closeout continuation made no product change: one fresh native
binding again failed; current user work was not inspectable. All installed
Settings destinations remain pending OD-025, not falsely passed. Retained blank,
Desktop Header/Inspector and Mobile captures were compared with renders 01/05;
render 12 guides pending Settings, subject to the owner-selected simpler global
Settings contract. See `evidence/SF-LOCAL-BUILDER-001-INSTALLED-VISUAL-DELIVERY.md`.
No tests, refresh, signing or external action were repeated in this continuation.

Full unattended verification `20261021-034253-d689cac6`: PASSED, 682 code +
133 UI = 815 tests, zero failures/skips, all repository/build checks green.
Installed independent Study-copy/Safari/native-reopen passes 1/1 (158.722s),
seven captures inspected; protected package/resource hashes and source/app/testing
provision fingerprints agree. All new workflow selectors pass in the full target.
Modules remain Partial; this is not release or universal browser parity.

SF-LOCAL-BUILDER-001 implementation/full gate are verified. Whole installed
visual checklist remains IN PROGRESS only for one additional Settings capture:
OD-025 records a subsequent zero-test automation-mode timeout and native-pipe
failure. The fresh installed blank capture is reviewed; no product deadlock was
shown by sampling. Owner normal reopen/Settings confirmation is needed; no broad
rerun, permission change or speculative product patch. Historical notes below
record earlier states and do not override this passing source checkpoint.

## 2026-10-21 workflow consolidation — focused, integrated gate pending

Installed ordinary-app review passes 1/1 (158.722s), seven captures inspected;
native source Study -> new Save As copy -> Safari -> close/reopen is proven.
Fresh protected package/resource hashes and source/app/provision fingerprints
match. Repository checks and diff hygiene pass. Changed-tree full gate remains.

SF-LOCAL-BUILDER-001 remains IN PROGRESS. Earlier repair checkpoint completed
675 code + 129 UI = 804 passing tests, zero skips/failures. Subsequent independent
page reuse (including page metadata), atomic current-Header/Footer inclusion,
contextual Text Colors and truthful title provenance have focused evidence:
model group 8/8 plus provenance 1/1, three controls journeys 3/3, existing token
journey, and normal-Aurora copy/Safari/native reopen 1/1 (142.149s). Nine control
and seven Aurora captures reviewed. Measured matched pointer tasks: page 10 -> 6,
navigation 2 -> 1; not an end-to-end time/percentage claim. Modules remain Partial.
Regular installed-app review and final changed-tree accumulated gate remain;
historical failure/pending records below do not supersede the completed 804 run.

## 2026-10-21 targeted checkpoint repair

SF-LOCAL-BUILDER-001 remains IN PROGRESS. Finished collector: 675 code passes,
127 UI passes / two failures; repository missing-PIL failure, overall FAILED.
Isolated pinned image-check runtime, prerequisite regression and repository
checks now pass. Exact recovery/token UI selectors pass 2/2 (25.368s, 178.210s),
bundle `focused-8fb70684-3db1-4096-af4f-853a1d7339b5.xcresult`; seven captures
reviewed. Bounded SF-0306-003/004/005/006 and SF-0507-003/005/006 evidence is in
the responsive-workflow note. Integrated acceptance and workflow consolidation
remain pending, modules Partial; no original Aurora or genuine recovery writes.

## Historical local-builder package — SF-LOCAL-BUILDER-001

Historical 2026-10-20 blocker was OD-024 (now resolved): an OS notification obscured title-bar
Undo in the compact Button/Link journey. The latest accumulated attempt passed
675 unit/integration and eight UI tests before its post-Undo failure, then was
stopped. It is not a green gate. Both structural selectors pass 2/2; phase-two
page/navigation convenience work remains planned, not implemented or accepted.

2026-10-20: pending structural minimum/reflow journeys pass 2/2 after normal
activation became available. Strict native-segment containment is preserved;
no feature assertion was waived. Earlier activation failures and the interrupted
675-model/116-UI full attempt are not complete passing acceptance. The owner
authorizes further measured workflow consolidation after the accumulated gate;
the whole simplification is not declared complete.

Latest focused correction passes 3/3: two measured-pane policy checks and the
dark-editor native visual journey (34.234s). It requires the approved five-tab
pane ranges and remaining canvas width, replacing obsolete narrow-pane caps;
all five captures inspected. The preceding full attempt passed all 675 models
but stopped after that UI expectation failure. Final verification is pending.

Integrated gate attempted, not passed: six stale historical fixture/announcement
expectations are corrected (6/6 focused), grouped Settings passes 1/1, and a
strengthened schema-forgery check passes 1/1. After the owner reported no prompt,
the exact appearance journey passed 1/1 (37.828s); OD-023 is resolved without
changing permissions. Final verification remains pending. Original Aurora and
recovery checksums still match.

Latest workflow checkpoint, 2026-10-18: native execution is restored.
Packaged-sample, clean/crash-qualified recovery, installed sample/original
reopen and installed output checks have focused native evidence. The owner
original and all 69 recovery files remain checksum-identical. The separate
native Save-As Workflow Study is the authorized workflow demonstration.

Measured normal panes show all five destinations. Site Settings no-change
Apply closes neutrally. Opt-in Fill/Hug, explicit atomic subtree conversion,
shared CTFont/optical sizing, intrinsic propagation and computed geometry have
four model/native-render plus one native-control focused passes. Design
Essentials reuses typed label/size/target controls; its native journey passes.
See `evidence/SF-LOCAL-BUILDER-001-RESPONSIVE-WORKFLOW.md` for exact selectors,
bundle qualifications and remaining integrated gate. Installed conversion and
save/reopen now pass; all eight requested Safari widths were inspected after
correcting inherited flex-basis and grid intrinsic-track defects. Canonical
Study node identity/base frames remain unchanged. ADR-0025
records additive schema 19 semantics; old packages stay Fixed by omission.
The package remains IN PROGRESS. Earlier entries below are historical source
checkpoints, not claims of a current lock/blocker.

2026-10-18 delivery integration: the ordinary UI-authored four-page Aurora and
its native export are preserved; coordinator-reviewed Safari desktop/mobile/menu
captures demonstrate substantive delivery. The packaged sample source passes
five focused creation/resource/persistence checks; native installed acceptance
is pending owner unlock. Crash-qualified automatic Welcome recovery is now
implemented with explicit manual legacy-history review, private session locks,
clean AppKit termination evidence and durable-save exclusion (ADR-0024).
Eight distinct focused recovery/ownership/autosave/retirement/launch checks pass,
zero failures; the native journey source also compiles without execution.
All 69 original recovery hashes match. No native retry, integrated gate or
completion is claimed while locked. SF-0204 and SF-0306 remain Partial.

2026-10-18 metadata: SF-1207-001–006/008 has bounded canonical schema/history,
native Site Settings, page overrides, escaped compiler output and favicon
dependency implementation. Focused model/history/output checks pass 22/22 plus
2/2 adversarial/dependency checks and 5/5 existing output regressions. Native
Apply/Cancel/Undo/Redo passes 1/1; two final captures inspected. Module remains
Partial and the package remains IN PROGRESS; no integrated full gate, installed
sample/recovery acceptance or broad SEO completion is claimed. ADR-0022 records
schema 18/history 3 and migration/reset semantics.

2026-10-18: slimmer canvas-dominant layout, visible native overflow, shared
Accessibility/Image Fill/Fill Layers sections and readable labels have focused
native visual evidence. Section/fill-layer 2/2 and overflow/default-reset 2/2
pass; adaptive forward/reverse keyboard + dark visual journeys pass 2/2. Latest
paper-ink/material 3/3 and Accessibility/Safari 2/2 pass. All five final theme
captures reviewed at original resolution. These are overlapping focused runs,
not a full gate. Finished Aurora, crash-qualified recovery, metadata, actual
mobile browser acceptance and regular owner-app delivery remain pending.

2026-10-17: owner selected dark render-01 editor direction. Shared sRGB palette,
default/explicit appearance precedence and Reset/Cancel checks pass 10/10.
Primary pointer Preview and real Safari authored-content journeys pass 2/2;
all three captures reviewed at original resolution. Safari navigation is now
trailing and the wordmark no longer wraps. Native long-title truncation, pane
proportion/density differences, complete Aurora, recovery and metadata remain
open. Shared Accessibility sections and pointer/keyboard focus distinction are
being validated; no installed theme or integrated completion is claimed.

IN PROGRESS, 2026-10-16. Bounded SF-1201/1206 HTTP routing and loopback
lifecycle foundation passes 4/4 focused tests; sandbox policy passes 1/1.
SF-0401/0405 authored-name exclusion and world-aligned raster continuity pass
3/3 focused native-layer checks. Installed-app launch inspection and an ordinary
UI-authored/saved Aurora starting project each pass 1/1; four authoring captures
reviewed. Safari UI acceptance, finished sample, crash-only recovery, metadata,
Inspector refinement and integrated verification remain pending. No full-module
completion or final gate is claimed. See
[active evidence](evidence/SF-LOCAL-BUILDER-001-AURORA.md).

## Historical owner correction — SF-PRODUCT-UI-010

2026-10-16 residual classification: accepted `ab18c66`/755-pass baseline is
preserved. All 47 warning stacks resolve to Apple AppKit Data Detectors waits
(37 native menu AX inspection, 10 text checking); no demonstrated product fix.
[Evidence](evidence/SF-PRODUCT-UI-010-RESIDUAL-QOS.md). No new implementation
coverage or verification run is claimed; documentation-only follow-up.

Final bounded acceptance — 2026-10-15: DONE. Final `./sf verify` passes
636/636 model/integration +119/119 UI (755 tests, zero failures/skips), with
repository/security/traceability/architecture/evidence/build checks green.
Final focused interaction acceptance is 4/4 +1/1 compact overflow, fourteen
captures reviewed. Installed-app evidence and 69 unchanged recovery hashes
are retained. Normative requirement modules remain Partial, not release-ready.
The following is historical repair chronology, superseded by this final result.

Focused checkpoint — 2026-10-15: all four interaction repairs pass native focused
acceptance (4/4, 399.845 seconds); twelve original-resolution captures reviewed.
Owner restart resolved OD-021. Final full gate/local commit remain pending;
earlier blocker/failure descriptions below are historical.

Current acceptance boundary: 636 model + 93 UI passes in the latest full attempt;
four UI assertions failed, then XCTest could not initialize its next runner.
The four interaction corrections compile but focused UI execution is blocked by
the same native automation timeout (normal and prebuilt routes). OD-021 requires
owner action; final gate and reviewed local commit are not complete.

Nested connected-layout acceptance passes 1/1 (105.140 seconds), four captures
reviewed. Exact render counts reflect editable chrome children and deliberate
Mobile menu exclusions without changing product geometry. Final gate pending.

The next final attempt passed 636/636 model tests, then found root Settings AX
identity propagation. Explicit root containment repairs distinct native pane
identities; the unchanged focused journey passes 1/1 (24.021 seconds), all seven
destination captures visually reviewed. Interrupted full attempt is not a pass.

Latest observed acceptance: installed production smoke passes 1/1 (222.566
seconds), covering own blank Header/body/Footer authoring, native Save/Close/Open,
Preview, actual static output and normal Quit without product test arguments.
Six final captures were visually inspected. Preview title truncation found during
that review is corrected by the shared native text-layer factory; three focused
metric/ink/navigation checks pass. Instance inset acceptance also passes all
three affected journeys. Installed Settings/Header/Footer/owned recovery fixture
checks passed 3/3, with all 17 captures inspected at original resolution. Only
the final complete gate and reviewed local commit remain pending. The chronological results
below retain earlier failed/interrupted evidence, not current blockers.

IN PROGRESS, 2026-10-15. Completed collector: repository/build passed,
614/623 non-UI and 108/118 UI passed. Nineteen failed selectors were retained;
the nine non-UI baseline failures subsequently passed focused repair coverage.
The native geometry/keyboard/history journey and current Header/Footer menu
insertion/history journey passed. All ten originally failing native selectors
now pass focused acceptance, including retained recovery (211.793 seconds) and
expanded Header/Footer title/pages/Preview/reopen (263.736 seconds). Fixed Settings
passed with all eight captures reviewed; the four final recovery captures were
also inspected at original resolution. The updated regular app built/installed
with recoverable backup. Installed interactive smoke is pending a closed native
Computer Use pipe. A later full attempt passed 635/635 unit/integration tests
and fourteen UI journeys before a component-instance search-field containment
failure. That group now shares the existing inset section; discovery and retained
recovery pass 2/2 with five original-resolution captures reviewed. Two-instance
history/reopen focused acceptance is running before installed-artifact acceptance
and the final complete gate. No accumulated green gate,
installed-delivery completion or local commit is claimed.

Shared changes include balanced sidebar segments, contextual Inspector groups,
non-destructive recovery Review/Later, fixed Settings/common card sizing, and
schema-17 editable Header/Footer Stack/Text/Link contents. New command tests
cover title/inclusion/custom/reset, exact history, legacy conversion, persistence,
duplication and output identity. Modules remain Partial; see
`evidence/SF-PRODUCT-UI-010-OWNER-CORRECTION.md` and ADR-0020.

## Historical regular-app delivery evidence

Advanced owner-local testing and regular installation have focused acceptance:
19 collector checks, eleven distinct model checks, nine affected UI journeys and
two bounded installed-app checks passed. Native Close Window, exact configured
test identity, canonical blank-state recognition and minimum gradient-label
layout defects were corrected. Reports remain partial/cancelled where deliberately
cancelled; no accumulated full gate or release completion is inferred.
Remaining delivery acceptance: connected website/Preview/export installed-app
smoke and complete reachable-surface review. See
`evidence/SF-LOCAL-TESTING-002-OWNER-LOCAL.md` and UI-009 evidence.

## Historical owner-local delivery correction — IN PROGRESS

Owner supersedes separate experimental copies: deliver the regular SiteForge app
with an installation-provisioned Advanced > Testing harness. No source-folder
chooser, Experimental Options switch, Settings scope/provenance badge or release-
channel selector. Keep global preference data and genuine authoring provenance.
Bounded SF-0201-003/006/008, SF-0206-002/003/004/005/006/008 and
SF-1607-002/004/006/008; normative modules remain Partial.

Plan: integrate regular Settings/harness; test automatic provisioning, persistent
reports, duplicates/cancellation and isolated test identity; compile; package with
source fingerprint; safely replace only the inactive regular installed bundle
with recoverable backup; inspect that installed app and affected UI captures.
Compact native icon toolbar, viewport-centered bounded empty hint, paired geometry
fields and inline ordinary Inspector controls are part of this correction.
No commits, pushes, GitHub, publication, distribution signing or notarization.
Local ad-hoc owner packaging/install is authorized. Counter remains 2/10.
Focused acceptance is running; no completed delivery or full gate is claimed.
Earlier experimental/owner-away instructions below are historical and superseded.

## 2026-10-13 selected-reference visual acceptance (add-on, counter 2/10)

01 main editor, 05 responsive and 12 Settings inspected in full; shared palettes,
proportional shell, flat Inspector and card Settings source integrated. Separate
experimental builds succeeded; three exact model checks and two Settings/grid
journeys passed. Original app-only captures reviewed; live split allocation and
toolbar clipping were corrected rather than inferred from ideals. Later compact
controls refinement is under focused visual matrix acceptance, not fully verified.
Native computer-use disconnected; experimental/manual remaining states await
restored connection. Full accumulated acceptance remains pending/failed.
Exact scope/evidence: `evidence/SF-PRODUCT-UI-009-SELECTED-REFERENCES.md`.

## 2026-10-13 SF-AUTHORING-124 practical Inspector package (Prompt 2/10)

Source implemented, not verified: bounded SF-0701/0702/0703/0704 discovery,
scene-local section pins/navigation and strict typed geometry-value clipboard
through existing identity/history/responsive registries. Mixed copy is disabled;
paste edits only applicable targets with explicit status and one atomic edit.
Schema unchanged. Four deterministic tests and one native journey written,
none executed. Exact requirement IDs/limits: `evidence/SF-AUTHORING-124-INSPECTOR-WORKFLOW.md`.
Local-builder-first package roadmap replaces micro-slicing; service-heavy scope
remains Partial/deferred, not removed. Failed accumulated acceptance remains open.

## 2026-10-13 SF-AUTHORING-123 component-property discovery (new cycle Prompt 1/10)

Source implemented; verification deferred. Bounded SF-0902-006/007 and
SF-0701-002/003/004/006/007/008 gain ordered name/type/group/provenance search,
result counts, clear/no-results recovery and keyboard reveal. Conflicts remain
discoverable outside the filter; reset discloses whole-instance scope. Existing
six typed editors/transactions remain authoritative, schema v16 unchanged.
Three deterministic tests and one native keyboard/AX journey added, unrun.
Manual source review only; no build/test/check/automation or GitHub action.
Evidence: `evidence/SF-AUTHORING-123-COMPONENT-DISCOVERY.md`; planning inventory:
`REMAINING_DEVELOPMENT_ROADMAP.md`. All cited normative modules remain Partial.

The earlier accumulated collector finished with exit 1: build passed,
repository/code stages failed, UI initialization timed out enabling automation.
Its report is retained; source-era unrun statements below are historical, not
an assertion that the attempted gate passed. Acceptance/repair awaits owner.

## 2026-10-13 SF-AUTHORING-122 connected containment/output (Prompt 9/10)

Source implemented; acceptance unrun. Shared container policy/geometry now
supplies nested connected output without old absolute rules or repeated origins.
Root padding/height, bounded minima, visible markers, semantic ownership and
navigation visibility/sizing/current/context/focus/recovery are integrated.
Schema remains v16; legacy data, identities/history and testing add-ons remain.
Seven new unit/integration selectors and one native journey are unrun; no
build/check/test/automation/install/signing/hosted operation occurred. All cited
modules stay Partial. Positioned/fluid/multiple-root/clipped-menu output and
broad browser/style/visual certification remain explicit limitations. Evidence:
`evidence/SF-AUTHORING-122-CONNECTED-OUTPUT-INTEGRATION.md`. Prompt 10 owns
the single detached accumulated gate and original-resolution visual review.

## 2026-10-13 SF-AUTHORING-121 connected page structure (Prompt 8/10)

SOURCE IMPLEMENTED, not verified. Optional schema-v16 Section roles and one
structural projection own connected Header/body/Footer placement, dedicated
native settings, stable PageID navigation and Mobile Preview menu.
Existing unmarked content is unchanged; explicit conversion retains authored
geometry and exact history. Unsupported static containing layouts fail closed.
All cited modules remain Partial. Six new selectors plus one updated selector
are unrun. Test-target compilation, visuals, DOCX synchronization and verification await
Prompt 10. Evidence: `evidence/SF-AUTHORING-121-CONNECTED-PAGE-STRUCTURE.md`.

The independent testing add-on has a staged detached collector, real code/UI
counts, persistent native progress and experimental-only Settings launch/report
controls. The expressly authorized experimental app/helper build passed,
including connected-page source. Test-target compilation and actual testing/
visual acceptance remain deferred. SF-0206/SF-1607 stay Partial; see
`evidence/SF-LOCAL-TESTING-001-EXPERIMENTAL.md`.

## 2026-10-13 SF-AUTHORING-120 retained override recovery (Prompt 7/10)

Bounded SF-0902-004/005/006/008 and SF-0905-003/004/005/006/008 gain source-only
confirmed reset-one/reset-conflicts, original definition/source navigation,
retained typed-value inspection and original-identity restoration through
existing Undo/project data. One derived projection feeds Inspector, dependency
details, transfer/output and serializer retention validation; missing authored
action destinations are explicit conflicts. Schema stays v15. Valid conflicts
remain loadable; Preview/static output/transfer fail closed without discarding
values. Seven new selectors are unrun. OD-019 defers guessed retargeting and
conversion; OD-018 still blocks supplied slots. No runtime/visual/gate result
is claimed. Evidence: `evidence/SF-AUTHORING-120-COMPONENT-OVERRIDE-RECOVERY.md`.

## 2026-10-13 SF-AUTHORING-119 property organization (Development Prompt 6/10)

SF-0902-001–008 and SF-0905-003/004/005/006 gain bounded source-only flat
property grouping and ordered presentation. Definition-owned schema-v15
metadata references existing text/visibility/choice/media/action/slot bindings;
atomic central commands preserve values, override intent, geometry and ownership.
Native fields provide group/position Apply/Return, Cancel/Escape and Reset;
instances reuse typed editors in shared groups, with retained conflict reset.
Transfer/dependency inspection and expansion cleanup share the same metadata.
Six new selectors are unrun. No build/check/test/automation/visual/gate result
is claimed; all modules remain Partial. OD-018 is unresolved and supplied
content remains unavailable. Evidence: `evidence/SF-AUTHORING-119-COMPONENT-PROPERTY-ORGANIZATION.md`.

## 2026-10-13 SF-AUTHORING-118 fallback slice (Development Prompt 5 of 10)

Bounded `SF-0902`, `SF-0903`, `SF-0905` now have source-only named definition
fallback slots. Stable typed bindings use existing ordered canonical childIDs;
native definition Apply/Cancel/remove and linked inherited-content inspection/
edit routes reuse the component registry, graph, history and visual system.
Transfer remaps fallback identities and rejects unsupported supplied/nested
payloads; detach/output retain the existing ordered graph. Schema v14 strictly
gates new metadata while reading supported older documents. Six new test
selectors are unrun. All cited modules remain Partial: OD-018 blocks supplied
instance content/cardinality/ownership, and Prompt 10 owns compilation,
tests, recovery, runtime and visual acceptance. Evidence:
`docs/evidence/SF-AUTHORING-118-COMPONENT-SLOT-FALLBACK.md`.

## 2026-10-13 SF-AUTHORING-117 source integration (Development Prompt 4 of 10)

Bounded `SF-0902-001`–`008` / `SF-0905-001`–`008` action properties now have
native definition and instance Content controls, shared destination fields,
explicit Apply/Cancel/Reset/provenance/conflict handling, and complete atomic
binding transition guards. Supporting `SF-0308-003/004/005/008`,
`SF-0806-002/003/004/006`, `SF-1201-003/004` and `SF-1203-003/004` have source
coverage for destination transfer/equivalence, page intent retention and
duplication, dependency inspection, and resolved Link Preview/static output.
Nine new tests are written but unrun under the owner override. Schema remains
v13; no migration beyond the existing adapters is added. Source/diff review
found and corrected None decoding, missing retarget protection, virtual-section
Preview availability and stale v12 test expectations. All cited modules remain
Partial. Actual compilation, tests, native/visual acceptance, recovery and the
accumulated gate belong to Prompt 10. Evidence:
`docs/evidence/SF-AUTHORING-117-COMPONENT-ACTION-INTEGRATION.md`.

## 2026-10-13 SF-PRODUCT-UI-008 source correction (owner add-on)

The follow-up migrates the production consumers: `SiteForgeInspectorGroupStyle` governs every Inspector/Settings group; `SiteForgeRowSurface` governs Pages/Layers/Assets/Components/tab selection, hover and inactive states; shared spacing/field/status tokens govern remaining ordinary chrome. Accessibility Settings reports inherited macOS display preferences without adding canonical or preference state. The evidence file contains the complete surface/concept matrix and exact unrun acceptance source. Source/diff review did not alter component work, authored geometry, renderer transforms, AppIcon or updater policy. The feature counter remains 3 of 10.

Bounded `SF-0201`, `SF-0203`, `SF-0205`, `SF-0206`, `SF-0407`, `SF-1505`, and `SF-1605` visual-system requirements now share explicit spacing, radii, pane, Settings, launch, surface, selection, and status roles. Key shell/launch/Settings consumers use those roles without changing document geometry or enabling concept-only features. Existing visual-policy and actual-app coverage has source assertions for the refined measurements. Execution and original-resolution review are deferred to Prompt 10, so no new verification claim is made.

## 2026-10-13 SF-AUTHORING-116 source slice (Development Prompt 3 of 10)

Bounded `SF-0902-001`–`008`, supporting `SF-0905-001`–`008`, now have a source-implemented Button/Link action-property model, strict destination codec, identity-gated commands, schema-v13 persistence, override provenance, and immutable graph resolution. Test source exists but was not run under owner policy. Native action controls, internal-target transfer, and the Prompt-10 accumulated gate remain pending, so both normative modules remain Partial.

## 2026-10-12 SF-AUTHORING-115 source slice (Development Prompt 2 of 10)

Bounded `SF-0902-001`–`008`, supporting `SF-0905-001`–`008` and
`SF-0801-004/005/008`, now have a source-complete local-image component media
property. A stable versioned binding exposes the definition Image's canonical
AssetID; instances store only a typed stable-ID override, render through the
existing immutable component expansion, and expose a native project-asset
picker with inherited/authored provenance and exact Reset. The same resource
identity participates in safe deletion, dependency inspection, package
persistence, and cross-project transfer remapping.

Unit/integration and actual-app test source was added or extended for atomic
history, schema-v12 round-trip, missing/cancelled input, renderer projection,
native accessibility, and the local-image authoring journey. Per the temporary
owner-directed cadence, no test, build, verifier, linter, repository script, or
automation command was executed in Development Prompt 2 of 10. This slice is
**SOURCE IMPLEMENTED — VERIFICATION DEFERRED**, and the normative modules
remain Partial.

## 2026-10-12 verified checkpoint and SF-AUTHORING-114 focused slice

The previously blocked accumulated gate completed: repository, security,
traceability (409 records), architecture, AppIcon, retained evidence, 567
unit/integration tests, and 104 actual-app UI journeys passed (671 total, zero
failures). The source-only/unrun wording below is historical for that batch.

Bounded `SF-0902-001`–`008` and supporting `SF-0905-001`–`008` now also include
one production enum property: an Image definition exposes its canonical
Fit/Fill/Stretch value, and linked instances author or reset a stable typed
override through the Content Inspector. The focused command/history/
persistence/render-resolution test passes 1/1. Both normative modules remain
**Partial** because other property types, variants, slots, broad acceptance,
and release evidence remain deferred.

## 2026-10-08 accumulated source-batch verification

Repository/security/traceability/architecture/evidence gates pass, including
the repaired headless architecture closure. The complete non-UI run executed
566 tests and exposed three bounded contract failures; SF-0409 traceability,
canonical update-version normalization, and token-resolved static-fill output
were corrected, and those exact regressions now pass 3/3. A representative
34-selector model/integration set is green after its corrections.

The current macOS XCTest service cannot enable UI automation. Fresh focused
result bundles executed zero SiteForge journeys and timed out during runner
initialization; the full gate subsequently stalled before its first UI event.
Therefore this batch remains **verification in progress**, not DONE, and no
new normative requirement is promoted beyond Partial on this evidence.

## SF-AUTHORING-113 — Source implemented, verification in progress

Bounded `SF-0905-001`–`008` now has one stable override-path projection for
the currently supported plain-text and Boolean-visibility properties. It uses
the existing canonical definition reference, source `NodeID`, typed property
ID, and authored `PropertyID`; inherited/authored/conflict provenance is
computed from immutable project state rather than serialized twice. Definition
binding removal retains authored intent as a resettable conflict, while source
retargeting under the same stable property ID remains invalid. Central exact-
inverse commands own reset-one/reset-all scopes, native Inspector and
dependency surfaces expose recovery/counts, transfer requires complete mapping,
and static output emits a redacted blocking finding for unresolved intent.

Affected production/test sources parse, and the universal arm64/x86_64 app
build passes. Focused tests and the full gate remain unrun under the owner
testing pause. The module therefore remains Partial. See
`docs/evidence/SF-AUTHORING-113-COMPONENT-OVERRIDES.md`.

## SF-AUTHORING-112 — Source implemented, verification deferred

Bounded `SF-0205-002/003/004/006/007/008`, `SF-0901-003`–`008`,
`SF-0902-002/004/006`, and inspection-oriented `SF-0907-003/004/006/007/008`
now provide scene-local component filtering/sorting and one immutable,
cancellable, revision-gated dependency snapshot. The native Component Details
surface reports Where Used, current local dependency classes, exposed
properties, typed issues, transfer readiness, Build Diagnostics routing, and
safe removal/detach availability. Where Used preserves canonical content and
opens hidden instances in Layers without canvas ghosts. Compatible replacement
and persistent organization metadata remain unavailable because the
specification does not define them. Parser checks and one universal app build
passed; two model tests and one actual-app journey are present but unrun, and
the full gate is deferred. Evidence:
`docs/evidence/SF-AUTHORING-112-COMPONENT-DEPENDENCIES.md`.

## SF-AUTHORING-111 — Source implemented, verification deferred

`SF-0308-001`–`008` and bounded `SF-0901`/`SF-0902`/`SF-0905` now extend the
strict authored-object clipboard to complete supported local component
definitions. Envelope v2 closes image, token, reusable-style, exposed text and
visibility dependencies; validates bounded hostile graphs; reuses only
structurally equivalent destination definitions; deterministically remaps and
renames all imported identities otherwise; and compiles definition plus
instance insertion into one exact-inverse command batch. A native accessible
preflight discloses imported/reused/renamed definitions and remains neutral on
cancel or stale confirmation. One universal app build passed. Added focused
model and actual-app tests are unrun and the full gate is deferred, so the
normative modules remain Partial. Evidence:
`docs/evidence/SF-AUTHORING-111-COMPONENT-TRANSFER.md`.

## SF-AUTHORING-110 — Source implemented, verification deferred

Bounded `SF-1204-001`–`008`, `SF-1206-001`–`008`, `SF-1208-001`–`008`, and
`SF-1211-001`–`008` now share one immutable static-build compilation boundary.
It projects the established closed HTML/CSS plan, exports only referenced
content-verified image bytes, supports explicit Development and Static Release
profiles, stages contained output atomically, and reports typed redacted
compatibility findings through a native Build Diagnostics sheet. Request and
revision identity reject stale work; profiles/results remain scene-local and
noncanonical. Parser checks and one universal app build passed. Added focused
tests are unrun and the full gate is deferred, so all four normative modules
remain Partial. Evidence:
`docs/evidence/SF-AUTHORING-110-STATIC-BUILD-DIAGNOSTICS.md`.

## SF-PRODUCT-UI-007 — Verified bounded visual convergence

Bounded `SF-0201-002/003/006/008`, `SF-0203-006/008`, `SF-1505-006`–`008`,
and `SF-1605-002/006`–`008` now share one semantic visual token set across
launch, adaptive shell navigation, viewport controls, empty state, and
Settings. Navigator and Inspector destinations now remain one row, using
horizontal scroll/overflow only when constrained. A shared dynamic
blue-neutral pasteboard/grid/artboard palette replaces the flat gray wash, and
the blank canvas uses a compact header hint instead of a centered card;
canonical geometry/rendering is unchanged. The affected sources passed parser
inspection and a universal macOS build. Original-resolution dark, blank,
selected, practical-minimum, light, increased-contrast, and Reduce Transparency
captures were manually reviewed. Focused keyboard, responsive,
structural-layout, and Form accessibility journeys are green; the complete
actual-app target passed 104/104. The first full gate exposed one stale
native-tab traversal expectation, whose exact focused regression now passes.
The final documentation-inclusive `./sf verify` passed 567 unit/integration
tests plus 104 actual-app UI journeys (671 total, zero failures). The normative
modules remain Partial only for the explicitly deferred broad acceptance.
Evidence:
`docs/evidence/SF-PRODUCT-UI-007-VISUAL-CONVERGENCE.md`.

## SF-PLATFORM-UPDATE-001 — Source implemented, signing decision and verification deferred

`SF-1507-001`–`008` now have a bounded native Settings surface and typed
service boundary for public HTTPS metadata, Stable/Preview selection,
monotonic version resolution, cancellation/stale-result rejection, actionable
offline/malformed/incompatible/policy-blocked states, and content-free
diagnostics. A pure trust policy fails closed across owner authorization,
channel, rollback, HTTPS artifact, signature, integrity, bundle identity, and
system compatibility. No feed URL or installer is enabled. Automatic checking
is stored only as a local preference and is truthfully unscheduled while the
trusted feed is unconfigured. `OD-017` blocks signed install enablement. The
universal app build passed; test source is present but unrun, so the normative
module remains Partial. Evidence:
`docs/evidence/SF-PLATFORM-UPDATE-001-SAFE-UPDATES.md`.

## SF-AUTHORING-109 — Source implemented, verification deferred

`SF-0504-001`–`008`, `SF-0510-001`–`008`, and `SF-0511-001`–`008` now have a
bounded canonical positioning/reusable-style/interaction-state foundation,
one identity-gated exact-inverse registry, immutable canvas and closed static
output adoption, native Inspector controls, scene-local forced preview, and
privacy-preserving diagnostics. Focused source tests and a parser-only syntax
check are present; runtime verification is deferred, so all three normative
modules remain Partial. Evidence:
`docs/evidence/SF-AUTHORING-109-POSITIONING-REUSABLE-STATES.md`.

## SF-PRODUCT-UI-005 — AppIcon v2 source implemented, verification deferred

`SF-0201-009` now names the exact owner-supplied v2 source at
`docs/design-assets/siteforge-app-icon-sf-gradient-approved-v2.png`. The
offline packaging boundary removes only edge-connected exterior matte and
regenerates the complete ten-rendition macOS catalog. Static validation binds
the source SHA-256, compares every rendition with the deterministic transform,
checks RGBA dimensions and exterior alpha, proves enclosed white SF pixels are
retained, and confirms AppIcon selection in Debug and Release. The native
welcome surface reads `NSApp.applicationIconImage`; standard About and
Dock/Finder identity use the same packaged asset. App-host and visual runtime
review are unrun under the owner pause, so the bounded requirement remains
Partial. Evidence: `docs/evidence/SF-PRODUCT-UI-005-APP-ICON-V2.md`.

## Verified authoring checkpoint — 2026-10-07

The bounded implementation through `SF-AUTHORING-105`, plus `SF-AUTHORING-107` and
`SF-PRODUCT-UI-005/006`, is integrated. The authoritative `./sf verify` passed
repository/security/traceability/architecture checks and all 640 tests: 542
unit/integration plus the complete 98-journey UI target. Its shared native
text-entry helper resolves live SwiftUI replacement controls and preserves
automatic NSTextView first-responder state. Normative modules remain Partial
where their evidence documents list deferred product scope.

Older source-only entries below are chronological detail; their “verification
deferred” wording is superseded for the bounded slices named above.

## SF-AUTHORING-108 — Source implemented, verification deferred

`SF-0409-001`–`008` now have one canonical isolation-root marker, a central
identity-gated exact-inverse command, immutable subtree projection, native
breadcrumb/exits, and scene-local Focus and read-only Presentation modes.
Selection, viewport, and pane context restore where still valid. Focused test
source is present but unrun, so SF-0409 remains Partial. Evidence:
`docs/evidence/SF-AUTHORING-108-CANVAS-MODES.md`.

## SF-AUTHORING-106 — Source implemented, verification deferred

Bounded `SF-0204-001`–`008` now has the approved OD-016 local creation choice.
Blank Site retains its existing Home/Not Found baseline; Starter Site is one
deterministic canonical template with stable provenance and identities, exactly
ordinary Home/About pages, semantic Header/Main/Footer Sections, System-family
Text, neutral editable copy, and no assets or visible 404 starter content. The
native welcome surface exposes both choices, and the lifecycle validates the
complete selection before installing one clean history baseline. Focused model,
lifecycle, accessibility, serialization/history, responsive-geometry, and
actual-app test source is present but unrun, so SF-0204 remains Partial. Evidence:
`docs/evidence/SF-AUTHORING-106-STARTER-SITE.md`.

## SF-AUTHORING-107 — Source implemented, verification deferred

`SF-0308-001`–`008` now have a connected bounded authored-object clipboard
path. A strict v1 envelope captures selected subtree order and verified local
asset/token dependencies without paths or workspace/history state. Native
Cut/Copy/Paste/Paste in Place/Duplicate use the active window-owned workspace,
existing document commands, exact history inverses, resource staging, stable
identity remapping, renderer/selection adoption, and redacted diagnostics.
Cross-project component closure remains an explicit typed rejection. New model,
security, dependency, history, and actual-app test source is unrun, so SF-0308
remains Partial. Evidence:
`docs/evidence/SF-AUTHORING-107-CLIPBOARD-TRANSFER.md`.

## SF-AUTHORING-105 — Source implemented, verification deferred

Bounded `SF-0201-002/003/004/006`, `SF-0204-002/003/004/006`, and supporting
`SF-1504-001/003/004/006` now connect successful user-authorized Open to a
path-free native Recent Projects list. Reopen resolves the existing retained
bookmark and returns through the normal lifecycle; stale/missing access keeps
intent and offers Locate, while recency removal leaves authorization intact.
No project package or canonical document stores launch recency. New focused
tests are unrun, so the modules remain Partial. Evidence:
`docs/evidence/SF-AUTHORING-105-RECENT-PROJECTS.md`.

The broader source-completeness classification and dependency-ordered gaps are
recorded in `docs/evidence/SF-SOURCE-COMPLETENESS-AUDIT.md`; no overall source
completion claim is made.

## SF-PRODUCT-UI-006 — Source implemented, verification deferred

Bounded `SF-0201-006/009` and `SF-0203-003/006` now have a reconciled launch
and toolbar hierarchy. The
welcome state uses the approved static AppIcon and direct New Site/Open Project
actions. Five essential tools remain persistent; six additional implemented
tools use one native accessible menu while preserving the central Insert and
shortcut routes. This is scene-local command presentation, never project
content. Updated test source has not run, so the modules remain Partial.
Evidence: `docs/evidence/SF-PRODUCT-UI-006-LAUNCH-TOOLBAR.md`.

## SF-AUTHORING-104 — Source implemented, verification deferred

Bounded `SF-0206-004/006/008`, `SF-1507-003/004/006`, `SF-1602-004/006`, and
`SF-1607-002/003/004/006/008` now have a native Support settings surface with
truthful build/update/recovery provenance and a cancellable, stale-safe,
content-free diagnostic report workflow. Copy and user-selected export require
a generated reviewable report; failures disclose closed categories without
paths or content. Test source exists but has not run under the owner pause, so
all four normative modules remain Partial. Evidence:
`docs/evidence/SF-AUTHORING-104-SUPPORT-DIAGNOSTICS.md`.

Last updated: 2026-10-05.

SF-AUTHORING-103 is source-implemented but unverified. Local Preview now builds
an immutable all-website-page runtime through the production scene resolver,
projects validated stable Link targets, and offers native page, Back, Forward,
Refresh, and Done controls. Internal navigation and history are scene-local;
the editor page, selection, canonical document, revision, and history remain
unchanged. Missing targets are inert with recovery guidance, external targets
do not execute, and Preview uses the resolved page artboard instead of object-
union bounds. New focused tests are unrun, so `SF-1102`, `SF-1201`, and
`SF-1202` remain Partial. See
`docs/evidence/SF-AUTHORING-103-PREVIEW-NAVIGATION.md`.

SF-AUTHORING-102 is source-implemented but unverified. A strict versioned
fluid-value payload owns stable identity plus monotonic minimum, preferred,
maximum, and linear interpolation intent. The existing responsive geometry,
container layout, typography, immutable canvas preparation, breakpoint
comparison, and closed static-output paths now resolve that one source for
width/height, font size/line height, and padding/gap. Explicit breakpoint
literals retain precedence. Native Layout controls keep drafts noncanonical
and commit or remove one identity-gated property transaction with truthful
mixed/inapplicable state. Focused test source is unrun; `SF-0604` remains
Partial. See `docs/evidence/SF-AUTHORING-102-FLUID-VALUES.md`.

SF-AUTHORING-101 is source-implemented but unverified. The viewport and View
menu now open a native Desktop/Tablet/Mobile comparison sheet. Its pure policy
projects existing resolved structural geometry, effective visibility, and
responsive property provenance for the selection or active page. Review
actions change only the scene preset; no canonical comparison state, command,
history entry, or package member exists. Focused model and UI test source is
unrun. Custom breakpoints, simultaneous canvases, orientation/safe-area
simulation, responsive style/content/assets/components, fluid values,
container queries, broad preview/export parity, scale/accessibility matrices,
and release acceptance remain Partial. See
`docs/evidence/SF-AUTHORING-101-RESPONSIVE-COMPARISON.md`.

SF-AUTHORING-100 is source-implemented but unverified. Components definition
rows now expose a native Rename workflow with scene-local draft/cancel and
specific validation. `ComponentCommandRegistry` compiles one atomic graph
transaction that renames the stable definition and every linked instance while
preserving definition PageID, instance NodeIDs, overrides, geometry, child
data, and ordering. Exact history and package round-trip are covered by new
source tests, but none ran under the owner pause; `SF-0901`/`SF-0902` remain
Partial. See `docs/evidence/SF-AUTHORING-100-COMPONENT-RENAME.md`.

SF-AUTHORING-099 is source-implemented but unverified. Heading is now a visible
Basic Elements item and native Insert command that creates an existing Text
node with deterministic 360×48 geometry, `Heading` content, bold 32/38
typography, and authored `<h2>` semantics. It reuses canonical insertion,
Typography, Content, semantic role, renderer, selection, history, persistence,
and accessibility paths; no parallel node or renderer was introduced. Focused
model/actual-app test source is added but unrun, so `SF-0405`, `SF-0507`, and
`SF-1203` remain Partial. See
`docs/evidence/SF-AUTHORING-099-HEADING-TEMPLATE.md`.

SF-AUTHORING-098 is source-implemented but unverified. Applicable Frame, Text,
Section, Stack, Grid, Button, and Link selections now expose canonical authored
Accessible name and Description metadata in the Accessibility Inspector, with
defaulted/authored/mixed provenance, scene-local drafts, identity-gated atomic
commits, exact history, stable property identity, and package round-trip. The
same resolved values project to canvas accessibility and escaped static
`aria-label`/`aria-description`; role remains owned by the typed semantic-
element registry. Image and Form keep their dedicated schemas. Focused
model/output/actual-app test source is added but unrun, so `SF-0701`, `SF-0702`,
and `SF-1203` remain Partial. See
`docs/evidence/SF-AUTHORING-098-GENERAL-ACCESSIBILITY.md`.

SF-AUTHORING-097 is source-implemented but unverified. Blank-canvas drags now
produce a scene-owned directional marquee through the existing selection
registry: left-to-right contains visible clipped geometry; right-to-left
intersects it; Shift and Command add or toggle in stable paint order. Its
accent rectangle is editor-only, cancellation/stale identities retain the last
valid selection, and committed IDs continue through the existing canvas,
Layers, Inspector, status, and accessibility projections. Focused model and
actual-app test source is added but unrun, so `SF-0402` remains Partial. See
`docs/evidence/SF-AUTHORING-097-MARQUEE-SELECTION.md`.

SF-AUTHORING-096 is source-implemented but unverified. The Form Content and
Accessibility tabs now share a read-only projection of canonical field role,
accessible name, machine name, required state, help, options, bounds, and
property provenance. Mixed selections report Mixed rather than borrowing the
primary field. Form-level accessibility exposes configuration counts, the
existing category-only local validator, and the disabled/unconfigured submit
boundary. Writes still use the identity-gated atomic Form registry; test source
is added but unrun. `SF-0701`, `SF-0702`, `SF-0705`, and `SF-1006` remain
Partial. See `docs/evidence/SF-AUTHORING-096-FORM-ACCESSIBILITY-VALIDATION.md`.

SF-AUTHORING-091–095 are source-implemented but unverified. Email, Text Area,
Checkbox, Select, and Submit are real Form-only Elements and native Insert
actions backed by the established Text/form-field schema and atomic insertion
registry. Deterministic geometry and metadata flow into Content Inspector,
history, serialization, and safe static form output. Select seeds stable
ordered options; Submit remains explicitly disabled/unconfigured in output.
Shared model/output/UI test source is added but unrun. `SF-0405`, `SF-1006`,
and `SF-1202` remain Partial. See the five `SF-AUTHORING-091`–`095` evidence
notes.

SF-AUTHORING-090 is source-implemented but unverified: a selected Form can
receive a canonical Text-backed Input field from Elements or Insert, with
defaulted `form.field.v1` metadata and one undoable insertion. Non-Form
destinations are rejected. Model/actual-app test source is added but unrun;
`SF-0405` and `SF-1006` remain Partial. See
`docs/evidence/SF-AUTHORING-090-FORM-INPUT-TEMPLATE.md`.

SF-AUTHORING-086–089 are source-implemented and unverified. Divider, Header,
Navigation, and Footer are no longer disabled Elements rows; the same typed
Frame/Section insertion path now creates distinct, deterministic authored
templates and semantic section roles, also available from the native Insert
menu. Model/UI test source was added but not executed under the owner pause.
See `docs/evidence/SF-AUTHORING-086-089-ELEMENT-TEMPLATES.md`.

SF-AUTHORING-085 is source-implemented, unverified. Quick Open component
definition results now offer a distinct Insert Instance action routed through
the existing component registry, with live PageID/parent checks and no sheet
dismissal on command rejection. The actual-app test source covers rendered
adoption and Undo/Redo but remains unrun. See
`docs/evidence/SF-AUTHORING-085-QUICK-OPEN-COMPONENT-INSERT.md`.

SF-AUTHORING-084 is source-implemented and unverified: Quick Open asset search
now offers a separate direct Image insertion action that revalidates AssetID
and uses the existing Image command, with scene-selection rollback on rejection.
The real-app source journey covers one insertion and Undo/Redo but was not run
under the owner pause. See `docs/evidence/SF-AUTHORING-084-QUICK-OPEN-IMAGE-INSERT.md`.

SF-AUTHORING-079–083 extend the source-only ten-slice cycle. Quick Open New
Page uses the existing native page-editor transaction after its search sheet
dismisses. Components has native current-definition name search; Assets has
scene-only All/Used/Unused filtering composed with its existing search; Quick
Open can reveal current-project AssetIDs and component-definition PageIDs in
their real navigators without inserting or modifying them. Focused model/UI
test source is added, but has not run under the owner's five-slice execution
restriction. The approved `SF-0201-009` wording was synchronized into the
editable publication copy and its affected rendered pages were inspected.
No cycle gate, commit, or hosted result is claimed yet; all cited normative
modules remain Partial. See `docs/evidence/SF-AUTHORING-079-083-QUICK-OPEN-DISCOVERY.md`.

SF-PRODUCT-UI-005 and SF-AUTHORING-075–078 are an owner-directed source-only
half-batch, not a verified milestone. The approved gradient SF source now feeds
all ten checked-in AppIcon variants through an offline exterior-matte removal
script. Quick Open now projects a closed list of Frame/Text, structural,
Button/Link/Form, and Image actions; each dispatches through the existing
validated insertion/import boundary rather than a second document command.
Four policy tests, one actual-app journey, and stronger AppIcon assertions were
added as source. No tests, UI automation, `./sf verify`, local commit, or
GitHub action ran under the explicit batch restriction. `SF-0201`, `SF-0205`,
`SF-0405`, and `SF-0801/0802` remain Partial. See
`docs/evidence/SF-PRODUCT-UI-005-QUICK-OPEN-INSERTIONS.md`.

Batch SF-AUTHORING-065–074 local acceptance: one complete `./sf verify`
executed 504 unit/integration tests (all passed) and 81 UI tests (79 passed,
two failed). The keyboard traversal assertion was updated for the newly native
Pages search focus stop. The Layers type-filter journey was corrected to query
its own picker and account for the structural Root as a Frame-kind row. Both
exact failed journeys passed focused reruns; no second full-gate pass is
claimed under the owner's repair cadence. Original-resolution Elements,
Layers, Quick Open, and Settings screenshots were reviewed. `SF-0205` and
`SF-0206` remain Partial outside these bounded slices.

SF-AUTHORING-074 adds an explicit All/Pages/Layers/Actions scope to native
Quick Open under bounded `SF-0205-003/004/006/008`. Scope filters existing
authorized result projections and recent sections without changing PageID,
NodeID, command validation, or canonical document content. Focused policy
and actual-app tests passed in the batch, completing the ten source slices
065–074. Original-resolution scope screenshots were reviewed. See
`docs/evidence/SF-AUTHORING-074-QUICK-OPEN-SCOPES.md`.

SF-AUTHORING-073 adds bounded scene-local recent Layers to Quick Open under
`SF-0205-003/004/006/008`. Only successful Layers selection records a NodeID;
projection revalidates against the current page's authorized targets and
document identity. No visit history enters canonical content or packages.
Focused unit and actual-app tests passed in the batch; the recent-Layers
screenshot was reviewed. See
`docs/evidence/SF-AUTHORING-073-RECENT-LAYERS.md`.

SF-AUTHORING-072 adds bounded, deduplicated recent pages to native Quick Open
under bounded `SF-0205-003/004/006/008` and existing page navigation. The
list stores stable PageIDs in scene memory, revalidates against the live
document, and resets on document identity change. It neither serializes nor
alters project history. Focused policy and actual-app tests passed in the
batch; the recent-pages screenshot was reviewed. See
`docs/evidence/SF-AUTHORING-072-RECENT-PAGES.md`.

SF-AUTHORING-071 extends Quick Open with a closed list of non-destructive
Fit Document, Actual Size, and Toggle Grid actions under bounded
`SF-0205-002/003/004/006/008`, using the existing scene-local viewport/Grid
paths (`SF-0407`). The actions do not enter document history, packages, or
authored pixels. Focused policy and actual-app tests passed in the batch;
the Actions screenshot was reviewed. See
`docs/evidence/SF-AUTHORING-071-QUICK-OPEN-ACTIONS.md`.

SF-AUTHORING-070 implements an editor-only native Quick Open sheet for
current-document pages and current-page authorized Layers under bounded
`SF-0205-002/003/004/006/008`. A visible navigator button and View-menu
`Command-Shift-O` share the same active-window state. Results retain PageID/
NodeID and canonical order and dispatch through existing `selectPage` and
`selectLayer` paths; Cancel and no-result state are noncanonical. Focused
policy and actual-app tests passed in the batch, with sheet visual review;
see `docs/evidence/SF-AUTHORING-070-QUICK-OPEN.md`.

SF-AUTHORING-069 implements a native Layers NodeKind filter composed with
the existing local name query (`SF-0205-003/004/006/008`). The picker filters
only existing authorized targets and preserves selection, stable IDs, paint
order, project data, and renderer adoption. Show Selected Layer clears both
filters to recover a hidden selected row. The unit test passed in the batch;
the exact UI journey passed after picker-scoped querying and a truthful
two-Frame-kind fixture assertion. Both filter screenshots were reviewed. See
`docs/evidence/SF-AUTHORING-069-LAYERS-TYPE-FILTER.md`.

SF-AUTHORING-068 implements scene-local native Elements catalogue search under
bounded `SF-0205-002/003/004/006/008` and existing `SF-0405-002/006`.
Search matches names/categories without changing stable item identity,
availability, insertion commands, or project content. A count, no-result state,
Clear Search, and Escape are present. Focused policy and actual-app tests
passed in the batch; original-resolution result/empty/unavailable screenshots
were reviewed. `SF-0205` remains Partial;
see `docs/evidence/SF-AUTHORING-068-ELEMENTS-SEARCH.md`.

SF-AUTHORING-067 adds a native Layers search over the current page's existing
authorized targets (`SF-0205-002/003/004/006/008`, supporting
`SF-0402-002/006`). It preserves stable NodeIDs, paint order, and selection
while filtering; Return uses the existing Layers selection command, Escape
clears the query, and no-result/filtered-selection states offer a visible
recovery action. The new pure policy and actual-app journeys plus the affected
existing keyboard/multi-selection journey passed focused 3/3. Three original-
resolution states were reviewed. `SF-0205` remains Partial; the later batch
result is recorded above. See
`docs/evidence/SF-AUTHORING-067-LAYERS-SEARCH.md`.

SF-AUTHORING-066 adds a scene-local native Pages search field under bounded
`SF-0205-002/003/004/006/008` and existing `SF-0303-002/006`. It matches
current-document page names and routes case/diacritic-insensitively in canonical
page order. Return opens the first result; Escape and Clear Search restore the
list, and Show Selected Page recovers a filtered-out current page. Search alone
does not change selection, project revision, history, or package content. The
new model and UI journeys plus the affected Pages keyboard-navigation journey
passed focused 3/3; three original-resolution states were reviewed. `SF-0205`
remains Partial; the later batch result is recorded above.
See `docs/evidence/SF-AUTHORING-066-PAGES-SEARCH.md`.

SF-AUTHORING-065 adds a native application-only Reset tab for the two existing
Appearance and new-workspace Grid defaults (bounded `SF-0206-002/003/004/006/008`).
One explicit confirm action captures both exact records, rejects unsaved drafts,
managed preferences, and stale storage, then removes both with rollback on a
write mismatch. Cancel is neutral; Restore Previous recovers the prior records
within the Settings session. The existing tabs refresh from committed storage;
projects and open-workspace Grid state do not participate. Five focused model
tests and three affected actual-app Settings journeys passed 8/8;
five full-resolution Settings states were reviewed. No project schema, shared
document persistence, renderer, or global workspace boundary changed, so this
slice did not rerun the broad gate; the later batch result is recorded above.
`SF-0206` remains Partial. See
`docs/evidence/SF-AUTHORING-065-APPLICATION-RESET.md`.

SF-AUTHORING-064 adds an application-local Canvas Settings default for Grid
visibility in newly created workspaces (bounded `SF-0206-002/003/004/006/008`;
supporting `SF-0407-006`). A versioned, strictly decoded preference stays out of
project packages; draft, Apply, Cancel/Escape, Reset, stale-context rejection,
and session restoration use the existing native Settings window. The live
toolbar/View-menu Grid toggle remains scene-local and existing workspaces do
not change when the default is saved. Three exact unit tests and three affected
actual-app journeys passed focused 6/6; five original-resolution new-slice
captures were reviewed. No post-063 full gate, commit, push, or hosted result
is claimed for that focused slice; the later batch result is recorded above.
`SF-0206` remains Partial; see
`docs/evidence/SF-AUTHORING-064-CANVAS-SETTINGS.md`.

SF-PRODUCT-UI-004 adds an owner-approved, original static AppIcon and bounded
native frosted-pane refinement (`SF-0201-009`; supporting `SF-0201-003/006`,
`SF-1505-006`, `SF-1605-002/006`). Debug and Release select the same complete
macOS icon catalog; the built app contains its icon and bundle registration.
Navigator/Inspector use native behind-window material, with opaque Reduce
Transparency and stronger Increased Contrast boundaries. Three focused unit
and three affected UI selectors passed (6/6); seven full-resolution shell
screenshots and the built icon were reviewed. The XCTest Dock screenshot still
showed a generic icon, so fresh Finder/Dock cache presentation remains an
explicit visual follow-up. No new full gate, commit, push, or hosted result is
claimed. See `docs/evidence/SF-PRODUCT-UI-004-BRANDING-SHELL.md`.

SF-AUTHORING-063 passed its local prompt-ten checkpoint: bounded project-local image-asset folder,
tag, and favorite organization (`SF-0801` Partial). Optional schema-eleven
metadata preserves existing asset/resource identity and schema-ten decoding;
native Assets controls use one revision- and scene-guarded history command.
Focused model/migration/static-reference tests passed 4/4; the exact native
import/organize/filter/undo/reopen journey passed 1/1 after the console was
unlocked, and five original-resolution screenshots were reviewed. The
tenth-prompt gate passed 486/486 unit/integration and 70/70 UI tests on
2026-09-29 (556 total, zero failures). Previously,
an earlier managed UI launch was denied before testing by macOS testmanagerd
sandbox error 159, while a later direct UI run completed 70 tests and exposed
the two selection failures corrected below. The final post-repair full gate
passed. This tree remains uncommitted; no hosted/release completion is claimed. See
`docs/evidence/SF-AUTHORING-063-ASSET-ORGANIZATION.md`.

Focused checkpoint recovery (`SF-0402-005`, `SF-0601-003`, `SF-0602-003`):
the direct UI run completed 70 tests, with 68 passing and two Mobile-preset
selection failures. `SelectionCommandRegistry.adopt` incorrectly cleared a
valid selection when the selected Frame became fully artboard-clipped. The
corrected scene-local retention passes one focused model test and both exact
UI journeys (2/2); reviewed Tablet/Mobile/Reveal attachments show no ghost
overlay and truthful accessibility status. The broader SF-AUTHORING-063 gate
subsequently passed 556/556. See `docs/evidence/SF-RESPONSIVE-SELECTION-RECOVERY.md`.

SF-AUTHORING-062 adds a bounded component Boolean visibility-property
foundation (`SF-0901`, `SF-0902`, `SF-0905` Partial). Definition children own a
stable property ID, name, and default; instances may author or reset a typed
override without changing the definition. Component expansion resolves the
visibility before layout, canvas/Preview rendering, accessibility projection,
and closed static output. The native Content Inspector exposes inherited versus
authored provenance, and Layers retains a read-only hidden-child status. Exact
focused results and original-resolution visual review are recorded in
`docs/evidence/SF-AUTHORING-062-COMPONENT-VISIBILITY.md`. The prompt-nine full
gate and hosted checkpoint have not run.

SF-AUTHORING-061 is a focused local Frame/Section image-fill checkpoint
(`SF-0508`, `SF-0801`, `SF-0802` Partial). A strictly validated optional
AssetID plus Fit/Fill mode reuses existing package resources and typed history;
the image paints above solid/gradient backgrounds inside the same rounded
object clip, with object opacity applied once. Asset deletion accounts for
both Image nodes and image fills. Native Inspector selection and the immutable
canvas/Preview/static projections are wired. Focused model and exact native
pixel checks and the real-app import/Inspector/undo/reopen journey passed 3/3
exact selectors. Four original-resolution screenshots were reviewed; see
`docs/evidence/SF-AUTHORING-061-FRAME-SECTION-IMAGE-FILL.md`. Existing runtime
warnings are recorded there. No prompt-eight full gate or hosted run occurred.

SF-AUTHORING-060 adds a bounded native whole-object text foreground for
Text, Button, and Link (`SF-0507`, `SF-0508`, `SF-0509` Partial). Optional
normalized RGBA channels preserve automatic legacy color when omitted;
target-keyed local Color Tokens retain a literal fallback. The existing typed
typography/token transactions provide history and stable property identity.
Native committed text and inline editing use sRGB, and the closed static
projection emits the resolved color. Focused model, render, and actual-app
checks passed; four Inspector/canvas captures were reviewed. See
`docs/evidence/SF-AUTHORING-060-TEXT-FOREGROUND.md`. The prompt-seven full
gate and hosted checkpoint have not run.

SF-AUTHORING-059 extends the bounded local Color Token path to authored Border
and Outer Shadow colors (`SF-0509`, `SF-0506`, `SF-0508` Partial). Schema ten
migrates schema-nine fill-only references to a target-keyed property namespace
without changing TokenIDs, PropertyIDs, literal fallbacks, or unrelated style.
The central token registry handles bind/unbind and in-use deletion, and shared
resolution feeds the native canvas and closed Frame/Section static output.
The native Design Inspector exposes a target picker and bound/literal state.
Focused results and remaining limits are in
`docs/evidence/SF-AUTHORING-059-APPEARANCE-TOKENS.md`; the prompt-six full gate
has not run.

SF-AUTHORING-058 has a focused base-only fixed-sizing foundation for Frame and
Image (`SF-0505-001`–`008`, Partial). Versioned typed min/max and aspect
properties preserve NodeProperty IDs and provenance; strict document validation
rejects malformed or contradictory values. The central sizing command clamps
base numeric and pointer geometry, provides exact history, and feeds a native
Layout Inspector with scene-local drafts and Reset. The immutable static tree
projects only closed validated sizing declarations. Four focused model/static/UI
selectors passed; three native window captures were visually reviewed. No
full gate was run under the prompt-5 reset policy. See
`docs/evidence/SF-AUTHORING-058-SIZING-CONSTRAINTS.md`.

SF-AUTHORING-057 has a focused local color-token foundation: versioned stable
RGBA token records, reversible solid-fill binding and safe unbinding, native
Design Inspector controls, and shared canvas/Preview/closed-static resolution.
The bounded model, migration, static-output, and actual-app focused tests pass;
the full SF-0509 module and the tenth-prompt verification gate remain Partial.
See `docs/evidence/SF-AUTHORING-057-LOCAL-COLOR-TOKENS.md`.

SF-AUTHORING-037 is IN PROGRESS. A pure local validation engine resolves the
canonical Form field schema against a caller-owned ephemeral visitor snapshot:
required/text/email/select/checkbox checks, stable form/field result identity,
revision/scene/renderer rejection, and redacted failure categories. It has no
document, history, package, autosave, recovery, or submission write path. The
Form Inspector can adopt the current category-only result for an empty local
draft; its static-output indicator explicitly reports that submission is
unavailable. Focused non-UI coverage is green (3/3). See
`docs/evidence/SF-AUTHORING-037-LOCAL-VALIDATION.md`.

SF-AUTHORING-036 remains IN PROGRESS. Form is now an enabled canonical Elements
and Insert action; its empty 320×180 container uses the shared insertion,
selection, Layers, renderer, and package path. Content presents a truthful
unavailable Form summary, while Text children of Form receive native field
kind, label, machine name, help, required, and Select-options controls. One
identity-gated `FormInspectorCommandRegistry` compiles validated edits into
atomic generic history with exact undo/redo and package/recovery preservation.
Focused non-UI coverage is green; actual-app UI evidence and visitor/runtime
submission behavior remain deferred. Ephemeral local validation is tracked in
SF-AUTHORING-037; release acceptance remains deferred. See
`docs/evidence/SF-AUTHORING-036-FORM-FOUNDATION.md`.

SF-AUTHORING-026 is IN PROGRESS: current authored node kinds resolve a typed,
versioned semantic HTML element with omitted/defaulted/authored provenance.
The native Design Inspector uses the identity-gated transaction path; raw HTML,
generated markup, browser runtime and publishing remain out of scope. See
`docs/evidence/SF-AUTHORING-026-SEMANTIC-ELEMENTS.md`.

SF-AUTHORING-025 is hosted verified: the native Preview command captures an
immutable adopted render-plan snapshot at an explicit open/refresh boundary.
The preview is scene-local and has no document/history write path. Focused
model and native UI evidence covers empty/unavailable status, snapshot refresh,
editor-chrome exclusion and Close focus restoration. The final gate passed 430
unit/integration + 63 UI = 493 tests with zero failures. SF-1201/SF-1202 remain
Partial; browser runtime, HTML/CSS/JS, export/publishing and SF-1204
are excluded. Actions `36166584811` passed at `1ab912e` with the same 493
tests and zero failures. SF-CI-025 is closed.

SF-CANVAS-POINTER-001 is locally verified: native backing-layer ownership removes
the duplicate container reflection; empty guidance yields during creation.
Independent native-event and painted-edge regression evidence is recorded in
`docs/evidence/SF-CANVAS-POINTER-001.md`. Ten affected renderer checks and the
native pointer journey pass; twelve final captures passed visual review.

SF-AUTHORING-024 is locally verified: exposed plain-text definition properties,
independent instance overrides, removal-based reset, non-destructive binding
guards and schema-v8 compatibility. Eight new model/renderer checks and three
affected budget/resource checks pass, plus the native two-instance journey.
Five original-resolution captures passed visual review. The combined final
`./sf verify` passed 429 non-UI + 61 UI = 490 tests, zero failures, including
repository checks. Hosted confirmation pending. Bounded SF-0902/0905 remain Partial; see
`docs/evidence/SF-AUTHORING-024-COMPONENT-TEXT.md`.

SF-AUTHORING-023 is locally verified and DONE: native application-only Appearance Settings,
with preview/apply/cancel/reset/restoration and versioned app-local persistence.
Bounded SF-0206-002/003/004/006/008 evidence is recorded in
`docs/evidence/SF-AUTHORING-023-APPEARANCE-SETTINGS.md`; module remains Partial.
No canonical project preference coverage is claimed. Focused acceptance passed
6 model + 1 UI tests; five native Settings captures were visually reviewed.
Final `./sf verify` passed 420 unit/integration + 59 UI = 479 tests, zero failures.
Repository checks passed. Hosted Actions `34252345248` passed at `b50375c`.

SF-AUTHORING-022 and the integrated SF-AUTHORING-021 hosted repair are VERIFIED
AND DONE within their bounded scopes. Actions `34172995329` at `bb5992f`
passed `./sf verify`: 414 unit/integration + 58 UI = 472 tests, zero failures.
The notes below preserve the local and hosted-repair chronology; they do not
supersede this final result. Normative component modules remain Partial.

Pre-hosted local evidence: focused checks cover
pre-allocation expansion limits, strict schema rejection, resource save/recovery
and historical fixtures. New component placement respects the visible selected
parent. Revised safe-delete and compact visual acceptance now pass in native
XCTest: both focused journeys passed independently, and retained window images
were reviewed. The earlier automation authentication block is resolved.
Final `./sf verify` passed 413 unit/integration + 56 UI = 469 tests, zero
failures, with all repository gates green. See
`docs/evidence/SF-AUTHORING-022-LOCAL-COMPONENTS.md`. Hosted acceptance is not
inferred from this local result.

Hosted follow-up `34165188350` exposed two narrow-display pointer failures,
not canonical component/page failures. Both corrected journeys and the new
1024-point edge-alignment regression passed together 3/3. The component
evidence records the retained recording, screenshots and bounded CI headroom.
The next hosted attempt passed the component workflow; the remaining placement
observer and native image-panel query defects now have six passing affected
selectors, including actual window movement. See the same evidence chronology.

SF-AUTHORING-021 is locally verified: native static page creation, name/route
editing, duplicate/delete/reorder and live link targets share canonical
transactions and preserved history. Five focused model and two new UI selectors,
plus the affected prior compact journey, passed. Seven window images were
reviewed. Final verification passed 404 non-UI + 54 UI = 458 tests, zero
failures. Hosted acceptance follows the commit. SF-0303 remains
Partial; see `docs/evidence/SF-AUTHORING-021-STATIC-PAGES.md`.

SF-AUTHORING-020 is locally verified: schema-v6 Button/Link nodes, native label
and typed internal/external target editing, immutable glyph rendering,
atomic subset edits, missing-target preservation and exact history/package
round trips are implemented. All three new actual-app journeys and reviewed
compact/internal-target visuals pass. Final `./sf verify` passed 399 non-UI
and 52 UI tests (451 total), zero failures. Actions `34000476753` passed
the same hosted totals for `85615b9`. SF-0806 and SF-1102 remain Partial. See
`docs/evidence/SF-AUTHORING-020-BUTTON-LINK.md` for exact scope and evidence.

SF-AUTHORING-041 has begun a bounded static-control compiler foundation. Only
typed canonical Link routes are projected into immutable markup; generated
Button markup is intentionally inert, and unresolved internal targets remain
accessible but do not become raw URLs. This does not enable browser runtime,
actions, submission, static file export, or release acceptance. Typed
new-context Links emit only safe static `noopener noreferrer` attributes.
Evidence is in
`docs/evidence/SF-AUTHORING-041-STATIC-CONTROLS.md`; local test execution is
paused by owner instruction for this checkpoint. The queued focused regression
is `CanvasRendererTests.testStaticControlCompilerEscapesTypedRoutesAndKeepsMissingTargetsInert`.

SF-AUTHORING-042 has begun a bounded static-navigation compiler foundation.
`StaticNavigationEmitter` projects only ordered persisted Home and standard
pages that have validated static output routes, marks the generated page with
`aria-current=page`, and omits special/unavailable pages without mutating the
canonical document. Nested generated paths use safe relative links. Browser runtime, navigation authoring, static file export,
and publishing remain deferred; evidence is in
`docs/evidence/SF-AUTHORING-042-STATIC-NAVIGATION.md`. Local test execution is
paused by owner instruction.

SF-AUTHORING-043 has begun a bounded static layout-output parity foundation.
`StaticLayoutOutputEmitter` projects only typed canonical base geometry,
explicit Tablet/Mobile overrides, and visibility into a NodeID-scoped CSS
allowlist. It keeps base/inherited state and breakpoint overrides distinct,
uses deterministic decimal rounding, and does not mutate or serialize
document content. Raw CSS/media input, browser layout, flex/grid/container
queries, static-file export, publishing, and release acceptance remain
deferred. Evidence is in
`docs/evidence/SF-AUTHORING-043-STATIC-LAYOUT.md`; local test execution is
paused by owner instruction.

SF-AUTHORING-044 has begun the dependency-safe static multi-page layout-plan
integration. `MultiPageStaticBuildPlanner` now includes the immutable typed
layout projection as a deterministic `styles.css` plan artifact whenever
canonical geometry exists. It shares SF-AUTHORING-043's selectors and
responsive cascade without creating files, linking a browser document shell,
or mutating canonical content. Evidence is in
`docs/evidence/SF-AUTHORING-044-STATIC-LAYOUT-PLAN.md`; local test execution
is paused by owner instruction.

SF-AUTHORING-045 has begun static typography-output parity. The static tree
now carries canonical plain Text separately from editor state and escapes it
at the HTML boundary. `StaticTypographyOutputEmitter` projects only resolved,
validated scalar typography and fixed enum mappings; the canonical System
family maps to `system-ui`, while arbitrary installed-family names are safely
omitted. Component overrides/defaults remain canonical and unmodified; this
slice does not flatten components. Rich text, raw HTML/CSS, custom/remote
fonts, browser rendering, responsive typography, generated files, publishing,
and release acceptance remain deferred. Evidence is in
`docs/evidence/SF-AUTHORING-045-STATIC-TYPOGRAPHY.md`; local test execution is
paused by owner instruction.

SF-AUTHORING-046 has begun static Image resource-reference parity. The
immutable static tree carries canonical AssetID, alt/decorative intent, and an
optional verified content-addressed path from the existing resource planner.
Missing/corrupt plan entries remain an explicit safe missing-resource state;
they never become a Finder path, raw URL, or canonical mutation. Resource-byte
export/writes, browser loading, remote assets, responsive source sets,
publishing, and release acceptance remain deferred. Evidence is in
`docs/evidence/SF-AUTHORING-046-STATIC-IMAGE-REFERENCES.md`; local test
execution is paused by owner instruction.

SF-AUTHORING-047 has begun static Image fit/focal output parity. The static
stylesheet maps only canonical Fit/Fill/Stretch and finite normalized focal
coordinates to fixed `object-fit`/`object-position` declarations using the
existing stable Image selector. It preserves the original resource and
canonical geometry; image crops/renditions, transforms, responsive sources,
browser loading, generated resource writes, publishing, and release acceptance
remain deferred. Evidence is in
`docs/evidence/SF-AUTHORING-047-STATIC-IMAGE-PRESENTATION.md`; local test
execution is paused by owner instruction.

SF-AUTHORING-048 has begun static Image dimension and responsive-layout
parity. Verified ImageAsset pixel dimensions are retained only as safe integer
HTML sizing hints; canonical layout and explicit Tablet/Mobile geometry and
visibility continue to flow exclusively through `StaticLayoutOutputEmitter`.
This does not infer an aspect-ratio constraint or add a responsive source-set,
remote-loading, browser, generated-resource, publishing, or release path.
Evidence is in `docs/evidence/SF-AUTHORING-048-STATIC-IMAGE-RESPONSIVE-LAYOUT.md`;
local test execution is paused by owner instruction.

SF-AUTHORING-049 has begun static asset-manifest integrity projection. The
multi-page plan emits a deterministic content-free Image manifest only for
verified content-addressed references, retaining AssetID/path/dimension
provenance while omitting filenames, local paths, bytes, and metadata.
Missing/corrupt entries remain omitted from this optional plan artifact and
continue through the existing safe missing-resource markup state. Evidence is
in `docs/evidence/SF-AUTHORING-049-STATIC-ASSET-MANIFEST.md`; local test
execution is paused by owner instruction.

SF-AUTHORING-050 has begun static semantic-element resolution parity. The
existing typed semantic resolver is now shared by the Inspector and immutable
static compiler, so supported authored roles retain stable NodeID output while
omitted metadata uses the node-kind default and invalid historical values are
safely omitted. Evidence is in
`docs/evidence/SF-AUTHORING-050-STATIC-SEMANTIC-RESOLUTION.md`; local test
execution is paused by owner instruction.

SF-AUTHORING-051 has begun static semantic-outline parity. Immutable static
nodes retain canonical parent provenance, and the multi-page plan projects a
validated page/node/parent/semantic outline without altering HTML nesting,
canonical state, browser behavior, or file writes. Evidence is in
`docs/evidence/SF-AUTHORING-051-STATIC-SEMANTIC-OUTLINE.md`; local test
execution is paused by owner instruction.

SF-AUTHORING-052 has begun static plan-integrity parity. Every immutable
static build plan now carries a deterministic SHA-256 digest of its
path-sorted, length-delimited in-memory files, without creating an integrity
file, changing canonical state, or invoking a writer. Evidence is in
`docs/evidence/SF-AUTHORING-052-STATIC-PLAN-INTEGRITY.md`; local test
execution is paused by owner instruction.

SF-AUTHORING-053 has begun static authored-box parity. Valid typed static
geometry now includes a fixed `border-box` declaration, retaining canonical
width/height as the outer output box without adding an authorable CSS or
browser-layout path. Evidence is in
`docs/evidence/SF-AUTHORING-053-STATIC-BOX-MODEL.md`; local test execution is
paused by owner instruction.

SF-AUTHORING-056 is Development Prompt 3 of the restored ten-prompt cadence.
It retains the canonical outer-shadow value and adds an explicit reversible
enabled flag for Frame/Section. An omitted flag resolves to enabled for
existing authored/legacy shadows; explicit disabled retains all typed values
for exact undo/redo, persistence, and recovery. The same resolution reaches
the native canvas, Local Preview, and closed static output vocabulary.
Multiple/inner/inset shadows, filters, arbitrary CSS, browser runtime, and
release acceptance remain deferred.

SF-AUTHORING-055 is Development Prompt 2 of the restored ten-prompt cadence.
It extends the existing validated `style.box.v1` representation for Frame and
Section only: uniform content padding and explicit content clipping. The
identity-gated atomic box-style registry, native Design Inspector controls,
resolved structural/canvas geometry, and closed static output projection share
the same typed values. Invalid persisted content-box values are unavailable
rather than silently treated as defaults. Focused model, static-output, and
native Inspector selectors passed 3/3 on 2026-09-27; see
`docs/evidence/SF-AUTHORING-055-BOX-STYLE-FOUNDATION.md`. Per-side/logical
controls, margin, per-corner radius, corner smoothing, layered shadows,
browser output, and release acceptance remain deferred.
It reuses the verified native canonical fill-layer, Inspector, transaction,
renderer, persistence, recovery, and accessibility path while adding a closed
static Frame/Section projection for solid and linear-gradient layers plus
single application of canonical opacity. Evidence is in
`docs/evidence/SF-AUTHORING-054-NATIVE-FILL-AUTHORING.md`; the related
normative modules remain Partial outside this bounded slice.

Focused compiler, command, and native-raster selectors passed 3/3 on
2026-09-27. The existing Inspector UI selector was attempted once but XCTest
timed out while enabling automation before the test body ran, so this records
no new UI result and leaves the assertion unchanged.

SF-AUTHORING-019 final Save follow-up is verified: native durable Save remains
available during recovery autosave through the existing cancel/drain boundary.
Focused lifecycle and typography persistence checks passed (2/2). Actions
`33991018406` passed 392 unit/integration plus 49 UI tests (441/441), with
repository checks green, for final production correction `f951df7`.

Current SF-AUTHORING-019 repair evidence supersedes the earlier AX-only
explanation in the historical checkpoint row: immutable-snapshot autosave
was disabling the shared Inspector validation context. Editing now remains
available with revision guards. Actions `33980431383` passed the new autosave
regression plus geometry and structural UI journeys (3/3). Final local
verification passed 392 unit/integration plus 49 UI tests (441/441), with
repository checks green. Actions `33982941555` confirmed the same 441/441
hosted gate for production commit `f6c58ef`; see
`docs/evidence/SF-AUTHORING-019-INSPECTOR-REPAIR.md`.

The subsequent documentation-only run `33984707264` retained 49/49 UI passes
but exposed an unordered-task assumption in a save unit test. Its deterministic
checkpoint-barrier correction and adjacent save-race test passed 2/2; no
application code changed. See the same evidence note for exact assertions.

| Requirement or work item | Status | Implementation | Automated evidence | Manual evidence | Notes |
|---|---|---|---|---|---|
| SF-AUTHORING-019 / bounded SF-0801-001–008; SF-0802-001–008 | **Verified bounded local-raster slice and hosted Inspector/autosave correction; both modules remain Partial overall** | Schema-v5 owns stable asset descriptors and Image references; original bytes remain in the existing resource sidecar. Shared Inspector edits stay available during revision-guarded immutable snapshot saves. Native Save handles already-Saved state; narrow displays retain the 1100-point minimum; live native controls retain focus and readable compact Alignment labels. | Seven distinct affected selectors passed; three consecutive original-failure groups passed 9/9. Final local and hosted verification each passed 392 unit/integration plus 49 UI tests (441/441), zero failures. Actions 33982941555 passed for production commit f6c58ef; repository checks passed. See docs/evidence/SF-AUTHORING-019-INSPECTOR-REPAIR.md. | Retained original-resolution typography/image/structural reopen states and Alignment screenshots were reviewed for Saved status, preserved content, readable controls, upright rendering, and aligned selection. | Folders/tags/favorites, bulk organization, drag-to-artboard, remote providers, SVG/video/audio/fonts, advanced editing, masks/renditions, responsive source sets, metadata-policy UI, non-Image fills, preview/export parity, broad accessibility matrices, and release acceptance remain deferred. |
| SF-AUTHORING-018 / bounded SF-0601-001–008; SF-0602-001–008; SF-0603-001–008; supporting SF-0502/SF-0503 | **Verified bounded responsive layout/visibility slice; normative responsive modules remain Partial overall** | The existing stable Desktop/Tablet/Mobile cascade now owns versioned Section/Stack/Grid container overrides and Frame/Text/Section/Stack/Grid visibility overrides. Identity-gated registries compile atomic set/reset transactions. One resolved scene excludes hidden subtrees from authored pixels, layout participation, hit testing, inline editing, canvas accessibility, and selection chrome while preserving stable Layers identity and a visible recovery route. | Seven focused model/renderer/selection/package selectors and the fresh-process responsive UI journey passed. Hosted follow-up proves nested insertion remains available during background autosave and bounds numeric Inspector fields so intrinsic Reset controls remain visible. Final hosted `./sf verify` passed 379 unit/integration plus 48 UI tests (427 total), zero failures, with every repository gate green on 2026-08-31. | Seven original-resolution maximized-window states were reviewed for Desktop base, Tablet/Mobile overrides, hidden Layers inspection, Undo/Redo restoration, Stack/Grid layout, readable controls, clear artboard/grid composition, upright content, and absence of ghost/debug objects. | Custom breakpoints, responsive styles/typography/content/assets/components, comparison panes, orientation/safe areas, container queries, fluid typography, alternate source sets, preview/export parity, cross-hardware/OS accessibility matrices, and release acceptance remain deferred. |
| SF-AUTHORING-017 / bounded SF-0502-001–008; SF-0503-001–008; structural-spacing portion of SF-0506-001–008 | **Verified bounded structural-layout slice; normative modules remain Partial overall** | Existing schema-v4 structural properties remain authoritative. One typed identity-gated registry authors Section padding; Stack direction, gap, padding, and cross-axis alignment; and Grid columns, gap, and padding. One shared resolver projects stable child frames to renderer, selection, hit testing, accessibility, history, packages, and recovery, proportionally fitting oversized insertion defaults into bounded content boxes without changing canonical child geometry. | Focused model/renderer/package selectors passed 5/5; actual-app journeys passed 2/2; `./sf test half` passed 371/371. Final `./sf verify` passed 372 unit/integration plus 47 UI tests (419 total), zero failures, with every repository gate green on 2026-08-28. | Original-resolution maximized and practical-minimum Inspector states were reviewed for readable controls, page/grid clarity, bounded child surfaces, aligned selection, upright labels, and absence of ghost/debug content. | Responsive container-layout overrides, per-side/logical padding, separate row/column gaps, wrapping/distribution, advanced grid tracks/flow, preview/export parity, cross-hardware scale, and release acceptance remain deferred. |
| SF-AUTHORING-016 / bounded SF-0601-001–008; SF-0602-001–008 | **Verified bounded responsive geometry slice; both modules remain Partial overall** | Stable fixed Desktop/Tablet/Mobile IDs resolve deterministic non-overlapping widths. Desktop owns base `layout.*`; versioned per-node properties author isolated Tablet/Mobile X/Y/Width/Height overrides. The identity-gated Layout registry provides atomic set/reset with exact inverses and one resolver feeds renderer, selection, hit testing, accessibility, inline geometry, history, packages, and recovery. | Focused model/renderer/package plus actual-app coverage passed 5/5. Final `./sf verify` passed 367 unit/integration plus 45 UI tests (412 total), zero failures, on 2026-08-28; all repository gates passed. | Five original-resolution maximized-window states were reviewed for inherited/authored provenance, visible Tablet/Mobile geometry, reset, undo/redo, readable controls, artboard/grid clarity, aligned selection, upright content, and absence of ghost/debug artifacts; see `docs/evidence/SF-AUTHORING-016-RESPONSIVE-GEOMETRY.md`. | SF-0601/SF-0602 remain Partial: custom breakpoint management, responsive style/typography/content/visibility, comparison panes, orientation/safe areas, container queries, fluid typography, component responsiveness, preview/export parity, performance budgets, and release acceptance remain deferred. |
| SF-AUTHORING-015 / bounded SF-0507-001–008 | **Verified bounded typography slice; SF-0507 remains Partial overall** | Strict `style.typography.v1` properties and one identity-gated registry author plain-Text family, bounded weight, size, explicit line height, tracking, and leading/center/trailing alignment. Immutable renderer objects and the live native editor share resolved font/fallback and layout metrics. | Focused registry/history, render/layout, package/recovery, and actual-app Save/reopen coverage passed 4/4. Final `./sf verify` passed 363 unit/integration plus 44 UI tests (407 total), zero failures, on 2026-08-28; all repository gates passed. | Six original-resolution maximized-window states were reviewed for control readability, upright glyphs, selection/editor parity, missing-font status, page/grid clarity, and absence of ghost/debug content; see `docs/evidence/SF-AUTHORING-015-TYPOGRAPHY.md`. | SF-0507 remains Partial: font import/licensing, variable axes, rich-text spans, advanced paragraph controls, automatic sizing, responsive overrides, tokens, preview/export parity, performance, and release acceptance remain deferred. |
| SF-AUTHORING-014 / bounded SF-0506-001–008 | **Verified bounded; SF-0506 remains Partial overall** | Typed `style.box.v1` properties provide an optional uniform border, uniform corner radius, and one drop shadow for Frame, Section, Stack, and Grid. Native Design controls route scene-local drafts through one identity-gated atomic registry. Immutable renderer snapshots compose exterior shadow, radius-clipped fills, and border without changing interaction geometry. | Focused registry/history, package/recovery, production raster/tile, and two running-app journeys passed 7/7. Final local `./sf verify` passed 360 unit/integration plus 43 UI tests (403 total), zero failures, with every repository gate green on 2026-08-26. After two hosted runs isolated the compact-window placement boundary, Actions `32934689112` passed the same complete 403-test gate at `65571dc`. | Original-resolution maximized-window attachments for unstyled selection, border/radius, shadow, undo/redo, and practical-minimum Inspector were reviewed for readable controls, aligned geometry, contrast, and absence of ghost/debug content; see `docs/evidence/SF-AUTHORING-014-BOX-APPEARANCE.md`. | SF-0506 remains Partial: margin/padding, logical or independent borders, per-corner radii, multiple/inner shadows, clipping controls, preview/export parity, cross-hardware performance, and release acceptance remain deferred. |
| SF-AUDIT-001 / bounded SF-0201-002, 003, 006, 008; SF-0301-004–006; SF-0303-001, 005, 008; SF-0405-007; SF-0407-006–008; SF-0503-007; SF-0508-001–008; SF-1502-001; SF-1504-004; SF-1702-008; SF-1802-008; SF-1804-008; SF-1902-008; SF-2002-008 | **Verified bounded audit correction** | Strict fill-v1/model/package decoding and explicit numeric drafts; descriptor-bound resource I/O with exact role/key/ACL policy; coordinated cancellation relay; linear Grid row preparation; off-main production scene/renderer/selection/viewport projection; bounded domain-separated diagnostics; portable checksum output; marked-document-window material policy; intrinsic viewport controls and scrollable minimum-width Fill Inspector. Synchronous selection repair now shares scene preparation's page-level projection for implicit structural roots, preserving valid selection through undo/redo. | Named fill decode/migration/package selectors and numeric-draft coverage passed; the resource/cancellation/Grid/diagnostic group passed 8/8; the 10,000-object active-work heartbeat, portable-checksum regression, and 3/3 selection/geometry follow-up passed. Final `./sf verify` passed 356 unit/integration plus 41 UI tests (397 total), zero failures, on 2026-08-25; all repository gates passed. Exact selectors are in `docs/evidence/SF-AUDIT-001-CORRECTIONS.md`. | The minimum 1100×700 and normal-maximized running-app journeys passed 2/2. Original-resolution attachments were reviewed for visible viewport controls, scrollable fill rows, readable navigation/Inspector tabs, centered grid/artboard composition, upright content, aligned selection, and absence of ghost/debug artifacts. | Image fills, blend/filter effects, borders, shadows, responsive overrides, preview/export parity, OS-level VoiceOver/settings acceptance, cross-hardware budgets, signing, notarization, publishing, and release acceptance remain deferred. No unsupported feature scope was added. |
| SF-AUTHORING-013 / bounded SF-0508-001–008 | **Verified bounded; SF-0508 remains Partial overall** | Versioned `style.fill.layers.v1` owns stable ordered solid/linear-gradient layers and stops after first v1 style edit. The central Design registry compiles atomic property batches; renderer preparation snapshots layers immutably and native tile paint composites enabled layers clipped to authored geometry with object opacity applied once to the completed stack. Design exposes accessible layer, native colour, and stop-order controls. Exact shared stacks remain editable across a multiple selection; differing stacks show mixed without borrowing primary-object rows, and incompatible objects remain unchanged. | Production-raster coverage and adjacent regressions passed 3/3. A retained schema-v4 golden proves legacy retirement, exact identity/order/value preservation, deterministic save/reopen, and owned recovery. The corrected multi-selection selector passed. Final `./sf verify` passed 331 unit/integration plus 39 UI tests (370 total), zero failures, on 2026-08-25; repository/security/traceability/architecture/migration/evidence checks passed. See `docs/evidence/SF-AUTHORING-013-FILL-LAYERS-CHECKPOINT.md`. | The corrected Inspector journey passed 1/1. Its original-resolution attachment was reviewed and shows readable native controls, two distinct solid rows, centered selected geometry, visible grid/artboard boundaries, and normal maximized-window presentation. | Image fills, blend/filter effects, borders, shadows, tokens, broad colour-profile behavior, responsive overrides, preview/export parity, OS-level VoiceOver/settings acceptance, cross-hardware budgets, and release acceptance remain deferred. |
| SF-AUTHORING-012 / bounded SF-0508-001–008 | **Verified bounded; SF-0508 remains Partial overall** | Design Inspector resolves legacy `style.fill = surface` as a deterministic v1 default, stores authored solid fill as finite normalized RGBA numeric properties plus normalized opacity, and routes native NSColorWell/Colors-panel, hexadecimal, field, and NSStepper commits through central identity-gated existing-property transactions. Immutable viewport snapshots preserve one artboard intersection across authored pixels, selection/transform chrome, hit testing, accessibility, and Inspector geometry. Native menu, keyboard, and toolbar commands resolve through one live window-owned shell binding; host-state replacement atomically retires the old binding before the replacement is eligible. | Focused Save, geometry/Escape, and insertion/adoption journeys passed individually and together (3/3). Complete UI passed 38/38; final `./sf verify` passed 323 unit/integration + 38 UI tests (361 total), zero failures, on 2026-08-24; repository/security/traceability/architecture/migration/evidence checks passed. | Original-resolution Inspector, native Colors, stepper, save/reopen, and Grid/preset screenshots were reviewed at original resolution; see `docs/evidence/SF-AUTHORING-012-DESIGN-INSPECTOR.md`. | Layered fills, gradients, images, borders, shadows, typography, tokens, broad color-management, responsive overrides, preview/export parity, OS-level VoiceOver/settings acceptance, performance budgets, and release acceptance remain deferred. |
| SF-AUTHORING-011 / bounded SF-0403-001–008; partial foundation toward SF-0505-002, 004–006, 008 | Verified (fixed Layout Inspector geometry); SF-0403/SF-0505 remain Partial overall | Native X/Y/Width/Height fields keep locale-formatted incomplete input in scene-local draft state and invoke `GeometryInspectorCommandRegistry` only at Return or focus-loss. The registry scopes document/page/revision/scene/renderer/selection identity, validates finite bounded values plus width/height minimums, locks/hidden/unavailable state, and Frame/Text/Section/Stack/Grid applicability, then prepares one canonical existing-property batch and exact inverse. Mixed and inapplicable subsets are explicit. Inspector diagnostics use a dedicated redacted operation type. | `TransformModelTests` adds atomic multi-target, stale/invalid/cancel-neutral, supported-kind/subset, persistence/undo/redo, locale parsing, and diagnostic-redaction coverage (16 focused tests passed). The actual-app geometry journey covers pointer, Return, focus-loss, Escape, undo/redo, accessibility field labels/values, and retained screenshot attachment. `./sf test half` passed 306/306; final `./sf verify` passed 306 unit/integration + 33 UI, zero failures, with repository/security/traceability/architecture/migration/evidence/fixture checks. | Retained XCTest attachment `SF-AUTHORING-011 fixed geometry fields` was reviewed for readable native fields, selected-object geometry, normal maximized-window composition, and contrast; see `docs/evidence/SF-AUTHORING-011-LAYOUT-INSPECTOR.md`. | No responsive overrides, sizing modes, min/max constraint UI, aspect ratio, automatic sizing, rotation/skew, rich text, broad property editing, OS-level VoiceOver/settings, cross-hardware budgets, export, publishing, or release acceptance. |
| SF-CANVAS-VISUAL-001 / bounded SF-0401-001, 003, 005; SF-0405-006; SF-0406-001, 002, 006, 008; SF-1902-008 | Verified | Fresh/adopted workspace centering is noncanonical and waits for usable AppKit viewport geometry; it retains 100% zoom and preserves authored coordinates. The blank-state card is centered and non-hit-testable. `CanvasTextLayout` is shared by committed tile text and `NSTextView`, retaining one top-left/Y-down object rect and tile-only Y conversion. | Text-layout matrix covers 25/100/800% zoom, 1×/2× scale, positive/negative origins, glyph containment/vertical centering, and tile conversion. Viewport-center plus actual native-canvas and inline text journeys passed; local and hosted `./sf verify` passed 303 unit/integration + 33 UI tests. | Owner-provided screenshots were inspected and showed the former top-pinned empty state and text/selection mismatch; retained XCTest window screenshots cover native text draft/commit/cancel after the shared contract. | Hosted Actions `31675543875` passed at `f449813`. Production typography, OS-level settings, cross-hardware visual inspection, export, and release acceptance remain Partial. |
| SF-CI-007 / bounded SF-0201-006, 008; SF-0203-006; SF-0406-006; SF-1902-008 | Verified | Explicit constrained Debug/UI-test placement preserves the 1100-point product width, fits titled height within both vertical safe edges, and independently aligns left/right and top/bottom; its launch and workspace surfaces share the same constrained minimum. The bottom text pointer journey requests right/bottom. Generic UI tests, production, and Release retain their existing presentation policies. `sf` owns a deterministic result-root policy (project override, then Actions runner temporary root, then local TMPDIR), and CI uploads both matching `.xcresult` and log. | Hosted run `31671468329` isolated a Commit control below the lower inset. Run `31673619911` then proved the welcome surface retained a 700-point SwiftUI minimum and prevented the requested fitted frame after workspace adoption. The focused bottom journey and final local/hosted `./sf verify` passed: 303 unit/integration + 33 UI tests on 2026-08-13. | Hosted attachments recorded the 1100-point right/bottom window and the real Commit button below the safe inset; local policy and actual-pointer diagnostics prove the launch/window surfaces permit the requested fitted height, preserve width, and expose both safe edges. Deterministic result-root evidence confirms matching `.xcresult` and log ownership. | Hosted Actions `31675543875` passed at `f449813`. This changes only explicit Debug/UI-test placement and failure-artifact retention, not production sizing or command behavior. |
| SF-AUTHORING-010 / bounded SF-0405-001–008; SF-0501-001–008; SF-0502-001–008; SF-0503-001–008 | Verified (structural Elements foundation); all listed normative modules remain Partial overall | Schema-v4 canonical `section`, `stack`, and `grid` nodes have stable IDs, explicit `.defaulted` v1 properties, strict validation, ordered ownership, schema-v3 compatibility decoding, and one existing insertion/transaction/history/persistence path. The shared resolver supplies Stack/Grid geometry to renderer, selection overlays, hit testing, Layers, and Inspector; Elements/Insert expose real accessible commands. | Focused schema/default/migration tests 3/3; actual-app structural catalog/Insert-menu nested journey 1/1; focused inline-text regression 1/1; `./sf test half` 301/301; final `./sf verify` on 2026-08-12 passed 301 unit/integration + 33 UI tests, zero failures, plus repository/security/traceability/architecture/migration/evidence/fixture checks. | Retained XCTest screenshots cover blank canvas, Section/Stack/Grid, nested structural insertion, and undo/redo. `docs/evidence/structural-elements-foundation/` retains raw 100/10,000 samples, environment, memory, methodology, and limitations. | No property editor, automatic sizing, broad CSS parity, responsive overrides, other Element behavior, production typography, OS-level VoiceOver/settings, cross-hardware budgets, export, publishing, or release acceptance. Large full layout/render samples exceed one 60 Hz frame. |
| SF-AUTHORING-009 / bounded SF-0408-001–008 | Verified (bounded local drag foundation); SF-0408 remains Partial overall | Canonical `document.node.move` reuses the sole ordered parent/child model and has one atomic inverse. A Foundation-only registry/session scopes source/destination/insertion/document/page/revision/scene/renderer identity; validates same-page source, frame-only containers, availability, locked/hidden state, insertion index, cycle/depth, lifecycle, cancellation, stale work, and revision exhaustion. The source-level Layers pointer capability implements bounded same-page “before row” placement, including compatible cross-parent placement. Contextual controls, named accessibility actions, and automation route supported reorder/nesting through the registry. An explicitly declared internal UTI prevents generic text/Finder payloads from becoming a move; indicators, payloads, hover, and session state are noncanonical. | Focused behavioral tests cover same-parent adjustment, pointer cross-parent capability, invalid-hover repair, malformed parent-cycle rejection, cross-parent nesting, cycle/depth/stale/locked/unavailable/cancel neutral rejection, exact inverse/history/serialization/session exclusion, all six registry provenances/payload-free diagnostic redaction, unavailable accessibility feedback, and measured 100/10,000-node preparation. `scripts/check-drag-drop-foundation-evidence.py` validates raw local evidence and `scripts/check-architecture-boundaries.py` headlessly type-checks the registry with no UI imports. The checkpoint's complete UI target passed 29/29 and `./sf verify` passed 248 unit + 29 UI tests on 2026-07-31; the final audit gate is recorded separately. | Reviewed retained native Layers contextual reorder/undo/redo screenshot: stable Layer identities and selection, authored canvas, empty inspector, status state, and chrome were readable with no clipping. Retained UI evidence does not claim an XCTest-driven native drag gesture, native pointer nesting, or terminal cleanup for a drag outside every row. | Production keyboard/application-menu drag commands, end-to-end native pointer terminal cleanup, native pointer nesting, external/Finder drags, assets, cross-window/project transfer, components, responsive editing, export, broad autoscroll, OS-level VoiceOver/settings, incremental indexing, cross-hardware budgets, and release acceptance remain excluded or unproven. |
| SF-CI-006 / bounded SF-0201-006, 008; SF-0203-006, 008; SF-0405-006, 008; SF-0406-006; SF-1902-008 | Verified | Independent horizontal/vertical Debug UI-test placement; window-local AppKit frame coordinator with coalesced exact-window observers and deterministic teardown; requested frame derived from 1100×700 content plus bound-window chrome rather than constrained screen geometry; every explicit Debug/UI-test placement fits vertically before applying its safe edge; runtime tests derive their minimum expected automation frame from the native visible screen; unchanged Release/non-test behavior; dedicated real pointer journeys and sanitized diagnostics | Native-screen minimum and large-fixture journeys 6/6 across three fresh processes; complete UI target 28/28; authoritative local `./sf verify` 242 unit + 28 UI with every repository gate green; hosted Actions `30599626407` passed the complete macOS 26.4/Xcode 26.5 Verify job at `94a372b`. | `30581883646` isolated unfitted top placement. `30584649437` passed every Layers/material regression and isolated the two obsolete literal 700-point automation-frame assertions. `30599626407` passed the corrected complete gate and skipped failure diagnostics. | Production 1100×700 and Release composition are unchanged and remain directly unit-tested. The completed SF-AUTHORING-009 slice leaves no next feature item ready. |
| SF-AUTHORING-008 / bounded SF-0406-001–008 | Verified (inline plain-text editing foundation); SF-0406 remains Partial overall | Foundation-only typed text-edit registry; exact document/page/revision/renderer/session/node identities; existing versioned `content.text` property as the sole canonical source; scene-owned inactive/drafting/previewing/composing/committing/cancelled/failed state; native `NSTextView` caret, selection, multiline, clipboard, and marked-text semantics; shared pointer/keyboard/menu/contextual/accessibility/automation activation; one transaction/inverse; selection/Layers/layout/renderer/hit-test/dirty-region/package/history/autosave/recovery adoption; redacted diagnostics | Thirteen focused unit/integration tests cover session/range/composition/identity gates, limits, typed rejection, cancellation, all provenances, exact history/package round trips, node removal, shortcut routing, native clipboard behavior, capacity, and redaction; one actual-app editing/commit/cancel/undo/redo/clipboard/accessibility journey; headless import and editor-state nonserialization checks; retained two-measurement evidence validator; `./sf build`, full `./sf test`, and authoritative `./sf verify` passed with 241 unit + 27 UI tests and zero failures | Inspected retained native-window screenshots for the active draft editor and status actions, committed authored text with selection overlay, and the cancelled state; the cancellation screenshot was captured before the authored layer visibly repainted, while exact restoration is proven by reopening the editor in the same UI journey | Draft, caret/range, marked text, clipboard state, and editor overlays are noncanonical. Rich-text spans/range styling, font management, production shaping/typography, advanced paragraph layout, vertical/path text, responsive overrides, collaboration, export generation, OS-level IME/VoiceOver/settings, localization, incremental performance, cross-hardware budgets, and release acceptance remain unproven. Debug-test preparation P95: 0.819/2.419 ms at 100/10,000 objects; 108,314,624-byte resident high water. |
| SF-AUTHORING-007 / bounded SF-0404-001–008 | Verified (snapping/guide foundation); SF-0404 remains Partial overall | Foundation-only deterministic snap resolver over the existing transform draft; 6/9-point entry/exit hysteresis; authored-guide → edge → center priority; independent axes and stable tie-breaking; zoom-aware suppression/eligibility; canonical schema-v3 page-owned `GuideID` state; typed atomic add/move/remove commands; native rulers, smart guides, measurements, accessibility alternatives, and bounded editor-overlay invalidation | Six focused unit/integration tests cover resolution, priority/ties/hysteresis, zoom, suppression, cancellation/stale neutrality, eligibility, all command provenances, exact inverses/history/package round trips, strict schema-v3 decode/schema-v2 migration, preview/commit parity, bounded scale, and redaction; one actual-app ruler/guide/suppression/accessibility journey; headless import and editor-state non-serialization checks; `./sf build`, full `./sf test`, and authoritative `./sf verify` passed with 228 unit + 26 UI tests and zero failures | Inspected retained dark-appearance window screenshots for native horizontal/vertical rulers, a selected authored guide with aligned inspector/status state, and explicit suppression; no clipping or unrelated desktop/private content was present | Snap candidates, winners, measurements, ruler interaction, and previews are noncanonical. Only authored guides persist. Baseline/glyph snapping, distribution, rotation/skew, breakpoints, export, final spatial indexing/frame pacing, OS-level VoiceOver/settings, localization, cross-hardware budgets, and release acceptance remain unproven. Resolver P95: 0.972/40.341 ms at 100/10,000 objects; 109,428,736-byte resident high water; the large full-scan result is not a 60 Hz pass. |
| SF-AUTHORING-006 / bounded SF-0403-001–008 | Verified (move/resize transform foundation); SF-0403 remains Partial overall | Foundation-only typed transform registry; exact session/document/page/revision/scene/generation identities; canonical `layout.x/y/width/height` mutation only; scene-owned noncanonical draft/preview/commit state; exact move/eight-handle resize and axis constraints; compatible ordered multiple move with explicit multiple-resize/incompatible rejection; native accessible handles; unified pointer/keyboard/menu/contextual/numeric/accessibility/automation adapters; one transaction/inverse; selection/Layers/layout/renderer/hit-test/dirty-region/package/history integration; redacted diagnostics | Thirteen focused unit/integration tests; one actual-app pointer resize/move, keyboard/numeric, cancellation/Escape, undo/redo, focus/accessibility journey; headless import/typecheck and non-`Codable` enforcement; deterministic package/history/schema-v1 regressions; retained two-measurement evidence validator; `./sf build` and full `./sf test` passed, with the authoritative `./sf verify` total recorded in project status | Inspected retained pointer-resize, numeric move/resize, pointer-move, and cancelled-scope screenshots for visible native handles, aligned geometry, synchronized shell state, focus, and panel layout | This slice originally used schema v2; current packages write schema v3, whose schema-v2 adapter adds only an empty guide collection. Rotation/skew, rich-text transforms, responsive breakpoint editing, broad inspector property editing, export generation, large simultaneous selection, OS-level VoiceOver/settings, incremental performance, and OD-001 budgets remain later. P95 prepare: 0.629/28.493 ms at 100/10,000 objects; 110,804,992-byte resident high water; the large result is not a 60 Hz pass. |
| SF-CI-005 / bounded SF-0201-006, 008; SF-0203-006, 008; SF-0602-006; SF-1902-006, 008 | Verified | Scene-owned/window-bound AppKit local Tab router; unchanged central `ShellFocusTraversal`; genuine first-responder transfer into/out of the native preset; wrong/inactive/stale window, sheet, menu, text-editing, missing-focus, detached, and non-boundary pass-through; deterministic monitor teardown; Debug/UI-test-only redacted responder diagnostics | 12/12 focused focus/control unit tests; unchanged traversal 10/10 with per-repetition app relaunch; viewport pointer/keyboard/accessibility journey passed; complete UI target 24/24; final local `./sf verify` ran 209 unit + 24 UI tests with zero failures; hosted Actions `30215756810` passed the complete Xcode 26.5 gate at `a1328ea` on 2026-07-26 | Actions `30213209340` showed the original wrap to Pages. Actions `30214993143` proved both corrected mixed boundaries and exposed only a later offscreen Inspector pointer dependency; the final journey keyboard-traverses and asserts Layout, Style, Advanced, and Accessibility | No sleep, retry, synthetic repeated Tab, layout change, assertion weakening, or Release automation behavior was added. |
| SF-CI-004 / bounded SF-0201-006, 008; SF-0203-006, 008; SF-0602-006; SF-1902-006, 008 | Verified | Native `NSPopUpButton` viewport preset; canonical preset binding remains in `WorkspaceShellState`; typed scene/window/request focus gate; synchronous real first-responder adoption; focus-loss non-reclamation; bidirectional `ShellFocus`; native pointer and Up/Down keyboard selection; unchanged Tab/Shift-Tab traversal and accessibility contract | 3/3 focused unit tests; final implementation 10/10 consecutive complete forward/reverse focus journeys; focused viewport pointer/keyboard/accessibility journey passed; complete UI target 24/24; final `./sf verify` ran 206 unit + 24 UI tests with zero failures on 2026-07-26 | Reviewed supplied hosted Xcode 26.5 evidence: Not Found was the last confirmed focused control and the SwiftUI menu existed without adopting the AppKit first responder; reviewed the native popup at the unchanged workspace dimensions | No Debug-only behavior, synthetic Tab, sleep, layout change, or test weakening was added. A fresh hosted execution of the committed correction remains the CI-only confirmation. |
| SF-CI-003 / bounded SF-0201-006, 008; SF-0203-006, 008; SF-0405-006, 008; SF-0602-006; SF-1902-006, 008 | Verified | Production keyboard Undo/Redo in generic insertion journeys; dedicated right-aligned toolbar-history pointer journey; native SwiftUI viewport-preset menu in the scene-owned focus chain; explicit native-canvas Tab handoff; actual AX-focus predicates; expected/current identifier, redacted hierarchy, and screenshot failure attachments | Both formerly failing UI journeys passed 10/10 across five consecutive iterations; complete UI target passed 24/24; final `./sf verify` ran 203 unit + 24 UI tests with zero failures on 2026-07-26 | Reviewed supplied hosted Xcode 26.5 diagnostics showing the offscreen Redo frame and Not Found retaining focus; reviewed local full forward/reverse focus and right-edge control geometry | Production 1100×700 minimum and toolbar layout are unchanged. Release automation isolation remains enforced. A fresh hosted Xcode 26.5 run is the remaining CI-only confirmation. |
| SF-CI-002 / bounded SF-0201-006, 008; SF-0203-006, 008; SF-1505-006, 008; SF-1602-006, 008; SF-1605-006, 008; SF-1902-006, 008 | Verified | Accessible `workspace.shell` readiness boundary; post-welcome app reactivation and bounded window/shell predicates; failure screenshot plus path-redacted hierarchy; Debug/UI-test-only left/right alignment that preserves 1100×700; Release argument isolation; Preview-specific keyboard/accessibility/presentation and pointer coverage; upload-artifact v5 | Supplied Actions run showed 202/202 unit tests passing and fourteen UI failures at one offscreen Preview gate; 13 focused composition/material tests passed; sixteen affected/focused UI journeys passed 48/48 across three consecutive runs without sleeps; final `./sf verify` ran 203 unit + 23 UI tests with zero failures on 2026-07-26 | Reviewed the supplied verify log and `.xcresult`, including the shared failure lines and 1100-point window on an approximately 1024-point test display | Production minimum and toolbar layout are unchanged. Generic tests no longer require Preview pointer visibility; Release ignores geometry arguments. A fresh hosted Actions execution of the committed correction remains CI-only confirmation. |
| SF-TOOLING-001 / bounded SF-1902-007, SF-1902-008 | Verified (local workflow) | `./sf test quick\|changed\|half\|full`; conservative subsystem selector; unknown/cross-cutting full fallback; full-only verify/CI gate; documented level semantics | Selector self-tests plus successful quick, half, and full verification runs on 2026-07-26; authoritative `./sf verify` ran 202 unit + 21 UI tests with zero failures | Reviewed command help, invalid-level behavior, changed-scope escalation, and the final diff | Changed selection is file/subsystem based, not Swift-AST function analysis. Narrow levels are local feedback only and never completion evidence. |
| SF-CI-001 / bounded SF-0201-006, 008; SF-0203-006, 008; SF-1505-006, 008; SF-1602-006, 008; SF-1605-006, 008; SF-1902-006, 008 | Verified | Stable state-specific launch acknowledgements; accessible static Reduce Motion progress; predicate-bound focus/hittability; deterministic UI-app teardown; visible-screen-clamped Debug-only test window; Release injection isolation; checkout v5 and failure-only log/xcresult retention | Exact five GitHub-runner failures passed locally before correction, then 15/15 across three consecutive focused runs without sleeps; `./sf build`, `./sf test`, and `./sf verify` (202 unit + 21 UI, 0 failures) on 2026-07-26 | Reviewed the supplied Actions log and exact failing assertions/frames; retained XCTest results from three focused repetitions | This fixes runner-sensitive synchronization and observability without weakening behavior. OS-level VoiceOver speech and release signing remain outside this correction. |
| SF-AUTHORING-005 / bounded SF-0405-001–008 | Verified (frame/plain-text insertion foundation); SF-0405 remains Partial overall | Foundation-only typed insertion registry; stable-ID frame/text canonical nodes originally introduced in schema v2; explicit ownership/order/kind/default provenance; exact identity/revision/generation validation; one transaction and inverse; scene-owned noncanonical insertion session; pointer/keyboard/menu/contextual/accessibility/automation adapters; post-commit selection; Layers/layout/renderer/hit-test/package/history integration; redacted diagnostics; iterative set-backed graph validation | `./sf build`, `./sf test`, and `./sf verify` (202 unit + 21 UI, 0 failures) on 2026-07-21; 11 focused unit/integration tests; one actual-app insertion/cancellation/undo/redo UI journey; headless import/typecheck and non-`Codable` enforcement; retained six-measurement evidence validator | Inspected retained running-app inserted-frame, inserted-text, and cancelled-preview screenshots in the XCTest result; stable Layers identity and selection state remained visible | Defaults: frame 240×160; bounded plain text `Text` at 120×24; all `.defaulted`. Current schema v4 preserves them; schema-v3 remains readable, schema-v2 adds only empty guides, and schema-v1 migration remains supported. Drag creation, shaping/rich text, transforms/handles, snapping/guides, media/components, inspector editing, export generation, incremental indexes, OS-level VoiceOver/settings, and release budgets remain later. P95 command/layout/render: 0.756/0.897/1.289 ms at 100 and 44.961/68.002/93.654 ms at 10,000 objects; large layout/render results are not a 60 Hz pass. |
| SF-AUTHORING-004 / bounded SF-0402-001–008 | Verified (selection-model foundation); SF-0402 remains Partial overall | Foundation-only scene/window selection snapshot and typed registry; ordered stable `NodeID` identities, primary/anchor, page/container scope, provenance; reverse-paint pointer hit testing; deterministic lifecycle repair; noncanonical/undo-neutral state; editor-only overlay planner with old/new dirty regions; Layers/inspector/status/menu/contextual/keyboard/accessibility adapters; redacted diagnostics | `./sf build`, `./sf test`, and `./sf verify` (191 unit + 20 UI, 0 failures) on 2026-07-21; 8 focused unit tests; actual-app empty/single/multiple UI journey; headless import/typecheck and non-`Codable` enforcement; retained four-measurement evidence validator | Inspected cropped empty, single, and multiple screenshots on Mac16,13 / macOS 27.0 build 26A5378n in dark appearance: stable Layers rows, primary/secondary aligned outlines, inspector summaries, status counts, no overlap | Selection is intentionally excluded from canonical serialization, package/autosave/recovery/history, preview, and export boundaries. Marquee, component drill-in UI, insertion, transforms/handles, snapping/guides, inspector editing, shaping/decoding, export generation, incremental indexes, interactive Instruments, OS-level VoiceOver/settings acceptance, and OD-001 budgets remain later. Command P95: 0.073/3.803 ms; overlay P95: 0.014/0.958 ms at 100/10,000 objects. |
| SF-AUTHORING-003 / bounded SF-0407-001–008 | Verified (native renderer foundation); SF-0407 remains Partial overall | Foundation-only immutable scene/plan contract; exact six-dimension adoption identity; deterministic paint/clip/visibility/hit-test; bounded tile/cache/accessibility policy with deterministic focus repair; dirty regions and compositor-only viewport updates; AppKit/Core Animation authored/overlay trees; overlay-free preview adapter; cancellation/failure preservation; signposts and redacted diagnostics | `./sf build`, `./sf test`, `./sf verify` (183 unit + 19 UI, 0 failures) on 2026-07-21; 11 focused unit tests; actual-app UI journey; headless typecheck; retained schema-v1 evidence validator | Inspected and retained the default Retina/dark workspace with rendered blank-project roots, readable native chrome, focus ring, and canvas input; manifest truthfully distinguishes other automated appearance/scale regressions | Canonical render-pass commands/persistence/history, selection/editing, text/image/effects, export generation, offscreen accessibility navigation, interactive Instruments evidence, Metal, and OD-001 budgets remain later work. Full/dirty 10,000-object planning P95 was 75.980/113.634 ms and is not a frame-budget pass. |
| SF-AUTHORING-002 / bounded SF-0501-001–008 | Verified (layout-engine foundation); SF-0501 remains Partial overall | Foundation-only versioned layout snapshots keyed by `NodeID`; deterministic fixed/intrinsic/fill and stack solver; min/max provenance; bounded graph/value validation; immutable document/revision/generation/viewport-tagged results; actor worker; cancellation/stale gate; redacted diagnostics; isolated HTML/CSS oracle adapter | `./sf build`, `./sf test`, and `./sf verify` (172 unit + 18 UI, 0 failures) on 2026-07-21; 11 focused layout tests; headless import/typecheck enforcement; retained schema-v1 evidence validator | Reviewed retained Mac16,13/macOS 27.0 environment, methodology, raw timing/memory samples, exact WebKit geometry parity at 320/768/1,440 and 100/10,000 nodes, and stated limitations | Supported: fixed/intrinsic/fill, min/max, padding, gap, start/center/end/stretch, horizontal/vertical stacks, nesting, visible/clip overflow, responsive width. Typed unsupported: percentage/automatic, baseline, scroll overflow, missing axis, shaping/fallback and broader CSS. Canonical property commands/persistence, inspector/accessibility UI, renderer, production text shaping, incremental layout, preview/export UI, and release hardware budgets remain later work. The 10,000-node production P95 was 22.290 ms and is not a 60 Hz or release-budget pass. |
| SF-AUTHORING-001 / bounded SF-0401-001–008 | Verified (viewport foundation); SF-0401 remains Partial overall | Phantom-typed Foundation world/viewport/device geometry; deterministic precision/clamp/overflow rules; scene-owned viewport; AppKit input/focus/accessibility surface; typed commands; actor scene preparation with document/revision/scene/generation adoption gate | `./sf verify` (161 unit + 18 UI, 0 failures) on 2026-07-21; 11 focused coordinate/viewport tests; native UI command/focus/accessibility coverage; headless import/typecheck enforcement | Inspected default/minimum windows, 100%/125% zoom, +626.4/-1958 world-origin pan, light/dark, Retina, Reduce Motion, and active/inactive policy states on Mac16,13 / macOS 27.0 build 26A5378n | Viewport state is deliberately noncanonical and nonpersistent. Canonical authored world-point creation/removal, real layout/rendering, selection/fit-selection, overlays, export parity, release hardware budgets, and OS-level VoiceOver speech remain later work. |
| SF-AUTHORING-000 / M0-P1-07 / SF-1901-001–008; bounded SF-0401, SF-0407, SF-0501, SF-1903 evidence | Verified (architecture runway only) | Isolated Foundation coordinate/layout core and HTML/CSS adapter; native SwiftUI/AppKit/Core Animation/Metal/WebKit harness; production resource-store fixture; accepted ADR-0013 and ADR-0014 | `./sf verify` (150 unit + 17 UI, 0 failures) on 2026-07-21; five focused runway unit tests; 25 retained raw measurement series plus correctness, environment, memory, resource, and limitation records; repository checks validate evidence shape and prototype isolation | Reviewed named-host methodology, raw samples, alternatives, stalls, sequential-memory limitation, browser parity, unsupported cases, and recommendation boundaries | Fixes M0-P1-07 and resolves OD-004/OD-011. This does not mark the production canvas, layout engine, preview, export, or release budgets complete; those remain Partial and are queued as SF-AUTHORING-001–003. |
| SF-CORRECTION-008 / M0-P2-03, 08, 11, 12; M0-P3-01–02 / listed bounded accessibility, navigator, resource, hygiene, and performance-prerequisite requirements | Verified (bounded audit correction) | Deterministic bidirectional pane focus; PageID-derived navigator identifiers; singular native Open adapter; redacting tested repository scanner; versioned resource index and bounded content-addressed resource store; centralized repository fixture allocator/cleanup | `./sf verify` (145 unit + 17 UI, 0 failures) on 2026-07-19; 7 resource tests including 500 non-empty assets and restrictive metadata; stable-identity and focus unit/UI tests; 8 seeded scanner pattern detections plus 4 sensitive-name policies with zero negative/repository findings; architecture/fixture checks | Retained accessibility manifest records the actual host, OS settings, states, observations, and limitations; no VoiceOver speech or actual OS-setting exercise is claimed | Fixes all six residual findings. Full renderer/object/asset performance remains Partial for `SF-AUTHORING-000`; logical sidecar move/copy UI remains downstream asset-authoring integration. ADR-0012 records version and limits. |
| SF-CORRECTION-007 / M0-P2-06–07 / SF-1801-001–004, 008; SF-1802-008 | Verified (bounded architecture correction) | Scene-owned `WorkspaceDocumentContext`; focused-window command routing; centralized Debug-only composition seam; headless canonical-model and command/persistence source slices; repository dependency enforcement | `./sf verify` (136 unit + 16 UI, 0 failures) on 2026-07-19; three ownership/composition tests; headless Swift 6 type-check and forbidden-import/ownership checks on every verification | Reviewed app lifetime, focused command routing, Release-default composition behavior, source-slice imports, target membership, and complete diff | Fixes M0-P2-06 and M0-P2-07. Full SF-1801 module-authoring behavior and signed CI/release acceptance remain explicitly outside this bounded boundary correction. ADR-0011 records the decision. |
| SF-CORRECTION-006 / M0-P1-08–10; M0-P2-01–03, 09, 13 / listed bounded SF-0201, SF-0301, SF-0303, SF-1505, SF-1602, SF-1605, SF-1902, SF-2002 requirements | Verified (bounded evidence correction) | Canonical decision namespace; strict bounded evidence index/lint; cooperative package/canonical/history cancellation; recovery-operation diagnostics; retained visual/performance methodology; real production-loader UI journeys; injectable native accessibility announcements | `./sf verify` (133 unit + 16 UI, 0 failures) on 2026-07-19; barrier cancellation, diagnostic, announcement, real open/malformed-Retry, and real recovery Restore/Discard tests | Retained environment/settings/fixture inspection manifest distinguishes manual evidence from UI preview fixtures | Fixes M0-P1-08–10, M0-P2-01, M0-P2-02, M0-P2-09, and M0-P2-13. M0-P2-03 remains Partial for complete reverse traversal/OS-level speech evidence; the 500-asset package-capacity gap remains M0-P2-12. Both are explicitly queued in SF-CORRECTION-008. |
| SF-CORRECTION-005 / M0-P1-05, remaining M0-P1-06 / SF-1504-001–008; SF-1603-004 | Verified (bounded local slice) | Actor-isolated file-access policy; real app-scoped bookmarks, including parent-scoped new-save access; restrictive versioned bookmark registry; stale repair and relocation; balanced security scopes; `NSFileCoordinator` around actual package I/O; `NSFilePresenter` external events; unsigned sandboxed Release-candidate settings; declared project type | `./sf verify` (129 unit + 14 UI, 0 failures) on 2026-07-19; 10 focused real/injected boundary and lifecycle tests plus retained native panel, lifecycle, filesystem, keyboard, and accessibility coverage | Reviewed release build settings and entitlement/type declarations; no distribution signing or credential use; inspected source/diff for scope lifetime, coordination window, presenter cleanup, canonical preservation, redaction, paths, and generated artifacts | Fixes `M0-P1-05` and completes `M0-P1-06`. Full generated-module SF-1504 acceptance remains Implemented/Not fully Verified for future external-asset authoring, scale, undo/version comparison, and an owner-approved signed sandboxed distribution exercise. Machine-local bookmarks intentionally stay outside portable packages. ADR-0010 records the boundary. |
| SF-CORRECTION-004 / M0-P1-04, M0-P2-05 / SF-0301-004–005; SF-0303-005, 008; SF-0307-004; SF-1702-004, 008; SF-1902-004, 008 | Verified | Strict current schema-v3 decoding; isolated schema-v2 adapter for empty guides and schema-v1 adapter for deterministic empty/rootless migration; validated terminal revision plus checked transaction arithmetic; immutable package-v1/schema-v1 goldens | `./sf verify` (119 unit + 14 UI, 0 failures) on 2026-07-19; 5 focused strict-schema/revision/golden tests plus retained package/lifecycle/history rejection coverage | Reviewed the schema dispatch, canonical validation/adoption boundary, typed error path, fixture provenance/checksums, deterministic identities, history isolation, and diff scope | Current schema never invokes compatibility defaults. ADR-0009 records the boundary; ADR-0004 points blank defaults exclusively to the schema-v1 adapter. Foundation JSON decoding still collapses duplicate keys before exact-key validation, recorded in the final audit as a parser-hardening limitation. |
| SF-CORRECTION-003 / M0-P1-01, M0-P1-02, related M0-P2-04 / SF-0301-002, 004–005; SF-0306-003–005; SF-1504-004; SF-1902-004 | Verified | Typed lifecycle epochs and operation identities bind document/project/revision/destination/intent; document adoption invalidates prior work; explicit Save drains autosave; edit-during-Save retains a recoverable newer revision; stale completion is state-neutral | `./sf verify` (115 unit + 14 UI, 0 failures) on 2026-07-19; 11 injected-debouncer/barrier race tests plus wall-clock-free retained autosave/recovery integration coverage | Reviewed lifecycle and backend state gates, filesystem commit handoff, cancellation paths, exact state/disk assertions, diagnostic redaction, actor isolation, and absence of timing sleeps in autosave race coverage | Fixes `M0-P1-01`, `M0-P1-02`, and the autosave-coalescing portion of `M0-P2-04`. ADR-0008 defines the lifecycle-wide identity and explicit Save/autosave ordering boundary; ADR-0007 remains the inner filesystem guarantee. |
| SF-CORRECTION-002 / M0-P0-02–04, filesystem portion of M0-P1-06, M0-P2-10, M0-P2-14 / SF-0301-004–005; SF-0306-003–004; SF-1504-003–004; SF-1603-004; SF-1604-004; SF-1702-004 | Verified | One bounded descriptor snapshot for package bytes, SHA-256 digest, device/inode identity, and security metadata; no-follow parent/file opens; exclusive creation or identity-checked atomic swap; secure owner/mode/ACL/approved-xattr policy; app-owned recovery validation and identity-bound deletion | `./sf verify` (104 unit + 14 UI, 0 failures) on 2026-07-19; 11 new barrier-controlled adversarial tests plus retained interruption/static-symlink coverage | Reviewed the complete filesystem and lifecycle diff for conditional-commit rollback, external-byte preservation, recovery collision/deletion behavior, bounded allocation, diagnostic redaction, staging cleanup, repository paths, signing, and scope | Fixes `M0-P0-02`, `M0-P0-03`, remaining `M0-P0-04`, `M0-P2-10`, and `M0-P2-14`. The no-follow and confidentiality-metadata portion of `M0-P1-06` is fixed; sandbox security scopes/bookmarks/file coordination remain in `SF-CORRECTION-005`. ADR-0007 defines the bounded guarantee. |
| SF-CORRECTION-001 / M0-P0-01, M0-P1-03 / SF-0203-004–006; SF-0301-004–006; SF-0306-004–006; SF-1902-004–006 | Verified | One asynchronous destructive-transition coordinator for New, Open, Revert, recovery Restore, and Close; injected native save destination; exact lifecycle snapshots; app-owned project-identity recovery storage; untitled recovery discovery | `./sf verify` (93 unit + 14 UI, 0 failures) on 2026-07-19; 5 focused correction tests plus one native UI journey | Inspected native Save/Discard/Cancel alert, Return default Save, Escape cancellation, save-panel cancellation, and discard-to-new flow | Resolves audit findings `M0-P0-01` and `M0-P1-03`. Failed or cancelled decisions preserve canonical document, persisted history state, project identity, URL, durable fingerprint, lifecycle phase, display name, failure, and candidate state. `SF-CORRECTION-002` now supplies the lower-level identity-bound filesystem boundary. |
| SF-FOUNDATION-001 / SF-1501-008, SF-1802-008, SF-1902-006, SF-1902-008 | Verified | `SiteForge.xcodeproj`; `SiteForge/`; `Tests/`; portable `sf` project discovery and Derived Data | `./sf build`; `./sf test` (2 unit + 1 UI, 0 failures); `./sf verify` passed in-place and from an isolated source-only copy on 2026-07-19 with Xcode 27.0 beta | Audited shared scheme, target membership, generated Info.plists, bundle identity, deployment target, paths, artifacts, and signing settings | Debug uses credential-free local ad-hoc signing so XCTest can launch; Release distribution signing is disabled. The UI smoke test covers both fresh launch and the persisted native no-window state. |
| SF-FOUNDATION-002 / SF-0201-002, SF-0201-004, SF-0201-006, SF-0201-008, SF-0203-006, SF-0203-008, SF-0602-002, SF-0602-006, SF-1902-006, SF-1902-008 | Verified | `WorkspaceShellView`; `WorkspaceShellState`; native window, toolbar and menus; navigator, viewport placeholder, inspector, and status components | `./sf build`; `./sf test` and `./sf verify` (5 unit + 3 UI, 0 failures) on 2026-07-19 | Inspected the launched shell at its default size and enforced 1100×700 minimum content size; all commands, panes, tabs, placeholders, and status content remained visible without clipping or overlap | Stable accessibility identifiers cover shell regions and commands. Selected, disabled, empty, keyboard-focus, and accessibility states are intentional. Canvas editing and real preview remain bounded placeholders for later work. |
| SF-FOUNDATION-003 / SF-0203-001, SF-0203-004, SF-0203-005, SF-0203-006, SF-0203-008; SF-0302-001, SF-0302-004, SF-0302-005, SF-0302-008; SF-0303-001; SF-0304-001, SF-0304-004; SF-0305-001; SF-0306-001, SF-0306-004, SF-0306-005, SF-0306-008; SF-0307-001, SF-0307-004, SF-0307-005, SF-0307-006, SF-0307-008; SF-1607-008; SF-1702-001, SF-1702-004, SF-1702-008; SF-1902-001, SF-1902-004, SF-1902-005, SF-1902-006, SF-1902-008 | Verified | `DocumentModel`; `DocumentSerializer`; `CommandRegistry`; `DocumentSession`; redacted command diagnostics; shell Undo/Redo binding | `./sf build`; `./sf test`; `./sf verify` (22 unit + 3 UI, 0 failures) on 2026-07-19 | Audited ownership invariants, transaction commit points, history branching, serialized output, diagnostic fields, UI/model separation, project membership, generated artifacts, paths, credentials, and signing settings | Bounded schema v1 feeds the verified package persistence layer. Native open/save/autosave/recovery and persisted history integration remain queued as `SF-FOUNDATION-005` and `006`. |
| SF-FOUNDATION-004 / SF-0301-001, SF-0301-003, SF-0301-004, SF-0301-008; SF-1702-001, SF-1702-004, SF-1702-008 | Verified | `ProjectPackage`; deterministic package codec and manifest; actor-isolated atomic store; typed errors; SHA-256 member integrity; redacted persistence diagnostics | `./sf build`; `./sf test`; `./sf verify` (35 unit + 3 UI, 0 failures) on 2026-07-19; 13 focused persistence tests | Audited staging/replacement boundaries, full-read-before-return behavior, member preservation and validation, repository-local fixture cleanup, project membership, artifacts, paths, credentials, signing, and scope | Package v1 persists the canonical schema-v1 document with stable identity and metadata. Native open/save/autosave/recovery and persisted history remain queued separately. |
| SF-FOUNDATION-005 / SF-0301-002, 004, 005, 006, 008; SF-0306-001–006, 008; SF-1504-001, 004, 006, 008 | Verified | `DocumentLifecycleController`; actor-isolated lifecycle backend; native panels and commands; durable fingerprints; coalesced recovery packages; guarded window close; redacted diagnostics | `./sf build`; `./sf test`; `./sf verify` (45 unit + 4 UI, 0 failures) on 2026-07-19; 10 focused lifecycle tests | Inspected launched shell, File commands, document status, native save panel, minimum layout, and close behavior; audited fixture cleanup, paths, signing, and history scope | Open adopts only fully validated packages. Atomic writes reuse `ProjectPackageStore`; generation and fingerprint checks prevent stale or conflicting replacement. Persisted transaction history remains queued as `SF-FOUNDATION-006`. |
| SF-FOUNDATION-006 / SF-0306-002, 004, 005, 008; SF-0307-001–006, 008 | Verified | `PersistedHistoryStore`; schema-v1 `history.json`; stable transaction metadata; inverse/revision/identity validation; bounded retention; lifecycle save/autosave/reopen/recovery integration; redacted compatibility diagnostics | `./sf build`; `./sf test`; `./sf verify` (57 unit + 4 UI, 0 failures) on 2026-07-19; 12 focused persisted-history tests | Inspected compatible reopen, redo branching, durable/recovered/discarded/incompatible boundaries through integration behavior and launched shell; audited package determinism, fixture cleanup, paths, signing, and scope | Valid compatible history restores Undo/Redo. Legacy or rejected history opens the canonical document on a clean explicit boundary. History is capped at 128 entries and 512 KiB. |
| SF-FOUNDATION-007 / SF-0301-001, 002, 005, 006, 008; SF-0303-001, 003, 005, 006, 008 | Verified (bounded blank-project slice); SF-0303-003 Partial | `BlankProjectDefaults`; canonical page routes/roles/provenance; current schema-v3 serializer with schema-v2 empty-guide and schema-v1 deterministic blank-default migrations; lifecycle clean baseline; ordered accessible Pages navigator | `./sf build`; `./sf test`; `./sf verify` (65 unit + 5 UI, 0 failures) on 2026-07-19; 8 focused new unit/integration tests plus navigator UI coverage | Inspected approved Home and Not Found rows, ordering, routes, selected state, labels, and keyboard movement; audited package/history compatibility, generated artifacts, fixtures, paths, credentials, signing, and scope | `OD-003` approved. The default route/role baseline is proven, but full SF-0303-003 route-rule provenance and explanation UI are not implemented. |
| SF-FOUNDATION-008 / SF-0201-004, 006–008; SF-0301-002, 004, 006–008; SF-1602-004, 006–008 | Verified (bounded launch/lifecycle slice); performance rows Partial | `LaunchExperienceController`; native launch/loading/recovery views; actor-backed real-stage lifecycle progress; cancellation-safe adoption; redacted launch diagnostics; accessibility announcements/focus and environment fallbacks | Unit/integration and UI evidence proves bounded state/adoption semantics; parser/history cancellation now has cooperative barrier evidence | Retained inspection is listed in `docs/evidence/MILESTONE-0-VISUAL-INSPECTION.md` | The prior 100-page single-run check is a smoke budget, not release percentile/memory proof. |
| SF-FOUNDATION-009 / SF-0201-002, 003, 006–008; SF-1505-006–008; SF-1605-002, 006–008 | Verified (workspace-material slice); SF-1505/SF-1605 Partial | `WorkspaceMaterialPolicy`; pass-through `NSVisualEffectView` surfaces; native unified toolbar/title bar; centralized accessibility/appearance/activity fallbacks; responsive canvas placeholder; standard/large fixtures | Policy and UI smoke tests prove workspace chrome only | Retained bounded inspection manifest records environment, settings, fixtures, and limitations | The 10,000-page fixture does not render 10,000 canvas objects or generated-site custom canvases. SF-1505/SF-1605 generated-site acceptance and release performance remain unimplemented. |
| SF-PRODUCT-UI-001 / bounded SF-0201-002, 003, 006, 008; SF-1505-006–008; SF-1605-002, 006–008 | Verified (visual/window foundation); normative modules remain Partial | Scene-root `WorkspaceWindowConfigurator`; normal AppKit frame autosave/restoration validation; visible-frame fallback; native unified chrome; `docs/product-ui/VISUAL_CONTRACT.md` | Focused restore/fallback, material, Release-composition, and launch/workspace accessibility tests; retained visual-review manifest | Reviewed the live normal window at usable-display size and the native launch card; evidence manifest covers launch, loading, recovery, empty/selected workspace, appearance, and constrained composition | Does not implement Elements/Assets/Components, Content/Interactions editing, gradients, responsive/CMS, export, publishing, release accessibility, or final performance acceptance. |
| SF-PRODUCT-UI-002 / bounded SF-0201-002, 006, 008; SF-0203-006; SF-1505-006–008 | Verified (truthful navigation foundation); normative modules remain Partial | Stable noncanonical `ElementCatalogItem` metadata; functional Pages/Layers; categorized Elements catalogue; Frame/plain-Text-only verified tool routing; explicit Asset/Component unavailable states; native Insert menu naming; extended deterministic scene-local focus traversal | `AppMetadataTests.testElementsCatalogIsOrderedTruthfulAndDoesNotCreateCanonicalState`; `SiteForgeLaunchTests.testProductNavigatorProvidesTruthfulElementsAssetsAndComponentsDestinations`; updated complete forward/reverse focus journey; `./sf verify` on 2026-08-10 (291 unit + 30 UI, zero failures) | `docs/evidence/product-ui-002/README.md` records reproducible Elements, Assets, Components, light/dark/reduced-transparency, and constrained-display review paths and limitations | Only Frame/plain Text may arm existing insertion. Other elements, Assets, Components, general properties, responsive behavior, export, publishing, OS-level VoiceOver/settings acceptance, and release acceptance remain unavailable or unproven. |
| SF-PRODUCT-UI-003 / bounded SF-0201-002, 003, 006, 008; SF-0203-006, 008; SF-1505-006–008 | Verified (bounded product-UI slice); normative modules remain Partial | Stable scene-local InspectorTab identity/order/availability; Design/Layout/Accessibility summaries; native unavailable Content/Interactions explanations; canonical deterministic Frame surface/border defaults; noncanonical selected Frame/dimension/parent context overlay; normal AppKit visible-frame maximized placement with valid geometry restoration and Debug/UI-test isolation; geometry-less structural roots excluded from render/selection scenes with a real empty-canvas insertion state; explicit post-transaction scene/renderer adoption for visible Frame/Text starting actions. | Focused frame/text chain regression (1 unit) plus blank/renderer, material/canvas, and selected-Frame actual-app journeys (3 UI) passed; final `./sf verify` passed on 2026-08-12 with 297 unit + 32 UI tests, zero failures, and all repository/security/traceability/architecture/migration/evidence/fixture-hygiene checks. | `docs/evidence/product-ui-003/README.md` records reproducible commands, named actual-app attachments, inspected states, and limitations. | General property editing, interaction authoring, responsive controls, effects, export, publishing, OS-level VoiceOver/settings acceptance, cross-hardware normal-window manual acceptance, and release acceptance remain outside this bounded slice. |
| Milestone 0 integrity corrections | Verified (bounded audit-correction program plus runway) | `SF-CORRECTION-001` through `008` and `SF-AUTHORING-000` have bounded verification; the final audit reconciles their evidence with subsequent schema, lifecycle, filesystem, renderer, and drag work | Historical `./sf verify` passed with 150 unit + 17 UI tests on 2026-07-21; the final audit `./sf verify` passed on 2026-08-09 with 288 unit + 29 UI tests (317 total), zero failures, and all repository/evidence checks | Complete correction/runway ledger reconciled; final diff and repository were inspected for data loss, credentials, artifacts, machine paths, signing, publication, fixture residue, evidence overclaim, and unrelated work | This closes the bounded audit program, not the unbuilt authoring engine or release-level generated-site acceptance. The macOS final-syscall and trusted artifact-reclamation boundary is OD-014; no next feature item is ready. |

Allowed statuses: Not started, In progress, Implemented, Verified, Blocked, Deferred, Superseded.

A requirement may be marked Verified only when its acceptance evidence passes for the named build and environment.
# 2026-10-20 focused clear-screen update

SF-LOCAL-BUILDER-001 remains IN PROGRESS. OD-024 is resolved: the unchanged compact
Button/Link pointer Undo journey passes 1/1 (52.649s), bundle
`focused-75b3a453-d776-44f2-8d7c-cb50f82a0b96.xcresult`, with two unobstructed
captures visually inspected. No Undo/history implementation change. One
accumulated unattended checkpoint remains required; no full pass claimed.
