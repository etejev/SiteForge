# SiteForge Visual Contract

## December 1, 2026 — AWS Quick lanes PB–PF (source only; visual acceptance pending on the Mac)

Nothing below has been built or seen on a Mac; Codex's visual pass (Light, Dark, Increase Contrast; 1× and 2×) decides
acceptance ([Mac checks](CODEX_MAC_CHECKS-2026-12-01.md)). Text taken from the lane reports' visual-contract lines.

- **Editor colors (OD-173, lane PB2V):** the editor follows the system accent (selection, primary buttons, tool rail, tab
  underline, Pages/Layers rows, focus, Start window); error text uses the system red; the component-editing bar uses the
  canvas-bar gray; Check Website shows unsupported and policy-blocked findings in the standard warning color. Toolbar and
  canvas context bars: see "Surface system" below.
- **Object Outlines (OD-175, lane PBV):** unselected objects show editor-only outlines — solid for containers, dashed for text
  and links, stronger with Increase Contrast — that follow pan and zoom; View › Object Outlines turns them off (view
  preference). Never drawn in Preview, export or page snapshots.
- **Inspector (OD-180, lane C1):** three panes Properties | Interactions | Accessibility; full order under "Application
  navigation" below. Inspector scope header gains a small Name field under the title for one selected object (lane E1U).
  Value Sources: a container on a page with page flow shows the caption "Applies to its contents" under Opacity (OD-157,
  lane PF-F2).
- **Navigator outline (OD-181, lane C2):** outline rows indent 12 pt per level, chevron 12 pt, kind icon 16 pt, badges in
  caption2 secondary; bands (Header, Body, Footer) are headers; disclosure memory is editor-only (UserDefaults per document on
  this Mac, never in the project). The Pages tab lists a Website section, grouped pages (Home first, /route folders, Collection
  Templates, Utility) and the open page's contents (top-level objects by default).
- **Shared site header/footer (OD-165, lanes C3a/C3b):** banner "Site header · used on N pages · edits change every page"
  with Edit Site Header / Detach for This Page; Edit Site Header bar "Editing Site Header & Footer · Used on N pages · edits
  change every page" [Done]; hint "N pages have the same header. Make it the site header?" [Review…] [Not Now]. New Page
  shows "Header & footer: Site / None".
- **Snapshots and Compare Versions (OD-050, lane E1S):** Snapshots sheet: Automatic section below the named list (toggle + rule
  caption + rows with Restore/Compare/Keep as Named/Delete); sheet max height 640. Compare Versions: segmented Changes |
  Visual above the version pickers; Visual = page/breakpoint/language pickers + Render, Side by Side | Overlay | Differences
  (system red outlines).
- **Import Assets sheet (OD-130, lane E1S):** at most 760×600: header bar, explanation, summary line, rows (checkbox, kind glyph,
  name, kind·size·folder·status caption, licence picker for fonts), footer Add Files… / Cancel / Import N Assets (primary).
- **Command registry and right-to-left editing (OD-166, OD-090, lane E1U):** View menu nudges ⌥⌘←/→/↑/↓ move 1 px and ⇧⌥⌘
  + arrows 10 px; Quick Open has a "Commands" section (title · reason in secondary color when unavailable · shortcut). Mirror
  Layout help: "Show the default language's right-to-left layout the way exported pages do. Turn off to see the authored
  left-to-right layout. Moving, resizing and text editing follow the mirrored layout."

## November 21 — owner-selected native system grays

The owner requested “use macos default grays instead of black backgrounds.”
This supersedes the prior fixed Testing/monitor black palette and custom native
chrome RGB values. Use window, under-page, control-background, label and separator
roles from AppKit/SwiftUI. These resolve with application appearance and macOS
accessibility. Website paper and authored website colors remain document data.
The former custom palette's fixed RGB-distance assertions are replaced by native
role identity, opaque fallback, role separation and unchanged-paper assertions;
final native captures assess their actual appearance. Approved geometry and
interaction references remain current. Keep the progress indicator native,
thin, rounded and blue and all peer controls stable across state changes.
The detached helper receives the app appearance through its owned launch
environment and scoped live appearance notifications, including preview/cancel;
it never changes global macOS preferences.
[Review evidence](../evidence/SF-NATIVE-UI-CONSISTENCY.md).

## November 15 — approved native interface

The [approval packet](../coordination/APPROVED_NATIVE_UI_REDESIGN.md) records
the ten reference windows and their exact 2× dimensions. Its measurements
supersede earlier Start, Navigator, Inspector, and Settings dimensions below.
The [redesign evidence](../evidence/SF-NATIVE-UI-REDESIGN.md) tracks the native
captures and verification for this pass.

Start uses a 224-point sidebar, then the same layout during opening, failure,
and recovery. The workspace places authoring tools in a 48-point rail. Both
sidebars use a 41-point tab row, a common baseline and bottom rule, and a
two-point selected underline. At compact width, the 268-point Navigator
shows five labels. The compact Inspector uses the native More control.
Page actions reserve fixed space, reveal on pointer or keyboard interaction,
and retain the same page identity after a rename. Design exposes the current
Page Background through the shared fill editor. The empty artboard has no
instructional controls.

App Settings and Website Settings share a 201-point sidebar and flat form
sections. The 860×470 App Settings reference includes its native title bar.
The 860×480 Website Settings reference is a project sheet. Both use
scrolling to preserve controls on smaller displays and with larger text.
The correct live document, rendering, preference and testing states supply
the visible values. Native title bars and command validation stay with AppKit.

For ordinary UI tests the main window fills the active display’s visible frame.
The test harness requests approved artboard screenshots and existing compact
or safe-edge states after the main window has opened. AppKit owns auxiliary
window geometry.

## Current visual acceptance —2026-11-02, closeout remains IN PROGRESS

Native Header/Footer are actual semantic containers for their child controls,
not overlapping background leaves in the accessibility tree. Paint-only surfaces
inside those groups do not become competing AX targets. Header/Footer labels
and geometry remain discoverable. The native popup fills the resolved navigation
frame;90 points is a minimum allocation budget, not a cap or visual offset.
Both strict native journeys pass511.484s/50.786s with geometry/pointer/focus/
destination assertions unchanged.19 originals were reviewed in temporary
`siteforge-native-two-required-reviewed-20261102`: upright readable native menus,
visible restored focus, aligned430-point controls, clean320/430 browser states
and768 inline links. No selected-grid chrome enters the website. This supersedes
the native pause below, but does not itself establish a green full gate.

The later ordinary/responsive comparison preserves matched548×516 geometry and
all four AX collapse checks. Its ordinary Footer baseline incorrectly included
the deliberately reopened Header popup; the final screen correctly shows both
closed. Keep mutual exclusion, but compare final pixels with the same viewport's
all-closed baseline. The original full selector now passes972.799s; all four
comparisons have zero changed pixels. All14 original screenshots were inspected:
readable upright panels, upward Footer opening, visible focus and no close residue.
The two storage-backed retries pass2/2 with9 originals inspected: aligned
selection, distinct pasteboard/page, readable named-copy sheet and truthful Saved
reopened state. These observations do not replace the outstanding native gate.
Native Preview's read-only probe confirms the visible popup wins the real AppKit
center hit-test, but does not waive failed cross-process AX/pointer acceptance.

The strict generated-browser Escape/pixel journey now passes, first822.330s in
`focused-01d348fd-ecd6-45e0-a32f-8e6b3474ba13`, then1011.238s in the stable
full inventory. All four320/430 Header/Footer former-panel comparisons are
0/33600 changed pixels (allowed33); wider768 and real destinations pass. Nine
originals were inspected. The intrinsic closed-menu layout correction preserves
canonical geometry and the shared runtime. Historical residue failures below
remain diagnostic history, not the current strict-browser outcome.

Post-inventory originals also confirm readable, contained component search and
filter controls, upright inline/committed typography, aligned fill/selection,
and visible native opacity controls after real scrolling. The Where Used row
must respond across its entire bounded visible label, including the central
space: its corrected pointer journey passes33.692s and dismisses the sheet
before selecting the exact linked instance. These scoped visuals do not certify
native Header Menu pointer readiness: that remains failed. Presentation-context
comparison is being replayed after a measured Safari page-zoom setup correction.
See [the current inventory and focused receipts](../evidence/SF-LOCAL-BUILDER-FULL-INVENTORY-20261102.md).
No full-green, milestone-complete or Git handoff claim is made.

## Historical menu-closure failure —2026-11-02, superseded by strict replay above

FINAL: the new actual-pixel gate fails1/1,106.962s in
`focused-8bc86f35-54f4-494c-985e-15d9244794b0`:1855/33600 former-panel
pixels differ after Escape (allowed33), while DOM/focus/hit checks pass. A unique
visible fixture prefix rules out an older Home document; the exact recording
frame shows the same residue. Earlier assertion-only passes below are NOT the
current method's acceptance. No active run; no accepted visual fix. Preserve
this failure and the pixel gate. See the focused receipt's Final pixel gate
section for original filenames, interrupted scaling attempt and next bounded
same-artifact/non-RDM investigation. No full gate/Git/install was run.

A closed DOM, aria-expanded=false, checkVisibility=false and restored summary
focus do not override contradictory original-resolution screenshots.
At320/430 the screen-before-Inspector originals still paint Header/Footer panels;
at768 inline navigation remains readable. Do not label narrow closure fixed.
The explicit closed-CSS experiment is removed as ineffective. Actual shared
script delivery and Escape execution are proven, not a visual repair.
Latest exact images/results are in the012–016 focused receipt.

## Latest bounded013 visual observation —2026-11-02, NOT complete acceptance

Independent native Footer originals show ordinary pointer-opened Home/About,
keyboard focus and actual About navigation. Native Header ordinary XCUI click
still fails. Both controls are visibly upright/in-bounds; correct local native
hits do not certify cross-process readiness. No further host/role/frame rewrite.
All nine independent Safari originals at measured CSS320/430/768 were reviewed:
title/navigation regions remain separated, narrow menus are readable and768 uses
inline links, with no editor grid/selection contamination. Long titles ellipsize.
IMPORTANT: after-Escape images still paint menu panels despite a focused summary.
Focus is not proof of closure; correlate live details.open/aria-expanded/script
state versus paint before acceptance. Do not classify these as passing visuals
or invent a cause. Exact filenames and retained failures are in the current
focused receipt; older unreached statements below predate this independent proof.

## Focused012–016 review — partial,2026-11-01

Current observed evidence supersedes the historical UNRUN statements below only
for the exact [focused receipt](../evidence/SF-LOCAL-BUILDER-012-016-FOCUSED-ACCEPTANCE.md).
Reviewed Save/reopen and output-repair originals show coherent native panes,
upright text, grid gutters, aligned authored surfaces/selection and explicit
invalid/blocked/repaired states. The Save fixture's hidden legacy node is not
blank-project content. The scrolled Design screenshot still truncates a state
opacity draft placeholder; do not claim universal label/large-text acceptance.
Canvas accessibility/actions must respect its own window's document-modal sheet
and restore afterward, without disabling other windows. Its exact regression
and actual Save/repair journeys pass. Native Preview Menu geometry/appearance
alone is insufficient: its keyboard/pointer activation remains unaccepted;
the same sheet's standard controls work. The later bounded native-control repair
visibly opens Header Home/About with Down and restores focus on Escape, but
initial pointer readiness still fails. The approved AppKit host experiment
did not improve that boundary and has been removed. Original native hosting is
restored; no further host replacement, AX ownership fabrication or test waiver
is implied. Corrected time-aligned review proves the prior Safari frame was after
test teardown, not key dispatch. Actual native-control originals show one upright
readable popup with current-page checkmark and no proxy/ghost paint; Footer and
measured-Safari interactions remain unreviewed/unaccepted in013. No universal
runtime, larger-text or pointer certification is claimed.
No complete visual/full-verification or delivery claim is made.

## 016 integration closeout — source direction, NOT visually accepted

Retain012 plain-language/app-versus-website scope and014 identity-stable native
fields/cards. Display refresh must not erase dirty Design text or announce a
committed color as the value of an unfinished field. Show stale/invalid recovery;
Escape reloads, valid Save/Preview uses existing commits, clean-only navigation
never commits unrelated input. An equivalent value must not leave a valid editor
stuck dirty. Check Website during writing shows the actual running status with
Wait/Cancel guidance rather than restarting it. Keep retained output distinct
from current findings and forbid actions on a replacement project's artifact.

No new screenshots or concept comparison were performed; seven new code methods
and the refined015 native journey are UNRUN. The [016 current matrix](../evidence/SF-LOCAL-BUILDER-016-SOURCE-INTEGRATION-CLOSEOUT.md)
is the finite deferred normal/compact/enlarged/focus/browser acceptance handoff.
Do not infer visual/runtime acceptance or auto-start017/testing/full verification.

## 015 output repair — source direction, NOT visually accepted

Preview and Check Website findings use a shared readable severity/explanation/
repair hierarchy. Keep native focusable actions as separate accessible children;
show one exact existing-editor action only when its receipt/context/target is
current and safe. No arbitrary name/prose-derived editor or invented resource
route. No-target findings retain their instructions without a misleading button.
Long findings scroll centrally while footer actions remain reachable. Preserve
native materials, readable wrapping, keyboard operation and quiet section framing.

Keep last successful output and latest findings visibly distinct, including two
attempts at one revision. Refresh is explicit; Export identifies the retained
successful artifact, never a failed plan. Navigation is not repair: after exact
live selection/renderer adoption, close the panel and restore existing Inspector
section/focus. Drafts/IME, stale contexts, unavailable targets and active Export
must retain bounded recovery explanations without committing unrelated edits.

Five code methods and one native journey are UNRUN. No screenshots, measured
compact/scaled focus review, concept comparison or visual acceptance exists.
[015 evidence](../evidence/SF-LOCAL-BUILDER-015-PREVIEW-REPAIR-WORKFLOW.md) lists
remaining acceptance. IN PROGRESS; no automatic execution or016.

## 014 stable Inspector — source direction, NOT visually accepted

Use actual strip geometry and shared current-label/font measurement. Five full
destinations fill one usable row whenever they fit; otherwise preserve explicit
native overflow, not clipping, horizontal scrolling, tiny type or a second row.
Keep visible keyboard focus, quiet ordinary pointer selection and native AX.
Retain1100×700 support,500-point canvas minimum and existing pane maxima; measured
tab demand can raise a pane minimum only within its available budget. Enlarged
fonts grow the strip height, not truncate against a fixed32-point row.

Inspector groups use leading full-width header/divider/content with current
tokens/materials/contrast fallbacks. Persistent labels sit above usable editors;
numeric field columns depend on label minimums and pane width, never draft text.
Long actions wrap/stack while preserving editor identities and actual commit/
cancel/focus behavior. Common formatting remains directly reachable; mixed,
invalid, locked, missing and source explanations remain visible. Do not add
nested decorative cards, a new Settings layout, theme or smaller labels.

Header/Footer, Text Essentials/Design and Component Content are source-refined.
Four code methods, one native journey and one affected existing test are UNRUN.
Original01/05/12 concept files were not available in the inspected repository;
no new screenshots/comparison or visual acceptance exists. The014 evidence
records exact fit equations and deferred normal/minimum/wider/increased-text
acceptance. Mandatory verification remains deferred, not waived. No015.

## 013 narrow automatic chrome — source direction, not visually accepted

Reserve usable Menu space before default title width in eligible automatic
Header/Footer phone rows. Preserve full semantic title/help and complete-line
policy. Hidden titles consume no reservation; Menu requires a visible available
destination. Custom dimensions/fonts/spacing remain with existing-settings repair
guidance and output safety blockers. Native/CSS share containing-box priorities,
not preset coordinates. The existing native 90-point budget is not a breakpoint
or authored property. Nine code methods and one native/Safari journey are UNRUN;
new screenshots and compact/browser visual acceptance remain deferred.
The013 continuation uses the same real available-destination context for Menu
presence and allocation. No slot for empty navigation; broken links remain
truthfully disabled without a Menu floor. Existing controls explain missing/empty
destinations; no ghost Menu or forced hamburger setting. Source-only usability
review is complete, not a visual receipt. Footer originals remain unreviewed.

## 012 usability/language source direction — not visually accepted

Common formatting commands belong in the selected-object header across all five
Inspector destinations, not behind Inspector Tools. Search/pinning and advanced
geometry transfer may remain secondary. Keep applicable/skipped/mixed and failure
feedback visible; details may move to help, never disabled-state explanations.
Assets' import action has a visible native text label. Preserve native spacing,
flat Inspector sections, Settings cards, readable five-destination tabs, palette,
centered empty canvas and persistent viewport controls.

Use Inner spacing, Space between items, Exact size, Fill available space,
Fit content, Smooth scaling and Screen size for their specific authoring roles.
Image Fit/Fill semantics are distinct. Explain gradual scaling and preview-width
versus property-edit scope. Source labels identify Set here / Uses Desktop /
Uses component default / Uses website default without changing stored intent.
Settings headers expose app-local scope; Site & Page Settings is project content.
Settings window/pane geometry is unchanged. No new theme, branding or panel model.

These later source changes are UNVERIFIED. No new originals were captured or
reviewed; original01/05/12 PNGs were unavailable in the checkout during this pass.
Their recorded reference mapping guides source intent, not a new visual pass.
Normal/compact/increased-text visual acceptance and verification remain deferred
under the owner's execution pause. The title receipt below predates012 edits.

012 continuation wording is also source-only: distinguish original components,
linked copies and independent copies; Use original value applies to one valid
copy value, while counted reset/removal names its actual scope. Missing data is
kept recoverable, never presented as repaired by removing a custom value.
Fallback-only slots are Default contents/top-level items, not supported custom
contents on each copy. The shared component Inspector owns the direct original/
independent actions without a Design/Content detour or duplicate editor.

Reusable-style creation identifies a solid-color/opacity sample, distinct from
full-family Reuse Formatting. Short row actions retain precise native help.
Comparison counts identify objects with custom screen-size values; zero is not
a visual check. Conversion/reset help identifies the values removed and the
next source. Longer spacing labels sit above fields and Smooth scaling controls
stack using existing spacing, without changing pane/window geometry or fonts.
Five new code methods and one native journey are UNRUN; original-resolution
normal/compact/increased-text review is still required after separate approval.

## Targeted title-overflow receipt —2026-10-30

For the measured current Safari path, a managed title's authored box owns
geometry and vertical centering; one neutral noninteractive inner span owns
complete-line truncation and the same4-point horizontal inset as native text.
Retain full semantic/accessibility text, IDs, wrapping/hard-break policy where
applicable, visibility and typography. Never globally nowrap body paragraphs,
grow fixed boxes or shorten authored content to hide overflow. Actual CSS widths
1440/430/320 andscale1 were measured; all15 final originals inspected. Long,
short, hidden titles and multiline body pass. Existing320navigation exhaustion
and broad cross-engine/older-browser/fluid-type certification remain deferred.
Later012 source-only language/layout edits require separate future acceptance.

## 2026-10-30 bounded focused visual acceptance

The historical source-only notes below are superseded only for the observed
007–010 states in the [focused receipt](../evidence/SF-LOCAL-BUILDER-007-011-FOCUSED-ACCEPTANCE.md).
Width/comparison/review, formatting feedback and normal/compact chrome-copy
originals were inspected. Native canvas resize must assign raster/text layer
frames in identity coordinates before restoring shared pan/zoom reprojection.
Artboard clipping is specified in live viewport coordinates and converted once
into each retained raster subtree, including after new-plan adoption. Validation
rows and review navigation must not displace paint or leave off-page slivers.
Three exact compositor regressions pass. Real Safari startup/export cancellation/
reopen now passes and its six originals were inspected. The retained long
fixed-height title wraps/clips in Safari unlike native truncation; browser
typography/overflow parity remains unaccepted. No full verification or general
browser/scale acceptance is claimed.

## Responsive layout review — source extension awaiting acceptance

SF-LOCAL-BUILDER-008, bounded SF-0606-002/003/004/006/007/008,
SF-0602-002/003/004/006, SF-0402-002/003/006 and SF-0701-003/006.
Use the existing Compare sheet, dark cards, spacing and real responsive samples.
Horizontal boundary crossings are labeled Review, not automatic errors. Show
the exact sampled width, object/containing bounds and winning sizing source;
intent may be deliberate. No tap/glyph/collision heuristic or fake all-clear.
Provide readable native Review element, Refresh/Cancel/progress/error guidance.
Keep finding rows scrollable and bounded with explicit totals; no new toolbar
audit pane. Keyboard/accessibility semantics must retain full measured context.
Review opens the exact real node at the exact sample width in the existing Layout
sizing section. It does not widen the viewport, move geometry or apply a fix.
Off-artboard content stays clipped; inspection must not create ghost chrome.
Ordinary controls and Undo/Redo remain the authoring path; stale context must not
look current. Linked component internals, viewport-fixed/sticky subtrees and
managed navigation chrome are explicitly outside this horizontal review slice.

SOURCE ONLY: ten code methods and one six-screenshot UI journey are UNRUN.
No original-resolution visual, accessibility, scale or runtime acceptance is
claimed. Later normal/compact visual review and mandatory verification are
deferred under the renewed no-testing hold, not waived.

## Custom responsive width — source extension awaiting acceptance

SF-LOCAL-BUILDER-007 / SF-0602-002/003/004/006/008: expose a readable native
Width field labeled CSS pixels beside the breakpoint picker. Width is scene
inspection state, independent of zoom/display scale, not canonical project data.
Presets set exact references; the effective breakpoint follows Mobile <600,
Tablet 600..<1024, Desktop >=1024. Return and valid focus loss commit, Escape
restores; invalid/incomplete drafts keep the last valid canvas and explain recovery.
Keep the persistent header usable at practical minimum width by wrapping groups,
not labels or controls. Accepted width changes use fitted artboard/pasteboard
presentation with canonical geometry and selection identity unchanged. Comparison
shows three preset references and a distinct current-width sample, with bounded
progress while shared resolution runs off-main. No stale sample is current.

This extension is SOURCE ONLY: no new screenshot or runtime/visual acceptance
has been performed. Normal maximized and compact original-resolution review,
keyboard/focus and error-state review remain required after owner approval.

Retained numeric/font input must be announced as the current uncommitted draft,
not replaced in accessibility by a computed canonical value. Native popovers own
their own hit-test/containment surface. Viewport focus publication follows the
completed AppKit responder transition, preserving real Inspector refocus/Escape.
Website mobile menu activation must survive transient document-body focus without
collapsing its target; Escape and real outside controls retain dismissal behavior.

The 2026-10-23 eight-width native-export Safari review preserves fixed authored
template geometry: its 342-point Mobile frame at X=24 clips at 320, and its
1100-point Desktop frame at X=170 clips at 1024. This is not universal responsive
fit acceptance or permission to rewrite fixed values silently. Opt-in conversion
remains a separate explicit action. Exact screenshots/limits are in the 005
integration evidence; editor chrome never enters the exported page.

New Page defaults to blank content. Its explicit Copy current page content
choice produces independently editable structure and page settings. When the
site has a shared Site header or footer, a new page uses it by default (OD-165
D3); editing a Site header on any page changes every page using it and shows
"Site header · used on N pages". Detach for this page makes an independent copy. Name, route and copy intent commit once; Cancel resets
the choice. Include All Pages belongs to the selected Header/Footer and preserves
custom navigation labels/order. Full information remains in native controls at
compact width with scrolling, not clipped targets. Text-only selection shows
Text Colors beside Typography and starts at Text Foreground; mixed selections
must not silently borrow the primary target. Title provenance must describe the
same shared resolution used by canvas/output, including a stored legacy fallback.
Focused 2026-10-21 captures verify these controls and independent Aurora copies;
this is not global sharing, responsive conversion or universal output parity.

Opt-in Fill/Hug content uses the same authored width, wrapping, padding and
flow in canvas and website output. Row-to-column breakpoint changes must not
turn a fixed Button width into a flex height. A free-Frame overlay grid hugs
its width-resolved content with content-sized rows, not an oversized earlier
intrinsic track. Editor-only selection never enters that output. The Workflow
Study's eight-width Safari/native comparison is recorded in
`../evidence/SF-LOCAL-BUILDER-001-RESPONSIVE-WORKFLOW.md`; it is bounded evidence,
not universal browser/font parity or permission to rewrite existing fixed sites.

Welcome recovery distinguishes an automatic crash-qualified offer from manual
history inspection. Legacy, normal-exit and still-live session snapshots must
not masquerade as crash evidence. Review Recovery History remains an explicit
native action; inspection and Later preserve bytes and the current document.
Aurora Editorial creates an independent editable example through the ordinary
package/resource lifecycle, not a screenshot or special renderer. These new
Welcome states have focused native clean/crash/manual-history and installed
sample evidence recorded under SF-LOCAL-BUILDER-001. The integrated gate remains
separate; a passing model check alone never establishes visual acceptance.

Project Site Settings is distinct from application preferences. Its native
sheet owns draft site/page metadata and a search-snippet preview; the preview
and Cancel/Apply remain visible while longer forms scroll. Empty values inherit
defaults, and reset removes authored overrides. Dark editor appearance does not
recolor the website or metadata output. This bounded SF-1207 checkpoint has
focused native screenshot evidence under SF-LOCAL-BUILDER-001, not integrated
Aurora/installed-app acceptance.

## Owner-selected dark editorial editor — 2026-10-17

SF-LOCAL-BUILDER-001 uses original render 01 as its structural direction:
slim navigator, dominant framed canvas, compact persistent viewport controls,
and clearly separated Inspector sections. Translate that composition to a
deliberate neutral charcoal/slate editor, not a black overlay or a substitute
layout. Keep the approved compact toolbar and fixed render-12 Settings geometry.

`SiteForgeVisualSystem` owns the shared sRGB dark chrome, raised sections and
pasteboard surfaces. Near-white native primary text, muted secondary text,
restrained separators and blue control/selection accents retain native keyboard
focus. Reduce Transparency uses opaque surfaces; Increase Contrast strengthens
boundaries. Unset application appearance defaults to Dark; explicit Light and
Follow macOS preferences remain authoritative, reversible and project-independent.

App appearance never recolors website content: artboard paper, authored Aurora
photography, fills and text retain their canonical colors in canvas and Safari.
All Inspector destinations must share the same heading/divider/section treatment,
and pointer selection must not acquire a redundant persistent outer focus ring.
Installed blank/Aurora/selection/Inspector, Settings and Safari captures are still
required before visual acceptance; tokens and focused checks alone are not a pass.

Focused source checkpoint, 2026-10-18: the canvas receives remaining width first;
navigator/Inspector use measured 344/384-point ideals. At normal widths (1280
points and above), minima are 324/356 so all five labels remain directly visible
in one row. Compact minima are 250/280; the center keeps at least 500 points.
Only genuinely constrained or increased-text layouts may use a visible native pull-down
with every destination, a truthful selected value and keyboard/AX focus. It must
paint its displayed menu-item icon; an invisible but operable target is a defect.
Selection tint alone identifies pointer-selected tabs; native keyboard focus
remains visible after keyboard input. Shared native sections include Accessibility,
Image Fill and Fill Layers. Five original-resolution source-app captures and
focused editing/traversal checks pass; this does not substitute for the final
installed Aurora and Safari comparison or integrated verification.

## Owner correction — 2026-10-15

These clarifications supersede conflicting earlier adaptations. Navigator and
Inspector destination segments fill their available pane width with balanced
centered labels. Keep complete selected labels, native overflow when required,
and no clipped/two-line destination fragments. Inspector sections have quiet,
distinct inset boundaries and readable headings. Show ordinary Text editing
first; component exposure/recovery/slot controls appear only in context, with
advanced property tools collapsed until requested. Real operation/error status
remains accessible; implementation narration is not routine instructional UI.

Settings is a non-resizable secondary window with native titlebar clearance,
no sidebar-collapse toolbar and a persistent 250-point sidebar. Preferred content
is 970×740 points; all destinations share a 680-point form and 632-point cards.
On smaller screens one bounded policy fits the content without destination-
dependent resizing. Production document windows retain their existing policy.

Header/Footer titles and navigation are actual authored Text/Stack/Link content,
not editor fixture rectangles or duplicated labels. Included-page controls hide
links without deleting pages. The Mobile menu is one genuine native control on
the resolved Navigation surface, not duplicate menus on Header and child Stack.
Missing content retains its identity and offers truthful recovery. Welcome
Review Recovery/Later preserves genuine owner data without a startup loop.

Fitted local Preview uses the same native authored-text metrics as the canvas,
including scale, font, insets, baseline and foreground. Ordinary Text must not
inherit the Inspector font or gain an invented background/border. The enclosing
authored group applies opacity once; text drawing does not intercept link input.
The genuine Preview link button owns its complete authored rectangle, including
transparent text space, as its content/hit shape. The latest explicit-shape
correction has focused metric coverage and native navigation acceptance:
the real pointer journey opens Contact and Back/Forward without document
mutation. Its original-resolution capture was reviewed after OD-021 recovery.

SF-PRODUCT-UI-010 now has original-resolution visual review and accumulated
verification acceptance (636 model/integration +119 UI tests). Native adaptive
tab overflow at practical minimum remains the readable alternative to clipping
or abbreviating full Inspector destination names. This bounded acceptance does
not imply broad preview/export or release parity.

### Current native title and bounded empty hint

The document title follows the owning lifecycle directly, including native Save
As and clean/Edited transitions. The centered empty-page hint uses an opaque
native window-background surface so primary/secondary text remains readable
over either light artboard or dark pasteboard. Its footprint remains bounded;
canvas input outside the visible hint is not intercepted. Compact tab bars
reveal the full selected label and retain a native all-destinations overflow
menu rather than compressing selected labels or adding a second row.
Automatic website text uses neutral dark paper ink in both editor appearances;
explicit authored foreground remains authoritative. This shared committed/inline
resolution must not change authored geometry or tint glyphs with selection blue.
Native File New/Open remain available after closing the last document window.

## Owner-local delivery overrides — 2026-10-13

These overrides supersede conflicting reference adaptations below. Use compact
native icon toolbar actions, not tall stacked tool cards. Keep Elements, Insert
and shortcuts available. Center the compact empty-page hint in the actual usable
viewport with only its visible content accepting input. Pair geometry fields;
ordinary Inspector actions remain inline. Normal-width side panes may widen to
keep destinations readable; practical-minimum/dynamic content may scroll.

Settings are application-wide: no App/Project/Workspace selector or authored/
inherited/local-only badges. Preserve genuine authoring provenance in Inspector.
Advanced contains self-service testing. The regular owner-local installed app
provisions its development harness automatically; official distributions without
that provision show an honest unavailable state. No Experimental Options switch
or separate experimental app is required. Updates uses one internal stable policy,
not a release-channel selector; signed/integrity/compatibility/owner installation
boundaries remain fail-closed. Reports persist across app relaunch. Testing runs
in a distinct app identity and never consumes the owner's website documents.

## Owner-selected references — 2026-10-13 (supersedes render 04)

Primary editor: **01-editorial-canvas.png**. Responsive/other editor direction:
**05-responsive-mobile-canvas.png**. Settings: **12-settings-canvas-accessibility.png**.
All three actual full images were inspected before implementation. Loading's
approved direction is unchanged. This is a visual add-on, not Prompt 3.

01: light neutral paper/matte chrome; narrower navigator (~17% of reference
width), slightly wider Inspector (~19%), dominant canvas; compact icon-over-label
tools, persistent secondary viewport strip, small search rows, thin pane dividers,
flat Inspector section headers and controls rather than repeated rounded cards.
05: the same hierarchy in charcoal chrome, clear medium-gray pasteboard, white
bounded website surfaces, bright native blue selection, restrained separators;
responsive ownership is explicit, not copied content. 12: vertical icon/text
Settings sidebar, roomy content area, white rounded groups with dividing headers,
consistent native rows and reset/apply actions. Website copy, photos, store cards,
rotation/effects controls, speculative setting scopes and decorative preview
objects are not editor features and must not appear in blank projects.

Production roles: 344-point navigator/384-point Inspector ideals with bounded
250–360/280–420 ranges and normal-width minima 324/356; 12-point pane inset;
36-point status role. The center remains the largest pane. Settings uses
250-point sidebar, 1040-point content maximum and 1180×780 ideal content sizing,
retaining native minimum adaptation. Inspector groups are flat/divided; Settings
groups use 14-point radii and 18-point padding. Matte native material tint is
shared by all editor regions; light/dark semantic palettes separate pasteboard,
paper artboard and boundaries. Increased contrast strengthens edges; Reduce
Transparency uses opaque surfaces. Launch material fallback retains its prior
approved palette. Authored values/coordinates, clipping, grid policy and exports
are unchanged. References guide adaptable native layouts, not fixed screen pixels.

Runtime inspection is newly authorized, with focused checks only. Source mapping,
captures/results and remaining deviations belong in
`../evidence/SF-PRODUCT-UI-009-SELECTED-REFERENCES.md`; no visual pass is claimed
until original-resolution app-only captures are inspected.

## SF-AUTHORING-122 connected integration — source acceptance pending

Owning content/cell bounds determine nested Section width and fitted height;
authored height remains separately inspectable. Padding and parent-local origin
conversion apply once. Hidden and non-renderable geometry-less nodes consume
no marker/render space. Page height includes root padding; Footer follows
connected content, not the screen bottom. Navigation uses one bounded row and
truthful current/missing labels; only visible links produce an operable menu.
Visitor expanded/focus state is noncanonical. Existing UI-008 groups, spacing,
native menu and explanatory captions remain. No screenshots/native/browser
visual acceptance exist for this prompt; Prompt 10 owns the complete matrix.

## Connected page flow and experimental testing — source-only, 2026-10-13

New connected Sections span their containing content width; Header is first,
Footer follows body content, and old unmarked content never silently moves.
Solid insertion/reorder markers are transient editor chrome, not authored
rectangles. Dedicated native settings show derived width/position, editable
height and padding, stable page links and explicit legacy conversion. Mobile
hamburger Preview is a native keyboard-operable menu; empty navigation has none.
Prompt 10 owns actual screenshots and visual acceptance for this source.

Experimental Testing requires an explicit experimental binary plus an off-by-
default application preference. Ordinary distributions have no Testing route
or launcher/resources. Progress has separate Code testing/UI automation
sections, real completed counts and indeterminate unknown inventories. It
never activates over the tested app, never closes automatically at completion,
and closing progress does not cancel. Explicit confirmed cancellation affects
only collector-owned process groups. Tests/visuals for these controls are unrun.

## SF-AUTHORING-120 source-only recovery addendum — 2026-10-13

Component conflict recovery uses a shared native GroupBox, non-color-only warning
summary, typed retained values, concise reason/recovery text and original-source
navigation. Missing sources are explicitly unavailable rather than guessed.
Reset-one/reset-conflicts disclose loss/default consequences before a native
confirmation alert with Cancel/Escape. Healthy values and organization are not
part of Reset Conflicts. Original restoration uses existing Undo/project data.
No runtime screenshot, accessibility or visual acceptance is claimed before
Prompt 10; inspect maximized/compact and light/dark states then.

## SF-AUTHORING-119 source-only organization addendum — 2026-10-13

Component Content Inspector groups known properties under flat definition-owned
names and orders them by explicit positions; groups appear at their first
property and retain property order within each group. Existing definitions use
property type plus canonical ownership order, independent of remapped UUIDs.
Ungrouped is explicit. Headers/labels are one-line with full help/accessibility
information. Existing typed native fields retain provenance/reset; conflicts
remain separate and never borrow another property's value. Definition group
and position drafts use captured identity, Apply/Return, Cancel/Escape and Reset.
No visual acceptance or executed accessibility result is claimed before Prompt 10.

## Coherent native design system

Directional renders are concept evidence, not independent pixel contracts.
Conflicts resolve in this order: the published SiteForge specification,
patterns repeated across the render family, native macOS conventions, then a
scalable accessible implementation. SiteForge does not add per-screen offsets,
hard-coded light/dark colors, or fake controls to imitate one image.

The selected 01/05/12 references above replace the prior render-04 direction.
The product uses one calm three-region shell:
cohesive gray-blue navigator and Inspector surfaces around an opaque blue-neutral pasteboard, an unmistakable bounded
artboard, and authored content. The pasteboard, subordinate world grid,
artboard surface, and artboard boundary use one shared dynamic semantic
palette that adapts to light/dark appearance, increased contrast, window
activity, and Reduce Transparency. Material side panes remain visibly distinct
from that editor workspace. The macOS accent color is reserved for primary
actions, current selection, and keyboard focus.

Navigator/Inspector use the measured 344/384-point ideals and
250–360/280–420-point supported ranges recorded above. This ownership is visual only and does
not change the center viewport's canonical geometry. Settings uses a native
vertical sidebar for Appearance, Canvas, Accessibility, Defaults, Updates, and Support; each
destination uses the same readable content inset and card width.

Spacing uses one semantic scale: 2 points for hairline separation, 3 for tab
strip insets, 4 for micro spacing, 6 for compact peers, 8 for control insets,
12 for ordinary groups and pane insets, and 18 for sections. Controls use a
7-point corner radius, ordinary cards 14 points, and the launch card 20 points.
Typography uses native semantic roles (`largeTitle`, `title2`, `title3`,
`headline`, `callout`, `caption`) so increased text retains the hierarchy.

The canonical token source is `SiteForgeVisualSystem`. Its base grid is 8
points; compact native chrome may use the named 2/3/4/6 point subdivisions,
while ordinary control insets, groups, panes, cards, and launch composition use
8/12/18/32/40 point roles rather than view-local literals. Row, control, card,
and launch radii are 6/7/14/20 points. Navigator and Inspector share a 320
point ideal width. Settings uses a 240 point native sidebar and a bounded 760
point detail column so forms remain readable instead of stretching across the
window.

Light and dark appearances each resolve separate semantic chrome, elevated,
pasteboard, grid, artboard, boundary, selection, hover, disabled, success,
warning, and danger colors. These colors are not authored content. Reduced
Transparency replaces material sampling with the corresponding opaque chrome
surface; Increased Contrast strengthens boundaries without changing layout,
identity, or control meaning. Inactive windows retain structure while using
the inactive selection role. Branded gradients remain confined to approved
identity artwork.

Navigator and Inspector destinations must each remain on exactly one line.
When every label cannot fit, the strip uses horizontal scrolling plus the
native overflow menu; it never wraps into a second row or clips a final label.
The viewport header
does the inverse: it prefers one compact persistent row in a maximized window
and falls back to multiple rows only when the center pane is genuinely narrow.
Empty/off-artboard recovery actions may occupy a separate context row.

The titlebar, navigator, viewport header, Inspector, and status bar align as
one column system. Tab strips use the elevated chrome surface and a quiet
one-pixel boundary; selected tabs use restrained accent tint plus a focus-safe
boundary. Lists, search fields, cards, provenance, validation, and recovery
states consume the same semantic row/field/status roles. A feature destination
must not introduce a private gray, corner radius, or spacing scale.

All native Inspector and Settings groups inherit `SiteForgeInspectorGroupStyle`:
headline, separator, 12-point content inset, semantic elevated surface,
7-point radius, and a non-interactive contrast-aware boundary. Native controls
retain intrinsic sizes and accessibility children. Pages, Layers, Assets,
Components and destination tabs share `SiteForgeRowSurface`: a 28-point
minimum target, 6-point radius, semantic hover and active/inactive selection
treatment, with keyboard focus owned by the native control. Asset thumbnails
are 48 points; Inspector bottom clearance is 80 points; Settings form padding
is 24 points. Chrome/elevated fallback colors are opaque for Reduce Transparency.

Accessibility Settings reports inherited macOS Reduce Transparency, Increase
Contrast and Reduce Motion and explains native keyboard/VoiceOver behavior.
These read-only values are not application overrides and never enter a project
or preference transaction. The source coverage matrix for every concept and
production surface is in `docs/evidence/SF-PRODUCT-UI-008-CONCEPT-CONVERGENCE.md`;
actual-app visual acceptance remains reserved for Prompt 10.

A genuinely blank artboard keeps its canvas center quiet. Its state appears as
a compact header message, “Your canvas is empty,” beside the real Frame and
Text insertion actions, never
as a large centered card that resembles authored website content. The hint and
controls have bounded hit regions and do not intercept the remaining canvas.

Launch, loading, recovery, failure, Settings, empty selection, and unavailable
states share the same semantic header/card hierarchy. They state what is
available and the next safe action; they never imply future capabilities.
Evidence and the render-by-render decisions are recorded in
`docs/evidence/SF-PRODUCT-UI-007-VISUAL-CONVERGENCE.md`.

## Short-display Inspector reachability

At the supported production minimum window size, selected-object Inspector
content retains bottom scroll clearance. On a shorter macOS display the Dock
may overlap the window's lower edge, but the final native control must still
scroll entirely above it and remain pointer/keyboard accessible. This
clearance is editor chrome only and does not change project content or the
production minimum width.

## Native pointer and composition contract

The flipped AppKit canvas backing layer owns the top-left/Y-down conversion.
Owned content, text and overlay composition containers must not flip again.
Raster/text leaf APIs retain their single local drawing conversion. Native
pointer screen positions, painted preview edges and committed accessible bounds
must coincide without changing canonical coordinates or adding tool offsets.
When a creation tool is armed, the empty-state card and empty-only convenience
row yield so they neither obscure the preview nor resize the viewport on commit.
The empty project remains genuinely empty until the user commits insertion.

## Exposed component text (SF-AUTHORING-024)

The source-implemented component action controls (SF-AUTHORING-117) use the
same native groups, padding, destination pickers and validation palette as
Interactions. Content retains visible definition name/exposure/removal,
instance destination drafts, inherited/authored/conflict provenance,
Apply/Cancel/Reset and missing-target recovery. Mixed selection is explicitly
inspection-only for this bounded component-property slice. Drafts remain
scene-local; invalid or stale submissions do not replace committed intent.
No editor click follows authored navigation. Existing Link Preview/output is
supported; Button destination execution is explicitly unavailable. Native
focus, minimum-width layout and screenshots await Prompt-10 acceptance.

Content Inspector names plain-text properties on one linked instance and
distinguishes inherited definition content from authored values, including
empty strings. Native draft fields provide Apply/Return, Cancel/Escape, Reset
and Reset All Text Overrides. Definition Text selection exposes a property-name
and default form; future property types are not presented as working controls.
Missing bindings retain authored text for inspection and explicit reset.
Canvas accessibility text comes from the same immutable snapshot as raster
glyphs. Component badges, clipping, practical-minimum panes and maximized-window
policy are unchanged.

## Local components (SF-AUTHORING-022)

Named fallback slots (SF-AUTHORING-118 source slice) reuse the native Content
group, field and validation treatment. Definition controls name/expose/remove
non-root supported containers; linked instances show inherited provenance,
ordered child names and an Edit Definition Fallback action. Empty and mixed
states are explicit. Binding removal leaves real fallback content intact;
Cancel/Escape restores only the scene draft. Supplied instance content is
truthfully unavailable pending its ownership decision, with no fake enabled
insertion/reset interface. Runtime/minimum-layout/accessibility screenshots
remain deferred to Prompt 10.

The Components destination is reachable through the native navigator overflow
menu when the horizontal tab strip cannot show every full label. Its definition
rows retain readable names, usage counts and Insert/Edit/Rename/Delete actions
at the 1100-point practical minimum. Rename uses a compact native sheet and
updates linked display names without changing stable identities or overrides.
Linked instances distinguish inherited appearance
from independent geometry. Editing a definition displays an explicit breadcrumb
and Exit Definition action above the canvas. Definitions never appear as website
pages. Destructive definition removal names its detach-uses effect and offers
pointer Cancel and keyboard Escape; cancellation must retain linked identity.
New instances fit the visible selected-parent/artboard area without moving the
definition. No expanded child becomes a second editable canonical object.

## Static pages (SF-AUTHORING-021)

Pages exposes New Page and Page Actions, with equivalent native Page and row
context menus. Rows show the display name and route separately; full values and
protected roles remain accessible. Draft sheets keep persistent field labels,
readable validation and native Cancel/Apply semantics. Deletion names its
object/link impact and uses a destructive confirmation. New pages contain
only a non-rendered structural root; page changes do not leave old canvas
objects or editor drafts visible. Duplication is not a template operation.
The Pages search field filters current-document names and routes without
changing selection until an explicit open; Layers search filters only the
current authorized row projection by name without changing NodeID or paint
order. Both display a readable count and no-result recovery, and preserve
visible keyboard focus and Return/Escape semantics.
The Elements query filters native catalogue names/categories but keeps
unavailable entries visibly disabled. Layers' native type picker composes with
name search, retains the structural Root where its kind matches, and exposes
Show Selected Layer when filtering hides selection. A visible Quick Open entry
and View-menu shortcut open a native centered sheet with readable All/Pages/
Layers/Actions scopes, current-document page and authorized current-page
Layer results, bounded scene-local recents, and only the closed non-destructive
View actions. Long result sets scroll inside the sheet; labels, routes, type
names, status counts, and Cancel stay legible at the practical minimum. Query,
scope, and recent state are editor-only and must never appear as authored
content or in a saved site.

## Button and Link authoring (SF-AUTHORING-020)

Button and Link are real Elements and native Insert actions. Content edits
their labels; Interactions edits stable page/section or HTTP(S) navigation
intent. These actions never navigate in the editor. Unsupported selections
receive an explicit unavailable explanation; mixed values are not borrowed
from the primary node. Native fields retain readable bezels inside the
Inspector scroll viewport. Button text uses contrast resolved from its fill
snapshot; label layout shares the canonical text geometry without offsets.
Separately authored objects may intentionally overlap, but visual evidence
must position them through real Layout controls so both can be inspected.

## Purpose and scope

This is the source of truth for SiteForge’s final-product visual language. It
is an interaction and appearance contract, not a promise that every named
destination is implemented. The development specification remains normative
for product behavior; this contract makes the current visual decisions
testable and keeps later product slices from presenting unavailable features as
working software.

`SF-PRODUCT-UI-001` establishes the shared window, launch, material, spacing,
and state foundation. `SF-PRODUCT-UI-002` adds the truthful product-navigation
foundation. `SF-PRODUCT-UI-003` establishes inspector navigation, truthful
unavailable Content and Interactions destinations, legible bounded Frame
defaults, and normal maximized-window presentation. These milestones do not
implement general Element, Asset, Component, property, interaction, responsive,
CMS, export, or publishing workflows.

## Native window and scene

- SiteForge uses one native, resizable macOS document window. On first launch
  it is maximized to `NSScreen.visibleFrame`; the menu bar and Dock remain
  available and SiteForge never enters a separate full-screen Space.
- Valid user resize and position restoration takes precedence on later launch;
  malformed/off-screen/under-minimum restoration falls back safely.
- Welcome, project creation, opening/loading, recovery, failure/retry, preview
  presentation, and the workspace are states of the same native window.
- AppKit’s frame autosave restores a valid user-resized/repositioned workspace.
  A malformed, off-screen, or under-minimum restoration falls back to the
  usable display frame. The editor content minimum remains 1100 × 700 points.
- Debug/UI-test constrained-display placement is an explicit Debug-only seam.
  Release composition ignores every automation argument and retains normal
  visible-frame/maximized presentation and restoration behavior.

## Application navigation

The native welcome card uses the approved packaged SiteForge AppIcon, not a
generic tool symbol or project-provided artwork. Its first actions clearly
distinguish **Blank Site** and the sole local **Starter Site**, followed by
**Open Project…** and compact local-project, private-by-default, and
recovery-protected assurances. Blank Site remains the default keyboard action;
both creation choices include short readable descriptions and must remain
usable in the card's vertical fallback. These assurances may adapt from one row
to a short vertical group at narrower widths; they must not wrap into clipped
fragments or imply cloud or downloaded-template behavior that is not implemented.

When authorized recency exists, a bounded **Recent Projects** group follows the
primary actions. Rows show only the project display name and “Authorized local
project,” never a path. Open uses the retained macOS authorization; Remove
changes recency without revoking it. Missing authorization leaves the row's
intent recoverable through a visible Locate/Open Project action. The group may
show at most four rows on the launch card so it cannot displace primary actions
below the practical minimum.

The macOS menu bar uses native command groups and exposes the final product
information architecture: **File**, **Edit**, **View**, **Insert**,
**Selection**, **Preview**, **Window**, and **Help**. Current command groups
may contain only the bounded commands implemented by the command registry;
unimplemented commands are not represented as enabled lookalikes.

The workspace toolbar keeps Select, Frame, Text, Image, and Component visible
at the practical-minimum window. Section, Stack, Grid, Button, Link, and Form
use the adjacent native **More Tools** menu and retain equivalent Insert-menu
and keyboard routes. The menu reports the selected additional tool, preserves
native focus and pointer targets, and changes only scene-local tool choice.
The More Tools cell uses the rail tools' glyph size and color and shows the same selected surface while an additional tool is active.
Toolbar grouping never creates project data or bypasses the typed command
registry.

The left-side navigation architecture is Pages, Layers, Elements, Assets, and
Components. Pages and Layers remain functional. Elements is a real accessible
catalogue: Section, Stack, Grid, Frame, Form; Text, Heading, Button, Link, Divider; Header,
Navigation, Footer; and Form-only Input, Email, Text Area, Checkbox, Select,
and Submit actions have stable identities, icons,
shortcuts/capability contracts, and availability state. Section, Stack, Grid,
Frame, Form, and plain Text have previously verified canonical insertion.
Divider and semantic site templates, plus the Form-only Text-backed fields,
are source-implemented through that same registry but visual acceptance is
deferred. Form is a 320×180 semantic container; its submission/destination
behavior remains explicitly unavailable.
Section is a 960×320 structural
container with 48-point default padding; Stack is vertical/start with 24-point
padding and gap; Grid is two equal row-major columns with 24-point padding and
gap. Form field actions are disabled without a selected Form; they do not
become standalone authored nodes. Assets
is a functional local-raster library with a direct Import Images action,
searchable nonwrapping rows, bounded thumbnails, filename, dimensions, format,
byte size, usage count, rename, replacement, usage reveal, safe deletion, and
selected-asset insertion. Image is a real Basic element and Insert command;
its Design controls expose the asset, Fit/Fill/Stretch, bounded Fill focal
point, and explicit alt/decorative semantics without duplicating Layout
geometry. Missing bytes preserve the Image and show an in-bounds editor
placeholder. Components is a functional project-local definition/instance
surface; cloud libraries, marketplaces, slots, and variants remain unavailable.

The inspector (owner decision 2026-12-01 2:11 PM, OD-180; lane C1) has a scope
header (icon, name, kind/owner, breakpoint chip, breadcrumb Website › Page ›
ancestors), Formatting transfer, Inspector Tools, then three panes.
Properties: notices → <Type: Image | Text | Button & Link | Form Field |
Section/Header/Footer | Component> → Position & Size (geometry summary, Sizing,
Geometry X/Y/W/H, Positioning) → Layout (Container layout, inner spacing, Clip
content) → Typography (+ Text Colors) → Fill → Border & Corners → Shadow &
Effects (shadow, Website Effects) → Styles & States → Responsive (visibility,
smooth scaling, container queries, value sources) → Translations.
Interactions: Link → Interactions → Motion → Overlay & Conditions.
Accessibility: Element & Role → Name & Description | Form Accessibility →
Image Text. With nothing selected every pane shows the Page scope header and
breadcrumb → Page, Background, Header & Footer, Page Flow, Search & Sharing,
Page Variables, Page Interactions, Canvas. Collapsed by default: Border &
Corners, Shadow & Effects, Styles & States, Responsive, Translations, Search &
Sharing, Page Variables, Page Interactions, Canvas. Alt text is edited in
Properties › Image; Accessibility shows a read-only mirror. (Before Dec 1 the
order was Design, Layout, Content, Interactions, and Accessibility; the text
below names the old Design tab where the controls now live in Properties.)
Properties › Fill provides bounded ordered solid and linear-gradient fill
editing for applicable structural containers. It exposes native
`NSColorWell`/standard Colors-panel controls, hexadecimal RGBA, object opacity,
layer add/enable/reorder/delete, gradient angle, and per-stop colour,
position/add/remove/reorder controls. Picker and text drafts are editor-only
until a completed transaction; Return or focus loss commits a valid numeric
draft, Escape restores the committed value, and invalid input remains visible
with an accessible explanation. Exact shared multiple-selection stacks expose
shared editable rows, differing stacks show a truthful mixed state without
borrowing the primary object's rows, and incompatible objects remain
unchanged. For plain Text, Design also exposes one non-wrapping native
Typography group: editable family, regular/medium/semibold/bold weight, size,
explicit line height, tracking, leading/center/trailing alignment, provenance,
and Reset. Missing installed fonts preserve the authored family and show a
specific system-fallback status. The committed tile renderer and live inline
editor consume one `CanvasTextLayout` metric snapshot; caret and marked-text
state remain editor-only. Font import, variable axes, rich-text spans, advanced
paragraphs, responsive overrides, and preview/export parity are unavailable
rather than simulated. Layout retains the bounded geometry, structural layout,
transform, guide, and snapping controls. For applicable Frame, Text, Section,
Stack, and Grid selection, Layout exposes native locale-aware X, Y, Width, and
Height fields, including truthful Desktop-base and Tablet/Mobile override
provenance. Section exposes uniform padding; Stack exposes vertical/horizontal
direction, uniform padding and gap, and start/center/end/stretch cross-axis
alignment; Grid exposes uniform padding and gap plus bounded row-major column
count. Draft strings are editor-only; Return and focus loss submit one
identity-gated canonical transaction, while Escape preserves the displayed
committed value. Reset removes responsive geometry/container/visibility
overrides or restores a container's canonical v1 default without writing a
visually equivalent authored value. At Tablet and Mobile, Section padding;
Stack direction, gap, padding, and alignment; and Grid columns, gap, and
padding name their inherited or authored breakpoint source. Applicable
authored objects expose a native Visible at Current Breakpoint control. Hidden
objects do not paint or expose canvas chrome, hit targets, inline editors, or
canvas accessibility objects; Layers keeps their stable identity with an
icon-plus-text `Hidden here` state and a route to show or reset the object.
Hidden children do not occupy a Stack/Grid layout slot, while a hidden
container suppresses its subtree without deleting or rewriting descendants.
Mixed and partially applicable selections identify the exact affected subset.
Applicable Layout selections also expose one compact Fluid Value group for
width, height, font size, line height, padding, and gap where supported. It
shows a property picker, nonwrapping minimum/preferred/maximum fields, the
390/768/1440 reference widths, authored/defaulted/mixed provenance, and a
visible Remove Fluid Value action. Incomplete values remain local drafts;
Escape cancels and removal reveals the untouched fixed value. Fluid controls
must remain readable in the practical-minimum scrollable Inspector and must
not imply support for arbitrary curves or non-monotonic interpolation.
Sizing now has bounded opt-in Fixed/Fill width and Fixed/Fill/Hug height,
base min/max constraints and fixed aspect lock. Width Hug, responsive size-mode
overrides and broad intrinsic combinations remain unavailable. Automatic
geometry is read from the adopted immutable renderer snapshot, marked computed,
and never masquerades as the stored fixed fallback. Confirmed subtree
conversion explicitly removes dimension overrides with one exact inverse;
opening an old document never converts it. Design Essentials reuses the native
label, size and destination controls beside typography/color, without a parallel
mutation path or Inspector-tab choreography. Accessibility exposes
non-wrapping Accessible name and Description fields for applicable general
objects, with native focus, Return/focus-loss commit, Escape cancellation,
Reset, and truthful defaulted/authored/mixed status. The semantic role remains
derived from the existing Design semantic-element control rather than becoming
a second editable value. Image alternative text remains in Image Content. For
a selected Form or Form field Accessibility
expands into a non-wrapping canonical summary of control role, accessible name,
required/help/options/bounds, defaulted/authored/mixed provenance, and the
scene-local category-only validation result. Its Edit in Content action changes
Inspector destination but never mutates content. Content and
Interactions are intentionally
selectable native unavailable surfaces: each states why it cannot operate and
what later canonical milestone is required. They expose no simulated editable
fields, interaction controls, command, history, package, or canonical mutation.
For a Form selection, Content truthfully summarizes its unavailable submission
workflow. A selected Text child of Form exposes non-wrapping local draft fields
for field kind, label, machine name, help, required, and ordered Select
options; Apply is one identity-gated canonical transaction and Cancel leaves
the document unchanged. Mixed fields display Mixed rather than copying the
primary field and require explicit resolution before one shared configuration
can be applied. The Form Accessibility surface states that submission remains
disabled and unconfigured; it does not imply a destination or visitor-data
workflow.

## Surface system

- Quick Open may reveal current-project pages, authorized Layers, image assets,
  and component definitions. Its separate Page/Insert actions are visibly
  named and disabled when their existing command is unavailable. Components
  search and Assets usage filtering remain navigator-local, use readable
  native controls, and never masquerade as authored site content.

- SiteForge's static app identity uses the owner-approved blue-to-purple
  rounded-square SF monogram from `docs/design-assets/siteforge-app-icon-sf-gradient-approved-v2.png`.
  Only its edge-connected exterior white matte is removed for packaging; the
  enclosed white lettering and gradient field are preserved exactly. The
  packaged AppIcon is the single native identity source for Dock/Finder,
  launch/welcome, and the standard About presentation. Icon artwork never
  enters project data, authored rendering, documents, test fixtures, or export.

- Application Appearance Settings uses a compact native Settings window with
  readable radio choices for Follow macOS, Light and Dark. Scope, provenance,
  unsaved preview and recovery status remain visible. Apply persists; Cancel,
  Escape or window close restores committed appearance. Reset removes the
  app-local override. Dynamic native colors/materials remain authoritative;
  this never changes canonical project content or website colors (ADR-0006).
- The native Canvas Settings tab labels its application-only scope and shows
  whether Grid visibility for *new* workspaces is defaulted, drafted, or
  authored. Apply, Cancel/Escape, Reset, and Restore Previous are visible and
  accessible. Already-open workspaces retain independent Grid toolbar/View-menu
  state; the grid remains editor-only and never becomes project content.
- The Settings Reset tab shows the two implemented application defaults with
  readable labels and current values. Its explicit confirmation replaces the
  staged action, Cancel leaves both values intact, and Restore Previous is
  disabled until a reversible group operation exists. Status text names the
  application-only scope and does not imply project or live-scene mutation.
- The native Support tab groups Application & Updates, Recovery, and
  Diagnostics in a compact scrollable Settings surface. Version/build/channel
  and non-installing update provenance are always readable. Generate and Cancel
  are distinct from disabled Copy/Export actions; a completed redacted report
  is reviewable in monospaced text before either sharing action becomes
  available. Failure and cancellation status remains visible, wraps instead of
  clipping, and never exposes a local path or authored project value.

- The title bar and toolbar are unified native macOS chrome.
- Every window-toolbar item is a native toolbar control. Preview is the one
  prominent action, in the system accent, in its own primary-action item; on
  macOS 26 and later the items use the native toolbar glass and only Preview
  opts out of the shared glass. Website Settings and Preview keep their titles.
- Navigator and inspector use native sidebar material blended behind the
  window so their frosted surfaces stay distinct from the canvas. Viewport
  controls and the canvas context bars (component editing, isolation, canvas
  language) use the opaque native window-background gray (owner decision of
  November 21), small controls, a 34-point row, 12/4-point padding and a
  divider under each bar; status uses under-window material; recovery has an
  emphasized material; launch uses a native popover-like material.
- Materials are `NSVisualEffectView` based and pass through hit testing. Canvas
  input, scrolling, resizing, selection, and renderer overlays remain outside
  chrome surfaces.
- With Reduce Transparency, all chrome becomes an intentional opaque native
  fallback. Increased Contrast raises separator strength without changing
  semantics. Light/dark, accent color, and inactive-window appearance rely on
  native dynamic colors and materials.
- Material views are accessibility-hidden decoration and never become extra
  focus stops or pointer targets. The normal app remains windowed within the
  usable display frame, with the macOS menu bar and Dock available.
- Canvas remains visually distinct from surrounding chrome through material
  boundaries, native separators, and its under-page background—not static
  gradients or simulated glass.
- **Coordinate convention:** canonical world, viewport, and device space use
  a top-left origin with X increasing right and Y increasing down. AppKit
  pointer/input conversion, Core Animation content tiles, editor overlays,
  selection handles, guides/snapping, hit testing, inline text editing, and
  preview/export-facing scene snapshots consume that convention directly. The
  tile drawing boundary performs the one required Core Graphics Y-up → canvas
  Y-down conversion before AppKit draws text; individual labels never rotate
  or compensate for a coordinate mismatch.
- **Canvas composition and adoption:** the editor draws, from back to front,
  pasteboard, optional world grid, page/artboard surface and boundary,
  authored raster content, guides, then selection/focus/text-editor overlays.
  The grid and page decoration are editor-only. Each authored tile subtree is
  bound to the immutable viewport snapshot that allocated its tiles; a
  compositor-only reuse is permitted only when that snapshot is unchanged.
  A newer preset, pan, zoom, resize, or Fit generation never transforms an
  older raster into place: it withholds that raster until the matching plan
  adopts, then presents raster, selection/transform chrome, and accessibility
  from the same snapshot. Artboard clipping applies to authored pixels and
  all editor object chrome; a selected off-artboard node retains its canonical
  identity but has no ghost outline or handles on pasteboard space.
- **Selection context chrome:** the selection badge, handles, hover chrome,
  and focus chrome are editor-only and obey the active artboard clip. A badge
  uses its actual native font measurement to fit within that boundary; it is
  repositioned into the visible intersection, then switches to a compact
  readable form only when necessary. Its complete NodeID-derived context is
  still available through the real accessibility label and help. Editor Frame
  and Section content clips apply only to descendant authored content; their
  own border, radius, and selection geometry remain truthful and unobscured.
- **Directional marquee:** a blank-canvas drag draws one bounded editor-only
  accent rectangle above authored content and below committed selection chrome.
  Left-to-right uses a solid containment treatment; right-to-left uses a dashed
  intersection treatment. The marquee follows the world transform, never
  appears in Preview/static output, and disappears on commit or cancellation.
  names choose contrasting foregrounds against their resolved surface; none
  of this chrome is authored or preview/export-facing content.
- **Initial pasteboard policy:** a fresh or newly adopted document centers its
  noncanonical viewport with Fit Document after AppKit reports a usable size.
  The fit leaves a 48-point pasteboard/grid gutter around the active artboard
  so the page boundary is visible at Desktop, Tablet, and Mobile. Resize and
  pane changes preserve that fitted policy until an explicit pan or viewport
  command. Preset changes refit and recenter the active artboard without
  changing authored world coordinates. The empty-state message is centered
  over that viewport with a bounded, non-hit-testable footprint, so blank
  canvas input remains available outside its visible card.
- **Plain-text geometry:** `CanvasTextLayout` is the shared native contract for
  committed tile text and the inline editor. It derives the exact viewport
  object rectangle, scaled font, insets, line fragment, and vertical glyph
  placement once; the editor frame and selection bounds therefore remain the
  same authored viewport rectangle within normal device-pixel rounding.
- A newly inserted blank Frame has a deterministic restrained authored surface:
  a neutral fill, thin separator border, and its canonical `Frame` name. When
  selected, an editor-only accent outline and context chip identify the Frame,
  its dimensions, and parent. The chip, outline, handles, and selection state
  never enter the canonical package, history, preview, or export snapshots.

## Spacing, type, controls, and responsive rules

- Use the existing 8-point family: 4 for compact row gaps, 8–12 for controls
  and pane interiors, 14–16 for grouped content, and 24–48 for launch-level
  grouping. Avoid one-off spacing that changes hierarchy.
- Body labels use native text styles; titles use native semantic styles; values
  that convey geometry, percentages, paths, or revisions use monospaced digits
  where scanning benefits from it.
- Keep native controls at platform-standard sizes. Icons require text labels,
  help, or accessibility labels whenever their action is not self-evident.
- Navigator: 250–360 pt; inspector: 280–420 pt, with normal-width minima
  324/356 pt for five directly visible destinations; canvas keeps a 500 pt minimum.
  The 1100 × 700 editor minimum prevents clipping/overlap in normal use.
- The viewport header remains visible above the canvas. It contains a labeled
  authored-breakpoint preset (Desktop 1440, Tablet 768, or Mobile 390), a
  visible Compare action, zoom out/current percentage/zoom in, Actual Size,
  Fit to Canvas, and Fit to Document. Compare opens a native scrollable review
  of the same resolved geometry, layout, and visibility cascade; its cards use
  nonwrapping facts with a vertical compact fallback and never become project
  data. At
  explicitly constrained Debug/UI-test geometry these remain real named native
  controls; an overflow affordance, when required by a later narrower layout,
  must stay visible rather than hiding functional controls behind automation.
- Desktop is the base geometry source. Tablet and Mobile Layout fields resolve
  inherited Desktop values until the user authors a breakpoint-specific X, Y,
  Width, or Height override. Each field names its source, and the visible Reset
  Override action removes the canonical override rather than writing a copied
  literal. Switching presets changes only the scene-local authoring context and
  immutable resolved geometry; it never serializes the selected preset, moves
  another breakpoint, or fabricates responsive reflow.
- The same Desktop-base cascade resolves responsive container layout and
  visibility. Tablet/Mobile Reset removes only the active-breakpoint override.
  A hidden canvas object remains discoverable through an explicit Layers state
  but produces no authored pixels, ghost selection chrome, hit target, inline
  editor, or canvas accessibility object at that breakpoint.
- A canonical fluid value, when present, resolves a monotonic linear
  minimum/preferred/maximum clamp at Mobile 390, Tablet 768, and Desktop 1440.
  Explicit Tablet/Mobile literals retain precedence. Breakpoint comparison,
  canvas, typography, container layout, Preview planning, and closed static
  output must show the same resolved value; the scene preset itself remains
  noncanonical.
- At explicitly constrained Debug/UI-test geometry, tests may expose safe
  screen edges while retaining the production metrics as the Release contract.

## States and accessibility

All states have a visible, accessible counterpart:

| State | Contract |
| --- | --- |
| Launch / loading | Real operation status and determinate/indeterminate progress; cancellation only where safe. |
| Recovery / failure | Specific Restore, Discard, Inspect, Retry, or Choose Another Project action; no private path/content disclosure. |
| Empty | Native `ContentUnavailableView`-style explanation and next valid action. |
| Selected / focused | Accent selection plus an actual keyboard focus ring/first responder; focus order remains scene-local. |
| Disabled | Native disabled control plus a specific accessibility reason; never a fake enabled capability. |
| Error | Readable contrast, a recovery action, and redacted diagnostic context. |
| Reduced transparency / increased contrast | Opaque fallback and stronger boundaries without a semantic or input change. |

Stable accessibility identifiers are part of the automated contract. Accessible
labels describe the current operation or value; announcements report material
state changes without authored content, credentials, complete local paths, or
other private data.

## Implemented versus future capability

Current verified or source-implemented product surfaces include the native
scene/window lifecycle; Pages/Layers/Elements/Assets/Components navigation;
structural, text, image, semantic, interaction and bounded Form authoring; the
canvas/renderer/overlay system; selection, insertion, transforms and guides;
local assets and components; Design, Layout, Content, Interactions and
Accessibility Inspector workflows; responsive geometry/layout/visibility;
typography; local Preview navigation; application Settings and Support; native
materials; and the central command/history/persistence boundaries. The exact
verification state and exclusions of each slice are authoritative in
`docs/IMPLEMENTATION_STATUS.md`; source-implemented work is not promoted to
accepted merely because its visual contract is recorded here.

Explicitly future beyond the bounded current slices: cloud or remote asset and
component libraries, rich-text spans and advanced typography, arbitrary
responsive styling/content/assets, advanced CSS grid/flex behaviors, image
editing/renditions, broad CMS/runtime data, general interaction graphs,
complete preview/export parity, publishing, third-party plugin execution, and
release acceptance. Naming a destination in this contract does not make it
implemented or enabled.

## Verification evidence

`SF-PRODUCT-UI-001` is covered by window restoration/minimum/composition unit
tests, launch/workspace accessibility UI tests, and the retained visual review
manifest at `docs/evidence/product-ui-001/README.md`. Existing requirements
`SF-0201-002`, `SF-0201-003`, `SF-0201-006`, `SF-0201-008`, `SF-1505-006`,
`SF-1505-007`, `SF-1505-008`, and `SF-1605-002`, `SF-1605-006`,
`SF-1605-007`, `SF-1605-008` remain bounded/partial where the specification
requires later authoring or release-scale acceptance.

`SF-PRODUCT-UI-002` adds catalogue identity/availability/nonmutation unit
coverage and an actual-app Elements/Assets/Components navigation journey. The
same requirement IDs remain bounded/partial; this is a truthful navigation
foundation, not an asset, component, or full element-authoring implementation.

`SF-PRODUCT-UI-003` adds inspector identity/availability/nonmutation unit
coverage, complete forward/reverse inspector focus traversal, a visible selected
Frame journey with undo/redo, normal maximized visible-frame restoration policy
coverage, and an actual-app Content/Interactions unavailable-state journey.
Reproducible visual review paths, including each inspector tab, empty, single,
multiple, and locked selection variants, are recorded in
`docs/evidence/product-ui-003/README.md`.

`SF-PRODUCT-UI-006` adds source coverage for the approved launch identity and
the bounded persistent/overflow authoring-tool hierarchy. Its focused test
source is unrun, so it is not visual or accessibility acceptance evidence.

## Authored-object clipboard (SF-AUTHORING-107 source contract)

Cut, Copy, Paste, Paste in Place, and Duplicate use the standard macOS Edit
menu names and shortcuts. When a native text field/editor owns first responder,
those commands retain ordinary NSText behavior; otherwise they address the
active SiteForge object selection. Layers and canvas contextual menus expose
the same central routes. A material result appears as one concise status-bar
announcement without showing clipboard content, paths, or opaque identifiers.
Paste must never create preview chrome, ghost rectangles, or a second selection
model: newly inserted roots adopt through the normal renderer/selection scene.
Unavailable, malformed, oversized, stale, or unsupported dependency states
remain document-neutral and state one bounded repair action. This source
contract is not visual acceptance until its focused actual-app test runs.

## Canvas isolation, Focus, and Presentation (SF-AUTHORING-108 source contract)

Isolation retains normal artboard/pasteboard geometry but projects only the
chosen canonical subtree. A compact native breadcrumb names the isolated
ancestry and keeps Exit visible; unrelated Layers, pixels, hit targets,
selection chrome, and accessibility objects do not leak into the scene. Focus
mode removes navigator, Inspector, and status chrome without entering a native
full-screen Space or removing its menu exit. Presentation uses immutable local
Preview, so grid, selection, guides, badges, panes, and editing controls never
enter authored pixels. Returning restores valid viewport, selection, and pane
context without moving authored geometry. This source contract awaits focused
visual and accessibility execution.

## Cross-project component transfer (SF-AUTHORING-111 source contract)

A cross-project paste that carries component definitions presents one compact
native review sheet before mutation. The sheet names each definition and uses
text plus symbol to distinguish Import, Reuse, and Rename; its summary remains
readable at the practical minimum without exposing opaque identifiers or
dependency payloads. Cancel is the leading neutral action and Import and Paste
is the explicit default action. The sheet does not move canvas content, create
selection chrome, or imply remote-library support. This source contract awaits
focused actual-app visual and accessibility execution.

## Component organization and dependency inspection (SF-AUTHORING-112 source contract)

The Components pane keeps search, organization, and maintenance visually
secondary to the definition list. Filter and sort are native compact controls;
they stay scene-local and never imply project folders or tags. Each definition
keeps its full accessible name, stable linked-use count, and two bounded rows
of actions at practical minimum width rather than wrapping or clipping labels.
Component Details is a native scrolling sheet with explicit Where Used,
Dependencies, Compatibility, transfer readiness, and safe maintenance states.
Hidden usages open Layers without canvas ghosts. Issues and disabled removal
use text plus symbols, never color alone. Static-output readiness links
conceptually to Build Diagnostics, and unavailable compatible replacement is
stated rather than shown as a nonfunctional control. This source contract
awaits focused actual-app visual and accessibility execution.

## Build Diagnostics (SF-AUTHORING-110 source contract)

Build Diagnostics is a compact native sheet, not a deployment dashboard. Its
profile, preflight, progress, findings, repair actions, redacted summary, and
explicit destination action remain readable without covering or altering the
canvas. Severity is conveyed by text and symbol rather than color alone.
Cancel remains visible while work is active; write is unavailable until a
current revision has a nonblocking plan. Findings may reveal a safe affected
object but never display authored content, resource bytes, original paths, or
credentials. This source contract awaits focused visual and accessibility
execution.

## Testing workflow

- During bounded implementation, use focused tests or `./sf test changed`.
  Documentation-only changes use repository/traceability checks; uncertain
  change mapping uses `./sf test half`.
- Use focused real-app UI journeys for the changed surface while iterating.
  `./sf verify` is the local completion gate, required before a milestone is
  committed or pushed and after cross-cutting persistence/history/schema,
  shared-shell/focus, security, or CI-tooling changes.
- GitHub Actions remains the authoritative post-push full gate. No READY item
  is marked complete from focused or changed-only testing.
## Local Preview navigation (SF-AUTHORING-103 source contract)

Local Preview is visually and behaviorally separate from the editor. Its
compact header keeps the current page, Back, Forward, Refresh, and Done visible
without overlaying authored content. The page surface uses the same resolved
artboard bounds as canvas preparation; it must not infer a false artboard from
the union of authored objects. Internal Link activation changes only the
Preview page/history. Editor grid, selection, guides, badges, focus chrome, and
pasteboard never enter Preview pixels. Missing links remain visibly inert and
announce repair guidance. External targets are not executed by this bounded
local runtime.

Focused012–016 correction: native Preview fits the page's resolved width (at
most1:1) and scrolls its document height. It must not fit an entire tall page
into a thumbnail that shrinks its real navigation menu below an operable size.
This presentation does not change breakpoint width, authored geometry or output
CSS. The viewport header reserves the shared28-point compact-control minimum
for each adaptive group; moving focus to the Inspector must not change canvas
height merely because native control intrinsic measurement settles. Larger
content may still increase the row height. Focused runtime review is in progress,
not a claim of completed module acceptance.

## Practical component reuse — source contract, native review pending

SF-LOCAL-BUILDER-002 reuses the existing Components pane and organized property
controls. Named creation is a native cancellable sheet, not a second document
editor. The empty state explains eligibility and offers ordinary Frame insertion.
Definition mode must remain explicit; Return to Instance/Page names the actual
destination and restores a valid origin without selecting a substitute object.
Design and Content use the same grouped properties and recovery controls.
Inherited/authored/conflicting values remain readable without color alone.
Text field identity survives renderer adoption; Escape and explicit Reset must
not accidentally commit an unfinished draft on focus loss. Retained-conflict
Reset All requires confirmation. Labels, fields and native focus must remain
legible at supported window widths; the existing pane scrolling contract applies.

These are acceptance targets for the changed controls, not newly inspected
screenshots. Focused source tests and UI compilation pass; live/native/Safari
review and final changed-tree gate remain pending. Do not infer visual acceptance
from the historical pre-package 815-test result or refresh the installed app
while current owner work is unknown.

## Practical responsive sizing — source contract, native review pending

SF-LOCAL-BUILDER-003 keeps the existing Layout destination. Size modes, numeric
dimensions and container controls use adjacent existing cards and stable fields;
bounds/aspect have a native disclosure. No new tab or primary-only mixed value.
Label the stored choice Base width/height mode and show the effective winner
separately. A numeric breakpoint/fluid winner must not masquerade as active Fill.
Exact dimension reset names its scope, preserves sibling properties and reveals
inheritance; conversion confirmation discloses counts/skips and removal scope.
Drafts remain scene-local: unrelated adoption preserves typing; changed context
retains a clear conflict requiring Escape, never writing to the new target.

All five Inspector destinations, native focus, readable labels, compact scrolling,
artboard/grid hierarchy and normal maximized-window policy remain required.
These changed controls compile but have no new retained native screenshots or
visual/Safari acceptance. Do not use headless/CSS assertions as that acceptance.

## Practical image reuse and typography — native review pending

SF-LOCAL-BUILDER-004 uses existing Inspector cards. Image, image-fill and organized
component media expose scoped Choose from Assets/Import Image beside their current
value. The chooser offers native search, thumbnails and a truthful empty state.
Shared-asset actions are explicitly global, confirm reference scope and never
masquerade as selected-use replacement. Definition propagation and instance-only
override scope must remain readable. Counts describe canonical references.

Typography keeps explicit family entry and adds searchable installed families,
available supported upright weights, truthful Mixed/fallback and base/fluid
scope. Retained drafts must not jump to a different selection or breakpoint.
All controls require readable labels, native focus/keyboard/AX and compact
scrolling without replacing the shared canvas/editor font metrics.

22 source tests pass and targets compile, but no new native captures were taken.
Normal maximized/compact layout, control/panel operation, reference confirmation,
text alignment and actual Safari acceptance remain required under OD-025.
Do not substitute compiled identifiers or headless output for visual inspection.

## Connected edit/action boundaries — source behavior, native review pending

SF-LOCAL-BUILDER-005 requires a normal focused edit to finish through its existing
validator before Save/Preview/Close or a context change consumes canonical state.
Incomplete or conflicting input pauses the action with specific visible/accessible
guidance; Escape cancels the relevant draft. Preview never claims to contain draft
strings. Text-field Undo/Redo uses native text history, not document history.
Equivalent numeric input, untouched traversal and repeated adoption are neutral.

Modal editors end their explicit native focus before successful/cancelled
dismissal; detached sheet fields must not leave the document toolbar/menu in
text-editing mode. Document-history checks first focus a real nonediting control.
Layers native context menus observe current selection/lifecycle availability in
their own host and use the central move/nesting registry at commit. A prior row
capture must not leave valid Nest In/Move Before actions disabled.

Panel, build, browser-open and export feedback names the actual current operation;
late completion cannot overwrite a newer/stopped context. No new Inspector tab,
Settings destination, local preference scope or release selector is introduced.
Shared cards, artboard/grid hierarchy, upright shared text metrics and all five
destinations remain required at normal maximized/compact sizes. New paused/busy
states compile but have NOT been visually inspected. The single current native/
visual/Safari/installed inventory is in `evidence/SF-LOCAL-BUILDER-005-INTEGRATION.md`.

## Page Background discoverability — affected visual acceptance

SF-0508-002/003/005/006, SF-0701-003/006: Pages and empty Design provide a direct
Page Background entry to the existing canonical structural Root's shared fill,
gradient and token controls. Use the established Inspector card/scroll layout;
avoid object-only geometry/provenance clutter in the background context. Show
Transparent / None explicitly and keep a full effective value accessible.
Layers distinguish “Page structure” from actual hidden-at-breakpoint state;
structural ownership must not create a canvas selection rectangle or object.
No automatic theme/recoloring, output patch or canonical geometry change.

The shared immutable paint snapshot carries the structural page surface at the
actual artboard bounds, behind authored objects and outside selection, hit-test
and accessibility object collections. Normalized authored channels and native
gradient interpolation use explicit sRGB, matching canonical/CSS intent. None
removes authored paint; the editor still displays its white unpainted page.
Root appearance changes invalidate tiles and Preview paint digests without
fabricating object geometry or affecting canonical coordinates.

Current normal-window authored-solid and None/Redo originals were inspected;
four exact renderer checks plus the real-app Page Background journey pass5/5.
See the source-batch integration receipt for retained filenames. Final full
verification passes785 non-UI/151 UI,0 failures,3 intentional owner-session
skips; no new Page Background minimum-width screenshot is claimed.
Image Fit Mode uses a separate single-line label above its full-width native
segmented picker so the mixed fourth choice cannot squeeze or wrap the label.
This addition preserves the established canvas/artboard contract.

### Formatting reuse — SF-LOCAL-BUILDER-009 source extension, acceptance deferred

Bounded SF-0702/0703/0308: use the native Edit menu and one compact existing
Inspector Reuse Formatting menu for Copy/Paste Text Style and Appearance. Keep
labels single-line and provide full accessible names/help. No added tool window,
large card or normal Command-C/V interception. Show common/mixed-source reasons,
base Default-state scope, applicable/skipped guidance and bounded preparation/
cancel/result state. Never borrow primary values for a mixed bundle. Success
follows matching renderer adoption; no overlay or authored geometry change.

Normal/compact and increased-text visual inspection is UNRUN under the current
owner hold. The source UI journey requests named screenshots but supplies no
visual pass evidence. Existing grid/artboard/text/window requirements remain.

### Independent Header/Footer reuse — SF-LOCAL-BUILDER-010, source only

Bounded SF-0303/0304/0308/0806: expose Copy Header/Footer to Pages in the native
Page/Pages context and existing dedicated role settings. Use one compact native
sheet, not a second management pane. Show source, available roles, unchecked
target choices, existing-role status and explicit copied/skipped counts. State
that copies are ordinary independent editable content; existing shared dependency
links retain their usual meaning. Existing chrome is kept, never silently merged
or replaced. Keep missing/protected states readable without color-only signals.

Source preparation has bounded progress and Cancel/Escape; after a commit show
adoption progress rather than claiming cancellation would undo it. Success waits
for the matching renderer revision and offers ordinary target-page navigation.
Existing connected Header/body/Footer geometry, canvas hierarchy, native window
presentation and normal Inspector controls remain authoritative.

Normal and practical-minimum screenshot checkpoints are UNRUN source only. No
original-resolution, increased-text, keyboard or VoiceOver acceptance is claimed.
Future native/Safari visual review and mandatory verification remain deferred.

### Connected fluid output — SF-LOCAL-BUILDER-011, source only

Use existing Build findings and Preview Website/Export actions; no new audit or
code pane. Supported responsive intent must survive into real browser-evaluated
CSS, while remaining unsupported property/containing combinations name the
affected node and ordinary repair. Do not substitute native Preview or sampled
preset pixels for browser proof. Semantic Header/body/Footer order, padding once,
responsive Stack/Grid flow, authored bounds, original resources and accessibility
content remain authoritative. Neutral compiler layout wrappers are not editor
objects and never enter packages/history/accessibility virtualization.

Native editor geometry, text, grid/artboard hierarchy and window policy are
unchanged. New native/Safari checkpoint attachments are UNRUN. Future acceptance
must measure actual CSS viewport/zoom and inspect original screenshots at anchor,
fractional and intermediate widths; CSS strings or view-frame points alone are
not a visual pass. Mandatory verification and visual review remain deferred.
