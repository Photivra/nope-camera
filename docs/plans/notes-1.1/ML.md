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
4. **R26 with a topic's title:** the design's strings list (20.2) gives Learn More's VoiceOver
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
4. **`docs/TESTING.md`** (not ML's): `LearnMoreUITests` under "Help in the app".
5. **`docs/api/`:** the new public `EnvironmentValues.offersHelp`, and internal symbols, at
   integration. **`llms.txt`:** this file, or the notes removed.
6. **CHANGELOG:** with part 2, when Help has its entry points.

## Questions

None open. Learn More's label follows the design's R26 (20.2); the design has no hint for it.

## Tests

Written in light mode (the Mac busy with benchmarks): `HelpLinkTests` (new, NopeUITests),
`SettingsSearchTests.theHelpRowHasItsKeywordsAndIsNotListedYet`, `ManualTests.helpScreens`
(three cases), `LearnMoreUITests.swift` (new, eight tests). Passed: `check-repo.sh`,
`check-localization.sh`, `check-manual.sh`, `check-no-ai.sh`, `check-architecture.sh`,
`check-security.sh`, `ui-test-shards.sh check`. Build, unit tests and UI tests: pending.
