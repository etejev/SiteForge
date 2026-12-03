# Lane PB — PBF (file handling: autosave state, project generation, round trips) — 2026-12-01

Phase B wave B1 agent PBF. Windows PC SEA124-DUJL56QN, no Swift toolchain: every change was verified by reading the real
declarations; nothing was compiled or run. Owner tag `lane-PBF`. Files owned and changed:
`SiteForge/DocumentLifecycle.swift`, `Tests/SiteForgeTests/DocumentLifecycleTests.swift`,
`Tests/SiteForgeTests/DocumentLifecycleRaceTests.swift`. `check()` == [] for all three, `foreign_changes(30)` == [] and
`icloud_duplicates()` == [] before the first write and before finishing. No edits were queued for these files by other agents
(`pending_for` empty at start and at the end). No schema, package-format or document change; nothing persisted is new.

## Items

### U2-E4-DL — package generation counter (applied, comment widened)
- `DocumentLifecycleController`: `private var project: ProjectPackage { didSet { projectGeneration &+= 1 } }` and
  `private(set) var projectGeneration: UInt64 = 0` (exact pair from `U2_edits.json`; only the doc comment is longer and lists
  what advances it).
- Re-verified: `project` is the single private stored package; all assignments (open/`loadAndAdopt` L~1764, Save/Save As
  adoption L~1894 and the post-commit cancelled same-destination path L~1887, Revert, recovery restore L~2118, new document
  L~1622, `installingProjectResource` and its rollback, snapshot create/rename/delete/restore-with-keep, library
  import/update/detach/remove-all, migration backup) go through it, so `didSet` covers every case the brief lists. `didSet` does
  not run for the initial assignment in `init`; `&+=` cannot trap; not `@Published` (no extra SwiftUI invalidation).
- A document-only edit does NOT advance it (autosave builds a local package and never assigns `project`); a restore without
  "keep current" does not either. Both are pinned by a test below.
- Contract published first in `tmp/phaseB/contracts.md` (PBM uses it for the canvas image-bytes cache).

### R1 finding 1 (low) — phase stuck at `.autosaving` after Save drains an autosave (applied verbatim)
- `DocumentLifecycleController.save(to:userSelected:)`: after the second `cancelAndDrainAutosave()`,
  `if phase == .autosaving, autosaveTask == nil { phase = hasUnsavedChanges ? .modified : .clean }` (same rule as the
  transition boundary at L~2611). Re-verified the path: `writeRecovery` sets `.autosaving` (L~2316), a cancelled write returns
  through the stale guard or `catch is CancellationError` without restoring it, and `save()` captured
  `StableSavePresentation(phase: .autosaving)`; the early return at the epoch/cancellation guard, the cancellation catch and the
  post-commit cancelled path then left `canRevert == false`, external `.changed` ignored and "Autosaving recovery…" shown.
  Placement before the capture means every later restore uses the normalised phase. `documentDidChange` always sets `.modified`
  before an autosave, so `.modified/.clean` is the only correct replacement.
- New race test (fails on the old source: phase stays `.autosaving`):
  `SiteForgeTests/DocumentLifecycleRaceTests/testCancelledSaveAfterDrainingExecutingAutosaveLeavesModifiedPhase` — autosave
  blocked at `.beforeFilesystemWrite` (phase `.autosaving`), a Save that is cancelled before it starts drains it and returns
  false; asserts phase `.modified`, status "Modified", `canRevert`, `canSave`, no writes, durable bytes unchanged, then a retried
  Save ends `.clean` with the durable document equal to the session document.

### R1 finding 5 (low) — damaged library records refuse snapshot restore / Restore Original (rejected as a code change; documented and pinned)
Decision, inside OD-046 / ADR-0041 and the Q04 guard (no code change):
- A snapshot restore is a new command executed through `session.execute`, so it passes the commit guard like any edit. That is
  already true with READABLE records: a restore that would change a read-only library copy is refused. Q04's fail-closed rule
  (records unverifiable → every component definition and color token protected) only widens the protected set; exempting restore
  would let a snapshot overwrite definitions whose library provenance cannot be checked.
- A snapshot holds only the document; the `libraries/` records are package members and are not part of it. Restoring would
  therefore never repair the damaged records, and Remove All Library Records (the one documented repair) is still needed.
- Restore Original (`WorkspaceShellState.restoreMigrationOriginal`) calls `restoreSnapshot(_:keepingCurrentAs: nil)` → the same
  path, so it behaves the same way.
- Exempting restore is a new policy → needs an owner decision (proposed OD below). Lane QD should add R1's ADR-0041 sentence.
- Pinned by `SiteForgeTests/DocumentLifecycleTests/testDamagedLibraryRecordsRefuseSnapshotRestoreThatChangesAComponentUntilRemoveAll`:
  imported library + the project's own component; snapshot; own component renamed (allowed with readable records); save; index
  damaged to `{}`; reopen; restore with "keep current" throws `CommandExecutionError.disabled(ComponentLibraries.unverifiableRecordsMessage(.corrupt))`,
  document, history and snapshot list unchanged (no kept version), diagnostic `restore`/`command`; after Remove All Library Records
  the restore commits and Undo returns to the renamed component.
- Also noted, unchanged (R1): definitions/tokens created after the damage commit once and are then protected on their next edit,
  because the protected set is rebuilt from `old` per command.

### R5-F4 — DocumentLifecycle half (applied verbatim)
- `var componentLibraryRecordMembers: [ProjectPackageMember]` (internal, main actor) =
  `project.optionalMembers.filter { $0.path.hasPrefix(ComponentLibraryIndex.memberPrefix) }`. Verified:
  `ComponentLibraryIndex.memberPrefix` is an internal `static let` ("libraries/"), `ProjectPackage.optionalMembers` is
  `[ProjectPackageMember]`, `ProjectPackageMember` is Equatable. Same filter the commit guard uses.
- The WorkspaceShellModel half (`componentLibraryDamageMembers`, the `synchronizeComponentLibraryDamage` guard) belongs to PBM;
  contract published. Needs the manual Revert journey on the Mac (R5).

### Prompt 02 gap (R1 finding 3) — snapshot + resource-sidecar round trips (added)
- `SiteForgeTests/DocumentLifecycleTests/testSnapshotAndResourceSidecarRoundTripThroughSaveReopenRestoreAndSaveAs`: imports a
  resource (`installingProjectResource` + `insertImageAsset`), takes a named snapshot, edits, saves; the durable package has the
  resource index and snapshot but no embedded blob (`ProjectPackage.isTransientResourceBlobPath`) and the sidecar
  `ProjectResourceStore.sidecarURL(for:)` exists; reopen gives the same document, bytes and snapshot; restore keeps the asset and
  bytes; Save As writes a sidecar beside the copy, and the copy reopens with document, bytes, snapshot and valid history. Also
  asserts `projectGeneration` advances on import, snapshot and Save and not on a document-only edit or a plain restore.
- `SiteForgeTests/DocumentLifecycleRaceTests/testInterruptedSaveKeepsSnapshotAndResourceSidecarRoundTripExact`: same project
  content; a Save cancelled at `.beforeFilesystemWrite` leaves the durable bytes identical and writes no sidecar (phase
  `.modified`, bytes and snapshot still in memory); a Save cancelled at `.afterFilesystemWrite` leaves a committed package whose
  document, snapshot list and resource index match and whose sidecar exists; a fresh controller reopens it exactly; the retried
  Save succeeds (`.clean`, no failure).

### Pending edits for my files
None queued by other B1 agents (checked at start and before finishing). I queued none.

## Contracts (also in tmp/phaseB/contracts.md)
- `DocumentLifecycleController.projectGeneration: UInt64 { get }` — main actor, equality only, advances on every package change.
- `DocumentLifecycleController.componentLibraryRecordMembers: [ProjectPackageMember] { get }`.
- `DocumentLifecycleController.save(to:userSelected:)` never leaves or restores `.autosaving` once no autosave task remains.

## Mac verification needed
- `SiteForgeTests/DocumentLifecycleRaceTests` and `SiteForgeTests/DocumentLifecycleTests` (whole classes), especially
  `SiteForgeTests/DocumentLifecycleRaceTests/testCancelledSaveAfterDrainingExecutingAutosaveLeavesModifiedPhase`,
  `SiteForgeTests/DocumentLifecycleRaceTests/testInterruptedSaveKeepsSnapshotAndResourceSidecarRoundTripExact`,
  `SiteForgeTests/DocumentLifecycleTests/testSnapshotAndResourceSidecarRoundTripThroughSaveReopenRestoreAndSaveAs`,
  `SiteForgeTests/DocumentLifecycleTests/testDamagedLibraryRecordsRefuseSnapshotRestoreThatChangesAComponentUntilRemoveAll`,
  and the existing `SiteForgeTests/DocumentLifecycleRaceTests/testExecutingAutosaveIsCancelledAndDrainedBeforeManualSave`,
  `SiteForgeTests/DocumentLifecycleRaceTests/testPostCommitSaveCancellationRetainsCommittedOwnershipForNextSave`,
  `SiteForgeTests/DocumentLifecycleTests/testDamagedComponentLibraryRecordsKeepCopiesReadOnlyAfterReopenUntilRemoveAll`.
- Regressions: `SiteForgeTests/InsertionModelTests` (its `.autosaving` assertions are mid-write, unaffected) and
  `SiteForgeTests/ProjectResourceTests` (PBM/PBO's `testCanvasImageBytesFollowPackageGenerationAcrossPans` uses the counter).
- Lag measurement 1 (owner, 11:59): pan/zoom on a page with 3–5 multi-MB photos, before/after — main-thread SHA-256 under
  `scheduleScenePreparation` should drop to ~0 once PBM's cache keyed on `projectGeneration` is in. Lag measurement 2
  (header/footer handle drag) is not affected by PBF.
- Manual: edit, wait for "Autosaving recovery…", press Save and cancel/close quickly — status must read "Modified" and Revert to
  Saved must be enabled. R5-F4 Revert journey (after PBM's half): damaged project → Remove All → Revert to Saved → Components
  notice returns. No visual change from PBF (Light/Dark/Increase Contrast checks not applicable).

## Remaining work
- Mac-only: run the selectors above. Owner decision only: whether snapshot restore / Restore Original should be exempt from the
  library guard while records are unverifiable (proposed OD below).

## Doc updates for lane QD (exact lines)
- CODEX_HANDOFF prompt 02 `**State:**`, append: "Phase B PBF (2026-12-01): `save(to:userSelected:)` normalises a drained
  `.autosaving` phase (R1 finding 1); round trips added —
  `SiteForgeTests/DocumentLifecycleTests/testSnapshotAndResourceSidecarRoundTripThroughSaveReopenRestoreAndSaveAs` and
  `SiteForgeTests/DocumentLifecycleRaceTests/testInterruptedSaveKeepsSnapshotAndResourceSidecarRoundTripExact`, plus
  `SiteForgeTests/DocumentLifecycleRaceTests/testCancelledSaveAfterDrainingExecutingAutosaveLeavesModifiedPhase`; unrun.
  Still open: transfer, external-replacement and older-package coverage."
- IMPLEMENTATION_STATUS (SF-0301/SF-0306 entry): "Phase B PBF 2026-12-01: a Save that drains a running autosave no longer leaves
  the phase at Autosaving (Revert stays available); snapshot + resource-sidecar Save/reopen/Save As and interrupted-save round
  trips tested; unverified."
- IMPLEMENTATION_STATUS (SF-1601 / U2 entry): "`DocumentLifecycleController.projectGeneration` (in-memory, advances on every
  package change) keys the canvas image-bytes cache (PBM); unverified."
- IMPLEMENTATION_STATUS (SF-0906 / OD-046 entry): "While library records are unverifiable, snapshot restore and Restore Original
  are refused when they would change a component definition or color token (pinned by
  `DocumentLifecycleTests/testDamagedLibraryRecordsRefuseSnapshotRestoreThatChangesAComponentUntilRemoveAll`); unverified."
- CHANGELOG: "- Saving while recovery autosave is running no longer leaves the document showing \"Autosaving recovery…\" with
  Revert disabled when the save is cancelled."
- ADR-0041 amendment (from R1): "Snapshot restore and Restore Original are new commands and are refused the same way while
  records are unverifiable."

## Proposed OD (AGENTS.md format)
OD-(next free) — Snapshot restore while component-library records are unverifiable
- Affected requirements: SF-0906-004, SF-0906-005, SF-1301-003, SF-0309-004.
- Recommended default: keep the current behaviour — restore and Restore Original are refused like any other command when they
  would change a component definition or color token; the message points to Remove All Library Records.
- Alternative: exempt snapshot restore (and Restore Original) from the library guard while records are unverifiable.
- Tradeoff: the default keeps one rule and never lets unverifiable copies be overwritten, but a user with damaged records must
  repair them before restoring; the alternative restores immediately but can replace read-only copies whose provenance cannot be
  checked and still does not repair the records.
- Safe temporary assumption: the current behaviour (refuse).

## Suggested first checks for Codex
1. `private var project: ProjectPackage { didSet { projectGeneration &+= 1 } }` followed by
   `private(set) var projectGeneration: UInt64 = 0` in a `@MainActor final class: ObservableObject` (init assigns `project` before
   all properties are set — observers are not called there, so this is legal).
2. `_ = try controller.installingProjectResource(descriptor, data: bytes) { try controller.session.execute(...) }` — generic
   `Result` inferred from the single-expression closure (same shape as ProjectResourceTests L329).
3. `XCTAssertEqual(try ProjectResourceIndex.decode(from: durable)?.resources, [descriptor])` (optional array vs literal) and
   `componentDefinitions.first { $0.id == ownID }?.name` used inside `XCTAssertEqual` arguments.
4. `ProjectPackage.isTransientResourceBlobPath(_:)` (static, ProjectResources.swift extension) and
   `ProjectResourceStore.sidecarURL(for:)` used from tests.
5. The race tests' `probe.block(...)` re-armed after `release()` for the second (post-commit) cancellation.
