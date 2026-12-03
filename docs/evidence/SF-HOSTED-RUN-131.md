# Hosted run 131 failure inventory

[Run 47181540721](https://github.com/etejev/SiteForge/actions/runs/47181540721) tested `de7eff7` on Xcode 26.6. The four completed failing UI shards reported 38 distinct methods. Shards 2, 3, 5 and 7 were cancelled. Groups describe the assertion boundary and do not imply a common root cause.

## Keyboard, focus and history (5)

| Shard | Test method | Assertion line |
| --- | --- | --- |
| 1 | `testContextualTypographyReturnTabEscapeAndColorTargetJourney` | 7885 |
| 1 | `testHeadingTemplateElementsMenuTypographyAndHistoryJourney` | 5972 |
| 1 | `testMixedFluidFallbacksAcceptExplicitRangeWithoutBorrowingPrimaryValuesJourney` | 2907 |
| 1 | `testPagesNavigatorExposesApprovedOrderLabelsSelectionAndArrowNavigation` | 9994 |
| 8 | `testGeometryTransformPointerKeyboardNumericUndoRedoAndAccessibilityJourney` | 2166 |

## Window geometry (13)

| Shard | Test method | Assertion line |
| --- | --- | --- |
| 1 | `testCopyHeaderFooterSheetAtPracticalMinimumKeepsMissingRolesTruthful` | 6506 |
| 1 | `testDesignInspectorBoxAppearanceControlsRemainReachableAtPracticalMinimum` | 6506 |
| 1 | `testOpaqueHighContrastDarkAndInactiveMaterialStatesRemainOperable` | 6506 |
| 1 | `testPreviewAndCheckWebsiteFindingRepairUsesExistingEditorJourney` | 11291 |
| 4 | `testDesignInspectorBorderRadiusShadowUndoRedoAccessibilityJourney` | 6506 |
| 4 | `testKeyboardFocusTraversesWorkspaceForwardAndReverse` | 6506 |
| 6 | `testFastStyleNativeSlidersLiveUndoAndKeyboardJourney` | 6506 |
| 6 | `testInlineTextStatusCommitAndCancelUseBottomAlignedPointerWindow` | 6528 |
| 6 | `testMinimumWorkspaceContainsViewportAndScrollableFillInspectorControls` | 6506 |
| 8 | `testAuthorizedRecentProjectReopensFromWelcomeWithoutPersistingPathJourney` | 12396 |
| 8 | `testInitialLaunchOffersKeyboardFocusedNativeProjectActions` | 12073 |
| 8 | `testProductNavigatorProvidesTruthfulElementsAssetsAndComponentsDestinations` | 6506 |
| 8 | `testUndoRedoToolbarPointerUsesRightAlignedTestWindow` | 6506 |

## Safari developer setting (3)

| Shard | Test method | Assertion line |
| --- | --- | --- |
| 1 | `testGeneratedWebsiteMenuEscapeStateAndPaintJourney` | 10874 |
| 4 | `testAutomaticNarrowChromeNativeAndMeasuredSafariMenuJourney` | 10874 |
| 6 | `testNarrowChromeFooterAndMeasuredSafariBoundaryCompanion` | 10874 |

## Inspector and Navigator controls (10)

| Shard | Test method | Assertion line |
| --- | --- | --- |
| 1 | `testLocalColorTokenInspectorCreateBindAndUnbindJourney` | 3402 |
| 4 | `testConnectedFluidPreflightSafariExportCancelAndReopenJourney` | 9228 |
| 4 | `testOwnerLocalSettingsAndCenteredEmptyCanvasUseRealControlsJourney` | 1573 |
| 4 | `testPracticalComponentNamedCreationDesignDraftAndReturnJourney` | 9228 |
| 6 | `testComponentVariantCreateEditInsideVariantAndSwitchCopyJourney` | 9228 |
| 6 | `testReusableStyleLinksInheritanceScopedUpdateAndNonePreservationJourney` | 9228 |
| 8 | `testComponentDirectPropertySourceRetainsDefinitionDraftAndExactInstanceJourney` | 9228 |
| 8 | `testComponentSlotFallbackNativeAuthoringCancelHistoryAndReopenJourney` | 8463 |
| 8 | `testNormalFiveDestinationRowsAndInspectorFieldStabilityJourney` | 359 |
| 8 | `testStructuralLayoutInspectorReflowsSectionStackAndGridJourney` | 13164 |

## Independent assertions (7)

| Shard | Test method | Assertion line |
| --- | --- | --- |
| 4 | `testInsertedFrameHasVisibleAuthoredSurfaceAndSeparateSelectionContext` | 9948 |
| 4 | `testStableInspectorStripsFieldsDraftsAndComponentRecoveryAtNormalAndCompactWidthsJourney` | 3684 |
| 6 | `testNamedSnapshotCreatesAndComparesThroughNativeFileMenu` | 9256 |
| 8 | `testAuroraPackagedSampleCreatesEditableFourPageWebsiteJourney` | 12329 |
| 8 | `testFormInputTemplateInsertsOnlyIntoSelectedFormJourney` | 5758 |
| 8 | `testManagedChromeTitleMatchedSafariWidthsAndOverflowJourney` | 11149 |
| 8 | `testResponsiveContainerLayoutAndBreakpointVisibilityJourney` | 2641 |

All methods are in `SiteForgeUITests/SiteForgeLaunchTests`. The five failed regular methods and local receipts are recorded in the queue.

## Representative findings

- The visible-frame failures share the same 3-point excess: the hosted
  usable desktop is 1024 × 674 points, and the live window is 1024 × 677.
  The test-mode content minimum now accounts for the titled frame. The
  separate 2,575-point Inspector regression still needs a native replay
  with the split constrained vertically by its viewport.
- The structural-layout journey found the native Alignment pop-up and
  then searched it for a radio button. The test now selects the enabled
  Center menu item when the adaptive pop-up is present and still uses
  the strict radio-segment path otherwise.
- The three Safari setting failures followed a real click on the
  developer-features checkbox with an immediate stale value of zero.
  The candidate waits for the actual enabled value and still confirms
  that Safari exposes Develop before entering the measured journey.
- The viewport and component diagnostics implicate distinct targets:
  fluid Apply, component discovery search, variant name, reusable style
  Link and definition Apply. A shared pointer error string alone is not
  evidence that those controls failed for the same reason.
- The original keyboard page-row test sent Down after a click without
  proving focus had landed. The candidate requires keyboard focus on Home
  before sending Down and still checks selection and focus on Not Found.
- The two Chrome cases shared symptoms consistent with reduced motion.
  The local runner reported no ambient reduction and no script exceptions
  during the 25 passing checks. That does not establish the hosted
  preference. A subsequent hosted receipt must capture it directly.

## Noninteractive stabilization scope

The candidate targets 20 of the 38 assertion sites. All 38 still need
native evidence. The remaining 18 have no targeted change in this pass.

| Group | Targeted | Open |
| --- | --- | --- |
| Window geometry | 11 shared visible-frame failures and the Inspector draft resize | Bottom-aligned pointer placement |
| Safari developer setting | All three checkbox-value failures | None in this group |
| Inspector and Navigator controls | Local Color Token reveal and the adaptive Stack Alignment picker | The other eight, including the distinct component/clipping targets and five-tab visibility |
| Keyboard, focus and history | Contextual Typography settlement, Heading Undo focus, and Pages arrow focus | Mixed Fluid Undo and Geometry Transform |
| Independent assertions | None | All seven |

The pure geometry check models the hosted 1024 × 674 visible area,
preserves the desktop production minimum, and covers the exceptional
short content minimum used before explicit test placement. It verifies
the size calculation. A native hosted run must still verify AppKit
adoption, focus, pointer delivery and Safari behavior.

## Local noninteractive verification

Fresh arm64 build-for-testing passed for the app, regular tests and UI
test target on macOS 27.2.1 with Xcode 27.2 (27B52), at source fingerprint
`d8cf41d518305cc84951d3615c965421747cb89a3907a01b292d60753d88bbbb`.
Build output is in `/private/tmp/siteforge-run131-noninteractive-build.log`.
Both browser harness self-test suites passed (eight checks each), and
all five hosted accounting self-tests passed. This pass excluded the
native UI runner and left the hosted workflow intact.

An independent Swift check of the exact sizing function passed all
three cases. The ten-method regular replay from the working checkout
passed four methods (shell focus traversal, route validation, snapshot
restore and Navigator grouping) before the browser helper stalled
while reading from Documents. The fingerprint-matched source mirror
built successfully, but XCTest logged a 120-second control-session
timeout and emitted no test cases before the replay was stopped.
The two regular attempt logs are
`/private/tmp/siteforge-run131-focused-regular.log` and
`/private/tmp/siteforge-run131-mirror-regular.log`. The earlier
five-method local receipt remains the available browser behavior
evidence. Hosted Chrome preferences and the 38 native outcomes remain
unconfirmed. The installed app was left in place.
