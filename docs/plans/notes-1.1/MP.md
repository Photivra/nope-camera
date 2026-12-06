# Group MP: the manual's pictures, tooling (#193)

Branch `n110-MP`, from `int-1.1.0` at `cdd3ee69`. Plan: [1.1.0.md](../1.1.0.md), the MP row of 5.4e and 5.9. Design: [manual-1.1.md](../../design/manual-1.1.md), sections 11 and 20.5.

**This branch builds the tooling only.** The owner decided on 2026-12-06 that the final pictures are taken after K part 2 (the string sweep) and the rest of ML (a "?" on every page and sheet), which change the screens. No picture is committed to `manual/shots/` or `Sources/NopeUI/Resources/Manual/images/` here.

## What changed

- **`manual/shots.json`:** the 50 pictures of design 20.5 (44 iPhone, 6 watch; the limit is 50), each with `shows` (the controls the step names) and, where the crop may be most of the screen, `whole` with its reason. The 8 existing entries keep their words.
- **`App/NopeAppUITests/ManualShotsUITests.swift`:** one test per iPhone picture, `testManualShot<Name>`. Each reaches the screen as the topic's steps say, checks the three rules of 20.5 (each `shows` element wholly inside the crop; at most 45% of the screen's height without `whole`; no wider than the screen and each named control at least 44 points each way), then attaches the screen and a JSON record of the crop. Skipped on iPad (the pictures are iPhone and watch, M6).
- **`App/NopeWatchUITests/ManualShotsWatchUITests.swift`:** the 6 watch pictures, the whole screen each.
- **`scripts/capture-manual-shots.sh`:** builds, sets the capture settings (status bar 9:41 and full battery, dark, default text size; restored after), runs the picture tests, exports the attachments, compares each test's `shows` and `whole` with `shots.json`, crops (`sips`), strips the PNG to its image and color chunks, writes the HEIC (`sips`, 780 pixels for a full-width iPhone crop), checks the HEIC holds only the encoder's technical tags, writes the manifest and `review.html` (in the work folder). `--out DIR` for a trial, `--dry-run`, `--only`, `--still`.
- **`scripts/manual_tool.py`:** validates `shows` (required) and `whole` (a reason in words), refuses unknown keys, and requires each picture's test function in the right file. A picture no topic uses yet is a note before the release and an error with `--release`: MW writes the steps after MP lists the pictures (20.5).
- **`scripts/test-check-manual.sh`:** ten new cases (180 in all). **`manual/FORMAT.md`**, **`docs/TESTING.md`** ("The manual's pictures"): the keys, the tests and the script.
- **`scripts/ui-test-shards.txt`:** the 44 iPhone picture tests, at twice their local time with "e"; on iPad 4e (skipped).

## The trial capture (2026-12-06, slot 3, no still)

- A subset of 4, then all 44 iPhone pictures once: 38 captured; 6 tests failed and were fixed, then those 6 passed and were captured. 44 of 44 iPhone pictures are captured by the current code. App copies: 373 KB in all, the largest 26 KB (budget 60 KB each, 2 MB in all).
- The fixes: Q's Flash and Light tiles exist only on a lens with a flash (the `burst` scenario's); Magnify's Q left open covered the Focus readout (Q is closed first); four controls the step named are drawn under 44 points (below), so the picture keeps them in the crop but does not name them in `shows`.
- The 6 watch pictures: built, not run. Slot 1 (the watch) was held by group X the whole time.
- Output: the scratchpad's `MP-work/trial2` and `MP-work/trial3`, not committed.

## For the integrator and the owner

- **Controls under 44 points** (rule 3, accessibility frames): Appearance's Done (`appearance.done`, 36 × 36; T2's sheet), the comparison's Divider slider (31 high, the system slider), the saved preset's name in Presets (20 high; its row may be the target), Pro Tools' Exposure Mode row (34 high). Owner or the groups that have those files to decide whether these are findings.
- **The store's still** (`-NopeSimulatedViewfinderImage`) is not in the repository: `store/screenshots/source/` does not exist yet. The capture takes it with `--still`; without it the pictures show the simulated gray picture. `THIRD_PARTY.md` is unchanged.
- **MW:** each of the 42 pictures no topic uses yet needs its step (`![alternative text](shot:<name>)` with a caption).
- **`review.html`** is written to the capture's work folder, not `manual/shots/`, so nothing untracked is left in the repository.
