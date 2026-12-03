# Lane PB-PBC — Phase B core models: header floor and spacing, insert defaults, number grammar, footer (2026-12-01)

Agent PBC, owner tag `lane-PBC`, wave B1. Windows PC SEA124-DUJL56QN. There is no Swift toolchain here, so nothing was compiled or run.
Every changed region was re-read against the real declarations named below. Writes went only through forge_io `edit()`,
and `check()` returned `[]` after every edit. `foreign_changes(30)` returned `[]` before the first write and again later;
`icloud_duplicates()` returned `[]`.

Files owned (FILE_OWNERS B1): `SiteForge/DocumentModel.swift`, `SiteForge/InsertionModel.swift`, `SiteForge/TransformModel.swift`,
`SiteForge/FooterContent.swift`, `Tests/SiteForgeTests/InsertionModelTests.swift`, `Tests/SiteForgeTests/TransformModelTests.swift`.

Inputs: PHASE_B_BRIEF, QUICK_BRIEF, OWNER_DECISIONS_LANE_Q (through 12:52), manifest `scope_PBC.json`, and Phase A `U3`, `U5`, `U6` and `R4`
(reports and edits JSON). Contracts are in `tmp/phaseB/contracts.md` (PBC entries at about 13:20 and 14:05; PBM entry at about 13:30).

## Per source item

### U3 — Header/Footer height floor (DocumentModel + TransformModel parts) — ADAPTED
- **Re-verified.** `CanonicalPageFlow.validate(_:)` enforced `height >= 2 * padding(node, bp, pageWidth(bp, nil)) + 24` at every breakpoint
  for a Header/Footer with navigation links. The registry accepted any value ≥ 1, so the kernel then failed it with a generic
  "invalid canonical semantic HTML element state". Confirmed against current code.
- **DocumentModel.swift, `enum CanonicalPageFlow`.** These are new statics. Validation still accepts exactly the same documents:
  - `static let navigationRowMinimumHeight = 24.0`
  - `static func minimumNavigationOwnerHeight(_:breakpoint:) -> Double`
  - `static func navigationOwnerHeightShortfall(_:in:) -> (breakpoint:, height:, minimum:)?` (new compared with U3's proposal). `validate`
    now throws `invalidSemanticElementState` iff this is non-nil, so the rule is written once. `!(height >= minimum)` keeps the original
    guard semantics.
  - `static func minimumHeight(for:in:editing:) -> Double?` (as U3 proposed): the max floor over the edited breakpoint and, for Desktop, every
    breakpoint without its own height override.
  - `static func minimumHeightExplanation(_:minimum:) -> String`
  - `static func innerSpacingExplanation(_:shortfall:) -> String` (new; owner 12:52, "raising inner spacing gets the same preflight message")
- **TransformModel.swift, `PageStructureCommandRegistry.prepare`.**
  - `.height`: when the value is below `minimumHeight`, it throws
    `DesignInspectorError.unavailable(minimumHeightExplanation(owner, minimum:) + " Nothing changed.")`. This is U3's pair verbatim.
  - `.padding` (new): it simulates the node with the new spacing property and calls `navigationOwnerHeightShortfall`. If any breakpoint falls
    below its floor, it throws `DesignInspectorError.unavailable(innerSpacingExplanation(spaced, shortfall:) + " Nothing changed.")`.
  - The set of accepted values is unchanged (the kernel already refused these values); only the message is new.
  - `DesignInspectorError.unavailable` is already thrown by this registry (Footer columns). `WorkspaceShellState.commitPageStructure` catches
    the error and announces `error.localizedDescription`.
- U3's WorkspaceShellModel part (clamped drag, announcement, bottom handle tested directly, marker de-duplication) is PBM's. It is in the
  tree and reads `CanonicalPageFlow.minimumHeight(for:in:editing:)` and `minimumHeightExplanation(_:minimum:)` exactly as published.

### Owner decision 12:52 — NEW Header/Footer inserts use 24-pt inner spacing (floor 72) — APPLIED
- InsertionModel.swift: `AuthoringElementTemplate.pageChromeInnerSpacing = 24.0`.
- In `InsertionCommandRegistry.prepare`, the `.header`/`.footer` template branch rewrites the `layout.padding` value made by `makeNode`
  (48, `.defaulted`, same derived PropertyID) to 24.
- The only caller is the Insert Header/Footer menu path (WorkspaceShellView `performDefaultInsertion(.section, …, template: .header/.footer)`).
- Unchanged:
  - Starter/bundled templates, page-chrome copy and Section→Header conversion.
  - Stored documents (no migration).
  - Schema 27 / WebsiteMetadata 3.
- The template height stays 120 (Header) / 200 (Footer). New Headers can now shrink to 72.

### U5 — NEW Header/Footer fill #E2E7EF (InsertionModel part) — APPLIED (U5 pair verbatim plus spacing)
- `AuthoringElementTemplate.pageChromeFill = CanonicalSolidColor(226/255, 231/255, 239/255, 1)`.
- The Header/Footer template branch removes legacy `style.fill` and writes one deterministic v1 solid layer, `.defaulted`:
  - `CanonicalFillLayerCodec.propertyValues(for:)`, sorted by key
  - `FillLayerID(derivedUUID(node, "page-chrome.fill"))`
- Re-checked:
  - `CanonicalFillLayer.solid(id:color:isEnabled:)` and `FillLayerID = StableIdentifier` (unlabeled UUID init, as in `legacySolidLayer`).
  - Fill-layer decoding has no origin restriction (page-chrome stacks already store `.defaulted` v1 keys).
  - The canvas still paints Sections as `.sectionSurface` and takes fills from `LocalColorTokenResolver.resolvedLayers`, which export also
    uses, so export writes the same color.
- Navigation template, plain Sections and existing `surface` nodes are unchanged.
- **Contrast.**
  - Black text on #E2E7EF is about 16.9:1. Managed navigation links use `color:inherit` (InsertionModel CSS ~L2560), so they are black too.
  - WCAG AA needs 4.5:1. A test computes the ratio.
  - The band against the paper is about 1.2:1 (decorative, not text).

### R4-F1 — `StyleFieldNumberGrammar` reads "1.000" as 1 in "."-grouping locales — ADAPTED (code fix; R4 proposed an OD only)
- **Re-verified.** `parse` always accepts "." as a decimal point, so de_DE "1.000" committed 1 (SF-0702-004).
- **Fix (TransformModel.swift, `enum StyleFieldNumberGrammar`):**
  - NEW `static func isAmbiguousGrouping(_:locale:) -> Bool`. It is true only when all of these hold:
    - the locale's grouping separator is "." and its decimal separator is not "."
    - the text is [sign] 1–3 ASCII digits (not starting with 0) "." exactly 3 ASCII digits
    - there is no exponent
  - `parse` returns nil for such text. Nothing commits, and the field's existing invalid-value path applies.
  - `string(_:locale: = .current)`: when the POSIX "%.15g" text would be ambiguous in that locale, it appends one "0" ("1.125" → "1.1250").
    The value stays exact, so every displayed value still round-trips.
  - en_US, fr_FR and other locales are unchanged.
- Callers compile unchanged (default argument): `DesignStyleNumberText.string`, `ShadowInspectorDraftParser.text`. The existing test
  `testStyleFieldNumberGrammarSharesOneStrictKeyboardGrammarAcrossStyleFields` still holds, because none of its values has 1–3 integer
  digits plus exactly 3 decimals.
- Not done here (View, PBV): a field-specific message for this case. The fields show their existing "invalid value" message.
  Box-style fields (border width, radius, padding) commit without a no-op check. A displayed "1.1250" parses, so this does not regress.

### R4-F4 — FooterContent section-target existence and blank link labels — APPLIED (R4 pairs verbatim)
- `FooterGroupContent.problem(in:)`:
  - Link labels must pass `line(label)` (non-blank, one line, ≤ 4,096 bytes).
  - Page and section targets require `!target.isMissing(in: document)`. `CanonicalLinkTarget.isMissing` checks that the page holds a `.section`
    node with that ID.
  - New messages: "Enter a link label on one line, up to 4,096 bytes." and "Choose an existing page or section for this Footer link."

### R4-F5 — keep the encoder's specific QR message — APPLIED (manifest)
- `problem(in:)` QR message, and the same check in `FooterContentCommandRegistry.prepareGroup`: "Enter a complete HTTP or HTTPS URL of at
  most 1,024 UTF-8 bytes without credentials." This is `QRCodeResourceWorker.Failure.invalidPayload`'s text, repeated as a literal so that
  no actor-nested type is touched.
- In `prepareGroup`, the "URL invalid" and "no prepared QR resource" cases are now separate guards. The second says "The QR code image was
  not prepared. The Footer is unchanged." Before, a valid URL with a missing resource was told the URL was invalid.
- `InsertionModelTests` line ~3149 was updated in the same change.

### U6 — laid-out children: width/height handles only (TransformOverlayPlanner) + U6's TransformModelTests test — ADAPTED (PBM's version applied)
- PBM's contract (about 13:30): no TransformOverlayPlanner edit is queued to PBC. The handle filter and the move refusal are in
  `WorkspaceShellState` (`transformOverlays`, `beginPointerTransform`, `containerLaidOutMoveExplanation`, `layoutHonoredHandle`). PBM asked PBC
  **not** to apply U6_edits.json's TransformModelTests test verbatim: its pointer move of a laid-out Text and its top-left handle assertion
  contradict the 12:52 decision. PBM will queue an adapted version.
- PBC changed nothing in TransformOverlayPlanner. PBM's adapted test (queued 13:26) was applied at the end of the wave and marked applied.
  Before applying, it was checked against PBM's tree code: `containerLaidOutMoveExplanation`, `lastTransformAnnouncement`, the settable
  `viewportPreset`, `setSnappingSuppressed`, `performTransform` and `zoom(to:around:)`.

## Tests (exact selectors; all UNRUN, Mac only)
New:
- `SiteForgeTests/InsertionModelTests/testHeaderFooterHeightFloorIsNamedAndFooterShrinksWithExactHistory`. U3, adapted, plus the inner-spacing
  preflight with the exact message and shortfall `(.desktop, 120, 144)`.
- `SiteForgeTests/InsertionModelTests/testConnectedHeightDragStopsAtHeaderFooterFloorAndExplainsIt`. U3, relies on PBM's clamp; the
  expectations match PBM's tree code.
- `SiteForgeTests/InsertionModelTests/testNewHeaderInsertShrinksToItsSeventyTwoPointFloorByDragAndInspector`. New default:
  - padding 24, floor 72 at all breakpoints
  - drag 120→90 with exact undo/redo
  - drag clamps at 72 and announces
  - Inspector 71 is refused with " Nothing changed."
- `SiteForgeTests/InsertionModelTests/testShortConnectedSectionBottomHandleResizesInsteadOfReordering`. U3, relies on PBM's direct bottom-handle test.
- `SiteForgeTests/InsertionModelTests/testHeaderAndFooterTemplatesInsertVisibleNeutralBandWithoutChangingLegacySurfaces`. U5 plus spacing 24, floor 72
  and the WCAG contrast check.
- `SiteForgeTests/TransformModelTests/testStyleFieldNumberGrammarRefusesAmbiguousGroupingAndDisplaysUnambiguousText`. R4-F1, covering de_DE, fr_FR and en_US.

Changed:
- `SiteForgeTests/InsertionModelTests/testFooterTypedGroupContentRejectsInvalidContentAndCancellationWithoutMutation`: two more invalid cases (R4-F4).
- `SiteForgeTests/InsertionModelTests/testFooterGroupDraftBuildsPresetCustomAndOptionalQRContentForOneUndoableOperation`: QR message text (R4-F5).
- Fixture `connectedPageSession(includeAbout:chromeSpacing: Double? = 48)` and the new private `connectedChromeSpacing(_:nodeID:padding:)`.
  - By default the fixture rewrites the inserted Header/Footer `layout.padding` to 48, inside the same insertion command (no extra history).
    It then models a document saved before the new default, so all ~66 existing connected-page tests (and `chromeReuseFixture` /
    `outputRepairFixture`) keep their geometry.
  - `chromeSpacing: nil` gives the new default.
  - No assertion was weakened.
- Test names are unique: InsertionModelTests has 138 and TransformModelTests 159, with no duplicates (counted before the PBM edits;
  their 4 names did not occur before).

Applied from PBM's queue (verbatim):
- `SiteForgeTests/InsertionModelTests/testSelectedBodySectionPressOutsideItsFrameLeavesSelectionToTheClick` (U4)
- `SiteForgeTests/InsertionModelTests/testDrilledInHeaderRowClickOnEnclosingEmptyAreaSelectsEnclosingObject` (U4, owner 11:58)
- `SiteForgeTests/TransformModelTests/testPointerTransformPreviewStartsFromDrawnFrameInsideSectionAtZoom` (U6 adapted to 12:52)
- `SiteForgeTests/TransformModelTests/testTabletPointerMoveWritesTabletOverrideKeysAsOneUndoableTransaction` (U6 Tablet scope)
- The U4 tests use the default `connectedPageSession()` (spacing 48). Their Header empty-area point is `minY + 2`, which is inside the inner
  spacing at either spacing.

## Mac verification (exact)
1. Build with Swift 6 strict concurrency on Xcode 26.6.
2. Run the 6 new and 2 changed selectors above.
3. Regression:
   - `SiteForgeTests/InsertionModelTests` (whole class: connected chrome, menu allocation and Footer tests use the 48-spacing fixture).
   - `SiteForgeTests/InsertionModelTests/testDividerAndSiteSectionTemplatesUseCanonicalInsertionAndSemanticRoles`
   - `SiteForgeTests/InsertionModelTests/testDarkNavigationSharesAuthoredForegroundAndOpaqueSurfaceWithoutMutation` (inserts a Header
     directly; it strips `style.fill*`, which includes the new v1 keys).
   - `SiteForgeTests/InsertionModelTests/testConnectedHeightGestureAndDraftKeepResponsiveScopeAndExactHistory`
   - `SiteForgeTests/TransformModelTests/testStyleFieldNumberGrammarSharesOneStrictKeyboardGrammarAcrossStyleFields`
   - `SiteForgeTests/TransformModelTests/testShadowInspectorDraftTextRoundTripsFractionalComponentsWithoutDrift`
   - `SiteForgeTests/LaunchExperienceTests/testAuroraFlowShowcaseRecipeBuildsCompilesSavesAndLoadsEditableTemplate`. The recipe inserts its
     Header/Footer through the template, so they now get padding 24 and a v1 layer that `replaceFill` replaces through the namespace. Check its
     width/visibility assertions.
   - UI: `SiteForgeUITests/SiteForgeLaunchTests/testDividerHeaderNavigationFooterInsertThroughNativeMenuJourney`,
     `.../testConnectedHeaderFooterNavigationMenuHeightUndoAndReopenJourney` and `.../testAutomaticNarrowChromeNativeAndMeasuredSafariMenuJourney`.
     A new Header has 48 pt more inner width, so a measured menu or allocation can differ. The UI test file is frozen this wave; report to B2.
4. Visual, in Light, Dark and Increase Contrast, at 1× and 2×:
   - Insert Header and Footer: a gray-blue band (#E2E7EF) on white paper, the title/links black and legible, 24-pt inner spacing.
   - Open an older project: Headers and Footers look exactly as before.
   - Export: a new Header has `background-color: rgba(226, 231, 239, 1)`. Re-export an old project: byte-identical.
5. Behavior:
   - Drag a new Header's handle up: it shrinks to 72 and stops, and the floor message appears in the Inspector status and VoiceOver.
   - Type Height 60: the message ends with "Nothing changed."
   - On an old Header (spacing 48), raise Inner spacing above 48: refused with the inner-spacing message.
   - In a de_DE Mac locale, type "1.000" in a corner-radius field: refused, the radius is unchanged. A field showing 1.125 reads "1.1250".
6. Lag measurements (owner 11:59; PBC adds no per-tick work): Time Profiler on (a) pan/zoom on a page with images and (b) a Header/Footer
   handle drag, before and after Phase B. The floor is computed once at begin (PBM); the registry preflights run once on commit.

## Pending edits
- Queued by PBC: none. Everything needed was in my own files.
- Applied for my files: none were queued at the start. At the end, two edits from lane-PBM (13:26) were pending. Each was re-verified
  against the current file (its anchor matched exactly once) and against PBM's WorkspaceShellModel APIs, applied with `edit(owner="lane-PBC")`,
  and marked "applied" with `mark_pending`; `check()` returned `[]`:
  - `Tests/SiteForgeTests/InsertionModelTests.swift` <- lane-PBM: U4 selection tests (2)
  - `Tests/SiteForgeTests/TransformModelTests.swift` <- lane-PBM: U6 handle/breakpoint tests adapted to the 12:52 decision (2)

## Remaining work
- R4-F1, optional (PBV/Codex): a field-specific message ("In this region '.' groups thousands; type 1000 or 1,125") instead of the generic
  invalid-value text. A View change.
- UI journeys that measure a new Header's inner width (frozen file, B2) may need re-baselining if the Mac run shows a difference.

## Doc updates for lane QD (exact lines)
- IMPLEMENTATION_STATUS:
  - "Header/Footer height floor (U3): named once in `CanonicalPageFlow` (`minimumNavigationOwnerHeight`, `navigationOwnerHeightShortfall`,
    `minimumHeight(for:in:editing:)`); Height and Inner spacing edits below or past it are refused with a specific message ending
    'Nothing changed.' Built (lanes PBC/PBM), unverified until Codex runs the selectors."
  - "New Header/Footer inserts (owner 2026-12-01 11:58/12:52): fill #E2E7EF as one v1 solid layer, 24-pt inner spacing (floor 72); stored
    documents unchanged. Built (lane PBC), unverified."
  - "Style number grammar (R4-F1, SF-0702-004): in '.'-grouping locales '1.000'-style text is refused and displayed values never take that
    form. Built (lane PBC), unverified."
- CHANGELOG:
  - "New Headers and Footers are a light gray-blue band with 24-pt inner spacing and can be made as short as 72 pt; a too-short height or
    too-large inner spacing now says why instead of failing silently."
  - "Style fields no longer read '1.000' as 1 in locales that group thousands with '.'."
  - "Footer sections refuse links to removed sections and blank link labels; an invalid QR URL shows the exact URL rule."
- CODEX_HANDOFF (Phase B state line): "PBC (2026-12-01): U3 floor API + registry preflights (DocumentModel/TransformModel), new
  Header/Footer defaults (InsertionModel), R4-F1/F4/F5 (TransformModel/FooterContent); tests: the 6 new InsertionModelTests/TransformModelTests
  selectors in docs/reviews/LANE-PB-PBC-2026-12-01.md; nothing compiled or run here."
- docs/reviews/LANE-Q06-2026-12-01.md (via QD, not edited here): R4-F1 is now fixed in code (see this report), so the OD R4 proposed is not needed.

## Suggested first checks for Codex (most likely compile issues)
1. DocumentModel `minimumHeight(for:in:editing:)`: `ResponsiveGeometryResolver.value(...)?.2 != .override(breakpoint)`. Optional enum compared
   with an implicit member.
2. DocumentModel `innerSpacingExplanation(_:shortfall:)`: a labeled-tuple parameter. The test passes `(breakpoint: .desktop, height: 120, minimum: 144)`.
3. TransformModel `StyleFieldNumberGrammar.isAmbiguousGrouping`:
   - `Substring.split(separator: ".", omittingEmptySubsequences: false)`
   - `integer.allSatisfy { $0.isASCII && $0.isNumber }`
   - `locale.groupingSeparator == "."` (an Optional String)
4. TransformModel `.padding` preflight:
   `NodeProperty(id: owner.insertionProperty(key)?.id ?? PropertyID(), key: PropertyKey(rawValue: key), value: .number(value), origin: .authored)`.
5. InsertionModelTests:
   - `connectedChromeSpacing`: recursion inside `commands.map { }`, and the `InsertNodeCommand` memberwise init with `storageIndex:`.
   - `if let chromeSpacing, template == .header || template == .footer`
6. InsertionModelTests: `XCTAssertEqual(CanonicalPageFlow.minimumHeight(...), 72, breakpoint.title)` (Double? against a literal).
