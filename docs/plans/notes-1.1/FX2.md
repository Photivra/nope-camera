# Group FX2: docs, release readiness and the manual, from the pre-release review

Branch `n110-FX2`, from `int-1.1.0` at `7053384a`. Fixes from the full pre-release review of
1.1.0 in documentation, release steps and the manual. Swift code and UI tests are group FX1's.

## Half-Press is not in 1.1.0 (#130)

Removed by the owner's decision of 2026-12-05 (commit `2e47db13`; `F.md`): the iOS 27.2 SDK gives
an app no light press of the Camera Control (`AVCaptureEventInteraction` delivers only full
presses), which is the fail path of device check 10. No Half-Press code, setting, string or
manual topic is on `int-1.1.0`; issue #130 stays open for when such an API exists.

The plan on `plan-1.1.0` still describes it as built. Line to add at the top of section 3.8 of
`docs/plans/1.1.0.md`, under the heading "### 3.8 Half-press (#130)":

> **Removed from 1.1.0 (owner, 2026-12-05):** no public API delivers the Camera Control's light
> press (device check 10's fail path), so the setting and its strings were removed in code
> (`2e47db13`); #130 stays open. The rest of this section is kept as the plan for when such an
> API exists.

The same plan's R6 row (section 4.5), decision 83 and the What's New line of
`docs/design/marketing-1.1.md`, 4.7 ("Half-press: …") are superseded by it; `docs/RELEASING.md`'s
What's New list already leaves the line out.

## What changed (docs)

- `AGENTS.md`: "Prevention first" allows a `mailto:` link to the project's address, opened only
  when the person taps it (M's hand-off, decision 54 (a)); "Security checks" lists what rules 9 to
  16 of `scripts/check-security.sh` fail on; "fluent human" is "fluent speaker".
- `docs/PRIVACY.md`: Send Feedback and Report a Problem on GitHub (#144), and the app switcher's
  picture and the privacy cover (#136), read from `FeedbackMessage`, `AboutScreen` and
  `PrivacyCoverRule`.
- `docs/TESTING.md`: the 17 `-NopeSimulated…` launch arguments the table lacked; the recorded
  results of device checks 14, 16 and 17 (the owner's results of 2026-12-06, as `K.md` gives
  them); the #199 sentence on the suites without a time limit, which was not true.
- `docs/ARCHITECTURE.md`, "Shared settings": the Lock Screen camera's copy as built by group H
  (read-back, compression and checksum, the notice, first-launch settings), and the watch.
- `docs/store/README.md`: C24 and C25 cite the tests and checks that exist.
- `docs/RELEASING.md`: 1.1.0 is uploaded from the Mac (the `testflight` and `store page`
  workflows reach `main` only with 1.1.0); the store-only last line of the description is added
  by hand after a publish or a paste; the store screenshots are captured from the release commit
  before submission.

## What changed (manual)

- `manual/en-US/presets.md`: the five settings presets leave out (Assistant Access, Shutter
  Sound, When Sharing, Neutral File Names, Shooting Modes), from `SettingsPresets.apply`.
  `light-meter.md`: the scale's marker is teal in the Standard theme (`NopeColor.fact`).
- Pictures: the seven the topics use are captured (`scripts/capture-manual-shots.sh`, slot 2,
  2026-12-07, with the store's still) and checked by eye; the 37 iPhone and 5 watch pictures no
  topic used are removed from `manual/shots.json` with their files. `manual/shots/manifest.json`
  is for 1.1.0.
- Every identifier `ManualCoverageTests.awaitingTopics` listed (camera controls, drive modes,
  Siri and Shortcuts actions, warnings) is named by one topic and an A to Z entry; the list is
  empty. `ManualCoverageTests` and `ManualTests` pass.
- `manual/gates.json`: `headphone-remote` removed (not in 1.1); `accessibility-pass` shipped
  after the Simulator pass in `docs/TESTING.md` (owner, 2026-12-07).

## For FX1 or the integrator

- "fluent human" is in 141 translator comments and doc comments under `Sources/` and `App/`
  (for example `AboutScreen.swift`'s footers and `Sources/NopeUI/NopeUI.docc/NopeUI.md`, line
  13), and so in `docs/api/NopeUI.md`. Change it to "fluent speaker" there and regenerate
  `docs/api/` (`scripts/check-docs.sh`).
- `App/NopeAppUITests/ManualShotsUITests.swift` still has the 37 picture tests of the removed
  iPhone pictures, and `ManualShotsWatchUITests.swift` the 5 watch ones, with their lines in
  `scripts/ui-test-shards.txt`. They take pictures no topic uses: delete them, or keep them and
  give each a topic step.
- Accessibility pass (iPad): with Q open, the camera's Settings button and Q's Settings row share
  the name "Settings", so Voice Control numbers them. For 1.2, or give one a second name.
- Accessibility pass (owner question): on the camera, Take Photo is read before the Photos
  button to its left. Keep (the shutter first), or read left to right.
- `store/accessibility-status.json` keeps `manualPass` at `null`: the site prints a pass there as
  "By hand on an iPhone", and the Simulator pass wasn't by hand on a device.
