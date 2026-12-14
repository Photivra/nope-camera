# Integration of wave 2 and the 1.1 fixes, final 1.1.0 build

Branch `int-1.1.0`, from `db1e7ebb` (waves 0 and 1 and group EA merged and signed off). Plan
`docs/plans/1.1.0-final.md` and design `docs/design/release-1.1-final.md` on `plan-1.1.0-final`.
Groups CB (still building) and TR (not built yet) are not merged here.

## Merged

Each branch at the commit Fable signed off, with `git merge --no-ff <commit> --signoff`, in this
order:

| Branch | Issues | Commit | Branched from |
| --- | --- | --- | --- |
| MN | manual, store, site | `1073e118` | `db1e7ebb` |
| TT | #234 | `4778610e` | `db1e7ebb` |
| DG | #239 | `1c75f99f` | `db1e7ebb` |
| QM | #245, #248 | `13916144` | `db1e7ebb` |
| TH (theme rows) | owner's screenshot, 2026-12-09 | `1ac75b67` | `47c05b0a` |
| NT (notices and guide) | licence fact sheet | `f2b40b74` | `cc2a7ff2` |
| RB (share names, light gray, shard estimates) | wave 1 review | `87cd7e5a` | `8f7ba66e` |
| IC2 (app icon) | owner's screenshot, 2026-12-09 | `2bfd967c` | `cc2a7ff2` |
| CD (Compare Details) | #242, decision 128 | `ec094857` | `cc2a7ff2` |

One conflict, no owner decision needed: `docs/TESTING.md` (CD and the EA integration), two
paragraphs added at the same place in the list of measured audit findings; both kept. TT and CD
both changed `ComparisonScreen.swift` in parts that don't meet, and RB's gray and TH's removal
of `NopeColor.separator` in `DesignTokens.swift` merged without a conflict; the merged file has
the `#66666B` gray and no separator token (read).

## Strings

Checked against the strings the build extracts (`.stringsdata` of NopeUI, by script), for the
keys used in the files these branches changed:

- **Added to Localizable**: QM's "Opens the Light Meter." (string 511, the Light Meter tile's
  VoiceOver hint), which QM's branch didn't add to the catalog; "Light Meter" takes QM's new
  translator comment (row in Manual Tools, tile in Q, page title). Open item 24's three search
  keyword strings, "Search keywords: Zebras", "Search keywords: Zebra Level" and "Search
  keywords: False Color", with their English words and comments.
- **Moved, not changed**: "Saved to Photos." (Localizable) and "Not saved: it is discarded when
  you close this view." (Honesty) are now in the row under Compare's controls (open item 19),
  with the same keys and comments; "Divider" is also the slider's visible word, the same key and
  comment as the slider's name.
- `scripts/check-localization.sh` passes (7 catalogs). The other comment differences the script
  lists are the ones bug item 3 already counts (about 50 Localizable and 115 Honesty), not new.

## Hand-offs applied

- **MN**: `scripts/build-manual.py` run and `manual.json` committed (79 topics with the gate
  `exposure-aids` pending). The CHANGELOG's Unreleased lines are folded into the one 1.1.0 entry,
  written against 1.0.0: the Shutter Sound line says what ships (decision 143 (a): on unless you
  turn it off, the app asks iOS for silence when it is off, no row where iOS always plays it), and
  the three Unreleased Shutter Sound lines are in it; "Show Controls in clean view is quieter" is
  replaced by the filled button (#231); "Pro Tools" in the Light Meter and Help lines is "Manual
  Tools"; "More in Help" names Quick Start. The entry's date stays 2026-12-07 until the release
  step sets it. After QM: Q's order is unchanged except the Light Meter tile after Night Mode
  (`testLightMeterTileOpensTheLightMeter` checks the tile's place against `quickTileOrder`), so
  Appearance is still the last tile, and the What's New line and Quick Start page 8 still hold.
- **DG**: the five slide tests in the shard file in Class/test form; the CHANGELOG line and the
  What's New line "Slide a finger along the lens buttons or the shooting modes to choose one."
  (merged and tested here); `docs/TESTING.md`, "Slide to select on a device". Two DocC comments
  DG's branch lacked (`ScrollLengths.init` and `SelectionSlideContext.init`), which
  `scripts/check-docs.sh` failed on, are added as explicit initializers with the same
  parameters.
- **QM**: `docs/api` regenerated after all merges (`scripts/check-docs.sh --write`); the
  CHANGELOG lines for #245 and #248; audit rows and shard entries for QM's tests. The What's New
  line for the tile stays held with the Light Meter's own line (device check 33), as MN's notes
  list it.
- **TT**: the CHANGELOG line for #234; shard entries for `TargetSizeUITests`. Its owner task stays
  on the owner's list.
- **TH**: the three audit rows (one per test, each with its own state) and the shard entries;
  the CHANGELOG fix line; `docs/design/tokens.md`, the separator row and the two other places that
  said themes set the separators; `docs/api` regenerated. Fable's recommended step is added to
  `testAppearanceColorRowsFollowWhiteAfterStandardInASheetOpenedUnderGreen`: Blue after White,
  asserting Blue's row color `#082A62`.
- **NT**: the CHANGELOG line for the notices; bug item 13 (`AGENTS.md`); bug item 12 below.
- **RB**: bug item 22 below; its other hand-offs are reviews and an owner decision.
- **IC2**: none for integration beyond the merge; its owner tasks stay on the list.
- **CD**: none for integration beyond the merge; TT's other bugs 3 and 4 are open items 19 and 20
  below.

## Open 1.1 bugs resolved here

- **13**: `AGENTS.md` lines 209 and 215 say "Notices and Trademarks screen".
- **19 and 20** (Fable's design, built as written): see "Compare" below.
- **21**: see "The iPad Help title reading" below.
- **22**: see "Tests run".
- **23**: `docs/TESTING.md` records the owner's acceptance of `isMeasuredKeepReadoutFinding`
  (2026-12-09, as for Grid Style); `INT-W1.md`'s EA test paragraph and its Still owed line are
  corrected.
- **24** (Fable's design): see "Zebras and false color" below.
- **12**: see "Notices and Trademarks" below.

### Compare (items 19 and 20)

Built as designed in `ComparisonPicturesView` and the new `ComparisonSavedStatus`. The designs
are recorded as sections 30 (the row and the layout) and 31 (the tint) of
`docs/design/release-1.1-final.md` on `plan-1.1.0-final` (`9c7ae68e`), and item 24's as section
32; the code and test comments cite those sections. English only: the fixed width of "Saved to
Photos." in the row is untested with a longer translation; check it with the first translated
language.

- No top padding: the pictures start under the bar.
- The slider beside its word "Divider" and Zoom Out, the zoom and Zoom In in one row
  (`ViewThatFits`), falling back to today's two rows when the slider would be under 120 points.
- The row under the controls: "Saved to Photos." on the left at its natural width and "Not
  saved: …" filling the rest, trailing aligned, footnote, `CameraStyle.secondaryText`, left to
  right in every language; stacked under each side's name at accessibility sizes. Each is one
  element: the side's name as its label and the sentence as its value, with the static text
  trait (without it the audit reported "Hit area is too small" on the 16-point line; measured with
  a probe audit). the app's name is "nope" for VoiceOver, without the period, as on the first run's
  heading: the audit reported "Label not human-readable" on "nope.".
- The two sentences are no longer in the paragraphs below.
- `maximumPictureWidth` applies on iPhone and iPad and subtracts the row too. The viewport is
  the scroll view's own height: the old formula also subtracted its safe area insets, which left
  574 of the 724 points on the iPhone 18 Pro and narrowed the picture to 294 points (measured).
- `scrollIndicatorsFlash(onAppear: true)`.
- The divider slider takes `dialSliderTint()` in place of `nightModeTrackTint()`.

TT's band test now taps away from the thumb as far as the narrower slider allows, 8 points inside
its end, and asserts that this is 60 points or more (design 27). `testComparisonShotShows…`
checks the divider moved past the middle: XCTest's `adjust(toNormalizedSliderPosition: 0.8)` on
the 183-point slider landed at 0.67 to 0.99 (probe, five adjusts).

Measured (`testCompareSavedStatusShowsUnderTheControls`, iOS 27.2 Simulators, frames in points):

| Device and size | Picture | View buttons | Slider and zoom | Status row | Window, safe bottom |
| --- | --- | --- | --- | --- | --- |
| iPhone 18 Pro, default | 402 × 536 at 116 to 652 | 668 to 712 | 724 to 768, slider 182.7 wide | 784 to 817.7 | 874, 840 |
| iPhone 18 Pro, largest | 271.3 × 362 (half the viewport) | 560.7 to 619.3 | two rows, 698 to 809 | stacked, 835.7 to 1170.3, reached by scrolling | 874, 840 |
| iPhone 13 mini (375), default | 369 × 492.3 at 104 (narrowed by the fit rule) | 612.3 to 656.3 | 668.3 to 712.3, slider 155.7 wide | 728.3 to about 762 | 812, 778 |
| iPad Air 11-inch (M4), default | 682.5 × 910 at 86 (narrowed) | 1012 to 1056 | 1068 to 1112, slider 600.5 wide | 1128 to 1144 | 1180, 1160 |

Fable's calculation for 402 × 874 (536 + 16 + 100 + 16 + 36 + 16 = 720 of 724) holds: measured
536 + 16 + 100 + 16 + 33.7 + 16 = 717.7, so the picture keeps the full width. Right to left, the
saved sentence stays on the left (16) and the zoom buttons move to the left of the slider. Every
slider, zoom and view button frame is 44 high.

Divider colors (`testCompareDividerTrackFollowsTheAppearance`, the filled track read at 30% of
the slider's width), the same on iPhone 18 Pro and iPad Air 11-inch (M4): Standard (dark) fill
`#FFFFFF` on `#000000`, 21.00:1; White fill `#1C1C1E` on white, 17.01:1; Purple and Yellow fill
`#FFD60A` on black, 14.88:1; Night Mode fill `#4D0000` with the thumb `#FF0000`, thumb to fill
3.99:1 and thumb to background 5.25:1; the Night Mode filled track itself is 1.32:1 on the black page
(the dials' existing tint; the thumb carries the position, and the test checks the thumb there). This matches Fable's expected values, and confirms that
`NopeColor.label` is the fill measured before in White and Purple and Yellow.

### The iPad Help title reading (item 21)

Reproduced, and not a contrast failure. In the iPad run of `testEveryTagHelpOpensItsTopic`
(iPad Air 11-inch (M4), iOS 27.2) the topic's title row (`help.title`) was measured three times:
13.94:1 at y 310 and 18.45:1 at y 258, both inside the topic's list, and 1.32:1 at y 223.5 after a
scroll. The list's frame in that pass is y 270 to 910 (the drag's target in the log), so at 223.5
the 52-point row had 46.5 points under the sheet's bar, where the bar and its scroll edge effect
cover it. `helpTopicAuditPass` already skips a finding on a row that scrolled above the list
after a scroll, which is why the test passes; the 1.32:1 line is the measuring helper's log
before that skip. The rows at 1.38:1 and 1.00:1 in Fable's log were rows cut by the list's lower
edge, set aside and audited again after scrolling. No change.

### Zebras and false color (item 24)

Built from Fable's design: the topic's sentences, the fact `zebraLevel.choices` ("Clipping, 95%,
90%, 80% or 70%", gated, checked in `ManualFactsTests` against `ZebraLevel.allCases`), the
keywords in the front matter, the three search keyword strings with `SettingsSearchTests`, the
store line recorded as claim C33 in `docs/store/README.md`'s pending table, and the design's
string table row 470b for "Preview · other areas plain" (a local commit on `plan-1.1.0-final`,
`6f961585`). No `home.json` text.

With the gate set to shipped, Fable's sentences made the topic 284 words, over the manual's
250-word limit (`check-manual.sh`, measured). To fit, these changes, for Fable's review:

- EA's text, shortened: the two "In Viewfinder Overlays / In Manual Tools, under Live Aids" lists
  are one sentence in the introduction; the False Color section starts with the legend in place
  of quoting the switch's note; "the stripes cover what the histogram counts as clipped" is
  gone; the clean view note is shorter.
- Fable's sentences, three shortened with the same facts: the introduction's "not the RAW file"
  is left to the first Good to know note, which says it; "Brightness outside the bands is shown in
  gray." is joined to the legend's last line; "The patterns also show when Differentiate Without
  Color is on in iOS Settings." reads "Differentiate Without Color, in iOS Settings, also shows
  the patterns."

`build-manual.py` and `check-manual.sh` pass with the gate pending (79 topics, the topic left out)
and shipped (80 topics; the gate set back to pending after the check). `ManualCoverageTests`'
three-key exemption stays until the gate ships.

### Notices and Trademarks (item 12)

A new UI test, `testNoticesAndTrademarksOpenScrollAndPassTheAudit`, at the default and the
largest text size, in the dark setting: the page opens with the notice's first paragraph first;
the texts of its column are in top-to-bottom order before and after scrolling; ten swipes up take
no more than 1.5 times the same swipes on the GNU General Public License page (the same view,
about 35 KB) plus 5 seconds; and it passes the audit before and after scrolling. To read only the
page's texts apart from the camera below the sheet, the column has the identifier `legalText`.

Measured: the page opened in 0.75 to 0.88 seconds; ten swipes took 25.6 to 25.9 seconds on both
pages, at both sizes, on iPhone 18 Pro and iPad Air 11-inch (M4): the 594 KB of text showed no
longer swipes than the 35 KB license. This is a timing of swipes, not a frame-rate measure. On iPhone at the default size the audit reported body paragraphs of the
Apache license as "Dynamic Type font sizes are partially unsupported" after the scroll, in three
audits; the text is `.font(.body)` and grows (the test's largest-size pass audits it at the
largest size with Dynamic Type checked, and passes). As on the Settings screens, Dynamic Type is
checked at the largest size only. VoiceOver itself was not run: the order is checked from the
accessibility tree's element order, not by a VoiceOver pass (on the owner's device list).

## Tests run

All on this Mac's own Simulator clones (iOS 27.2), through `sim-slot.sh`; the build products in
this worktree's `build/`. Not run: the whole suite, a Release build, a device.

- **Builds**: the app with its tests (`build-for-testing`, iOS Simulator) and the watch app
  (`NopeWatch`, watchOS Simulator): succeeded.
- **Unit tests** (`NopeKit-Package`), iPhone 18 Pro and iPad Air 11-inch (M4): 2,689 tests in
  276 suites passed on each (545, 59, 74, 1,825 and 186 in the five test bundles; one known issue,
  `WaitUntilTests`' intended one). This covers bug item 22 (`DesignTokensTests`, with the pinned
  `#66666BFF`), NT's `NopeUITests` bundle test, `SelectionSlideTests`, `ManualFactsTests` with
  the new fact and `SettingsSearchTests` with the new keywords. The first iPad run failed
  `FeedbackDraftTests` twice: the test expected "iOS 27.2" where the iPad's draft says "iPadOS
  27.2", the catalog's device variant (`AboutScreen.feedbackMessage`; issue #144). The app is
  right; the test now expects the device's name, and passed on both devices.
- **UI tests, the files these branches touched** (95 tests: `AppearanceRowsFollowTheme`,
  `AppearanceSheet`, `Comparison`, `LaunchHandOff`, `LearnMore`, `LightMeter`, `ManualShots`,
  `QuickMenu`, `RowSlide`, `ShareCopy`, `TargetSize` and the new `NoticesAndTrademarks`):
  - iPhone 18 Pro: 92 passed, 3 failed in the first run. Two were fixed and run again (below);
    `testEveryTagHelpOpensItsTopic` failed once when its tap on the RAW row didn't open the Every
    Tag page within 5 seconds (the Mac's load was about 130 then), and passed in both later runs.
    Not explained; for the review.
  - iPad Air 11-inch (M4): 85 passed, 8 skipped (iPhone-only manual pictures and one turn test),
    2 failed: `testComparisonShotShows…` read the picture's value for "unchanged" after the
    adjust instead of before (a test fault, fixed), and the first form of the Notices test.
  - After the fixes, all 11 tests of `ComparisonUITests`, `testTargetsOfAppearanceAPresetAndThe
    Comparison`, `testEveryTagHelpOpensItsTopic` and the Notices test passed on both devices.
- **DG's 375-point hand-off**, iPhone 13 mini (375 × 812): the five slide tests, the strip
  paths that swipe the row (`testDriveStripFadesTowardHiddenWords`, which swipes at
  `CameraSpacingUITests` line 800, and `driveStripWord`'s `scrolledIntoTheStrip` through
  `testDriveStripSelectsEachMode`, `testTimerDelayMenu`, `testIntervalWordOpensSettings` and
  `testIntervalCardOpensSettings`) and `testCompareSavedStatusShowsUnderTheControls`. Every slide
  and swipe step passed. Four tests failed on their audit with "Potentially inaccessible text" and
  no element: `testTheSlideOutlinePassesTheAudit`, `testDriveStripSelectsEachMode`,
  `testTimerDelayMenu` and `testIntervalCardOpensSettings`. The same three non-slide tests fail
  the same way at `db1e7ebb`, before wave 2 (built and run in a temporary worktree, deleted), so
  DG didn't cause it. Probe audits on the 375-point phone: present in the `allow` and
  `slowSaving` scenarios, absent in `manual`, in clean view and with Q open; unchanged with two or
  three modes shown, the steady hint off, another lens selected, or "No RAW" added to the
  Telephoto button's value. The audit names no element or frame. Not fixed here: added to the
  1.1 bug list as item 35, for diagnosis.

  **Correction (Fable's review, 2026-12-10).** Of the Compare tests only
  `testCompareSavedStatusShowsUnderTheControls` ran on the 375-point phone here, and it has no
  audit, so "the Compare row passed there" covered the layout only. Fable then ran
  `testComparisonShotShowsBothPicturesAndTheirDetails` there, and it fails at its first audit of
  the compare view (line 77): "Potentially inaccessible text" with no element, three times in
  each round. Followed up below ("Compare on a 375-point iPhone").

### Compare on a 375-point iPhone (bug item 45)

All on iPhone 13 mini Simulator clones (iOS 27.2) through `sim-slot.sh`, Debug builds made with
`build-for-testing` in this worktree's `build/` and in temporary worktrees (deleted).

- **Before and after the status row.** `testComparisonShotShowsBothPicturesAndTheirDetails`
  passes at `88f104c8` (85.4 s; the audit logged only the ignored Dynamic Type findings) and
  fails at `49ed133d` with the finding above, three per round in rounds 1 to 3. So it comes with
  `a4624d78` (items 19 and 20), not before it.
- **What it isn't** (probe builds, each part left out or changed through a launch argument, the
  finding counted in two complete audits each): the hidden words "Divider" and "1×" (made
  visible to VoiceOver, or removed: 3 findings), the picture labels (removed: 3), the fit rule
  (pictures at full width: 3), extra space below the description (3). Every text of the compare
  view is an element in the accessibility tree (read from `app.debugDescription`).
- **What changes it**: without the row that says which side is saved, 2; without the
  description, 2; without both, 2; without the view buttons, 1; without the slider row, 3;
  without the row, the description and the view buttons, or the row, the description and the
  slider row, 0. The count follows where the compare view draws text, not one text.
- **The camera stays in the tree under the cover.** While Compare's full-screen cover is shown,
  `app.debugDescription` still lists the camera's elements (Take Photo, the lens buttons, the
  drive strip, three unlabeled containers 0,50 to 375,778 and the shutter row's unlabeled
  container 64.7,698, 245.7 × 76). An assumption, not proven: the audit judges those covered
  elements over the screen as it is drawn, so the compare view's text inside an unlabeled camera
  container reads as text with no element. That would explain why the count follows the layout
  and why the 402-point layout doesn't show it.
- **Tried, did not change it** (probe builds, 3 findings each, and Take Photo still in the tree):
  `.accessibilityHidden` on the camera while the comparison is presented (added to the existing
  rule for Manual Tools and the viewer in `CameraReadyView`, and separately inside
  `ComparisonCover`); the `.isModal` trait on the compare view; the camera's children collapsed
  with `.accessibilityElement(children: .ignore)` while it is presented. None is committed.
- `testTargetsOfAppearanceAPresetAndTheComparison` runs no audit (read: none of its helpers
  calls `audit` or `performAccessibilityAudit`), and its run on the 375-point phone at
  `49ed133d` passed (52.9 s) with no audit line in its log. It doesn't set the finding aside; it
  never audits the compare view.

Not fixed: recorded as bug item 45, for Fable's diagnosis and design. The same unlabeled camera
containers are under every screen that covers the camera, so bug item 35 may share the cause;
not shown.
- **Checks**: `check-repo`, `check-localization`, `check-audit-coverage` (1,332 rows, 562
  tests), `check-manual` (pending and shipped), `check-architecture`, `check-security`,
  `check-store`, `check-no-ai`, `check-docs.sh` (100%, `docs/api/` matches the code),
  `ui-test-shards.sh check` (778 tests), `check-launch-screen`, `check-icon-balance`, and the
  tests of the manual, repository, audit coverage, shard and localization checks: pass.
  `check-site.sh` was not run (no `site/node_modules` here).
- **Shards**: the 17 new tests, each into the shard with the least time on each device, at twice
  its local time with an "e". Totals now: iPhone 8,903, 9,243, 9,794, 8,923, 8,922 and 8,921
  seconds; iPad 9,775, 9,775, 9,775, 9,801 and 9,897. The Notices test is the longest new one
  (693e on iPhone, 503e on iPad).

## Still owed

- **Fable**: review of this integration, including the topic's shortened sentences (item 24),
  the Compare row's VoiceOver name "nope" and static text trait (item 19), and the shard
  estimates above.
- **CB** and **TR**: not merged; TR's hand-offs from DG (the slide tokens into
  `DesignTokens.swift` and `tokens.md`, the outline measured in every theme; the stale "Not in
  tokens.md yet" comments in `SelectionSlide.swift`) and from QM stay with TR. After TR, the
  manual's pictures of controls over the picture are taken again (MN).
- **Bug item 35** (new, found here): the camera's audit on a 375-point iPhone, above. Needs a
  diagnosis and a fix in 1.1.
- **Bug item 45** (from Fable's review): the compare view's audit on a 375-point iPhone since
  `a4624d78`, above. Needs a diagnosis and a fix in 1.1.
- **`testEveryTagHelpOpensItsTopic`**: one unexplained failure on iPhone, above.
- **Bug item 3**: the catalog comments that differ from the code's, before the Honesty review.
- **Bug item 25**: `check-site.sh` after CB changes clean view. Not run here: `site/node_modules`
  is not installed in this worktree.
- **Release step**: the CHANGELOG's date; the Exposure aids line comes out if the device check of
  zebras and false color isn't done.
- **Owner**: the device checks and owner tasks of each branch, unchanged (the groups' notes and
  the owner's list).
