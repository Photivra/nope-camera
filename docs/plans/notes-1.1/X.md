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
8. **X6, the shards rebalanced:** waits for a full local run on an idle Mac (the new per-test times).

## For the integrator

- **Outside the plan's file list, made here** (no other wave 4 group has these files):
  - `App/NopeApp/NopeApp.swift`: one line in the `#if DEBUG` list, `.environment(\.settingsAtLaunch, SimulatedSettingsPage.place)`.
  - new `Sources/NopeUI/SettingsAtLaunch.swift` (the public environment value, the parsing of the two values, and the modifier that `CameraScreen.swift`'s one line applies) and new `Tests/NopeUITests/SettingsAtLaunchTests.swift`. NopeUI's internal `SettingsNavigation` can only be reached from inside NopeUI, so the one line in `CameraScreen.swift` needed a declaration there.
  - `App/NopeWatchUITests/NopeWatchUITests.swift`, `WatchScreensUITests.swift`: eleven watch audit calls (twelve audited states) removed as duplicates of the state sweeps in `WatchStatusUITests.swift` (rule 3 of the check covers the watch tests too).
- `CameraScreen.swift`: one non-string line (`.modifier(OpensSettingsAtLaunch(...))`) before the Assistant Access `onChange`; K's string edits don't touch it.
- A test that adds or changes an audit must add or change its row in the "Audit coverage" table; `scripts/check-audit-coverage.sh` fails otherwise. Groups merged after X need their audits listed.
- **For group J's `App/NopeApp/DebugTools/ContainerScan.swift` (not changed here):** `LeftoversUITests` fails on the int-1.1.0 base, unrelated to X: `testNothingIsLeftAfterACanceledShare` (iPhone and iPad), `testNothingIsLeftAfterAFailedSave`, `testNothingIsLeftAfterSavesInEachFormat` and `testTheScanFindsALeftoverAndTheNextLaunchSweepsIt` in the local full run. Since dc8fbcae (#134) the Lock Screen camera's copy is `LockScreenSettingsCopy`'s compressed form, JSON with the keys `z`, `n` and `c`, but `ContainerScan.holdsOnlySettings(_:)` still accepts only the 1.0.0 form (the one key `values`), so the scan lists `Library/com.apple.SecureCapture/AppIntentContext.data` as left behind. The fix: decode the file with `JSONDecoder().decode(LockScreenSettingsCopy.self, from:)`, which reads both forms, and check the snapshot's keys as now; update the doc comment and docs/TESTING.md (line about `AppIntentContext.data`) to say both forms.
- **Waits after transitions:** `appears(timeout:)` checks at once, where `waitForExistence` first checked about a second later. Ten tests failed for want of that second in the local full run; they, and two that make the same tap, now settle first. A test merged after X that measures or taps just after an animation should do the same.
- **For K:** `testFormatsAndPrivacySwitchesFollowTheRules` still expected Sign Each Photo's note to say "names nope." after the wave 1 integration (efc17d7e) made it "Photivra Nope Camera"; the test now expects the current text. If K changes that note, the test line in `NopeAppUITests.swift` changes with it.

## Not done as the design words it

- The design asks that the State column say "opened by tapping" for the one test per page that still taps. Rewording those rows would take them out of the baseline, so `docs/TESTING.md`, "Shorter UI test shards", lists which tests open each page by tapping instead.
