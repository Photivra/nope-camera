# Group MN notes: the manual's A to Z, the store, the site and the release notes (1.1.0, final build)

Branch `n110f-MN`, from `int-1.1.0` (`db1e7ebb`: waves 0 and 1 and group EA merged). Plan
`docs/plans/1.1.0-final.md` on `plan-1.1.0-final`: MN's row in 5.4, 3.30 item 4, section 12 and
section 13 item 4; design `docs/design/release-1.1-final.md`, sections 3.4, 5A, 5B, 15 and 16. The
hand-ons from the integration notes (`INT-W0.md`, `INT-W1.md`): the release-notes line on updating
the iPhone and watch apps together, the watch's Try Again row as an A to Z candidate, the guide's
figures, the release notes for Quick Start, the mode cards' sheets and the notices, and
`check-site.sh`'s clean view pictures.

Groups DG, TT and QM build beside this group, and TR after it. Their topics (`lenses.md`,
`shooting-modes.md`, `quick-menu.md`, `light-meter.md`) are not touched here; what they will need
is under "Still owed".

## What changed

### The manual's A to Z (`manual/en-US/`, topics no wave 2 group owns)

A new A to Z entry for each notice title of design 3.4 and for the controls that waves 0 and 1
added without one. Each points at the heading where the topic already describes it; no topic's
words change except one sentence in `last-photo.md`.

| Topic | Entries added |
| --- | --- |
| `photo-not-saved.md` | No Photo Taken; No Photos Taken; Photo Not Saved; Photos Not Saved, some of several; Bracket stopped (all `#messages`) |
| `last-photo.md` | Photos Couldn't Be Opened, on the camera (`#notes`); the viewer's entry becomes "Photos couldn't be opened, in the viewer", so the two don't read as one entry twice |
| `lock-screen-settings.md` | Lock Screen Camera Not Updated (`#what`) |
| `watch-status.md` | Photos saved, some of several, on Apple Watch (`#results`, BF's result, strings 515 and 516) |
| `self-timer.md` | Self-Timer, sheet; Delay, of the self-timer; Timer card (`#take`, MC's sheet and card) |
| `burst.md` | Burst, sheet (`#speed`, MC's sheet) |
| `take-a-photo.md` | More in Help, in Quick Start; Open Help, in Quick Start (`#guide`, QS's last page) |

Already in place from the groups, checked and left as they are: "How to Use nope." (see) and
"Guide, the short tour" in `take-a-photo.md`; "Pro Tools" (see) and "Set All Controls to Auto" in
`manual-tools.md`; "All Auto" (see) in `manual-controls.md`; "Where iOS always plays the sound",
"Always On, Shutter Sound" and "Silent Mode, and the shutter sound" in `shutter-sound.md`; "Try
Again, on Apple Watch" and "Can't reach your iPhone" in `watch-status.md` (WR's row); the zebras
topic's place in `manual.json` (group "Viewfinder" order, EA) and its entries, held by the gate
`exposure-aids`.

**`last-photo.md`, one sentence.** It said that after Open Photos "the camera says it", meaning the
viewer's sentence "Photos couldn't be opened.". Since NA the camera shows a banner titled "Photos
Couldn't Be Opened" (string 411; `PhotosNotOpenedMessage.cameraBanner` in `CaptureFeedback.swift`),
not that sentence. The sentence now quotes the title. "with Dismiss" was dropped to stay within
the 250-word limit (the topic is at 250).

### The release notes (`docs/RELEASING.md`, "What's New, by hand")

Rewritten as one 1.1.0 list for someone coming from 1.0.0 (plan section 12 and section 13 item
4): 26 lines, 2,386 characters (App Store Connect allows 4,000). Every line is there because what
it states is covered by an automated test that passed on `int-1.1.0` in the groups' and the
integrations' runs (`INT-W0.md`, `INT-W1.md`); nothing was re-run for the list itself. Lines
changed from the plan's draft, and why:

- **Last Photo:** "one row of actions" became "its actions together": acceptance check 5 gives one
  row on iPhone upright below the accessibility sizes only; on iPad the actions are in the column
  (CHANGELOG, Unreleased).
- **Shooting modes:** "a larger Stop" became "the same Stop button": the tests measure that Stop is
  at least 44 by 88 points and the same in every mode; how that compares with 1.0.0's Stop was not
  measured.
- **Shutter Sound:** the line states only what `ShutterSoundTests` and
  `ShutterSoundCaptureModelTests` cover (on unless turned off; off asks iOS for silence). What is
  heard, and that Silent Mode mutes it, is device check 1, not done (`docs/TESTING.md`, "Shutter
  Sound on a device"); held below. "If you update, your setting stays as it was" is dropped as the
  plan says (no released version had the switch).
- **Manual Tools:** "the Light Meter" is left out of the list of what the sheet holds, because the
  Light Meter's own line is held for device check 33 (K's notes); it goes back in with that line.
- **Siri and Shortcuts:** "and the Live Activity use the app's full name" became "name the app in
  full": NM's Live Activity lines say "the app", not the full name (CHANGELOG, Unreleased).
- **The eye button in clean view:** no line. It describes a change to something 1.1.0 itself
  introduced (the quiet ring), which the plan says is not a release note; against 1.0.0 the button
  is a filled disc in both.
- **Apple Watch rows:** merged with the existing "one clear status at a time" line.

### The site (`site/`)

`site/assets/help/camera-clean-view-*` and `manifest.json` rendered again from the committed
capture (`node tools/render-images.mjs --manual`), so `check-site.sh` no longer stops on "the site
images of shot:camera-clean-view were made from another capture" (open since CV's retake,
`2988d59c`). The home page and the other site text name neither the guide nor Pro Tools
(searched), so no wording changes; the help pages are built from the manual.

### The store text (`store/metadata/en-US/`)

Unchanged. The description, promotional text, keywords and subtitle name neither the guide, Pro
Tools nor the shutter sound (searched), and the zebras line waits for the device check (plan
section 12). The store has no committed screenshots yet (`store/screenshots/` holds only
`source/`), so none is retaken here.

### The guide's figures (`docs/design/screens/guide-*`)

They showed seven pages titled How to Use nope. (open since QS, `INT-W1.md`). Taken again from the
build: `GuideUITests` keeps a screenshot of each state it audits (`keepGuideScreenshot`), so its 10
guide tests were run on an iPhone 18 Pro Simulator (iOS 27.2) at `db1e7ebb` with this branch's
manual (all 10 passed, 273 s), the attachments exported from the result bundle and scaled from
1206 to 804 px wide, the width of the figures they replace. Where two tests keep the same name
(pages 5 and 9), the page sweep's shot is used.

- Replaced: the invitation (default and night), pages 1 to 7, the night and largest-size pages,
  and the Settings row. Pages 5 to 7 are now Hide the Controls, Auto and manual, and One photo or
  a series, as the guide orders them.
- New: pages 8 (Q and Settings) and 9 (More in Help), page 5 and page 9 in night mode and at the
  largest size.
- Each figure page now shows the screenshot itself with its note, in place of the hand-drawn mock
  of 1.0.0, which no longer matched the build. `docs/design/finish-1.0.html` lists all 18 guide
  figures with captions that match them, says they show the 1.1.0 build, and counts 32 figures.
- Fix after Fable's review of `b18543ae`: the caption of `guide-page-night` (in `finish-1.0.html`
  and its figure page) was the 1.0.0 one, 'buttons outlined', which the new screenshot contradicts.
  It now says what the picture shows: Next filled red with black words, Back a red outline, Close
  a red cross on a grey circle. `finish-1.0.md` section 2.2 gains a note that it describes the
  1.0.0 guide and that the figures now show the 1.1.0 build's nine pages.

## Verify on TestFlight (the list's lines that rest on a check by hand)

1. "Quick Start, the short guide, ends with a page that opens Help.": device check "Quick Start
   from the camera's card on a fresh install, to the last slide and into Help" (plan section 8).
2. "Apple Watch: update the iPhone app and the watch app together…": the device check "An iPhone on
   1.1.0 with a watch still on 1.0: what each shows". If the watch on 1.0 shows nothing that tells
   the person to update, the line stays (it says what to do) but the check is recorded.
3. "Apple Watch: when only some photos of a bracket were saved, the watch says how many.": the
   bracket from the watch with storage nearly full, or the simulated run recorded as the check.
4. "Messages: …": one of each notice form with VoiceOver (plan section 8).
5. "Shooting modes: …", "Last Photo: …", "Settings: …", "Manual: the readout tiles…": their device
   checks in plan section 8.

## Held back (add each when its condition is met)

- **Shutter Sound, the sound itself:** "iOS plays its shutter sound for each photo, as in 1.0, and
  Silent Mode mutes it." after device check 1 is recorded (`docs/TESTING.md`, "Shutter Sound on a
  device").
- **Light Meter** (with K's held Light Meter line, device check 33): "Light Meter, in Manual Tools:
  a reading from the camera's own meter. In Spot, tap the picture to choose what to measure." and
  "the Light Meter" back into the Manual Tools line. With QM merged and tested: "Q has a Light
  Meter tile, which opens the Light Meter with Manual Controls on or off."
- **Slide to select** (group DG, #239), when merged and tested: "Slide a finger along the lens
  buttons or the shooting modes to choose one."
- **Backgrounds over the picture** (group TR, #250): "Controls over the picture let a little more
  of it show through." only if the measured value differs from today's 90%.
- **Exposure aids** (#207, gate `exposure-aids`): "Exposure aids: zebras and false color on the
  live view, in Settings › Viewfinder Overlays and Manual Tools. They measure the preview, and
  change nothing in a saved photo." after the device check "Zebras and false color on a device";
  with it the description's line and the home page's sentence (EA's design questions, still with
  Fable).
- **K's held lines** stay held: Help (device check 38), RAW preview (19), "Apple Watch: start and
  stop a burst from the watch." (29, 30), Half-press (10).

## Still owed

- **DG** (wave 2): A to Z entries for the slide in its own topics, for example "Slide, along the
  lens buttons" in `lenses.md` and "Slide, along the shooting modes" where its mode sentence goes.
- **QM** (wave 2): "Light Meter, in Q" in `quick-menu.md` (with the tile's identifier) and the
  "Open it" entry in `light-meter.md`.
- **TT, TR**: no A to Z entry (sizes and backgrounds only).
- **After TR** (plan section 12): every manual picture that shows a control over the picture is
  captured again (`scripts/capture-manual-shots.sh`), then `node site/tools/render-images.mjs
  --manual`; the store set is captured once (STORE-PAGE-PLAN 15.1, by the maintainer).
- **Integration:** `scripts/build-manual.py` (the built `manual.json` changes on two lines: the A
  to Z and `last-photo`); the CHANGELOG, below.

## Tests and checks run (2026-12-09, at `db1e7ebb` plus this branch)

- `GuideUITests`: the 10 guide tests that keep the figures, on an iPhone 18 Pro Simulator (iOS
  27.2), through the simulator lock: 10 passed.
- Unit tests (`NopeKit-Package`, iOS 27.2 Simulator): `ManualCoverageTests`, `ManualFactsTests`,
  `ManualSettingsPlacesTests`, `ManualViewsTests`, with the manual built from this branch: 21
  passed.
- `check-manual.sh` (79 topics) with the built file regenerated, `test-check-manual.sh` (194),
  `check-store.sh`, `test_check_site.py` (278 passed): pass. `check-repo.sh` run again in this
  worktree at `b18543ae` failed: `llms.txt` did not list this notes file. The line is added, and
  `check-repo.sh` and `check-store.sh` pass after the review fix.
- `check-site.sh --preview`: the build and the static checks pass (promises, links, search,
  truth, size, manual, home) and the manual's pages match; it then stops at the Nu HTML Checker:
  this Mac has no Java runtime, as in K's notes. The validator, page-load, axe and Lighthouse steps
  were not run here. Without `--preview` it stops on the pending gate `exposure-aids`, as a
  publishing run must until EA's device check.

## Hand-offs

- **Integrator, `CHANGELOG.md`** (plan section 12, one 1.1.0 entry written against 1.0.0): the
  Unreleased lines join the 1.1.0 entry and its date becomes the release date; the 1.1.0 Shutter
  Sound line ("off for everyone, including people who update") is rewritten to what ships (decision
  143 (a)): a new setting, on unless you turn it off, with the app asking iOS for silence when it
  is off; the 1.1.0 line "Show Controls in clean view is quieter" is replaced by the filled button
  (Unreleased, #231); "Pro Tools" in the 1.1.0 lines (Light Meter, Help's entry points) becomes
  "Manual Tools", and "More in Help on the guide's last page" names Quick Start.
- **Integrator, the built manual:** run `scripts/build-manual.py` after merging; this branch does
  not commit `Sources/NopeUI/Resources/Manual/en.lproj/manual.json`.
