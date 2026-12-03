# ADR-0170 — Staged Import Assets (images, fonts, video, audio, captions)

- Status: Accepted by the owner 2026-12-01 3:47 PM EST (OD-130 recommended defaults D7 A, D8 A, D9 A). Built by lane E1S on 2026-12-01 as an unverified candidate (nothing compiled on the Windows PC; awaiting Codex verification on the Mac).
- Date: 2026-12-01
- Owners: Product / Engineering
- Decision source: OD-130 (LANE-V13 proposed default, approved 2026-11-26 8:06 PM EST); design `_quick-scratch/handoff/phaseE/E3.md` (OD-130).
- Requirements: SF-0309 (importer: staged preview, one transaction, value-free diagnostics), SF-0801, SF-0803, SF-0804, SF-0805.
- Builds on: ADR-0051 (project fonts), ADR-0100 (video and audio), ADR-0130 (migration framework; the importer part of SF-0309 it left open).

## Decision

- File > Import Assets… (no shortcut, D9 A; registry command `assets.import.present`, flag `import.staged-assets`) opens a panel for
  files AND folders (D7 A). Folders are read at most 8 levels deep, hidden files and packages skipped, symbolic links not followed,
  at most 500 files, ordered by relative path. An image found in a chosen folder goes to the asset folder of the same path (chosen
  folder name + subfolders, at most 4 levels of 40 bytes, `AssetOrganization` rules).
- Each file is read by the existing per-kind importer (`ImageImportWorker`, `FontImportWorker`, `MediaImportWorker`) with all of their
  refusals: 16 MB per file, unreadable WOFF2 (OD-060), video/audio rules (OD-100), SVG cleaning; unknown extensions are tried as font,
  media, then image. Duplicates are skipped by content hash (in the project and within the batch); a font face already in the project
  or twice in the batch is refused. Limits are projected over the included items in order: images 2,000, font faces 200, video/audio/
  captions 500, project files 2,000 and 2 GB. At most 256 MB of prepared bytes are held while reviewing.
- The sheet lists kind, name (file name only), size, folder and status with an include checkbox; fonts get a licence picker starting
  from what the file declares. Import N Assets commits ONE command (`insertImageAsset…` + `setFontAssets` + `setMediaAssets` as one
  batch) through `DocumentLifecycleController.installingProjectResources` (all blobs staged; any failure restores the package): one
  Undo removes every imported asset, the files stay as unused files (OD-101). The plan records document ID and revision and is refused
  as stale after any edit. Cancel / Esc changes nothing.
- D8 A: Import Images…, Project Fonts › Import and Video & Audio › Import stay immediate per-file imports.
- Diagnostics (`AssetImportDiagnosticRecord`, SF-0309-008): counts per kind and status, failure categories, duration; no names or paths.
- No document, package or file format change. HTML/CSS markup import stays out of scope.
