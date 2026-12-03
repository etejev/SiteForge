# ADR-0169 — Automatic snapshots with pruning and the rendered (visual) version comparison

- Status: Accepted by the owner 2026-12-01 3:47 PM EST (OD-050a and OD-050b recommended defaults; D1 A). Built by lane E1S on 2026-12-01 as an unverified candidate (nothing compiled on the Windows PC; awaiting Codex verification on the Mac).
- Date: 2026-12-01
- Owners: Product / Engineering
- Decision source: OD-050 (LANE-V07 proposed default, approved 2026-11-26 8:00 PM EST); design `_quick-scratch/handoff/phaseE/E3.md` (OD-050a, OD-050b); owner decision 2026-12-01 3:47 PM EST.
- Requirements: SF-1301 (snapshots), SF-1306 (compare versions), SF-1107 (custom code never runs in Preview), SF-0301 (package).
- Builds on: ADR-0038/ADR-0039 (named snapshots), ADR-0040 (structural comparison), ADR-0042 (package members). Amends nothing in the document schema.

## Context

Named snapshots (at most 10, never pruned) depend on the author remembering to create them. Compare Versions lists structural
changes only; it cannot show what a page looks like in each version.

## Decision

### OD-050a — automatic snapshots

- Per project setting "Keep automatic snapshots when saving" (D1 A), off by default, stored in the new optional package member
  `autosnapshots/index-v1.json` (format `app.siteforge.project-auto-snapshots`, version 1, strict keys
  `format, version, documentID, enabled, snapshots`). Each kept document is `autosnapshots/<id>.json`. Entries reuse
  `ProjectSnapshotEntry` (stored name `Automatic <ISO timestamp>`; people see "Saved <date, time>").
- Only a user Save / Save As records (never autosave, recovery, migration or export): when the setting is on, the newest automatic
  snapshot is at least 30 minutes old and the document's bytes differ from it. Pruning removes the oldest automatic snapshots until the
  new one fits 5 entries, 2 MiB of automatic documents, the member-count margin and the shared 75 % package budget (document + other
  members + named + automatic). If it cannot fit on its own nothing is pruned, the save proceeds and the status bar says so once per
  session. Recording never throws into Save. The written package carries the new members; the in-memory project adopts them only when
  the write succeeds.
- Automatic snapshots never count toward, prune or rename the 10 named snapshots. Named Delete All never touches `autosnapshots/`.
  Identifiers are shared with named snapshots, so Restore (one undoable change), Review Changes and Compare Versions resolve either kind;
  an identifier in both lists marks the automatic storage damaged (recovery: Delete All Automatic Snapshots). Keep as Named moves one
  into the named list under the named rules (limit, unique name, 2 MiB).
- Older builds: the members are unknown optional members, carried through Save unchanged; their named-snapshot code ignores them.
  Package version unchanged; document schema unchanged.

### OD-050b — rendered comparison

- `RenderedComparison.swift`: each version is compiled with `StaticBuildCompiler` (development profile, custom code excluded), kept in
  memory, served through a `siteforge-compare:` URL scheme handler to an off-screen `WKWebView` (non-persistent data store, page
  JavaScript off, only that scheme navigable, an injected style stopping animations and transitions), measured, captured at scale 1 at
  the breakpoint width (Desktop 1280, Tablet 768, Mobile 390 px) and height bounded to 10.5 megapixels and 16,384 px.
- `RenderedDiff` (pure, deterministic, cancellable, off the main actor): bitmaps padded to the larger size (padding counts as changed);
  a pixel changes when a channel differs by more than 24/255; regions from a 32-px grid joined into connected areas, coarsened until at
  most 64; "No visible differences" when at most 1 % of the page differs (the approved stated tolerance), otherwise "About N % of the
  page differs in K areas".
- Compare Versions gets Changes | Visual (flag `versions.rendered-compare`); Visual shows Side by Side, Overlay (opacity) or Differences
  (areas outlined) and a focusable list of changed areas. Changing page, breakpoint, language or either version discards the result.
  Nothing is written to the project or the website.

## Consequences

- Automatic snapshots use room in the 8 MiB package; named snapshots meet `storageFull` sooner while automatic ones are kept.
- WebKit rendering and font loading timing are the main verification risk (Mac only): deterministic CSS, a 20 s timeout and the 1 %
  tolerance mitigate it. Remote subresources (if a site referenced any) are not blocked by the scheme policy.
- Flags `versions.automatic-snapshots`, `versions.rendered-compare` (owner Code Forge; removal by 2027-06-30).
- Desktop captures are capped at 8,192 px by the 1,280 × 8,192 pixel budget (`RenderedComparisonViewport.maximumPixelCount`);
  the notice states the real value (review R1-F10, lane PF-F1).
- The `versions.automatic-snapshots` flag hides the Snapshots-sheet section only; while a project's setting is on, Save keeps
  recording (open: R1-F4 / R21-F13, proposal in LANE-PF-F1).
