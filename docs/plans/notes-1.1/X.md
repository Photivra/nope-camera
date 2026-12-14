# Group X: shorter UI test shards (#157)

Branch `n110-X`, from `int-1.1.0` at `cdd3ee69`. Plan: [1.1.0.md](../1.1.0.md), 3.32, 5.11 (row X) and section 6; design: [release-1.1.md](../../design/release-1.1.md), 22.1.

## What changed, in the plan's order (one commit each)

1. **R14's tables** in `docs/TESTING.md`, "Where the UI test time went in 1.0.0 (R14)": each UI job's runner-minutes, test runs and test-minutes, the share of time by kind, and the 20 slowest tests on each device, from the job logs of build run 45682177201 (1,068 runner-minutes; 420 and 425 test-minutes on iPhone and iPad).
2. **X1, waits:** `XCUIElement.appears(timeout:)` in `UITestSupport.swift` checks `exists` at once, then polls every 0.2 s on the monotonic clock; it replaces all 1,249 `waitForExistence(timeout:)` calls in `App/NopeAppUITests`, with the same timeouts. `waitForNonExistence` and `tapIfStillThere` are unchanged. The watch tests keep `waitForExistence`.
3. **X2, settle:** `settle()` waits until two screenshots half a second apart are equal, at most 3 s (the old fixed wait).
4. **The coverage table and its check:** `docs/TESTING.md`, "Audit coverage" (1,204 rows as first written, from the tests as they were; no test changed), `scripts/audit-coverage-baseline.txt` (1,158 distinct states), `scripts/check-audit-coverage.sh` (the four rules of 22.1, audit helpers found by call graph per test folder), `scripts/test-check-audit-coverage.sh` (17 cases).
5. **X5, each state once:** 41 states audited the same way by more than one test; 44 audits removed (table rows), one test keeps each. The check is in `repo-checks.yml` (one step), and `scripts/run-all-tests.sh` runs it from there (it runs every `repo-checks` command, so no row of its own was needed).
6. **X3, Settings at launch:** `-NopeSimulatedSettingsPage <page>` and `-NopeSimulatedSettingsRow <row>` (`App/NopeApp/DebugTools/SimulatedSettingsPage.swift`). Used by the three nine-size sweeps and the Dim After, Fast Shutter and Keep Night Mode After Astro row tests.
7. **X4, fewer relaunches:** `inLightAndDark(navigationBar:_:_:)` for three Settings light/dark loops (one launch on iPhone; iPad relaunches, since its popover keeps its setting while open).
8. **X6, the shards rebalanced:** from a full local run of the suite on 2026-12-06 (the Mac shared with two other groups' runs), each time twice the local one, marked `e`; four tests that stalled in that run were timed again alone (below).

## For the integrator

- **Outside the plan's file list, made here** (no other wave 4 group has these files):
  - `App/NopeApp/NopeApp.swift`: one line in the `#if DEBUG` list, `.environment(\.settingsAtLaunch, SimulatedSettingsPage.place)`.
  - new `Sources/NopeUI/SettingsAtLaunch.swift` (the public environment value, the parsing of the two values, and the modifier that `CameraScreen.swift`'s one line applies) and new `Tests/NopeUITests/SettingsAtLaunchTests.swift`. NopeUI's internal `SettingsNavigation` can only be reached from inside NopeUI, so the one line in `CameraScreen.swift` needed a declaration there.
  - `App/NopeWatchUITests/NopeWatchUITests.swift`, `WatchScreensUITests.swift`: eleven watch audit calls (twelve audited states) removed as duplicates of the state sweeps in `WatchStatusUITests.swift` (rule 3 of the check covers the watch tests too).
- `CameraScreen.swift`: one non-string line (`.modifier(OpensSettingsAtLaunch(...))`) before the Assistant Access `onChange`; K's string edits don't touch it.
- A test that adds or changes an audit must add or change its row in the "Audit coverage" table; `scripts/check-audit-coverage.sh` fails otherwise. Groups merged after X need their audits listed.
- **Fixed here for group J's `App/NopeApp/DebugTools/ContainerScan.swift` (Debug only):** five `LeftoversUITests` failed on the int-1.1.0 base (`testNothingIsLeftAfterACanceledShare`, `…AfterAFailedSave`, `…AfterSavesInEachFormat`, `…AfterAShare`, `testTheScanFindsALeftoverAndTheNextLaunchSweepsIt`): since dc8fbcae (#134) the Lock Screen camera's copy is `LockScreenSettingsCopy`'s compressed form, and the scan read only the 1.0.0 form, so it listed `Library/com.apple.SecureCapture/AppIntentContext.data` as left behind. `holdsOnlySettings(_:)` now accepts exactly the keys `z`, `n` and `c`, or exactly `values`, decodes either with `LockScreenSettingsCopy`, and checks the keys as before; docs/TESTING.md says both forms.
- **Waits after transitions:** `appears(timeout:)` checks at once, where `waitForExistence` first checked about a second later. 13 tests now settle or wait for the state they need first: 12 that failed for want of that second in the local full run, and one more that makes the same tap (`closeTheViewer(_:)`). A test merged after X that measures or taps just after an animation should do the same.
- **Fixed here for CP's `Tests/NopeCoreTests/IdleRulesTests.swift`:** `aBlockKeepsTheCameraRunningAndItsEndRestartsTheIdleTime(kind:)` failed now and then on the base (all three kinds in one full unit run, one kind alone on a quiet slot, once in intML's run). After the block ended, `waitForSleeps` was met by a sleep already pending (the viewfinder rate's), so the clock moved on before the idle rules had seen the end. The test now waits until the rules have seen the block (`idleWasHeld`), and after its end until they have run without it and taken the end as activity (`!idleWasHeld`, `idlePause.lastActivity` at the end). `SaveQueueTests.aFailureInTheMiddleIsReportedOnceForThePhotosWaiting()` failed once under load and passed alone; not changed.
- **Fixed here for MA (Help, #190; `App/NopeAppUITests/ManualUITests.swift`):** `testHelpTopicOpenedAsFromAHelpButton` failed on iPhone on the base too, every run: the audit after scrolling reported `Text clipped` on Open Fast Shutter in Settings, measuring it at a larger text size than the row was drawn at, though the label wraps (`ManualTopicView`, `fixedSize(horizontal: false, vertical: true)`). `auditHelp` gains `measured:` (passed to `audit`'s `measuredTexts:`); the test sets aside the findings on the page's two Open … in Settings buttons (Fast Shutter, then Show Steady Hint once the first was set aside) and measures both whole at the largest text size with `assertHoldsItsWholeText` (now internal, from `IntervalOptionsUITests.swift`).
- **Fixed here for V (watch burst, #181; the owner's decision of 2026-12-06):** the phone out of reach during a burst was 162 points in 151 on 46 mm at xLarge, so it scrolled and `testALostLinkDuringABurstSaysThePhoneEndsIt` failed on the base too. That state now takes the compact fit (4-point gaps, a 44-point button) on every watch, not only the smallest (`RemoteShutterView.isCompact`); the copy is unchanged. The test asserts the fit on 41 mm and larger, at the watch's own text size and at xLarge; it passes on 46 mm (fits at both) and on 40 mm. Two cases still scroll, with every control reachable, and the owner accepted them on 2026-12-06: 40 mm at the default size (137 points in 125, the compact fit already applies there) and 46 mm at xxxLarge (153 in 151). The 40 mm run used a simulator made for it, `n110 X watch 40` (Apple Watch SE 3, 40 mm, watchOS 27.2), shut down afterward and kept.
- **For K:** `testFormatsAndPrivacySwitchesFollowTheRules` still expected Sign Each Photo's note to say "names nope." after the wave 1 integration (efc17d7e) made it "Photivra Nope Camera"; the test now expects the current text. If K changes that note, the test line in `NopeAppUITests.swift` changes with it.

## Four tests timed again alone (the review of 8a6f7ed5)

In the full local run, `testSettingsSearchFindsShowSteadyHint`, `testNightSearchFindsByKeyword`, `testPresetsSaveApplyUndoRenameAndDelete` and `testSettingsSearchPointsToCamera` passed but took up to 21 minutes on iPad, in repeated 60-second waits for XCTest's "App animations complete" notification while the keyboard's process did not answer (`kAXErrorServerNotFound`), on a Mac running three groups' tests. Alone, on slots 1 and 4, none failed or stalled:

| Test | iPhone | iPad |
|---|---|---|
| `testSettingsSearchFindsShowSteadyHint` | 22.4 s | 22.5 s |
| `testNightSearchFindsByKeyword` | 14.2 s | 17.3 s |
| `testPresetsSaveApplyUndoRenameAndDelete` | 51.1 s | 52.7 s |
| `testSettingsSearchPointsToCamera` | 14.9 s | 15.9 s |

The stalls came from the Simulator keyboard under load, not the app, so nothing changed in the tests. The shard file now gives these four, and `testHelpTopicOpenedAsFromAHelpButton` (83.3 s iPhone, 90.9 s iPad alone, with its new launch at the largest text size), twice their time alone; rebalanced from the file's times, the listed time is 111 minutes per iPhone shard (was 114) and 129 per iPad shard (was 144).

## Not done as the design words it

- The design asks that the State column say "opened by tapping" for the one test per page that still taps. Rewording those rows would take them out of the baseline, so `docs/TESTING.md`, "Shorter UI test shards", lists which tests open each page by tapping instead.

## Integration (2026-12-06)

Merged into `int-1.1.0` after group AE. Conflicts: `IdleRulesTests.swift` (the idle pause test's
wait for the stop, fixed on both sides; int-1.1.0's wait kept) and `scripts/ui-test-shards.txt`
(X's rebalance kept). Applied by the integrator:

- The owner accepted the two watch burst cases that scroll (2026-12-06); this file and
  `WatchBurstUITests.swift` say so.
- The 12 tests merged into int-1.1.0 after X's base (AE's Astro and Live Activity tests, ML's
  Learn More tests) are back in the shard list at twice their time in a local run of those tests,
  each in the shard with the least time on each device; docs/TESTING.md's table and totals match.
- Their audits are rows of the audit coverage table. `testLearnMoreAtTheLargestTextSizeAndRightToLeft`
  no longer audits: its two states are `testDeniedAndUnavailableScreens`' rows.
- `testHelpFileThatCantBeRead` failed on iPhone and iPad: since ML a Learn More link can be on the
  screen under Help, so the test now checks that the address alone is not a link.
- K's note on Sign Each Photo's test line is in [K.md](K.md), "Part 2".
- A DocC link in `SettingsAtLaunch.swift` named the module; `docs/api/` exported.
