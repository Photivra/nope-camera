# Group MP: the manual's pictures, tooling (#193)

Branch `n110-MP`, from `int-1.1.0` at `cdd3ee69`. Plan: [1.1.0.md](../1.1.0.md), the MP row of 5.4e and 5.9. Design: [manual-1.1.md](../../design/manual-1.1.md), sections 11 and 20.5.

**This branch builds the tooling only.** The owner decided on 2026-12-06 that the final pictures are taken after K part 2 (the string sweep) and the rest of ML (a "?" on every page and sheet), which change the screens. No picture is committed to `manual/shots/` or `Sources/NopeUI/Resources/Manual/images/` here, except five of the six watch pictures (below): the watch screens are not changed by K part 2 or ML. The watch layout changes in 1.2 (#226); these are the 1.1 screens as they are.

## What changed

- **`manual/shots.json`:** the 50 pictures of design 20.5 (44 iPhone, 6 watch; the limit is 50), each with `shows` (the controls the step names) and, where the crop may be most of the screen, `whole` with its reason. The 8 existing entries keep their words.
- **`App/NopeAppUITests/ManualShotsUITests.swift`:** one test per iPhone picture, `testManualShot<Name>`. Each reaches the screen as the topic's steps say, checks the three rules of 20.5 (each `shows` element wholly inside the crop; at most 45% of the screen's height without `whole`; no wider than the screen and each named control at least 44 points each way), then attaches the screen and a JSON record of the crop. Skipped on iPad (the pictures are iPhone and watch, M6).
- **`App/NopeWatchUITests/ManualShotsWatchUITests.swift`:** the 6 watch pictures, the whole screen each.
- **`scripts/capture-manual-shots.sh`:** builds, sets the capture settings (status bar 9:41 and full battery, dark, default text size; restored after), runs the picture tests, exports the attachments, compares each test's `shows` and `whole` with `shots.json`, crops (`sips`), strips the PNG to its image and color chunks, writes the HEIC (`sips`, 780 pixels for a full-width iPhone crop), checks the HEIC holds only the encoder's technical tags, writes the manifest and `review.html` (in the work folder). `--out DIR` for a trial, `--dry-run`, `--only`, `--still`.
- **`scripts/manual_tool.py`:** validates `shows` (required) and `whole` (a reason in words), refuses unknown keys, and requires each picture's test function in the right file. A picture no topic uses yet is a note before the release and an error with `--release`: MW writes the steps after MP lists the pictures (20.5).
- **`scripts/test-check-manual.sh`:** ten new cases (180 in all). **`manual/FORMAT.md`**, **`docs/TESTING.md`** ("The manual's pictures"): the keys, the tests and the script.
- **`store/screenshots/source/viewfinder-creek.heic`** (owner, 2026-12-06): the store's still, made from the owner's RAW photo taken with the app (`photo-2026-11-22-1623.dng`, kept outside the repository). Checked before: no people, screens, documents or readable house numbers or plates (two distant houses and a parked car at the right edge); the DNG had no location, maker, serial or owner fields, only its pixel tags and the app's C2PA manifest with the anonymous signer. The still is the picture decoded by macOS's ImageIO, turned upright, scaled to 1206 × 1608 (the iPhone viewfinder's pixels) and written as HEIC with no metadata (270 KB); its properties were read back to confirm. The capture script uses it by default. Recorded in `THIRD_PARTY.md` (design 11.2), as the project's own photo.
- **`scripts/ui-test-shards.txt`:** the 44 iPhone picture tests, at twice their local time with "e"; on iPad 4e (skipped).

## The trial captures (2026-12-06, slot 3)

- Without the still: a subset of 4, then all 44 iPhone pictures once. 38 were captured; 6 tests failed and were fixed, then those 6 passed and were captured.
- The fixes:
  - Q's Flash and Light tiles exist only on a lens with a flash (the `burst` scenario's).
  - When Magnify's Q was left open it covered the Focus readout, so Q is now closed first.
  - Four controls the steps name are drawn under 44 points (below).
- With the still (`viewfinder-creek.heic`): all 44 iPhone tests passed. The pictures were checked by eye: the creek fills the viewfinder, the status bar reads 9:41, and every crop holds what its step names.
  - The four expected-failure tests first ended before attaching, because an expected failure stops the test. The known-small checks now run after the attachments; a re-run of those four plus Storage (its crop margin was widened to 32) captured all five.
  - App copies: 726 KB in all.
- **Size budget:** with the photo in the viewfinder, `camera-whole-screen`'s HEIC was 170 KB at quality 70, against the 60 KB per-picture budget. Owner decision (2026-12-06): the budget stays at 60 KB, and pictures fit it by lower quality. The script now steps the quality down from `--quality` (70) by 5, then by 1 within 10% of the budget, to a floor of 20, keeps the 780-pixel width, and records each picture's quality in the manifest. A picture over budget at 20 fails the capture.
- Trial 6 (all 44 iPhone pictures, with the still): all captured, 659 KB in all. Two pictures stepped down: `camera-whole-screen` to quality 24 (56,532 bytes) and `camera-grid-level` to quality 64 (56,418 bytes). None reached the floor. Checked by eye: text, controls, the grid and the level stay sharp, and only the photo's darkest shadows soften. The other 42 stay at quality 70; the largest is `camera-focus-lock` at 53,195 bytes.
- The 6 watch pictures: built, not run then (slot 1 was taken); taken on 2026-12-07 (below).
- Output is in the scratchpad's `MP-work/trial2` to `trial6` and is not committed.

## The watch pictures (2026-12-07, slot 1)

- All 6 watch tests passed on `n110 watch` (Apple Watch Series 12 46mm, watchOS 27.2) with the simulated phone, and each picture was checked by eye: the status, the button and the Delay list are sharp and read plainly.
- Each is the whole screen, 416 × 496 pixels (two pixels a point, not scaled), dark, at quality 70; none needed a lower quality:

  | Picture | HEIC | PNG |
  | --- | --- | --- |
  | `watch-ready` | 7,808 bytes | 18 KB |
  | `watch-delay` | 6,586 bytes | 23 KB |
  | `watch-last-result` | 9,513 bytes | 21 KB |
  | `watch-burst-start` | 7,443 bytes | 18 KB |
  | `watch-status-unreachable` | 13,958 bytes | 28 KB |
  | `watch-status-unavailable` | 14,591 bytes | 26 KB |

- **Committed:** five of them, with their manifest entries. `manifest.json`'s `appVersion` is 1.0.0, the branch's `MARKETING_VERSION`; the release capture of the iPhone pictures writes it again.
- **Held back: `watch-ready`.** It is the only watch picture a topic uses yet (`watch-remote`). Once it is captured, the topic's figure caption counts toward its words, and `watch-remote` has 251, one over the 250 limit, so `build-manual.py` refuses to write the app's file. For MW: take one word out of `watch-remote` (for example "the bottom of the watch's screen" to "the bottom of the screen" in step 3 of "Take a photo"). Then capture it with `scripts/capture-manual-shots.sh --only watch-ready` (slot 1) and run `scripts/build-manual.py`.
- **The watch clock:** `simctl status_bar` has no overrides on watchOS, so the watch pictures show the Simulator's time (12:22 and 12:23), not 9:41. Nothing is drawn over it.

## For the integrator and the owner

- **Controls under 44 points: hand-offs** (accessibility findings, the coordinator's call of 2026-12-06). Each needs a hit area and accessibility frame of at least 44 × 44 points without changing its drawing (a frame or `contentShape` on the hit area). The four files are ML's in wave 4 (its "?" toolbar items), so they are not changed here:
  - `Sources/NopeUI/AppearanceSheet.swift`: Done (`appearance.done`) is 36 × 36. Next to ML's "?" in the same toolbar.
  - `Sources/NopeUI/ComparisonScreen.swift`: the Divider slider is 31 high (`.frame(minHeight: NopeSize.minTarget)` on the slider).
  - `Sources/NopeUI/ProToolsSheet.swift`: the Exposure Mode picker row (`exposure-mode`) is 34 high.
  - `Sources/NopeUI/PresetsScreen.swift`, `PresetRow`: a saved preset's button (the preset's name) is 20 high; the frame should be the row's.
  - **The check:** the picture tests name all four in `shows` (and `shots.json` does), so rule 3 measures them. Until each is fixed it is listed in `ManualShotsUITests.underMinimumTargets` and measured as a strict expected failure; when a fix lands the test fails until its entry is removed, so the list can't go stale.
- **MW:** the word in `watch-remote` above; and each of the 42 pictures no topic uses yet needs its step (`![alternative text](shot:<name>)` with a caption).
- **`review.html`** is written to the capture's work folder, not `manual/shots/`, so nothing untracked is left in the repository.
