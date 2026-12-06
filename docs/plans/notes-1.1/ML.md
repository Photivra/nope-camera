# Group ML: Help links, part 1 (#192)

Branch `n110-ML`, from `int-1.1.0` at `cdd3ee69`. Plan: [1.1.0.md](../1.1.0.md), 3.62, 5.4e (row ML)
and 5.9 (ML's added files); design: `docs/design/manual-1.1.md` (on `plan-1.1.0`), sections 5, 6,
20.2, 20.4, 20.7 and 20.8.

Part 1 is what doesn't wait for group K's sweep (K part 2): the shared control, the screens of
5.9's row, and the Help row's search entry. Part 2, after K part 2 is merged: the "?" on every
Settings page and on each sheet of the help map, the Learn More rows in Settings, the Help row in
Settings › More and About, Settings search's Help section, the guide's link, the push inside
Settings, M9's command if `CameraCommands.swift` is free, and `HelpLinksUITests`.

## What changed

- **`Sources/NopeUI/HelpLink.swift` (new):** `HelpButton` (the "?": `questionmark.circle`, R23
  label with the topic's title, R24 hint, Voice Control name "Help", Large Content Viewer) and
  `LearnMoreLink` (R25, underlined, text color, its own line, at least 44 points high, a link
  for VoiceOver with the R26 label). Each looks its screen up in the bundled file's help map and
  draws nothing when the screen has no topic there or when `offersHelp` is off. The topic opens
  as a sheet (`HelpTopicReader`: the topic in its own stack with Done and All Help Topics,
  Night Mode's red), or is pushed through `pushHelpTopic` where a stack with Help's pages sets
  it (Settings, part 2). New environment values: `offersHelp` (public, `false` by default) and
  `pushHelpTopic`. `HelpLink.topic(forScreen:in:offersHelp:)` and `presentation(canPush:)` are
  the rules, unit-tested.
- **Where the sheet is presented from (`helpTopicHost(as:)`):** a control inside a list's footer
  or a popover is drawn again while the sheet covers it, and the sheet it presented closed by
  itself after a few seconds (found by the UI tests). So the share sheet presents Learn More's
  topic from its navigation stack (`presentHelpTopic`), and the ready camera presents a warning
  chip's topic (`cameraHelpTopicHost`, set only around `CameraReadyView` in `CameraScreen`, so the
  viewer and Settings never present from the camera): the chip closes its popover, then the topic
  opens 0.4 s later. Elsewhere the control presents the sheet itself.
- **`NopeCore/ManualTopicID.swift`:** `HelpScreen.shareStep`, `shareSummary`, `lockScreenNotice`
  (MA's hand-off).
- **The controls of 5.9's row:**
  - `PhotoDetailsTags.swift`: the Every Tag page's "?", the bar's trailing item (the page has no
    Done) → `whats-in-this-photo`.
  - `ShareCopyViews.swift`: Learn More under the note of the share step and of the summary →
    `share-a-copy`.
  - `CameraScreen.swift`, `StatusMessageView.swift` (a `learnMore` parameter), `FirstRunView.swift`:
    Learn More under the explanation of Camera Access Is Off and of the first-run screen →
    `camera-access`.
  - `CameraWarnings.swift`: Learn More under a warning chip's explanation, in its popover →
    `warnings`.
  - `LockScreenCopyNotice.swift`: Learn More between the sentence and Try Again, kept in view with
    the button when the sentence scrolls → `lock-screen-settings`.
- **`SettingsSearch.swift`:** only the case `SettingsID.help` (`settings.help`, after
  `howToUse`, group More, title R1 from `ManualText.help`) and its keywords R29. It is left out
  of `SettingsSearch.searchable` until part 2 draws the row, so no result opens a row that isn't
  there. No other string or keyword is changed, so K's sweep can merge around it: if K's change to
  the file conflicts, take K's file and add the case, its line in `page` and `group`, its title,
  its keywords and its entry in the `searchable` filter again.
- **`App/NopeApp/NopeApp.swift`** (one line, its own commit): `.environment(\.offersHelp,
  !Self.simulatesLockScreenCamera)`. The capture extension doesn't set it, so the Lock Screen
  camera draws no "?" or Learn More.

## Choices where the design left a detail open

1. **The Lock Screen notice's Learn More is between the sentence and Try Again,** as
   `release-1.1.md` 9.2 and group H's notes place it; `manual-1.1.md` 20.4 says "after Try
   Again". Between keeps it in view with the button when the sentence scrolls.
2. **No Open in Settings in a topic opened as a sheet:** Settings would have to open over a stack
   of sheets (share step, viewer, camera). A link in the text to a setting does nothing there.
   Inside Settings (part 2, pushed) the buttons are drawn.
3. **The availability of a topic opened as a sheet** is `SettingsSearch.Availability()`'s
   defaults: the screens outside Settings don't compute it. None of the five topics has a
   `needs`; a related topic that does may show "Not on this iPhone" wrongly. Part 2 can set
   `manualAvailability` where Settings computes it.
4. **Done after a warning's topic returns to the camera, not to the popover:** the popover closes
   before the sheet opens (5.2 says Done returns to what was below, unchanged; a popover can't
   stay under a sheet). The explanation is one tap away on the chip.
5. **R26 with a topic's title:** the design's strings list (20.2) gives Learn More's VoiceOver
   label as R26, "Learn more about %@", with the link trait and no hint. These screens aren't
   settings, so the placeholder is the topic's title ("Learn more about What a warning means").
   No hint is added: the design has none for Learn More.

## Handed to the integrator

1. **Group MW's files** (one header line each, in this branch's commit, rebuilt with
   `scripts/build-manual.py`): `manual/en-US/share-a-copy.md` `screens:` gains
   `screen.shareStep, screen.shareSummary`; `manual/en-US/lock-screen-settings.md` gains
   `screens: screen.lockScreenNotice`. If MW's changes conflict, keep MW's text and add the
   screens again, then rebuild `manual.json`.
2. **Strings** into `Localizable.xcstrings`, comments as in `HelpText` and `SettingsText`: R23
   "Help: %@", R24 "Opens Help at this topic.", R25 "Learn More", R26 "Learn more about %@",
   and "Search keywords: Help" (R29). R1 "Help" is MA's.
3. **`scripts/ui-test-shards.txt`:** the eight tests of `LearnMoreUITests.swift`, estimated ("e").
4. **`docs/TESTING.md`** (not ML's): `LearnMoreUITests` under "Help in the app", and in the
   list of skipped audit findings: on iPad, a topic's sheet over another screen
   (`auditHelpTopic`), "Potentially inaccessible text" with no element.
5. **`docs/api/`:** the new public `EnvironmentValues.offersHelp`, and internal symbols, at
   integration. **`llms.txt`:** this file, or the notes removed.
6. **CHANGELOG:** with part 2, when Help has its entry points.

## Questions

None open. Learn More's label follows the design's R26 (20.2); the design has no hint for it.

## Tests

On this Mac, iOS 27.2 Simulator, Xcode 27.2, slot 3 (`n110 slot3 iPhone`, `n110 slot3 iPad`),
with groups X and AE and engine tests on the Mac at the same time. Light checks first (the Mac
was busy): `check-repo.sh`, `check-localization.sh`, `check-manual.sh`, `check-no-ai.sh`,
`check-architecture.sh`, `check-security.sh`, `ui-test-shards.sh check`: pass.

- `build-for-testing`, scheme `NopeApp` (app, extensions, watch app, UI tests) and
  `NopeKit-Package`: pass.
- Unit tests (`NopeKit-Package`, coverage on): 2,487 tests pass (NopeCaptureTests 417,
  NopeSigningTests 59, NopeDevelopTests 74, NopeUITests 1,753 with one known issue,
  NopeCoreTests 184). `scripts/check-coverage.sh`: 100% of lines and regions in NopeCore,
  NopeCapture, NopeDevelop and NopeSigning.
- In an earlier full run on this branch, and again alone,
  `IdleRulesTests/theCameraPausesAfterThreeMinutesWithoutActivity` (not ML's) failed: `stops == 1`
  and `live.isResting` were false. `pauseForIdle` sets `sessionStatus = .pausedWhileIdle` before
  `backend.stopSession()`, and the test waits only for the status, so it can check before the
  session stops. It passed in the final run. For its owner: wait for the stop, not the status.
- UI tests (`run-ui-test-shard.sh --only`, no retry): the eight `LearnMoreUITests` and the 14
  tests on the screens they change (Lock Screen copy notice x4, share x3, Every Tag x2, first run
  x2, warnings x2, denied states), 22 in all, pass on iPhone and iPad. Fixed on the way: the
  sheet that closed by itself (the host above), the long topic title cut in the bar (measured
  instead), and on iPad the screen below the topic's sheet, cut by the sheet's edge, reported
  as "Potentially inaccessible text" with no element (`auditHelpTopic` skips only that finding
  on iPad, as `auditBracketSettings` does).

## Code review (2026-12-06)

On `int-1.1.0` at `7a848730`, merged into this branch (`manual.json` rebuilt with
`scripts/build-manual.py`; the three screens stay in the help map).

- **The iPad audit of a topic's sheet** now follows `auditBracketSettings`: the contrast check
  runs, and only the findings with no element are skipped ("Potentially inaccessible text" or
  "element", and contrast, both on the dimmed screen that the sheet's edge cuts). The recordings
  show the screen below cut at the sheet's two sides, behind a modal sheet. "Text clipped" on the
  bar's title is skipped; on iPad a finding on the topic's first row (`help.title`) still fails,
  and both devices check that the row holds the whole title.
- **A warning's topic counts as a sheet over the camera** (`HelpTopicHost`): on iPhone it turns
  with the phone as the camera's other sheets do, the level's tap is held back and Keep Screen On
  isn't used (`testWarningTopicTurnsWithTheIPhone`, in the shards file).
- **`IdleRulesTests/theCameraPausesAfterThreeMinutesWithoutActivity`** waits for the stop and the
  rest, not only for the status.

For the integrator, as above: the strings, `llms.txt`, `docs/api/`, and `docs/TESTING.md`, whose
list of skipped findings names `auditHelpTopic` with the three findings of the first item.

Tests on slot 5: 2,487 unit tests pass, coverage 100%; 12 UI tests on iPhone and 11 on iPad pass
(the nine of `LearnMoreUITests.swift`, two of the warnings, one of landscape; one is iPhone only).
On iPad the first run failed three tests on the element-less contrast finding, fixed as above.

## Integration (2026-12-06)

Merged into `int-1.1.0` with the hand-offs of "Handed to the integrator": the five strings in
`Localizable.xcstrings` (R23 to R26 and "Search keywords: Help", with `HelpText`'s and
`SettingsText`'s comments), `docs/TESTING.md` (`LearnMoreUITests` under "Help in the app", and
`auditHelpTopic` in the list of skipped audit findings), `docs/api/` and this file in `llms.txt`.
The CHANGELOG entry waits for part 2, when Help has its entry points.

Owner decisions (2026-12-06):

- The Lock Screen notice's Learn More stays between the sentence and Try Again, as built.
- Learn More's VoiceOver label stays R26, "Learn more about %@", with the topic's title.

The repository holds no copy of `docs/design/manual-1.1.md` (it is on `plan-1.1.0`), so the
design's 20.4 row for the Lock Screen notice, "Learn More, after Try Again", is not changed here;
the decision above replaces it.
