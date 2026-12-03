# ADR-0153 — Identity-bound export destination replacement

- Status: Accepted by the owner 2026-12-01 10:16 AM EST (OD-153; Amendment 1 1:43 PM EST). Implemented as an unverified candidate by lane Q03 (Amendment 1 lane PB2M, Amendment 2 lanes PF-F1 and G1) on 2026-12-01; awaiting Codex verification on the Mac
- Date: 2026-12-01
- Owners: Product / Engineering
- Decision source: `docs/CODEX_HANDOFF.md` prompt 03; whole-checkout audit finding #4 (November 27); OD-014 (approved 2026-11-26)
- Requirements: SF-1206-004, SF-1209-004 (also SF-1211-004 for the Website Preview handoff)
- Builds on: ADR-0007 (identity-bound package and recovery filesystem boundary), ADR-0121 (staged read-back before promotion), ADR-0145 (export target capabilities)

## Context

The folder and zip export writers decided whether to replace a destination
from a path existence check made when writing started, and promoted with
`FileManager.replaceItemAt` or `moveItem`. A folder or archive that another
app replaced while SiteForge staged files could therefore be replaced, and a
save-panel confirmation was never tied to the item the owner saw. Creating
into an empty destination was a check-then-rename, so an item that appeared
in that window could be refused late or, for a file, overwritten by rename.

## Decision

- `StaticExportDestinationIdentity` (CanvasRendererCore.swift) records the item
  at a destination by device, inode and directory type with `lstat`, never
  following a final symbolic link. Save panels record it immediately after the
  owner confirms and pass it as `approvedDestination`.
- `LocalStaticBuildWriter.write` and `writeZipArchive` accept
  `approvedDestination` (default nil: the item found when writing starts).
  An existing item that differs from the approval, or any item when no
  replacement was approved, fails with `destinationExists` before staging.
- Immediately before promotion the writer re-reads the identity. It must still
  be the approved item, or still be absent. Otherwise the writer fails with
  `destinationExists`, removes only its own `.siteforge-build-*` stage and
  leaves the foreign item and its contents untouched.
- Creation commits with `renamex_np(RENAME_EXCL)`. Replacement commits with
  `renamex_np(RENAME_SWAP)`, then checks that the displaced item at the private
  stage name is the approved one before removing it, because the owner approved
  replacing exactly that item. If it is not (an external writer raced the final
  syscall), the writer neither reverses the exchange nor deletes the item. It
  stays under the private stage name per OD-014, and the export reports
  `destinationChanged(retainedItemPath:)` naming that path (Amendment 1;
  before it, the export reported `destinationExists`).
- A volume without exclusive rename or exchange (`ENOTSUP`/`EINVAL`) falls back
  to `moveItem` (which refuses an existing item) for creation and to the
  move-aside replacement of Amendment 2 (originally `replaceItemAt`), after the
  same identity check.
- No schema key or on-disk format change. The `beforePromotion` and
  `beforeExchange` checkpoints are test seams with empty defaults. (The
  original decision added no error case; Amendment 1 adds one.)

## Consequences

- Ordinary external replacement between confirmation, staging and promotion is
  refused for both targets, as is an empty destination that becomes occupied.
  Deterministic tests use `beforePromotion`.
- OD-014 does not claim protection against a hostile same-UID process racing
  the final `lstat`/rename/unlink syscalls.
- The main Build window path (`WorkspaceShellView.chooseDestination` →
  `WorkspaceShellState.writeStaticBuild` → `StaticBuildWorker.write`) gets the
  same panel binding (built: `chooseDestination` records
  `StaticExportDestinationIdentity.current(at:)` right after the panel; no test
  drives that path yet).
- The window after the final check is tested deterministically through
  `beforeExchange`:
  `SiteForgeTests/CanvasRendererTests/testStaticExportRaceAfterFinalCheckKeepsTheForeignItemAndNamesItsPath` and
  `SiteForgeTests/CanvasRendererTests/testStaticExportItemAppearingAfterFinalCheckIsNeverReplacedForBothTargets`.

## Amendment 1 — race after the final identity check (2026-12-01)

- Status: Approved by the owner 2026-12-01 1:43 PM EST (recommended default), as an amendment of OD-153.
  Built by lane PB2M (unverified until Codex runs the selectors above on the Mac).
- Source: review R2 finding R2-6 (Phase A); `_quick-scratch/handoff/OWNER_DECISIONS_LANE_Q.md`, 1:43 PM entry.

If something else writes the destination between the final identity check and
the atomic exchange (`renamex_np(RENAME_SWAP)`), the exchange still succeeds:
the new website is at the destination and the displaced item is at the private
`.siteforge-build-<UUID>` stage name (`.siteforge-build-<UUID>.zip` for the
zip target). The writer then:

- **detects** it: the identity of the item the exchange displaced is not the
  approved one;
- **keeps** it: it never deletes it and never reverses the exchange; the item
  stays under the hidden stage name;
- **reports** it with a specific error,
  `LocalStaticBuildWriteError.destinationChanged(retainedItemPath: String)`
  (diagnostic category `destination-changed`, value-free), not
  `destinationExists` or a generic write failure. The Build window and Website
  Preview status says the destination changed, that the website is there now,
  that the other item was not deleted and is kept at the named path, and how
  to show hidden items in Finder (Shift-Command-Period).

OD-153 deletion applies only to the device/inode-verified approved item. An
item that appears at an empty destination after the final check is still
refused by the exclusive rename (`destinationExists`) and left untouched.

Limits: volumes without exchange (`ENOTSUP`/`EINVAL`) are covered by Amendment 2;
OD-014 still does not claim protection against a hostile same-UID process.

## Amendment 2 — volumes without RENAME_SWAP and a vanished approved item (2026-12-01)

- Status: implements OD-153 and Amendment 1 on volumes without exchange (no new owner decision). Built by lane PF-F1
  (reviews R9-F8, R2-F4a, R2-F5); the "not exported" report added by lane G1 (reviews R21-F2, R19-F1). Unverified until
  Codex runs the export selectors and an exFAT/SMB check.

On a volume without RENAME_SWAP, promotion (`LocalStaticBuildWriter.replaceWithoutExchange`) moves the approved
destination aside under a fresh `.siteforge-build-<UUID>` name with a plain rename (nothing exists there, so nothing is
replaced), then moves the website in with a move that refuses an existing item:

- **Website moved in:** the moved-aside item is removed only when its device and inode are the approved item's; anything
  else is kept under that name and reported as `destinationChanged(retainedItemPath:)`, as after an exchange (the website
  is at the destination).
- **Destination taken in between** (the move-in fails): the moved-aside item is put back when the destination is free.
  When it is not, the website was NOT exported: the item that took the destination is left untouched, the user's approved
  item stays under the hidden name and is never deleted, the stage is removed, and the export reports
  `LocalStaticBuildWriteError.destinationTakenDuringReplace(movedAsidePath:)` (diagnostic category `destination-taken`).
  Website Preview and the Build window say the website was not exported, that nothing was deleted, where the earlier item
  is kept and how to show hidden items (Shift-Command-Period).
- **Approved item vanished** before the exchange (`RENAME_SWAP` fails with `ENOENT`, or the move-aside finds nothing): the
  website is created as at an empty destination (`createAtEmptyDestination`, exclusive).

A failed removal of the approved displaced item is still silent (open: R2-F4b / R21-F8). The no-exchange path assumes the
inode survives a plain rename on that volume and that `moveItem` refuses an existing item atomically (R21-F9: Mac check on
exFAT and SMB). Test: `SiteForgeTests/CanvasRendererTests/testNoExchangeReplaceWhenTheDestinationIsTakenReportsNotExportedAndKeepsTheUsersItem`
(through the `replaceWithoutExchangeForTesting` seam, which runs this path on any volume).
