# SiteForge Development Changelog

## December 3 — Preview keyboard focus

- Closing Canvas Device Preview with Done or Escape returns keyboard
  focus to Pages in the owning workspace window.

## December 3 — Testing profiles

- Testing offers Regular Tests, UI Tests, UI Smoke Tests and Full
  Verification. Native smoke covers five editor and launch journeys.
- Routine GitHub CI pairs the complete regular target with the shared
  native smoke catalog. Manual and version-tag runs retain all native
  journeys across eight shards.
- The Preview smoke test checks that the sheet has closed before
  waiting for keyboard focus to return to Pages.

## December 3 — Hosted compiler compatibility

- The native fill type picker uses a scalar binding to avoid the Swift
  6.3.3 compiler crash while retaining fill editing behavior.
  (SF-0508-002/006, SF-0702-002/006)

## December 3 — AWS Quick Mac review follow-ups

- Legacy clipboard copies that migrate Design padding can round-trip through
  the current clipboard format. Recovered projects that migrate Design
  padding start with a fresh undo history. (SF-0306-004, SF-0308-004, SF-0309-004)
- During an active Save, SiteForge asks you to retry the resource import
  when saving finishes. This keeps the resources and their references together.
  (SF-0303-004, SF-0306-004)
- Applying a page translation keeps an existing Website Settings draft
  valid as long as the project has only changed through that sheet.
  (SF-1207-004, OD-189)
- Restoring a snapshot checks that the original files for assets it would
  bring back are available. (SF-1301-004/005)
- Website Preview and export accept authored page addresses containing
  underscores. (SF-0303-003/004, SF-1201-004)
- Editing a shared header now finds the site title in the active site
  header graph. (SF-0303-004/006)
- Fill controls fit the Inspector at compact widths, and Stack alignment
  uses a menu when the segmented control cannot fit. Navigator section
  headers expose the real button's keyboard focus to accessibility.
  (SF-0202-006, SF-0503-006, SF-0508-002/006, SF-0702-002/006)

## December 1 — AWS Quick lanes Q, PB–PF (unverified: not compiled or run; Codex reviews before committing)

Storage, export and testing
- Cancelling a save or autosave after its bytes were written no longer makes SiteForge report its own file or recovery
  artifact as changed elsewhere, and no longer leaves the document stuck in the saving state; saving while recovery
  autosave runs no longer leaves "Autosaving recovery…" with Revert disabled. (Q02, PBF; SF-0301-004, SF-0306-004)
- Export no longer replaces a folder or zip archive that another app changed after you confirmed the export; if another app
  changes the destination at the last moment SiteForge says so and keeps that item under a hidden name it shows you; on
  disks without atomic exchange nothing that appeared meanwhile is deleted, and a destination removed during export no
  longer reports "already exists". Website Preview answers extreme media byte ranges reliably. (Q03, PB2M, PF-F1; OD-153)
- On disks without atomic exchange, if another app takes the export destination at the last moment, SiteForge now says the
  website was not exported and where your earlier item is kept (hidden), instead of saying the website is there. (G1; OD-153)
- Local testing no longer accepts a result bundle whose per-test export failed; its accounting matches the hosted gate for
  skips, expected failures and equal-count substitutions across resumed segments. (QA; SF-1902-008)
- Snapshots: deleting the snapshot that keeps a project's pre-upgrade original no longer leaves a Restore Original button
  that fails; Compare Versions clears (and announces) the shown result when you choose a different version. (Q13, PB2V)

Assets, media and website output
- Uses, Reveal Usage, Replace Asset Everywhere and Delete count collection item images; Reveal Usage opens Collections on
  the item; a collection template with no published item no longer leaves a link to a missing page. (Q05)
- Importing a picture, font or video/audio file that was moved, deleted or is on a disconnected drive says so; oversized
  pictures and fonts are refused before they are read; SVG cleaning also removes CSS `image-set()` links, and pasted SVG
  must already be cleaned. (Q08)
- Exported websites show GIF images, GIF backgrounds and GIF video posters unchanged; TIFF and HEIC are named as unsupported
  with a repair; older SVGs that today's rules no longer allow are reported as needing a fresh import, not as damaged. (Q12, PBO; OD-158)
- Check Website warns when a collection's address is also a language's address, and collection warnings stay attached to
  their collection after you rename its address. (PBO)
- File › Import Assets… reviews images, fonts, video, audio and captions from files and folders and imports them as one
  undoable change ("Import N Assets"). (E1S, F2, E3M; OD-130)

Styling, components and libraries
- Style fields parse typed numbers the same way, accept the region's decimal comma, reject incomplete or hexadecimal text and
  '1.000'-style grouping; editing one shadow value no longer rounds the others; unchanged opacity or type values no longer
  attempt a commit in comma-decimal locales; container-query width fields use the same rules. (Q06, PBC, QU, PB2V)
- Component libraries: damaged, newer-format or foreign library records keep imported components and color tokens read-only
  until Remove All Library Records, are announced when a project opens and shown in Components with a repair button;
  library files can carry their images and fonts (version 2). (Q04, QU, E3M, E3U; OD-050c)
- Component copies: change values of components nested inside a copy from the Inspector or Layers, and give a copy its own
  fill, border, corners and shadow with Reset to Original; variant text can be translated. (E2M, E2U; OD-141, OD-142, OD-183)
- Inner spacing is one value: the Design inner-spacing field is gone and Layout › Inner spacing edits Frames and Sections;
  older projects (including component variants with their own Design padding) upgrade with a report of any dropped value.
  (E2M, E2U, F1; OD-167, schema 29)
- After that upgrade, imported library components that had Design padding still show as the current library version; Undo
  history saved before an upgrade that converted Design padding starts fresh instead of replaying with a new meaning; the
  upgrade summary no longer calls lossless conversions "values that could not be kept"; older clipboard copies with Design
  padding can be pasted and copied again. (G1; OD-167)

Canvas and editor
- Editor colors follow your Mac's accent color everywhere; error text uses the system red; the toolbar uses native buttons
  with Preview as the one accent button; canvas bars match the viewport bar; Dark mode decorations stay readable; Check
  Website shows unsupported and blocked findings in the warning color. (PB2V)
- Canvas: less redrawing while panning/zooming and dragging handles (partial — not measured yet); inline text editing hides
  the committed text so deleted characters disappear at once; editor-only Object Outlines (View › Object Outlines); colors
  refresh on Light/Dark, accent and Increase Contrast changes. (PBV, PBM)
- Canvas: clicking a Header's or Footer's empty area selects it; new Headers and Footers are a light gray-blue band with 24-pt
  inner spacing and can be made as short as 72 pt, and a too-short height says why; resizing a text box no longer shows a
  duplicate outline; objects placed by a container can be resized but not moved by pointer, arrow keys or menus; Tablet/Mobile
  drags change only that screen size. (PBC, PBM, PB2M)
- On pages with page flow a container's opacity fades its contents with it, as in the exported page. (F1, F2; OD-157)
- Inspector reorganized into Properties, Interactions and Accessibility panes with collapsible sections in a fixed order;
  nothing selected shows the page's settings in every pane; one name, Website Settings, everywhere. (C1)
- Left sidebar: Pages lists a Website section, grouped pages and the open page's Header/Body/Footer contents; Layers is a
  collapsible tree with kind icons, badges and reveal-to-selection; drop before, into or after a layer; layers can be renamed
  and locked as single undoable steps. (C2, C4, C3b)
- Shared site header and footer: Page › Header & Footer chooses Site, This page only or None; Make this the site header…
  pre-selects matching pages; edits on any page change every page; Edit Site Header for moving and adding objects; export,
  Preview and Check Website write it on every page; New Page can start with or without it. (C3a, C3b, E3U; ADR-0165, schema 28)
- Command registry: every website sheet and the Rename Layer…, Lock, Header/Footer, Import Assets…, automatic snapshots and
  visual comparison commands are in Quick Open (⇧⌘O) and the menus; menus update enablement as the selection changes;
  View › Move Selection 1 px / 10 px use ⌥⌘ / ⇧⌥⌘ + arrow. (E1U, F2; ADR-0166)
- Snapshots › Keep automatic snapshots when saving (per project; at most one every 30 minutes; 5 newest kept); Compare
  Versions › Visual renders one page of two versions side by side, overlaid or with changed areas marked. (E1S, F1; ADR-0169)

Collections and languages
- Collections: export items to CSV or JSON in a form Import reads back; bound layers show their field on the canvas; field
  defaults for new and imported items; item text can be translated per language with lists in the same order everywhere;
  imports are bounded by the bytes actually read. (E1D, E2U, E3M, E3U, Q10; OD-080)
- Languages: right-to-left websites can be edited directly on the mirrored canvas (Mirror Layout on by default); page names,
  titles and descriptions can be translated; dates and numbers in collection pages follow each language's format (new
  `formatNumber`), with a sample in Languages; adding a language whose address is a collection's address warns. (E1U, E3M, E3U, QU; OD-090, OD-091)
- Page titles and descriptions are translated in Website Settings beside the page's own values (one undo step each); the
  Inspector's Page scope › Search & Sharing shows how many languages have them. (QZ; OD-189)
- Collection CSV export says that cells starting with =, +, - or @ are written as authored and spreadsheet apps may treat
  them as formulas; the file itself is unchanged. (QZ; OD-190)
- Footer: sections are built from typed content (heading, links, contact and address lines, optional local QR) in one
  undoable change, including your own lines from Add Footer Section; links to removed sections and blank labels are refused;
  the live Flow preview's resting gradient matches the exported site. (Q09, QU, PBC)

## Gradient ramp editing

- Click a color dot on the active gradient to open macOS Colors, or drag it
  to move the stop. The stop menu can reach stops that share a position.
  Stop Details exposes exact position, hex, alpha, and stop order.
  (SF-0508-002/005/006, SF-0702-002/005/006)

## November 27 — Native testing and editor repairs

- Project preference actions stay visible while the form scrolls or a draft
  notice appears. (SF-0206-006)
- Value Sources announces the winning value and its source on its disclosure
  button. Responsive Audit exposes the explanation on the visible text.
  (SF-0704-006, SF-0606-006)
- Naming a query container for the first time reports whether its width is
  available to child rules. (SF-0605-006)
- The compact Inspector scroll stays inside its split pane, including when
  a gradient has six editable stops. Compare Versions exposes its controls
  under one named accessibility group. (SF-0401-006, SF-0508-006, SF-1301-006, SF-1306)
- Testing checks the exact result of each selected case across resumptions.
  An unexpected skipped or missing case prevents a passing run. (SF-1902-008)
- Toolbar Undo and Redo use document history. The Component menu updates
  insertion availability for the definition being edited. (SF-0306, SF-0901)
- The Snapshots sheet exposes its controls and empty state to accessibility.
  Preview safely handles unusually large HTTP range endpoints. (SF-1301, SF-1201)
- Website build checks reuse component expansion and index image references.
  (SF-1101-007, SF-1206-003)

## November 27 — Regular-suite regression repairs

- Projects with local snapshots reopen when macOS file coordination returns
  the public alias of their canonical private path. (SF-0309-004, SF-1301-005)
- The Chrome test driver sends keyboard events without the optional native
  key code that hid the headless page on Enter. (SF-1105-006, SF-1106-006/008)
- Detaching a component preserves an explicitly empty slot. (SF-0903)
- Collection-page titles use the same HTML escaping as published content.
  Exported interaction buttons become usable as their handlers load.
  (SF-1003, SF-1105)
- Package opens reuse validated migration bytes, and responsive audits reuse
  the scene's resolved page. (SF-0309, SF-0606)

## November 27 — Faster local test feedback

- Testing defaults to affected features and offers a three-journey native
  smoke run for the editor. (SF-1902)
- The local collector applies test timeouts. Scale checks stop once a budget
  fails and retain their original thresholds. (SF-1902)
- Local testing builds for the architecture that will execute the suite. (SF-1902)
- Connected export indexes navigation owners once per page. (SF-0501-007)

## November 27 — Full Verification recovery

- Full Verification retains regular results when macOS blocks UI automation
  discovery. The overall result still requires both test targets. (SF-1902)

## November 26 — Quick candidate integration

- New, unnamed projects report “Not saved yet.” (SF-0201, SF-0204)
- Testing distinguishes a stale installed build, unavailable XCTest automation
  and unresolved test selections. The report retains the discovery log. (SF-1902)
- Project-open capacity accounting avoids retaining serialized copies of all
  pages. Transform preview avoids preparing the same unsnapped operation twice.
  (SF-0204, SF-0405)

## November 25 — slot editing integrity candidate (unverified)

- Preserve responsive positions when content moves between ordinary and slot
  coordinates, including inherited mobile values.
- Resolve editing origins from each component copy's actual rendered slot layout.
- Strengthen sample bounds checks and browser-test prerequisites; correct a test
  compilation error and the isolated effect preview's navigation callback signature.
- Focused/native/full testing and installation remain pending; this candidate has
  not replaced the verified local app (SF-0903-003/005/008, SF-0308-003/005,
  SF-0602-003/008, SF-0204-004/008, SF-1201-004, SF-1902-007/008).

## November 25 — Aurora Flow showcase recipe candidate (unverified)

- A reproducible recipe builds an editable Home/About/Contact Aurora Flow
  website through ordinary commands: flowing-gradient hero, glass header and
  cards, theme-aware tokens and an About/Contact/QR footer. Copy and
  destinations are fictional examples.
- Two core tests check validation, responsive frames, offline output, QR
  decoding, save and packaged-template loading. They are not yet executed.
- The Start screen can offer Aurora Flow once its reviewed sample is bundled;
  until then the card stays hidden.
- Hosted CI now lists both fast-style UI journeys and opens Safari for the
  gradient journey. Shipped behavior is unchanged
  (bounded SF-0204-002/003/004/005/006, SF-1605-008).

## November 22 — fast styling candidate (acceptance in progress)

- Fill, border, radius and opacity controls are brought forward, with visible
  native sliders and precise fields. Shared color editors provide hex, Alpha
  sliders and owned preview/commit/cancel across quick and advanced targets.
- Gradients have a visual stop ramp. Corrected physical diagonal geometry,
  native device-Preview spatial painting, inside border width and grouped opacity.
- Native gesture, history, pixel and browser receipts are retained. An unchanged hex reconciliation
  was found creating a hidden preview; its native opacity/ordered Undo/Redo
  replay passed. Colors order-out lifecycle cleanup is in focused replay. This candidate is not installed yet (bounded
  SF-0506-001–008, SF-0508-001–008, SF-0701-001–008).
- The authorized interactive gradient/footer/QR/Aurora Flow expansion now has native configuration controls, a local bounded displacement
  runtime, responsive ordinary footer groups, local decoded QR authoring and
  optional dark website color variants in the candidate. Focused model/footer/
  resource checks passed at their exact source; actual runtime/visual and fresh
  showcase acceptance remain pending. It is not yet a shipped feature. Final full gate,
  verified installation and reviewed local commit remain required.

## November 22 — native UI consistency and system grays

- Native surfaces use macOS system grays and semantic labels/separators while
  website paper and authored website colors keep their project values.
- Testing has equal Start peers, stable Pause/Resume/Cancel geometry, concise
  scope and outcome text, readable selected history and live paused status.
  Full run IDs/selectors remain in details and exact report routing is preserved.
- Testing and its monitor follow app appearance, including Light preview and
  Cancel. Thin rounded native blue progress remains readable when inactive.
- Main windows fill the usable desktop; auxiliary ownership and supported
  compact Testing sizes are independently verified. Local reports reopen from
  the installed Settings/CLI entry points (bounded SF-0201-003/006/008,
  SF-0206-003/006/008, SF-1607-006/008).

## November 21 — deleted and renamed test scope fixed

- Affected testing includes deleted files and both paths of a rename, including
  identical contents. Missing classes/methods block before execution.
- CLI and Testing show the same affected base and unresolved choices. Headless
  changed scope validates fresh products without opening a viewer.
- Regular Testing retains a named tooling ledger/log alongside its XCTest report;
  prepared inputs avoid a separate test-host Documents prompt (SF-1902-007/008).

## November 21 — native Testing window installed

- Settings → Advanced → Open Testing opens a native window before a run exists.
  It previews regular, UI, exact/affected and full scopes, and reconnects retained
  reports. Local test commands open this same window for review and Start.
- Preparation shows the current operation once and real compiler activity.
  Compatible measured timings support labelled estimates; discovered inventory
  supplies case counts. Missing timing evidence stays explicitly unavailable.
- Local test commands share the app's floating progress and run ownership.
  Pause retains completed cases; Resume selects unresolved prepared methods.
  Cancel also works while paused. Native journeys and safe resume pass;
  native controls, retained reports and verified installation pass (SF-0206-002/003/004/006/008,
  SF-1607-002/004/008, SF-1902-007/008).
- Run Details uses one accessible native button; paused activity stops and
  confirmation labels fit equal fixed controls.
- `./sf watch` builds after edits. Unmapped `./sf test changed` asks for an
  explicit scope instead of automatically starting the full suite.

## November 21 — native interface redesign installed

- Start presents Blank, Starter, and Aurora with a sidebar for Open Project,
  authorized recents, Recovery History, and App Settings. Project opening,
  failure, and recovery use the same layout. Recovery discard asks for confirmation.
- The workspace has a left tool rail, matching Navigator and Inspector tabs,
  and one toolbar action for Website Settings. Page rows reveal actions on
  hover or keyboard focus. Design shows the current Page Background with no
  object selected. Actual Size and Fit Document are available in View.
- App Settings shares its layout with the project’s Website Settings. Website
  Settings has a sidebar for shared defaults and individual page metadata.

## November 15 — local component usage notes

- Component Details shows and edits optional plain-text usage notes.
  Open the same Details sheet from Components or a selected linked copy.
  Apply and Clear use document history. Cancel or Escape discards the draft.
- Duplicate creates an independent definition with the same notes.
  Compatible local transfer preserves notes and reuses a definition only
  when its notes and the other definition content match (SF-0907-001/002/003/004/005/006/008).

## November 14 — native keyboard closeout

- Page Editor invalidates Edit → Select All for the exact focused page
  draft. AppKit still owns the selection action (SF-0203-006,
  SF-0303-006, SF-1503-006).
- Navigator and Inspector tabs, page rows, and standard viewport controls
  use one native focus target per control to avoid extra Tab stops
  (SF-1505-006).

## November 14 — connected spacing editing

- Connected Inner Spacing and Link Spacing keep unsubmitted values tied to
  the screen size where editing began. Switching widths shows current
  committed values in clean fields, preserves title and Contents drafts,
  and explains when a spacing draft needs to be canceled and re-entered.

## November 14 — connected height editing

- Connected Header and Footer height edits stay with the screen size where
  they started. The Height field shows the current screen size and explains
  calculated height. A drag back to the starting height leaves the inherited
  value and history intact.

## November 14 — local verification recovery

- Page Editor publishes focused page-name and route draft context to the
  scene for native Edit → Select All validation. Exact UI replay is pending
  (SF-0203-006, SF-0303-006, SF-1503-006).

- An unreadable in-scope directory now produces a redacted scanner finding
  and fails repository verification (SF-1902-007/008).
- The Inspector UI journey uses the native Window > Fill command to restore
  its original width after the 1280-point pointer resize. The full-width and
  minimum-width checks passed on replay (SF-0201-006/008).

- The repository credential scanner prunes its existing generated-directory
  exclusions before traversal. Seeded checks exercise every exclusion and
  verify that nested in-scope files are still scanned (SF-1902-007/008).

## November 9 — targeted closeout checkpoint

- UI acceptance now resolves the live Selection menu action after verifying
  foreground ownership and selected identity. The compact Inspector journey
  drives the actual resize edge past the existing minimum and asserts the
  native clamp without widening its width tolerance.
- All four failures from the completed ordinary full run passed exact replay.
  The URL and component journeys passed unchanged. No fresh full local gate
  was run after the fixes; this is a targeted checkpoint, not full acceptance.

## Pending closeout —2026-11-02

- Native Preview Header/Footer containers now own their actual child views
  according to canonical ancestry, instead of exposing overlapping background
  AX leaves. Ordinary pointer, keyboard, Escape/focus and real destinations pass
  both exact journeys511.484s/50.786s. Popups fill their resolved navigation
  allocation, fixing the430-point10-point center drift without moving authored
  geometry. Final-source checks pass4 code plus1 UI;19 originals were reviewed.
  No host replacement, browser/compiler change or fake accessibility target.
  All27 original failures have focused passing receipts; full closeout is pending.

- Browser comparison retains a genuinely all-closed pixel baseline separately
  from the deliberate Header-to-Footer exclusivity handoff. The original full
  selector passes972.799s with all four pixel comparisons zero. A bounded public
  snapshot transfers exact receipt chunks without repeated AX traversals.
  Storage-backed Aurora and Related Page retries pass2/2;23 originals across
  these three journeys were visually reviewed. Two native Header failures remain
  paused under OD-029; no complete milestone or replacement full gate is claimed.
- Stable-source full verification completed with1026 passed,27 failed,3 explicit
  owner-session skips; repository/build passed. Strict browser pixel journey
  passes in the inventory; native Header pointer and remaining failures in the
  [classified repair inventory](evidence/SF-LOCAL-BUILDER-FULL-INVENTORY-20261102.md)
  still block completion. No commit/push or release claim.
- Component search/filter controls now use the shared inset Inspector section;
  both exact overflow journeys pass. Where Used activates across its bounded
  visible row, closes Details and selects the original linked instance
  (SF-0901-006); exact replay passes1/1,33.692s. No document mutation shortcut.
- Generated narrow menus use intrinsic details-content overlap on supporting
  browsers, preserving page flow, canonical alignment and upward Footer
  placement; the shared navigation runtime is unchanged. Two focused compiler
  checks pass. Full native/browser visual acceptance remains in progress.
- Strict Safari diagnostics transfer encoded bounded messages to avoid native
  Inspector AX string truncation/link splitting; all DOM, focus and exact-pixel
  assertions remain required. No release/completion claim is made.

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

## Website Escape diagnostic coverage — Partial,2026-11-02

FINAL: the new actual-pixel gate fails1/1,106.962s in
`focused-8bc86f35-54f4-494c-985e-15d9244794b0`:1855/33600 former-panel
pixels differ after Escape (allowed33), while DOM/focus/hit checks pass. A unique
visible fixture prefix rules out an older Home document; the exact recording
frame shows the same residue. Earlier assertion-only passes below are NOT the
current method's acceptance. No active run; no accepted visual fix. Preserve
this failure and the pixel gate. See the focused receipt's Final pixel gate
section for original filenames, interrupted scaling attempt and next bounded
same-artifact/non-RDM investigation. No full gate/Git/install was run.

- Added root/nested runtime-reference and real Preview HTTP-byte regression.
- Added passive actual-browser event/DOM/frame correlation and screen-before-
  Inspector capture. Real Escape closes DOM and restores focus; screenshots
  still show panels, so no visually fixed menu is claimed.
- Removed an explicit closed-CSS experiment after visual review disproved its
  effectiveness. Preserved production runtime and strict native013 assertions.

## 013 bounded pointer/browser observations — Partial,2026-11-02

- Added short public-control diagnostic companions without weakening strict013.
  Ordinary Header XCUI click still fails; independent Footer pointer, keyboard,
  Escape/focus and About navigation work. Native hits/coordinate conversion agree;
  public remote AX hit discovery is unavailable. No further control/host rewrite
  retained; temporary logging and unsuccessful bezel experiment removed.
- Corrected Safari Width typing to use its actual unique label/title rather than
  an empty identifier. Exact measured CSS width now drives one bounded rounding
  correction instead of a universal+1. Independent320/430/768 browser journey
  passes1/1; current-control regression1/1 and final test compilation pass.
- Original-resolution review still finds panels painted after Escape despite
  passing focus assertions, and long titles ellipsize. These remain explicit
  visual/behavioral gaps, not a completed013 or general-usability claim.

## 013 native control focus correction — Partial, acceptance pending

- Correlated tracing rules out a native key invoking Safari: the correct Down
  reaches the active Preview sheet, but its SwiftUI focus proxy does not open
  the menu. The earlier Safari image was a post-teardown frame returned by
  unlimited video extraction tolerance. Temporary observation is removed.
- Native content navigation now uses one genuine popup/menu with native first
  responder and actual cell accessibility metadata. Existing immutable actions,
  document-modal host and browser/compiler/export paths remain unchanged.
  Stale/unavailable/tracking-replaced items and teardown are neutral; the live
  activation point follows actual screen geometry without fake role/window/frame.
- Actual Header Down opening and Escape/focus now pass. Initial pointer readiness
  still fails, so013, Footer/destination and measured-Safari acceptance remain
  incomplete. Final affected code checks2/2; current distinct code42, native7/8
  baseline. No full gate, delivery, Git operation or new feature.

## 013 bounded Preview-host experiment — rejected and removed

- The owner-approved AppKit-owned native Preview host passed two isolated
  event/lifecycle diagnostics but did not improve the real content Menu's
  hittability or Down Arrow activation. Removed only that experimental
  presenter/controller and its two dependent tests; restored preceding SwiftUI
  document-modal hosting and retained independently valid modal canvas handling.
- Archived exact experimental source/tests and all failure evidence outside the
  repository. Incremental cleanup compilation plus the existing modal
  accessibility regression passes1/1,0.640s. No unchanged long UI retry/full gate.
- Recording review finds SiteForge Preview focused before the failing key and
  Safari foreground afterward, before the test's Safari branch. A single
  foreground/key-dispatch trace is recommended, NOT started. No root cause,
  complete013 acceptance, new architecture, delivery or Git operation is claimed.

## 012–016 bounded acceptance corrections — IN PROGRESS

- Native Preview fits resolved page width and scrolls tall pages instead of
  shrinking real navigation controls into full-page thumbnails.
- Adaptive viewport controls reserve the existing compact-control height so
  Inspector focus does not shift the canvas. Preview navigation replaces its
  canvas-only proxy text, and repair controls forward keyboard activation to
  their existing action. Native Settings queries accept the exact system title
  spellings without changing production command availability.
- Canvas accessibility children, direct hits and retained actions respect its
  own window's attached sheet, restoring after dismissal without blocking other
  windows. Its exact regression passes; this does not establish Preview menu
  pointer acceptance.
- Distinct targeted code evidence41 methods passes across corrected runs;
  seven of eight native journeys pass.013 remains under correction
  with failures and original-resolution evidence retained. No full verification,
  completion, installation, commit or push is claimed.

## 2026-11-01 —012–016 bounded acceptance started

- Build-for-testing now passes after making the new invalid-size fixture's
  infinity explicitly CGFloat. Exact36 code methods initially31 pass/five fail;
  only the failed five reran and pass5/5. Corrected Header-specific CSS assertions
  that matched an independent Footer, initialized two real viewport fixtures,
  and bounded arithmetic comparison to one floating-point ULP—not visual slack.
- Extended the existing013 journey with native/measured-Safari Footer checks and
  existing014 journey with actual1280/wider-window states. Original reference
  renders01/05/12 were located externally and inspected. Native execution is
  blocked: one exact attempt timed out on fresh macOS authentication before any
  UI method. Run ended, no retry; eight native methods remain unexecuted. No
  runtime original/visual/full acceptance claimed.

## 2026-11-01 —016 source integration closeout, acceptance deferred

- Legacy Design color/box drafts now retain captured context across display
  refreshes; successful commits acknowledge only their own field. Clean defaults
  do not become drafts. Save/Preview preflight can commit valid owned input before
  snapshot; clean-only navigation never commits. Stale/invalid/IME input remains
  visible, with Escape recovery and truthful color draft accessibility values.
- Shadow tuple parsing no longer discards invalid/empty/extra components.
  Equivalent box-style commits acknowledge no-change without new history or a
  permanently dirty valid field.
- Preview's retained artifact checks live project identity at Open/Export/build
  boundaries without requiring a newer revision or changing snapshot bytes.
  Check Website exposes active local-write status instead of restarting it.
  Silent dismissal no longer leaves a taskless Writing phase; completed/cancelled
  writes clear obsolete Wait guidance.
- Seven new code methods and one refined existing native journey are UNRUN. One
  current handoff/matrix replaces competing current summaries while preserving
  historical receipts. No build, tests, visuals, verification, commit or delivery.

## 2026-11-01 —015 Preview/Check Website repair, source only

- Shared findings show severity, explanation, repair and one safe existing-editor
  action. Exact attempt/context/target and clean drafts are checked before
  navigation; panels close only after live selection/renderer adoption.
- Preview distinguishes latest findings from last successful output. Refresh is
  explicit and Export retains its exact successful snapshot. Long findings
  scroll independently of footer actions; editor section/focus restoration is
  identity-guarded. No automatic content repair or new output capability.
- Five new code methods and one native journey are UNRUN. No compiled, visual or
  full-gate acceptance;015 remains IN PROGRESS. Existing work preserved.

## 2026-11-01 —014 stable Inspector, source only

- Shared measured tab demand respects existing pane/canvas budgets; actual pane
  geometry retains full labels or explicit native overflow. Scaled text gets
  adequate strip height, without a second row or smaller type.
- Leading full-width Inspector cards and label-based adaptive fields/actions
  refine the selected-object header, Header/Footer, Text appearance/typography
  and component copy/recovery surfaces. Commands, drafts, IDs and data unchanged.
- Four code tests and one future native journey added; one overflow regression
  refined. All UNRUN. Source review only, no build/visual/full acceptance.

## 2026-11-01 —013 source consistency and usability review

- Shared native/output allocation and preflight now use actual destination
  availability, matching Menu visibility. Empty links reserve no navigation slot;
  unavailable links preserve disabled intent without a phantom Menu budget.
- Existing Header/Footer controls explain empty/missing pages and constrained
  custom rows in plain language. Authored values/IDs and title line policy remain.
- Refined the existing nine code methods and one future native/Safari journey;
  all UNRUN. Both source usability passes finished; acceptance remains deferred.

## 2026-10-30 —013 narrow chrome, source only

- Eligible automatic Header/Footer phone rows reserve Menu space before default
  title shrink in shared native geometry and continuous connected CSS.
- Custom/authored constraints and hamburger-off remain; existing settings explain
  insufficient room. Hidden/missing links cannot create an empty decorative menu.
- Nine code methods and one native/Safari journey added, all UNRUN. No build,
  checks, visual acceptance or verification under the execution pause.

## 2026-10-30 —012 usability and language, source only

- Continuation clarifies original components versus linked/independent copies,
  scoped counted reset, missing-data/custom-value recovery and default contents.
  Edit original component is directly available in the shared Design/Content
  Inspector; exact-copy return and all command/confirmation guards are retained.
- Reusable-style creation names its solid-color/opacity sample instead of
  implying full appearance transfer. Comparison counts name objects with custom
  values and explain zero; reset/conversion help identifies removed values and
  inheritance. Applied edits no longer announce themselves as saved.
- Three further code methods plus native journey/locator refinements are UNRUN:
  total012 source coverage5 code +1 native. No new execution or visual claims.

- Reuse Formatting is directly available in the selected-object Inspector header;
  the same guarded commands and mixed/skipped feedback are preserved.
- Assets shows Import Images as a named action rather than an icon alone.
- Layout uses Inner spacing, Space between items, Exact size, Fill available
  space, Fit content and Smooth scaling; search keeps technical aliases.
  Responsive and component source labels identify which value wins.
- Site & Page Settings entry names agree; Settings headers visibly separate
  app-local preferences from saved website content. Check Website and local
  Preview copy preserve unsupported-output and no-publication boundaries.
- Initial four source passes reviewed. Two model tests and one native journey added
  UNRUN; no later build, check, test, screenshot or full gate is claimed.

## 2026-10-30 — Targeted managed-title output correction

- Header/Footer titles retain their semantic node, full accessible text and
  editable identity while a neutral render-only text box applies a complete-line
  limit from resolved height/current line height and the native horizontal inset.
  Long fixed-height titles show ellipsis rather than a clipped second line in
  the measured current Safari path. Ordinary multiline body/control paths stay
  unchanged; hidden titles remain hidden. Six code methods and one focused
  matched-width UI journey pass;15 originals inspected. Broader parity/full gate
  remain deferred. This receipt does not verify subsequent012 usability source.

## 2026-10-30 — Bounded native acceptance corrections (in progress)

- Custom-width input no longer mistakes AppKit's committed formatted echo for
  a new draft. Comparison and chrome-copy sheets expose their real children
  and named status/source values to accessibility.
- Native raster/text layers retain shared geometry when canvas validation
  resizes the viewport; artboard masks convert once during reprojection and
  fresh-plan adoption. Three scoped regressions pass and corrected originals
  were inspected. All eight focused native journeys pass.
- Preview now accepts valid named HTML pages without requiring a synthetic home
  route; exact bytes, missing-root404 and HTTP security boundaries are tested3/3.
  Real Safari/export cancellation/save/reopen passes. Browser fixed-height title
  overflow still differs from native truncation and remains explicit follow-up.
  No broad gate, commit or workflow completion is claimed.

## 2026-10-29 — Focused acceptance corrections (in progress)

- Text activation now establishes nested selection scope before creating the
  inline draft; selection cannot immediately end a newly started editor.
  Inspection-width changes reject retained IME composition even when the native
  responder has changed. Existing duplicate-draft and new IME regressions pass.
- Corrected invalid test fixture ownership/deletion, breakpoint requests and
  output-layer expectations without relaxing canonical validation or persistence
  assertions. All 56 new code methods pass; native/visual acceptance is pending.
- Consolidated duplicate no-change handling while preserving established status
  wording. [Focused receipt](evidence/SF-LOCAL-BUILDER-007-011-FOCUSED-ACCEPTANCE.md).

## 2026-10-29 — Connected fluid website output (source only)

- Replaced the blanket connected-fluid export blocker with a closed adapter in
  the existing compiler: real clamp-driven dimensions/spacing, semantic flow,
  typed Stack/Grid policy, neutral padding wrappers and retained override/
  managed-geometry precedence. Fixed/nonconnected paths remain unchanged.
- Added conservative, node-specific blockers for unrepresented intrinsic,
  containing, Grid compression and coupling cases. Existing positioning/root/
  clipped-menu/dependency safety remains; no page is silently omitted.
- Added eleven code methods and one ordinary native Safari/export-cancel/reopen
  journey as UNRUN source. No execution or visual certification under the hold.
  [Evidence](evidence/SF-LOCAL-BUILDER-011-CONNECTED-FLUID-OUTPUT.md).

## 2026-10-29 — Independent Header/Footer reuse (source only)

- Added native Copy Header/Footer to Pages action and compact target sheet with
  explicit unchecked choices, existing-role status/counts and independent-copy
  explanation. Completed copies remain ordinary editable Header/Footer content.
- Shared page-duplication remapping now prepares fresh owned graph/layer IDs for
  one atomic add-missing transaction, retaining same-project references, body/
  route/metadata identity and responsive/fluid intent. Existing chrome is always
  kept; no Merge/Replace or global live linking. Background dependency checks,
  stale/draft/IME/cancel guards and renderer-adoption feedback protect the action.
- Added eleven code methods and two native journey sources, all UNRUN. Owner
  execution hold remains; no runtime or visual acceptance is claimed.
  [Evidence](evidence/SF-LOCAL-BUILDER-010-PAGE-CHROME-REUSE.md).

## 2026-10-29 — Formatting reuse (source only)

- Added compact native Edit/Inspector Copy/Paste Text Style and Appearance
  actions using a strict private canonical envelope and the existing atomic
  Design registry/history path. Preserve geometry/content, omitted/defaulted/
  authored values, token/style references and target-owned layer identities.
- Added common-bundle/mixed-source feedback, explicit incompatible subsets,
  bounded background image-resource validation, stale/cancel/draft guards and
  renderer-adoption completion status. Normal text shortcuts are unchanged.
- Added fifteen code methods and one native journey, all UNRUN. Same-project,
  base Default-state scope only. No build/check/test/visual execution under the
  owner hold; mandatory acceptance remains deferred.
  [Evidence](evidence/SF-LOCAL-BUILDER-009-FORMATTING-REUSE.md).

## 2026-10-29 — Responsive layout review (source only)

- Extended the existing Compare interface with typed horizontal boundary Review
  suggestions from shared scene geometry, exact width/clip measurements and
  winning sizing provenance. Hidden/structural chrome and overflow-visible
  parent boundaries are excluded; deliberate intent is not diagnosed as an error.
- Added native Review element, refresh/cancel/progress/empty/error guidance and
  identity-gated exact-width selection/Inspector navigation. Ordinary existing
  controls remain the only correction path; derived reviews do not enter history
  or package state. Presentation is capped with an explicit total, never false green.
- Added ten model/integration and one real-control UI journey as UNRUN source.
  No build/test/check/visual execution under the renewed owner hold; mandatory
  later acceptance is deferred. [Evidence](evidence/SF-LOCAL-BUILDER-008-RESPONSIVE-LAYOUT-REVIEW.md).
- Reconciled007's real partial receipts: built, initial3/9 passed; fixture rerun
  4/6 passed with two failed methods. Missing defaults and owned recovery paths
  were corrected; latest viewport initialization fixes remain unverified.

## 2026-10-28 — Custom responsive inspection width (initial source receipt)

- Added native scene-local CSS Width entry with Return/valid blur commit,
  Escape restore and bounded invalid/stale/IME feedback. Presets remain exact
  reference actions; effective scope follows the existing half-open ranges.
- Routed actual width through responsive layout, Inspector, insertion and native
  Preview; comparison now prepares three references plus a distinct current sample
  asynchronously with identity/cancellation guards. Canonical geometry/history
  and package data do not store inspection width.
- Shared exact half-open static media conditions remove fractional boundary gaps.
- Nine model/integration tests and one native UI journey added as UNRUN source.
  Subsequent historical build/partial test execution is reconciled above; no
  current acceptance or app/browser/visual result is claimed.
  [Evidence/limitations](evidence/SF-LOCAL-BUILDER-007-CUSTOM-RESPONSIVE-WIDTH.md).

## 2026-10-28 — Verified local authoring/preview checkpoint

- Final ./sf verify passed:785 unit/integration +151 UI =936 passes,0 failures,
  three intentional owner-session skips. The three repaired journeys also pass
  focused3/3; their nine original screenshots were visually inspected.
- Completed the bounded ten-workflow batch and separate Page Background paint
  prerequisite. Native scrolling/focus, structural Root semantics, page paint
  and sRGB conversion are proven without weakening canonical/history assertions.
- Security, traceability440, architecture, build and diff checks passed. No
  publish-during-update or invalid-view-geometry messages were found in this run
  log.72 runtime QoS warnings remain recorded, not claimed fixed.
- Local checkpoint only; no push, installation, release or owner project edits.
  Earlier pending/failure/authentication notes below are retained history.

## 2026-10-28 — Final batch acceptance interaction corrections

- Owner completed native authentication; the corrected Fluid, Site Settings and
  blank-canvas/material journeys pass3/3 (07cad6e0). All nine original screenshots
  were inspected; canonical values, visible native controls, artboard/grid and
  real selection/render alignment agree. Final coherent full gate remains pending.

- The three corrected journey sources compile. Their focused run6c4a1ac5 hit a
  fresh macOS Enable UI Automation authentication timeout before any UI method.
  No runner remains; owner presence is needed for one isolated retry. No tests
  are claimed passing from this initialization failure, and no commit was made.

- Completed full acceptance:785 non-UI passes; UI148 passes,3 failures and3
  intentional owner-session skips. The failed gate is retained, not called green.
- Older fluid and Site Settings journeys now reveal native controls within their
  actual scroll view before strict pointer/focus checks, reusing the shipping
  workflow. No production geometry or command bypass is introduced.
- Blank Layers coverage now permits the canonical structural Root with explicit
  Page structure status, while requiring zero canvas objects/selection ghosts;
  real insertion must create exactly one matching selected layer/render identity.
- Targeted checks and final full verification remain pending. No push/install.

## 2026-10-27 — Preview/export integration, source batch 10 (acceptance pending)

- Current full acceptance exposed manual Recovery History using a non-cancellable
  launch status. Its read-only review now offers real Cancel and retains recovery
  bytes; the affected regression passes. Typography parity/recovery tests now use
  the shipping text-storage initializer and exact validated replacement identity.
- Five output integration methods and three corrected methods pass focused
  coverage. Owner authentication retry succeeded; all twelve changed/prerequisite
  UI methods now pass affected acceptance. Final full gate remains pending.
- Visual review caught missing page paint despite correct Inspector state.
  Structural Page Background now uses the shared immutable paint/tile/Preview
  path without creating a canvas object or ghost. Normalized native fill and
  gradient channels use explicit sRGB. Exact 1x/2x pixels and actual-app page
  pixels pass; Transparent/None restores the unpainted editor page surface.
- Native Settings scrolling/draft notices, Image field insets, font-search focus,
  live browser status and native document Undo ownership were corrected without
  weakening assertions. Nothing is committed, pushed or installed yet.

- Preview/Refresh completes one draft boundary; native Preview Refresh and
  static export reject invalid drafts without changing committed content.
- Export pins the selected immutable snapshot before the destination panel.
  Stop/replacement cancels owned pending writes, with cooperative staged cleanup.
- Shared worker resource resolution validates package/document ownership and
  original bytes; stale build/profile completions cannot replace newer feedback.
- Owner approved current-source full local acceptance and a reviewed local
  commit. Nothing is pushed or installed; normative modules remain Partial.

## 2026-10-27 — Global Settings and lifecycle clarity, source batch 09 (unverified)

- Settings retains one global destination model and shows unsaved Appearance/
  Canvas drafts across its existing pages, with Review and Cancel Drafts actions.
  Fixed geometry/cards remain unchanged; there is no project/workspace scope or
  release-channel selector. Advanced testing remains manually triggered.
- Cancel reloads the latest saved preference, not an outdated cache. Restore
  Previous cannot replay history over an external preference or discard a draft.
  Unknown records stay untouched, and default-reset wording now names Dark.
- Recent-project operations are ordered within the launch controller; failed
  refresh retains the last valid list. Expired Open/New/cancel completions cannot
  overwrite newer presentation. Failed Open preserves Return to Current Project
  for a real untitled workspace, including across retries.
- Cancelled recovery-history review returns from loading. Restore/discard is
  single-flight and identity-guarded; errors retain the recovery surface with
  specific feedback instead of pretending success. Crash qualification, owned
  recovery deletion and original-byte/security boundaries are unchanged.
- Seven new methods remain UNRUN. IMPLEMENTED IN SOURCE — NOT BUILT/TESTED;
  OWNER TEST APPROVAL REQUIRED. No testing, build, visual/runtime review,
  installation, signing, cleanup, commit or GitHub action occurred.

## 2026-10-27 — Coherent component source editing, source batch 08 (unverified)

- Each organized exposed property offers Edit Property Source, selecting its
  real definition layer. Return to Instance retains the original canonical
  selection and overrides; missing bindings are never guessed or retargeted.
- Definition text/default editors retain drafts across renderer adoption instead
  of rebuilding on every revision. Paired edits commit once through the existing
  registry; invalid, conflicting or cancelled work stays noncanonical. New
  properties still require explicit Expose; clean instance text omits redundant
  Apply/Cancel while keeping explicit Reset.
- Definition entry/return now prepares editing once, before changing graphs.
  Rejected entry cannot queue a stale source selection. Rename validates its
  opening context rather than targeting a replacement scene.
- Five new methods are UNRUN. IMPLEMENTED IN SOURCE — NOT BUILT/TESTED;
  OWNER TEST APPROVAL REQUIRED. No testing, builds, runtime/visual acceptance,
  installation, signing, commits or GitHub mutation. Component variants remain
  deferred; existing appearance states and typed choice properties are retained.

## 2026-10-27 — Practical local-image Inspector, source batch 07 (unverified)

- Mixed Images retain fit, focal and alt/decorative controls with per-property
  Mixed state. Applicable-subset edits do not borrow a primary asset's values.
- Image drafts retain their opening context, report invalid/stale input and
  commit through the existing registry on Return, valid blur or Apply. Escape/
  Cancel preserves committed content; repeated authored values add no history.
  Untouched focal coordinates retain exact precision, not rounded UI percentages.
- Missing-resource status describes selected-use versus confirmed shared repair;
  missing asset definitions do not offer a dead global-replacement action.
  Existing metadata, geometry, Header/Footer visibility and favicon references
  are retained. Fit/Fill/Stretch remain non-destructive.
- Reuse search now finds all matching project images regardless of navigator
  filters. Filtered-empty Assets offers Clear Search and Filters without changing
  the document or import architecture.
- Five new methods are UNRUN. IMPLEMENTED IN SOURCE — NOT BUILT/TESTED;
  OWNER TEST APPROVAL REQUIRED. No execution, visual acceptance, installation,
  signing, commits or external changes.

## 2026-10-27 — Reusable style links, source batch 06 (unverified)

- Link appends without replacing other reusable styles; Unlink removes one;
  Earlier/Later changes precedence. Mixed-link selection can explicitly detach.
- Shared Update previews solid RGBA8/opacity and authored usage scope, requires
  confirmation and rejects stale context. Complex/mixed captures are explained,
  not silently flattened or omitted. Tokens remain definitions/bindings, not
  converted into hidden aliases.
- Confirmed Use Linked Fill/Opacity removes only the corresponding local
  override. Explicit None, fill-token bindings and image fills are protected.
  Inspector values/provenance reflect linked appearance; opacity drafts are
  context-owned and unchanged focus loss does not author a local literal.
- Five new acceptance methods remain UNRUN. IMPLEMENTED IN SOURCE — NOT
  BUILT/TESTED; OWNER TEST APPROVAL REQUIRED. No execution, screenshots,
  installation, signing, commits or GitHub mutation.

## 2026-10-27 — Practical installed typography, source batch 05 (unverified)

- Installed-font chooser offers native upright weight choices per family. A
  choice applies both properties in one undoable edit instead of temporarily
  retaining an unavailable old weight. Family-only choice remains explicit.
- Chooser captures context/revision, honors the existing edit/IME boundary,
  preserves failed drafts, and shows validation inside the popover. Cancel and
  repeated unchanged choices do not issue a font mutation.
- Typography shows Heading/Paragraph semantic guidance without deriving heading
  level from font size or rewriting text/geometry. Existing metrics/fluid controls
  and shared renderer/editor/compiler are preserved.
- Five new tests and one expanded package/recovery test remain UNRUN.
  IMPLEMENTED IN SOURCE — NOT BUILT/TESTED; OWNER TEST APPROVAL REQUIRED.
  No execution, visual acceptance, install, signing, commit or GitHub mutation.

## 2026-10-27 — Responsive visibility/fluid workflow, source batch 04 (unverified)

- Fluid drafts and visibility controls retain their opening context; stale
  selection/page/document/device/revision work cannot silently target live data.
- Fluid Value retains the chosen property after a commit, labels its base scope
  and shows the current winning value/source. Removal preserves device overrides
  and no longer unconditionally implies that a fixed fallback wins.
- Mixed fixed values can open blank fields for one explicit range. Equal ranges
  display as common without merging separate objects' FluidValueIDs/history.
- Typography distinguishes fixed fallback controls from current rendered metrics
  and offers native navigation to the existing Layout fluid editor.
- Six acceptance methods added, none run. IMPLEMENTED IN SOURCE — NOT BUILT/
  TESTED; OWNER TEST APPROVAL REQUIRED. No execution, installation, commit, push,
  scheduled follow-up or external mutation.

## 2026-10-27 — Connected container spacing, source batch 03 (unverified)

- Container Layout shows fluid gap/padding at the current viewport width and
  reports the winning fluid/device source rather than the inactive fixed value.
- Desktop fixed spacing/reset cannot silently change an ignored fallback while
  fluid spacing is active. Device overrides remain explicit and independently
  resettable; removing fluid intent stays a separate undoable command.
- Edit Fluid Values reaches the existing native editor. Connected containers
  expose supported padding/gap there without exposing flow-owned dimensions.
- Seven new acceptance methods added, all UNRUN. IMPLEMENTED IN SOURCE — NOT
  BUILT/TESTED; OWNER TEST APPROVAL REQUIRED. No testing/builds/check scripts,
  automation, acceptance launches, installation, commit or GitHub mutation.

## 2026-10-27 — Header/Footer navigation, source batch 02 (unverified)

- Dedicated settings expose inline link gap, current breakpoint provenance,
  Apply/Cancel and Reset Override using the existing Navigation Stack properties.
- Structural frames and shared connected CSS use that same bounded gap instead
  of hard-coded spacing; native mobile-menu interaction remains unchanged.
- Actual Contents Images have explicit base visibility controls and an existing
  Contents-selection path for logo customization; no extra logo model or asset.
- Six unrun acceptance methods added. IMPLEMENTED IN SOURCE — NOT BUILT/TESTED;
  OWNER TEST APPROVAL REQUIRED. No builds/tests/launches/install/commit/push.

## 2026-10-27 — Site and page setup, source batch 01 (unverified)

- Pages exposes Site & Page Settings and current-page metadata directly.
- Per-page indexing can inherit, allow or discourage; Reset Page Overrides
  restores inheritance without changing other pages or site defaults.
- Local snippet preview and favicon choices retain the opening snapshot, with
  provenance, route/navigation-name guidance and missing-favicon repair text.
- Existing canonical metadata, original image resources, page/link identities
  and shared head emission are reused. No social-image model or live SEO service.
- Five test methods added, none run. IMPLEMENTED IN SOURCE — NOT BUILT/TESTED;
  OWNER TEST APPROVAL REQUIRED. No build, launch, install, commit or push.

## 2026-10-27 — Page Background discoverability (source only, unverified)

- Pages and empty Design expose Page Background through the existing Root fill/
  gradient/token editor, with a concise effective value and Transparent / None.
- None uses one undoable fill-layer transaction, including fill-token unbinding;
  shared tokens, other styles and canonical geometry remain unchanged.
- Shared appearance resolution treats an explicit empty fill stack as None,
  preventing a reusable solid from unexpectedly reappearing behind it.
- Layers distinguish Page structure from genuinely hidden content; structural
  Roots stay noninteractive on the canvas. Draft guards include page/document.
- Six acceptance methods added but not run. IMPLEMENTED IN SOURCE — NOT BUILT/
  TESTED; owner approval required. No app install, commit or push.

## 2026-10-27 — Post-cleanup delivery verification boundary

- Owner hold stopped the exact authoritative run safely: 733 non-UI and100 UI
  passes retained, three declared skips, one cancelled case and38 UI not reached.
  No full-pass claim or installed refresh. Further testing requires approval.

- Owner-assisted native authentication restored demonstrated UI readiness: the
  exact shell method passes1/1. No speculative source/configuration patch; final
  full verification and green-gated local refresh still required.

- Preserved the completed gate: 733 non-UI passes; XCTest automation-mode
  initialization failed before UI execution. No product assertion failure or
  successful full verification is claimed. Installed app remains unchanged;
  approved local refresh awaits a green gate. Owner data/evidence preserved.

## 2026-10-26 — Focused verification boundary corrections in progress

- Owner-authorized cleanup removed about 1.7 GiB of regenerable compiled caches,
  preserving all project/recovery/visual/test evidence. One post-cleanup gate and
  green-gated local-only app refresh are authorized; no completion claim yet.
- The externally interrupted asset journey passes one isolated rerun (99.566s)
  on unchanged source. This does not retroactively green the failed full gate.
  No runner remains; installed delivery waits for OD-026/027 and a green gate.
- Reconciled final verification passed 733 non-UI and 138 UI tests, but macOS's
  cache-deletion service killed the runner during one asset-test launch. Gate
  remains failed (871 passed, 1 external kill, 3 owner-session skips); no completion
  or installed-delivery claim. Exact targeted system evidence is retained.
- Layers native context-menu hosting now observes current selection/lifecycle
  state while reusing central drag/drop validation (focused nesting/history 1/1).
- Component Rename ends native focus before dismissing the sheet, so its closed
  editor cannot capture main-window document Undo (focused exact history 1/1).
- All nine previously failing UI methods now pass focused runs; final full gate
  remains pending. Original-resolution rename/nesting captures were reviewed.
- Privacy coverage compares diagnostic records for different authored fluid values
  rather than rejecting incidental digits in sanitized identifiers (focused 1/1).
- Document-history UI checks explicitly move focus from the native draft editor
  to the real breakpoint control before invoking native menu/keyboard Undo.
  Nested-layout history passes 1/1; native text Undo behavior is unchanged.
- Exact clear-selection/sibling-insertion/nesting model regression passes 1/1.
  Remaining UI repairs and final full verification are not yet complete.

## 2026-10-25 — Dark Flow output viewport acceptance

- Responsive-conversion UI coverage now reveals and re-queries the real computed
  geometry readout after breakpoint Inspector rebuilds. Native conversion passes
  1/1 (97.941s); native related-page Save/Preview/export/reopen passes 1/1
  (235.493s). No canonical sizing, timeout or persistence behavior was weakened.
- Connected output uses a viewport-based minimum on the real flow root and outer
  wrapper instead of an arbitrary 900px wrapper minimum (focused 1/1).
- Native Design authoring added editable Dark Surface root-token bindings to the
  two short owner pages. Revision 245 Preview/export is visually reviewed at
  1440/390; no white lower strip, content/geometry changes or hardcoded theme.
- Direct supported native controls completed the pending boundary without another
  XCTest initialization retry. Full verification/installed delivery remain pending.

## 2026-10-24 — Dark Flow native-authoring continuation

- Shared website output keeps collapsed navigation's full Menu affordance on
  one line and aligned to the authored Mobile navigation edge, rather than
  wrapping inside an undersized remaining title row. Two focused code methods
  and a real native export Cancel/retry pass; corrected browser acceptance is
  still pending physical unlock (SF-0806-003/006, SF-1203-003).
- Generated navigation links now receive their own authored typography/color
  through their stable link identity, without acquiring absolute node geometry.
  Three focused output methods pass; actual desktop loopback preview confirms
  white readable links on the dark Header.
- Layers accessibility values now name the actual parent, so flat visual rows
  do not force assistive users to guess hierarchy (SF-0408-003/006). The native
  authoring helper no longer requests a redundant move after inserting a child
  directly into its intended Stack. The native nesting/parent/history regression
  passes 1/1 (40.016s), preserving selection and exact Undo/Redo.
- Unchanged valid sizing drafts now finish without a false red failure or a
  history/revision change. The central registry still rejects invalid/stale
  input; the focused scene/history regression passes 1/1 (SF-0505-002/004/005).
- Persisted-history load no longer validates each inverse/forward twice before
  applying it. The central apply still validates fully; strict history identity,
  exact inverse round trips, corruption isolation and cancellation remain intact.
  Four focused history tests pass; real owner-package reopen is being rechecked.

- Owner-ready retry succeeded. Saved Home now uses the exact native three-stop
  gradient, authored text colors and responsive CTA/padding edits through controls.
- Removed implicit Text placeholder surface/stroke from authored raster content;
  production text pixels remain visible without pale boxes (focused 3/3).
- Collapsed navigation shares authored common foreground and opaque owner
  contrast with compiled website output; mixed links do not borrow a primary
  color (focused 2/2). Token-row center clicks select the actual editor (UI 1/1).
- Website content/browser acceptance and final verification remain unfinished;
  earlier authentication-failure entries below are historical, not current.
- A real long inline article entry exposed repeated full-document Geometry
  Inspector availability validation during draft redraws. Availability now reuses
  only an identical revision/selection/viewport/renderer/lifecycle context; actual
  commands still validate fully. Invalidation and nested text-adoption regressions
  pass 2/2. The affected native authoring retry is in progress, not yet accepted.
- Extended that bounded reuse to Insert/Transform and Layers context-action
  availability after actual main-thread samples; execution validation remains
  unchanged. Focused identity/lock/history/hierarchy checks pass.
- Native editing commands now recognize the active window-owned inline session
  before deferred AppKit focus arrives. Real Select All exact replacement,
  Escape and Undo/Redo pass a fresh-process regression (1/1).
- Original-resolution review showed Text's unavailable numeric Bounds were
  incorrectly targeted by the authoring driver. The website now continues with
  supported Stack reading-column sizing, not a weakened Text eligibility rule.

- Recorded owner refinement to one editable three-stop native gradient, not
  generated wallpaper; independent Aurora Dark Flow was saved via native Save As.
- Added an explicitly opted-in existing-owner-session UI audit, with no launch,
  termination or direct model/package writes. Build succeeds; fresh UI execution
  stopped at automation-mode authentication before the method. No website
  completion or full verification claim. Xcode setup itself is now ready.

## 2026-10-24 — Observed Xcode-readiness handoff

- Native inspection confirms Xcode's Install Required dialog for system-wide
  components. Left open for owner installation/authentication; no setup action,
  test rerun, product change or completion claim. OD-025/evidence now name the
  exact owner action instead of inferring an outstanding step from exit 69.

## 2026-10-23 — Accumulated native acceptance repairs (in progress)

- Repository/security/traceability/architecture/evidence checks passed. The ONE
  accumulated full collector stopped before tests at Xcode setup readiness;
  OD-025 records the owner boundary. No full-pass or installed-update claim.

- Safari mobile navigation no longer dismisses its target during transient
  document-body accessibility focus. Actual exported menu-to-Journal activation,
  Back/reload/Escape and native Export Cancel/retry/reopen were exercised.
- Connected image/typography now passes through Save, separate native/document
  Undo, reopen and committed preview. All 13 focused UI workflows have passing
  serial results; full integrated verification remains separate.
- Eight browser widths reviewed. Fixed template clipping at 320/1024 remains
  explicitly documented; no automatic conversion or universal parity claim.

- Native viewport focus changes now publish after AppKit's responder transition,
  guarded by window/request/actual responder. Rejected choices report the retained
  preset. Three focus-policy tests and responsive sizing UI pass; Tablet/reopen
  captures reviewed. Earlier cancellation experiments were disproven and removed.

- Bounds uses the existing contained native Inspector disclosure style.
- Geometry, sizing and typography accessibility announce unfinished drafts
  instead of presenting a committed value as the field's current input.
- The installed-font chooser has a truthful accessible popover group; pointer
  checks no longer scroll the Inspector behind it.
- Corrected native/document Undo focus and scoped ambiguous menu navigation in
  affected tests, preserving identity, history and containment assertions.
- Escape/refocus tests now assert actual keyboard focus and full committed-value
  restoration, rather than inferring cancellation from a prior announcement.
- Eleven distinct native workflows have passing focused results. Reviewed
  Settings/compact/component/image/native page captures remain bounded evidence,
  not universal browser parity or a refreshed installed-build claim.

## 2026-10-23 — Component native acceptance continuation

- Corrected public-control test navigation: select Design before querying its
  component provenance, including after definition return; production tab
  behavior is unchanged. Existing identity/cancel/persistence assertions remain.
- Component workflow passes 1/1 with three visually reviewed captures showing
  creation, committed/cancelled drafts and reopened state. Remaining accumulated
  acceptance continues; no full, browser or installed-build completion claim.
- Native initialization now succeeds. No authentication prompt was confirmed
  visible and no privacy/service change or owner authentication is required.

## 2026-10-23 — Fresh accumulated acceptance reassessment

- No new feature code. Current isolated app/provision rebuilt and validated;
  complete code target passes 717/717, zero failures/skips.
- One pending native selector reached a runner-initialization automation timeout
  before any method. Native/visual/Safari/full acceptance is not claimed.
- Read-only session/system-log diagnosis locates the wait at macOS device-owner
  authentication for “Enable UI Automation,” not a failed product assertion.
  Simulator warning causality is unproven; no update, permission reset or source
  workaround is prescribed. Owner authentication is required before one retry.
- Protected project/resource hashes match 4/4. Installed build 26.10.21 remains
  unchanged; OD-025 and delivery stay pending. No commit or external operation.

## 2026-10-22 — Connected local-builder integration, source checkpoint

- Save, Preview, Close and context actions ask existing retained editors to
  commit first; invalid/conflicting input pauses with a retry/cancel notice.
  Equivalent numeric input and repeated blur remain neutral.
- Native text Undo/Redo stays separate from document history. Inline text is
  committed or retained for composition, not cancelled by Preview.
- Open/Save As panels are bound to their origin. Build, browser-open and export
  feedback rejects late completion; export exposes sanitized useful failure states.
- Shared static output handles macOS temporary-directory aliases correctly
  without weakening containment/traversal validation.
- Existing native journeys are extended, not duplicated. Native/visual/Safari
  and accumulated full acceptance remain pending. Exact results/inventory: 005 evidence.
- Reviewed focused source group passes 24/24 (ten new); app/UI targets compile.

## 2026-10-21 — Practical image reuse and typography, source checkpoint

- Image, fill and organized component-media controls share scoped choosing/import
  and search. Global replacement names its reference scope and requires explicit
  confirmation; canonical references and usage reveal share one derived inventory.
- Selected-use import is one atomic asset/reference edit with existing resource
  deduplication. Other uses, organization, image settings and layout remain intact.
  Thumbnails refresh by document/resource identity through replacement/Undo/Redo.
- Installed-family search and discovered weights reuse local CoreText metadata.
  Missing intent, mixed state and base/fluid scope are explicit; unfinished
  typography drafts survive unrelated adoption and reject changed context.
- 22/22 affected code tests pass (seven new); app/UI targets compile. Native,
  original-resolution visual/Safari, installed and final full acceptance remain
  pending. No completed-milestone, installation or release claim.

## 2026-10-21 — Practical responsive sizing, source-focused checkpoint

- Layout places sizing modes, numeric geometry and container controls together,
  with bounds/aspect in a native disclosure. Effective numeric winners and base
  automatic intent are distinguished; exact dimension reset restores inheritance.
- Responsive conversion discloses scope, explicit dimension removal and skips.
  Matching numeric drafts retain incomplete text across unrelated adoption,
  reject context changes and use existing Return/blur/Escape transactions.
- Shared Grid layout/output preserves numeric breakpoint/fluid dimensions;
  connected CSS retains continuous fluid values instead of sampled presets.
- 23 unique affected code tests pass (11 new), plus 2/2 strengthened reruns.
  App/UI targets compile. Native/visual/Safari and final full gate are pending;
  component reuse and Settings acceptance remain open. Nothing installed or pushed.

## 2026-10-21 — Practical component reuse, source-focused checkpoint

- Named component creation and useful empty-state insertion reuse one central
  preflight/transaction path. Original instance identity and geometry are retained.
- Definition editing returns to the original page/ordered instance selection when
  still valid, with explicit missing-selection/page fallback rather than guesses.
- Organized instance controls are available in Design as well as Content. Text
  drafts survive renderer adoption, support Return/blur/Escape, and retain conflicts;
  Reset All with retained conflicts requires confirmation.
- Final focused code group passes 17/17; seven new regressions cover creation,
  return, drafts, two-instance output and real package/recovery history. UI journey
  compiles but is not run. Native/visual/Safari and final full gate remain pending;
  this is not completed installed acceptance or a release.

## 2026-10-21 — Installed visual handoff clarified (documentation only)

- Reuse the green 815-test gate and installed Aurora review; do not rerun them
  for screenshots. One fresh native binding still fails, so no Settings destination
  is newly accepted and no product patch or installation was made.
- Reconcile the queue checklist and supersede historical CURRENT/NEXT records.
  Preserve unknown current user work. OD-025 requests one normal owner reopen/
  Settings handoff; the following package is existing Practical component reuse,
  not reimplementation of already-shipped controls or blocked slot architecture.

## 2026-10-21 — Verified local workflow checkpoint

- Final accumulated gate passed all repository/build checks and 815 tests
  (682 code, 133 UI), zero failures/skips. New copy/inclusion/contextual-edit,
  Safari/reopen and repaired recovery/token paths pass in the full target.
- Regular installed Aurora/Study-copy/Safari/reopen passes separately; seven
  captures inspected and original package/resource hashes preserved. Source,
  installed app and bundled testing provision agree. Changes remain uncommitted.
- One extra installed Settings visual capture is still pending OD-025 after a
  zero-test automation-mode timeout and native inspection transport failure;
  the completed gate is not rerun or mislabeled, and no permissions were changed.

## 2026-10-21 — Independent page reuse and contextual editing (focused checkpoint)

- The refreshed regular installed app passes the same independent Study-copy,
  Safari and native reopen journey (158.722s). Seven installed captures reviewed;
  protected source package/resource hashes remain unchanged. Final gate pending.

- New Page can explicitly copy current content and page metadata with the chosen
  name/route in one undoable transaction. Default remains a blank independent page;
  cancellation does not retain the copy choice. Header/Footer are not live-linked.
- Include All Pages updates only the current Header/Footer, preserving existing
  labels/order/identities and rejecting capacity/locked/stale work atomically.
- Plain-Text selection starts Color Tokens at Text Foreground beside Typography;
  mixed selection never borrows its primary object's target. Title provenance
  reflects the actual authored/site/Home/stored-default resolution.
- Focused model and native controls/Aurora/Safari/reopen checks pass; 16 retained
  captures inspected. Actual matched pointer tasks improve from 10 to 6 (page)
  and 2 to 1 (navigation). Installed review and changed-tree full gate pending.

## 2026-10-21 — Reproducible verification and focused harness repairs

- Fix the native testing-progress helper's main-actor entry and type-check it
  before a collector takes ownership. Affected tooling regressions pass 21/21;
  cancelled preparation remains recorded, not treated as a completed gate.

- Declare a private pinned Pillow runtime for icon verification with actionable
  setup/preflight checks; preserve the approved artwork and global Python.
- Bind crash-journey interruption to the actual isolated artifact/run/PID rather
  than the ordinary application. Fully reveal token-name controls before native
  pointer/keyboard editing. Preserve focus, recovery, history and rendering checks.
- Repository checks and both exact failed UI journeys pass; seven captures
  reviewed. Integrated acceptance remains pending; no completion/commit/push.

## 2026-10-20 — Structural acceptance resumed

- Both exact structural journeys pass after normal activation recovered.
  The subsequent accumulated run is not green: a fresh system notification
  obstructed native toolbar Undo in the compact Button/Link test (OD-024).
  No product history assertion or system setting was changed to bypass it.

- Concrete native direction targets retain strict screen bounds instead of
  testing their outdented segmented AX wrapper. Minimum and complete structural
  reflow/undo/reopen journeys pass 2/2. Prior activation failures remain recorded
  as failures, not zero-test acceptance. Integrated verification remains pending.

## 2026-10-18 — Aurora workflow focused checkpoint, integration pending

- The dark-editor visual regression now enforces measured five-tab pane bounds,
  direct destinations and canvas remainder instead of obsolete narrow-pane caps.
  Two policy checks plus the native journey pass 3/3; five captures reviewed.

- Integration caught stale historical fixture shapes and prior Settings-default/
  Welcome-announcement expectations. Focused corrections pass; the remaining
  appearance check subsequently passes 1/1 after the owner reported no prompt
  visible (OD-023 resolved without permission changes). Final verification
  is not claimed yet.

- All five navigator/Inspector destinations fit normal-width native rows;
  compact/large-text adaptation and canvas minimum remain intact.
- Unchanged Site Settings Apply closes without history and reports a specific
  no-change result. Native focused acceptance passes.
- Explicit Fill/Hug modes preserve fixed intent. Separately confirmed content
  conversion removes dimension overrides atomically with exact Undo. Wrapping
  and parent heights share native font metrics; private system fonts are
  bridged rather than reconstructed by unsupported names.
- Design Essentials puts existing label/size and linked destination controls
  beside typography/color. Native invalid draft, Escape and Undo/Redo checks
  pass without additional Inspector-tab changes.
- Shared browser output resets row/column flex bases and uses content-sized
  overlay-grid rows, preserving fixed Button heights and wrapped-content height.
- Original Aurora/recovery data remain untouched. Installed Study conversion,
  save/reopen and eight-width browser review pass; accumulated final gate pending.
  Earlier source-only entries below are historical, not current locks.

## 2026-10-18 — packaged Aurora and crash-qualified recovery source

- Welcome offers the actual UI-authored Aurora website as an independent,
  editable resource-bearing sample with a clean history baseline. Five focused
  sample/resource/persistence checks pass; installed visual acceptance is pending.
- Automatic Welcome recovery now requires matching abandoned-session evidence;
  live apps and normal clean quits do not qualify. Older snapshots remain
  available through Review Recovery History, without automatic restoration or
  deletion. Session evidence stays out of canonical content and durable saves.
- Eight distinct focused recovery/ownership/autosave/retirement/launch checks pass. The original
  69 recovery files remain byte-for-byte unchanged. Native clean-quit/crash and
  sample acceptance plus the integrated final gate still require owner unlock.
- Shared output preserves linked Button destinations/borders, text line breaks
  and vertical placement; actual Safari delivery captures are retained. The
  subsequent responsive/Inspector workflow redesign has not begun.

## 2026-10-18 — project Site Settings focused checkpoint

- File > Site Settings edits project site name, page-title pattern, default
  description, favicon and indexing intent, with current-page title/description
  overrides, native cancellation and a persistent draft search preview.
- Changes use one identity-gated undoable transaction. Reset removes overrides;
  historical documents migrate without inventing authored metadata. Focused
  save/reopen/recovery/history checks pass.
- The existing website compiler emits escaped resolved metadata and verified
  favicon assets. Favicon uses participate in safe asset deletion. Default
  Header/Footer titles inherit site name; authored titles remain untouched.
- Focused UI and visual checks pass. Integrated Aurora delivery and its final
  full gate remain pending; broader SEO/social/publication is not completed.

## 2026-10-18 — dark editorial focused checkpoint

- The canvas takes the main editor's available width; slim side panes retain
  every destination through visible native overflow menus with real keyboard
  focus and accessibility values. Existing feature assertions remain intact.
- Accessibility, Image Fill and Fill Layers now share the native section style.
  Long accessible-name and reusable-style controls remain readable.
- Dark appearance/default/reset, website paper/ink separation, actual editing,
  keyboard traversal and Safari have passing focused evidence. Five final theme
  captures were reviewed. The integrated Aurora package is not complete or
  installed; metadata/recovery/sample/browser work and the final gate remain.

## 2026-10-17 — dark editorial editor work in progress

- Owner-selected direction now explicitly translates render 01 into shared
  charcoal/slate chrome while preserving authored pale website content.
- Unset appearance defaults to Dark; saved Light/Follow macOS preferences remain
  intact. Shared palette and Reset preview checks are being validated; installed
  visual review and integrated acceptance remain pending.

## 2026-10-16 — local-builder work in progress

- Added a secondary native Safari website-preview command backed by the static
  compiler/export plan and a bounded loopback-only server. Focused HTTP/lifecycle
  checks pass; real browser acceptance and primary-toolbar replacement pending.
- Structural editor names no longer enter authored tile pixels. Pan/zoom retain
  compatible world-layout content until its new raster adopts, with explicit
  top-left compositor anchors; focused native geometry checks pass.
- Created and saved an ordinary editable Aurora starting project through the
  installed app. The finished design and remaining owner corrections are not
  yet accepted; no final verification or new commit is claimed.

## 2026-10-15 — accepted owner correction and local delivery

- Final verification passes 636 model/integration and 119 native UI tests
  (755 total), with repository/security/traceability checks passing.
- Compact Interactions navigation uses the real adaptive overflow menu;
  live link targets and protected-page assertions remain enforced.
- Final focused follow-ups pass 5/5; fourteen original-resolution captures
  reviewed. Installed regular app refreshed; original recovery preserved.
- Older pending notes below record the repair history, not current blockers.

## 2026-10-15 — focused native interaction acceptance

- Preview link hit rectangles, contextual mixed Inspector tools, fully visible
  fill controls and responsive numeric focus pass all four native journeys.
  Twelve original-resolution captures reviewed; final complete gate pending.
- Owner Xcode restart restored test execution without privacy/service changes.

## 2026-10-15 — owner correction (acceptance in progress)

- Preview links explicitly retain their authored rectangle as the real native
  button hit surface when text is transparent raster content. Focused native
  validation is pending XCTest automation recovery; not claimed accepted.
- Inspector journeys now reveal collapsed contextual tools and require complete
  live control visibility plus real keyboard focus, rather than partial AX
  hittability. Assertions/history/persistence checks remain intact.

- Nested connected-layout acceptance now counts actual editable Header/Footer
  contents and closed Mobile-menu surfaces exactly, retaining selection,
  geometry, provenance and history checks. Focused journey passes.

- Settings now exposes its root as a containing accessibility group, preserving
  distinct native sidebar/content identities and category navigation. The
  unchanged seven-destination focused journey passes; final gate still pending.

- Installed production authoring/Save/Close/Open/Preview/static-output smoke
  passed, with six original-resolution captures reviewed and original recovery
  preserved. Visual review caught truncated Preview titles: fitted text now uses
  the same native metrics as canvas/inline text, without invented text boxes or
  border chrome. Three focused text/navigation checks and three installed
  Settings/Header/Footer/recovery journeys pass; all 23 final installed captures
  were inspected at original resolution. Final gate pending.

- Sidebar destinations share available width while preserving complete labels
  and an accessible overflow menu. Inspector groups are distinct and contextual;
  component-only controls no longer fill ordinary Text editing.
- Welcome can review or defer recoverable work without discarding its bytes.
- Settings uses one fixed secondary window, persistent sidebar, native titlebar
  clearance and common card width; document-window policy is unchanged.
- New Headers/Footers contain editable ordinary title/navigation nodes with
  page inclusion, Mobile menu and content-layout controls. Existing containers
  upgrade only by explicit reversible action. Schema 16 remains readable.
- Removal Undo restores exact canonical node-array order as well as ownership
  order. Native menu availability checks now use each actual insertion template.
- All nineteen baseline failing selectors now have passing focused results.
  Native retained-recovery confirmation uses the real visible Sheet and stable
  actions, not ambiguous Touch Bar matches. Historical fixtures are bundled and
  temporary fixtures are app-owned; no checkout privacy access is required.
  The updated regular app installed with a recoverable prior bundle and unchanged
  existing recovery bytes. Final verification and installed smoke remain pending.
- Accumulated acceptance is ongoing; the retained baseline full collector failed.
  No final verification, delivery, commit or release pass is implied here.
- Follow-up complete verification exposed a component-instance search field
  extending beyond its Inspector viewport. The instance group now uses the
  shared inset surface; strict pointer containment remains unchanged. Discovery
  and retained recovery pass 2/2, with five original-resolution captures reviewed.

## 2026-10-13 — regular owner-local delivery correction (in acceptance)

- Advanced Settings now owns self-service full/UI testing with automatically
  provisioned source, immutable source fingerprint, isolated test-app identity,
  detached lifetime, persistent reports and explicit scoped cancellation.
- Global Settings removes scope/provenance badges, Experimental Options and
  release-channel choice. Existing preference/project data is preserved;
  trusted update installation remains fail-closed.
- Compact native icon tools, centered bounded empty hint, paired geometry fields
  and inline copy/paste; wider normal pane allocation preserves readable labels.
- Eleven focused model checks, 19 collector checks and nine distinct affected UI
  journeys passed, including native Save As with a clean live window title.
  The title now observes its owning lifecycle directly; the regression asserts
  Saved, native window identity and the durable package, not a cached AX label.
  Both installed native Testing actions, cancellation, report actions and
  Settings close/reopen were exercised. Connected-site/output acceptance and
  the final full gate remain pending.
  No full verification, commit, push or public distribution pass is claimed.

- Follow-up native checks repaired Select All for modern SwiftUI draft fields,
  untouched numeric-field reconciliation that incorrectly authored defaults on
  Tab, and connected-flow Inspector geometry drawn from stored defaults rather
  than the adopted frame. The additional model and expanded native keyboard
  journey pass; installed connected-site/output continuation remains in progress.

- Website text no longer inherits pale dark-editor interface ink over the light
  page surface. Shared committed/inline layout keeps neutral default ink while
  preserving authored colors; light/dark glyph and explicit-color checks passed.
  Preview navigation now uses bounded display-space layout and genuine native
  menu focus restoration. Historical UI fixtures are bundled and privately
  staged rather than requiring access to the checkout's protected folder.
- File New/Open now remain usable after the last document window closes; a
  native request transfers once into a new live scene instead of addressing a
  closed controller. Model and native Save/Close/Open/reopen checks passed.

## 2026-10-13 — owner-selected 01/05/12 visual convergence

- Narrow editorial navigator and moderately wider Inspector now allocate by
  bounded window proportions; matte light/charcoal chrome separates gridded
  pasteboard from paper artboard. Native tool labels no longer clip vertically.
- Inspector uses flat divided sections; Settings uses separate roomy cards and
  native sidebar sizing. Pages actions align compactly and transfer uses a
  native disclosure, preserving functionality. Loading direction stays unchanged.
- Three focused model checks/two initial UI journeys passed; subsequent focused
  visual matrix and remaining manual states are pending. No full gate/commit.

## 2026-10-13 — SF-AUTHORING-124 source-only Inspector workflow

- Native section search, navigation and window-local pins; current tabs and
  component discovery stay usable with no-results recovery.
- Typed X/Y/Width/Height Copy/Paste at the current breakpoint, explicit mixed/
  provenance/subset behavior and existing atomic undo/persistence/renderer path.
- Four model tests and one native workflow added, unrun. No execution or commit.
- Delivery now groups complete local-builder workflows before advanced services;
  normative requirements and failed acceptance work remain explicit.

## 2026-10-13 — SF-AUTHORING-123 source-only component discovery

- Linked component properties gain native name/type/group/provenance search,
  visible counts, Clear, conflict-only filtering and Previous/Next/Return reveal.
- Definition order, stable identities and existing typed value editors remain
  authoritative. Retained conflicts stay discoverable; reset scope is explicit
  even when properties are filtered out. No project schema or values changed.
- Three model tests and one native journey added as source, not executed.
  Native focus/accessibility/visual/scale acceptance remains pending.
- Retained accumulated gate failed; no tests were relaunched. Remaining feature
  inventory distinguishes source, owner-blocked and acceptance/release scope.

## 2026-10-13 — SF-AUTHORING-122 source-only connected integration

- Nested Sections retain Frame/Stack/Grid ownership in output; resolved
  geometry replaces competing absolute declarations.
- Padded flow preserves Header/Footer heights and bottom padding. Fitted minima
  stay bounded; markers ignore hidden/geometry-less nodes.
- Navigation shares sizing/visibility, preserves page/context intent, exposes
  owner editing and current/missing status, and has responsive menu focus/state.
- Eight new selectors are written and unrun. No compilation, installation,
  execution or visual pass is claimed. Schema remains v16; Prompt 10 owns acceptance.

## 2026-10-13 — SF-AUTHORING-121 source-only connected page authoring

- New Header, body Section and Footer use connected full-width page flow;
  existing free content is not repositioned on load.
- Dedicated native settings support height, padding, explicit conversion,
  body order and PageID navigation; Mobile Preview has a real native menu.
- Schema-v16 source and exact transaction history are integrated. Six new
  tests plus one updated test are unrun; no runtime or verification pass claimed.

### Owner add-on — experimental local testing

- Added detached full/UI testing with separate progress sections, actual
  XCTest counts, retained reports and scoped cancellation.
- Experimental builds can enable native Settings testing; ordinary builds
  omit the route and implementation. The authorized app/helper build passed.
  No testing run, UI acceptance or repository verification has occurred.

## 2026-10-13 — SF-AUTHORING-120 source-only retained override recovery

- Component Inspector names retained conflicts, shows their typed authored
  values, opens original definitions/sources when available and explains safe
  restoration. Native confirmation supports resetting one or all conflicts
  without affecting healthy overrides, grouping or geometry; Undo is exact.
- Dependency details expose the same findings. Clipboard, Preview and static
  build block unresolved intent with sanitized recovery guidance; saved data
  keeps valid conflicts and stable IDs. No schema advance or automatic migration.
- Seven new selectors are written but unrun. Verification/visual review are
  deferred to Prompt 10. OD-019 records unresolved retarget/conversion semantics.

## 2026-10-13 — SF-AUTHORING-119 source-only property organization

- Definition authors can assign flat property groups and positions, cancel
  drafts or reset organization without changing content or instance overrides.
- Linked instances present all six supported binding types in deterministic
  groups using the existing native value/reset editors; missing bindings retain
  explicit recoverable override conflicts. Transfers retain presentation while
  remapping existing typed identities. Schema v15 reads supported older data.
- Six new tests are written but unrun under Prompt 6/10. Runtime, visuals,
  migration/recovery and full verification await Prompt 10; no release claim.

## 2026-10-13 — SF-AUTHORING-118 named fallback slots (source implemented)

- Definition containers can expose named ordered fallback children with native Apply/Cancel/remove controls. Linked instances inspect inheritance and open the actual fallback container for editing.
- Slot metadata preserves existing child ownership, geometry and exact history; transfer remaps fallback identities and detach/output use the same graph. New metadata is versioned in schema v14.
- Instance-specific supplied content remains unavailable pending OD-018. Six new acceptance selectors are written but unrun; full verification and visuals remain reserved for Prompt 10. Feature counter: 5/10.

## 2026-10-13 — SF-AUTHORING-117 native component action integration (source implemented)

- Content now exposes, renames and removes definition action bindings and edits/resets linked-instance destinations through shared native fields with explicit Apply/Cancel, provenance and missing-intent recovery.
- Component transfer carries action identities and known destination mappings; unavailable targets report a precise recovery finding before mutation. Equivalent definitions retain destination semantics.
- Dependency inspection and page impact/duplication include action references. Preview recognizes valid virtual component sections through the immutable resolved graph.
- Nine new focused test selectors and a native reopen journey are written but unrun. Verification and visual acceptance remain deferred to Prompt 10; this advances the feature counter to 4/10.

## 2026-10-13 — SF-PRODUCT-UI-008 concept-aligned visual convergence (source implemented)

- Consolidated launch, shell, pane, tab, Settings, and status presentation around one semantic 8-point-derived visual system.
- Aligned the native Settings sidebar/detail proportions and bounded form width with the approved Appearance concept direction.
- Completed inherited native group styling across all Inspector and Settings destinations, common hover/selection/inactive styling for navigator rows/tabs, and semantic spacing/validation across launch, assets, components, comparison and recovery.
- Added a read-only Accessibility Settings destination showing inherited macOS display preferences, plus source-only sidebar/visual coverage.
- Preserved native material/accessibility behavior and all authored canvas geometry; visual verification remains deferred to Prompt 10.

## 2026-10-13 — SF-AUTHORING-116 component action property foundation (source implemented)

- Added stable typed Button/Link action identities and canonical none, page, section, and validated external destination encoding.
- Added atomic expose/set/reset commands, exact history, schema-v13 persistence, provenance projection, and immutable graph adoption.
- Added focused test source without executing it under the current ten-prompt cadence; native controls and internal-target transfer remain deferred.

## 2026-10-12 — SF-AUTHORING-115 local-image component media property (source implemented)

- Component authors can expose an Image's project asset as a stable media
  property; linked instances receive a native image picker, inherited/authored
  provenance, and Reset Override without copying paths or bytes into instances.
- Effective image assets now resolve through the same immutable component graph
  used by canvas and static output, while resource transfer and safe deletion
  preserve or detach stable references transactionally.
- Canonical serialization advances to schema v12 for the new media namespace;
  schema v11 remains readable and cannot be forged to contain v12 media state.
- Focused unit/integration/UI test source accompanies the slice. Execution is
  intentionally deferred to Development Prompt 10 of the owner-directed cycle;
  no verification result is claimed here.

## 2026-10-12 — SF-AUTHORING-114 component Image Fit choice

- Component-definition Images can expose Fit/Fill/Stretch as a stable typed
  property; linked instances edit or reset it from the native Content Inspector.
- The effective value uses the existing component transaction, history,
  persistence, immutable graph-expansion, and transfer-remapping paths.
- Reconciled the prior source-only checkpoint with the authoritative 671-test
  result (567 unit/integration plus 104 UI journeys, zero failures).

## 2026-10-08 — Accumulated source-batch verification corrections

- Repaired the architecture boundary checker to compile SiteForge's actual
  headless model/engine dependency closure without weakening forbidden UI
  import enforcement.
- Canonicalized update versions so equivalent trailing-zero spellings compare
  and persist as the same value.
- Made canonical fill-layer output the sole base static-fill declaration when
  present, preventing a token-resolved layer from being accompanied by its
  obsolete literal fallback.
- Reconciled SF-0409 shell traceability expectations and corrected accumulated
  history/color/material test contracts found by the full non-UI run.
- Verification remains in progress because the current macOS XCTest service
  times out before enabling UI automation; no UI-product failure or completion
  is claimed from that external runner condition.

## Unverified source work — SF-AUTHORING-113

- Component instance text and visibility overrides now share a versioned stable
  definition/property path projection with explicit inherited, authored, and
  missing-binding conflict states.
- Removing a definition binding preserves authored instance intent for explicit
  recovery instead of rejecting the definition edit or silently retargeting it.
- Content Inspector can reset all visibility or all component overrides;
  Component Details counts authored/conflicted overrides; incomplete transfer
  mapping and unresolved static output fail closed with redacted diagnostics.
- Parser checks and one universal app build passed. New focused tests are
  present but unrun under the owner testing pause, so no verified completion is
  claimed. See `docs/evidence/SF-AUTHORING-113-COMPONENT-OVERRIDES.md`.
- A validated universal unsigned/ad-hoc `0.1.0` local alpha was packaged by the
  repository workflow and installed at `/Applications/SiteForge.app` for owner
  evaluation. It passed checksum, bundle, architecture, AppIcon v2, signature,
  resource, and ordinary launch-smoke checks; it is not notarized or released.

## Unverified source work — SF-AUTHORING-112

- Added scene-local component filters and sorting without inventing persistent
  folders, tags, favorites, or other canonical metadata.
- Added a native Component Details workflow with Where Used navigation,
  immutable dependency counts/issues, transfer status, and routing to existing
  Build Diagnostics for static-output readiness.
- Added truthful safe-maintenance availability: unused removal and the existing
  detach-and-delete path are enabled only when the indexed graph permits them;
  compatible replacement is explicitly unavailable.
- Parser checks and the universal app build pass. Focused model and actual-app
  test source is present but intentionally unrun under the owner pause.

## Unverified source work — SF-AUTHORING-111

- Extended the native authored-object clipboard to move complete supported
  local component definitions between projects, including image, token,
  reusable-style, and exposed text/visibility dependencies.
- Added deterministic structural reuse, stable identity remapping, conflict
  renaming, one-step Undo/Redo, and strict neutral rejection for malformed,
  cyclic, dangling, oversized, stale, cancelled, or unsupported transfers.
- Added a native accessible review sheet that identifies imported, reused,
  and renamed definitions before any destination mutation. A universal build
  passes; focused tests are added but unrun under the current pause.

## Unverified source work — SF-AUTHORING-110

- Added a native Build Diagnostics sheet and Build menu commands for profile
  selection, deterministic preflight, cancellation, compatibility findings,
  safe object reveal, redacted summary copying, and explicit local output.
- Connected the existing closed HTML/CSS projection to referenced-only,
  content-addressed image export and an atomic contained destination writer.
- Added typed Development and Static Release profiles, stale-revision guards,
  closed recovery categories, and content/path-free diagnostics. Publishing,
  hosting, remote services, arbitrary code, and release acceptance remain out
  of scope. Parser checks and a universal build pass; focused tests are added
  but unrun under the current pause.

## Unverified source work — SF-PLATFORM-UPDATE-001

- Added a native vertical Settings sidebar and an Updates destination with
  installed-build provenance, Stable/Preview channels, manual checking,
  cancellation, release notes, and actionable offline/error/policy states.
- Added a UI-independent public HTTPS metadata adapter, monotonic version
  comparison, stale-request rejection, and redacted closed-category
  diagnostics; no project data or credentials enter requests.
- Added a typed fail-closed install policy. Downloads and installation remain
  disabled until the owner approves signing/notarization identity, trusted
  feed/key custody, and an installer adapter through `OD-017`.
- The integrated universal build passes; source tests are added but unrun under
  the current testing pause, so no updater completion claim is made.

## Verified bounded visual convergence — SF-PRODUCT-UI-007

- Consolidated launch, shell, empty-state, and Settings presentation around a
  native semantic spacing, material, type, corner-radius, and selection system.
- Replaced clipped navigator/Inspector destination strips with an adaptive
  one-row layout; constrained panes use horizontal scrolling and native
  overflow instead of wrapping onto a second row.
- Replaced the flat gray canvas wash with a shared dynamic blue-neutral
  pasteboard/grid/artboard palette that remains legible in dark, light,
  increased-contrast, inactive-window, and Reduce Transparency states.
- Removed the large centered blank-canvas card in favor of a compact header
  hint beside the real Frame and Text insertion actions.
- Collapsed viewport controls to one compact row when the canvas is wide while
  preserving deterministic narrow-width fallbacks and the existing canvas
  geometry contract.
- Reviewed retained original-resolution before/after welcome, recovery,
  workspace, selected, blank, practical-minimum, and light accessibility
  evidence. Focused affected journeys pass and the complete actual-app target
  passed 104/104. One stale native-tab traversal expectation found by the first
  full gate was corrected and passes its exact focused regression. The final
  documentation-inclusive `./sf verify` passed 567 unit/integration tests plus
  104 actual-app UI journeys (671 total, zero failures).

## Unverified source work — SF-AUTHORING-109

- Added native positioning controls for static, relative, absolute, fixed, and
  sticky modes with finite insets, containing-block status, and stacking order.
- Added stable reusable appearance definitions plus bounded hover, focus,
  pressed, and disabled variants with scene-local forced preview.
- Connected the same typed resolution to immutable canvas scenes and closed
  static output, with exact history transactions, strict validation, and
  redacted diagnostics. Focused tests are written but runtime execution is
  deferred under the owner testing pause.

## Unverified source work — owner-approved AppIcon v2

- Replaced the normative app-identity source with the exact owner-supplied v2
  blue-to-purple SF artwork and regenerated all ten macOS AppIcon renditions.
- The offline packager removes only edge-connected exterior near-white matte;
  the source hash, exterior alpha, enclosed white SF pixels, deterministic
  renditions, catalog membership, and Debug/Release selection pass static
  validation. Runtime and Finder/Dock review remain deferred under the owner
  testing pause.

## Unverified source work — SF-AUTHORING-108

- Added canonical nested-container isolation with stable identity, atomic
  undo/redo, strict validation, persistence, and immutable subtree projection.
- Added a native isolation breadcrumb and exits, a scene-local Focus mode, and
  chrome-free read-only Presentation through existing Preview.
- Added focused model, renderer, history/persistence, accessibility, and
  actual-app test source; execution is deferred under the owner testing pause.

## Unverified source work — SF-AUTHORING-106

- Added an explicit native Blank Site / Starter Site launch choice while
  retaining Blank Site as the default keyboard action.
- Added one deterministic local Starter Site with canonical template
  provenance, ordinary Home and About pages, semantic Header/Main/Footer
  Sections, neutral editable System-typography copy, and responsive geometry
  that remains inside Desktop, Tablet, and Mobile artboards. It contains no
  assets and no user-visible Not Found/404 starter page.
- Routed both choices through the existing lifecycle as one prevalidated clean
  history baseline and added focused model/lifecycle/accessibility/actual-app
  test source. Execution is deferred under the owner testing pause.

## 2026-10-07 — Integrated authoring checkpoint

- Integrated bounded authoring slices `SF-AUTHORING-075`–`105` except the
  then-ready starter-template slice `106`, plus `SF-AUTHORING-107` and
  product-UI slices `005/006`.
- Reconciled native text entry under Xcode 27 by resolving live controls after
  SwiftUI replacement, preserving NSTextView automatic focus, and using
  document-boundary keyboard selection for multiline clipboard proof.
- Added explicit launch identity/assurance semantics and truthful Preview
  status accessibility while preserving the maximized-window contract.
- The authoritative `./sf verify` passed every repository check and all 640
  tests: 542 unit/integration plus the complete 98-journey UI target. Both
  corrected inline-editor journeys also passed their exact focused 2/2 rerun.

## Unverified source work — SF-AUTHORING-107

- Added native Cut, Copy, Paste, Paste in Place, and Duplicate for authored
  subtree selections through one bounded versioned SiteForge pasteboard type.
- Copy/Cut validate dependency closure before changing clipboard/document
  state. Paste remaps stable identities, preserves hierarchy/relative geometry,
  deduplicates or imports verified local image/token dependencies, uses one
  atomic history transaction, and publishes selection/accessibility status.
  Cross-project component transfer rejects explicitly; focused source tests are
  present but unrun.
- OD-016 approved the bounded local Starter Site subsequently source-connected
  by SF-AUTHORING-106.

## Unverified source work — SF-AUTHORING-105

- Added a bounded Recent Projects section to the native welcome surface for
  projects previously opened through user-authorized macOS file access.
- Recent entries contain a stable hashed bookmark lookup key and display name,
  never an absolute path or duplicate bookmark bytes. Reopen uses the existing
  security-scoped lifecycle; stale access offers Locate recovery, and removing
  recency does not revoke authorization. Focused test source is unrun.

## Unverified source work — SF-PRODUCT-UI-006

- The native welcome surface now uses the approved packaged SiteForge icon,
  names its New Site/Open Project actions directly, and states the local,
  private-by-default, recovery-protected product boundary.
- The native toolbar keeps Select, Frame, Text, Image, and Component visible at
  the practical minimum. Other implemented tools remain in a nearby accessible
  More Tools menu and retain Insert-menu/shortcut parity. Tests are unrun.

## Unverified source work — SF-AUTHORING-104

- Added a native Support tab to Settings with current version/build/channel,
  a truthful installed-distribution update boundary, and the established
  edited-document recovery policy.
- Added cancellable background generation, review, copy, and native export of
  a deterministic redacted JSON report that excludes projects, paths, authored
  values, credentials, and raw identifiers. Focused tests are present but unrun.

## Unverified source work — SF-AUTHORING-103

- Local Preview now resolves every website page through the production canvas
  scene pipeline and follows committed internal Link targets without changing
  the editor's active page or document state.
- Added native current-page, Back, Forward, Refresh, and Done controls plus
  truthful missing/external-target recovery. Preview uses the actual artboard
  and continues to exclude editor chrome. Focused tests are present but unrun.

## Unverified source work — SF-AUTHORING-102

- Added canonical monotonic fluid values for object width/height, typography
  size/line height, and structural padding/gap at Mobile, Tablet, and Desktop
  reference widths.
- Added native Layout Inspector creation, editing, cancellation, mixed-state,
  removal, and accessibility semantics through the existing transaction path.
- Canvas preparation, breakpoint comparison, and safe static CSS now consume
  the same resolved clamp. Focused tests are present but execution is deferred.

## Unverified source work — SF-AUTHORING-101

- Added a visible native responsive comparison sheet for Desktop, Tablet, and
  Mobile with resolved geometry, visibility, container overrides, provenance,
  and difference summaries from the existing canonical cascade.
- Added scene-only Review actions and View-menu parity; comparison does not
  write project data or history. Test source is present but execution remains
  deferred by owner direction.

## Unverified source work — SF-AUTHORING-100

- Added native renaming for local component definitions.
- One atomic component transaction preserves definition/instance IDs and
  propagates the new display name to all linked uses with exact Undo/Redo.
- Added model and actual-app test source; verification remains deferred.

## Unverified source work — SF-AUTHORING-099

- Added a visible Heading element and native Insert action backed by the
  existing Text model, with semantic `<h2>`, bold 32/38 typography, and
  deterministic in-bounds geometry.
- Heading content, typography, semantic role, history, persistence, renderer,
  and accessibility reuse established systems. Model/UI test source is unrun.

## Unverified source work — SF-AUTHORING-098

- Added editable Accessible name and Description fields for applicable general
  authored objects, with truthful defaulted/authored/mixed presentation.
- Commits use the existing identity-gated transaction/history path and project
  authored metadata into canvas accessibility and escaped static semantics.
- Image and Form keep their dedicated accessibility schemas. Focused model,
  output, and actual-app test source is present but remains unrun.

## Unverified source work — SF-AUTHORING-097

- Added native directional canvas marquee selection: drag left-to-right to
  contain visible objects or right-to-left to intersect them.
- Shift-add and Command-toggle reuse the existing ordered selection registry;
  the marquee is editor-only and cancellation preserves the prior selection.
- Added focused model and actual-app test source. Verification and original-
  resolution visual review remain deferred.

## Unverified source work — SF-AUTHORING-096

- Added a Form-aware Accessibility Inspector that reports canonical control
  roles, accessible names, requirements, descriptions, options, bounds, and
  property provenance, with a direct path back to Content editing.
- Added form-level configuration counts and the existing privacy-preserving
  local validation action while preserving disabled/unconfigured submission.
- Mixed field selections now show Mixed instead of borrowing the primary
  field's values. Verification and visual review remain deferred.

## Unverified source work — SF-AUTHORING-091–095

- Added Form-only Email, Text Area, Checkbox, Select, and Submit actions to
  Elements and the native Insert menu. They reuse canonical Text/form-field
  transactions, Content Inspector, exact history, persistence, and safe static
  output. Select has deterministic starter options; Submit remains safely
  disabled until a later approved destination workflow. Verification is
  deferred.

## Unverified source work — SF-AUTHORING-090

- Added a Form-only Input insertion action to Elements and the native Insert
  menu. It uses the existing transactional Text/form-field model and Content
  Inspector. Tests and visual review are deferred; this is not yet accepted.

## Unverified source work — SF-AUTHORING-086–089

- Divider and Header, Navigation, and Footer now use real Frame/Section
  insertions from Elements and the Insert menu. Site sections carry authored
  semantic roles; verification and visual review are deferred.


## Unverified source work — SF-AUTHORING-085

- Quick Open component results now provide a separate Insert Instance action
  that reuses the existing linked-component command. A failed insertion leaves
  the search sheet open. Testing is deferred.


## Unverified source work — SF-AUTHORING-084

- Quick Open asset results now offer a direct Insert Image action alongside
  reveal-only navigation. The action uses the existing authored Image command
  and restores scene asset selection if rejected. Testing is deferred.


## Source-only Quick Open and navigator discovery completion (2026-09-30)

- Added a New Page action to Quick Open using the existing native page editor.
- Added component-definition search and a current-project Assets usage filter.
- Added Quick Open results that reveal matching assets and component definitions
  by stable identity in their actual navigators, without implicit insertion.
- Synchronized the approved icon wording into the editable specification copy.
  Test cases are written but not yet executed; these changes are not accepted
  until the one authorized local cycle gate and repair review complete.

## Source-only approved icon and Quick Open insertion half-batch (2026-09-30)

- Repackaged the approved purple-to-blue SF icon at every macOS AppIcon size,
  removing only the exterior matte; kept the owner-approved source artwork.
- Added Quick Open actions for Frame, Text, Section, Stack, Grid, Button,
  Link, Form, selected Image, and native Import and Insert Image. These reuse
  the existing live insertion availability/transaction and image-import paths.
- Added focused policy, actual-app, and icon assertion source. Execution and
  visual acceptance are deferred by the current owner batch instruction; none
  of these slices is marked verified or complete.

## Hosted token-control reachability correction (2026-09-30)

- The text-foreground/Color Token UI journey now uses real native Inspector
  swipes and confirms that New Color Token is visible before pressing it.
  It also requires the editable token form to appear before typing. The exact
  journey passed locally 1/1 after the hosted run reached 80/81 UI passes;
  the next hosted result remains pending.

## Hosted minimum-display correction (2026-09-30)

- The selected-object Inspector now leaves bottom scroll clearance so its
  final controls can rise above the Dock on a short display, without changing
  authored content or the 1100-point production window minimum. The exact
  large-fixture, snapping/guide, and text-foreground UI journeys passed 3/3
  locally after correcting their bounded readiness/reveal checks. Hosted
  verification remains pending; no full-gate pass is claimed here.

## Hosted checkpoint correction — SF-AUTHORING-065–074 (2026-09-30)

- The Quick Open journey now checks the actual Pages-tab selected state without
  a redundant pointer click that was offscreen on a 1024-point hosted display.
  The snapping journey scrolls native Inspector controls into view before
  pointer interaction. Both exact UI selectors passed locally (2/2). The CI
  job timeout increased from 60 to 90 minutes after the 81-journey suite was
  cancelled while still progressing; the resulting hosted failure is recorded
  above.

## Local batch acceptance — SF-AUTHORING-065–074 (2026-09-30)

- One full gate passed 504/504 unit/integration and 79/81 UI tests. The two
  affected UI journeys passed exact focused reruns after their native-focus
  and picker-scope fixture assertions were corrected. Original-resolution
  navigator and Quick Open states were reviewed; no second full-gate pass is
  claimed under the owner-directed repair cadence.

## SF-AUTHORING-074

- Quick Open now has native All, Pages, Layers, and Actions scopes so large
  result sets can be narrowed without changing targets or the document.
  Model and actual-app coverage passed in the batch; scoped sheet visuals were
  reviewed.

## SF-AUTHORING-073

- Quick Open now lists recently selected current-page Layers by stable NodeID.
  The list is bounded, scene-local, and revalidated against live authorized
  targets; it never saves user activity in a project. Focused tests are
  passed in the batch, with recent-Layers visual review.

## SF-AUTHORING-072

- Quick Open now shows recently visited pages in a small deduplicated list
  ahead of broad results when the query is empty. The list is local to the
  current scene and document identity, not saved into a project. Focused
  tests passed in the batch; the recent-pages state was reviewed.

## SF-AUTHORING-071

- Quick Open now lists the existing Fit Document, Actual Size, and Grid View
  actions. They use the same editor viewport state as the native menu and
  cannot mutate the document. Model and actual-app coverage passed in the
  batch; the Actions state was reviewed.

## SF-AUTHORING-070

- Quick Open is now available from a visible navigator action and the native
  View menu with Command-Shift-O. It finds current-document pages and
  current-page Layers and opens them through existing navigation commands;
  Cancel and no-result states do not edit project content. Model and actual-app
  coverage passed in the batch, with original-resolution sheet visual review.

## SF-AUTHORING-069

- The Layers navigator now offers a native object-type filter that composes
  with name search. Filtering does not mutate selection or authored content;
  Show Selected Layer clears both filters. The model selector passed in the
  batch; the exact UI journey passed after correcting the picker-scoped query
  and structural-root fixture count. Filtered/restored visuals were reviewed.

## SF-AUTHORING-068

- The Elements catalogue now has a native name/category search with count,
  no-result, Clear Search, and Escape recovery. Search does not make future
  elements available or bypass existing insertion commands. Model and actual-
  app coverage passed in the batch; result/empty/unavailable visuals were
  reviewed.

## Focused local checkpoint — SF-AUTHORING-067

- Layers can now be searched by displayed node name without changing the
  current selection. Return selects the first match through the existing
  Layers command, Escape clears the query, and a no-result state can reveal
  the selected layer. Three affected focused tests passed; three full-window
  states were reviewed. No new full gate or external action is claimed.

## Focused local checkpoint — SF-AUTHORING-066

- Pages can now be searched by name or route in the native navigator. Return
  opens the first match; Escape clears the query; a no-result state offers a
  direct path back to the selected page. Filtering preserves project content
  and page selection. Three affected focused tests passed, and route, empty,
  and cleared-search window states were reviewed. No new full gate or external
  action is claimed.

## Focused local checkpoint — SF-AUTHORING-065

- Settings now has a Reset tab for the two implemented application defaults:
  native Appearance and whether new workspaces start with Grid. A confirmation
  step resets both together; Cancel leaves them unchanged, and Restore Previous
  recovers the exact prior records within the session. Projects and the Grid
  state of open workspaces are unaffected. Eight affected focused tests passed and five
  original-resolution Settings states were reviewed; no new full gate or
  external action is claimed.

## Focused local checkpoint — SF-AUTHORING-064

- Canvas Settings now lets people choose whether new workspaces start with
  Grid visible. Apply saves an application-only preference; Cancel/Escape,
  Reset, and Restore Previous preserve clear draft and committed boundaries.
  Open workspaces keep their own toolbar/View-menu Grid state, and project
  files are unchanged. Six affected focused selectors passed, with five
  original-resolution Settings/workspace states reviewed. No new full gate,
  commit, push, or hosted result is claimed.

## Focused local review — SF-PRODUCT-UI-004

- Packaged the approved original SF monogram as a static macOS AppIcon and
  refined native frosted navigator/Inspector panes. Reduce Transparency keeps
  opaque readable chrome; Increased Contrast strengthens pane boundaries.
  Six affected focused tests passed and seven original-resolution shell states
  were reviewed. The built icon is correct, but fresh Dock/Finder display
  remains unconfirmed because the XCTest Dock capture showed a generic icon.
  This owner-approved add-on remains uncommitted with SF-AUTHORING-063.

## Locally verified — SF-AUTHORING-063 and responsive selection recovery

- Switching to a narrower artboard no longer silently deselects an existing
  Frame just because its unchanged authored geometry is temporarily outside
  the page. Mobile still suppresses off-artboard pixels and selection chrome;
  the status explains the selection and Reveal Selection restores it on
  Desktop. The two formerly failing native journeys passed focused 2/2;
  the final local `./sf verify` passed 486 unit/integration and 70 UI tests
  (556 total, zero failures). The work remains uncommitted for owner review.

## Locally verified — SF-AUTHORING-063

- The Assets pane now offers project-local folders, tags, favorites, and
  search/filter controls. Organization edits preserve image bytes and asset
  references and use the existing undoable asset command. The native
  import/organization/search/undo/reopen path passed focused acceptance.

## Focused checkpoint — SF-AUTHORING-062

- Component definitions can expose a child’s Boolean visibility. Linked
  instances inherit the definition default or author their own reversible
  show/hide override through native Content controls. Layers names hidden
  component content without drawing a ghost on the canvas; native rendering
  and the closed static plan resolve the same effective visibility.

## Focused checkpoint — SF-AUTHORING-061

- Frame and Section can reference one imported local image as a background
  through native Design Inspector controls, with Fit/Fill mode and an explicit
  removal action. The image paints above existing color/gradient layers and
  remains clipped to the object; asset deletion now counts and safely detaches
  image-fill uses alongside Image nodes.

## Focused checkpoint — SF-AUTHORING-060

- Text, Button, and Link now support an authored whole-object foreground color
  or a local Color Token with a retained literal fallback. The native Design
  Inspector offers a color well, hexadecimal entry, reset, and token binding.
  Canvas and live inline text share sRGB color resolution; closed static output
  uses the same resolved value. Omitted foreground remains automatic.

## In progress — SF-AUTHORING-059

- Local project colors can now bind an existing authored Border or Outer Shadow
  as well as a solid Fill. The native Design Inspector offers a target chooser;
  token recoloring updates all bound appearances while each target retains its
  literal fallback. Schema-nine fill bindings migrate to the target-keyed
  schema-ten representation without changing their property IDs.

## In progress — SF-AUTHORING-058

- Added native Layout Inspector min/max width and height plus aspect-lock
  controls for fixed Frame/Image sizing. Edits clamp Desktop numeric and
  pointer geometry through one typed transaction, preserve exact undo/redo,
  and project validated base constraints into closed static output. Responsive
  sizing modes and release acceptance remain deferred.

## In progress — SF-AUTHORING-057

- Added project-local solid RGBA color tokens to the Design Inspector. Tokens
  can be created and edited, bound to supported solid fills, and safely unbound
  to a retained literal color. Canvas, Preview, and closed static output use
  the same resolved color; in-use token deletion is refused. Schema-8 projects
  migrate without changing their previous appearance.

## In progress — SF-AUTHORING-056

- Added a reversible enabled state for Frame and Section outer shadows. Turning
  a shadow off preserves its typed color and geometry for restoration, undo,
  recovery, and persistence; canvas, Local Preview, and closed static output
  resolve the same state.

## In progress — SF-AUTHORING-055

- Added Frame and Section content-padding and content-clipping authoring to
  the existing native Design Inspector. Values remain typed, transactional,
  undoable, persistent, and shared by structural layout, canvas clipping, and
  closed static output. Malformed persisted content-box properties now fail
  safely instead of becoming silent defaults.

## In progress — SF-AUTHORING-054

- Connected the established native solid/linear-gradient authoring workflow to
  a closed static Frame/Section output projection. Stable canonical layers,
  stop interpolation, RGBA values, and opacity map to fixed deterministic
  declarations without accepting raw CSS or introducing browser runtime.
- Focused compiler, transaction, and native-raster checks passed. The existing
  Inspector UI journey remains unchanged; its one local attempt stopped before
  the body when macOS XCTest automation could not initialize.

## In progress — SF-AUTHORING-053

- Added a fixed static border-box default so typed canonical dimensions remain
  the output outer box as later bounded presentation rules add decoration.

## In progress — SF-AUTHORING-052

- Added deterministic integrity provenance to immutable static build plans.
  The SHA-256 digest describes the exact planned files without writing an
  artifact, exposing source content, or creating a browser/publishing path.

## In progress — SF-AUTHORING-051

- Added a deterministic, content-free semantic outline to static multi-page
  plans. It retains typed page/node/parent/semantic provenance without
  changing canonical content, HTML nesting, browser behavior, or file writes.

## In progress — SF-AUTHORING-050

- Unified static semantic-element output with the typed Inspector resolver.
  Supported authored roles now reach the immutable output tree with stable
  identity; omitted and invalid metadata retain safe deterministic behavior.

## In progress — SF-AUTHORING-049

- Added a deterministic, content-free static Image asset manifest to the
  in-memory multi-page plan. It contains only stable AssetID, verified
  content-addressed path, and validated dimensions; bytes, filenames, local
  paths, browser loading, and generated resource writes remain excluded.

## In progress — SF-AUTHORING-048

- Added static Image dimension and responsive-layout parity. Verified asset
  dimensions become safe integer markup hints while the existing typed
  geometry/visibility cascade remains the sole source of authored base and
  breakpoint layout; no source-set, remote, transform, or browser path exists.

## In progress — SF-AUTHORING-047

- Added deterministic static Image presentation rules. Canonical Fit, Fill,
  Stretch, and normalized focal coordinates emit only fixed `object-fit` and
  `object-position` declarations on existing Image selectors; no crop or
  derived image data is created.

## In progress — SF-AUTHORING-046

- Added static Image resource-reference projection using only verified
  content-addressed paths. Image alt/decorative semantics are escaped from
  canonical metadata; unavailable output resources retain an explicit missing
  state without changing the AssetID or inventing a URL.

## In progress — SF-AUTHORING-045

- Added safe static Text content and typography projection. Canonical plain
  Text is escaped at the HTML boundary, while a fixed CSS allowlist emits only
  valid size, weight, line-height, tracking, alignment, and the portable
  System-family fallback. Arbitrary font names and rich text remain omitted.

## In progress — SF-AUTHORING-044

- Added the immutable typed layout projection to deterministic multi-page
  static build plans as `styles.css`. The planner shares the canonical
  responsive cascade and NodeID selector identity; it does not write files or
  introduce an authored CSS/browser runtime path.

## In progress — SF-AUTHORING-043

- Added a deterministic static layout-output projection from typed canonical
  geometry, responsive overrides, and visibility only. It emits stable
  NodeID-scoped absolute geometry with fixed Tablet/Mobile media ranges,
  canonical rounding, and inherited visibility behavior without exposing raw
  CSS or changing document state.

## In progress — SF-AUTHORING-042

- Added deterministic accessible static navigation projection from persisted
  Home and standard pages. It preserves canonical page order and route
  provenance, omits Not Found/component/unavailable pages, and marks only the
  current generated page with `aria-current=page`. Nested output paths use
  safe relative links.

## In progress — SF-AUTHORING-041

- Added safe immutable static-output projection for canonical Button and Link
  controls. The compiler emits escaped, typed external and document routes only;
  unresolved targets stay inert, and Button output cannot submit or execute a
  browser action. New-context Links receive only the safe static
  `noopener noreferrer` relationship; editor-side navigation and static export
  remain deferred.
- Added a focused compiler regression covering escaped external and section
  routes, stable section anchors, unresolved inert Links, and inert Buttons;
  execution is deferred under the owner-directed test pause.

## In progress — SF-AUTHORING-038

- Added fixed-breakpoint static CSS emission for typed Tablet/Mobile geometry
  and visibility overrides; arbitrary responsive CSS remains unavailable.

## SF-AUTHORING-037

- Added a pure, noncanonical Form validation resolver for required text,
  bounded text length, local email syntax, checkbox consent, and Select
  membership. Results retain only stable form/field identities and failure
  categories, reject cancelled/stale/invalid schemas, and never serialize,
  log, or mutate visitor values. Static output remains explicitly
  submission-unavailable.
- The existing Form Inspector now adopts an identity-checked, scene-local
  empty-draft result surface. It displays only field issue counts and retains
  neither visitor inputs nor submission state.

## In progress — SF-AUTHORING-036

- Extended bounded canonical form-field validation with checkbox, select and
  submit vocabulary. Ordered select options have stable IDs and strict safe
  validation; internal static output escapes field values and never configures
  a submission destination.
- Added canonical-page compilation for nested safe Form controls. Generic
  history, duplicate-page option-ID remapping, package reopen, and owned
  recovery preserve ordered control metadata without visitor values or
  submission state.
- Enabled Form in Elements and Insert. Empty Form containers use the shared
  canonical insertion path; Form Text children expose bounded native Content
  Inspector metadata controls through one identity-gated, atomic field-edit
  registry with exact undo/redo and persistence coverage.

## In progress — SF-AUTHORING-030

- Added deterministic in-memory geometry CSS emission for typed render nodes.

## In progress — SF-AUTHORING-029

- Added in-memory safe HTML emission from the typed internal render tree only.

## In progress — SF-AUTHORING-028

- Started internal immutable render-tree compilation from adopted preview
  snapshots; output remains internal metadata only.

## In progress — SF-AUTHORING-027

- Started typed, versioned CSS-rule intent with deterministic NodeID-derived
  selector resolution; raw CSS and generated output remain deferred.

## In progress — SF-AUTHORING-026

- Started bounded semantic HTML element authoring for existing canonical node
  kinds. Raw HTML, generated markup, browser runtime and publishing remain out
  of scope.

## Verified — SF-CI-025 and SF-AUTHORING-025

- Hosted Actions `36166584811` passed at `1ab912e` with 430 unit/integration
  and 63 UI tests (493 total, zero failures). The native OpenPanel and narrow
  constrained-window helpers retain strict live-target behavior without
  changing production interaction or the 1100-point window policy.

## Locally verified — SF-CANVAS-POINTER-001

- Hosted follow-up: retain the truthful artboard clip and keep pointer test
  samples inside the visible artboard on narrow displays. The original hosted
  run passed all product checks except this new test's off-page assumption;
  independent narrow sampling coverage is added without relaxing assertions.

## Verified — SF-AUTHORING-025

- Replaced the Preview placeholder with a local, immutable revision snapshot.
  Preview and Refresh are deliberate operations; the editor, selection chrome,
  grid and tools never enter the preview surface. Local page rendering covers
  current authored frames, text, fills and images without adding a web runtime
  or export path.

- Focused snapshot, native Preview/Refresh, narrow-display pointer, and
  component text reveal coverage passed. The final gate passed 430
  unit/integration + 63 UI tests (493 total), with repository checks green.
  SF-1201/SF-1202 remain Partial outside the documented local-preview scope.

- Removed a duplicate native layer inversion that reflected authored content
  and insertion/selection chrome away from the real pointer. AppKit owns the
  viewport flip; leaf text/raster drawing retains its local conversion.
- Empty-project guidance yields while a creation tool is armed, so previews
  remain unobscured and first insertion does not resize the viewport.
- Added independent native-event/layer and screenshot-edge checks rather than
  relying only on shared model frame equality. Twelve captures passed review;
  combined verification passed 490/490 tests. Hosted confirmation pending.

## Locally verified — SF-AUTHORING-024

- Added native Content Inspector definition text exposure and independent
  instance values, with explicit inherited/authored state, Apply/Cancel and
  reset-one/all. Empty strings do not mean inheritance.
- The existing component registry, immutable expansion and package/history
  paths own all content. Removal guards preserve dependent instance intent;
  unresolved bindings remain visible rather than silently losing values.
- Corrected a post-Undo/Redo draft race by requiring matching renderer adoption
  before capturing an editable identity. Focused acceptance passes 12/12 with
  five reviewed native captures; combined verification passed 490/490 tests.
  See the focused SF024 evidence; broader component scope is Partial.

## Locally verified — SF-AUTHORING-023

- Added native application Appearance Settings: Follow macOS, Light and Dark,
  live draft preview, Apply, Cancel/Escape, Reset and exact previous-setting
  restoration. Application scope is explicit; projects remain unchanged.
- Versioned choices survive relaunch; unsupported records preserve intent and
  fall back safely. Seven focused checks and five reviewed Settings captures
  pass. Final `./sf verify` passed 479/479 tests, with repository checks green.
  Hosted Actions `34252345248` passed at `b50375c`.

## Verified — SF-AUTHORING-022

- Final hosted verification passed 472/472 tests at `bb5992f` in Actions
  `34172995329`, closing the component checkpoint and preserved Pages repair.
  The following entries retain the focused-repair chronology.

- Explicit constrained launch placement no longer locks subsequent native
  window movement. Hosted pointer helpers use macOS mouse dragging, and the
  Image import journey tracks the exact native Go to Folder field across
  panel replacement. Six affected checks have passing focused results;
  hosted acceptance remains pending.

- Hosted pointer coverage now re-queries Pages after reopen and aligns the
  native window fully to reveal edge controls without reducing its minimum
  width. The measured hosted gate has bounded cleanup/artifact headroom;
  application timeouts and product assertions are unchanged.

- Component insertion respects the selected container's visible artboard area
  without rewriting definition geometry. Added focused strict-schema,
  placement, history/resource-recovery and migration evidence.
- Safe-delete and compact Components focused journeys now pass, with reviewed
  window evidence. The confirmation Cancel control has an unambiguous native
  accessibility identifier. Final integrated verification passed 469/469 tests;
  hosted checkpoint acceptance remains pending.

This file records user-visible behavior during development. It is not a substitute for Git history or the normative specification.

## Unreleased

- Added native static page creation, rename, route editing, duplication,
  confirmed deletion and accessible reordering. Stable internal targets survive
  metadata edits; duplicate internal links remap, missing targets remain
  repairable, and page/guide history is atomic. Home and Not Found stay protected.

- Added Button/Link insertion and native Content/Interactions controls for
  labels, stable page/section targets and validated HTTP(S) URLs. Reset,
  cancellation, mixed applicability, exact undo/redo and package persistence
  reuse the canonical transaction path. Editor selection never navigates.
- Corrected Button label contrast, native field clipping and duplicate
  end-edit callbacks. History recovery now accepts valid revision gaps caused
  by undo/redo branching while retaining ordering and inverse validation.

- Kept native Save available during recovery autosave. Manual Save uses the
  existing cancellation/drain boundary and still disables when durably clean
  or already saving. No persistence assertion or XCTest wait was relaxed.
  Both focused checks passed; Actions `33991018406` confirmed 441/441 tests
  and repository checks for final production correction `f951df7`.
- Gave hosted full verification bounded job-level headroom for its measured
  runtime and diagnostic upload; individual test deadlines remain unchanged.

- Made the save-order regression deterministic with the existing backend
  checkpoint barrier instead of an artificial delay and task-yield assumption.
  Both focused save-race checks pass with stronger revision/write assertions;
  production save behavior is unchanged.

- Fixed Inspector controls becoming disabled during background snapshot saves.
  Geometry and structural-layout edits retain keyboard focus and remain
  available while autosave works; existing revision guards preserve newer edits.
  The focused hosted regression plus both affected UI journeys passed 3/3 in
  Actions `33980431383`. Final local verification passed 441/441 tests;
  Actions `33982941555` confirmed the same hosted 441/441 gate. The three
  originally failing journeys also passed three consecutive focused groups
  (9/9), without repeating another local full suite.
  Stack Alignment now labels its native segments on a separate line to avoid
  wrapping at the compact Inspector width.

- Continued stabilizing the SF-AUTHORING-019 hosted checkpoint after Actions
  `33922908106`. Save/reopen now accepts a document already durably saved by
  autosave. On displays narrower than the supported 1100-point minimum, UI
  journeys that operate leading controls explicitly use the existing left-edge
  test placement; normal-width automation and production policy are unchanged.
  A second hosted pass also made native image import tolerant of the system
  open panel completing a full-path choice immediately, and drives structural
  alignment through the live popup's standard keyboard-selection path. Image
  undo/redo proof uses the standard macOS shortcuts so both leading import and
  history remain operable on displays narrower than the product minimum. A
  later hosted pass showed that exact-path navigation selects rather than opens
  a file on that macOS revision; the journey now confirms the path sheet closed
  and activates the native panel's default Import action. Structural alignment
  uses the popup's Down Arrow and Return path instead of type-ahead, then
  re-queries the live replacement popup before validating its semantic value.
  Those keyboard events are delivered to the popup itself so hosted AppKit
  menu tracking cannot redirect them to the application. A subsequent hosted
  run proved that transient popup menu selection still differed across macOS
  runners, so Stack cross-axis alignment now uses a persistent native segmented
  picker, matching Stack direction. Its visible Center action publishes the
  same canonical transaction and semantic accessibility value without relying
  on transient menu ownership. Hosted execution then exposed that XCTest can
  call such a segment hittable while the 1100-point minimum window places it
  beneath the Dock on a 1024×768 screen. Structural pointer journeys now scroll
  the live Inspector control into the actual `NSScreen.visibleFrame`
  intersection before clicking, without shrinking the production window.
  Actions `33942209770` passed the complete hosted 440-test verification gate.
  A later run exposed a hosted AX distinction before the same segment click:
  the AppKit window remained key/main and the concrete segment remained
  enabled/hittable while XCTest marked its Application and Window containers
  Disabled. Segmented structural actions therefore gate the foreground
  process, live window/group/segment, modal absence, and usable geometry rather
  than inherited container flags, avoid reactivating an already foreground app, and
  re-query the replacement announcement after commit.

- Completed the SF-AUTHORING-018 hosted follow-up: nested structural insertion
  remains available while background autosave writes an immutable snapshot,
  and bounded native numeric fields keep every container Reset action visible
  at the practical Inspector width. Actions `33388106391` passed all 379
  unit/integration and 48 UI tests.

- Closed the `SF-AUDIT-001` hosted compact-window follow-up by keeping native
  fill-layer deletion and colour-well actions reachable at the supported
  Inspector width, preserving distinct navigator destinations, and validating
  all 356 unit/integration and 41 UI tests in hosted Actions `32917355488`.

### Added

- Added local raster-image authoring. The Assets pane now imports validated
  PNG, JPEG, GIF, TIFF, and HEIC originals into the existing content-addressed
  project-resource store; exposes searchable thumbnails, dimensions, format,
  size, usage, rename, replacement, usage reveal, and safe in-use deletion;
  and preserves stable asset identity without local paths. Image is now a real
  Elements/Insert command with Fit, Fill, Stretch, focal point, and explicit
  alt/decorative controls. Renderer, selection, accessibility, Undo/Redo,
  recovery, native Save, and fresh-process reopen share one NodeID/AssetID and
  geometry contract. Missing bytes retain authored intent and show an in-bounds
  recovery placeholder.

- Added responsive structural layout and breakpoint visibility. Tablet and
  Mobile can now override/reset Section padding; Stack direction, gap, padding,
  and alignment; and Grid columns, gap, and padding through the existing
  Layout Inspector and Desktop-base cascade. Frame, Text, Section, Stack, and
  Grid objects can be shown or hidden per breakpoint. Hidden objects leave no
  canvas pixels, hit target, inline editor, accessibility object, or selection
  ghost, while Layers preserves stable identity with an explicit `Hidden here`
  state and a route to restore/reset visibility. Transactions, Undo/Redo,
  package reopen, recovery, shared layout, and redacted diagnostics use the
  same canonical breakpoint properties.

- Added native structural layout controls: Section padding; Stack
  direction, padding, gap, and cross-axis alignment; and Grid columns, padding,
  and gap now route through one identity-gated transaction registry and shared
  child-geometry resolver. Draft validation, mixed/applicable subsets, Reset,
  Undo/Redo, package reopen, recovery, and redacted diagnostics preserve stable
  object/property identity. Oversized insertion-default children now resolve
  inside bounded Stack/Grid content boxes without rewriting canonical child
  geometry. Responsive container-layout overrides and advanced Stack/Grid
  behavior remain explicitly deferred.

- Added live Desktop, Tablet, and Mobile geometry authoring in the Layout
  Inspector. Desktop remains the base source; Tablet and Mobile fields expose
  inherited or authored provenance, commit isolated X/Y/Width/Height overrides,
  and provide a Reset Override action. Renderer, selection, hit testing,
  accessibility, history, package reopen, and recovery share the same resolved
  breakpoint geometry while the selected preset remains scene-local.

- Added production typography controls for plain Text in the Design Inspector:
  font family with deterministic missing-font fallback, four bounded weights,
  size, explicit line height, tracking, leading/center/trailing alignment, and
  Reset. The native inline editor and committed canvas now share the same
  typography metrics, while edits remain atomic, undoable, persistent, and
  accessible through native fields and pickers.

- Added native Design Inspector authoring for a uniform border (colour, width,
  and solid/dashed/dotted style), uniform corner radius, and one production
  drop shadow on Frame, Section, Stack, and Grid. These edits are canonical,
  atomic, undoable, persistent, accessibility-labelled, and rendered without
  changing selection or hit-test geometry.

- Started the bounded ordered-fill and linear-gradient foundation. Structural
  surfaces can now adopt immutable, canonical ordered v1 solid/linear layers
  in the native renderer, while the Design Inspector exposes accessible layer
  add, enable, reorder, delete, angle, per-layer/per-stop native colour, and
  stop-order controls. Historical solid fills migrate on first edit and retain
  exact layer identities through save/reopen and recovery. Multiple selections
  with exact shared stacks expose shared editable rows; differing stacks show
  a truthful mixed state and incompatible objects remain unchanged. This
  bounded solid/linear-gradient milestone is verified; image/effect fills and
  the broader SF-0508 module remain deferred.

### Fixed

- Completed the post-milestone audit correction pass. Strict ordered-fill
  namespace validation now participates in both the app and Foundation-only
  model gates; every headless evidence slice includes the shared bounded
  diagnostic support it consumes. Undo/Redo selection repair now projects the
  implicit structural root as page-level scope, matching renderer scene
  preparation and preserving valid selected objects.

- Decomposed native fill alpha compositing into explicit typed channel steps
  so the same deterministic renderer math passes the hosted standalone Swift
  architecture compile as well as the Xcode application build.

- Kept the Inspector's native overflow menu pointer-accessible at minimum
  width, refreshed the accessibility identity when switching between Assets
  and Components unavailable destinations, and verified deep gradient-stop
  controls through the shipping Inspector scroll surface instead of assuming
  every hosted display can show the full layer editor at once.

- Kept actual authored Layers—not the nonvisual structural Root—in keyboard
  traversal and exposed semantic selection identity/count in the UI journey.
  The minimum workspace reactivates its own window before real pointer
  assertions, preventing unrelated developer-tool occlusion from being
  mistaken for clipped product controls.

- Hardened the post-fill audit boundaries instead of returning a correction
  backlog. Current ordered-fill data now rejects unknown, incomplete,
  duplicate, orphaned, unsupported, non-finite, or out-of-range v1 state at
  model and package adoption; absent, explicit-empty, legacy-only, and valid-v1
  states remain distinct, and legacy keys are never revived after migration.
  Fill angle and stop-position drafts now commit on Return/focus loss, restore
  on Escape, and retain an accessible validation error instead of silently
  disappearing.

- Bound project-resource reads and writes to the validated store directory
  descriptor, rejected unknown resource fields, incorrect package roles, and
  extended ACLs, and added a deterministic root-path exchange regression.
  Foundation-coordinated writes now relay outer task cancellation through the
  commit boundary, while 10,000-child Grid row preparation performs exactly one
  height read per child.

- Moved production workspace-scene traversal, geometry resolution, renderer
  projection, selection projection, and viewport-object preparation off the
  main actor. A deterministic 10,000-object active-work barrier now proves the
  main actor continues advancing before identity-gated renderer adoption.

- Centralized diagnostics on a fixed-capacity sequence/drop-count buffer with
  domain-separated opaque identifiers and closed error categories, preventing
  authored content, complete paths, raw UUIDs, or private error descriptions
  from becoming retention payloads. Local-alpha checksum manifests now contain
  only the relocatable archive basename rather than a machine path.

- Restricted workspace material/window configuration to explicitly marked
  document windows, excluding panels, sheets, child windows, and unrelated
  auxiliary windows. Viewport controls now use intrinsic layout and the
  selected Inspector scrolls; fill-layer and gradient-stop rows remain usable
  at the supported 280-point Inspector width.

- Applied object opacity once to the completed authored fill stack. Multiple
  enabled fills no longer accumulate object opacity separately per layer;
  source-over order, disabled layers, gradients, and clipping now have exact
  production-tile pixel coverage.

- Corrected native command ownership when SwiftUI replaces a workspace state
  inside an existing AppKit window. Save, Selection keyboard/Escape, and Insert
  actions now resolve the same live window-owned document state during normal
  interaction and native menu tracking, so their status, renderer, Layers,
  Inspector, and accessibility updates adopt the committed result together.

- Centered the fresh-document pasteboard and empty-canvas state in the usable
  canvas viewport without changing authored coordinates or blocking empty
  canvas input. Committed plain text and the native inline editor now share
  one viewport rect, font/inset, and baseline calculation, keeping glyphs
  inside their selected bounds across zoom and backing-scale changes.
- Restored the 1100-point constrained Debug/UI-test window width used by real trailing-edge pointer journeys. Explicit placements now fit titled height only, with independent left/right/top/bottom safe edges; the text status pointer journey uses right/bottom placement. XCTest result bundles and logs now use a deterministic project/Actions/local root and are retained together on CI failure.

### Added

- Bounded native Design Inspector solid-fill and opacity editing for Frame,
  Section, Stack, and Grid. Canonical normalized RGBA channels and opacity
  persist through the existing transaction/history/package boundary, while
  native `NSColorWell`/Colors-panel, hexadecimal, percentage-field, and
  `NSStepper` drafts remain editor-only until one typed transaction commits.
  The controls now provide truthful accessible state and participate in native
  focus, cancellation, undo/redo, Save/Close/Open, and mixed/inapplicable
  selection flows. Gradients, layered fills, images, borders, effects, tokens,
  and typography remain unavailable.

- Native Layout Inspector X, Y, Width, and Height fields for applicable Frame,
  Text, Section, Stack, and Grid selections. Locale-aware drafts remain
  noncanonical until Return or focus loss commits one atomic geometry
  transaction; Escape restores the committed display. Mixed and inapplicable
  selections are explicit, and the same stable geometry continues through
  undo/redo, canvas rendering, selection, Layers, accessibility, and packages.
- Section, Stack, and Grid are now real structural Elements and Insert-menu actions. They create stable canonical nodes through the existing atomic insertion/history path, render with calm structural surfaces, and synchronize their resolved geometry across Layers, selection, Inspector, hit testing, accessibility, undo/redo, and save/reopen.
- Canonical schema v4 records explicit v1 structural defaults: Section is 960×320 with 48-point padding; Stack is vertical/start with 24-point padding and gap; Grid uses two equal row-major columns with 24-point padding and gap. Schema-v3 packages remain readable and re-save deterministically as v4.

- Inspector navigation now follows Design, Layout, Content, Interactions, and Accessibility. Content and Interactions provide native accessible unavailable explanations rather than simulated editable controls; they cannot create history or package mutations. Newly inserted Frames now have a deterministic neutral surface, subtle border, and name; selected dimensions/parent context and blue outlines remain editor-only. First launch uses a normal maximized visible-frame window rather than native macOS full screen and respects later user move/resize.
- Blank projects now present a truthful empty canvas with visible named Frame and Text starting actions instead of fabricated root/sample/debug objects. The real actions create one canonical object and deterministically adopt its shared identity/frame into the live renderer, Layers, selection, accessibility, undo/redo, and persistence boundaries. Canvas authored labels and plain text use one top-left/Y-down coordinate convention, with a single tile-boundary text conversion to keep them upright.
- Truthful product navigation foundation: Pages, Layers, Elements, Assets, and Components now have native accessible destinations. Elements provides a stable categorized catalogue; only the existing Frame and plain-Text insertion paths are enabled, while all later element types and Asset/Component work state exactly why they are unavailable without changing a project.

- Full-window product UI foundation: SiteForge configures welcome, loading, recovery/failure, and editor as one native macOS workspace window. First launch uses the usable visible display frame and subsequent valid normal-window restoration; invalid restoration safely falls back. The visual contract documents the native menu, unified chrome, future navigation/inspector architecture, materials, spacing, accessibility states, and clear boundaries for unfinished capabilities.

- Bounded local Layers drag-and-drop authoring: transactional sibling reorder and frame nesting through stable identities, deterministic insertion previews, exact undo/redo, and noncanonical drag-session state. The source-level pointer capability supports bounded same-page “before row” placement, including compatible cross-parent placement; nesting is available through the shared contextual, named-accessibility, and automation registry paths. An explicitly declared internal drag type keeps generic text and Finder payloads outside the local move path. End-to-end native drag terminal cleanup remains a documented later boundary.
- Reproducible 100-/10,000-node drag-preparation evidence plus a retained running-app Layers contextual reorder/undo/redo screenshot; drag session, payload, preview, and indicators remain excluded from packages, history, autosave/recovery, and preview/export snapshots.

- Final audit-correction closure: strict current-schema helper source is included in the Xcode target and every headless verification/evidence compile; schema-v1/v2 historical payloads use strict isolated adapters and immutable package goldens; lifecycle Save freezes its original lexical destination identity before awaiting coordination; recovery-candidate and current-recovery ownership are distinct; stale pre-adoption recovery cleanup is attempt-gated; and committed plain text is now proven to change only its clipped native canvas-tile pixels.
- A final audit report, explicit residual-risk ledger, and OD-014 for trusted app-owned staging/quarantine/recovery-tombstone retention and reclamation. The macOS same-UID final-rename/unlink race is no longer overstated as universally prevented.

- Native inline plain-text editing on the canvas with stable session/document/page/revision/renderer/node identity, genuine AppKit caret and selection behavior, multiline insertion/deletion/replacement, copy/cut/paste, marked-text composition, and shared pointer, keyboard, menu, contextual, accessibility, and automation activation.
- One atomic canonical `content.text` transaction and exact inverse per completed edit, with deterministic undo/redo, package/history round trips, autosave/recovery, selection/Layers/layout/renderer/hit-test adoption, bounded dirty regions, and exact Escape/stale/cancellation neutrality.
- Reproducible 100-/10,000-object text-command preparation evidence plus retained running-app draft, commit, and cancellation screenshots; draft text, selection ranges, composition, clipboard state, and editor overlays remain excluded from canonical persistence, history, preview, and export-facing snapshots.
- Deterministic edge, center, and authored-guide snapping layered over the existing move/resize preview boundary, with 6/9-point hysteresis, stable priority/tie rules, independent axes, zoom-aware tolerances, Option suppression, typed stale/cancellation neutrality, and no second canonical geometry source.
- Native world-aligned horizontal/vertical rulers, smart-guide and bounded distance overlays, plus stable accessibility labels/identifiers and editor-only overlay isolation from authored rendering, packages, history, preview, and export-facing snapshots.
- Stable page-owned authored guides with pointer and keyboard/accessibility creation, numeric movement, deletion, deterministic ordering, atomic commands/inverses, undo/redo, package/history round trips, and schema-v2 migration.
- Reproducible optimized 100-/10,000-object snapping measurements with raw samples, memory, environment, methodology, and explicit full-scan/frame-pacing limitations.
- Deterministic move and eight-handle resize sessions keyed by stable session, document, page, revision, renderer-generation, and selected-node identities, with exact axis constraints, typed validation/failure outcomes, editor-only previews, and one atomic transaction/inverse per completion.
- Native accessible canvas resize handles plus shared pointer, keyboard, menu, contextual, inspector numeric, accessibility, and automation transform routing; compatible multiple selections move atomically while incompatible or multiple-resize requests are explicitly rejected.
- Transform integration across undo/redo, deterministic package/history round trips, selection, Layers, layout, renderer, hit testing, bounded old/new dirty regions, autosave/recovery, and redacted diagnostics, with retained 100-/10,000-object timing/memory and running-app visual evidence.
- Window-native mixed SwiftUI/AppKit Tab routing at the viewport-preset boundaries, scoped to each workspace window with genuine first-responder transfer, safe pass-through for editing and transient presentation contexts, deterministic teardown, and redacted responder diagnostics for hosted UI failures.
- AppKit-deterministic viewport-preset focus and selection: the native popup preserves the existing layout and accessibility identity while synchronizing real first-responder state with the scene-owned traversal model, rejecting stale or wrong-window focus requests, and supporting pointer plus Up/Down keyboard preset selection.
- Explicit `quick`, `changed`, `half`, and `full` local XCTest levels, with conservative changed-subsystem selection, automatic full-suite fallback for uncertain impact, and selector self-tests inside repository verification. Bare `./sf test`, `./sf verify`, and CI remain full regression gates.
- Transactional frame and bounded plain-text insertion using stable typed node identities, exact parent/page/order ownership, deterministic `.defaulted` geometry/content, one atomic command/inverse, and exact undo/redo restoration.
- One scene-owned editor-only insertion session with inactive, armed, previewing, committing, cancelled, and failed states; unified toolbar, pointer, keyboard, menu, contextual, accessibility, and automation command routing; cancellation and failure preserve canonical state and prior selection.
- Post-commit selection plus Layers, inspector/status, accessibility, layout, renderer, hit-test, package, persisted-history, autosave, and recovery integration, while previews remain excluded from canonical persistence, history, preview/export snapshots, and authored render content.
- Reproducible 100-/10,000-object insertion, layout, and renderer capacity evidence with raw samples, environment, memory, methodology, and explicit performance limitations, plus a running-app insertion/cancellation/undo/redo journey.

- A deterministic scene/window-owned selection model with stable ordered node identities, primary and anchor selection, page/container scope, typed provenance, exact renderer-generation validation, and state-neutral cancellation/stale rejection.
- Unified replacement, Shift-add, Command-toggle, Escape, next/previous, pointer, menu, contextual, Layers navigator, and accessibility selection paths with synchronized inspector and status summaries.
- Editor-only primary/secondary and locked inspection outlines with bounded old/new dirty-region invalidation, compositor-aligned pan/zoom/resize/Retina updates, and structural exclusion from authored content, persistence, history, preview, and export boundaries.
- Retained running-app empty/single/multiple selection screenshots and reproducible optimized 100-/10,000-object command/overlay timing, memory, methodology, and limitation evidence.

- A production AppKit/Core Animation canvas renderer foundation with immutable identity-tagged scenes, bounded content tiles, structurally separate editor overlays, deterministic paint/clipping/visibility rules, reverse-order hit testing, dirty-region invalidation, and compositor-only pan/zoom.
- Stable virtual canvas accessibility identities and focus repair, bounded deterministic cache policy, cancellation/stale-result protection, overlay-free preview snapshots, privacy-preserving renderer signposts and diagnostics, and retained 100-/10,000-object timing/memory/display-link evidence.

- A production, Foundation-only deterministic layout-engine foundation with stable typed node identity, versioned immutable snapshots, revision/generation/viewport-scoped results, exact frame provenance, bounded graph validation, cooperative cancellation, stale-result rejection, and privacy-preserving diagnostics.
- Explicit fixed, intrinsic, and fill sizing; min/max constraints; padding; gap; start/center/end/stretch alignment; horizontal/vertical stacks; nesting; visible/clip overflow; and responsive-width semantics, with percentage/automatic sizing, baseline alignment, and scroll overflow rejected instead of approximated.
- Reproducible optimized 100-/10,000-node layout and isolated WebKit geometry-oracle evidence with raw timings, memory samples, exact declared-width parity, environment, and limitations.

- A production canvas viewport foundation with compile-time-separated world, viewport, and device geometry; deterministic precision and error policies; Retina-aware reversible transforms; 25–800% cursor-anchored zoom; bounded pan; resize, reset, fit-document, and fit-width behavior.
- A native AppKit viewport input and accessibility surface embedded in the existing material-aware SwiftUI shell, with keyboard/menu commands, focus traversal, semantic values/actions, announcements, and scene-owned noncanonical state.
- Actor-isolated immutable viewport-scene preparation tagged by document, revision, scene, and viewport generation, including cancellation/stale-result rejection and deterministic 100-/10,000-object coverage.

- A reproducible isolated authoring-engine runway with typed coordinate, hit-test, deterministic layout, HTML/CSS parity, native renderer, accessibility, material, and production 500-asset probes at 100- and 10,000-object scale, retaining raw samples, environment, memory fields, commands, and limitations.
- ADR-0013 selecting a SiteForge-owned deterministic canonical layout engine with an isolated WebKit standards oracle, and ADR-0014 selecting SwiftUI chrome with an AppKit viewport, bounded Core Animation composition, and an optional future Metal backend.

- Repository control layer with local build, test, verification, watch, packaging, and bounded Codex work-loop commands.
- Native Swift 6 macOS application project with a shared `SiteForge` scheme, reversible development bundle identifier, and unit and UI test targets.
- Foundation launch screen and smoke coverage for product metadata and application-window startup.
- Native workspace shell with a document window and title bar; Select, Frame, Text, Image, Component, undo, redo, and Preview commands; Pages/Layers navigator; bounded canvas viewport; four-tab inspector; and status bar.
- Stable accessibility identifiers and automated coverage for shell regions, command states, practical minimum sizing, Preview presentation, and keyboard focus order.
- Canonical document, page, node, property, and parent-child primitives with stable typed UUID identities, graph validation, explicit authored/defaulted property state, and deterministic schema-v1 serialization.
- Central typed command registry with validation reasons, atomic draft transactions, exact inverses, functional undo/redo stacks, redo-branch invalidation, cancellation rollback, and privacy-preserving command diagnostics.
- Deterministic versioned SiteForge project packages with stable project identity, canonical document payloads, RFC 3339 creation/modification metadata, declared resources and optional members, compatibility minima, and SHA-256 integrity metadata.
- Actor-isolated package persistence with synchronized staging and atomic replacement, typed actionable failures, privacy-preserving diagnostics, opaque optional-member preservation, and adversarial regression coverage using repository-local fixtures.
- Native New, Open, Save, Save As, Revert, and guarded Close flows using typed SiteForge project panels and the verified atomic package store.
- Coalesced background recovery-package autosaves, durable-file conflict detection, stale-save suppression, newer-only recovery candidates, and explicit Restore, Discard, and Inspect Details choices.
- Document title/status presentation for modified, saving, autosaving, failed, conflicted, and recovered states, with keyboard commands, VoiceOver labels, progress, actionable errors, and privacy-preserving lifecycle diagnostics.
- Deterministic schema-v1 persisted transaction history with stable transaction identity, revision ordering, typed commands, supported inverses, affected stable identifiers, timestamps, and registry-derived non-content labels.
- Compatible Undo and Redo restoration across atomic save, reopen, autosave, and recovery, with explicit durable recovery boundaries and correct redo-branch invalidation.
- Independent isolation for legacy, missing, corrupt, oversized, unsupported, reordered, duplicate, mismatched, or invalid history while preserving the validated canonical document, plus 128-entry and 512-KiB retention limits.
- Approved blank-project defaults: Home at `/`, followed by Not Found at `/404`, each containing only one minimum frame root and no sample content.
- Typed page routes, home/not-found roles, blank/template provenance, and template identity, with non-empty-project and unique-route validation.
- Ordered Pages navigator rows with stable accessibility identifiers, route-aware VoiceOver labels, selected state, and Up/Down Arrow navigation.
- Native SiteForge launch experience with direct New Blank Project and Open Project actions, consistent minimum-window behavior, and full keyboard/accessibility semantics.
- Real-operation loading presentation for package reads, canonical validation, history validation, atomic workspace adoption, and recovery checks, including determinate and indeterminate progress without decorative timing.
- Explicit cancelable and non-cancelable stages, actionable malformed/incompatible/access failures, Retry and Choose Another Project actions, and recovery Restore, Discard, and Inspect Recovery choices.
- Privacy-preserving launch diagnostics, VoiceOver state announcements, deterministic focus targets, a static Reduce Motion progress alternative, and native opaque fallbacks for Reduce Transparency and increased contrast.
- Centralized native macOS material policy for navigator, inspector, unified toolbar/title bar, viewport controls, status, recovery, and launch surfaces, rendered with pass-through `NSVisualEffectView` instances rather than simulated glass.
- Retained visual-regression fixtures for light, dark, Reduce Transparency, Increased Contrast, inactive-window policy, default/minimum sizing, and 10,000-page scrolling.
- Identity-bound package I/O that captures validated bytes, bounded SHA-256 fingerprint, device/inode identity, and security metadata from one no-follow descriptor snapshot, with deterministic barrier-controlled race coverage.
- App-owned recovery validation and typed deletion failures that preserve mismatched artifacts and retain a recovery candidate when deletion must be retried.
- Immutable package-v1/schema-v1 compatibility fixtures for empty and rootless legacy projects, with retained provenance and decoded-package checksums.
- Centralized macOS file-access boundary with native panel authorization, real app-scoped security bookmarks, stale-bookmark repair, coordinated package I/O, relocation support, external file presentation, typed denial/recovery failures, and privacy-preserving diagnostics.
- Unsigned Release-candidate App Sandbox, user-selected read/write, and app-scoped bookmark declarations plus a registered `.siteforge` project-package document type.
- Cooperative cancellation checkpoints inside package container parsing, canonical graph validation, and persisted-history validation, preserving cancellation as distinct from corruption or isolation.
- A canonical decision namespace, machine-checked bounded requirement-evidence index, and retained visual/performance methodology records with explicit authoring and 500-asset limitations.
- Real production-loader UI regression journeys for valid and malformed packages, Retry, recovery discovery, keyboard Restore, and Discard, plus an injectable native accessibility-announcement boundary.
- Scene-owned workspace document contexts with independent canonical sessions, lifecycle/recovery state, history, and convenience state for every native window.
- Verification-enforced headless canonical-model and command/persistence source slices, plus one Debug-only composition seam for automation fixtures and appearance overrides.
- Deterministic bidirectional workspace focus traversal, Preview focus restoration, toolbar shortcut coverage, and PageID-derived navigator-row identifiers with role exposed separately.
- Versioned deterministic resource-index v1 and a bounded content-addressed project resource store with streamed integrity validation, cooperative cancellation, legacy compatibility, and a representative 500-asset fixture without relaxing package parser limits.
- A redacting repository credential scanner with runtime-assembled synthetic positives, a tracked negative fixture, broader token/key/environment-file coverage, binary/document exclusions, private temporary-fixture cleanup, and local/CI verification enforcement.
- One shared repository-local XCTest fixture allocator with throwing cleanup and verification-level residue removal, plus an enforced single native project Open-panel owner.

### Changed

- Canonical document serialization is schema v3: explicitly authored guides are strict, versioned canonical members; schema-v2 documents migrate deterministically to no authored guides, while snap candidates, measurements, ruler interaction, suppression, and previews remain noncanonical.
- The geometry representation carried forward into canonical schema v3 is unchanged: move/resize commits author the existing stable `layout.x`, `layout.y`, `layout.width`, and `layout.height` properties, while transform sessions, pointer drafts, handles, and previews remain noncanonical and excluded from packages, history, preview, and export-facing snapshots.
- Current canonical schema v3 preserves the existing ordered property/provenance representation for frame geometry, initial style, bounded plain text, and authored guides. Schema-v2 packages add only an empty guide collection; supported schema-v1 packages continue through the strict migration adapter.
- Canonical graph validation now uses precomputed child membership and iterative traversal, avoiding quadratic membership checks and recursive-stack growth on bounded large documents.
- Renderer scene revision/generation changes can retain bounded dirty-region planning when authored object identity and surface identity remain compatible, instead of forcing an unrelated full authored-scene raster.

- Local project discovery ignores Xcode workspaces nested inside `.xcodeproj` bundles, and build products use a portable temporary Derived Data location by default.
- Debug builds use credential-free local ad-hoc signing required to run hosted XCTest processes; Release distribution signing remains disabled.
- The workspace uses native restorable window, toolbar, menu, split-view, keyboard, and accessibility behaviors, with an enforced 1100×700 minimum content size.
- Toolbar and Edit-menu Undo/Redo validation now reflects the real transactional document history while convenience UI state remains separate from the canonical model.
- Canonical document primitives are sendable across the package store's background actor boundary while remaining UI-independent.
- Validated open and recovery operations install history only after off-main revision, identity, ordering, and inverse validation; rejected history establishes a clean non-crossable baseline.
- Current canonical document serialization is schema v3. Schema-v2 packages deterministically gain empty authored guides, while schema-v1 packages remain readable and deterministically gain minimum page/root identities when legacy documents are empty or rootless.
- New-project creation now establishes the complete approved blank structure as one clean history baseline; it does not record default seeding as user edits.
- File-menu New and Open now enter the same launch coordinator as the initial experience, while package I/O and validation remain in the actor-isolated lifecycle backend.
- Opening a project publishes actual loading stages and checks cancellation before the single validated adoption boundary; the prior canonical document remains active after cancellation or failure.
- Requirement status now distinguishes verified foundation slices from full generated-site, canvas-renderer, accessibility-release, and performance acceptance; policy and synthetic-page tests are labeled as smoke evidence rather than renderer benchmarks.
- Chrome appearance now resolves native material, opaque accessibility fallback, separator strength, and active-window emphasis from one shared policy while leaving canonical document state and canvas hit testing unchanged.
- The bounded canvas placeholder now adapts to the available viewport so its empty-state copy remains readable at the supported minimum window size.
- Existing package replacement requires the exact previously validated digest, byte count, device, and inode at the descriptor-bound validation seams; same-directory staging commits with exclusive create or an identity-checked atomic swap and preserves owner, group, mode, extended ACL, and approved extended attributes. It intentionally retains ambiguous displaced artifacts rather than reversing/reopening/unlinking a raced name.
- Lifecycle reads, saves, autosaves, recovery writes, and document transitions carry a typed epoch, operation, document/project, revision, destination, and intent identity; a typed pre-adoption transition attempt also gates authorization/recovery retirement before a document boundary can invalidate prior work.
- Manual Save now deterministically cancels or drains pending autosave work. An edit made during Save leaves the captured revision durable while the newer active revision remains modified and recoverable.
- Current canonical schema v3 requires every document, page, node, and guide field and never applies legacy defaults; schema-v2 and schema-v1 compatibility use separate explicit migration adapters.
- Project open, revert, Save, and Save As now pass through one balanced security-scope and file-coordination owner; bookmarks remain machine-local app state rather than portable package content.
- File and Edit commands now resolve the focused window's document context instead of application-global state; Release builds ignore all automation-only process arguments.
- Accessibility evidence now distinguishes semantic automation from OS-level manual inspection and records the real environment and limitations without claiming unperformed VoiceOver speech or accessibility-setting exercise.

### Fixed

- Debug UI-test workspaces now derive their intended frame from the requested content size and the bound window's native chrome, expose requested left/right and top/bottom safe edges, and fit every explicitly placed test window vertically before AppKit can apply a smaller origin-dependent hosted-screen constraint. Generic inline-text coverage uses Command-Return, while dedicated journeys retain real pointer clicks for status Commit/Cancel and toolbar Preview/Undo/Redo; the production 1100×700 content minimum and Release/non-test sizing and placement are unchanged.
- Generic frame/text insertion UI coverage now exercises Undo and Redo through the production keyboard command path, while a dedicated right-aligned journey verifies both toolbar history buttons remain pointer-operable on displays narrower than the unchanged 1100-point production window.
- Workspace Tab traversal now gives the viewport-preset selector real accessibility focus after the Not Found page, crosses the native canvas boundary deterministically in both directions, and retains redacted focus diagnostics with expected/current identifiers and a screenshot.
- Workspace UI-test readiness no longer depends on the far-right Preview toolbar control being pointer-visible. Shared launch helpers now wait for the accessible workspace shell, capture redacted hierarchy/screenshot diagnostics on failure, and use Debug-only deterministic edge placement solely for tests that need offscreen pointer targets; the 1100×700 production minimum is unchanged.
- GitHub Actions failure artifacts now use the official Node 24-based upload-artifact major.

- macOS UI verification now waits for explicit accessible launch/workspace readiness, keyboard-focus settlement, and toolbar hittability; reduced-motion loading keeps a stable static progress element, UI-test windows are deterministically visible, and launched applications are cleaned up after each journey.
- GitHub Actions now uses checkout v5, records its macOS/Xcode environment, and retains the redacted verification log and XCTest result bundle on failure while keeping `./sf verify` as the sole authoritative pipeline.
- Direct or transactional removal can no longer leave a project with an invalid empty page list, and duplicate published routes are rejected before commit.
- New, Open, Revert, recovery Restore, and window Close now share one native Save/Discard/Cancel decision boundary; cancellation and failed saves preserve the exact active document, history, identity, location, fingerprint, and lifecycle presentation.
- Modified untitled projects now autosave to app-owned, project-identity-keyed recovery storage and can be discovered, restored, saved durably, or discarded after relaunch without writing beside user project files.
- Opening no longer rereads a path to fingerprint validated content, and the deterministic concurrent-replacement, delete/recreate, same-inode modification, hard-link, source/destination/ancestor symlink, sparse-input, recovery-collision, and retirement-failure cases preserve the last committed document and external bytes at their exercised seams. The remaining macOS final-syscall limitation is documented in ADR-0007/OD-014.
- Stale lifecycle success, failure, and cancellation can no longer reattach canonical state, metadata, history, recovery state, failure state, or UI phase after New, Open, Revert, Restore, or Close; autosave burst coalescing and revision order are now verified without wall-clock sleeps.
- Terminal or non-incrementable document revisions now fail with a typed actionable error while preserving the exact committed document and command history instead of risking integer overflow.
- External project change or deletion now enters explicit conflict state without replacing the active canonical project; relocation updates the durable URL and persistent access while preserving document content.

### Known limitations

- Current history schema v2 is intentionally bounded to the current command kernel; schema v1 has an explicit compatibility adapter. Future command types, checkpoints, coalescing metadata, immutable historical golden inputs, and migrations require explicit schema support.
- Foundation exact-key checks run after Foundation JSON parsing, which collapses duplicate keys; a duplicate-key-preserving parser remains a future hardening task.
- Trusted app-owned staging/quarantine/recovery-tombstone reclamation requires owner resolution of OD-014. No automatic cleanup claims protection against a hostile same-UID final-syscall race.
- The canvas editing interface and Preview behavior remain bounded placeholders for later work items.
- Local alpha packaging is unsigned and not notarized.
- Final sandbox/distribution verification remains pending owner-approved publisher and trust configuration; the local Release candidate is deliberately unsigned.
# 2026-10-20 focused pointer acceptance

- After owner confirmation of a clear screen, the unchanged compact internal
  Button/Link target-removal and toolbar Undo journey passes 1/1 (52.649s).
  Both new retained captures were visually inspected. OD-024 resolved without
  product/test changes, permission changes or weaker assertions; integrated
  verification remains pending.
