# Integration of wave 1, final 1.1.0 build

Branch `int-1.1.0`, from `47c05b0a` (wave 0 with SR and WR, reviewed). Plan
`docs/plans/1.1.0-final.md` on `plan-1.1.0-final`, sections 5.1, 5.3 and 5.5, step 1. Group EA
(#207) is still in review and is merged later, with its own integration; nothing here waits for
it.

## Merged

Each group at the commit Fable signed off, with `git merge --no-ff --signoff`, in this order:

| Group | Issues | Commit |
| --- | --- | --- |
| NA | #221, part 2 | `c9877717` |
| BF | plan 3.31 | `232fa0f6` |
| QS | #237 | `7e9244df` |
| MC | #224, #225 | `64f94678` |
| VW | #222, #217 | `712ca313` |
| NS | #221, part 3 | `be408a8b` |

NA and BF branched from `1973afab` (before SR and WR), the other four from `47c05b0a`. One
conflict, no owner decision needed:

- `llms.txt` (BF and the wave 0 integration): both lines kept. `manual/en-US/watch-status.md`
  merged cleanly but came to 263 words with WR's Try Again and BF's part-saved result, over the
  250-word limit of a topic; four sentences are shorter with the same facts (in the merge commit).

NS's first hand-off is in its merge commit, as NS asked: `NopeForm` and `NopeList`
(`NightModeRows.swift`) put `LockScreenCopyNoticeSection()` first, inside the group that takes the
night mode row background, and mark the list with `LockScreenCopyNoticeList()`.

## Strings

Checked against the strings the build extracts (`.stringsdata` of NopeUI and NopeWatch): every key
the code declares is in its catalog with the code's comment, and every catalog key is used, but
two kept on purpose: "Dismiss" (the manual's `{ui:Dismiss}`, as NA asked) and "Bracketing"
(unused before this wave too).

- **Localizable** (NopeUI): QS's 500 to 505 and "Search keywords: Quick Start"; MC's mode card,
  Timer card and sheet strings (440 to 449, "Photo after %@", "Press the shutter to start.",
  "Timer Settings", the two sheets' titles and headers, the Self-Timer footer, the Burst sheet's
  two-line choice `%@\n%@`); VW's "Viewer facts: Details" (430) and its hint (431); NA's "Photos
  Couldn't Be Opened" (411). Removed: How to Use nope., the card's How to use nope., The quick
  tour and their keywords (QS); Burst Speed (MC, once the manual no longer names it); the old
  banner sentences and their "Reason:" clauses, "The photo wasn't taken. Try again." (NA); "Lock
  Screen copy notice, VoiceOver: %@" (NS); "App Settings" (the gear is now hidden while Q is
  open, below). The comments of the strings whose code comment changed in this wave follow the
  code (the guide's pages, the burst speeds, the battery lines, "Photo Not Saved" and others).
- **Honesty** (NopeUI): NA's 400 to 410, with 403 ("%lld of %lld Photos Not Saved") in English
  plural variants on the second number, as the design asks; NS's 412 to 415 and the title "Lock
  Screen Camera Not Updated". Removed: NA's old "Not saved: …" line and its reason, the old
  "%lld of %lld photos were not saved: %@", "Assistant card: Close" and the caption "Siri or
  Shortcuts"; NS's four old notice sentences. "Siri or Shortcuts. %@" takes NA's new comment.
- **Watch** (`App/NopeWatch/Localizable.xcstrings`): BF's 515, 516 and the VoiceOver joining were
  already in BF's branch.
- A key whose text differs from its key (a `defaultValue`) needs its English value in the catalog,
  or the app shows the key: "Mode card: Stop", "Mode card: Cancel", the four sheet keys, "Viewer
  facts: Details" and QS's keywords have it. Found by the unit tests (`DriveCardsTests`,
  `GuideTests`, `PhotoViewerTests`) on the first run. `%@\n%@` has no extraction state, as the
  other keys made only of placeholders: with one, the build stops on "Unable to derive a symbol
  name".

`scripts/check-localization.sh` passes.

## Hand-offs applied

- **NA**: the camera's banner gets `maxHeight` over the picture at accessibility sizes (half the
  picture's measured height; none in the scrolling layout, where it sits above the picture; removed
  after Fable's review, below, since accessibility sizes always use the scrolling layout);
  `photo-not-saved.md` and `camera-access.md` name the new banners; `NOTICES.md` is current.
  The review of `NoticeActionRowLayout` (NF), the Honesty review of the plural title and "Try
  again." after a stopped bracket, and About Close-Up Focus under the hint (an accessory slot on
  `NoticeHint`, or a decision) are open for the reviewers below.
- **NA's recheck after SR**: SR and NA both changed `AssistantAccessSettingsView.swift` (Ask First;
  the hint and the card) and `FocusAids.swift` (the Fast Shutter picker; the hints). Both merged
  cleanly and build; no test of either group names a string the other removed (the removed keys
  were searched for in the UI and unit tests); the Assistant Access and focus aids UI tests are in
  the run below.
- **BF**: string 516 is the third line of the watch's Last photo row at the largest sizes
  (`RemoteShutterView.swift`, from `WatchResultPresentation.lines`; the row itself is WR's,
  unchanged), with `testAPartSavedBracketsRowAtTheLargestTextSize` (three lines, the audit) and its
  audit row. To MC: the camera's gear is hidden from assistive technologies while Q is open
  (`SettingsButton(isHiddenForQuickMenu:)`) instead of being named "App Settings". On the iPad
  Simulator `accessibilityHidden(_:)` alone, on the button, its label or the column's container,
  left the button in the tree XCTest reads (two elements named Settings), as the camera's rows
  under Q's panel were before; `HiddenFromAssistiveTechnologies` replaces its accessibility with a
  clear view's, which has none, and the button still takes a tap;
  `testQuickMenuOpenNamesOneControlSettings` asserts that no App Settings button exists and that
  one button has "Settings" in its name. `CameraModelFocusBracketTests` still expected the
  part-saved bracket to be "not saved" on the watch (BF's bug); it now expects `savedSome`.
- **QS**: the old name in comments (`GuideCard`, `GuideInvitation`, `SettingsScreen`,
  `AboutScreen`, `CameraReadyView`, `NopeApp`, two test files) and in `AboutBuildUITests` and
  `NopeAppUITests`; `PRIVACY.md`, `SECURITY_AUDIT.md` and `TESTING.md` say Quick Start; the shard
  renames and two new tests; the guide's audit rows "of 9", page 9's four rows, and the baseline's
  "of 8" rows and the Quick Start row renamed with them (the same states, now with nine pages).
  The `docs/design/screens/guide-*` figures still show seven pages and the old name: open for MN or
  the design owner, with the store's release notes.
- **MC**: iPad branches in `CameraShellUITests` (the countdown) and `FocusBracketUITests`, and in
  `BracketUITests.testBracketSavedCardAndViewerChip`, which failed on iPad the same way; the
  timer test and `chooseDrive("Timer: 10s")` close the Self-Timer sheet with Done (they chose from
  the old menu); the manual's `screens: sheet.selfTimer` and `sheet.burst`, and `burst.md` and
  `self-timer.md` describe the sheets; `BURST.md`; `NopeSize.modeCardBar` (4) in
  `DesignTokens.swift` and `tokens.md`, used by `ModeCardMetrics.barHeight`; BUILD-SPEC 3.5's Astro
  limits; the audit rows of MC's eight tests and the rename of `testBurstSpeedMenu` (the table, the
  iOS 26 note and the on-demand example). `AppearanceMeasuredUITests`: Stop is found by its name
  "Stop Interval" and measured filled in every theme, Standard included, at 7:1, and a new
  `testTheFilledStopIsMeasuredInNightMode` at 4.5:1.
- **MC's sheets close when the mode changes elsewhere** (a bug found while building): an
  `onChange` of the selected mode word in `CameraReadyView` closes the Self-Timer sheet when the
  mode is no longer Timer and the Burst sheet when it is no longer Burst, as Bracket Settings
  closes. The UI test hook `-NopeSimulatedDriveChange` (`SimulatedDriveChange.swift`, Debug only)
  sets Single each time the test posts its notification, as Siri, Shortcuts or a preset would;
  `testOptionsSheetsCloseWhenTheModeChangesElsewhere` opens each sheet and checks it closes.
- **VW**: the viewer's row in `TESTING.md`'s scenario table and the viewer's audit rows (row,
  column, released preview and scrolling layouts; XL and XXXL sideways scroll above Close).
- **NS**: hand-off 2, `testLockScreenNoticeLearnMore` checks Learn More in one row with Try Again,
  after it (it checked the old order); 3, `NoticeCard` aligns its mark with the words' top edge
  while they scroll (a scroll view has no baseline, so the mark went to the actions row); 5,
  `TESTING.md` records the whole window height allowed in landscape at the largest size; 7, Save
  Preset and Rename Preset leave the card out (`withoutLockScreenCopyCard()`): it would sit above
  the focused name field measured against the Presets page, and shows again on Presets; 8,
  `ShareText.failure` had no caller and is removed (`ShareNoticeText.failure` is the one). Hand-off
  6 (the card on a page without a list in the dark Standard appearance is drawn on the page's
  black, without an outline) is handed to TR, which owns `DesignTokens.swift` in wave 2 and can
  give it the grouped row's token.
- **Owed from INT-W0**: the stale Done comments in `BracketControls.swift` and
  `IntervalControls.swift` went with MC's move of Done to the top bar, and the CHANGELOG line now
  says every sheet; `CameraModel+Drive.swift`'s in-flight failure is tested with a different
  error on the request in flight, so the test fails if the first failure is not kept
  (`PacedBackend(errors:)`); `PhotoDetailsSummaryCatalogTests` checks that the summary's three
  Honesty keys are entries of the catalog.
- `SettingsChoiceRow`'s `.pushedByRow` (INT-W0, for MC) is still on a row inside the lazy forms of
  Astro, Bracket and Focus Bracket; MC didn't take it. It is open for the integrated-branch review.
- **Shared files**: the shard file (the renames, 18 new tests, estimates marked "e"), the audit
  table and baseline (the baseline's "burst speed menu open" row is replaced by the Burst sheet's
  rows: the menu no longer exists), CHANGELOG, `llms.txt`, `docs/api/` (four documented
  initializers that DocC asked for), the built manual.

## Tests

Run on this Mac on 2026-12-09, every Simulator run through `sim-slot.sh`, one Simulator per lane,
on clones of iPhone 18 Pro, iPad Air 11-inch (M4) (iOS 27.2) and Apple Watch Series 12 (46 mm,
watchOS 27.2). Other agents' runs shared the Mac.

- **Unit tests** (`NopeKit-Package`, with coverage): every test passed (514, 59, 74, 1802 and 186
  in the five bundles; one known issue), after the catalog values above; the first run failed on
  them. NopeCore, NopeCapture, NopeDevelop and NopeSigning at 100% of lines and regions. The store
  page tool's 28 tests pass.
- **UI tests, iPhone 18 Pro**: 238 tests, every test of the files the six groups added or rewrote
  and every changed test or test that calls a changed helper in the others (9 iPad-only tests
  skip): all passed but `testAskEachTimeOffersBothWithNeitherChosen`, whose audit reported the
  share step's random file name ("GAMN72CA.dng, GAMN72CA.heic") as clipped text once; it passed
  when run again, with another random name. No group changed that row (`DetailRow`); the random
  name's width is the likely cause, recorded for the full run.
- **UI tests, iPad Air 11-inch (M4)**: the same 238: all passed but three. Fixed and passed again:
  `testBracketSavedCardAndViewerChip` (the switch is set aside on iPad) and
  `testQuickMenuOpenNamesOneControlSettings` (the gear, above), with the whole of
  `QuickMenuUITests` and `HelpMenuUITests` run again after the change. `testLockScreenNoticeLearnMore`
  failed once on the audit's contrast finding on the Help topic's summary over the sheet, then
  passed alone; recorded for the full run.
- **Watch, 46 mm**: the new largest-size part-saved row, BF's part-saved test and WR's two row
  tests at the largest size: all passed.
- **Repository checks**: `check-repo`, `check-architecture`, `check-security`, `check-no-ai`,
  `check-localization` and its test, `check-manual` and its test, `check-audit-coverage` and its
  test, `ui-test-shards.sh check` and its test, `test-ci-scope`, `test-check-repo`, and
  `check-docs.sh` (no warnings, 100% documented, `docs/api/` written).

## Fable's review at `1f2eeec5`, fixed

Fable did not sign off at `1f2eeec5`. Each blocking finding, with its cause and its test:

- **`testAskEachTimeOffersBothWithNeitherChosen`, "Text clipped" on the random file name.** Not
  timing: the audit already settles the screen and judges a finding only when three audits
  report it. A Debug-only `-NopeSimulatedShareName <name>` (`CameraModel.makesShareName`, with a
  unit test in `HeldFilesTests`) gave each run a chosen name. On the iPhone 18 Pro Simulator
  (iOS 27.2) "KHDSGXUT.dng, KHDSGXUT.heic" (258 points) and "GAMN72CA.dng, GAMN72CA.heic"
  (261.3) were reported every time, settled, while "2HDSGXUT", "KHDSGXU2", "KKKKKKKK",
  "GGGGGGGG", "AAAAAAAA", "HHHHHHHH", "MMMMMMMM", "WWWWWWWW", "22222222" and two nine-letter
  names never were; the screenshots show the reported names whole. A frame of the row's width
  or padding on the value didn't change the text's own frame or the finding, so `DetailRow` is
  unchanged. Unchanged, the test passed 12 runs in a row with random names here (the failure is
  about one run in seven). The text is now measured instead (`measuredFileName`: inside the row,
  laid out at its own width with room to spare) and only that text's "Text clipped" finding is
  set aside (`measuredTexts`); the test uses "KHDSGXUT", so the measurement runs every time, and
  `testWithoutOptionalDetailsShowsTheSummaryAndSharesTheCopy` (also measured) keeps a random name.
  Result: the Ask Each Time test passed 10 of 10 runs and the summary test 5 of 5 on iPhone.
- **`testLockScreenNoticeLearnMore` on iPad.** Reproduced: it failed in a run of the Lock Screen
  copy tests before it (the order of the full run) and passed alone. The log shows the cause: the
  audit reported every text of the topic (title, body and headings, measured 18.43:1 and set
  aside), the iPad's contrast finding with no visible cause, and the summary, the one text in the
  secondary color, measured 4.52:1, under the 7:1 that sets a finding aside. On iPad a contrast
  finding on `help.topic.summary` is now measured against 4.5:1 instead (`auditHelpTopic`;
  `docs/TESTING.md`); every other finding still fails, and the iPhone audit checks it. Result:
  it passed after the eleven Lock Screen copy tests and the other Help tests in one run, then
  10 of 10 runs alone, on iPad Air 11-inch (M4). The all-text finding didn't come back in those
  11 runs, so the new measurement wasn't exercised; the cause is the failing run's log above.
- **The banner's height limit over the picture.** At accessibility sizes the camera always uses
  the scrolling layout (`CameraLayout.arrangement`; `CameraLayoutTests` covers every window
  shape, the iPhone sideways included), where the banner is above the picture. The limit in
  `pictureArea` could never apply, so it is removed with `FailureBanner`'s `maxHeight`, the
  CHANGELOG line and NOTICES.md's sentence say what happens instead, and
  `testFailureBannerOnThePicture` asserts at the largest size that the layout is the scrolling
  one, the banner is above the picture, and Try Again and Dismiss are reached by scrolling
  (passed on iPhone and iPad).
- **NS hand-off 7 untested.** `testLockScreenCopyCardLeavesThePresetNamePages`: with the card
  showing, it is gone on Save Preset and on Rename Preset once the push has ended (during the
  push the Presets page is still in the tree), and back on Presets after each. No audit, so no
  audit row; shard 1 on iPhone, 4 on iPad. Its first version checked at once and
  failed on both devices for that reason; with the wait it passed 3 of 3 on iPhone and on iPad.
- **TESTING.md's guide check.** Nine pages, eight in the Lock Screen camera, page 9's reading
  order and Open Help in Voice Control (QS's owner task), "Page 9 of 9" and "page 5 of 9" in the
  prose, and no About row (#228). `GuideUITests`'s comment "7 of 8" is "7 of 9".

Small ones taken: the catalog comment of "%lld of %lld" (Quick Start, "2 of 9"); BUILD-SPEC's
"How to Use nope." rows renamed Quick Start; `-NopeSimulatedDriveChange` and
`-NopeSimulatedShareName` in TESTING.md's launch-argument table; the empty `build/run-all-tests`
removed. NS hand-off 4 said only "unchanged from the `cd45c5ff` report", and that report isn't kept
with the hand-offs, so what it asked can't be stated here: open for NS to restate.

Not taken: about 50 Localizable and 115 Honesty entries whose catalog comment differs from the
code's (none added or changed in this wave; "every key with the code's comment" above holds for
this wave's strings only). Open for a pass before the Honesty review.

## Still owed

- **EA** (#207): merge and integrate when signed off.
- **Reviewers**: NF, the `NoticeActionRowLayout` change; the Honesty review of NA's and NS's
  strings and BF's 515 and 516; About Close-Up Focus under the hint (NF or the owner).
- **TR** (wave 2): NS's hand-off 6, above.
- **NS**: hand-off 4, to restate (above).
- **MN** (wave 2): the guide figures and the release notes for Quick Start, the mode cards' sheets
  and the notices; `watch-status.md` and `photo-not-saved.md` are at the word limit.
- **Integrated-branch review**: `.pushedByRow` in lazy forms (above).
- **Device checks**: the groups' device checks, collected in the integration report.
