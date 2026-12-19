# Group UD of release 1.2.0: the package's defaults, and this app's configuration

Group UD of the developer base (#206) covers:

- decision 209's list of the package's defaults;
- decision 210, the develop step's processing switches;
- decision 211, items A1 to A16, and its questions 4, 5 and 7;
- decision 212, this app's configuration in `App/NopeUI/Configs/`.

It was built on branch `db-UD`, from the tip of group UM. Its rule is that Photivra Nope Camera's output stays byte for byte the same: its files, its metadata for every switch combination, its strings and its Home Screen name. This note is removed before the release pull request.

## What was built, by area

### Brand and the package's leftovers

- **9b5351db.** `NopeBrand`'s init now takes all five names; it no longer derives any of them. The deviation is described under "What needs the maintainer".
  - `BuildInfo.commitURL(source:)`: the source address is the app's.
  - `FeedbackMessage.address`: the app passes it (`AboutScreen.feedbackAddress`).
  - `SaveDestinationName` is removed.
- **9255385d.** `repo-checks.yml` runs `scripts/check-brand.sh` and its tests.

### Themes and Help out of NopeCore

- **5eb8c7fd.** `App/NopeUI/Logic/NopeTheme.swift` now holds:
  - `NopeTheme`, its palettes and state, and the mark's colors;
  - `NopeSettings.theme` and `setTheme`.
- `NopeRGB` is new in NopeCore.
- `AppearanceIdentifier` is an open identifier with `.custom`.
- `App/NopeUI/Logic/HelpScreen.swift` is the new home of `HelpScreen`.
- `check-architecture.sh` allows colors in `Logic/NopeTheme.swift`, and has a failing case for any other logic file that writes a color.

### No package defaults (decision 209)

- **96652ad6, 4d0a40a6 and fe451bc0.** `NopeConfiguration` has no `.standard`, and every field is required.
  - `MetadataPolicy.standard` is renamed `.documented`.
  - The `metadataPolicy:` argument of `PhotoSaver` and the `policy:` argument of `MetadataPlan` are now required.
  - Removed:
    - `MetadataItem.isOnWhenCustomizing`;
    - the package's list of items on when customizing;
    - `NopeSettings.init(defaults:)`.
  - `NopeSettingsSnapshot.empty` is new.
  - `CaptureRequest.unkeptPlan` is the placeholder plan for a request whose files are not kept.
- Test fixtures:
  - `Tests/NopeCoreTests/TestConfiguration.swift`: `NopeConfiguration.test`, 1.1.0's values written out;
  - `App/NopeAppUnitTests/TestConfiguration.swift`.

### The factory camera at first launch (decision 202, hand-over of 2026-12-19)

- **df7a5e8b.** `CameraModel.restoreCamera(from:)` applies an app's factory camera once the lens's capabilities are known, then restores the drive mode.
  - `NopeApp` and `NopeCaptureExtension` call it.
  - Tests are in `FactoryCameraLaunchTests`.

### AGENTS.md in two parts, and checks in two scopes (decision 211, questions 4 and 5)

- **4b78a933.** AGENTS.md is split into "The package's guarantees" and "Photivra Nope Camera's own rules".
  - Rule 3 names `App/NopeUI/Configs/CaptureConfig.swift`.
  - Rule 2 says `Logic/` and `Configs/` are gated at 100%.
- **33ca35c6.** `check-security.sh` and `check-no-ai.sh` take `--scope package|app`.
  - With no option, both scopes run.
  - Each scope has passing and failing cases of its own.

### `App/NopeUI/Configs/` and every factory value written out (decisions 211 question 7, and 212)

- **4381ee9f.** `App/Brand/` moved into `App/NopeUI/Configs/`:
  - `BrandConfig.swift`;
  - `Brand.xcconfig`, included from `Config/Base.xcconfig`;
  - `README.md`.
- New files in the folder:
  - `MetadataConfig.swift`;
  - `FactorySettingsConfig.swift`, with all 30 factory values written out;
  - `NopeConfiguration+App.swift`.
- `FactorySettings` (NopeCore) is new, with 30 required fields. `NopeSettingsSnapshot(factory:)` writes each key the way the setters store it.
- `check-coverage.sh` gates `App/NopeUI/Logic` and `App/NopeUI/Configs`.

### The copies' development (decision 210, item A12)

- **5cab6fc1 and 6b73f04e.** `DevelopmentOptions` (NopeCore) holds the copies' processing:
  - luminance and color noise reduction, sharpening and lens correction;
  - detail, moiré reduction, local contrast and local tone mapping.
- Each amount is kept within its range. `.neutral` is the one named value.
- `RAWDeveloper(options:)` and `NopeConfiguration.development` require it. Photivra Nope Camera's options, all off, are in `DevelopmentConfig.swift`.

### Generic camera model, DNG preview and viewer limits (items A14 to A16)

- **5fcabf54.** `MetadataTextOptions` (A14) carries the text written in place of the camera model. It refuses empty text and anything outside printable ASCII.
  - The text flows from `NopeConfiguration.metadataText` through `PhotoSaver` and `MetadataPlan`.
  - It reaches the allowlist's text rule, the read-back, the details and the share copy.
  - `MetadataPlan.genericUniqueCameraModel` is removed.
  - `CaptureRequest.unkeptPlan` keeps "Generic camera"; its doc comment says why.
- `DNGPreviewOptions` (A15) is `.none`, or `.jpeg(longestSide:maximumByteCount:)`, bounded to 64 to 4096 pixels and 16,384 to 4,194,304 bytes.
  - It flows through `MetadataPlan`, `MetadataAllowlist` and the verifier, which reports a preview the app turned off.
  - It also reaches `DNGPreviewWriter.addingPreview(to:jpeg:)`.
- `ViewerLimits` (A16) holds six bounded values. They flow through `PhotoSaver.viewer` to `SessionPhotos(decoder:limits:)`, `ImageIOPreviewer` and `ImageIOThumbnailer`. Held files stay in memory only, and are released on a memory warning and when the app leaves the foreground, as before.
- Photivra Nope Camera's values are "Generic camera" (in `MetadataConfig.swift`), and the following in `FilesConfig.swift`:
  - the preview: 1024 pixels and 300,000 bytes;
  - the viewer limits: 100, 20, 3072, 134,217,728, 156 and 0.9.

### Capture options and the fourth claim sentence (items A1 to A6 and A8 to A11, B25)

- **7138346f.** `CaptureOptions` (NopeCore) has these fields:
  - `raw` (zero shutter lag and responsive capture);
  - `processed` (quality, zero shutter lag, responsive capture, fast capture prioritization, constant color and content-aware distortion correction);
  - `stabilizesBrackets`, `preferredBayerFormats`, `processedContainer` and `preference`.
- Responsive capture without zero shutter lag is refused when the value is made. `.leastProcessing` (1.1.0's values) is the one named value.
- The options are mapped in NopeCapture: `CapturePolicy`'s switch functions, `PhotoSettingsFactory`, `LensCatalog` and `SystemCaptureHardware(brand:capture:)`.
  - B1 to B8 stay fixed for every app. A Bayer RAW photo is always taken at `.speed` and zoom 1.0, with every switch off and no ProRAW.
  - The single-frame check and the run-time fallback of zero shutter lag are unchanged.
- The fourth sentence (B25) uses the wording the maintainer approved on 2026-12-19: "Captured by \<app\> and processed by the device's camera."
  - The package chooses it for a processed photo that the app chose on a lens that can save RAW. The fact travels as `CapturedPhoto.isProcessedByChoice`, then `PhotoFile.isProcessedByChoice`, then `SignableFile.chosenProcessedHEIF/JPEG`.
  - The three sentences of today are unchanged, word for word.
  - The source type stays `digitalCapture`.
- Photivra Nope Camera's values are in `CaptureConfig.swift`. They equal `.leastProcessing`, with `.bayerRAWWhereAvailable`.

### Documentation

- `docs/PRIVACY.md`: the allowlist is `MetadataPolicy.documented`, and there is no package default. The text, preview and viewer values are described as this app's configuration.
- `docs/ARCHITECTURE.md`: how the capture options flow, and the sample configuration.
- AGENTS.md: as above. The app's rule on its copies now says the tone curve follows the person's Look, which is what the code does today (see A13 below).
- `App/NopeUI/Configs/README.md`: one row per file, and how a new file is kept out of NopeUI.
- `manual/facts.json`: two "compare" notes name the configuration in place of the removed symbol. The built manual is unchanged (`check-manual.sh` passes).

## What is left

- **A13, the tone curve amount, is not built.** It is stopped because it conflicts with this branch:
  - The plan's decision 211, question 2, says Photivra Nope Camera passes 0 "so its copies stay byte-identical". That assumes decision 207 / #353 (Neutral development only, no Standard look) has landed.
  - On this branch it has not. `DevelopedLook` still has `standard` (`boostAmount` 1, the default) and `flat` (0), and `NeutralDevelopment.apply` sets the amount from the look.
  - An app value of 0 would change every copy the Standard look makes today.
  - The look still sets the amount. A13 needs #353 first, or a decision on how an app value and the look combine.
- **A7, the camera's geometric distortion correction, is not built.** Reporting it as on needs a new `DistortionCorrection` case, which brings a new Honesty string (`ProcessingNote.swift`, `Honesty.xcstrings`). Honesty wording is a stop item. Geometric correction stays off everywhere.
- **Two estimates don't follow A11.** With `.processedAlways`, `DeviceStatus.bytes(for:settings:)`, `AstroHelper.startingExposure` and the interface still read `lens.supportsBayerRAW`. The files are right; the storage estimate and Astro's availability would not be. Photivra Nope Camera passes `.bayerRAWWhereAvailable`, so nothing changes for it.
- **The About screen's licence sentence waits for the licence wording** (decision 186 (c), drafted in group PK and reviewed by a lawyer). No licence text was changed: `LICENSE`, `NOTICE`, `CONTRIBUTING.md`, `GPL-3.0.txt`, `NOTICE.txt` and the About sentence are as they were.
- **Left for integration:**
  - `docs/api/` must be regenerated (`scripts/check-docs.sh <dd> --write`);
  - the CHANGELOG entry;
  - Package.swift needs no change.
- **The tests have not run.** No Simulator was booted. Every test compiled; none has run. The coverage figures rest on reading the tests until the runs below pass.

## Checks

Each check was run on the final commit of `db-UD`.

| Command | Result |
| --- | --- |
| `xcodebuild build-for-testing -scheme NopeKit-Package -destination 'generic/platform=iOS Simulator'` | Passed |
| `xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeUI -destination 'generic/platform=iOS Simulator'` | Passed. The one line "failed with exit code 0 but produced no further output" comes from warnings in unchanged test files |
| `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -destination 'generic/platform=iOS'` | Passed |
| `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeWatch -destination 'generic/platform=watchOS'` | Passed |
| `scripts/check-repo.sh`, `check-architecture.sh`, `check-security.sh` (both scopes), `check-no-ai.sh` (both scopes), `check-brand.sh`, `check-manual.sh` | Passed |
| `scripts/check-docs.sh <dd>` | No DocC warning and no missing comment, in the package or in `App/NopeUI`. It then stops at "docs/api/ is out of date", as expected: `docs/api/` is a shared file, regenerated at integration with `--write` |
| `scripts/test-*.sh` (29 scripts) | 28 passed. `test-check-site.sh` stopped before its cases because `site/node_modules` is not installed on this checkout (`npm ci --ignore-scripts` in `site/`); no site file changed |

## Byte-identity evidence

- **Configuration pins.** `App/NopeAppUnitTests/AppConfigurationTests.swift` pins every value Photivra Nope Camera passes against 1.1.0's literals:
  - the brand's five names and its address;
  - the policy, `.documented`, and the seven items on when customizing;
  - all 30 factory settings, and a fresh install read against the built-in values;
  - the factory camera;
  - the development options, all off;
  - "Generic camera";
  - the preview, 1024 pixels and 300,000 bytes;
  - the six viewer limits;
  - every capture field, and the fact that no lens is processed by choice.
- **Package tests.**
  - `FactorySettingsValuesTests` shows 1.1.0's factory values equal the built-in values, key by key, and that the snapshot writes every key.
  - `NeutralDevelopmentTests.theNeutralOptionsAre110sDevelopment` shows the neutral options set exactly the decoder values the package set before.
  - The capture fixtures write out 1.1.0's `leastProcessing` and `bayerRAWSession` switches, and the mapping tests hold them.
  - `FilesAndTextOptionsTests` and the existing metadata tests run on the fixture's "Generic camera" and 1024 / 300,000 preview, so today's tag sets still hold.
- **Strings.** No string catalog changed, and the built manual is unchanged. The three claim sentences are as before; the fourth needs a configuration Photivra Nope Camera doesn't pass.
- **Home Screen name.** `Brand.xcconfig` is unchanged apart from its path and comment. The built app's `CFBundleDisplayName` is "nope.".

## Hand-overs

- **Group SG, `PhotoSaver.swift`:**
  - `metadataPolicy:` has no default.
  - New required `metadataText:`, `dngPreview:` and `viewer:`, stored as properties.
  - `plan(for:)` passes them to `MetadataPlan`.
  - `saveReturningFiles(previewPixelSize:)` is `Int? = nil`, meaning the app's size.
  - The detail-free copy passes the plan's generic model.
  - `previewed(...)` reads `plan.dngPreview.jpeg`.
  - `DNGPreviewing.addingPreview(to:jpeg:)`.
  - In `buildFiles`, the processed file carries `isProcessedByChoice: photo.isProcessedByChoice`.
- **Group UL:**
  - The option lists, timings and the viewfinder's look (A17 to A19) are untouched.
  - New files in `App/NopeUI/Configs/` must be listed in the NopeUI exception set (`E10000000000000000000E02`) one by one. A folder name there does not exclude its files; this was checked by the object files built.
- **Group DG:** the folder's README is the starting point of the page on customizing an app.

## What needs the maintainer

1. **A13** (above): decide whether it waits for #353, or how an app's tone curve amount and the person's Look combine.
2. **A7** (above): reporting geometric correction as on needs Honesty wording first.
3. **IPTC source type** (decision 211, question 9). The IPTC Digital Source Type vocabulary has `computationalCapture`, defined as capturing several frames and merging them into one, including the HDR processing of phone camera apps (<https://cv.iptc.org/newscodes/digitalsourcetype/computationalCapture>). That fits a processed photo at `.balanced` or `.quality`. The package can't tell whether the camera merged frames, so it stays `digitalCapture` as the plan says.
4. **`SaveSettings()` in the factory values** is kept as one value. Writing out the RAW pairing, mirroring and file options separately would store optionals that are nil today, which changes the stored JSON.
5. **`NopeBrand` names no longer derived:** an app passes all five.
6. **The capture fields that run only on a device** (fast capture prioritization, lens stabilization in a bracket) are in `SystemCaptureHardware`, outside the coverage gate. They need the device check before the release.
7. **Notes from the AGENTS split:**
   - the security rules other than the guarantees still read both scopes;
   - Battery stays under "Code";
   - only `CaptureConfig.swift` is named in rule 3;
   - part two describes the values decisions 210 and 211 set, so it is worth a read.

## The later runs

Run these on the maintainer's Mac when the Simulator is free, with `<sim>` an iPhone Simulator destination:

```sh
xcodebuild test -scheme NopeKit-Package -destination '<sim>' -enableCodeCoverage YES -derivedDataPath /tmp/ud-pkg
xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI -destination '<sim>' -enableCodeCoverage YES -derivedDataPath /tmp/ud-app
scripts/check-coverage.sh /tmp/ud-pkg --app /tmp/ud-app
```

Then run the UI short lane: the Appearance, Presets, About and Settings-at-launch UI test files, and the Lock Screen camera's (`scripts/run-all-tests.sh --affected <base>` picks them).
