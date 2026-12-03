# Open Decisions

> **Recorded 2026-12-01 by lane QD (AWS Quick).** Every owner decision of 2026-11-26 (lane V) and 2026-12-01 (lane Q) is now
> recorded below, appended at the end of this file in number order: OD-050, OD-060, OD-080, OD-090, OD-091, OD-101, OD-121,
> OD-122, OD-123, OD-130, OD-141–OD-145, OD-153 (with Amendment 1), OD-157, OD-158, OD-159 (closed), OD-165, OD-166, OD-167 and
> OD-168–OD-190; OD-100 is now Approved. Implementation statuses say who built what on Dec 1; nothing built on Dec 1 has been
> compiled or run — it is unverified until Codex builds and tests it on the Mac. Open decisions from these lanes: OD-070 and OD-071 (kept Open), OD-120,
> OD-170 (OD-189 and OD-190 were approved by the owner 2026-12-01 9:35 PM EST). Numbers given to decisions that had none (next free after OD-167; OD-150–OD-164 other than 153/157/158/159
> were reserved by lanes and left unused):
>
> - OD-168: Nov 26 9:55 PM — container queries on static-layout pages (V14a/V19)
> - OD-169: Nov 26 9:55 PM — container-query Show keeps the object's display (V19)
> - OD-170: V19 proposal — Show on page-flow pages for a breakpoint-hidden object (OPEN)
> - OD-171: Nov 26 9:55 PM — nudge shortcut collision (V14b/V20)
> - OD-172: Nov 26 9:55 PM — Delete with Uses keeps its refusal (V05/V14e, closed)
> - OD-173: Dec 1 11:56 AM — editor colors follow the system accent (U1)
> - OD-174: Dec 1 11:58 AM / 12:52 PM — new Header/Footer fill, 24-pt spacing, visible floor (U3/U4/U5)
> - OD-175: Dec 1 11:58 AM / 2:18 PM — editor-only Object Outlines (U5)
> - OD-176: Dec 1 11:58 AM — empty header/footer row selects the header/footer (U4)
> - OD-177: Dec 1 12:52 PM / 1:43 PM / 2:18 PM — laid-out objects: size only (U6, PBM, PB2M, C1)
> - OD-178: Dec 1 12:52 PM — native window toolbar and canvas context bars (U1b)
> - OD-179: Dec 1 1:37 PM — snapshot restore while library records are damaged (PBF, closed)
> - OD-180: Dec 1 2:11 PM (+3:20 PM defaults) — Inspector panes, Page scope, scope header
> - OD-181: Dec 1 2:11 PM / 3:14 PM / 3:20 PM — left sidebar outline
> - OD-182: Dec 1 3:14 PM — Layer Rename/Lock commands
> - OD-183: Dec 1 3:20 PM / 3:47 PM — per-instance Fill/Border/Effects
> - OD-184: Dec 1 2:18 PM — keep the tile base-stroke hairline (owner choice)
> - OD-185: Dec 1 3:47 PM / 3:55 PM — schema 28 vs one bump to 29
> - OD-186: Dec 1 4:28 PM — keep the checkout in iCloud Drive (owner choice)
> - OD-187: Dec 1 12:52 PM / 3:20 PM — sheet layout style deferred
> - OD-188: Dec 1 11:58 AM / 12:52 PM — U3/U4 behaviors kept (closed)
> - OD-189: Dec 1 8:59 PM — R13-F4 per-language page title/description placement (approved 9:35 PM: Website Settings)
> - OD-190: Dec 1 — collection CSV export and spreadsheet formulas (R2-F13/R8-F13; approved 9:35 PM: keep the round trip, warning sentence)

## OD-033 — Component variants (SF-0904)

Status: Approved by the owner — 2026-11-25 3:57 PM EST (recorded by Code Forge). The recommended default below is the decision. Raised by Code Forge 2026-11-25.

- Decision: property-only variants — one definition with named axes and
  per-combination node property overrides (no structural differences), reusing
  the definition graph, override namespaces and command kernel; instances store
  an axis-value map; an unknown or removed value keeps the stored intent and
  resolves to the default with a visible repair finding.
- Implementation status: complete in source, not verified (Code Forge batch 07,
  2026-11-26; document schema 26, clipboard v7, ADR-0029). Owner choice
  2026-11-26: edit inside the variant; structure only in Base. Out of scope:
  transitions between variants and per-breakpoint variant selection.

- Context: SF-0904 requires variant axes, values, allowed combinations, a
  default and per-instance selection, with removed values migrating or
  surfacing repair. The canonical model has no variant concept; ADR-0018 models
  one definition graph per component. Variants change definition storage,
  instance references, override scoping, clipboard fingerprints and output.
- Recommended default: model a variant set as one definition with named axes and
  per-combination node overrides (properties only, no structural differences),
  reusing the existing definition graph, override namespaces and command kernel.
  Instances store an axis-value map; an unknown or removed value keeps the
  stored intent and resolves to the default with a visible repair finding.
- Alternatives: one separate definition per variant linked into a set (simpler
  storage, harder shared editing and duplicated overrides); or structural
  variants (any node may differ), which needs per-variant graphs and is much larger.
- Tradeoffs: property-only variants cover common button/card states and keep
  one graph; structural differences would still need separate components.
- Affected requirements: SF-0904-001–008, SF-0901-001/003/005, SF-0905-003/004,
  SF-0308-003/004.
- Deadline: before any variant control or schema change.
- Safe temporary assumption: no variant UI or storage; components remain single-variant.

## OD-034 — Nested component instances inside definitions (SF-0901)

Status: Approved by the owner — 2026-11-25 3:57 PM EST (recorded by Code Forge). The recommended default below is the decision. Raised by Code Forge 2026-11-25.

- Decision: allow instances inside definitions with a dependency-cycle check on
  every insertion, paste, duplicate, detach, page-chrome copy and definition
  edit (reject a cycle, naming its path), a bounded nesting depth, and the shared
  20,000-node expansion budget; overrides on nested instances stay one level
  deep until nested override paths are specified.
- Implementation status: complete in source — Code Forge batch 05 (unverified;
  Codex to build and run). Graph, schema 24, nested expansion on canvas,
  Preview and export, authoring and transfer paths (including paste into an
  open definition) with cycle/depth/size checks, Components panel usage,
  inner-definition navigation, UI journey. ADR-0018 amendment records it.
  Out of scope as decided: values on inner instances from the page (nested
  override paths, SF-0905), slot content (OD-018), variants (OD-033).

- Context: ADR-0018 rejects component instances inside definitions in its first
  slice to prevent dependency cycles. SF-0901 lists "nested structure" and
  requires that cycles are prevented, so nesting itself is in scope.
- Recommended default: allow instances inside definitions with a dependency
  graph check on every insertion, paste and definition edit (reject any edit
  that creates a cycle, with the cycle path in the message), a bounded nesting
  depth, and the existing shared 20,000-node expansion budget. Overrides on
  nested instances stay one level deep until override paths (SF-0905 nested
  overrides) are specified.
- Alternatives: keep nesting rejected (safe, limits real design systems); or
  allow nesting with full nested override paths at once (larger and needs an
  override-path format decision).
- Tradeoffs: cycle checks are cheap at authoring time but every transfer path
  (clipboard, duplicate, detach, page-chrome copy) must apply the same check.
- Affected requirements: SF-0901-001–008, SF-0905-001–005, SF-0308-003/004,
  SF-0302-003.
- Deadline: before enabling instance insertion inside a definition.
- Safe temporary assumption: nested instances in definitions remain rejected
  (superseded from document schema 24 by the decision above; schemas 1–23
  still reject them).

## OD-032 — Project file capacity above 4 MiB of page data

Status: Approved by the owner — 2026-11-25 3:57 PM EST (recorded by Code Forge). The recommended default below is the decision. Raised by Code Forge 2026-11-25.

- Decision: plan package v2 that splits the document into bounded members (for
  example one manifest-declared member per page plus a small document root),
  keeping every existing per-member, per-file-count and parser bound as a
  security boundary, and reading package v1 through its dedicated decoder.
  The owner accepts that this is an incompatible format change (AGENTS.md
  "irreversible or incompatible data migration") requiring migration of
  existing projects; older builds will not open v2 projects.
- Implementation status: complete in source, not verified (Code Forge batch 08,
  2026-11-26; ADR-0030). Package v1 is still written when the document fits
  one member; larger documents are written as package v2 with ordered page
  members. The refuse-and-warn behavior below now applies to the 8 MiB file
  limit and the 4 MiB per-page limit.

Package v1 is one file whose canonical `document.json` is a single member capped
at 4 MiB (8 MiB per file, 256 members; ADR-0001, ADR-0012, OD-002). The project
is never split today. The editing budget is 20,000 nodes
(`InsertionPolicy`/`LayoutPolicy`/`ResolvedGraphPolicy`). Measured from the
minimal-page JSON shape, the spec's large fixture (10,000 single-root pages) is
about 3.6 MiB, roughly 89% of the cap, and the stress fixture (20,000 nodes)
about 7.1 MiB. Pages with real content reach the cap far sooner, so a project
the editor accepts can become unsaveable. Before this change such a save showed
"The project could not be validated."

Interim behavior (implemented, limits unchanged): a save or autosave above the
cap is refused before any write with `DocumentLifecycleFailure.projectTooLarge`
and a specific message; the last saved file is byte-for-byte unchanged; every
successful save/autosave measures the document and the status bar warns from
85% ("Project file N% full").

- Recommended default: plan a package-v2 slice that splits the document into
  bounded members (for example one manifest-declared member per page plus a
  small document root), keeping every existing per-member, per-file-count and
  parser bound as a security boundary, and reading package v1 through its
  dedicated decoder. This is the reversal path ADR-0001 and ADR-0012 already
  name. Until then, keep the interim warn-and-refuse behavior.
- Alternative 1: raise the v1 limits. Rejected by ADR-0012 ("security
  boundaries, not tuning values"); it also keeps whole-file allocation.
- Alternative 2: lower the node budget or block edits that would exceed the
  cap. Duplicates the limit in a second place; the encoded size depends on
  content, so a cheap exact pre-check is not available.
- Alternative 3: keep only the interim behavior. Large real sites cannot be
  saved; acceptable only while large-site claims are out of scope.
- Tradeoff: package v2 is an incompatible format change (older builds cannot
  open v2 projects) and needs a migration, per-page integrity and recovery
  changes, so it requires owner approval (AGENTS.md: incompatible migration).
- Affected requirements: SF-0301-004, SF-0301-007, SF-0206-007, SF-1702-004,
  SF-1702-008.
- Deadline: before any large-project or release-level scale claim, and before
  any save journey on the large or stress fixtures.
- Safe temporary assumption: package v1 limits unchanged; refuse oversized
  writes truthfully without touching the last saved file; warn at 85%.

## OD-031 — Hosted verification capacity

Status: owner approved routine native smoke and an explicit full
profile. Both keep full regular coverage, exact selector accounting
and retained diagnostics. Full keeps the eight independent macOS UI
jobs. See [ADR-0172](architecture-decisions/ADR-0172-verification-profiles.md)
for trigger and catalog rules. The 90-minute cap below is historical.
Affected: SF-1605-008 and SF-LOCAL-BUILDER-012–016 UI acceptance evidence.

Run 42746959758's single Verify job was canceled after 90m21s (the workflow
has a 90-minute timeout). All 888 non-UI tests passed, but UI reached 46
passes, 14 failures, one started without an outcome, and 109 never started.
The diagnostic upload was skipped on cancellation. Fixing the 14 known
failures alone cannot establish complete suite coverage.

Recommended: approve eight independent macOS UI jobs and one non-UI/repo
job under the existing 90-minute per-job cap. Assign exact UI selectors
longest-duration-first from the completed 170-method local inventory;
the measured local sums are 25.6–25.7 minutes per shard (20–22 methods).
The 46 overlapping hosted passes ran about 1.24× slower in aggregate;
using 2× plus ten minutes setup projects approximately 62 minutes per
UI job, not a guarantee. Use one independent desktop per shard, no
same-desktop parallelization. Keep fail-fast off; require disjoint lists
whose union equals the full discovery inventory, verify result accounting
including the existing owner-only skips, and retain each shard's log and
result even on test failure. Use a final required aggregate outcome.

Alternatives: increase the serial job budget based on a complete measured
run (less concurrency, much longer wall time), or use an approved dedicated
verification host (operational/access cost and separate trust boundary).
Sharding increases concurrent runner demand and repeated setup usage; it
does not remove tests or relax assertions. Decision deadline: before the
next hosted checkpoint push. Safe temporary assumption: fail closed until
all job and selector receipts confirm coverage; do not interpret a missing
artifact or canceled shard as a pass.

First sharded run 42847939727: shards 4 and 8 were canceled before acquiring
a macOS runner, leaving 42 selectors unrun. The core job completed all 888.
Other shards reported actual test failures; replaying only the missing
jobs cannot make this SHA green. A same-SHA recovery is worth considering
only for a terminal run whose only missing coverage is runner assignment,
with unexpired artifacts and no artifact already published for the target
shard. A retry of a shard with an existing artifact is not supported by
the current receipt design: GitHub may reject the name or expose multiple
same-name artifacts across attempts. Do not overwrite or select a receipt
by download order.

Owner-approved capacity follow-up: keep all eight shards and
the same 90-minute job limits, but stagger UI allocation with matrix
`max-parallel: 2` (plus the independent core job). Queue latency can grow;
the cap reduces simultaneous demand but does not guarantee runner
availability. The owner authorized one fresh normal push of the reviewed
batch. Same-SHA recovery remains unapproved; any future design must use immutable
attempt-qualified artifacts, require the exact run ID, SHA, shard and
authoritative latest job attempt, reject duplicate or stale receipts, and
test this selection before allowing a targeted retry. Do not rerun the
previous run or assume staggered allocation proves UI acceptance.

Display capability remains an independent gate. Run `42847939727` recorded
an unchanged native window `(-76, 31, 1100, 752)` after the required
1280-point resize: the native drag's target was X=1202 on a 1024-point
display. Its separate five-destination journey could not hit Pages.
Run `42866090110` again captures a 1024-point hosted desktop
in shards 1 and 3. The current shard 7 still needs its own receipt; do
not count the earlier results against the new SHA.

If shard 7 confirms the same boundary, the recommended next choice is
owner approval to check for a supported display mode on the disposable
host, then use a mode that exposes the full native 1280-point window if
available. If unavailable, consider an explicitly approved host with
that capability and sufficient runner capacity. Changing the host has
an operational/trust cost; neither option changes test coverage, the
production minimum, or the window contract. Decision deadline: before
another baseline push that depends on the wider display. Until then,
preserve the strict native hit and resize assertions and do not change
runner settings or move UI development ahead of a green baseline.

## OD-030 — Complete macOS UI automation authorization

Status: exact ordinary-identity image replay passed. The later full run
finished with four UI failures and no authorization interruption. All four
passed exact replay. The owner deferred a fresh full local gate for the
targeted checkpoint only; ordinary future verification policy is unchanged.
Affected: SF-LOCAL-BUILDER-012–016 and the SF-1203/SF-1211 UI evidence gates.
The November 9 ordinary full result
`full-1fc71fc2-8ab1-41f8-96b7-9a6f53b90655.xcresult` ended after the UI
helper lost the app connection and the replacement runner reported
LocalAuthentication -2 (“Authentication canceled”). 888 non-UI and 69 UI
tests passed; the rest of the suite did not run.

Recommended: keep the desktop available for one exact image-journey replay
and complete any “XCTest — Enable UI Automation” request in the macOS
dialog. Alternatively, the owner can run the same checkout in their
normally authorized Xcode session and provide its result. The first option
allows continued verification here; the second avoids another interrupted
desktop run. Neither option changes permissions or waives the full gate.
Deadline: before another UI gate. Safe temporary assumption: preserve all
work, leave the baseline uncommitted/unpushed, and do not start the pending
language/Inspector/Header resize slice.

November 9 update: the desktop was available and the single exact image
retry started without a new authorization prompt. It passed 1/1 in 171.265s
in `focused-b77eedd4-0bee-4158-be31-a164894899e4.xcresult` on the unchanged
ordinary source. One stable-source full gate follows this successful
boundary check. Do not repeat unchanged attempts if authorization is
canceled again.

## OD-029 — Scope of further native Preview hit-path diagnosis

Status: Approved bounded repair passes focused acceptance; final closeout pending — 2026-11-02

The coordinating chat asked: “Approve a focused investigation and repair of
that control’s accessibility behavior—without replacing the Preview host—so
it can proceed to final verification, commit and push?” The owner answered
“next”. This supersedes the earlier pause within the existing Preview host and
control architecture. It authorizes demonstrated local AX ownership/activation
repairs, focused regressions, final verification and the reviewed ordinary
checkpoint commit/push. It does not authorize host replacement, fake AX targets,
privacy/service changes or weakened pointer assertions. Earlier diagnostic and
restriction details below are historical; broader architectural changes still
require a separate decision.

Outcome: canonical Header/Footer ancestry now owns the existing native child
views inside the same Preview sheet; decorative AX leaves no longer overlap
their controls. The popup fills its resolved allocation rather than a90-point
cap. Both exact native selectors pass511.484s/50.786s; final-source focused
checks pass4 code plus1 UI. See the current full-inventory evidence's “Native
page-chrome ownership repair” section. Temporary tracing and ineffective cell,
bezel and metadata experiments are removed. No additional native approval is
currently needed; final verification/commit/push are still pending.

### Historical diagnostic and superseded pause

- Needed by: the native Header pointer portion of the current012–016 closeout.
- Evidence: the completed full inventory reproduces both Header Menu pointer
  failures. The strict browser pixel journey passes; real-host geometry alone
  does not explain or waive native hittability. Earlier owner direction stops
  further speculative native host/control/AX experiments.
  The authorized probe `focused-ab1d6dc5-21dc-4cf3-84a9-2998b669372a`
  fails1/1,45.577s: AppKit's actual content-view hit test at Header's center
  returns the genuine NativePreviewNavigationButton. Its90×24 bounds are fully
  visible, enabled, alpha1, in the key sheet of the active app; the ancestors
  do not hide the center. XCTest still rejects the real92×26 AX menu as not
  hittable. This disproves a center-hit obstruction at the sampled boundary,
  but does not prove the remaining AX ownership/activation cause. Temporary
  read-only instrumentation was removed. Retained receipt:
  `FA597AB6-EDAB-4E46-87BB-86ADC4FB7CBC.txt`, temporary review directory
  `siteforge-native-authorized-hit-path-review-20261102`.
- Remaining owner choice: explicitly authorize a separate bounded investigation
  of the native popup cell's AX ownership/activation boundary in the existing
  Preview, or retain the investigation pause and incomplete checkpoint. The
  one permitted AppKit center-hit diagnostic is complete and is not permission
  for another probe or production change. Recommended default is a separately
  scoped AX investigation, preserving the host/window/control architecture,
  canonical state and strict ordinary-pointer assertions. No privacy/service
  changes, fake AX ownership or replacement host.
- Alternatives: retain the native investigation pause, leaving this checkpoint
  incomplete; or separately approve a broader architectural proposal only after
  reviewing actual diagnostic evidence. Waiving pointer acceptance is not
  recommended and is not assumed.
- Tradeoff: a bounded trace may identify the first real interaction divergence;
  another unproven presentation replacement would repeat rejected experiments.
- Affected requirements: SF-0806-006, SF-1203-003/006, SF-1211-004.
- Deadline: before new native hit-path instrumentation or a green closeout/Git
  claim. Other proven product/harness repairs continue independently.
- Safe temporary assumption: preserve both failing tests and current native
  architecture. The owner's “yes” authorizes only the proposed read-only
  hit-path diagnostic, not host/control replacement or speculative experiments.

## OD-028 — Complete Xcode's required system components

November 14 resumed check: Xcode 27.2 (27B52) returns exit 0 from
`xcodebuild -checkFirstLaunchStatus` with the process-scoped Xcode developer
directory. The global developer setting still points to Command Line Tools.
The earlier exit 69 below is historical.

November 14 restoration update: Xcode 27.2 (27B52) is installed. With
`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`,
`xcodebuild -checkFirstLaunchStatus` returns 69 without output both inside
and outside the agent sandbox. The console has a logged-in owner and the
project-local verification Python check passes. Open Xcode and complete
first-launch prompts. If **Install Required System Components** appears,
select **Install** and complete macOS authentication. Resume focused XCTest
once the same process-scoped readiness check returns 0.

Status: Resolved by owner — 2026-11-02

Owner confirmed installation. `xcodebuild -checkFirstLaunchStatus` now exits0;
the exact previously blocked fixture executes and passes1/1 in0.057s.
No agent installation, authentication or security-setting change was performed.

- Needed by: the owner-authorized SF-LOCAL-BUILDER-012–016 full closeout.
- Evidence: Xcode's native dialog states “Install Required System-wide
  components must be installed to use Xcode,” with Quit and Install actions.
  The focused test host was sampled waiting in
  `XCTestDriver._prepareTestConfigurationAndIDESession`; no test method began.
  Repository checks independently passed. This does not prove the dialog is
  the sole cause of all previous initialization failures.
- Recommended default: owner completes the visible Xcode Install action and
  any macOS authentication in the system dialog, then confirms Xcode is ready.
- Alternative: defer testing/commit/push and retain the current source/evidence.
- Tradeoff: installation changes shared developer components and may require
  administrator authentication; deferral leaves required acceptance unresolved.
- Affected requirements: SF-0806-006, SF-1203-003/006, SF-1211-004 and the
  supporting bounded local-builder acceptance. No requirement is waived.
- Deadline: before another focused test launch or the final verification gate.
- Safe temporary assumption: do not install components, change developer tools,
  privacy settings or services programmatically. Preserve all source and data.


## Newer013 browser evidence — no architecture/security decision justified

FINAL: the new actual-pixel gate fails1/1,106.962s in
`focused-8bc86f35-54f4-494c-985e-15d9244794b0`:1855/33600 former-panel
pixels differ after Escape (allowed33), while DOM/focus/hit checks pass. A unique
visible fixture prefix rules out an older Home document; the exact recording
frame shows the same residue. Earlier assertion-only passes below are NOT the
current method's acceptance. No active run; no accepted visual fix. Preserve
this failure and the pixel gate. See the focused receipt's Final pixel gate
section for original filenames, interrupted scaling attempt and next bounded
same-artifact/non-RDM investigation. No full gate/Git/install was run.

Actual shared JavaScript delivery and Escape closure/focus are correct in
the measured DOM. Closed panels still appear in original screen captures before
Inspector at320/430. Neither script omission nor Inspector capture ordering is
proven causal; explicit closed CSS was ineffective and removed. No new host,
security/privacy change, output-runtime replacement or requirement waiver is
approved. Preserve visual acceptance as pending; see latest focused receipt.

## 2026-11-02 — bounded013 pointer closeout; no new architecture decision made

The short public-control probe confirms ordinary Header XCUI click fails, not
merely its readiness Boolean. Independent Footer pointer/keyboard/About works.
Native local/window/app hit targets and coordinate conversion are correct;
public remote discovery returns-25211. A borderless-bezel hypothesis did not
improve native geometry and was removed before app acceptance. No production
cause/framework defect or permission change is inferred. Existing focus repair
and original sheet remain. No new host/control architecture is justified.

Independent Safari CSS320/430/768 journey passes its current assertions after
fixing empty-identifier Width querying and nonconstant RDM rounding. Visual
review still shows painted panels after Escape; focus checks are insufficient
closure proof. Safe next bounded diagnostic: observe details.open/aria-expanded
and script load across Escape, and compare remote Header/Footer hit identity
only if an already-authorized client permits. Not started. Do not request broad
privacy access, waive tests or repeat unchanged long013. Full visual acceptance
remains open. See the current focused receipt for exact results/images; preceding
decisions/experiments below are historical, not requests to replay them.

## 2026-11-01 — Native Preview host boundary, owner decision before architectural replacement

### Current correlated diagnostic result — no Safari misdispatch demonstrated

The authorized trace completed in `focused-5f33968e-2339-4a19-82c1-95896482aba8`.
Down125 reaches the correct active SiteForge sheet before/after dispatch, with
Function only (8388608), physical flags0, first responder KeyViewProxy. No
native-follow/browser-request/browser-opener action executes before failure.
The apparent Safari transition below was an extraction error: default unlimited
video tolerance returned actual78.208s for requested75s, after t77.74 termination.
Zero-tolerance actual74.542s still shows SiteForge Preview. No authentication,
screen lock, user interference or framework fault is inferred.

Bounded correction stays within restored hosting: one genuine native popup owns
first responder and labels its real accessible cell, without a SwiftUI focus
proxy or synthetic role/window. The real app now opens Home/About with Down and
restores focus after Escape, but initially failed the strict hittability check.
A further exact regression proves the native cell's default activation point
outside its actual frame; a live screen-point implementation passes, including
layout movement. Final affected code checks pass2/2. Strict013 still fails
initial pointer hittability84.206s after successful keyboard opening/Escape.
This is a remaining distinct AX hit-test boundary, not an accepted/faked result
or proven framework fault. No further architecture experiment was started;
no new host/browser/command/persistence change. Temporary trace removed, no active
run. Detailed results/current42-code versus original41 baseline are in the receipt.

Current narrow continuation: owner approved the ONE recommended redacted
foreground/key-dispatch diagnostic and a repair only at its demonstrated boundary.
It does not reopen the rejected host experiment or authorize further architecture.
No runner active at start; exact result/outcome will be recorded in the receipt.

**Current outcome: approved experiment rejected and removed.** The two isolated
native event/lifecycle diagnostics passed after fixture corrections, but exact013
`focused-9073df19-a811-4a41-a928-39031ca5dcf0` failed78.950s at Down Arrow
opening About. Before that key, peer diagnostics still showed content Menu
hittable=false, standard Done/page picker=true. This host did not improve the
actual failed boundary. Its presenter/controller and two dependent tests are
archived outside the repository and removed from shipping targets. Original
SwiftUI document-modal hosting is restored; independently valid canvas modal
exclusion remains. Cleanup incremental compilation and its exact regression
pass1/1 (`focused-2d577279-bfbb-4918-b48e-71c3eb12a6bf`,0.640s).
No run remains active. Historical isolated passes are not current coverage.

One recommended next diagnostic, NOT started: in the restored architecture,
capture redacted frontmost-application identity, NSApp activation, key/main/sheet
ownership, first-responder class and key modifiers immediately before/after the
first native opening key. The retained recording shows SiteForge/its focused
Preview at72s, then Safari foreground at75s after the74.26s Down event, without
reaching the test's Safari branch. This is an observed focus/dispatch transition,
not proof of its cause or of a framework defect. Correlate that one event before
another product change. No assertion waiver, coordinate bypass, privacy change
or broader architecture is approved.013 remains unaccepted; full gate deferred.

The following approval/plan is historical and was fully exercised, not a request
to repeat the removed host experiment.

Owner approved the bounded experiment through the coordinating chat's explicit
proposal and “next” reply. This supersedes only the approval wait below, not the
recorded failure evidence or the no-full-gate/Git/install boundary.
Falsifiable plan: replace only the native Preview SwiftUI sheet presenter with
an originating-window-owned AppKit sheet controller; retain the existing observed
Preview view/snapshots/actions. Guard state/document/window replacement and
teardown, use native sheet/key-view/accessibility behavior, and prove actual
ownership, dismissal/restoration and stale-host neutrality in focused AppKit
tests. Then run the unchanged strict013 app journey; only if improved retain
the correction and check named Save/repair neighbors and originals. If not
improved, remove the ineffective host experiment, retain evidence, stop rather
than broadening document/browser architecture or waiving activation assertions.

Affected: bounded SF-0806-006, SF-1203-003/006, SF-1211-004 and ADR-0020.
013 remains unaccepted, not an authentication or inferred screen-lock issue.
Live Header/menu rectangles agree within one device pixel and Tab focus appears,
but the content Menu is not hittable while the same sheet's Done and page Menu
are hittable. Space and Down Arrow do not open the focused content Menu in the
exact journey. Removing its focus wrapper instead makes it unreachable by Tab.
Native layout placement without offset/scale effects preserves geometry but
does not fix activation; that experiment was removed. Window-local canvas modal
exclusion passes independently but does not fix this menu. The earlier genuine
center-pointer diagnostic opened Home/About; it is not an accepted test bypass.
These observations identify the failing hosting/activation boundary, not a
proven Apple framework root cause. Exact results and retained originals are in
[the focused receipt](evidence/SF-LOCAL-BUILDER-012-016-FOCUSED-ACCEPTANCE.md).

Recommended next architectural experiment: approve a bounded AppKit-owned native
Preview host/controller, preserving immutable snapshots, existing navigation
actions, document modality and root-window lifecycle. This changes the approved
SwiftUI sheet hosting boundary across Preview keyboard, accessibility and focus
restoration, and requires owner approval before implementation. It is not a
promise that changing hosts fixes the underlying issue.
Alternative: preserve the current architecture and leave013 acceptance pending
while obtaining an independent framework reproduction. Tradeoff: no broader host
change, but native/Safari acceptance remains incomplete. Waiving hittability,
faking AX window ownership, coordinate-only automation or changing privacy
settings is not proposed.
Decision deadline: before replacing the Preview host or advancing beyond this
acceptance slice. Safe temporary assumption: retain all valid dirty work and
passing evidence; no017, broad gate, Git/install/signing or owner-data changes;
keep modules Partial and items IN PROGRESS.

## 2026-11-01 focused012–016 native authentication handoff

Resolved for the owner-present controlled continuation: native XCTest initialized
without a new request and all eight exact methods executed. Four direct neighbors
pass; editable-scope failures in the four new journeys are being corrected with
retained evidence. No new authentication or owner decision is pending. The
receipt below remains historical evidence, not current execution state.

External acceptance boundary, not a new product/architecture decision. Scoped
build-for-testing passed;36 distinct code methods have passing evidence after
targeted corrections. Exact012 UI attempt
`focused-0a74e582-05f4-455d-813b-6e5bdbb5eddf` executed zero UI methods: current
coreauthd requested XCTest Enable UI Automation16:38:12; initialization timed
out16:39:12, xcodebuild exited65 at16:39:18. Owner notified once during the run;
it has ended, no runner/duplicate/retry remains. Result/log retained in the
[focused receipt](evidence/SF-LOCAL-BUILDER-012-016-FOCUSED-ACCEPTANCE.md).
Recommended default: owner present for one fresh exact012 native attempt and
handles any new authentication only inside macOS using Touch ID/Use Password.
Alternative: retain this tree and defer native/visual acceptance. Tradeoff:
neither changes code acceptance; no runtime usability/parity proof exists until
native acceptance runs. Affected bounded SF-0203-006, SF-0701-006, SF-0806-006,
SF-1203-006, SF-1211-006. Deadline: before another native attempt, not a full gate.
Safe assumption: no unchanged retry loop, inferred lock state, privacy/security
change, credential disclosure, owner-data edits, Git/install or017. Eight planned
native methods remain unexecuted, not skipped/passed. Full verification remains
mandatory/deferred and is not authorized by this focused handoff.

## 2026-10-30 native readiness update

The historical authentication handoff below is resolved for the current focused
runs: XCTest executes native journeys. All eight distinct focused journeys pass.
Named-page Preview startup was corrected in the HTTP adapter. Safari header-title
overflow parity remains recorded visual follow-up, not a new owner decision or
evidence of a locked screen. No privacy/settings change is requested.

## Current focused native handoff — 007–011, 2026-10-29

Focused code acceptance passes70/70. The first exact native width journey did not
execute: current coreauthd requested XCTest Enable UI Automation18:03:28-0400;
runner initialization timed out18:04:28. Result `focused-3ffd3675-fe21-4621-b103-99688380ec8e`.
Owner was notified during the single active attempt. Recommended default: owner
present for one fresh exact-selector attempt and completes authentication only
in macOS. Alternative: preserve the current uncommitted tree and defer native
acceptance. Tradeoff: no visual/native proof until authentication succeeds.
Affected SF-0602-006, SF-0606-006 and subsequent007–011 native acceptance. Deadline:
before another native attempt, not before further read-only review. Safe temporary
assumption: no unchanged retry, privacy/settings change, credential disclosure,
owner data mutation, commit or push. No new product/architecture decision needed.
Full verification remains deferred, not waived. Earlier handoff results below
are historical and do not resolve this fresh authentication request.

## Current execution handoff — native XCTest authentication,2026-10-28

RESOLVED for this attempt: owner completed authentication; focused07cad6e0
executes and passes all three affected UI methods. No policy/settings change.
Final full-e7ee511e now passes785 non-UI/151 UI,0 failures,3 intentional owner
skips. No current authentication/verification blocker. Earlier handoff facts
below are historical; no push or installation is authorized.

No new product/architecture decision or security-policy waiver is requested.
The three remaining acceptance corrections compile; focused6c4a1ac5 executed
zero UI methods because testmanagerd requested “Enable UI Automation” through
LocalAuthentication at11:21:49-0400 and timed out11:22:49. Recommended default:
owner present for ONE isolated retry, handling Touch ID/Use Password only inside
the macOS dialog. Alternative: defer UI/final gate and local commit. Tradeoff:
only the latter leaves acceptance incomplete; neither authorizes changing privacy
settings, bypassing authentication or exposing credentials. Affected acceptance:
SF-0604-006,SF-1207-006,SF-0407-006 and the preserved source batch. Deadline:
before the next UI attempt/final gate. Safe assumption: preserve source, project
and recovery data, no unchanged retry/commit/push/install. Exact artifact and
failure-original review are in the ten-workflow integration receipt.

## OD-027 — Verification host cache eviction and retained evidence

Resolved scope, 2026-10-26: owner authorized build-cache cleanup only. With no
active app/test/build process, removed approximately 1.7 GiB from seven confirmed
regenerable directories: owner-local/experimental DerivedData Intermediates,
installed-review-runner Intermediates.noindex/SDKExplicitPrecompiledModules/
ModuleCache.noindex, and ci-ui-baseline Intermediates.noindex/ModuleCache.noindex.
All targets were inside ignored `.build/`; app products/backups, every project,
recovery candidate, result bundle and screenshot were preserved. Rebuild restores
these caches; no system service/privacy setting changed. One post-cleanup full
gate is authorized; cleanup is not proof that the OS eviction trigger is fixed.

Follow-up: one isolated retry passes 1/1, 99.566s, unchanged source. No runner
remains. Full gate is still failed and no broad retry/cleanup has been performed.

2026-10-26 full gate completed with 733 non-UI and 138 UI passes, one test runner
SIGKILL and three owner-session skips. macOS runningboard logs prove cache_delete
requested CacheDeleteAppContainerCaches termination of the active XCTest runner
at initial app readiness (02:27:30 -0400), before asset-authoring actions. No app
assertion or owner/agent cancellation caused this. Full gate remains failed.
Disk has 14 GiB free / 93% used; storage pressure as the trigger is not proved.
Retained ignored evidence occupies 22 GiB; regenerable local build data 4.3 GiB.

Recommended default: owner-authorized cleanup of only exact regenerable local
SiteForge build-cache directories after active testing ends, preserving every
project, recovery candidate, result bundle and screenshot. Alternative: owner
manages macOS storage/archives retained evidence to an owner-chosen destination.
Tradeoff: build cleanup needs rebuilding and may not prevent OS eviction; evidence
archival requires a trusted destination, and deleting retained evidence is not
assumed authorized. Do not disable cache_delete, change privacy/services or waive
the full gate. A concise owner choice was requested; no cleanup has occurred.
Affected: SF-LOCAL-BUILDER-006, SF-0801-005/006, SF-1201-004/006.
Deadline: before another broad verification attempt or installed delivery.
Safe assumption: preserve all data, finish one diagnosis-backed isolated retry,
leave the milestone IN PROGRESS and installed app unchanged.

## OD-026 — Local installed-build signature boundary

Resolved, 2026-10-26: owner explicitly allowed the existing local-only ad-hoc
signature. Use only the existing owner-local refresh workflow after genuinely
green full verification and normal Saved/Quit/source-identity checks. No Apple
certificate, Developer ID, notarization, publishing, commit or push is authorized.

The existing owner-local packaging/install workflow applies an ad-hoc signature
(`codesign --sign -`) with no certificate, Developer ID, notarization or publishing.
The current no-signing instruction may prohibit even this local step. A concise
owner clarification was requested; no signing or installation has been performed.
Recommended default: authorize only the existing local integrity signature after
the frozen full gate passes. Alternative: leave the installed build unchanged.
Tradeoff: the latter preserves the literal prohibition but delays installed
delivery; neither option changes canonical data or permits distribution signing.
Affected: SF-LOCAL-BUILDER-006 and SF-1201-004/006 local delivery evidence.
Decision deadline: before any installed refresh. Safe temporary assumption: finish
local verification only; retain the Saved owner project and existing installed app.

## OD-025 continuation — Native/XCTest discrepancy, 2026-10-25

Native comparison was performed by the agent through exact Test navigator actions;
owner action is no longer requested for that comparison. Reuse passes 1/1 and
corrected conversion passes 1/1. Conversion was an off-viewport AX query error;
bounded native scrolling fixes it without changing assertions. Ordinary native
identity differs from the earlier OwnerTesting CLI run; broader isolated-identity
parity is not inferred. Fresh full verification and installed delivery remain
pending; previous recommendations below describe the earlier handoff only.

Affected: SF-0806-003/005, SF-1201-004/006, SF-1203-003/004, SF-LOCAL-BUILDER-006.
Repository/build and 732 non-UI tests pass. UI had six passes, two assertions and
one deliberate cancellation. One diagnostic pair failed differently: Save now
succeeds but Preview discovery fails; conversion fails before editing. XCTest
loses frames/identifiers while read-only native inspection exposes the complete
shipping tree. Recordings and artifacts: latest 006 evidence. No security/privacy/
service settings changed, and no owner document was terminated.

Recommended owner action: run these through Xcode's normal Test navigator:
`SiteForgeLaunchTests/testAuroraRelatedPageReuseNativeCopyAndSafariJourney` and
`SiteForgeLaunchTests/testAuroraResponsiveContentConversionPreservesSelectionAndReflowsAcrossPresetsJourney`.
Alternative: owner-directed macOS/Xcode automation environment repair. Tradeoff:
native execution needs owner involvement; identical CLI retries add no diagnosis.
Deadline: before full acceptance or installed replacement. Safe assumption:
retain saved revision-245 website and all evidence; installed app stays unchanged,
full verification remains incomplete, and no further automated retry without new
evidence. No claim that the discrepancy exonerates every production path.

## OD-025 — Native acceptance / final collector host readiness

Current disposition: owner completed setup and the explicitly authorized
authentication retry passed. Subsequent public-control authoring runs execute
normally. The setup/authentication observations below remain historical evidence,
not an outstanding owner request. Final integrated verification remains pending
actual website acceptance; no full-pass or installed-update claim is made.

Fresh 2026-10-24 owner-completed setup supersedes the Install Required boundary:
selected `xcodebuild -checkFirstLaunchStatus` now exits 0, independently confirmed
in this task. No further request to repeat setup/authentication is warranted.
This is readiness evidence, not a new test/full-pass or installed-delivery claim.

Subsequent ONE alternate public-control owner-session UI audit builds, but its
fresh run fails before the method: testmanagerd's automation writer requires
authentication; LocalAuthentication requests Enable UI Automation and no completion
precedes the 60-second timeout. This is a fresh, separately evidenced owner
authentication boundary, not a request to repeat completed Xcode installation.
Bundle/log: ignored `.codex-loop/dark-flow-audit.xcresult` / `dark-flow-audit.log`.
Ordinary app remains running; no runner remains. Recommended default: one retry
only when the owner confirms readiness to complete macOS authentication personally.
Alternative: defer native authoring/verification without calling Dark Flow finished.
Safe assumption: preserve saved copy, original projects and recovery; no privacy,
service or authorization bypass. Affected SF-1902-004/006 and SF-0508-006;
deadline before public-control authoring/verification acceptance. No credentials
are requested in chat. Native SiteForge inspection also independently disconnects,
while Finder/Xcode native inspection works; no product cause is yet established.

Current observed boundary — 2026-10-24: supported native app inspection opened
the selected Xcode normally and found an actual **Install Required** dialog.
Its message says system-wide components must be installed to use Xcode and
manage shared resources such as simulators and connected devices. Visible
buttons: **Quit**, **Install**. Screenshot retained at ignored
`.codex-loop/xcode-readiness-20261024/install-required.png`. Dialog left open;
Install was NOT clicked. No agreement, authentication, component/platform choice,
download, installer, permission/service or global toolchain change was performed.

One concrete owner action: choose **Install** in this Xcode dialog and personally
complete Apple's ensuing setup/authentication. Credentials stay in macOS UI.
Recommended default: complete Apple's required components, then confirm the
read-only status succeeds before ONE accumulated collector retry. Alternative:
Quit/defer setup and retain incomplete verification/local delivery. Tradeoff:
system-wide installation is owner-controlled; deferral leaves required acceptance
blocked. Requirements SF-1902-004/006, SF-0201-006/008, SF-0206-006; deadline before
full-pass or installed-delivery claims. Safe assumption: preserve all work and
ordinary app/recovery; do not bypass preflight or repeat unchanged tests.
This concrete observation supersedes the earlier generic setup handoff. No
test or collector ran during inspection, and no new test/visual product evidence
is claimed. Prior focused results and fixed-template limitations remain unchanged.

Historical status, 2026-10-23 20:07: native authentication was no longer blocking.
Thirteen distinct focused UI workflows have passing results; the supported
accumulated full collector instead exits **blocked** at its mandatory Xcode
readiness check. `xcodebuild -checkFirstLaunchStatus` returns 69 without a
diagnostic. Selected Xcode is `/Applications/Xcode.app`, version 27.1/build
27A9275. This does not establish which Apple setup component is outstanding.
No current authentication/setup dialog was confirmed visible and no installer,
agreement, privacy/service or global toolchain change was performed.

Evidence: ignored `.codex-loop/full-verification/20261023-200720-8f1f5b4c/`
`state.json` / `REPORT.md`; preflight detail `xcode-first-launch-setup-required`,
exit 1, zero build/code/UI stages executed. Collector exited, no duplicate run.
Source fingerprint `d3b06b9d…`. Separately, repository/security/traceability/
architecture/evidence checks passed, with 440 bounded requirement records.

Recommended owner action: inspect Xcode's own first-launch/setup state and
personally complete any required Apple setup, agreement or device authentication.
Keep credentials exclusively in Apple's UI. Then reassess the required collector
once host readiness changes. Alternative: leave full acceptance and installed
delivery deferred. Changing or bypassing this mandatory preflight is not approved.
Affected requirements: SF-1902-004/006, SF-0201-006/008, SF-0206-006. Deadline:
before any accumulated full-pass or installed-update claim. Safe assumption:
preserve all uncommitted work and the ordinary installed app/owner recovery;
do not repeat unchanged broad tests or install over unknown owner work.

Historical status: authentication stall bypassed by the single 2026-10-23 17:19 retry;
native acceptance remains pending a concrete test-navigation correction; no waiver.

Latest observation supersedes the owner-action request below: the one authorized
retry initialized and executed the component workflow. Owner reports no prompt;
none was confirmed visible. It failed at line 5644 querying Design-only provenance
while Layout remained selected. No privacy/security change or owner authentication
action is currently requested. See the evidence's Single isolated retry section.

Affected bounded requirements: SF-1902-004/006 and pending SF-0201-006/008,
SF-0206-006. Source remains unchanged at `f601b53b…`; the existing 717 code
passes and repository checks were NOT rerun during this diagnosis.

The failed xcresult's session/daemon logs and narrow archived system-log slice
prove the boundary, before any product test method:

- 04:51:15.624: runner session initiated successfully.
- 04:51:15.625: test-daemon authorization succeeded.
- 04:51:15.656: testmanagerd requested UI Automation from Apple's writer service.
- 04:51:15.669: LocalAuthentication returned -1004, “User interaction is required.”
- 04:51:15.671: interactive device-owner authentication requested, labeled
  “Enable UI Automation”; the UI service reported showing UI without an error.
- No authentication completion is present before the runner's 60-second timeout.

This proves an incomplete authentication prerequisite, not why the user interaction
failed to complete or whether a prompt is visible now. It is not a SiteForge AX,
window, property, document or permission-dialog implementation failure. Reopening
SiteForge is NOT a demonstrated test-manager repair; the earlier suggestion is
withdrawn for this blocker. Normal saved/quit proof remains a separate future
installation safeguard.

Read-only alternatives checked: selected developer/tool/framework paths consistently
use Xcode.app; no DEVELOPER_DIR/TOOLCHAINS/SDKROOT/architecture override is inherited;
runner is universal arm64/x86_64 and the actual destination was arm64. Fresh app/
runner/provision identities and source fingerprint match. Test-manager authorization
succeeded, so an initial runner connection/authorization rejection is ruled out.
Developer mode is already enabled. Current GUI registry reports a logged-in console
session; no locked-console denial appears in the relevant trace. No unsupported
permission, signing-policy, architecture or global toolchain change is justified.

The simulator mismatch also appears in the successful 717-code run. The last
successful UI session (Xcode 27.0) completed its automation handshake in about
8 ms; the failed session uses Xcode 27.1. The warning is not proven causal to the
authentication stall, and no simulator/OS/Xcode update is prescribed. A read-only
first-launch check exits 69; pending setup is recorded, not assumed to explain
this boundary. No first-launch installer/license action was run.

One necessary owner action: be present at the Mac and complete macOS's own
“Enable UI Automation” authentication during ONE isolated pending-selector retry.
Credentials/Touch ID stay entirely in the system dialog, never in chat. Owner
readiness has been requested; no further native launch occurs before that changed
prerequisite. No privacy reset, service restart or security bypass is offered.
The alternative is to defer native acceptance and preserve all current work.
Deadline: before any changed-build native/full/installed acceptance claim.

The earlier computer-use transport limitation is separate; it does not explain
XCTest authentication. No independent control target was needed: the trace already
locates failure before project test execution, and another unattended control would
hit the same unresolved authentication gate. No additional test run, owner-data
operation, ordinary-app termination or installed update occurred during diagnosis.

Evidence and current acceptance inventory:
`evidence/SF-LOCAL-BUILDER-005-INTEGRATION.md` (Native initialization diagnosis).
Private ignored extracts: `.codex-loop/native-initialization-diagnosis-20261023/`.
Historical October 21 full gate (815) and October 23 code gate (717) remain valid
only for their respective scopes; neither is current native acceptance. Installation
remains the older 26.10.21 app; all source work stays uncommitted.

## OD-024 — Dismiss system notification covering native test controls

Status: Resolved — 2026-10-20. Owner confirmed the screen is clear, then the
unchanged pointer journey passed 1/1 in 52.649s, bundle
`focused-75b3a453-d776-44f2-8d7c-cb50f82a0b96.xcresult`. Native toolbar Undo
restored Home after target removal. Both fresh screenshots were visually
inspected; no banner covers the toolbar. No command/history changes or weaker
assertions were necessary. This is focused acceptance, not a full gate.
Historical temporary
captures are no longer available, an evidence-retention limitation only.
No further dismissal request is needed. No product waiver or privacy
change requested. The Mac is unlocked and both pending structural selectors pass
2/2. The next integrated attempt fails the compact Button/Link Undo assertion
at line 5769. Its fresh capture shows an unrelated calendar notification covering
the title-bar Undo/Redo area; the log reports a center-point fallback for Undo
at screen point (1580, 76), inside that banner. The final target remains removed.
This is not accepted as proof of a command/history defect or a passing gate.

- Evidence: `full-77de4af7-db9f-4e5c-a724-33f7a8e611e4.xcresult`, compact target
  capture `B8968276-F03D-4D09-A472-C0CF402CEFEE.png`, retained owner-locally.
- Recommended default: owner dismisses that one upper-right notification normally.
  No notification preferences, Focus settings, TCC or system services are changed.
- Alternative: owner may wait until the banner disappears and confirm it is gone.
  Changing product Undo or replacing the pointer assertion would hide the cause.
- Tradeoff: the banner obstructs genuine native input and contaminates title-bar
  screenshots; it does not require changing project/recovery data.
- Native inspection exposes only the Notification Center calendar widget, not a
  standard dismiss target for this banner. No blind cross-app click was attempted.
- Affected requirements: bounded SF-0201-006/008, SF-0702-006 and local-builder
  visual/runtime acceptance. Deadline: before the exact compact Button/Link rerun.
- Safe temporary assumption: preserve source, original Aurora and all recovery;
  no collector remains. Resume one exact selector after dismissal, then the
  accumulated gate. Phase-two production consolidation has not started.

## OD-023 — Dismiss unrelated macOS Safari-control permission request

Status: Resolved — 2026-10-18. Owner reported no prompt visible. The exact
appearance journey then passed 1/1 (37.828s), bundle
`focused-4de2a0c3-86e7-45cb-a6de-acd755018b88.xcresult`. No permission was
granted or reset by the agent. The following modal evidence is historical,
not a current blocker. No product waiver requested.
The final integrated attempt exposed six stale model/fixture expectations and
two Settings journeys. Corrected historical fixture shapes, Welcome announcement
and owner-selected Dark-default expectations pass all six focused model checks
and the grouped Settings journey. The remaining appearance journey is blocked
by a real UserNotificationCenter dialog, not an inferred product-disabled state.
Its retained recording explicitly shows “ChatGPT wants access to control Safari”
covering Settings; the failed AX path marks Application/Window Disabled.
Bundle: `focused-2e1209c7-8cce-445c-9940-443f39f64599.xcresult`.

- Recommended default: owner chooses **Don’t Allow** on that system prompt.
  Existing native accessibility/browser inspection does not need this extra
  Apple Events permission; do not grant broader access for a test.
- Alternative: owner may independently choose Allow if desired. The agent will
  not make a security/privacy permission choice or reset permissions.
- Tradeoff: dismissing the modal restores normal input; leaving it open blocks
  native UI verification. No canonical project or recovery data is implicated.
- Affected requirements: bounded SF-0206-006, SF-1203-006 and SF-LOCAL-BUILDER-001.
- Deadline: before rerunning the exact appearance journey and integrated gate.
- Safe assumption: preserve every edit and all owner data; no active test/build
  is left running, no full verification pass or completion is claimed.

## OD-022 — Unlock macOS for remaining local-builder UI acceptance

Status: Resolved normal owner unlock — 2026-10-18. No product decision or waiver.
Console was checked once as unlocked, with no stale owned runner. The Aurora
sample journey passes 1/1 (final settled capture rerun, 50.549s), legacy-history
restore/discard passes 1/1 (16.472s), and real isolated first/clean/forced-crash
startup passes 1/1 (24.468s). The ordinary app was then saved/quit normally and
safely updated; installed sample/original-reopen passes 1/1 (38.945s), followed
by installed responsive/Preview/export acceptance 1/1 (51.691s). No lock/privacy
bypass, genuine recovery deletion, or owner-app force termination occurred.
The following locked attempt is historical, not a current blocker.

Previously owner action required again — 2026-10-18. No product decision or waiver.
The new exact Aurora packaged-sample journey compiled, but its launch stalled
while read-only console inspection reported both lock indicators. The single
attempt was safely interrupted; its result records `Testing was canceled`,
zero passes. Bundle: `focused-5fd1bcb7-d14a-4029-99c8-e91a5ebb77ab.xcresult`.
No test runner remains; the ordinary Aurora app and all recovery are preserved.
Recommended default: unlock normally and keep the Mac awake for the native
sample/visual acceptance. No privacy setting changes or credentials are needed.
The following successful restart and earlier evidence remain historical.

Previously resolved owner action — 2026-10-17. No product decision or waiver.
Owner unlocked the Mac and restarted Xcode after a distinct automation-mode
initialization timeout. Both exact Preview journeys then passed 2/2 (51.205s),
including the previously blocked pointer action and actual Safari content.
Bundle: `focused-4a13268d-bc6f-4e99-96e4-f68eb103b089.xcresult`.
The following lock evidence is historical, not a current blocker.

- Context: focused native tests resumed successfully after the Xcode restart.
  Later runs lost Safari's accessibility tree and then failed before SiteForge
  activation with Running Background. Read-only IORegistry inspection confirms
  both `IOConsoleLocked = Yes` and `CGSSessionScreenIsLocked = Yes`; this is not
  an inferred product failure or a request to alter window presentation.
- Recommended default: owner unlocks the Mac normally and keeps it awake for
  the remaining exact focused UI checks. No credentials are requested.
- Alternative: defer native acceptance until the next unlocked local session.
- Tradeoff: owner presence versus waiting; the agent will not unlock the Mac,
  change lock/privacy settings, or terminate shared system services.
- Affected requirements: SF-1201-002/003/006/008, SF-0401-003/006,
  SF-0405-003/006 and SF-LOCAL-BUILDER-001 visual/native acceptance.
- Deadline: before remaining browser/authoring visuals and the integrated gate.
- Safe temporary assumption: preserve every edit, the saved ordinary Aurora
  project and genuine recovery. No commit, push, app replacement or completion
  claim. The final failed focused process exited; no test runner remains.

## OD-021 — Recover native XCTest automation availability

Status: Resolved owner action — 2026-10-15. No product requirement waiver.
The owner quit/reopened Xcode and confirmed ready. The four exact native
journeys subsequently passed 4/4 (399.845 seconds), with twelve original-size
captures reviewed. No privacy reset or shared-service termination was used.
The following records the historical failure and recovery recommendation.

- Context: the latest complete attempt passed 636 model tests and 93 UI
  journeys, recorded four concrete UI failures, then its next runner timed out
  enabling automation mode. After bounded corrections compiled, both the normal
  focused route and supported already-built route failed at the same 60-second
  initialization handshake before executing any test. Console inspection shows
  an unlocked logged-in session; no SiteForge test/app/xcodebuild process remains.
- Recommended default: owner saves any Xcode work, quits Xcode normally and
  reopens it with the Mac unlocked, then resumes the four exact focused journeys.
  This is a recovery attempt, not an assurance that restarting Xcode fixes macOS.
- Alternative: owner performs a normal system restart after saving work if the
  native Xcode route remains unavailable. Do not reset TCC or broaden permissions.
- Tradeoff: temporary interruption versus preserving system privacy and other
  applications; the agent will not terminate shared testmanagerd/WindowServer.
- Affected requirements: SF-0201-008, SF-0407-006/008, SF-0602-006/008,
  SF-0701-006/008 and SF-1201-006/008; SF-PRODUCT-UI-010 acceptance/delivery.
- Deadline: before the remaining native acceptance and authoritative full gate.
- Safe temporary assumption: retain all edits and original recovery; no commit,
  push or completion claim until focused native checks and final verification pass.

## OD-020 — Dismiss outstanding macOS test-host Documents prompt

Status: Resolved owner action — 2026-10-15.
The owner answered the original permission request with "done". The subsequent
native recording confirms that the system permission prompt is absent. No
agent changed a privacy permission; no product-policy change was requested.

- Context: the isolated test host's old raw checkout fixture read triggered a
  macOS Documents permission prompt. A process sample and TCC logs confirm the
  request. After fixtures moved into test resources/application-owned temporary
  storage, the focused model checks pass without that access. The later native
  recovery recording still shows the outstanding system prompt above the real
  reset confirmation, preventing its accessibility query. Computer Use refuses
  access to UserNotificationCenter for safety; no workaround is authorized.
- Recommended default: the owner dismisses the outstanding prompt with
  **Don't Allow**. The corrected fixture paths do not need Documents permission.
- Alternative: owner explicitly allows Documents access for that local test
  host; this grants broader access than the fixture checks now require.
- Tradeoff: denial keeps the test host narrowly scoped; allowing avoids that
  individual prompt but is unnecessary for the corrected test architecture.
- Affected requirements: focused SF-0701-006 and SF-0308-006 acceptance;
  SF-PRODUCT-UI-010 local verification/delivery. No requirement is waived.
- Deadline: before resuming the recovery UI journey and final accumulated gate.
- Safe temporary assumption: preserve all changes and genuine owner recovery;
  no commit, installation replacement or completion claim. All focused test
  runners exited; the owner's regular installed app remains untouched.

## OD-019 — Explicit migration of retained component override conflicts

Status: Approved by the owner — 2026-11-25 3:57 PM EST (recorded by Code Forge). The recommended default below is the decision. Originally opened 2026-10-13.

- Decision: keep reset, restore-original and navigation only (current behavior).
  Any future retarget/convert control requires a further owner approval of
  explicit same-type target selection, a collision policy and a
  preview/confirmation; cross-type conversion is rejected; never select by label.
- Implementation status: no change required; current shipped behavior is the decision.

- Needed by: future retargeting/conversion beyond SF-AUTHORING-120 recovery.
- Context: SF-0902-004/005 and SF-0905-003/004/005 require stable or migrated
  intent but do not define candidate eligibility, value conversion, source
  tombstones or collision resolution. Current override keys retain definition
  and typed property IDs, not a deleted binding's original source/label.
  Guessing a new source violates SF-AUTHORING-113's transition guards.
- Recommended default: retain reset/restore-original/navigation only until the
  owner approves explicit same-type target selection, collision policy and
  preview/confirmation. Reject cross-type conversion; never select by label.
- Alternatives: add versioned source tombstones for original-binding restore
  (broader persistence/transfer obligations), or approve authored mappings with
  explicit typed conversions (requires individual conversion specifications).
- Tradeoffs: conservative recovery preserves all intent and exact history but
  requires original project/history to restore a removed binding. Migration
  could improve convenience but introduces ambiguity and loss/privacy risks.
- Affected requirements: SF-0902-004/005, SF-0905-003/004/005, SF-0308-004/008.
- Decision deadline: before enabling any retarget/convert control or serialized
  migration metadata. No decision blocks the independent safe recovery slice.
- Safe temporary assumption: canonical conflicts remain serializable; explicit
  confirmed reset removes only identified authored values. Original stable IDs
  can be restored through existing Undo or original package/definition data.
  Available definitions/sources are inspectable; no automatic reassignment.

## OD-018 — Canonical ownership of supplied component slot content

Status: Approved by the owner — 2026-11-25 3:57 PM EST (recorded by Code Forge). The recommended default below is the decision. Originally opened 2026-10-13.

- Decision: instance-owned canonical child subtrees with explicit stable slot
  membership and ordered roots; supplied content replaces only that slot's
  fallback in derived projection; the definition never acquires instance-owned
  nodes; slot removal keeps supplied content as a recoverable conflict until an
  explicit migration, reset or detach; zero-or-more supplied roots and an
  authored empty state distinct from inheritance.
- Implementation status: complete in source — Code Forge batch 06 (unverified;
  Codex to build and run). Document schema 25, clipboard v6, slot rules (allowed
  top-level types, item limit) included by owner choice, Customize starts from a
  copy of the default contents. ADR-0018 amendment records it. The safe
  temporary assumption below applies to schemas 1–24 only.

- Needed by: supplied-content authoring in `SF-AUTHORING-118` under
  `SF-0902`, `SF-0903` and `SF-0905`.
- Context: §9.3 requires ordered projected content, constraints, fallback and
  stable identity but does not choose storage ownership or slot cardinality.
  ADR-0018 and the shipped canonical rules explicitly require linked instances
  to be childless; ordinary children have exactly one ordered canonical parent.
  Enabling instance children changes insertion, history, transfer, selection,
  layout and rendering boundaries and is a consequential architecture change.
- Recommended default: approve instance-owned canonical child subtrees with
  explicit stable slot membership and ordered roots, reusing the document graph
  and command kernel. Supplying content replaces only that slot's fallback in
  derived projection; the definition never acquires instance-owned nodes.
  Slot removal must retain supplied content as a recoverable conflict until an
  explicit migration/reset/detach transaction. Approve zero-or-more supplied
  roots and an authored empty state separately from inheritance.
- Alternatives: separate instance-content graphs (keeps instances childless but
  adds graph-role/persistence/navigation complexity); or retain fallback-only
  slots (safe and useful, but cannot complete supplied-content requirements).
  A serialized secondary node store in a property is not recommended because
  it duplicates the canonical graph and mutation rules.
- Tradeoffs: canonical children reuse existing ownership/history but require
  explicit projection-aware eligibility and conflict repair. Separate graphs
  isolate storage but broaden lifecycle and transfer integration.
- Affected requirements: `SF-0304-001/003/005`, `SF-0902-001`–`008`,
  `SF-0903-001`–`008`, `SF-0905-001`–`008`, and `SF-0308-003/004/005`.
- Decision deadline: before supplied-content mutations or any migration that
  makes linked instances canonical parents.
- Safe temporary assumption: SF-AUTHORING-118 exposes non-root existing
  Frame/Section/Stack/Grid definition containers as named fallback slots.
  Their current ordered childIDs remain the sole content/ownership source;
  instances inherit and inspect/edit the definition fallback. Nested slots
  and supplied-content storage are unavailable, with no fake controls or
  silent conversion. Older packages remain readable.

## OD-016 — Initial starter-template catalogue and canonical content

Status: Approved — 2026-10-05

- Needed by: the first production template/onboarding slice under `SF-0204`.
- Context: the specification requires choosing a template, editable/removable
  examples, stable template identity, migration, Preview/output behavior, and
  resettable learning state, but it does not define the initial template set or
  authorize SiteForge to invent branded page copy/assets. Those choices become
  persistent product content and cannot be inferred from competitor products.
- Approved decision: retain **Blank Site** as the neutral existing creation
  path and add exactly one local **Starter Site** template. The Starter Site
  contains exactly two ordinary pages, **Home** and **About**, with semantic
  Header/Main/Footer structure, system typography, no remote assets, explicit
  template provenance, and entirely editable/removable neutral generic copy.
  It does not present a Not Found/404 page as starter content. Existing internal
  missing-route/404 handling remains separate where the specification requires
  it.
- Alternatives: ship only Blank Site (simpler but does not satisfy “choose a
  template”); approve several vertical templates (more useful but creates a
  larger content, localization, migration, and visual-review commitment); or
  defer the entire template catalogue while keeping New Site direct.
- Tradeoffs: one curated local starter proves the canonical workflow with low
  maintenance and no licensing/network dependency, but its content establishes
  visible product direction. Multiple templates improve discovery but broaden
  quality and accessibility obligations immediately.
- Affected requirements: `SF-0204-001`–`SF-0204-008`, supporting
  `SF-0301-001/002/005`, `SF-1201-003`, and `SF-1203-002/003/004`.
- Decision deadline: before SF-AUTHORING-106 writes any canonical template
  fixture or migration.
- Implementation consequence: SF-AUTHORING-106 is unblocked. Keep New Site's
  Blank Site option unchanged and do not add branded identity, licensed
  content, remote media, or additional template/page choices.

## OD-015 — Initial structural-element defaults

Status: Approved — 2026-08-12

- Needed by: the first persisted Section, Stack, and Grid authoring slice.
- Context: `SF-0502-001` and `SF-0503-001` require explicit, versioned
  defaults that distinguish defaulted from authored values. The specification
  defines the required semantics but does not select numerical starting values
  for a Section's padding/size, a Stack's gap/padding/alignment, or a Grid's
  columns/gap/padding. These values would become canonical package data,
  migration behavior, layout results, undo/redo results, and exported-layout
  semantics, so they must not be silently invented in implementation.
- Recommended default: Section — 960 × 320 points, 48-point padding, vertical
  structural container; Stack — vertical axis, 24-point gap, 24-point padding,
  start alignment; Grid — two equal columns, 24-point gap, 24-point padding,
  row-major placement. All values would be stored as `.defaulted`, with no
  property editor in this bounded slice.
- Alternatives: compact defaults (24-point Section padding and 16-point
  Stack/Grid spacing) for denser composition; or defer concrete geometry until
  an inspector-property milestone, leaving these catalogue entries unavailable.
- Tradeoffs: the recommended values create calm, legible first results and are
  easy to explain, but they establish persistent product behavior before a
  broader layout-property editor exists. Compact values reduce whitespace but
  offer less visual separation. Deferral avoids a decision but prevents the
  requested real insertion capability.
- Approved decision: adopt the recommended defaults as the canonical v1
  structural-element baseline. Schema v4 persists them with `.defaulted`
  provenance; supported schema-v3 documents decode unchanged and re-save as
  v4 because they contain no Section, Stack, or Grid nodes. Any later schema
  reader must retain these exact values when such a node is present. ADR-0015
  records the resulting persistent boundary.
- Affected requirements: bounded evidence for `SF-0405-001`–`008`,
  `SF-0501-001`–`008`, `SF-0502-001`–`008`, and `SF-0503-001`–`008`.
- Decision deadline: before canonical schema or package migration work begins
  for `SF-AUTHORING-010`.

## OD-001 — Minimum supported macOS release and reference hardware tiers

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Support the current and previous two major macOS releases; Apple silicon is the primary reference tier.

- Needed by: Milestone 0 exit and any release-level performance claim.
- Recommended default: support the current and previous two major macOS releases, with Apple silicon as the primary reference tier.
- Safe temporary assumption: the reversible local project continues to target macOS 14.0, while evidence is labeled with the exact OS, SDK, Xcode, architecture, and hardware on which it was gathered.
- Owner decision: final supported OS range and reference hardware tiers.
- Affected requirements: `SF-0201-007`, `SF-0301-007`, `SF-1505-007`, `SF-1602-007`, `SF-1605-007`, `SF-1902-007`, and `SF-2002-003`.

## OD-002 — Persistence store and project package representation

Status: Approved — 2026-07-19

- Decision: use the deterministic versioned single-file control container defined by ADR-0001, with bounded persisted history from ADR-0003, identity-bound atomic replacement from ADR-0007, and versioned content-addressed resource storage from ADR-0012.
- Reversibility: a later package version may adopt a directory or standard archive while retaining an explicit migration reader for package v1.
- Scale boundary: package-v1 control data remains limited to 8 MiB total and 4 MiB per member. Resource-index v1 retains those limits and bounds its immutable sidecar to 2,000 resources, 16 MiB per resource, and 2 GiB total; native move/copy integration remains downstream authoring work.
- Affected requirements: `SF-0301-001`, `SF-0301-003`, `SF-0301-004`, `SF-1702-001`, `SF-1702-004`, and `SF-1702-008`.

## OD-012 — Publisher identity and bundle identifier

Status: Open

- Needed by: first distributable build
- Recommended default: use `app.siteforge.SiteForge` locally and replace it before public distribution.
- Owner decision: publisher’s legal identity, public product name, and final reverse-DNS bundle identifier.
- Safe temporary assumption: local development identifier only; do not register or publish externally.
- Affected areas: signing, entitlements, update feed, saved preferences, crash identifiers.

## OD-013 — Initial distribution trust level

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Unsigned GitHub alpha during development; Developer ID signing and notarization before public beta.

- Recommended default: GitHub-hosted unsigned alpha during development; Developer ID signing and notarization before public beta.
- Options: unsigned technical alpha, Developer ID direct distribution, Mac App Store, or both signed channels.
- Safe temporary assumption: local and GitHub prerelease artifacts only; no claim that Gatekeeper will trust them.

## OD-014 — Trusted app-owned artifact retention and reclamation

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Retain artifacts under verified app-owned directories; no automatic deletion yet.

- Needed by: before any automatic cleanup policy for retained package staging/quarantine files or recovery tombstones.
- Context: the identity-bound filesystem intentionally does not reverse a completed swap, reopen an ambiguous displaced name, or unlink a name after a raced replacement. Recovery Discard performs logical retirement through an owned tombstone. These choices preserve unknown external data at the tested seams but can leave owned artifacts for later maintenance.
- Recommended default: retain these artifacts under verified app-owned directories; expose no automatic deletion beyond the identity-bound retirement path until a maintenance operation can prove an owned trusted root and define user-visible recovery semantics.
- Alternatives: bounded age/size reclamation under a verified app-owned root; explicit user-initiated cleanup with diagnostics; or a future platform primitive that offers expected-inode conditional unlink/rename.
- Tradeoffs: automatic reclamation limits disk use but risks deleting an artifact after ownership has changed; conservative retention preserves safety but needs a size/visibility policy.
- Safe temporary assumption: logical retirement, typed retry, and retained staging/quarantine artifacts only. Do not claim universal protection against a hostile same-UID process racing the final macOS rename/unlink syscall.
- Affected requirements: `SF-0301-004`, `SF-0301-005`, `SF-0306-003`, `SF-0306-004`, `SF-1504-003`, `SF-1504-004`, `SF-1603-004`, `SF-1604-004`, and `SF-1702-004`.

## OD-017 — Signed update feed and installer ownership

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Sparkle 2 with an EdDSA-signed appcast from GitHub Releases, stable and preview feeds. Still needed from the owner before enabling Install: Developer ID team, update-signing key owner, feed URL (and OD-012).

- Needed by: enabling the SF-1507 installer handoff or publishing a production update feed.
- Recommended default: Developer ID signing and notarization with Sparkle 2,
  an EdDSA-signed appcast derived from owner-controlled GitHub Releases, stable
  and preview feeds, monotonic upgrades, and a retained last-known-good app.
- Owner decision: final publisher/bundle identity; Developer ID team; who owns
  and rotates the private update-signing key; exact GitHub repository/feed URL;
  stable/preview promotion policy; minimum supported macOS; rollback and
  emergency-revocation policy.
- Alternatives: Mac App Store delivery (store-owned update trust); a fully
  SiteForge-owned signed downloader/installer (substantially larger security
  surface); metadata-only checking with manual download (current safe state).
- Tradeoffs: Sparkle is mature and MIT-licensed but adds a binary/package
  dependency and key/appcast maintenance. A custom installer avoids that
  dependency but creates a security-critical long-term maintenance burden.
- Safe temporary assumption: public HTTPS metadata may be inspected without
  authentication; download/install remains policy-blocked and the running app
  is never replaced.
- Decision deadline: before any public beta or enabling the Install action.
- Affected requirements: `SF-1507-001`–`SF-1507-008`, plus OD-001, OD-012, and OD-013.

## OD-003 — Blank-project default page set

Status: Approved — 2026-07-19

- Needed by: before `SF-FOUNDATION-007` implementation begins.
- Recommended default: seed `Home` at `/` and `Not Found` as the designated error page at `/404`, in that navigator order, with no authored content beyond the minimum valid page roots.
- Alternatives: seed only `Home` for the smallest project; or add content-oriented pages such as `About` and `Contact`, which improves immediate discoverability but embeds product assumptions and increases deletion work for users who do not need them.
- Tradeoffs: `Home` plus `Not Found` exercises the specification's home/error-page model and provides a practical baseline without turning a blank project into a template; `Home` alone is simpler but defers the error-page path; a larger set is more instructive but less neutral.
- Affected requirements: `SF-0301-001`, `SF-0301-002`, `SF-0301-005`, `SF-0301-008`, `SF-0303-001`, `SF-0303-003`, `SF-0303-005`, `SF-0303-006`, and `SF-0303-008`.
- Decision deadline: before the first code or migration fixture for `SF-FOUNDATION-007`; changing the set after persisted projects exist requires an explicit migration/default-provenance policy.
- Approved decision: seed `Home` at `/`, followed by `Not Found` at `/404`; assign the home and not-found roles respectively; give each page only one minimum valid root node; add no sample text, sections, or template content.
- Implementation consequence: blank-project creation is a single clean baseline with explicit blank-default provenance. Template creation remains a separate provenance path. Schema-v1 empty/rootless documents receive deterministic minimum identities during compatibility migration.

## OD-004 — Layout engine implementation versus embedding an existing standards engine

Status: Approved — 2026-07-21

- Decision: use a SiteForge-owned, typed, deterministic, UI-independent layout engine for canonical authoring computation. Generate HTML/CSS through an adapter and use WebKit only as an isolated preview/export runtime and standards oracle.
- Evidence: the optimized runway subset produced deterministic results at 100 and 10,000 nodes, rejected invalid, unsupported, cancelled, and stale work, and matched exported WebKit geometry on the retained responsive and complete fixtures. Methodology and raw measurements are retained in `docs/evidence/authoring-engine-runway/`.
- Reversibility: the engine and export adapter are protocol boundaries. A versioned embedded alternative may replace or supplement a subset only with equivalent deterministic migration, cancellation, identity, accessibility, and parity evidence.
- Revisit triggers: unsupported text shaping, grid, intrinsic sizing, or international-layout behavior cannot meet the declared parity tolerance; an owner-approved performance budget is missed; or maintaining the owned subset exceeds the cost of a bounded embedded alternative.
- Architecture record: ADR-0013.
- Affected requirements: `SF-0501-001` through `SF-0501-008`, `SF-1901-001` through `SF-1901-008`, and `SF-1903-001` through `SF-1903-008`.

## OD-011 — Canvas technology split among SwiftUI, AppKit, Core Animation, and Metal

Status: Approved — 2026-07-21

- Decision: retain SwiftUI for workspace chrome; use a dedicated AppKit viewport for native input, focus, accessibility, coordinate ownership, hit testing, and invalidation; use bounded Core Animation tiles/surfaces and overlay layers for composition. Do not require a layer per object. Keep Metal behind an optional renderer boundary rather than adopting it initially.
- Evidence: the retained 10,000-object run showed fast AppKit dirty-region and Core Animation incremental work, while every full-render alternative crossed or approached the reference frame interval and SwiftUI Canvas rerasterized after a one-object change. The Metal probe intentionally measured only buffer/command overhead and is not treated as end-to-end renderer proof.
- Reversibility: typed immutable scene snapshots isolate the viewport, renderer, overlays, hit testing, and accessibility. Metal can replace tile rasterization without changing canonical or interaction semantics when production evidence justifies it.
- Revisit triggers: production display-link traces miss an owner-approved budget; tile/cache memory exceeds its bound; required effects cannot be expressed efficiently; or framework improvements provide equivalent incremental, input, accessibility, material, and stress evidence.
- Architecture record: ADR-0014.
- Affected requirements: `SF-0401-001` through `SF-0401-008`, `SF-0407-001` through `SF-0407-008`, `SF-1901-001` through `SF-1901-008`, and `SF-1903-001` through `SF-1903-008`.

## OD-035 — CMS collections, editor and dynamic pages

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: collections and the Collections editor (SF-1001, SF-1002) complete in source, not verified (Code Forge batch D02, 2026-11-26, ADR-0071); template pages and bindings (SF-1003) complete in source, not verified: detail pages (batch D03) and list pages with filter, order, limit and pagination (batch D04), ADR-0072. Lane R review (RD, 2026-11-26): list-page test paths corrected (`../../` from `blog/page/2.html`); Collections editor validates once per pane and field rows name their field for VoiceOver. Still unverified.

- Affected requirements: SF-1001, SF-1002, SF-1003.
- Recommended default: Local, project-stored collections (typed fields: text, rich text, number, date, image, reference), a collection editor window, and template pages that generate one static page per item at export. No server; content lives in the project package.
- Alternative: Connected CMS services behind adapters (SF-1005) first; or no CMS until after release.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-036 — Expression language

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: language, type checking and storage record complete in source, not verified (Code Forge batch D01, 2026-11-26, ADR-0070); authoring UI and build output arrive with template bindings (batch D03).

- Affected requirements: SF-1004.
- Recommended default: A small, total, side-effect-free expression language (field access, string/number/date formatting, comparison, conditional) evaluated at build time only, with typed validation and no loops or user functions.
- Alternative: Reuse a JavaScript subset at runtime. Rejected for now: unbounded execution and a security boundary for authored code.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-037 — Data sources and connectors

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: not started; each needs its own planned batch before code. Lane R review (RD, 2026-11-26): local CSV/JSON import engine (SF-1005, files only) complete in source, not verified (Code Forge batch D05, ADR-0073, 2 tests); the Import tab of the Collections editor is not built; connectors stay deferred. Lane Q10 (2026-12-01): import read bounded by bytes read (`CollectionImport.readBounded`). Still unverified.

- Affected requirements: SF-1005.
- Recommended default: Defer: only local collections and file import (CSV/JSON) until a connector permission model and credential storage design is approved.
- Alternative: An adapter API with OAuth connectors from the start.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-038 — Localization of authored sites

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: parts 1–4 written (4c without a right-to-left default language), unverified — batch E02 (ADR-0080): language model, rules, resolution and the `setLocalization` command; batch E03 (ADR-0081): per-node text, alternative-text and image translations, resolution through fallbacks, the missing-translation report, and language changes that drop or swap translations in the same undoable edit; batch E04 (ADR-0082): export writes one tree per language (`/<code>/`) with translations or fallbacks, `lang`/`dir`, hreflang alternates with x-default, every language in the sitemap, translated images, and missing-translation warnings before export; batch E05 (ADR-0083): File > Languages… sheet behind the `localization.site-languages` flag — add, name, remove, order fallbacks, direction, make default, turn languages on/off as one undoable edit, with the number of translations removed shown before Apply and the missing-translation summary; batch E06 (ADR-0084): the Inspector's Translations section — pick a language, see which rule chose each value, translate or clear text, alternative text and images as one undoable edit each, the element's missing translations per language, right-to-left typing; batch E07 (ADR-0085): the canvas and Local Preview show a chosen language exactly as export writes it (view state only, never saved or undone), with a Canvas Language bar, missing-translation count, canvas text editing refused with a recovery, and the Inspector following the shown language; batch E08 (ADR-0086): a shown right-to-left language mirrors the canvas layout the way `dir="rtl"` does in export (laid-out children run from the right, absolutely placed children keep their offset), also in Local Preview, with moving and resizing refused while it is shown. Website Preview opens the shown language's address (ADR-0087, `SiteLanguageOutput.previewPath`; confirmed by lane Q12 2026-12-01). A right-to-left default language is mirrored on the canvas and can be edited there (OD-090 part 1b, lane E1U 2026-12-01, unverified). Not built: right alignment of text without authored typography (OD-090 part 3). Lane Q10 (2026-12-01): item pages inside a language's address are reported (`.languageRouteCollision`; also in Check Website, lane PB-PBO, and the Languages sheet, lane QU). Still unverified. Lane R review (RE, 2026-11-26): duplicate comparison entry removed, Make Default + Remove of the old default in one edit, translated images carried and remapped by copy/paste, mirrored-canvas clicks announce only on the selection, Languages pickers labelled; remaining gaps in docs/reviews/LANE-RE-review-2026-11-26.md. Still unverified.

- Affected requirements: SF-1007, SF-1506.
- Recommended default: Per-project locales with a default; translatable text and media stored per locale on the node; per-locale routes (/fr/…); export writes one tree per locale with hreflang. App UI localization stays English-only until release.
- Alternative: Separate projects per locale (no shared structure).
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-039 — Interactions, runtime state and overlays

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: complete in source for the approved first slice, not verified (Code Forge lane C batches C02 and C03, 2026-11-26, ADR-0061, ADR-0062): event graph with the fixed action set and generated runtime (SF-1101); page variables, visibility conditions and modal/popover/menu overlays (SF-1105, SF-1106). Not in this slice: session/persistent/URL variables, trigger-relative overlay positioning. Lane R review (RC, 2026-11-26, ADR-0064): hidden rule on every page with the runtime; overlays ignore visibility conditions and Show/Hide go through the overlay stack; a condition decides the first render; new warnings `overlay-condition-ignored` and `interaction-container-flat`; static-layout container support open. Still unverified.

- Affected requirements: SF-1101, SF-1105, SF-1106.
- Recommended default: A declarative event graph (trigger → action list) with a fixed action set (show/hide, toggle class/state, open/close overlay, scroll to, navigate), bounded runtime variables (boolean/number/string), compiled to a small generated runtime script; overlays and menus built on it.
- Alternative: Allow authored JavaScript handlers (needs SF-1107 sandbox decision first).
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-040 — Animation, transitions and scroll effects

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: complete in source for the approved first slice, not verified (Code Forge lane C batch C01, 2026-11-26, ADR-0060): state-change transitions and reveal on scroll with reduced-motion fallbacks; no timeline editor, parallax or scroll-progress effects.

- Affected requirements: SF-1103, SF-1104.
- Recommended default: CSS-first: transitions and keyframe animations on state changes and viewport-entry triggers, honoring prefers-reduced-motion; no timeline editor in the first slice.
- Alternative: A full timeline editor with JS-driven animation.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-041 — Custom code boundaries

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: complete in source, not verified (Code Forge batch 17, 2026-11-26, ADR-0037).

- Affected requirements: SF-1107.
- Recommended default: Allow page- and site-level custom head/body HTML and CSS only, clearly marked as unvalidated, excluded from Preview by default and shown with a warning; no authored JavaScript execution in the editor.
- Alternative: Sandboxed authored JavaScript in Preview.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-042 — JavaScript bundling, export targets and publishing

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: zip export adapter complete in source, not verified (Code Forge batch 15, 2026-11-26, ADR-0035). Still open: one hashed runtime script file (separate batch); publishing deferred. Lane H (static output depth): H01 Static Release CSS optimizer and size report complete in source, not verified (2026-11-26, ADR-0120, SF-1204). H02 integrity manifest, cache policy, output reference audit, oversized and unused-asset findings complete in source, not verified (ADR-0121, SF-1206). H03 build settings (saved in project preferences), per-file build report, budget and release-policy findings with one-step repairs complete in source, not verified (ADR-0122, SF-1208/SF-1211); default budgets and policy pending OD-120. Lane R review (RH, 2026-11-26): H01–H03 reviewed against declarations; nested-page video posters start at the page's folder; Settings › Project Reset keeps build settings; Check Website shows findings before the reports and build settings; repair buttons keyboard-reachable. Still unverified.

- Affected requirements: SF-1205, SF-1209, SF-1210.
- Recommended default: Keep static export only: generated runtime JS emitted as one hashed file; export adapters for a plain folder and a zip; publishing (domains, hosting, rollback) deferred until a hosting provider and credential model are chosen.
- Alternative: Build in a hosted publishing service with domains and rollback.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-043 — Local versioning, comparison and collaboration

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: partial in source, not verified (Code Forge batch 18 part 1, 2026-11-26, ADR-0038): named snapshot storage in the project file and create/rename/delete/restore in the document lifecycle; Snapshots sheet (File > Snapshots…, flag `versions.named-snapshots`, lane E batch E01, ADR-0039) in source, not verified; comparison (SF-1306): structural snapshot/current-document comparison with filters and an exported report in a Compare Versions sheet (lane A batch A02, ADR-0040), not verified; rendered/visual comparison not built; SF-1302–SF-1305 deferred. Lane R review (RA, 2026-11-26): comparison names build settings on their own and never shows two different versions as identical; the comparison run passes only Sendable values to the main actor. Still unverified.

- Affected requirements: SF-1301, SF-1306, SF-1302–SF-1305.
- Recommended default: Local snapshots stored beside the project (named, timestamped, bounded count) with restore and a structural/visual diff between two snapshots; real-time collaboration, comments, roles and merge deferred to a later milestone with its own architecture review.
- Alternative: Build on Git or a sync service now.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-044 — Plugins

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: not started; each needs its own planned batch before code.

- Affected requirements: SF-1401–SF-1406.
- Recommended default: Defer until after release; when started, run plugins out of process with a declared-permission manifest, a versioned document API that goes through the command kernel, and no network by default.
- Alternative: In-process Swift plugins (rejected: crashes and full document access).
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-045 — Video, audio, SVG and fonts

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: SF-0804 SVG complete in source, not verified (Code Forge batches B01 and B04, 2026-11-26, ADR-0050); SF-0805 fonts complete in source, not verified (Code Forge batches B02 and B04, 2026-11-26, ADR-0051); SF-0803 video/audio complete in source, not verified (Code Forge batch F01, 2026-11-26, ADR-0100; files limited to 16 MB, see OD-100). Lane R review (RB, 2026-11-26): playback edits validated before commit, new-project resources check fonts and media, Video & Audio… in the Site menu, media diagnostic records. Still unverified. Lane Q08 2026-12-01: unavailable originals named, pre-read size check for images and fonts, SVG `image-set()` removed, clipboard SVG must be canonical sanitized; lane PB-PBO: an intact SVG cleaned by an older rule is reported `asset-svg-outdated` with a re-import repair; GIF output per OD-158. Still unverified.

- Affected requirements: SF-0803, SF-0804, SF-0805.
- Recommended default: Video/audio as local assets with poster image and native controls (no transcoding); SVG imported as a sanitized asset (scripts, external references and event attributes removed) rendered as an image; fonts: project-embedded WOFF2/TTF with license note and system-font fallback stacks.
- Alternative: Inline editable SVG vectors and a font service.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-046 — Shared component libraries

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: partial in source, not verified (Code Forge lane A batch A03, 2026-11-26, ADR-0041): exported versioned library files of component definitions and color tokens, import as a read-only copy, reviewed update with comparison, detach; images, fonts, nested library dependencies and live linking not built. Lane R review (RA, 2026-11-26): an update's record keeps every identity its versions delivered, so Undo of an update shows the earlier version and keeps it read-only; library row buttons name their library for VoiceOver. Still unverified. Lane Q04 (2026-12-01): damaged, unsupported or foreign library records keep every definition and token protected until Remove All Library Records (audit finding 5); lane QU announces the damage on open; snapshot restore stays refused meanwhile (OD-179). Images and fonts in library files: OD-050 (c). Still unverified.

- Affected requirements: SF-0906.
- Recommended default: A library is an exported, versioned package of component definitions and tokens that other projects import as a read-only copy with update/compare; no live linking across projects in the first slice.
- Alternative: Live linked libraries across projects.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-047 — Feature flags

Status: Approved by the owner — 2026-11-26 1:30 PM EST (recorded by Code Forge). The recommended default is the decision. Implementation status: complete in source, not verified (Code Forge batch 16, 2026-11-26, ADR-0036).

- Affected requirements: SF-1803.
- Recommended default: Compile-time and launch-argument flags only (existing DebugTestComposition pattern), documented per flag with an owner and removal date; no remote experimentation.
- Alternative: A remote flag service.
- Tradeoff: building it adds a subsystem, schema and test surface that Codex must verify; deferring keeps these requirements without tracked evidence.
- Safe temporary assumption: the capability is absent; no partial UI or storage exists for it.

## OD-070 — Runtime variable scopes beyond the page

Status: Open — raised by Code Forge lane C, 2026-11-26. Implementation status: not started (waiting for this decision).

- Affected requirements: SF-1106 (session, persistent and URL-derived state; "persistence is consent-aware").
- Context: OD-039 approved bounded page variables; they are built (ADR-0062) and reset on every page load, so nothing is stored. SF-1106 also lists session, persistent and URL-derived state, and requires consent-aware persistence. The spec and OD-039 do not say how consent works.
- Recommended default: add a per-variable scope of Page (today), Session (kept in `sessionStorage` for the tab, no consent prompt because it ends with the tab) or URL parameter (read once from `?name=` at load, typed and validated, never written back). No persistent (`localStorage` or cookie) scope until SiteForge has a site-wide consent setting.
- Alternative: also offer Persistent with a built-in consent banner generated into the site.
- Tradeoff: session and URL scopes cover filters, tabs and deep links with no privacy prompt; persistent state needs a consent design and legal review first.
- Safe temporary assumption: page scope only; no storage.

## OD-071 — Later motion slices: timeline, parallax and scroll progress

Status: Open — raised by Code Forge lane C, 2026-11-26. Implementation status: not started (waiting for this decision).

- Affected requirements: SF-1103 (timeline, tracks, keyframes, preview and scrub, reusable transitions), SF-1104 (scroll progress, parallax, sticky coordination, pinning).
- Context: OD-040's first slice (CSS transitions and reveal on scroll with reduced-motion fallbacks) is built (ADR-0060). OD-040 says "no timeline editor in the first slice" and does not say whether later slices are wanted.
- Recommended default: next build reusable named transitions (a project list the Motion section picks from) and CSS scroll-progress effects (`animation-timeline: view()` with a static fallback, parallax as a bounded translate only, never pinning), all behind reduced motion. Keep a keyframe timeline editor and pinning out of scope.
- Alternative: build the full timeline editor with JavaScript-driven animation and pinning.
- Tradeoff: the recommended slice is CSS-only and stays layout-stable; a timeline editor is a large UI and test surface, and pinning risks trapping scroll (SF-1104 invariant).
- Safe temporary assumption: only the first slice exists.

## OD-100 — Video and audio files larger than 16 MB

Status: Approved by the owner — 2026-11-26 8:17 PM EST (recommended default; recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md`). Implementation status: Built (lane F01 / V08, unverified); files over 16 MB are refused with a plain message (ADR-0100).

- Affected requirements: SF-0803-004, SF-0803-007.
- Context: OD-045 says video/audio are local assets with no transcoding. Project resources are kept in memory and in the package with a 16 MB per-file limit (`ImageAsset.maximumResourceBytes`), which is small for video.
- Recommended default: keep 16 MB per file for now and tell the author to export a smaller file; revisit with a streamed, file-backed resource store before raising the limit.
- Alternative: raise the media limit (for example to 200 MB) now and keep large files beside the project instead of in memory.
- Tradeoff: the default needs no new storage code and stays safe for memory and save time; larger files need streamed import, save and export paths plus new tests.
- Safe temporary assumption: 16 MB per file.

## OD-120 — Default build budgets and release policy

Status: Open — raised by Code Forge lane H, 2026-11-26. Implementation status: the recommended default is in use as the safe temporary assumption (H03, ADR-0122); each value is one constant in `BuildProfileSettings` / `BuildSettingsResolver`.

- Affected requirements: SF-1208-001, SF-1208-003, SF-1211-003.
- Context: SF-1211 needs bundle budgets and a release policy that decides whether warnings block writing. Projects that save no build settings follow SiteForge defaults, and the defaults decide which existing sites now see budget warnings.
- Recommended default: page budget 256 KB per generated HTML file, asset budget 5 MB per file under `assets/`, site budget 50 MB for all written files; release policy "Block on errors only" (warnings never stop writing unless a project chooses "Block Static Release on warnings").
- Alternative: no budgets by default (0 = no limit) and/or "Block Static Release on warnings" as the default policy.
- Tradeoff: the default flags heavy pages and files without blocking anyone; no-budget defaults hide size problems, and a blocking default would stop builds that write today.
- Safe temporary assumption: the recommended default.

## OD-050 — Later versioning and library slices: automatic snapshots, rendered comparison, resources in libraries

Status: Approved by the owner — 2026-11-26 8:00 PM EST (recommended default); design choices D1 A, D4 A, D5 A and D6 A approved 2026-12-01 3:47 PM EST (recommended). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V07-review-2026-11-26.md`. Implementation status: (a) automatic snapshots and (b) rendered comparison built Dec 1 by lane E1S (ADR-0169; File menu and Quick Open entries by lane F2); (c) component library file version 2 core (images and project fonts) built Dec 1 by lane E3M, library-sheet listing by lane E3U, identity-conflict refusal R12-F1 applied by lane QM — all unverified until Codex builds and tests on the Mac (rendered comparison needs WebKit on the Mac). Not built: read-only protection of library-owned images/fonts (library index v2), outside reusable styles in libraries, "From <library>" badges, update releasing assets a new version dropped, a `components.library-resources` flag (review R12-F6).

- Affected requirements: SF-1301-004 (automatic checkpoints and pruning), SF-1306 (rendered comparison mode), SF-0906 (resources and styles in libraries).
- Context: OD-043 approved named snapshots and a structural/visual diff; the structural diff is built (ADR-0040, ADR-0042). OD-046 approved definitions and tokens only; components using images, video/audio, translations, project fonts, page links or outside reusable styles were refused by name.
- Recommended default (the decision): (a) automatic snapshots off by default, one per save at most every 30 minutes, at most 5 kept and pruned oldest first, never counting toward the 10 named snapshots; (b) a rendered comparison of one page of both versions with the Local Preview renderer at a chosen breakpoint width and language, side by side and as a difference overlay with a stated 1% pixel tolerance, built and verified on a Mac; (c) library files version 2 carrying the images and fonts their components use (size-limited), imported as read-only copies with identity-conflict refusal; video/audio and translations stay refused.
- Dec 1 choices (3:47 PM EST): D1 A — the automatic-snapshot setting is per project; D4 A — a carried font's licence keeps web-embedding-allowed + unconfirmed, Editing-only fonts are refused; D5 A — a same-name face from a different file is refused; D6 A — limits 16 MiB per library file, 4 MiB per resource, 64 resources; library file version 2 is written only when resources are carried (version 1 otherwise).
- Alternative: keep the current slices (named snapshots, structural diff, definitions and tokens only).
- Tradeoff: each part adds storage, rendering and test surface that Codex must verify.
- Open for Codex/owner: reuse an existing identical asset on library import instead of refusing (R12-F1 design part); misleading message when an update replaced a carried file under the same identity (R12-F4).

## OD-060 — WOFF2 fonts that Core Text can't read

Status: Approved by the owner — 2026-11-26 8:00 PM EST (recommended default). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V08-review-2026-11-26.md`. Implementation status: Built (lane V08, unverified): the specific refusal is the shipped behavior.

- Affected requirements: SF-0805-002/003/004/007.
- Context: OD-045 approves WOFF2/TTF project fonts; import reads family, weight, style and embedding rights through Core Text. When Core Text can't read a WOFF2 file whose header is intact, SiteForge can't check those facts.
- Recommended default (the decision): keep refusing such files with the specific "unreadable-woff2" message (import the TrueType version or export the WOFF2 again).
- Alternatives: import with guessed facts (family from the file name, 400 normal, rights not confirmed); or add a WOFF2 decoder to read the OS/2 and name tables.
- Tradeoff: guessed facts can export a damaged file or a wrong weight unnoticed; a decoder adds code and attack surface.
- Safe temporary assumption: refuse (current behavior).

## OD-080 — CMS scope after local collections and file import

Status: Approved by the owner — 2026-11-26 8:04 PM EST (recommended default); parts A and B confirmed and part B designed 2026-12-01 3:47 PM EST (recommended: B-1 a, B-2 a, B-3 a, B-4 a); part C deferred. Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md`, `LANE-V10-review-2026-11-26.md` and `_quick-scratch/handoff/phaseE/E2.md`. Implementation status: Part A built Dec 1 by lane E1D (collection CSV/JSON export `CollectionExport.swift`, binding display model `CollectionBindingDisplays`, import/export UI-test hooks; export UI, canvas binding chips and the import UI journey applied by lane E1U), field defaults live at document schema 29 (lane E2M) with the Collections › Fields default editor and Inspector "Value from collection" (lane E2U). Part B built Dec 1 by lane E3M (`CollectionItem.translations`, schema 29) with the Items-pane language editing UI by lane E3U. All unverified until Codex builds and tests on the Mac. Part C: not built (deferred by decision).

- Affected requirements: SF-1001-003, SF-1002-003, SF-1003-006, SF-1005, SF-1001-006/SF-1002-006/SF-1005-006 (UI tests).
- Part A (approved): CSV/JSON export of a collection from the Import & Export tab, the mirror of import (round trip tested); an optional default value per field (`CollectionField.defaultValue`, copy-on-create; stored from document schema 29 — the Nov 26 text said schema 27, superseded by the 3:47 PM schema rule, see OD-185); binding display on the canvas and in the Inspector; a test-only hook that hands the Collections editor a fixture file.
- Part B (approved 2026-12-01 3:47 PM EST): per-item translations stored in `CollectionItem.translations` (B-1 a); text and rich text fields only (B-2 a); lists filter, order and paginate on default-language values and show translated values (B-3 a); import/export of the default language only in v1 (B-4 a).
- Part C (as decided 2026-12-01 3:47 PM EST): publish scheduling and authors stay deferred; authors are modelled as an ordinary reference field to an "Authors" collection (works today without code).
- Alternative: keep the CMS at OD-035/OD-037 scope for the first release.
- Tradeoff: each item adds schema/UI/test surface Codex must verify; deferring leaves the listed requirements Partial.
- CSV formula risk of the export: OD-190, approved 9:35 PM EST (round trip kept, warning sentence in the Export group; lane QZ); deleting the item a reference default points to fails Apply generically (R8-F7, design-level).

## OD-090 — Site languages: mirrored editing, more translatable values, logical alignment

Status: Approved by the owner — 2026-11-26 8:16 PM EST (recommended default); part 1b choices D-090-a A, D-090-b A, D-090-c A and the part 2 storage form approved 2026-12-01 3:47 PM EST (recommended). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md`, `LANE-V11-review-2026-11-26.md` and `_quick-scratch/handoff/phaseE/E2.md` §1.5. Implementation status: Part 1 first half built Nov 26 (lane V11, unverified). Part 1b built Dec 1 by lane E1U: moving/resizing on the mirrored canvas map through `RightToLeftTransformMapping` (shown right-to-left translations too, D-090-a A); Mirror Layout is on at every open for a right-to-left default and off per window (D-090-b A); inline text editing while mirrored with exported alignment and right-to-left base direction (D-090-c A). Part 2, as decided 2026-12-01 3:47 PM EST — page name/title/description translations stored as `locale.translation.v1.<id>.page.*` on the page root — built Dec 1 by lane E3M (model, schema 29) and lane E3U (Page scope fields); routes are not translated. The other half of the Nov 26 part 2, translations of component-instance text overrides (`locale.translation.v1.<id>.override.<property>`), is NOT built: the `override.` scope is reserved and refused (OD-142 decision, 3:47 PM). Part 3 (logical `start`/`end` text alignment in export): not built. Everything built is unverified until Codex builds and tests on the Mac.

- Affected requirements: SF-1007-002, SF-1007-007, SF-1506-002, SF-1506-003.
- Recommended default (the decision, Nov 26): (1) keep moving and resizing refused while the canvas is mirrored until Codex verifies the mirrored geometry, then map pointer deltas through the mirrored layout and mirror a right-to-left default by default; (2) translate component instance text overrides and page titles/descriptions; (3) export `leading`/`trailing` text alignment as CSS `start`/`end`.
- Overlap: collection item values stay under OD-080 part B; variant overrides stay under OD-142.
- Alternative: keep authoring left to right only and rely on export for right-to-left review.
- Tradeoff: (1)–(3) touch transforms, schema-adjacent keys and every exported stylesheet, which Codex must verify.
- Per-language page title/description are edited in Website Settings (OD-189, approved 9:35 PM EST, review R13-F4; lane QZ). Open: E4 step 0 mirrored-geometry gate and the manual RTL checks in `LANE-PE-E1U-2026-12-01.md`.

## OD-091 — Site date and number formatting per language

Status: Approved in principle by the owner — 2026-11-26 8:16 PM EST; design approved 2026-12-01 3:47 PM EST (recommended: D1 a, D2 a, D3 a, D4 a). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `_quick-scratch/handoff/phaseE/E2.md` §2. Implementation status: Built Dec 1 by lane E3M (`SiteForge/SiteValueFormatting.swift`, ADR-0167, no schema change; 32-language table) with the Languages-sheet sample line and the expression formatting note by lane E3U; unverified until Codex builds and tests on the Mac. Open: verify the table against the pinned CLDR 44 (review R12-F8, e.g. bare `pt`); canvas template previews and the Collections editor preview keep English formats.

- Affected requirements: SF-1506-002, SF-1003 (expression output), SF-1007.
- Decision: D1 a — F1, automatic from each language's code with a built-in deterministic table, no setting and no schema change; D2 a — `formatDate` short/medium/long/dayMonthYear, the decimal mark of `format()`, and a new `formatNumber()` with grouping, while plain numbers and `text(number)` stay machine form; D3 a — Western digits 0–9 in every language for v1; D4 a — about 30 seed languages with language-only fallback, English otherwise with a Check Website note.
- Alternatives: a site switch (F2) or per-language authored formats (F3); Foundation/ICU at export time (breaks byte-identical exports across macOS versions).
- Tradeoff: the built-in table keeps output deterministic; it must be maintained by hand against CLDR.

## OD-101 — Project file retention and compaction (images, fonts, media)

Status: Approved by the owner — 2026-11-26 8:00 PM EST (recommended default). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V08-review-2026-11-26.md`. Implementation status: Built (current behavior, unverified): project files nothing uses are never removed automatically; images, fonts and media share the 2,000-file limit. An explicit Compact Project command is not built.

- Affected requirements: SF-0803-004/005, SF-0804-005, SF-0805-005, SF-0807, SF-1301.
- Recommended default (the decision): keep never-pruning so Undo, saved history and snapshots stay exact; later add an explicit, undo-safe "Compact Project" that removes only resources no document state, retained history entry or snapshot references.
- Alternatives: automatic save-time compaction; separate caps per kind.
- Safe temporary assumption: never prune (current behavior).

## OD-121 — Browser targets for Check Website's browser support report

Status: Approved by the owner — 2026-11-26 8:00 PM EST (recommended default). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V12-review-2026-11-26.md`. Implementation status: Built (lane V12, ADR-0123, unverified): the browser support table uses these targets.

- Affected requirements: SF-1211-003, SF-1208-003, SF-1205.
- Decision: grade generated output for Safari 17, Chrome 120, Edge 120 and Firefox 121; every feature SiteForge uses keeps a written fallback, so older targets degrade visibly and never break. Targets are app constants, not project settings.
- Alternative: per-project targets or a rolling "last two years" baseline.
- Tradeoff: fixed targets need no schema or UI and keep reports comparable.

## OD-122 — Authored CSS-rule model and "which rule wins" view (SF-1204)

Status: Approved by the owner — 2026-11-26 8:00 PM EST (recommended default: defer). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V12-review-2026-11-26.md` (number assigned by lane QD as the owner log asked: "OD-122 unless taken"). Implementation status: Deferred by approved decision; not built.

- Affected requirements: SF-1204-001/002/003.
- Context: an authored CSS-rule model and an Inspector view of which rule wins are outside OD-042 (static export only).
- Decision: keep CSS generated-only for now and expose `StaticCSSOptimizer.trace` in a later Inspector item.
- Safe temporary assumption: generated CSS only.

## OD-123 — Authored runtime modules and runtime provenance in Check Website

Status: Approved by the owner — 2026-11-26 8:34 PM EST (recommended default). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V12b-review-2026-11-26.md`. Implementation status: Built (lane V12b, ADR-0124, unverified). Lane Q11 (2026-12-01) added Static Release browser parity cases.

- Affected requirements: SF-1205-001, SF-1205-002, SF-1205-003, SF-1205-008.
- Decision: the runtime stays generated-only (menus, Flow, motion, interactions) in one content-hashed file per site in Static Release; authors add their own scripts through Custom Code (SF-1107); Check Website shows the bundle in Output files and Profile comparison; no source maps.
- Alternative: an authored module model, a per-page runtime parts list and source maps.
- Tradeoff: the alternative adds a canonical model, schema change, UI and security review of author code.

## OD-130 — External markup and asset import (SF-0309 importer)

Status: Approved by the owner — 2026-11-26 8:06 PM EST (recommended default); D7 A, D8 A and D9 A approved 2026-12-01 3:47 PM EST (recommended). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V13-review-2026-11-26.md`. Implementation status: Staged File › Import Assets… built Dec 1 by lane E1S (ADR-0170), reachable from the File menu and Quick Open through the command registry by lane F2 (it had no caller before, review R9-F5), "Import N Assets" undo name by lane E3M, folder-name fix by lane F1 (R2-F9); unverified until Codex builds and tests on the Mac. HTML/CSS markup import: deferred by decision, not built.

- Affected requirements: SF-0309-001, SF-0309-002, SF-0309-006, SF-0309-007.
- Decision: a first importer for images, fonts and media only (already canonical asset kinds), staged in a preview sheet and committed as one undoable transaction; HTML/CSS markup import deferred.
- Dec 1 choices: D7 A — files and folders; an image subfolder becomes an asset folder; D8 A — keep the per-kind immediate imports; D9 A — no shortcut until the command registry.
- Alternative: include a static HTML/CSS importer mapping a supported subset to frames, text and styles.
- Tradeoff: assets-only ships safely on today's model; markup import needs mapping rules and fidelity limits.

## OD-141 — Nested override paths and slot filling of inner instances (SF-0905, SF-0903)

Status: Approved by the owner — 2026-11-26 7:40 PM EST (recommended default); design approved 2026-12-01 3:47 PM EST (recommended). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V02-review-2026-11-26.md`. Implementation status: Model built Dec 1 by lane E2M (`SiteForge/ComponentOverridePaths.swift`, ADR-0168, document schema 29, clipboard v9); Inspector breadcrumb (Properties › Component › Inner Components) and Layers rows for text and visibility values by lane E2U; path media values count as asset uses and Detach refuses while a path's first step is missing (lane F1, reviews R10-F4/F5). All unverified until Codex builds and tests on the Mac. Not built: choice, media, action and variant values from the UI, path slot supply, canvas drill-in.

- Affected requirements: SF-0905-001/003/004/005, SF-0903-002/003, SF-0901-003, SF-0308-003/004.
- Decision: an override path is the ordered list of stable instance node IDs from the outer definition down to the inner instance (at most `CanonicalComponentGraph.maximumNestingDepth` − 1 steps), stored on the page copy as `component.path.v1.<path>.<typed property key>`; the deepest authored value wins (page path value, then the value authored inside the outer definition, then the inner default); a path that stops resolving becomes the existing retained conflict (OD-019); slot markers and membership of inner instances use the same path.
- Dec 1 design choices: path keys on any copy, including copies inside definitions; the inner variant choice is set through a path now; Inspector breadcrumb and Layers now, canvas drill-in later.
- Alternatives: keep one level; or promotion (the outer definition re-exposes chosen inner properties).
- Tradeoff: paths give full control but add a key format, migration and transfer remapping for every copy path.

## OD-142 — Translating a component variant's own text (SF-0904 × SF-1007)

Status: Approved by the owner — 2026-11-26 8:00 PM EST (recommended default); key form approved 2026-12-01 3:47 PM EST (recommended). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V03-review-2026-11-26.md`. Implementation status: Model built Dec 1 by lane E2M (schema 29, ADR-0087 amendment); validation inside real component definitions fixed by lane F1 (review R10-F1, was a high finding); removing or re-keying a variant text override carries its translations in the same batch (`VariantTranslationCascade`, lane E3U, R10-F12). All unverified until Codex builds and tests on the Mac. Not built: editing variant text translations in the Inspector (needs `SiteTranslationEditing.prepare(variantTarget:)`).

- Affected requirements: SF-0904, SF-1007.
- Context: OD-033 variants may override `content.text` and the control label per variant; OD-038 translations were stored for the base value only, so a copy showing a variant with its own text printed the default language.
- Decision: variant text is translatable like base text, stored as `locale.translation.v1.<locale>.variant.<target>.text` next to the override; fallback chain → the default-language variant text, reported as missing; the `override.` scope is reserved now for OD-090 part 2 (instance text overrides) and refused until built.
- Alternatives: ignore a variant's text override in other languages; or report each untranslated variant text as missing only.
- Tradeoff: the decision needs a new translation key shape (schema 29) and Inspector work.

## OD-143 — Container query width basis for padded or bordered containers

Status: Approved by the owner — 2026-11-26 8:06 PM EST (recommended default). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V04-review-2026-11-26.md`. Implementation status: Built (lane V16, unverified): content-box container width via `contentInset` and one `evaluated` path.

- Affected requirements: SF-0605-003, SF-1204-003.
- Decision: the canvas measures a container's content box (inside padding and border), like the browser, through one shared inset helper also used by the layout and box-style emitters.
- Alternative: keep the frame width and document the difference.

## OD-144 — Structured data (SF-1207)

Status: Approved by the owner — 2026-11-26 8:06 PM EST (recommended default). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V05-review-2026-11-26.md`. Implementation status: Built (lane V16, unverified): one JSON-LD block per page when a site address is set.

- Affected requirements: SF-1207-001, SF-1207-003.
- Decision: schema.org WebSite and WebPage JSON-LD generated only from typed metadata (site name, page title, description, absolute URL), only when the site address is set; no authored JSON.
- Alternative: defer structured data.

## OD-145 — Saving the export target

Status: Approved by the owner — 2026-11-26 8:09 PM EST (recommended default). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V06-review-2026-11-26.md`. Implementation status: Built (current behavior, unverified).

- Affected requirements: SF-1209-001, SF-1209-006.
- Decision: the export target stays a choice made at each export (folder or zip), never stored in the project; revisit with publishing adapters (SF-1210).
- Alternative: store a preferred target in `ProjectPreferences.build` with a bound File command.

## OD-153 — What happens to the item an export replaces

Status: Approved by the owner — 2026-12-01 10:16 AM EST (recommended default); Amendment 1 approved 2026-12-01 1:43 PM EST (recommended default). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md` and `LANE-Q03-2026-12-01.md`. Implementation status: Built Dec 1 by lane Q03 (ADR-0153; identity-bound folder/ZIP promotion), Amendment 1 by lane PB2M (`LocalStaticBuildWriteError.destinationChanged(retainedItemPath:)`), the no-exchange fallback by lane PF-F1 (ADR-0153 Amendment 2) with its "website was not exported; your item is kept as <path>" report when another item takes the destination during the replace by lane G1 (`destinationTakenDuringReplace(movedAsidePath:)`, reviews R21-F2/R19-F1); unverified until Codex builds and tests on the Mac (export selectors plus an exFAT/SMB check). Open (design-level): a failed removal of the approved displaced item is still silent (review R2-F4b).

- Affected requirements: SF-1206-004, SF-1209-004.
- Decision: after the atomic swap, delete only the device/inode-verified item the user approved; any other item at the destination is never deleted. ADR-0007 never unlinks a displaced package; export intentionally deletes the approved item, matching the previous `replaceItemAt` behavior.
- Amendment 1 (1:43 PM EST): if something else writes the destination between the final identity check and the atomic swap, the export detects it after the swap (the swapped-out item is not the approved one), reports that the destination changed (specific status text in the Build window and Website Preview, naming the kept item's hidden `.siteforge-build-<UUID>` path), and never deletes or moves that item back. Deletion applies only to the verified approved item.
- Alternatives: move the replaced item to the Trash; or always retain it under OD-014.
- Safe temporary assumption: the recommended default.

## OD-157 — Container opacity on pages with page flow (SF-0508-003, SF-0601-003, SF-1204-003)

Status: Approved by the owner — 2026-12-01 11:53 AM EST (recommended default). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md` and `LANE-Q07-2026-12-01.md`. Implementation status: Built Dec 1 in fix wave F (not in Phase B as the decision asked — coordinator omission, review R4-F1): renderer grouping planner `CanvasOpacityGrouping` by lane PF-F1; canvas tile/text drawing as one transparency group and the Value Sources note "Applies to its contents" by lane PF-F2; export CSS and hit-testing unchanged; unverified until Codex builds and tests on the Mac (`CanvasTextRenderingTests/testPageFlowContainerOpacityPaintsItsSubtreeAsOneGroupLikeBrowsers`, Mac check 4 in `LANE-PF-F2-2026-12-01.md`). Open for the owner: pages with automatic sizing (LANE-PF-F2 remaining work).

- Affected requirements: SF-0508-003, SF-0601-003, SF-1204-003, SF-0605-003.
- Context: the canvas applied opacity per object; pages with page flow nest children inside their container's element, so CSS `opacity` on a container fades the container and its contents as one group.
- Decision: on pages with page flow the canvas paints a container whose opacity is below 1 together with its contents as one group (transparency layer over the subtree), matching browsers; static-layout pages keep per-object opacity; Value Sources says "Applies to its contents" for such containers; exported CSS unchanged; hit-testing unchanged.
- Alternative: keep per-object opacity and change export instead.
- Tradeoff: needs a renderer change (grouped painting); the alternative changes exported CSS for existing sites.

## OD-158 — Website output for GIF, TIFF and HEIC images

Status: Approved by the owner — 2026-12-01 10:16 AM EST (recommended default). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md` and `LANE-Q08-2026-12-01.md`. Implementation status: Built Dec 1 by lanes Q12 (`StaticAssetExportPlanner` GIF output) and PB-PBO (GIF gates in `isVerifiedAssetPath` and `StaticFillLayerStyleOutputEmitter.rule(for:)`; GIF fills and video posters); TIFF/HEIC stay `asset-unsupported` with a specific message at build; unverified until Codex builds and tests on the Mac. Not built: saying at import (panel text and Assets row) that TIFF/HEIC are editor-only (review R3-F4).

- Affected requirements: SF-0802-004, SF-0801-004, SF-1206-004, SF-1209.
- Decision: website output for GIF images exports the original bytes unchanged (`assets/<sha256>.gif`, same integrity checks); TIFF and HEIC stay refused with `asset-unsupported` and a clear message.
- Alternatives: convert TIFF/HEIC at export; or refuse GIF/TIFF/HEIC at import.
- Tradeoff: the decision is a small planner/compiler change and keeps originals.

## OD-159 — Semantic footer contact output (mailto:/tel: and `<address>`)

Status: Approved by the owner — 2026-12-01 10:16 AM EST (option A, recommended). Closed — keep current behavior. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md` and `LANE-Q09-2026-12-01.md`. Implementation status: Closed — keep current behavior. Lane QU 2026-12-01: custom footer lines are built as plain Text (tested, unverified).

- Affected requirements: SF-0502, SF-0802, SF-1102 (footer content).
- Decision: footer contact details stay plain Text (option A). No `mailto:`/`tel:` link kinds, no `<address>` element, no widening of `CanonicalLinkTarget.validateExternal`.
- Alternatives: (B) strict `mailto:`/`tel:` link kinds plus an `<address>` element; (C) B without `<address>`.

## OD-165 — Shared site header and footer

Status: Approved by the owner — 2026-12-01 2:11 PM EST (S3 D3=B: make a shared site header and footer; overrides the earlier "no live-linked header/footer" rule) and D1–D12 approved 2026-12-01 2:27 PM EST (all recommendations). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md` and `_quick-scratch/handoff/phaseS/S4.md` §6. ADR-0165. Implementation status: Storage, schema 28 migration (no-op), export, Browser Preview, Check Website and commands built Dec 1 by lane C3a; canvas editing, the Page › Header & Footer picker, promote/use/detach/delete sheets, Navigator Site badges and the one-time hint by lane C3b; New Page Site/None by lanes E3M/E3U; deterministic output keeps interaction identities (lane PF-F1). D4 shipped as slice C: Inspector style, typography, opacity/fill, advanced style, visibility, link and image edits apply in place; Geometry/Sizing/Fluid/Container layout/Container query and formatting paste stay in Edit Site Header (isolation). All unverified until Codex builds and tests on the Mac.

- Affected requirements: SF-0303, SF-0304, SF-0308, SF-0806.
- D1 A′: a site chrome page (`PageRole.siteChrome`, stored like component definitions) with a per-page root property `site.chrome.v1.header/footer = "site"`.
- D2 a: migration changes nothing (every page keeps "This page only"); "Make this the site header…" promote sheet (one undo, pre-ticks matching pages) and a one-time hint.
- D3 A: new pages default to Site when the site has a site header/footer. D4 A (target), shipped via slice C: edit in place with the "used on N pages" banner.
- D5 A: no per-page differences in v1 (detach instead). D6 A: 404 and template pages may use Site.
- D7 A: always write schema 28 (28 = shared site header/footer only; see OD-185). D8 A: Use site header replaces a page copy with confirmation, refused while inbound references exist.
- D9 A: promoting over an existing site header replaces it with a warning. D10 A: projected deterministic per-page IDs in export.
- D11 A: delete asks Remove from all pages vs Keep a copy on each page. D12 A: keep Copy Header/Footer to Pages… with new text.
- Supersedes: the CODEX_QUEUE / PageChromeCopySheet rule "No live-linked Header/Footer model" (independent copies remain available).
- Open (design-level, LANE-PF-F1): navigate-to-graph references (R3-F07), refusing This page only while links point into the header (R3-F08), hint cost on large projects (R3-F09).

## OD-166 — Central workspace command registry

Status: Approved by the owner — 2026-11-26 8:17 PM EST; D-REG-a A, D-REG-b A and D-REG-c A approved 2026-12-01 3:47 PM EST (recommended). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-PE-E1U-2026-12-01.md`. ADR-0166. Implementation status: Built Dec 1 by lane E1U (`SiteForge/WorkspaceCommandRegistry.swift`: File-group sheets, Show History, New Page, Page › Header/Footer, Selection › Rename/Lock/Select Parent, View nudges and Mirror toggle, Quick Open); lane F2 added `assets.import.present`, `snapshots.automatic.toggle`, `versions.compare.visual` (no shortcuts, D9 A) and made the menu views observe the window state (`ObservedRegistryMenuButton`, reviews R7-F1/R9-F4). unverified until Codex builds and tests on the Mac. Not built: Return renames a Layers row (D-REG-b second half), migration of hand-written menu items, toolbar, keyDown and accessibility actions.

- Affected requirements: SF-xxxx-006 for every lane's sheets and commands (Project Fonts…, Video & Audio…, Recolor SVG…, Snapshots…, Languages…, Collections…, History…).
- Decision (Nov 26): every lane sheet and command added since batch 17 joins the central command registry as menu commands, discoverable by keyboard; one cross-lane batch after Codex review.
- Dec 1 choices: D-REG-a A — site-sheet commands stay in the File group; D-REG-b A — Rename/Lock have no shortcut and Return renames a Layers row; D-REG-c A — disabled commands are listed dimmed with the reason in Quick Open.
- Consequence to profile: each Commands render evaluates about 30 registry availabilities (review R7-F6).

## OD-167 — Inner spacing: one value, and how content-box behavior is kept

Status: Approved by the owner — 2026-12-01 3:55 PM EST (Option A, recommended); interpretation for Sections with defaulted inner spacing confirmed 2026-12-01 6:33 PM EST (recommended). Proposed by lane C4 as "OD-166"; recorded as OD-167 because OD-166 is the command registry. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md` and `LANE-PD-C4-2026-12-01.md`. Implementation status: Built Dec 1 at document schema 29 by lane E2M (model, migration, `DocumentMigrationReport.conversions`) and lane E2U (one Inner spacing field in Properties › Layout, Design field removed, Apply Inner Spacing always enabled); variant overrides/unsets of Design padding converted too (lane PF-F1, review R10-F2); unverified until Codex builds and tests on the Mac. Mac check: static-build golden comparison against pre-E2 output for box-only and container-only documents (review R10-F3 — the source tests compare two schema-29 builds).

- Affected requirements: SF-0506 (box style), SF-0601/SF-0603 (container layout), SF-0309 (migration).
- Decision (Option A): one value in `layout.padding` (plus breakpoint overrides and fluid values as today) and a closed boolean marker `style.box.v1.contentBox` on Frame/Section that keeps today's box-padding behavior (content box, static CSS padding, natural-flow padding, non-responsive).
- Migration on decode: box only → `layout.padding = P` + marker; container only → unchanged; both equal → drop the box key + marker; both differ → keep the container value, drop the box value + marker, and record "Node <name>: inner spacing <P> dropped, kept <C>" in `DocumentMigrationReport.conversions`. Reusable style definitions with padding move to each linked node the same way.
- Interpretation (6:33 PM EST): a Section with Design padding whose inner spacing is the untouched default (48) keeps its Design padding (`layout.padding` = box value + marker), so its export stays byte-identical; "keep the container value" applies only when the container padding was authored.
- All readers use `CanonicalInnerSpacing.contentBoxPadding(node, breakpoint:)`. Export stays byte-identical for box-only and container-only documents; both-differ documents change and are reported.
- Schema: built with the shared bump to 29 (3:55 PM EST; supersedes the 3:14/3:47 PM notes that put it in 28).
- Alternatives: B — no marker, every Frame/Section with inner spacing is a content box; C — no marker, the merged value is never a content box.
- Open for owner/Codex: Inner spacing is now variant-capable (R10-F2 coordinator default); pasting a clipboard or importing a library file from an older SiteForge converts silently (R10-F7, R21-F6).
- Wave G (lane G1, unverified): an upgrade from schema < 29 that converted Design padding opens with a clean undo-history baseline (persisted entries could replay with a new meaning, R21-F3/R14-F3); imported library digests are re-recorded so padded library copies stay Current (R21-F1); a migrated v8 clipboard becomes a v9 envelope (R14-F1); the upgrade summary says "Changed N value(s) during the upgrade" (R21-F5).

## OD-168 — Container queries on static-layout pages work in browsers (SF-0605-003)

Status: Approved by the owner — 2026-11-26 9:55 PM EST (owner choice: the alternative, not the recommended default — make them work in the browser). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V19-review-2026-11-26.md` (V14a proposal, number assigned by lane QD). Implementation status: Built (lane V19, ADR-0031 amendment, unverified until Codex builds and runs the tests and a browser check).

- Affected requirements: SF-0605-003/004, SF-0603-003.
- Decision: static-layout export gives every container-query container a real DOM container ancestor: each queried container's contents are written in a zero-origin content-box wrapper (`container-type: inline-size`, `sf-cq-<name> sf-cqid-<id>`), so `@container` rules match in browsers as on the canvas, without changing positions, order, accessibility, interactions/overlays, motion, language trees, collection pages or Static Release/integrity outputs.
- A container holding a positioned object or overlay can't be queried on such pages (`container-query-container-positioned`).
- Recommended default that was not chosen: report such rules as "applies on the canvas only" in Check Website.

## OD-169 — Container-query Show restores the object's own display (SF-0605-003)

Status: Approved by the owner — 2026-11-26 9:55 PM EST (fix now). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V19-review-2026-11-26.md`. Implementation status: Built (lane V19, ADR-0143 amendment, unverified).

- Decision: Show writes no `display` and lifts hides (later rule wins in browsers as on the canvas); static pages reveal objects hidden at another breakpoint or by a less specific rule; containers keep flex/grid/inline-flex, text and controls their own display.
- On pages with page flow an object hidden at that breakpoint stays hidden (`container-query-show-without-layout`) — see OD-170.

## OD-170 — Container-query Show on pages with page flow for an object hidden at that breakpoint

Status: Open — proposed by lane V19, 2026-11-26 (recorded by lane QD 2026-12-01); the owner has not decided. The recommended default is built as the safe temporary assumption. Implementation status: Recommended default built (lane V19, unverified): the object stays hidden on canvas and in export with the `container-query-show-without-layout` finding.

- Affected requirements: SF-0605-003/004, SF-0603-003.
- Context: `ConnectedPageOutput` lays out only visible objects per breakpoint, so a revealed object would have no position and its siblings would not make room.
- Recommended default: keep it hidden there on canvas and in export and say why (recovery: show it at that breakpoint in Visibility and hide it with a rule).
- Alternative: write a second layout for that breakpoint under the container condition (the object and its reflowed siblings), a larger change to `ConnectedPageOutput`.
- Tradeoff: the default is small and truthful; the alternative changes connected output for every such page.
- Deadline: before SF-0605 is release-complete. Safe temporary assumption: the recommended default.

## OD-171 — Nudge shortcuts without macOS system collisions

Status: Approved by the owner — 2026-11-26 9:55 PM EST (change the shortcut). Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md`, `LANE-V14b-review-2026-11-26.md` and `LANE-V20-review-2026-11-26.md`. Implementation status: Built (lane V20: View › Move Selection Right 1 px ⌃→ → ⌥⌘→, ADR-0014 amendment; lane E1U 2026-12-01 completed the family: Move Selection Left/Right/Up/Down 1 px = ⌥⌘ + arrow, 10 px = ⇧⌥⌘ + arrow), unverified.

- Context: ⌃→ is macOS's default Mission Control "Move right a space" shortcut, so the command never reached SiteForge.
- Decision: use a shortcut family with no system collision, consistent with the other nudge commands; update the UI test that presses it.
- Open: the Navigator's ⌥⌘←/⌥⌘→ collapse/expand-all collides with the nudges and needs another chord (review R7-F13).

## OD-172 — Delete with Uses for images used only by translations or collection items

Status: Approved by the owner — 2026-11-26 9:55 PM EST (recommended — keep the refusal). Closed — keep current behavior. Recorded by lane QD 2026-12-01 from `docs/reviews/LANE-V-OWNER-DECISIONS-2026-11-26.md` and `LANE-V14e-review-2026-11-26.md`. Implementation status: Closed — keep current behavior (ADR-0087); no code change.

- Affected requirements: SF-0806, SF-0807, OD-035, OD-038.
- Decision: Delete with Uses detaches Image objects, image fills, component media values, the favicon and the social image, and refuses with a specific reason while a translation or a collection item shows the image; Replace Everywhere retargets both.
- Alternative (not chosen): Detach also removes translated images and clears collection image fields.

## OD-173 — Editor colors follow the system accent

Status: Approved by the owner — 2026-12-01 11:56 AM EST (all recommended, review U1). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lane PB2V (shared palette uses the system accent and system red, one status-color source, Check Website warning color; component-editing bar on the canvas-bar gray) with the canvas-side part E6 by lane PBV; unverified until Codex builds and tests on the Mac plus a Light/Dark/Increase Contrast visual pass.

- Affected requirements: SF-0201-006/009, SF-1505-006, SF-1605-006.
- Decision: the editor follows the Mac's system accent color everywhere (selection, primary buttons, tool rail, tab underline, Pages/Layers rows, focus), including the Start window; the hard-coded SiteForge indigo is replaced by the system accent and the palette's red by the system red/error color.
- The component-editing bar uses the same gray/material as the other canvas bars; its label keeps signalling the mode.
- Check Website: "unsupported" and "policy-blocked" findings drop the faint yellow and use the standard warning color; their icons keep them distinct.
- Not decided here: the standard sheet layout style (OD-187).

## OD-174 — New Header and Footer defaults and a visible height floor

Status: Approved by the owner — 2026-12-01 11:58 AM EST (fill, review U4/U5) and 12:52 PM EST (floor and inner spacing, review U3) — all recommended. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lanes PBC (`CanonicalPageFlow.minimumNavigationOwnerHeight`, `minimumHeight(for:in:editing:)`, preflight messages, new insert defaults) and PBM (handle drag clamps at the floor with one commit and an announced explanation); unverified until Codex builds and tests on the Mac.

- Affected requirements: SF-0303, SF-0404, SF-0502.
- New Header and Footer sections default to the fill #E2E7EF (light gray-blue band) instead of #F0F2F7; only newly inserted headers/footers; existing documents, other sections and templates keep their stored colors; export writes the same color; text defaults keep sufficient contrast.
- The canonical floor stays (2 × inner spacing + 24 for navigation owners) but is visible: the drag and the Inspector clamp at the floor with a clear message ("… Nothing changed." for refused values), one commit on mouse-up, announced.
- New Header/Footer inserts use 24-pt inner spacing (floor 72 pt); existing documents keep their stored spacing and height.

## OD-175 — Editor-only object outlines, on by default

Status: Approved by the owner — 2026-12-01 11:58 AM EST (recommended, review U5); menu label "Object Outlines" kept 2:18 PM EST (recommended). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lane PBV (`CanvasObjectOutlinePlanner`, `renderer.editor-outlines`, View › Object Outlines, `CanvasObjectOutlinePreference.storageKey`); unverified until Codex builds and tests on the Mac including the two lag measurements.

- Decision: editor-only outlines for unselected objects are always on by default (solid for containers, dashed for text and links, stronger with Increase Contrast, follow pan/zoom), with a View menu toggle to turn them off (app/view preference, not document state). Never drawn in Preview, export or page snapshots.
- Constraint (11:59 AM EST): outlines are redrawn on pan/zoom, so they must be cheap and rebuild only on change.

## OD-176 — Clicking the empty part of a header or footer selects it

Status: Approved by the owner — 2026-12-01 11:58 AM EST (recommended, review U4). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lane PBM (`SelectionSceneSnapshot.enclosingHit`); unverified until Codex builds and tests on the Mac.

- Decision: clicking the empty part of a header's/footer's inner content row selects the header/footer itself (the structural row passes through to its section); children are still hit first.

## OD-177 — Objects a container lays out: size only, never moved

Status: Approved by the owner — 2026-12-01 12:52 PM EST (pointer, review U6), 1:43 PM EST (nudges) and 2:18 PM EST (Inspector X/Y) — all recommended. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lanes PBM (duplicate outline fixed — preview drawn in the drawn frame; right/bottom/bottom-right handles only; pointer move refused with an explanation; Tablet/Mobile pointer drags write the current breakpoint's overrides), PB2M (keyboard, menu, contextual and accessibility moves refused aloud with `containerLaidOutMoveExplanation`, no undo entry; Move menu items disabled) and C1 (Geometry X/Y disabled with the same explanation; W/H stay editable); unverified until Codex builds and tests on the Mac.

- Decision: show only the handles the layout honors (width/height) for objects a container lays out; refuse moves from every input with the same explanation; size nudges the layout honors keep working; at Tablet/Mobile, pointer drags write the current breakpoint's override scope like the Geometry inspector.
- Open for the owner (design-level, review R4-F4): keyboard/menu/accessibility nudges at Tablet/Mobile still write Desktop keys (recommended: scope every non-automation provenance). Kept for Codex (1:43 PM EST): centred/stretch alignment preview mismatch on right-handle resize of laid-out children.

## OD-178 — Window toolbar and canvas context bars

Status: Approved by the owner — 2026-12-01 12:52 PM EST (recommended, review U1b). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lane PB2V (`WorkspaceToolbar.previewItem`, More tools selected surface, `CanvasContextBarChrome`); accessibility identifiers unchanged; unverified until Codex builds and tests on the Mac plus the visual pass (review R5: the More tools tint on a borderless `Menu` label needs a Mac check).

- Decision: all window-toolbar items are native toolbar buttons; Preview is the prominent button in the system accent in its own primaryAction item; Website Settings and Preview keep their titles; on macOS 26+ native glass for all items (only Preview opts out of the shared glass); the More tools menu matches the rail glyph size/color with a selected surface.
- Canvas context bars (language, component editing, isolation) use small controls, a 34-pt row, 12/4-pt padding, chromeSurface and a divider, matching the viewport bar (opaque gray per the Nov 21 decision).

## OD-179 — Snapshot restore while component-library records are unverifiable

Status: Approved by the owner — 2026-12-01 1:37 PM EST (recommended — keep current behavior). Closed — keep current behavior. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md` and `LANE-PB-PBF-2026-12-01.md`. Implementation status: Closed — keep current behavior; locked by `DocumentLifecycleTests/testDamagedLibraryRecordsRefuseSnapshotRestoreThatChangesAComponentUntilRemoveAll` (lane PBF, unverified).

- Affected requirements: SF-0906-004, SF-0906-005, SF-1301-003, SF-0309-004.
- Decision: keep refusing snapshot restore and Restore Original when they would change a component definition or color token while library records are damaged; restore is an ordinary edit through the same commit guard, and a snapshot holds only the document, so restoring can't repair the records. The user removes the damaged records first.
- Alternative (not chosen): exempt snapshot restore and Restore Original from the library guard.

## OD-180 — Inspector organization: three panes, Page scope and a scope header

Status: Approved by the owner — 2026-12-01 2:11 PM EST (combined S1/S2/S3 layout as shown 2:09 PM); defaults taken 3:20 PM EST (owner did not object). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lane C1 (`InspectorScope.swift`, `InspectorSection.swift`, `PageInspectorView.swift`) except site-wide definitions, which have not moved to Website Settings (S3 step 10, review R5-F11) — do not mark the layout Met; unverified until Codex builds and tests on the Mac. Open (design-level): section collapse can strand drafts of about 12 views without an `editCommitRequests` subscription (review R5-F3).

- Decision: right Inspector panes Properties | Interactions | Accessibility. Properties in fixed order: <Type> → Position & Size → Layout (containers) → Typography (text) → Fill (opacity, colors, gradients, image fill — one list) → Border & Corners → Shadow & Effects → Styles & States → Responsive (visibility, smooth scaling, container queries, value sources) → Translations. Interactions: link target, interactions, motion, overlays/runtime state. Accessibility: Element & Role, name, description, form accessibility, read-only alt mirror. Each value appears once; collapsed sections show a summary and a set-value dot; expansion is remembered per window; scope header (kind icon, name, breakpoint chip) and a clickable breadcrumb Website › Page › ancestors.
- Nothing selected / Esc / empty canvas / page row click → Page scope in every pane: Page, Background, Header & Footer, Page Flow, Search & Sharing (summary + "Edit in Website Settings…"), Page Variables, Page Interactions, Canvas. Site-wide definitions only in Website Settings; one name "Website Settings" everywhere.
- Defaults (owner silent, 2:11/3:20 PM EST): alt text edited in the Image section (+ mirror); page SEO stays in Website Settings for now; color tokens and reusable style definitions move to Website Settings › Colors & Styles (not built); hover/pressed stays in Styles & States; the Inspector keeps today's width (resizable narrower).

## OD-181 — Left sidebar: pages expand inline into their contents

Status: Approved by the owner — 2026-12-01 2:11 PM EST (S1 D1=a); Pages-list default depth approved 3:14 PM EST (recommended); defaults taken 3:20 PM EST. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lane C2 (`NavigatorOutline.swift`, `NavigatorOutlineViews.swift`, `DragDropModel` drop zones) with Site badges by lane C3b and the marker fix by lane F2 (review R6-F1); unverified until Codex builds and tests on the Mac. Not built: page drag-reorder within a group, compact rows, hover auto-expand (review R6 claims 24–25).

- Decision: Website section (Website Settings, Languages, Collections) → Pages (Home pinned, pages, virtual /route folders) → Collection Templates → Utility (404); a page row discloses Header / Body sections / Footer → nested objects with kind icons and badges; every level collapsible and remembered (editor-only, per document on this Mac); reveal-to-selection; drag into containers; context menu Rename/Show-Hide/Lock/Select Parent. Layers stays the search/filter power view using the same tree. Route-prefix folders are virtual (no schema change).
- 3:14 PM EST: the Pages-list inline outline of the current page opens to top-level objects only by default (`pagesTabAutoExpandedDepth = 0`); user expansion is remembered; Layers stays fully expanded.
- 3:20 PM EST defaults: page drag-reorder within a group; compact sidebar rows.

## OD-182 — Layer Rename and Lock commands

Status: Approved by the owner — 2026-12-01 3:14 PM EST (recommended). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lane C4 (`DocumentCommand.renameNode` / `document.node.rename`, `LayerCommandRegistry`; Lock reuses the `locked` property), menus and context menus by lane C3b, the Inspector name field fixes by lane F2; unverified until Codex builds and tests on the Mac. Not built: Return renames a Layers row (OD-166).

- Decision: add typed, undoable layer commands (rename = name property; lock/unlock = the existing lock state), one history entry each, refused for managed/navigation rows with an explanation; wired to the Navigator layer context menu and the Inspector.
- Open (design-level, review R1-F8): history schema version for `.renameNode`.

## OD-183 — Per-instance Fill, Border and Effects overrides on component copies

Status: Approved by the owner — 2026-12-01 3:20 PM EST (default taken, owner did not object) and design approved 3:47 PM EST (recommended). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lanes E2M (model, schema 29) and E2U (Fill / Border & Corners / Shadow & Effects sections with Reset to Original, compact editors), token references by lane E3M (review R10-F11), read-only reasons on roots that can't show a group by lane E3U (R11-F3), draft identity/focus fixes by lane QM (R13-F1–F3); unverified until Codex builds and tests on the Mac. Not built: the full editors (gradients, opacity, tokens UI, border style/color, shadow color).

- Decision: typed namespace `component.instance.v1.appearance.<styleKey>`; color tokens only (no image fill or reusable styles in the first build); atomic reset per section; no hover/pressed on instances.

## OD-184 — Tile base-stroke hairline stays in the page image

Status: Approved by the owner — 2026-12-01 2:18 PM EST (owner choice: Keep, over the recommendation). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built (lane PB2V recolored the hairline with paper tokens; no pixel re-baseline), unverified.

- Decision: keep the tile baseStroke hairline drawn into the page image.

## OD-185 — Document schema policy for Dec 1 work: 28 for the shared site header/footer, one bump to 29

Status: Approved by the owner — 2026-12-01 3:47 PM EST (recommended), with inner spacing moved to 29 at 3:55 PM EST. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Built Dec 1 by lane E2M (schema 29, clipboard v9; no second bump in wave E3); unverified until Codex builds and tests on the Mac (open/save/reopen of schema 27 and 28 projects, including variant Design padding).

- Decision: schema 28 = the shared site header/footer only. All additive backlog keys (OD-141 paths, per-instance appearance, OD-142, OD-080 part B, OD-090 part 2, OD-080 part A defaults, OD-167) share ONE bump to 29; clipboard v9.
- Open (design-level, review R10-F9): discard persisted history when the document schema changes on open, and say so in the upgrade details.

## OD-186 — Repository location stays in iCloud Drive

Status: Approved by the owner — 2026-12-01 4:28 PM EST (owner choice: keep the checkout in iCloud Drive for now, over the recommendation to move it). Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: No move. Mitigations in force: in-place writes with a 15-second gap (forge_io), `icloud_duplicates()` including the `.git` scan before/after every write batch, restore points per wave.

- Context: iCloud renamed `.git/index` on Dec 1 (repaired 2:24 PM EST; backups in `_quick-scratch/git-index-fix-2026-12-01/`) and `OPEN_DECISIONS.md` on Nov 26.
- Codex: keep step 1 of `CODEX_MAC_CHECKS-2026-12-01.md` (git index check) and run `git status` before every commit; if `.git` shows renamed copies again, recover with `git read-tree HEAD` and tell the owner. Revisit the move if it recurs.
- Recommended alternative (not chosen): move the checkout out of iCloud Drive (for example `~/Developer/SiteForge`) and sync through GitHub only.

## OD-187 — Standard sheet layout style

Status: Deferred by the owner — 2026-12-01 12:52 PM EST (agent recommendation, owner did not object; reaffirmed 3:20 PM EST): a separate layout pass after Codex verifies the Dec 1 work. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Not built (deferred by decision).

- Context: review U1 found two groups of sheet layout styles in the editor.
- Decision: choose the standard in a separate layout pass after Codex review, asking the owner then.

## OD-188 — Selection and resize behaviors kept as they are

Status: Approved by the owner — 2026-12-01 11:58 AM and 12:52 PM EST (keep current behavior). Closed — keep current behavior. Recorded by lane QD 2026-12-01 from `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`. Implementation status: Closed — keep current behavior; the Hug-footer handle explanation was built by lane PBM (unverified).

- Shift/Command clicks don't step out of a container; there is no double-click-to-enter-container gesture; locked objects remain selectable on the canvas (review U4).
- Hug footers at Desktop hide the height handle with a "fits its content" explanation; raising inner spacing gets the same preflight message as height (review U3).

## OD-189 — Where per-language page titles and descriptions are edited

Status: Approved by the owner 2026-12-01 9:35 PM EST (recommended). Raised by review R13-F4 (lane QM, 2026-12-01 8:59 PM EST; recorded by lane QD). Decision: the per-language page title and description editor moves into the Website Settings sheet's per-page form, per language, with the same Missing markers, fallback explanation and Apply / Use Fallback (one undo step each, same `commitPageTranslation` path); Page scope › Search & Sharing keeps a read-only summary ("Translated in N of M languages") and "Edit in Website Settings…", which opens Website Settings on that page; the page name translation stays in Page scope › Page (OD-090 part 2). Implementation status: Built Dec 1 by lane QZ, unverified until Codex builds and tests (`docs/reviews/LANE-QZ-2026-12-01.md`; identifiers kept, `inspector.page.search.translations` added). Before: lane E3U had the editor in Page scope › Search & Sharing.

- Affected requirements: SF-1007, SF-1207, OD-090 part 2.
- Context: the 2:11 PM EST default keeps page SEO editing in Website Settings (Page scope shows a summary + "Edit in Website Settings…"), and `phaseE/E2.md` §1.5 put per-language title/description under Website Settings › Search & Sharing; as built, one value is edited in two places (2:11 PM: "each value appears once").
- Recommended default (reviewer): move the per-language title/description editor into Website Settings › Search & Sharing and leave a read-only per-language summary in Page scope.
- Alternative: keep as built and record it as an amendment to the 2:11 PM default.
- Safe temporary assumption: as built (the page name row in Page scope matches the design).

## OD-190 — Collection CSV export and spreadsheet formulas

Status: Approved by the owner 2026-12-01 9:35 PM EST (recommended). Raised by reviews R2-F13/R8-F13 and lane PF-F1 (2026-12-01; recorded by lane QD). Decision: CSV export keeps the exact round trip (cells written as authored; no change to `CollectionExport` output), and the Collections sheet's Export group says in one sentence that cells starting with =, +, - or @ are written as authored and may be treated as formulas by spreadsheet apps. Implementation status: Built Dec 1 by lane QZ, unverified until Codex builds and tests (`docs/reviews/LANE-QZ-2026-12-01.md`; identifier `collections.export.formulaNote`, shown while CSV is chosen).

- Affected requirements: SF-1005 (export), OD-080 part A.
- Context: a cell starting with =, +, - or @ may be evaluated as a formula when the CSV is opened in a spreadsheet.
- Recommended default: keep the round trip and accept the risk, with one summary sentence in the export sheet.
- Alternative: an "Excel-safe" export option that prefixes such cells (then Import must undo it).
- Safe temporary assumption: as built.
