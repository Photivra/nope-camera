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

## Part 2 (2026-12-07)

From `int-1.1.0` at `4051f9d8` (group K part 2 merged). Design: `docs/design/manual-1.1.md` on
`plan-1.1.0` at `c6a6f693`, sections 5, 6.1, 20.2 to 20.4, 20.7, 20.8 and 20.10.

### What changed

- **Help is pushed inside Settings** (5.2). `SettingsNavigation` keeps the stack as a
  `NavigationPath`: the Settings pages (`path`, as before, which tests and search still set),
  then the pages of Help above them (`HelpTopicPage` for a topic opened from a "?" or Learn
  More, with the screen it came from, so the topic draws All Help Topics and leaves out that
  setting's Open in Settings; `HelpHomePage` with a search; Help's own `ManualPage`s, which its
  links push). Setting `path`, opening a setting or a search result closes Help. Settings sets
  `pushHelpTopic`, `openHelpHome` (new), `openSettingsAt` (its own stack) and
  `manualAvailability` (its own availability) for the views inside.
- **"?" on every Settings page** (`SettingsScreen.destination`, one toolbar item for all pages),
  from the help map; **the list's "?"** (`HelpHomeButton`, VoiceOver "Help" alone) opens Help's
  home page and is the item before Done.
- **Learn More rows** (`settingsRow(_:learnMore:)`: the link on a line of its own under the row,
  the row's identifier on the row, the scroll identity on both): Mirror Front Camera, Sign Each
  Photo, Focus on Faces, Shutter Sound, Dim After (once for Keep Screen On) on the list; Location
  and Standard File Tags on Details in Each Photo; Look (section footer) on HEIF and JPEG Copies;
  Paired with RAW (section footer) on Formats. At most three in each group of the list (20.10):
  Photos 1, Privacy 1, Camera 2, Screen 1.
- **Help rows** (`HelpRow`, R1): Settings › More under How to Use nope. (`settings.help`), and
  About under its How to Use nope. row (`settings.about.help`). `SettingsSearch.Availability`
  gains `offersHelp` (false by default, so Help's own search leaves the row out, 20.3); search
  lists the Help row where Settings shows it, and its result opens Help.
- **Settings search's Help section** (20.3, M4): after the settings, headed R1, the first three
  topics of the same search and R28 "Search Help for “%@”", which opens Help's home page with
  the text. Shown only when a topic is found; with no setting but a topic, the section alone.
- **The guide's last page** has the link R27 "More in Help" (`GuidePage.quickMenu`), drawn only
  where Help is offered; it closes the guide and opens Settings › Help (`SettingsNavigation.open(.help)`
  pushes Help's home page), from the camera's card as from Settings.
- **"?" on the camera's sheets** (`sheetHelpButton`: the toolbar item and a `helpTopicHost` on the
  sheet's stack): Photo Format, Pro Tools, Light Meter (pushed in Pro Tools), Bracket Settings,
  Interval (Astro's topic while Astro is on: not in the file yet, so no "?" then), Appearance,
  Presets from Q, What's in This Photo, and Compare (`screen.comparison`).
- **Tests:** `HelpLinksUITests.swift` (10 tests, in the shards file); `LearnMoreUITests`'s
  `openHelpTopic` finds the topic's Done when the sheet below has the same title (Appearance).
  Unit: `HelpLinkTests` (every page and row of the map), `SettingsSearchTests` (the Help row,
  the stack), `GuideTests` (the last page's link). `GuideUITests` expects the last page's link.
  `ManualCoverageTests`: `settings.help` in `awaitingTopics`; `offersHelp` in the reader's needs.

### Choices

1. **No Learn More for Show Processed Marker,** though the help map names
   `settings.showProcessedMarker`: 20.4 and 20.10 give Screen Start in Clean View, Night Mode and
   Keep Screen On, and a fourth would break the limit once those two topics exist. Reached through
   Help's search and the A to Z.
2. **No "?" on the share flow sheet** (`sheet.shareFlow` in the map): 20.4 lists the share step
   and summary with Learn More only, and a page has one form (5.1).
3. **Pinch, Live Activity, the Fast Shutter and When Sharing rows** have no Learn More (20.10),
   though the map names them.
4. **Look and Paired with RAW** put Learn More in their section's footer: Look's choices are rows
   of their own, and Paired with RAW is a link row, so a line inside the row would be part of the
   link.
5. **The Help section of Settings search** isn't shown when no topic is found (R28 alone would
   open a search with no result).

### Not built

- **R3, the row in place of a "?" that doesn't fit** (20.4): to check at the largest size on the
  narrowest iPhone; the audits at the largest size passed with the "?" in the bar.
- **R30 and Command-? (M9):** `CameraCommands.swift` isn't in ML's files; left for its owner.
- **A fixture file for "a screen whose topic isn't in the file draws no control"** in the UI
  tests: `-NopeSimulatedHelpFile` replaces only the debug reader's file, not
  `ManualLibrary.bundled`. `HelpLinkTests.noControlWhereHelpIsNotOfferedOrTheTopicIsNotInTheFile`
  checks the lookup.

### Handed to the integrator

1. **Strings** into `Localizable.xcstrings`, comments as in `HelpText`: R27 "More in Help", R28
   "Search Help for “%@”".
2. **Group MW:** name `settings.help` in a topic's `settings:` and an A to Z entry, then remove it
   from `ManualCoverageTests.awaitingTopics`.
3. **`docs/TESTING.md`:** `HelpLinksUITests` under "Help in the app".
4. **CHANGELOG** (`docs/api/` is regenerated on this branch): Help's entry points in Settings,
   About, search, the guide and the sheets.

### Tests


- Unit tests (iPhone simulator, with coverage): 433, 59, 74, 1756 and 184 tests pass;
  the coverage gate passes at 100% of lines and regions.
- UI tests: the 10 new HelpLinksUITests and the 9 LearnMoreUITests pass on iPhone and iPad.
  The existing tests this part touches (Settings search, the guide, Night Mode screens,
  Photo Details and Every Tag) pass on both.
- Fixes made along the way, not reruns: the "?" in Night Mode hides the shared toolbar glass,
  which drew gray outside the red filter; the Look picker carries its own identifier, because
  the section's identifier hid the Learn More link's; the lock-screen notice test expects a
  pushed topic; on iPad, the topic audit skips element-less clipped-text findings and the
  Appearance sheet's topic is not audited, because its dimmed popover footer fails contrast.
- `scripts/ui-test-shards.txt` lists the 10 new tests; check-repo, check-localization,
  check-manual, check-no-ai and check-docs pass on the final tree.

### Review fixes (2026-12-07)

- Help's own search inside Settings no longer lists the Help row (20.3): Help gets this screen's
  availability with `offersHelp` off. `testHelpRowsSearchAndTheGuideOpenHelp` checks it.
- Learn More on Start in Clean View and on Red Viewfinder (the Night Mode topic), as 20.4 gives.
  They draw once MW's `screens:` lines for `settings.startInCleanView` and `settings.nightMode`
  are in the manual.
- The "?" toolbar item on pages with no topic: screenshots of License and of the Lock Screen
  camera's Settings list and Formats page show no empty glass circle, so the item stays as it
  is; `testEverySettingsPageHelpOpensItsTopic` already checks that License has no "?".
- Astro: the Interval sheet in Astro mode shows the `sheet.astro` "?". check-manual and
  `ManualCoverageTests` now read `sheet.` ids passed to `.sheetHelpButton(...)` as well as
  `<Name>Sheet` views (`docs/TESTING.md` updated). `sheet.astro` is in
  `ManualCoverageTests.awaitingScreens` until the manual claims it.
  **MW or the integrator adds this line to the front matter of `manual/en-US/astro.md`**, after
  `needs: offersAstro`, then runs `scripts/build-manual.py` and removes `sheet.astro` from
  `awaitingScreens`:

  ```
  screens: sheet.astro
  ```

  `testPhotoSheetsHelp` now checks that the Astro sheet's "?" opens the Astro topic; it fails
  until that line is in the built manual. It passed here with the line added locally, not
  committed.
- Command-? (R30) is built by the group that owns the keyboard shortcuts, not ML.
