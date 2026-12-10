# Group G: Share a copy, and file names (#132, #133)

Branch `n110-G`, from `int-1.1.0` at `2e47db1` (group E's save queue and the Half-Press removal included). Plan: [1.1.0.md](../1.1.0.md), 3.9, 3.10, 5.4, 5.9 and 5.10; decisions 36 to 41. Design: [release-1.1.md](../../design/release-1.1.md), sections 7 and 8, and the figure `release-1.1/share-copy.svg`.

The commits come in two series. The settings come first (When Sharing and Neutral File Names, their rows, their search entries). The share and the names follow.

## What changed

### Settings (first commit series)

- **`NopeCore/NopeSettings.swift`:** `whenSharing` (`WhenSharing`: `asSaved`, the default; `withoutOptionalDetails`; `askEachTime`) and `neutralFileNames` (off by default), each stored under its own key. Both are in the Lock Screen camera's snapshot. No preset stores or changes either (`presetExcludedKeys`). Factory Defaults sets When Sharing to As Saved, except through an assistant. It leaves Neutral File Names as it is (decision 40).
- **`NopeUI/WhenSharingSettingRow.swift`** (new): the page with the three choices and the footer (strings 101 to 103). The row is in Settings › Privacy, after Sign Each Photo (`SettingsScreen.swift`).
- **`NopeUI/PrivacySettingsView.swift`:** the Neutral File Names switch under Date and Time, with string 292. Remove All Optional Details leaves it as it is.
- **`NopeUI/SettingsSearch.swift`:** both entries and their keywords.

### The share (#132)

- **`NopeCore/SaveSettings.swift`:** `whenSharing` and `neutralFileNames` are carried with the save settings, so the model reads them without `NopeSettings`. They are never encoded (they are left out of `CodingKeys`). `NopeSettings` sets them at launch and on each change.
- **`NopeCore/SessionPhotos.swift`:** the saved files of the newest photos are held in memory only, up to `maximumHeldFileBytes` (128 MiB) in all. Holding a newer photo's files releases the oldest beyond the limit. A photo larger than the limit on its own isn't held. They are released with the previews when the app leaves the foreground and on a memory warning (decision 36 (a)).
- **`NopeCore/ShareCopy.swift`** (new): the share as a pure state machine (screens, events, effects). It covers the share step, the location confirmation (decision 39), making the copy, the summary, the failures, staging, the sheet and the end. It also defines the `SharedFileStaging` protocol.
- **`NopeCore/CameraModel+Share.swift`** (new): `canShare`, `holdSavedFiles(_:)` (foreground only), `beginShare(of:)`, `canShare(_:)`, and `perform(_:)`, which runs the effects. The copy is made off the main actor.
- **`NopeCore/ShareWithoutDetails.swift`:** `Copy`, `Failure`, `Outcome`, `holdsAnOptionalDetail`, `held(_:in:)`, and the `Summary` with one row per optional detail. `held` skips empty text and the DNG's blank date (`MetadataPlan.unknownDateTime`). Without that, every DNG copy failed its own check.
- **`NopeCore/PhotoSaver.swift`:** `detailFreeCopies(of:metadata:)`. Each copy must pass four checks, and a copy that fails any of them is never shared:
  - the verifier, with the unsigned allowlist of Remove All Optional Details and the saved RAW bytes;
  - `holdsAnOptionalDetail`;
  - the image data check (`CopyImageData.account` by default; a simulated pipeline passes its own);
  - the same format as the saved file.

  `saveReturningFiles` returns the files exactly as they were added to Photos. The init gains `shareStaging` and `copyImageDataCheck`.
- **The copy writers** (earlier commits on this branch): DNG, HEIF and JPEG. The DNG writer is byte-level and is fuzzed.
- **`NopeCapture/ShareStaging.swift`** (new): writes the files under their export name into a reserved, randomly named folder in the `NopeShare` temporary folder, with complete protection. They are removed when the share ends, and the next launch sweeps the folder.
- **NopeUI:**
  - `ShareCopyViews.swift` (new): `ShareSession`, `ShareButton`, `ShareFlowSheet`, `ShareOptionRow` and `ShareUnavailableLine`.
  - `ShareWithoutDetailsSummary.swift` (new): all of the share's strings (`ShareText`), the summary and the file name row.
  - `ShareSheet.swift` (new): the system share sheet, anchored to Share…, without Copy, Save Image, Assign to Contact and Print (decision 38). A Debug build adds the hidden element `share.sheet.record`.
  - `PhotoViewer.swift`: Share… in all three arrangements, string 106 under the controls while it is unavailable, and a Share accessibility action on the photo. There is no Share… in the Lock Screen camera (the saver there has no share staging; device check 15 decides whether it is ever offered there).

### The names (#133)

- **`NopeCore/ExportFileName.swift`** and **`NeutralFileName.swift`** (new): a dated name (`2026-11-22 14.03.07`), from `DateTimeOriginal` or else `DateTime` as read back from the finished file. Otherwise the name is 8 random characters from `23456789ABCDEFGHJKMNPQRSTUVWXYZ`. Neutral File Names makes every name random. The extensions are `dng`, `heic` and `jpg`. A pair shares one name.
- **`NopeCore/PhotoFile.swift`**, **`NopeCapture/PhotoKitMapping.swift`**, **`PhotoKitLibrary.swift`:** each asset gets its name, set as `PHAssetResourceCreationOptions.originalFilename`.

### Debug tools (App, Debug builds only)

- `SimulatedSaving.swift`: the simulated developer writes copies. `-NopeSimulatedShare slow|fails|readBackFails` simulates the conditions the share's UI tests need (slow is 6 s).
- `SimulatedCameraLaunch.swift`: the simulated saver gets `ShareStaging()` (none for the Lock Screen camera) and the simulated image data check.

## For the integrator

Items 1 to 3 were applied on this branch after the merge of `int-1.1.0` at `8fe4c995` (commit "hold the saved files, and give the app its share staging"). Items 4 to 6 stay for groups K and MW and the device checks.

1. **`Sources/NopeCore/CameraModel.swift`**, `save(_:lens:takenAt:settings:captureDuration:)` (group E's save queue). Three lines change:

   ```swift
   let result: Result<(saved: SavedPhoto, files: [PhotoFile], preview: PhotoPreview?), CaptureError>
   // …
   try await saver.saveReturningFiles(
       photo, settings: settings, captureDuration: captureDuration,
       distortionCorrection: distortionCorrection(of: photo)))
   // …
   case .success(let saved):
       // …
       keepInSession((saved.saved, saved.preview), lens: lens, takenAt: takenAt)
       // The saved files stay in memory so the photo can be shared (issue #132).
       holdSavedFiles(saved.files)
       captureStatus = .saved(saved.saved)
   ```

   `holdSavedFiles` holds the files for the newest session photo, which `keepInSession` has just added. Bracket frames were left as they were (not held, so Share… was unavailable for them, with string 106). Superseded by the owner's decision of 2026-12-09 (item 32, "Hold them"): the frames of a burst, an astro run and an exposure or focus bracket hold their files like single photos (`CameraModel.holdSeriesFrameFiles`), within the same 128 MiB limit, and nothing is held while memory is low. Without this change Share… is always unavailable. The `HeldFilesTests` model tests and every share UI test need it. This branch's test runs had it applied locally.
2. **`App/NopeApp/NopeApp.swift`**, `makeSaver`: pass `shareStaging: ShareStaging()` to `PhotoSaver` for the app. Leave the Lock Screen camera's saver (`NopeCaptureExtension`) without it. Without this, the real app offers no Share….
3. **`App/NopeAppUITests/SettingsUITests.swift`**, `settingsRootRows`: add `"settings.whenSharing"` after `"settings.signEachPhoto"`. Applied locally for this branch's runs.
4. **AGENTS.md, "Photos never linger" (decision 37 (a), group K):** add "The files of the newest photos may stay in memory, never on disk, so that they can be shared; they are released when the app leaves the foreground. A copy being shared is a temporary file with complete file protection, removed when the share ends and at the next launch." The code also releases them on a memory warning and past the 128 MiB limit (decision 36 (a)). Group K may want to say so.
5. **Group K and the manual:** `docs/PRIVACY.md` (strings 119 to 121, as far as device check 15 passed), the manual's topics on Share… and on When Sharing, and `docs/api` for the new public symbols (`ShareCopy`, `ExportFileName`, `NeutralFileName`, `WhenSharing`, `SharedFileStaging`, `ShareStaging`, and the `PhotoSaver` and `CameraModel` additions).
6. **`Tests/NopeUITests/ManualCoverageTests.swift`** (changed on this branch, because the test fails without it): `settings.whenSharing` and `settings.details.neutralFileNames` are in `awaitingTopics`, and `settings.whenSharing` and `sheet.shareFlow` are in `awaitingScreens`. Group MW removes them when the manual's share topic names them.
7. **`scripts/ui-test-shards.txt`:** the new tests are in it, at twice their local time with an "e" (see Tests).

## Not built, and open

- **Strings 107a and 107b are not built:** DNG is included in Without Optional Details (decision 7, with the fuzzed writer). If device check 15 fails for DNG, RAW is left out in code and those strings come back.
- **A signed HEIF:** the copy is always unsigned. `CopyImageData.account` checks the copy's image data against the saved file's. A HEIF whose signature box the account can't place would be refused (fail closed), and the share says so (string 34). The honesty test (`ShareCopyHonestyTests`) runs every signed case through the real pipeline. Watch it on a device.
- **The 128 MiB limit is provisional:** device check 15 measures memory with the files held (plan, 4.5, row R9).
- **Device check 13:** the name Photos keeps, for each combination of Date and Time and Neutral File Names.
- **Device check 15:** this includes the share routes, the names and dates they keep, and the actions the sheet offers. It also covers a share canceled and a large share with the phone locked part-way, and whether the Lock Screen camera can present a share sheet. Also check whether the share sheet survives the viewer closing on background or lock: the viewer ends the share when it goes away (`onDisappear`), which closes the sheet and removes the files.

## Review (2026-12-05)

Changed after the code review, on this branch:

- **A finished effect reaches only its own share** (`ShareCopyViews.swift`, `ShareSession`): a copy canceled while it was made could finish during the next share and be taken as that share's copy, so the photo shared was not the photo shown. Each effect now remembers its share, and `ShareCopy` takes copies only of its own files.
- **The privacy cover is over the share step and the summary** (`ShareFlowSheet`, `PrivacyCoverRule.Screen.share`; issue #136). It was missing.
- **The DNG byte account** counts image data that is compared with nothing as left over: strips beside IFD0's tiles, tiles or a `JPEGInterchangeFormat` picture in a preview's directory, and image data in any other directory.
- **A blank date holds no date however it is padded or trimmed** (`ShareWithoutDetails.held`), as the allowlist's blank date rule already says. Before, a saved DNG whose blank `DateTime` was neither empty nor the standard's 19 characters read as holding a date.
- **The files are written off the main actor** (`CameraModel.perform`), like the copy.
- **Tests:** `ShareSessionTests` (new, NopeUITests), cases in `ShareCopyTests` and `CopyImageDataTIFFTests`; UI: `testPrivacyCoverHidesTheShareStep` (new), and Ask Each Time answered As Saved with a location in `testAsSavedConfirmsAFileThatHoldsItsLocation`.

Left as built, for the device checks: with Date and Time kept and Neutral File Names off, photos taken in the same second get the same dated name (decision 41 names to the second).

## Tests

### New tests

- **Unit, NopeCore:**
  - `ExportFileNameTests`
  - `ShareCopyTests`: every screen and event, and a test that walks every event path of length 4 and checks that nothing is staged without its check
  - `ShareWithoutDetailsSummaryTests`
  - `PhotoSaverShareTests`: each check that fails closed, a custom image data check, the format guard, and the names given to Photos
  - `HeldFilesTests`: the limit, release on background and on a memory warning, and the model's share
  - `ShareSettingsTests`: added cases
- **Unit, NopeCapture:** `ShareStagingTests` and `PhotoKitFileNameTests`.
- **Unit, NopeSigning:** `ShareCopyHonestyTests`. It runs the real pipeline over 85 rows of the file compatibility matrix (signed and unsigned; RAW, HEIF, JPEG and pairs; locations). Every copy holds no optional detail and no signature, opens in ImageIO as its own type, and carries the saved image data byte for byte.
- **Unit, the copy writers** (earlier commits): DNG, HEIF and JPEG, with the DNG fuzz test.
- **UI:**
  - `WhenSharingUITests`: 6 tests
  - `ShareCopyUITests`: 13 tests
  - `LeftoversUITests`: 2 more tests (the scans after a share and a canceled share, and the check that Copy is not offered)
  - All 21 are in `scripts/ui-test-shards.txt` at twice their local iPhone time, with an "e". `scripts/ui-test-shards.sh check` passes.

### Results (2026-12-05, iOS 27.2 Simulator, Xcode 27.2)

These runs had the integrator's lines 1 and 3 applied locally.

- **Build:** `build-for-testing` passes for the package and for the app with its UI tests.
- **Unit tests,** on the iPhone slot, with coverage and the atomic counters: 2,130 tests, all pass (344, 59, 74, 1,489 and 164). The one known issue is the base's own `WaitUntilTests` case. `scripts/check-coverage.sh`: 100% of lines and regions:

  | Module | Lines | Regions |
  | --- | --- | --- |
  | NopeCore | 11,264 | 6,063 |
  | NopeCapture | 1,093 | 489 |
  | NopeDevelop | 1,059 | 658 |
  | NopeSigning | 413 | 220 |
- **Repository checks:** `check-architecture`, `check-localization`, `check-security` and `check-manual` pass. `check-repo` fails only on `llms.txt` not listing the notes files, as for the other groups.
- **UI tests,** once each with `scripts/run-ui-test-shard.sh --only` (no retry):
  - **Final branch (`2e47db1` base):**
    - iPhone: the 21 new tests and all 17 of `SettingsUITests`. 37 passed; 1 skipped (iPad only).
    - iPad: the 21 new tests. 21 passed.
  - **Affected existing tests, on the `ef47fc6` base** (same G code): 60 tests:
    - every test in `PhotoViewerUITests`, `SettingsUITests`, `PhotoDetailsUITests` and `StandardFileTagsUITests`;
    - the three earlier `LeftoversUITests`;
    - the five Settings audit walks (`testSettingsScreensPassAccessibilityAudits`, `testSettingsAtTheLargestTextSize`, `testSettingsInRightToLeftLayout`, `testSettingsAtTheLargestTextSizeInTheLightSetting`, `testNightModeSettingsScreensAtTheLargestTextSize`);
    - `testFormatsAndPrivacySwitchesFollowTheRules`, `testPrivacyCoverHidesTheViewer` and `testPrivacyCoverHidesPhotoDetails`.

    Results: iPhone 57 passed, 3 skipped (iPad only). iPad 58 passed, 2 skipped (iPhone only).
  - **Failures fixed along the way**, all in the new tests' own code:
    - The step and the summary draw only the rows on screen, so the tests now scroll to each row.
    - The share sheet is a card over the viewer: the test closes it with a tap on the photo, not with a drag, which closed the viewer.
    - Settings set by launch arguments outlast Factory Defaults, so that test sets them in the app.
    - A search result for a page opens the page.
    - On iPad, clearing the search field ends editing.
    - A switch is found again after an audit scrolls the list.
- **Not run:** the full shards and the watch tests (integration).
