# ADR-0171 — Component library file version 2 (images and fonts travel with the components)

- Status: Accepted by the owner 2026-12-01 3:47 PM EST (OD-050c, recommended defaults D4 A, D5 A, D6 A; "library file v2
  only when needed"). Core built by lane E3M on 2026-12-01 as an unverified candidate (nothing compiled on the Windows PC;
  awaiting Codex verification on the Mac). Written by the docs lane (QD, final fix wave G) from LANE-PE-E3M and the code;
  review R12-F9 noted that the format had no ADR.
- Date: 2026-12-01
- Owners: Product / Engineering
- Decision source: OD-050c (`_quick-scratch/handoff/phaseE/E3.md` OD-050c; OWNER_DECISIONS 3:47 PM entry)
- Requirements: SF-0906 (shared component libraries), SF-0805 (project fonts)
- Builds on / amends: ADR-0041 (exported library package, read-only copy, update/compare), ADR-0018 (definition graphs),
  ADR-0130 (migrating decoder); project resources are stored by `ProjectResourceStore` as before

## Context

A version 1 library file (`app.siteforge.component-library`, ADR-0041) carries only component definitions and color tokens.
Exporting a component that shows an image or uses a project font was refused by name, so libraries could not hold real
cards, logos or branded buttons.

## Decision

- `ComponentLibraryFile.versionWithResources = 2` adds one optional key, `resources`: a list of
  `ComponentLibraryResource` (strict keys `id, filename, mediaType, byteCount, sha256, data`; bytes base64 in JSON), sorted
  by identity. Version 1 never stores the key; version 2 always stores at least one file. Version 3 and later are refused.
- Version 1 is still written whenever a library carries no images or fonts, with the same keys in the same order, so such
  files keep the version 1 layout. The embedded carrier document is `DocumentSerializer` output at the current document
  schema (29), so builds before schema 29 refuse a library exported by this build ("newer schema", review R21-F7).
- What travels (export with `includingResources: true`, which the lifecycle passes): the images used by the exported
  components, and every face of each project font family they use.
- D4 A (font licences): a face whose embedding right allows web embedding, or is unconfirmed, travels with its right; a face
  marked "Editing only" refuses the export by name (`fontNotTransferable`).
- D5 A: on import, a face with the same family, weight and style as an existing project face but a different file is
  refused (`fontFaceConflict`); the same face with the same file is shared.
- D6 A (limits): a version 2 file is at most 16 MiB (`ComponentLibraryFile.maximumBytes`, the read limit), each carried file
  at most 4 MiB, at most 64 files (`resourceTooLarge`, `tooManyResources`, `fileTooLarge`). A version 1 file stays within one
  package member (4 MiB), as before.
- Reading validates the carrier one-to-one with the resources (`carriesExactly`) and each file's size and SHA-256
  (`isIntact`). Import and update put the asset commands first in the same single-undo batch as the definitions and tokens;
  identical files are reused; a file already in the project under another identity, or the same identity with other bytes,
  is refused before anything is staged (`identityConflict`, review R12-F1). The lifecycle stages the blobs through
  `installingProjectResources`; any failure restores the previous package.
- Library records (`libraries/index-v1.json`) and the document schema are unchanged.

## Consequences

- A library made in this build can carry its images and fonts; one Undo removes everything an import added.
- Not built (next wave, tracked in OD-050c): read-only protection of library-owned images and fonts (needs library index v2
  `assetIDs`/`fontIDs`), outside reusable styles travelling with components (still refused by name), style-name renames,
  "From <library>" badges, releasing assets a new library version dropped, the feature flag `components.library-resources`
  (direct callers of `exporting` default to `includingResources: false`), and an export pre-flight count.
- Older library files and v8 clipboards are converted by the same OD-167 migration as documents, but the conversion lines of
  a library import are not shown to the user (review R21-F6, open).
- Mac checks: LANE-PE-E3M "Mac verification" 6 (export with an image and a web-embeddable font → `version: 2`; import into
  a second project; one Undo; reopen; "Editing only" refusal; same-face conflict; a component without images or fonts still
  exports a version 1 file).

## Reversal

Stop writing version 2 (export refuses images and fonts by name again) and keep reading version 2 files, or refuse them as
an unsupported version; carried files already imported stay ordinary project resources.
