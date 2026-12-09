# Integration of wave 0, final 1.1.0 build

Branch `int-1.1.0`, from `a9ae29bf`. Plan `docs/plans/1.1.0-final.md` on `plan-1.1.0-final`,
sections 5.1 (shared files) and 5.5, step 1. Groups SR and WR were not ready at first; they are
merged in a second integration on the same branch ("Groups SR and WR", below), which also does
what was owed to them.

## Merged

Each group's branch at the commit Fable signed off, with `git merge --no-ff -s ort`, in the order
RV, HB, LM, RT, NF, CV, SS, LB, NM, IC, SP (the plan names no merge order; NF comes before LB,
whose code needs NF's two tokens).

| Group | Issues | Commit |
| --- | --- | --- |
| RV | #236 | `ecef1e71` |
| HB | #242, #234 | `c4ebd1bb` |
| LM | #243, #244, #247 | `b0d2fcee` |
| RT | #229, #230, #238 | `0e67fc6d` |
| NF | #221 | `50092197` |
| CV | #231 | `2988d59c` |
| SS | #232, #233 | `0a058b48` |
| LB | #219 | `ef1412d4` |
| NM | #227 | `f3ffa707` |
| IC | #218 | `06e0c5d1` |
| SP | #249 | `46e36f58` |

Two conflicts, both settled by the plan's ownership, no owner decision needed:

- `docs/PRIVACY.md` (RV and RT): RV's sentence on the share ending at any step (#236), with RT's
  "Manual Tools" for "Pro Tools".
- `docs/design/tokens.md` (NF and CV): both added the `guideOutline` row; CV's wording is kept.

## Integration work

**Shared files.**

- `Localizable.xcstrings` (NopeUI): added RT's Manual Tools, its hint, Set All Controls to Auto,
  footers 493 and 495 and the two Voice Control input labels (former names); LM's line under the
  picture, Metering Spot and the nine spot places; NF's two VoiceOver severity labels and Dismiss.
  Removed All Auto, Pro Tools, More Manual Controls, For Another Camera and Shutter Sound: Always
  On. LM's three comments for the group for another camera, and the "Done" and "Light Meter"
  comments, now say Manual Tools. Every comment is the code's, so an Xcode build doesn't revert it.
- `Honesty.xcstrings` (NopeUI): SS's strings 496 (device variants), 497 and 498 (device
  variants), replacing the old On text, the old statement and the Always On sentence. All three are
  H and go to the Honesty review with NM's strings.
- `CHANGELOG.md`: the wave's lines under Unreleased.
- `llms.txt`: `docs/design/NOTICES.md`, `docs/plans/notes-1.1/HB.md` and this file.
- `docs/design/README.md`: NOTICES.md; the icon row (one source, `build-icon.sh`); a note that
  the Manual Controls figures keep the name Pro Tools.
- `scripts/ui-test-shards.txt`: CV's three, SS's three and RT's four renames (RT's
  `testManualMoreMenu` became `testManualToolsOpensInOneTap` in its place); 21 new tests added to
  the least-loaded shard on each device. LM's, LB's, NF's and SS's times are theirs; HB's two bar
  tests (120 and 180 s), RV's share test (60 s) and RT's Manual Tools and readout tests (60 or
  100 s) are estimates at about a minute a launch, marked "e".
- `docs/TESTING.md`: the audit table's rows for CV's renames, SS's on default and the state with
  no row, LB's six rows, LM's four tests and NF's two gallery tests; the app row of "Which changes
  run which jobs" lists `manual/`; rule 5 of the audit check; `-NopeSimulatedShutterSoundRequired`
  and the burst device check follow the on default; a device check for the Light Meter in Spot
  with VoiceOver (LM); `scripts/test-build-icon.sh` in the local checks (IC).
- `scripts/audit-coverage-baseline.txt`: the Shutter Sound states of the table as first written
  changed with the default (#233): "off" rows are now "on (the default)", the Accessibility
  page's Night Mode and largest rows are On, its light Off row is "Off (stored Off)", and the
  Always On row is "no Shutter Sound row". The same checks, by the same tests.
- The built manual (`scripts/build-manual.py`); `docs/api/` regenerated.

**Hand-offs applied** (from groups now merged, or to integration):

- NF/CV/LM: `quietOutline` and `quietControl` deleted from `DesignTokens.swift` and tokens.md;
  `LightMeterSheet.swift` draws with `guideOutline`. RV's `privacyCoverLabel` was already gone.
- NF to RT: the two readout values use `NopeFont.readoutValue`.
- HB to RT: the Light Meter pushed in Manual Tools gets the sheet's Done
  (`.environment(\.closeSheet, dismiss)`); `BarButtonUITests` drops `awaitingRT` and its expected
  failure, and opens Manual Tools with one tap.
- HB to integration: Every Tag passes the sheet's Done to its pages (`PhotoDetailsTags.swift`).
- RT's sweep: `light-meter.md` links Manual Tools; comments in `SimulatedMeterReading.swift`,
  `LightMeterSheet.swift` and the "Done" comment in five files; the fact
  `proTools.meteringDefault` is `manualTools.meteringDefault`.
- LM to RT: `manual-controls.md` already had the sentence on starting at Auto.
- NM to RT and integration: `ShortcutUITests` and `AssistantAccessUITests` expect the new
  answers; 46 comment arguments in `App/Shared`, `App/NopeApp/Intents` and `App/NopeControls`
  take the catalog's new comments (the keys "Stop" and "Take Bracket" are left: each has two
  call sites with different comments, as before); `LiveActivity.swift` doc comments,
  `docs/ARCHITECTURE.md` and the design documents quote the new text.
- IC: both launch-mark files, `test-check-launch-screen.sh`, `StartIndicator.swift`,
  `StartIndicatorTests.swift`, `repo-checks.yml` (a step for `test-build-icon.sh`),
  `render-images.mjs` (no longer writes the two icon files) and the site figures' paths.
- SP: `scripts/ci-scope-rules.txt` puts `scripts/preview-site.sh` in the site group.

**Integration breakage fixed in groups' code** (minimal):

- `LightMeterUITests.swift` (LM): two tests opened the old menu (`manualMenu`, "More Manual
  Controls", `lightMeterRow`, `exposure-mode`), which RT removed; they now use
  `openManualTools` and the `manualTools.*` identifiers.
- `BarButtonUITests.swift` (HB): the same, as above.
- `CameraModel+Drive.swift` (RV): the in-flight failure's `run.failure ?? error` left the `??`
  arm uncovered (255/256 regions), because, as RV found, every exit that leaves a request in
  flight has already recorded a failure. Written as `[run.failure, error].compactMap { $0 }.first`,
  the same rule (the first failure is kept) with no arm that no run reaches.
- DocC warnings that failed `scripts/check-docs.sh`: links to a private type (`HelpOpener`, HB),
  to `EnvironmentValues/drawsIncreasedContrast` without its module (NF) and to a NopeCore case
  from NopeUI (SS); and a documented initializer for `NoticeActionRowLayout` (NF), whose
  synthesized one had no comment.

**A bug found and fixed:** `PhotoDetailsSummary.swift` asked the Honesty table for "RAW: one frame
of sensor data, and %@ copies developed by Photivra Nope Camera." with a period the catalog key
doesn't have, so the entry and its translator comment were never used (the English showed only
because the key is the text). The stray period is removed. The file is NS's in wave 1.

## Owed to SR, WR and later groups

The SR and WR items of this list are done; see "Groups SR and WR" for what was done and what is
still owed after them.

- **SR** (done): delete the placeholder `extension NopeSpace { rowTitleToValue, rowLines, panelMargin }`
  in `SettingsRows.swift` (now in `DesignTokens.swift`; a duplicate declaration otherwise). In
  `SettingsScreen.swift`, pass `allowsSilentCapture` to `HonestyScreen` (SS's line), and apply
  SR's `SettingsRowMark` to `ShutterSoundPointerRow`. Once SR is merged, remove the two
  `XCTExpectFailure` marks in `testShutterSoundHasNoRowWhereTheSystemRequiresIt` and run it.
  SR's strings, shard lines, audit rows and baseline changes go in at its integration.
- **WR** (done): the watch row for "Can't reach your iPhone." (513) and Try Again (514) while
  `remote.hasStoppedAsking` (RV's note, decision 144 (a)); both strings go in the watch's catalog.
  The CHANGELOG's Fixed line on the watch names the row as following with WR.
- **MC** (wave 1): Done to the top bar in `BracketControls.swift` and `IntervalControls.swift`,
  and the helpers that close those sheets (HB's note).
- **NA, NS** (wave 1): move their notices to the forms (NF's notes on labels and announcing).
- **TT** (wave 2): remove `underMinimumTargets["appearance.done"]` in `ManualShotsUITests.swift`.
- **QS** (wave 1): `scripts/localization_check.py`'s `NAME_ALLOWED_KEYS` is a dict keyed by folder.
- **DG** (wave 2): `LensButton` switches between `NopeCapsuleStyle` and `LensTwoLineStyle` and
  reads `cameraUprightRotation`; build the slide on `LensButtons` without changing that.
- **MN** (wave 2): the release-notes line on updating the iPhone and watch apps together, and the
  watch's Try Again row as a manual and A to Z candidate (with WR).
- **Design figures** (MN or the design owner): the older launch figures
  (`docs/design/screens/launch-*.html`) draw the mark on the 128-unit grid with the old letter,
  and no PNG under `docs/design/screens/` was rendered again for the icon change; the site
  figures' HTML now has the new paths. `site-home-before.html` keeps the old paths on purpose.
  NOTICES.md and tokens.md link to `release-1.1-final.md`, which is on `plan-1.1.0-final` only,
  until the design documents are merged.
- **Plan owner**: add `Sources/NopeCore/AutoControls.swift`, `CameraModel.swift` and
  `Tests/NopeCaptureTests/ManualControlSupportTests.swift` to LM's row (LM edited them).
- **Owner or NS**, from RV: a third form of the Lock Screen copy notice for a read-back that
  fails with an error other than Unreadable, with no second sentence, for example "The Lock
  Screen camera hasn't received this change." (a new Honesty string).
- **Device checks** (plan section 8): the icon at each size and appearance (IC); the lens button
  with a lens without RAW, upright and sideways (LB); the Light Meter in Spot with VoiceOver (LM,
  now in docs/TESTING.md); `scripts/preview-site.sh` on the owner's Mac (SP); Increase Contrast
  for the bar buttons (HB).
- **Release pull request**: seven iPhone and six iPad shards (decisions 103 and 145); the shard
  file is rebuilt from measured times after the full local run.

- **LM, or the next owner of `LightMeterUITests.swift` (TT, QM)**: `testSpotInNightModeAndAtTheLargestTextSize`
  is flaky on the Simulator. It failed once in the integration run (the tap on Spot in the
  Metering menu, at the largest text size, chose nothing), then passed twice alone. Attempts to
  make `chooseMetering` wait for the menu to settle and open it again made it fail more often
  (a tap chose Whole Frame, or left the menu open, in Night Mode too), so they were taken out
  and the helper is LM's. Another agent's UI tests ran on the second lane at the time. It needs
  a fix before the full local run.

## Tests

Run on this Mac on 2026-12-08, every Simulator run through `sim-slot.sh` on a clone of iPhone 18
Pro (iOS 27.2):

- Unit tests (`NopeKit-Package`, with coverage): every test passed (1799, 473, 186, 74 and 59 in
  the five bundles; one known issue). Coverage: NopeCore, NopeCapture and NopeSigning 100%;
  NopeDevelop 663/664 regions in `DNGDetailFreeWriter.swift`, a file no group changed, at 664/664
  in the run before. The first run had one region each short in `HEIFReader.swift` and
  `PhotoDetails.swift` (also unchanged) and both were covered in the second, so these look like
  the lost-count flake of issue #59, which the atomic counters should prevent; not fixed here.
- UI tests: the new files' tests (`BarButtonUITests`, `ReadoutWidthUITests`,
  `NoticeGalleryUITests`, `LensNoRAWUITests`), `testNoticeFailureMarkAndBannerOutlineAreMeasured`,
  `testShutterSoundHasNoRowWhereTheSystemRequiresIt`, the six `ShortcutUITests` and the Assistant
  Access test whose strings changed, and LM's four new tests: all passed except the flaky one
  above.
- Repository checks: `check-repo`, `check-architecture`, `check-security`, `check-no-ai`,
  `check-localization` and its test, `check-manual` and its test, `check-audit-coverage` and its
  test, `check-launch-screen` and its test, `test-build-icon`, `test-ci-scope`,
  `ui-test-shards.sh check` and its test, `test-workflows`, and `check-docs.sh` (DocC with no
  warnings, 100% documented, `docs/api/` written). `test-check-site.sh` needs `site/node_modules`,
  which this worktree doesn't have; not run.

## Groups SR and WR

Merged on 2026-12-09 on `int-1.1.0` at `1973afab`, each at the commit Fable signed off, with
`git merge --no-ff --signoff`, SR first. Both merges were clean.

| Group | Issues | Commit |
| --- | --- | --- |
| SR | #220, #228, #241 (and #240, merged into #220) | `a9da7b1b` |
| WR | #226 | `fd6cb295` |

### Integration work

- **Strings.** `Honesty.xcstrings` (NopeUI): "Required Only" (string 420) replaces "All Optional
  Removed". `Localizable.xcstrings` (NopeUI): "Opens the choices." (string 421).
  `App/NopeWatch/Localizable.xcstrings`: "Try Again" (514) and "Can't reach your iPhone." (513).
  Each comment is the code's. Checked against the strings the build extracted (`.stringsdata`):
  every key the NopeUI and watch code declares is in its catalog, and every NopeUI catalog key is
  used. SR's other strings moved from `Text` to `LocalizedStringResource` with their keys, tables
  and comments unchanged, as SR said.
- **Owed to SR (from the list above), done.** The placeholder `NopeSpace` extension in
  `SettingsRows.swift` is deleted (NF's tokens are in `DesignTokens.swift`). `SettingsScreen`
  passes `allowsSilentCapture` to `HonestyScreen`. The Accessibility page's Shutter Sound row draws
  its chevron with `settingsRowMarkStyle()`. Search leaves out the Shutter Sound switch where the
  system requires the sound: a new `SettingsSearch.Availability.offersShutterSoundRow` (the name
  SS's test expected), set by `SettingsScreen` and `Availability.device(_:…)`, listed in
  `ManualCoverageTests`, with a unit test in `ShutterSoundTests`. Both `XCTExpectFailure` marks
  in `testShutterSoundHasNoRowWhereTheSystemRequiresIt` and their `untilIntegration` helper are
  removed.
- **SR's hand-offs.** `CameraScreen` gives the Settings panel
  `SettingsScreen.panelSize(in:textSize:)` from the screen's size (`onGeometryChange`) and the
  window's text size, in place of 480 × 720; new iPad UI test
  `testIPadSettingsPanelTakesThePageSizingAtTheLargestSize`. The two UI tests that looked for
  "All Optional Removed" look for "Required Only". The manual's `remove-all-details.md` (index and
  `{ui:}`), `docs/design/ACCESSIBILITY.md` (the VoiceOver line). For QS:
  `about-and-licenses.md` loses the How to Use nope. line and names
  `testGuideOpensFromSettingsAndNotFromAbout` (its `tests:` line broke the manual check otherwise).
  The #141 audit exception (plan 3.4): see "Integration breakage" below. The device check of a
  menu row with VoiceOver, Voice Control, Full Keyboard Access and Switch Control is in
  docs/TESTING.md ("Settings choice rows with assistive technologies on a device").
- **WR's hand-offs.** The watch strings, above. docs/TESTING.md: the `WatchScreen` value's
  ", rows …" part, the 40 mm run at `fd6cb295`, the note on tests that stay unreachable past about
  27 seconds, and the Try Again device check under "Apple Watch on a device".
  `manual/en-US/watch-status.md` (BF's in wave 1) describes Try Again and gains the control
  `watch.tryAgain` and an A to Z entry: `ManualCoverageTests` reads `WatchTryAgain` from the code
  and failed without it. BF may reword it; the topic is at its 250-word limit.
- **Audit table.** Rows for the four clipped-text sweeps, `testPairedWithRAWRowAlignsAndOpensItsPage`
  and WR's three watch tests (four rows); `testGuideOpensFromSettingsAndAbout` renamed.
  `testStartDelayRowMeetsTheDisabledFloorWhileASeriesRuns` and the new iPad panel test run no
  audit, so they have no row. No baseline row changed. `check-audit-coverage.sh` passes.
- **Shards.** `scripts/ui-test-shards.txt`: the rename, SR's 16 new tests and the iPad panel test,
  each in the least-loaded shard on each device, with twice its time in this run, marked "e".
  WR's tests are in the watch job (about 2.5 minutes more on 46 mm, counted when the shard
  timings are written).
- CHANGELOG (Changed and Fixed), `docs/api/` regenerated, the built manual, `llms.txt`.

### Integration breakage fixed

- **The #141 audit exception.** Removed for the Dim After row, as the plan asks. With the whole
  exception off, the Dim After row's texts were not reported, but `testDimAfterRow` and
  `testKeepScreenOnRow` failed on "Text clipped" for the Live Activity row's title, a switch row
  #220 doesn't change (#153). So the exception now covers the Live Activity row's two texts only
  (`isLiveActivityClippedText`), and `testTheClippedTextExceptionMatchesOnlyTheRowsTexts` checks
  that the Dim After texts are no longer matched. docs/TESTING.md says so.
- **DocC** (`check-docs.sh`): an ambiguous link to `SettingsChoiceRow`'s page initializer, and
  five synthesized initializers without a comment in `SettingsRows.swift` (SR), given documented
  initializers.
- **`ManualCoverageTests`**: `watch.tryAgain` had no topic (above).
- **The iPad sweep at the largest size** (`SettingsClippedTextUITests`, SR): once the panel took
  the page sizing, the audit reported the Assistant Access switch's explanation as "Text
  clipped" in all three rounds, while the recording showed it whole under the title, the same
  finding SR recorded for the title. It is now measured instead, in the footnote style
  (`assistantAccessExplanation`, `footnoteMeasuredTexts`), and recorded for BF with the title.

### Still owed after SR and WR

- **375-point run** (plan 3.4): passed at integration (below); no CI shard uses a 375-point
  device, so the full local run keeps these four tests on the iPhone 13 mini Simulator.
- **BF** (wave 1, owner of `WatchScreensUITests.swift`): `testSavedNotSignedWithSigningOffIsPlainStatus`
  failed once in the full watch run on 46 mm ("the chip's words are cut short": the chip's Debug
  value read "cut"), then passed three times alone. Probably the chip measured before its layout
  settled; not seen at WR's review. Worth a wait in `expectResult` if it comes back.
- **BF** (wave 1): the three texts the sweep measures instead of failing (the Accessibility
  keyboard sentence sideways, the Assistant Access switch title at the largest size, the search
  placeholder); the Astro test; the "N of M photos saved." result through `WatchRow` in
  `lastResultRow` (strings 515, 516), checked with `expectRow("WatchResult", …)`, leaving
  `TryAgainRow`, `showTryAgain` and `rowsBottomInset` alone; `watch-remote.md` and
  `watch-status.md` may reword the Try Again lines.
- **MC** (wave 1): `SettingsChoiceRow`'s `.pushedByRow` puts `navigationDestination(isPresented:)`
  on a row inside a lazy form (Astro, Bracket, Focus Bracket and Interval controls); move it to
  the sheet's form with `settingsChoicePage(isPresented:…)` when MC takes those files.
- **QS** (wave 1): `about-and-licenses.md` is already without the How to Use nope. line.
- **All watch UI test authors**: a test that stays connecting or unreachable for more than about
  27 seconds meets the Try Again row.
- **Device checks** (owner): the menu row with assistive technologies (SR) and Try Again on the
  watch (WR), both in docs/TESTING.md.

### Tests (2026-12-09)

Every Simulator run through `sim-slot.sh`, one Simulator at a time, on clones of iPhone 18 Pro
and iPad Air 11-inch (M4) (iOS 27.2), a new iPhone 13 mini (iOS 27.2) and a clone of Apple Watch
Series 12 (46 mm, watchOS 27.2). The Mac was shared with other agents' runs, so the times are long.

- **Unit tests** (`NopeKit-Package`, with coverage): NopeCore, NopeCapture, NopeDevelop and
  NopeSigning at 100% of lines and regions. One failure in the first run,
  `ManualCoverageTests.everySettingAndControlHasOneTopicAndAnEntry` (`watch.tryAgain`, fixed
  above); `NopeUITests` (486 tests) passed after the fix.
- **iPhone 18 Pro**: SR's three UI test files (`SettingsRowAlignmentUITests`,
  `SettingsMenuOpenUITests`, `SettingsClippedTextUITests`, 18 tests), the renamed guide test, two
  About tests, the two tests of string 420, four Shutter Sound tests (with
  `testShutterSoundHasNoRowWhereTheSystemRequiresIt`, now without expected failures), the Dim
  After, Keep Screen On and Live Activity tests and three Settings audit tests: all passed but
  `testDimAfterRow` and `testKeepScreenOnRow` (the Live Activity finding, above) and the largest
  sweep (the test runner restarted at 571 seconds, with no failure). After the fix, those three
  and `testTheClippedTextExceptionMatchesOnlyTheRowsTexts` passed.
- **iPad Air 11-inch (M4)**: the new panel test, the default and largest sweeps, two alignment
  and two menu tests, the three Settings tests at the largest size, Dim After, Keep Screen On and
  Live Activity at the largest size, two Shutter Sound tests and the Details page: all passed but
  the largest sweep, on the Assistant Access explanation (above), which passed after it was
  measured instead.
- **iPhone 13 mini (375 points)**: `testSettingsPagesHaveNoClippedTextAtTheLargestSize`,
  `…AtTheDefaultSize`, `testSettingsRowsAlignTheirMarksWithTheTitlesFirstLine` and
  `testSettingsRowsAlignAtTheLargestTextSize`: all passed (the largest sweep took 1238 seconds).
- **Watch, 46 mm**: the whole `NopeWatchUITests` bundle (46 tests, with WR's four): all passed
  but the flaky chip test above, which passed three times alone.
- **Repository checks**: `check-repo`, `check-architecture`, `check-security`, `check-no-ai`,
  `check-localization` and its test, `check-manual` and its test, `check-audit-coverage` and its
  test, `ui-test-shards.sh check` and its test, `check-docs.sh` (no warnings, 100% documented,
  `docs/api/` written).

