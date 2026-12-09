# Group BF: bugs found while building 1.1.0 (plan 3.31)

Branch `n110f-BF`, from `1973afab` (wave 0 integrated, without WR). Plan
`docs/plans/1.1.0-final.md` on `plan-1.1.0-final`, section 3.31, wave 1 group BF. The first
commit, `efd29c04`, holds items 1 to 5; the second fixes the review's findings (the run-all-tests
test, the strings, these notes).

## Item 1: a bracket saved in part (strings 515, 516)

Built as design 29 asks: `WatchResult.savedSome(saved:total:)` keeps both numbers from
`ShortcutOutcome.savedSome`, the watch shows the warning mark, "3 of 5 photos saved." and, as the
Last Photo sheet's line, "Your iPhone shows why the others weren't.", the warning haptic and no
signing line. VoiceOver reads both sentences as one result. The protocol stays 2; an older watch
can't decode the case and shows "not understood". The simulated phone answers 3 of 5 (scenario
`savedSome`). The words are true for a bracket, a burst and a focus bracket, the three series
that can end as `savedSome`.

**Pending, waits for WR** (signed off on `n110f-WR` at `fd6cb295`, not merged into BF's base):

- the second line, string 516, drawn in the remote's result row (`RemoteShutterView.swift`,
  WR's row of design 9), without changing the row;
- `testAPartSavedBracketSaysHowManyWereSaved` at the largest text size too, inside WR's row,
  with the audit, and a row for it in the audit coverage table (`docs/TESTING.md`). Today it runs
  at the default size only.

Whoever integrates wave 1 after WR, or BF in a later round, does both.

The manual's `watch-remote.md` and `watch-status.md` name the result. Three sentences of
`watch-remote.md` and `watch-status.md` that aren't about it were shortened so `watch-remote.md`
stays under the manual's 250-word limit for a topic (`scripts/check-manual.sh`); their meaning is
unchanged. `manual.json` is rebuilt from them.

## Item 2: the store page tool's empty text

An empty text has no lines (`LineDifference.lines`, `StoreText.swift`). Tests for the four empty
cases and the old lines left after the new text is used up (the `j == b.count` guard); the
tool's 28 tests pass.

## Item 3: one "Settings" with Q open on iPad. Handoff to MC

The fix is MC's: the line is in `Sources/NopeUI/CameraReadyView.swift`, wave 1 MC's file, the
`.accessibilityLabel` of the camera's gear button (at `1973afab`, about line 1742), which today
names the gear "App Settings" while Q's Settings row is shown beside it (`isNamedApart`).

What the design asks (3.31, item 3): while Q is open, the camera's own Settings button is not
offered to assistive technologies at all (hidden from VoiceOver, Voice Control and Full Keyboard
Access, for example with `.accessibilityHidden(isNamedApart)`), and Q's row keeps the name
"Settings". Q's tiles, rows and behavior don't change. The "App Settings" string then goes from
NopeUI's catalog if nothing else uses it.

`testQuickMenuOpenNamesOneControlSettings` (`QuickMenuUITests.swift`) already accepts either
state: with Q open, on iPhone and iPad, it counts every element that isn't text named "Settings",
wants exactly one, checks it is Q's row and opens Settings from it; with Q closed on iPad it
checks the gear is back as "Settings". It passes before and after MC's change, so MC can land the
line without changing the test.

Device check (plan, section 8): Voice Control on iPad with Q open, "Tap Settings" opens Settings
with no numbers.

## Item 4: Dynamic Type on the light-press sentence

The sentence no longer exists: it belonged to Half-Press, removed from 1.1.0 (`2e47db13`,
`notes-1.1/F.md`, `FX2.md`), and never merged. The Accessibility page's test,
`testTheAccessibilityPageExplainsTheFade`, already audits with Dynamic Type at the default size
(its audit sets aside only contrast after a scroll) and passes. The note of F's item 4 is closed.

## Item 5: the two notes

- **Watch interval end reasons** (`notes-1.1/IV.md`): the watch shows no interval count of its
  own. Its result is the last photo's result; the Live Activity, which the watch's Smart Stack
  shows, already names missed photos and the battery and storage ends. Nothing to change.
- **Help, Command-?** (`notes-1.1/ML.md`; the owner confirmed it stays in 1.1.0): built in
  `Sources/NopeUI/CameraCommands.swift` and `CameraScreen.swift`. "Photivra Nope Camera Help"
  (string R30) replaces the system Help menu's item and opens Help's home page in Settings; in the
  Lock Screen camera, which has no Help, it does nothing. Command-? belongs to the system Help
  menu on iPadOS: in the iOS 27.2 iPad Simulator it opens that menu with its search field and the
  app's command under it, and an app shortcut of Command-? was never delivered to the command, so
  the command has no shortcut of its own. A `@FocusedValue` in `CameraCommands` stopped every
  command firing (Space included), so the screen follows a shared `HelpMenuRequest`; the app has
  one scene. Neither file is in BF's list, but item 5 names `CameraCommands.swift`, no other
  wave 1 group lists either file, and no other `n110f` branch touches them.
- The command stays in the Lock Screen camera's Help menu and does nothing there. Hiding or
  disabling it there would need the commands to know the scene's `offersHelp`, which
  `@FocusedValue` couldn't give (above); left as is, and named here as a small rough edge.

## Strings

- Watch catalog (`App/NopeWatch/Localizable.xcstrings`): 515, "%lld of %lld photos saved.",
  with English plural variations on the photos planned (one, other); 516, "Your iPhone shows why
  the others weren't."; and "%@ %@", the VoiceOver joining of the result's two sentences, the same
  pattern as the last result's name.
- NopeUI catalog: R30, "Photivra Nope Camera Help".

## Other repository changes

- `scripts/test-run-all-tests.sh` passes whether or not c2patool and exiftool are installed: its
  runs see a PATH without them (each PATH folder that holds one is replaced by a folder of links
  to everything else in it), and a new case puts stand-in validators first on PATH and checks that
  file-compat needs the unit tests' fixtures, then runs `check-file-compat.sh --require
  "c2patool exiftool"` on them and isn't skipped. `run-all-tests.sh` is unchanged.
- `scripts/ui-test-shards.txt`: the two Help menu tests, in the least-loaded shard on each device,
  with twice their local iPad time as the estimate (they skip on iPhone); `docs/TESTING.md`'s audit coverage table: rows for the Help menu's audit and the
  part-saved watch result.

## Tests run (second round)

On clones of iPhone 18 Pro, iPad Air 13-inch (M4) and Apple Watch Series 12 (46mm), iOS and
watchOS 27.2: WatchTests, IntentContentTests, WatchBurstTests and WatchRetryTests (90 pass);
testCommandQuestionMarkOpensHelp, testTheHelpMenuOpensNothingInTheLockScreenCamera and
testQuickMenuOpenNamesOneControlSettings on iPad; testAPartSavedBracketSaysHowManyWereSaved and
testAPhotoNotSavedPointsToThePhone on the watch. The store page tool's 28 tests,
`test-run-all-tests.sh` (with the validators installed, and with a PATH without them), and every
repo-checks command pass.

## Checks for a real device

- Plan section 8: a bracket taken from the watch with the iPhone's storage nearly full (or
  another way to save only part of it): the watch says how many were saved. Otherwise the
  simulated phone's run stands as the check.
- Voice Control on iPad with Q open: "Tap Settings" opens Settings without numbers (after MC's
  line).
- iPad with a hardware keyboard: Command-? opens the Help menu with "Photivra Nope Camera Help";
  choosing it opens Help. Also with another sheet over the camera (Help is then asked for under
  that sheet), to see that nothing is left in a bad state.
