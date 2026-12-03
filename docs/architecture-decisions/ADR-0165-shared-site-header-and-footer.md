# ADR-0165 — Shared site header and footer (site chrome graph and per-page mode)

- Status: Accepted by the owner 2026-12-01 2:27 PM EST (all S4 recommendations D1–D12 approved). Storage, schema 28, projection, static output, Check Website and mode-change commands built by lane C3a on 2026-12-01 as an unverified candidate (nothing compiled on the Windows PC; awaiting Codex verification on the Mac). Canvas editing, Inspector section, sheets and Navigator badges: lane C3b.
- Date: 2026-12-01
- Owners: Product / Engineering
- Decision source: OD-165 (D1–D12 in `_quick-scratch/handoff/phaseS/S4.md`); owner decision 2026-12-01 2:11 PM EST ("Make a shared site header and footer", S3 D3=B)
- Requirements: SF-0303, SF-0304, SF-0308, SF-0806 (shared page chrome), SF-0309 (migration)
- Supersedes: the "independent, not a master/global chrome relationship" clause of ADR-0020 §Independent cross-page chrome reuse and the "no live-linked Header/Footer" rule (CODEX_QUEUE ~2066/~2157, VISUAL_CONTRACT ~362). Copy Header/Footer to Pages remains for independent copies (D12).
- Builds on: ADR-0018 (definition graph role in the page collection), ADR-0020 (page flow, page chrome), ADR-0009/ADR-0130 (strict schemas, migration registry), ADR-0081/ADR-0082 (translations), ADR-0072 (templates), ADR-0132 (page-following Undo).

## Context

Headers and footers are page-owned subtrees. Reuse copies them, so a site with nine pages has nine
headers that drift apart, and changing the navigation means nine edits. The owner asked for one
shared header and footer, with each page choosing Site, This page only or None.

## Decision

- Storage (D1, option A′): at most one `DocumentPage` with the new role `PageRole.siteChrome` in
  `document.pages` (route empty, name "Site Header & Footer"; not a website page, not in routes, sitemap,
  Pages list, navigation defaults, Include All Pages, Website Settings page list or Preview pages). Its single
  root frame holds at most one Header and one Footer section built from the existing `page.flow.v1` /
  `page.chrome.v1` / `page.navigation.v1` metadata and validated by the same rules; no body sections or free
  objects. `PageRole.isWebsiteRoute` (home, standard, notFound) replaces raw "not a component definition"
  filters; `PageRole.allowsPageFlow` (all but componentDefinition) guards page-flow rules. An
  ArchitectureBoundaryTests source scan ratchets the remaining raw comparisons down.
- Per page: the closed namespace `site.chrome.v1.` on the page root — `header` / `footer` = "site"
  (authored). Mode: the page owns that role → This page only; else key present → Site; else None.
  A key requires the site role to exist and forbids an own node of that role. Allowed on home, standard and
  notFound pages, including collection template pages (D6). A page without the key behaves exactly as before.
- New pages (D3): `PageCommandRegistry` `.create` sets Site for every role the site has; without a site
  header/footer a new page stays blank, as before.
- Rendering: `SiteChromeProjection` splices the site Header first and Footer last under the page root,
  producing an ordinary page. `composed` keeps canonical identities (canvas, native Preview, Check Website
  findings, Form compatibility report). `output` re-identifies shared nodes deterministically per page
  (`DocumentPage.deterministicUUID(namespace: page ID, label: "site-chrome.<kind>.<source ID>")` for nodes,
  properties, fill layers, gradient stops, form options and fluid values) through the existing graph cloner
  (`CanonicalPageGraphClone.prepare(identity: .deterministic(namespace:))`; the default stays `.random`), and
  drops the Site keys, so global per-node CSS never collides and a Site page writes exactly what an independent
  copy with those identities would (D10). Static build, Browser Preview and every language pass use `output`.
  Pages without the key are unchanged byte for byte. Current-page link state stays derived per rendered page.
  No process-wide cache: language passes share the document ID and revision, so such a key would be unsound;
  the splice is O(page + chrome) and the output clone runs once per page per build.
- Editing: the existing page-addressed commands target the site chrome graph; no new command type.
  Mode changes are single transactions built from existing commands (`SiteChromeCommandRegistry`):
  Make site (moves the source section with the same identities; D9 replace needs confirmation and pages that
  used the old one follow), Use site (D8: replaces an own copy; refused while anything else points into it),
  Detach (independent copy, fresh identities), None, Remove site (D11: remove everywhere or keep a copy on each
  page; removing the last role removes the graph). `SiteChromeComparison.matches` finds pages whose own
  header is the same after identity normalization (promote sheet pre-ticks, one-time hint, D2).
- Limits (v1, D5): no per-page overrides of shared content (Detach instead); no page variables in the
  site chrome graph; no interaction target crossing between the graph and a page; no link to the graph or to
  a node inside it. Validation refuses them; Check Website names them (`SiteChromeOutputAudit.issueFindings`)
  and warns when a Site page's content is not in page sections (`site-chrome-free-layout`).
- Schema (D7): document schema 28, always written (superseded by OD-185: since wave E2 SiteForge always writes
  schema 29, which keeps these keys unchanged). Schemas 1–27 that carry the role or namespace are refused
  (`malformedInput`); the 27→28 migration step changes nothing (existing pages keep their own header/footer as
  This page only, D2). Package format, package v2 members and persisted-history schema 4 are unchanged.
  ADR-0130 dry run and backup apply; older builds refuse schema 28 through the existing paths.

## Consequences

- One edit updates every page using Site; "used on N pages" is shown wherever a shared node is edited (C3b).
- Older builds cannot open schema-28 projects (existing refusal path).
- Promoting a page header keeps its node identities; output class names of Site pages change once (D10).
- Canvas editing, the Inspector section and the sheets are built (lane C3b): the canvas shows and edits a Site page's
  shared header/footer in place. D4 ships as slice C: Inspector style, typography, opacity/fill, advanced style,
  visibility, link and image edits work in place; Geometry/Sizing/Fluid/Container layout/Container query and formatting
  paste stay isolated (refused with Edit Site Header). Deterministic output keeps interaction identities
  (`CanonicalPageGraphClone` with `.deterministic` passes `freshIdentity: false`; lane PF-F1). New Page offers Site / None
  (`PageEdit.create(chrome:)`, lane E3M). Unverified.
- Final review R18-F1/F2 (fixed in wave G by lane G2, unverified): a click on the empty part of a shared header's content
  row selects the Header (the pass-through set reads the displayed, composed page), and a press on its bottom height handle
  is refused aloud with the site-header explanation instead of starting a gesture that does nothing.

## Reversal

Detach every page (each receives an independent copy via the cloner), delete the site chrome graph,
and drop the namespace; documents then validate as schema 27 content written by schema 28.
