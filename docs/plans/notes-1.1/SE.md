# Group SE: Settings and modes (#172, #173, #178, #180)

Branch `n110-SE`, from `int-1.1.0` at `edbee091` (groups E, W, H, Z, LM, U2, AB and G merged). Plan: [1.1.0.md](../1.1.0.md), 3.48 and the rows of #172, #173, #178 and #180; design: `docs/design/release-1.1.md`, sections 27, 28, 29 and 32.

## What was built

- **#180, the burst count setting removed.** `BurstLimit.swift`, `BurstLimitSettingRow.swift`, `BurstLimitSettingUITests.swift` and `BurstLimitSearchTests.swift` deleted; `BurstStart.limited`, `DriveIntent.setBurstLimit`, `DriveModel.burstLimit` and the `limit` fields of `BurstProgress` and `BurstResult` removed; the burst card, the shutter's VoiceOver value and hint and the announcements have no counted form. The stored key (`NopeSettings.burstLimit`) is deleted when `NopeSettings` loads, before the camera starts (`NopeSettings.Key.retiredKeys`); snapshots never copy it, so the Lock Screen copy holds none, and a 1.0.0 preset that holds it applies without it and is saved again without it. No alert. String 173 on the Accessibility screen and on the site's accessibility page. The removed strings are gone from both catalogs, and the comments that stay no longer name the setting. `scripts/check-repo.sh` fails on the setting's name outside `CHANGELOG.md` and `docs/plans/`. Manual: the `burst` topic's section, index entry, setting and facts removed.
- **#172, Shooting Modes.** `ShootingMode` and `DriveModeVisibility` (new `DriveModeVisibility.swift`), `NopeSettings.hiddenDriveModes` (in the Lock Screen copy, not in presets; Factory Defaults empties it, undo restores it), the row after Focus on Faces ("All" or "4 of 5" with its explanation), the page (`ShootingModesSettingsView.swift`), the drive strip's filter, and the switch to Single (`CameraModel.leaveHiddenShootingMode(hidden:settings:)`), sent from the page only, so a hidden mode chosen by a preset or Shortcuts stays in use and shown.
- **#173, one rule for Settings rows.** `SettingsRows.swift`: `SettingsValueRow`, `SettingsPageRow` (every `pageRow`, a button that pushes the page, so the chevron is drawn on the title's first line) and `SettingsMenuRow` (Pinch and Dim After: a menu holding an inline picker, its value and mark on the title's first baseline; the menu fills the row and keeps its lines leading, which a menu's label does not do by itself on iPad at the largest text sizes).
- **#178, Show Steady Hint.** `NopeSettings.showsSteadyHint`, on by default, in presets and the Lock Screen copy; carried to the camera in `SaveSettings.showsSteadyHint` (not encoded), and read by `CameraModel.showsSteadyHint`.

## For the integrator: lines in other groups' files

- **`App/NopeApp/NopeApp.swift` (O):** the `.task(id: settings.burstLimit)` block is removed (it no longer compiles), and one line after the watch session's `serve` task passes the watch's burst guard to the burst card for string 168: `.environment(\.watchBurstGuard, Self.watchSession.burstGuard)`. Both are on this branch; keep them when merging O.
- **`Sources/NopeUI/CameraReadyView.swift` (CV):** one comment only, "(Start Burst, or a Burst Limit)" → "(Start Burst, or the Apple Watch)".
- **`Sources/NopeCore/SaveSettings.swift` (no group lists it):** `showsSteadyHint`, outside `CodingKeys`, as `neutralFileNames` and `whenSharing` are. It carries the switch to the camera without a change to CV's `CameraReadyView` or `FocusAids`.
- **`CHANGELOG.md`, under Removed (at integration, plan 3.48):** "Burst Limit. A press in Burst no longer takes a set number of photos; hold the shutter for a burst, or use Start Burst to take photos without holding. A limit set in 1.0.0 is removed at the first launch, and a preset that holds one still applies." Under Added: Shooting Modes (#172) and Show Steady Hint (#178); under Changed: the Settings rows' values and chevrons on the title's first line (#173).
- **`docs/api/`:** regenerated from this branch's symbol graphs (internal symbols included, as `scripts/check-docs.sh` does). It had not been regenerated on `int-1.1.0` since 2026-11-24, so the diff also carries other groups' symbols; regenerate it after integration rather than resolving its conflicts by hand. `scripts/check-docs.sh` itself stops on documentation warnings and missing comments in files of other groups that are on `int-1.1.0` already (NightStatusIndicator, ShareCopyViews, DesignTokens, EdgeFade, LockScreenCopyNotice, CopyImageData+HEIF, DNGDetailFreeWriter and others); none are in this branch's lines.
- **`llms.txt`:** `scripts/check-repo.sh` reports the notes files in `docs/plans/notes-1.1/` as not listed; that was so before this branch.

## Hand-offs to later groups

- **IV (#213, #214):** the Shooting Modes page lists `ShootingMode.allCases` that the device offers, in the strip's order, each with string 170 (`ShootingModesText.description(of:)`). When IV takes Astro out of the row, remove `.astro` from `ShootingMode` (or from `CameraModel.offeredShootingModes`) and change Interval's description to string 326 ("… Includes Astro."); `DriveWord(_:)`, `DriveModeVisibility` and the strip's filter need no other change. A stored "astro" in `hiddenDriveModes` is then dropped at load (unknown names are).
- **R:** SE's only edit to `DriveStrip.swift` is the `words` filter and `DriveWord`'s mapping to `ShootingMode` (`init(_:)`, `shootingMode`, `selected` delegating to `ShootingMode.current`).
- **CP:** `BurstStart.limited` and its branches in `CameraModel+Drive.swift` are gone: a press in Burst is always `held`, Start Burst `started`, Siri and Shortcuts `counted`.
- **CV (guide and support page):** where the guide's drive-modes page names the modes, a link to Settings › Shooting Modes can use the existing title (`SettingsText.shootingModes`, page `.shootingModes`). Not added here: the guide is CV's (see the open question in the report).
- **MW:** the manual has no topic yet for `settings.shootingModes` and `settings.showSteadyHint`; both are in `ManualCoverageTests.awaitingTopics`, and the page in `awaitingScreens`. The `burst` topic is rewritten for #180 already (its Burst Limit section removed).
- **T2:** `NopeSettings.swift` and `SettingsPresets.swift` gained `hiddenDriveModes`, `showsSteadyHint` and the retired-key removal; `restore(…)` has a new `hiddenDriveModes:` parameter.

## Review (2026-12-05)

`int-1.1.0` at `49bc8210`, then at `7a0d0c7f`, merged in. The string catalogs keep `int-1.1.0`'s entries in their order, with this group's added after them; `docs/api/` is regenerated from the merged code, and `scripts/check-docs.sh` passes.

Added in the review:

- `SettingsPresetsTests`: a preset library as 1.0.0 stored it, with a burst count, opens and applies, and a preset saved again holds no count (plan 3.48).
- `ShootingModesUITests.swift`: the camera's row with one mode and with three (plan 3.45), and the page in Night Mode.
- `SettingsRowAlignmentUITests.swift`: the Pinch row against Fast Shutter's chevron (plan 3.46), and the rows right to left.
- `SteadyHintUITests.swift`, `testShowSteadyHintSwitch`: the row is found again after the audit before its switch is flipped. With the rows `int-1.1.0` added above it, the flip after the audit missed on the iPhone.
- `Sources/NopeUI/CameraReadyView.swift` (group CV's, from `int-1.1.0`): two documentation links that DocC could not resolve are written as code, and `CleanViewSwipeExclusion` has a documented initializer, so `scripts/check-docs.sh` passes.
- `llms.txt` lists this file; `scripts/ui-test-shards.txt` lists the four new UI tests.

The guide's drive modes page links to Settings › Shooting Modes (owner's decision, 2026-12-05; plan 3.45): `int-1.1.0` at `7a0d0c7f` (group CV) merged in, and CV's hand-off applied as its notes give it (`GuidePage.link`, `GuideTests`, `testGuideLinksOpenSettingsAtTheirPages`), with no new string. The support page has no text about the modes, so nothing was added there.

From group V's notes, still open: during the delay before a burst the watch started, the phone's card reads the self-timer's "Photo in 10s"; whether it should name the burst is a design question.

For the integrator, not from this group's code: on one iPad Simulator, after its software keyboard began to show, a Settings search test that types a word, taps the field's clear button and searches again stopped reaching idle after the second search ("App animations complete notification not received", a minute for each step). The build of `int-1.1.0` before this group shows the same with `testPinchSettingRowMenuAndSearch` on that Simulator, and the same tests passed there an hour earlier in normal time.
