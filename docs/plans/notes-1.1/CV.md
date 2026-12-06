# Group CV notes: clean view's swipe in the empty area, and the guide's page (#166, #174)

Branch `n110-CV`, from `int-1.1.0` (875a409). Plan sections 3.49, 3.50, 5.4c (CV's row) and 6
(#166, #174); design `docs/design/release-1.1.md`, sections 30.1, 30.3 and 39.2 (strings 174,
211, 213, 214), on `plan-1.1.0`. Group Z's notes were read first; nothing of Z's was changed.

## What is built

- **#166, `Sources/NopeUI/FocusAids.swift`:** `ViewfinderTouches.cleanViewSwipe(_:)`, the
  picture's rule (at least 60 points, more vertical than horizontal) made callable; the picture's
  own gesture uses it, unchanged in behavior.
- **#166, `Sources/NopeUI/CameraReadyView.swift`:** new `CleanViewSwipeArea`, a clear layer behind
  every control (a `background` of the whole ready view). It sends the picture's action,
  `setCleanView(height > 0)`. It takes nothing that starts above the picture's top edge (the
  status line, the top edge's system swipes) or in the bottom 24 points of the window
  (`bottomMargin`; the window's bottom is the view's lower edge plus its bottom safe area). It is
  off in the scrolling layout, while Q is open, while a dial or the exposure control is open, and
  while a sheet of this screen is presented (`swipesInEmptyArea`). No control, layout or frame
  changed.
  - **Added in review:** the layer also takes nothing that starts on a control's frame, enabled or
    not. An unavailable control (the shutter while the camera is paused for heat, an
    interruption or the save limit; a lens button or Switch Camera during a countdown; a disabled
    drive or Q button) takes no touch, and on the iPad Simulator the swipe then reached the layer
    behind it and hid the controls. Each control's call site carries
    `.excludedFromCleanViewSwipe(in: swipeEdges)`, which records its global frame under a key of
    that view's own (`CleanViewSwipeExclusion`) and drops it when the control goes away, so a
    control leaving with one layout never removes the frame of the same control in the next;
    `CleanViewSwipeArea.accepts` leaves every recorded frame out.
    UI tests: `testSwipeStartingOnAnUnavailableShutterDoesntToggle`,
    `testSwipeStartingOnAnUnavailableLensDoesntToggle`.
  - The two edges and the controls' frames are kept in `CleanViewSwipeEdges`, a plain reference read when a swipe ends,
    not in observed state, so measuring them never redraws the camera.
  - The layer is hidden from assistive technologies, and is placed after the view's
    `accessibilityHidden(showsProTools || model.isViewerOpen)`: placed inside it (the first
    build, and a second layer inside the rows), the complete accessibility audit reported it as
    an element without a description (`testCameraShellSideways`, `testDriveCardsSideways`; both
    pass on `int-1.1.0` and with the layer outside).
  - Where the rows overlay the picture (4.7-inch iPhones) they are on the picture, not in the
    empty area outside it (design 30.1), so their gaps keep 1.0.0's behavior (the backing takes
    the touch, nothing happens).
  - On the iPad Simulator, a touch 8 points below the picture went to the picture's own gesture
    (SwiftUI's hit test for a finger), so the iPad UI tests start 30 points below it.
  - Design 30.1 also says "off while a mode card is open over the rows". Mode cards are drawn on
    the picture's lower edge in every layout, never over the rows, and they are in front of the
    layer, so their touches are already theirs; no extra condition was added for them.
- **#174, `Sources/NopeUI/GuideView.swift`:** `GuidePage.hideControls` after `.lenses` (page 5 of
  8); title "Hide the Controls"; text string 174 whole (#166 and #175 are both in this release);
  the link "Start in Clean View" to `SettingsID.startInCleanView`, with the guide's existing hint;
  the illustration (an outlined upright picture with a downward arrow, the shutter below it),
  decoration, hidden from VoiceOver, red in Night Mode, growing with the text. Translator comments
  of pages 5 to 7 renumbered 6 to 8.
- **T2's sentence (string 211), added here per plan 3.50 and 5.4c:** the Q and Settings page now
  reads "Tap Q to open the Quick Menu. Its last tile, Appearance, changes the app's colors.
  Everything else is in Settings." It names T2's Appearance tile, which isn't on `int-1.1.0` yet:
  the page is true once T2 is merged. If T2 doesn't ship in 1.1.0, revert this one string and its
  `GuideTests` line.
- **Strings (`Localizable.xcstrings`, NopeUI):** added "Guide: Hide the Controls" (value "Hide the
  Controls"), the string 174 text and the string 211 text; removed the 1.0.0 Q page text; comments
  updated for "Start in Clean View" (now also the link), "%lld of %lld", "Guide: Page", "Page %lld
  of %lld: %@" and the renumbered pages.
- **Docs:** `docs/TESTING.md`, the guide section ("2 of 8", the Voice Control link, page 5) and a new
  section "The clean-view swipe in the empty area, and the guide's Hide the Controls page".

## Tests

- New `Tests/NopeUITests/CleanViewSwipeTests.swift` (the rule and the area's edges);
  `GuideTests` updated (eight pages in order, string 174 whole, the link, "Page 8 of 8", string
  211).
- New `App/NopeAppUITests/CleanViewSwipeUITests.swift` (9 tests); `GuideUITests.swift`: 7 to 8
  pages, `testGuideHasSevenPagesAndOpenAnswersTheCard` renamed
  `testGuideHasEightPagesAndOpenAnswersTheCard`, and three new tests for page 5 (reading order and
  the link, largest text size, Night Mode, with audits).
- Results: see the group's report.

## A flaky test found on the base too

`testAuditBehindIPadSettingsLeavesTheCameraInPlace` (group Z's, `SystemBarsUITests.swift`) fails
now and then on the iPad Air 11-inch (M4) Simulator with "the row left the view during the audit"
(Settings' list moves under the audit's text-size sweep, as Z's notes say). Run alone on slot 1:
on `int-1.1.0` (875a409) 2 passed and 1 failed; on this branch, after the edges stopped being
observed state, 2 passed and 1 failed (before that change, 1 passed and 3 failed). The test needs
a steadier check of the list; that is Z's or the integrator's to settle.

## Hand-offs (integrator)

- `scripts/ui-test-shards.txt`: nothing left for this group. The 9 tests of
  `CleanViewSwipeUITests.swift` and the 3 new `GuideUITests` tests are listed, with twice their
  local times, and `testGuideHasEightPagesAndOpenAnswersTheCard` is listed under its new name.
  `scripts/ui-test-shards.sh check` still names the tests of `SystemBarsUITests.swift`, which are
  group Z's to list.
- **Done on `n110-SE` (2026-12-05), in group SE's review, as written below.**
  **The guide's drive-modes page links to Settings › Shooting Modes** (owner's decision,
  2026-12-05). Not built on this branch: the link needs `SettingsID.shootingModes` and
  `SettingsText.shootingModes`, which are group SE's (`n110-SE`) and not yet in `int-1.1.0`. To
  add once both groups are merged, with no new string (the link's words are the page's existing
  title, "Shooting Modes"):
  - `Sources/NopeUI/GuideView.swift`, `GuidePage.link`: add
    `case .driveModes: (SettingsText.shootingModes, .shootingModes)` and take `.driveModes` out
    of the `nil` case; the type's comment says which pages have a link.
  - `Tests/NopeUITests/GuideTests.swift`: the link's destination (`.shootingModes`) and title
    ("Shooting Modes"); the pages with links become
    `[.unprocessed, .privacy, .hideControls, .driveModes]`, and those without
    `[.takePhoto, .lenses, .autoAndManual, .quickMenu]`.
  - `App/NopeAppUITests/GuideUITests.swift`, `testGuideLinksOpenSettingsAtTheirPages`: the
    drive-modes page (page 7 of 8) shows the link "Shooting Modes", and it opens Settings at
    the Shooting Modes page. `testGuideHasEightPagesAndOpenAnswersTheCard` and the audits read
    every page, so check them with the link shown, also at the largest text size and in Night
    Mode.
  - `docs/TESTING.md` (the guide's entry) and `docs/design/release-1.1.md`, 30.3, if it lists
    the pages' links.
- `docs/api/NopeUI.md`: `CleanViewSwipeArea`, `CleanViewSwipeEdges`, `CleanViewSwipeExclusion`,
  `View.excludedFromCleanViewSwipe(in:)`, `ViewfinderTouches.cleanViewSwipe(_:)`,
  `GuidePage.hideControls`, `GuideText.hideControlsTitle` and `hideControlsText`.
- `llms.txt`: this file.
- **The support page:** plan 3.50 says the support page lists the guide's pages; `site/content/`
  has no such list (support.json names no guide pages), so nothing was changed there.
- `docs/design/screens/guide-page-*.html` (the 1.0.0 guide comps) are numbered for seven pages;
  the guide test now keeps its screenshots as `guide-page-1` to `guide-page-8`. Redrawing the comps
  for page 5 is the design owner's (figure panel D on `plan-1.1.0`).

## For group IV

IV removes the Astro sheet's state and presentation from `CameraReadyView.swift` and changes the
pill's word. CV's lines there are separate: the `swipeEdges` state, the `swipesInEmptyArea` and
`cleanViewSwipeArea` properties after `showsControls`, one `onGeometryChange` after the size's,
one `background` after `.accessibilityHidden(showsProTools || model.isViewerOpen)` (keep it after
that line), one `onGeometryChange` at the end of `picture(showsStatus:)`, and the `CleanViewSwipeArea`
and `CleanViewSwipeEdges` types before `StackedMiddle`. `presentsOwnSheet` turns the swipe off
while any of the screen's sheets is open, so when IV removes `showsAstroSettings` from it, the swipe needs nothing else. T2's sheet modifier
and state go beside the Presets sheet's, as planned; adding its flag to `presentsOwnSheet` (as the
other sheets are) also turns the swipe off under the Appearance sheet.

## Help topics affected (for MW)

`clean-view` (and the camera screen topic's picture paragraph): the swipe also works on the empty
space below the picture, or beside it on iPad, never on a control and not at the largest text
sizes. The guide now has eight pages, page 5 "Hide the Controls".

## Open questions

None for the owner.
