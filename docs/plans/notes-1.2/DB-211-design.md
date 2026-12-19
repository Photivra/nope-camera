# Developer base: design for decision 211, configuration belongs to the app (#202, #206)

Plan: the 1.2.0 developer base plan, decisions 175 to 210.
Earlier notes: [DB-209-design.md](DB-209-design.md) (section 2 holds the defaults; section 7 the answered questions), [DB-wave2-design.md](DB-wave2-design.md), [DB-wave2-XS.md](DB-wave2-XS.md).

**Decision 211 (the maintainer, 2026-12-19).** "anything that is just a config we should not block. simply just use nope config setup for our app." Earlier the same day: "The idea is nope api is flexible for other apps to be built on.. that may or may not wish to keep nopes policies". Read together: a rule in the package that is only configuration becomes app-settable, with no package default, and Photivra Nope Camera supplies its own configuration from the app. That configuration keeps today's behavior byte for byte.

**Decision 212 (the maintainer, 2026-12-19).** Every configuration Photivra Nope Camera passes to the package lives in one folder, `App/NopeUI/Configs/`, one Swift file per configuration, with a README. It replaces `App/Brand/`. This note names the file each value belongs in; the file names are proposals for the group that builds 212.

**How this note was made.** Read on branch `db-XS` at `5f09d801` (BR and XS) and on `int-1.2.0` at `50ed7d53` (XS and XD merged). File and line references are to `db-XS` unless marked *(int)*. Issue #353 and its two comments were read for decisions 206 and 207. Nothing was built, run, changed, committed or pushed. A statement about what AVFoundation, ImageIO, Core Image or a file format does that the code or its comments do not already cite is marked **Assumption**, with what settles it. The earlier answer "the package stays Bayer only" (2026-12-18) was given to this pass by the coordinator; it is not written in the plan or the notes on these branches.

## 0. In short

| | |
| --- | --- |
| Rules still fixed in the package after 209, 210 and XS | 50 listed below |
| (A) only configuration | 19. They move to the app's configuration in group UD |
| (B) more than configuration | 31. They stay as they are, each with what would break. 26 are fixed for every app; 5 sit behind a protocol the app passes, so an app can already replace them (section 9) |
| Already app-settable or already designed, listed for completeness | the metadata policy, the factory settings, the factory camera, the details on when customizing (209); lens correction, noise reduction and sharpening (210); a tone curve or table (208); the brand's texts (BR) |
| UD's size | M (about 4 days) becomes about 13 to 14 days. Section 7 gives a split into two groups |
| Conflicts for the maintainer | 9 questions, section 10 |

The line between (A) and (B) used here:

- **(A)** is a value handed to AVFoundation, Core Image or ImageIO, or a number or text of the package's own, where every value the type allows still gives a file that opens, passes the read-back and carries nothing the policy does not allow.
- **(B)** is a rule where another value gives a file that does not open or is not written, lets data past the read-back, breaks a rule the platform states, or needs code that does not exist (a feature, not a value).

## 1. The shape

`NopeConfiguration` (NopeCore, `NopeConfiguration.swift:23`) stays the one value an app passes. After UD (209) it has four required fields. Decision 211 adds these, each required, each with no default:

```swift
public struct NopeConfiguration: Equatable, Sendable {
    public var metadataPolicy: MetadataPolicy            // 201, 209
    public var factorySettings: NopeSettingsSnapshot     // 202, 209
    public var factoryCamera: CameraSetup                // 209
    public var itemsOnWhenCustomizing: Set<MetadataItem> // 209
    public var capture: CaptureOptions                   // 211, section 2
    public var development: DevelopmentOptions           // 210, 211, section 3
    public var metadataText: MetadataTextOptions         // 211, section 4
    public var dngPreview: DNGPreviewOptions             // 211, section 5
    public var viewer: ViewerLimits                      // 211, section 5
    public var drive: DriveOptions                       // 211, section 8
    public var timing: TimingOptions                     // 211, section 8
}
```

- The new types are in NopeCore and import Foundation only. Where a value names an AVFoundation or Core Image setting, NopeCore has its own enumeration and the adapter module maps it, as `FlashMode+AVFoundation.swift` does today.
- The adapters take the part they need: `AVFoundationCaptureBackend(brand:capture:)`, `RAWDeveloper(options:)`, `PhotoSaver(…, configuration:)`. None has a default argument.
- **Named values, not defaults.** As `MetadataPolicy.documented` names the allowlist the package documents, each options type has one named value an app may pass: `CaptureOptions.leastProcessing`, `DevelopmentOptions.neutral`, and so on. An app must still write the name. For the factory settings, whether Photivra Nope Camera's file names the empty snapshot or writes every value out is question 7 (section 10).
- **Where Photivra Nope Camera's values are:** `App/NopeUI/Configs/`, one file per field (decision 212). Proposed names: `BrandConfig.swift`, `MetadataConfig.swift`, `FactorySettingsConfig.swift`, `CaptureConfig.swift`, `DevelopmentConfig.swift`, `FilesConfig.swift`, `DriveConfig.swift`, `TimingConfig.swift`, `ViewfinderConfig.swift`, and `NopeConfiguration+App.swift`, which puts them together as `NopeConfiguration.app`.
- **The proof that nothing changes,** in two halves, as 209 set up:
  - *Package tests* use a fixture, `NopeConfiguration.test` (`Tests/NopeCoreTests/TestConfiguration.swift`), with 1.1.0's values written out, and assert what each value produces against literals: the session's switches, the photo settings, the decoder's values, the tags.
  - *The app's unit tests* (`App/NopeAppUnitTests/AppConfigurationTests.swift`) assert that every field of `NopeConfiguration.app` equals the same literals. Together: Photivra Nope Camera's configuration gives 1.1.0's output.

## 2. Capture

Today every switch is one of two fixed values, `ProcessingSwitches.leastProcessing` and `.bayerRAWSession` (`CapturePolicy.swift:102`, `:121`), chosen at `CapturePolicy.swift:246`. `ProcessingSwitches` is internal to NopeCapture. The comparison shot uses a third, `.phoneProcessing` (`ComparisonCapture.swift:38`).

### 2.1 (A): only configuration

`CaptureOptions` has two parts, because Apple's rules for Bayer RAW (B1) leave fewer choices on a RAW session: `raw: RAWSessionOptions` and `processed: ProcessedCaptureOptions`, and the fields that apply to both. Photivra Nope Camera's values are in `App/NopeUI/Configs/CaptureConfig.swift`.

| # | Rule today | Where | Field, type and values | Photivra Nope Camera's value |
| --- | --- | --- | --- | --- |
| A1 | The processed fallback is taken at `.speed` | `CapturePolicy.swift:103`, `:443`; `PhotoSettingsFactory.swift:42`; `SystemCaptureHardware.swift:954` | `processed.qualityPrioritization: CaptureQuality` = `.speed`, `.balanced`, `.quality`. Applied only where the output's own maximum allows it | `.speed` |
| A2 | Zero shutter lag is asked for on a Bayer RAW session and never on the processed path | `CapturePolicy.swift:124`, `:105`, `:246` | `raw.zeroShutterLag: Bool`, `processed.zeroShutterLag: Bool` | `true`, `false` |
| A3 | Responsive capture follows zero shutter lag on a RAW session | `CapturePolicy.swift:125`, `:106` | `raw.responsiveCapture: Bool`, `processed.responsiveCapture: Bool`. `true` with zero shutter lag `false` is refused when the value is made (Apple's rule, `CapturePolicy.swift:265`) | `true`, `false` |
| A4 | Fast capture prioritization is never on | `CapturePolicy.swift:31`, `:69`; `SystemCaptureHardware.swift:1021` | `processed.fastCapturePrioritization: Bool`. Not offered on a RAW session: the single-frame check refuses it (B3) | `false` |
| A5 | Constant color is off | `CapturePolicy.swift:108`; `PhotoSettingsFactory.swift:45`; `SystemCaptureHardware.swift:960` | `processed.constantColor: Bool`. Not on a RAW session ("RAW requires it off", `CapturePolicy.swift:38`) | `false` |
| A6 | Content-aware distortion correction is off | `CapturePolicy.swift:109`; `PhotoSettingsFactory.swift:44`; `SystemCaptureHardware.swift:961` | `processed.contentAwareDistortionCorrection: Bool`. Not on a RAW session (B3 refuses it) | `false` |
| A7 | The camera's geometric distortion correction is turned off where it can be | `CapturePolicy.swift:110`; `SystemCaptureHardware.swift:990`; reported to the interface at `LensCatalog.swift:106` | `geometricDistortionCorrection: Bool`. `Lens.distortionCorrection` then reports what was set | `false` |
| A8 | Lens stabilization during a bracket stays at the system's default, off | `PhotoSettingsFactory.swift:76` | `stabilizesBrackets: Bool`, applied where `isLensStabilizationDuringBracketedCaptureSupported` | `false` |
| A9 | A lens's RAW format is the first Bayer format the camera lists | `LensCatalog.swift:83` | `preferredBayerFormats: [String]`, four-character codes in order of preference; the first one the lens lists is used, otherwise the first Bayer format listed. Only Bayer formats are looked at (B2) | `[]` |
| A10 | The fallback is HEIF where the lens offers HEVC, otherwise JPEG | `LensCatalog.swift:94`; `PhotoSettingsFactory.swift:36`, `:125` to `:134` | `processedContainer: ProcessedContainerPreference` = `.heifWhereAvailable`, `.jpeg` | `.heifWhereAvailable` |
| A11 | A lens with Bayer RAW always captures RAW; the processed path is only for a lens without it | `CaptureFormat.swift:25` to `:31` | `preference: CapturePreference` = `.bayerRAWWhereAvailable`, `.processedAlways`. With `.processedAlways` every lens behaves as a lens without RAW does today. Depends on question 1 | `.bayerRAWWhereAvailable` |

Notes on these:

- **Smart HDR, Deep Fusion and similar system processing have no switch of their own in this code.** The package turns them off through A1 (`.speed`), A4 and B4. **Assumption:** which named system feature each prioritization level allows is not stated in the code's citations; Apple's documentation of `AVCapturePhotoOutput.QualityPrioritization` settles it before the guide names any of them.
- **Evidence that A1's other values work on this pipeline:** the comparison shot already raises the output's maximum to `.quality`, takes one photo and puts the session back (`ComparisonCapture.swift:12` to `:16`, `:38`).
- **A2 and A3 keep their run-time fallback** (B3): a camera whose photo fails the single-frame check has zero shutter lag turned off for as long as the app runs (`CapturePolicy.swift:497` to `:524`).
- **A11 changes what the signed claim may say;** see B25.
- **The flash, the photo size, Shutter Sound and face-driven focus** are already the person's settings; their starting values come from the factory settings (202).
- **Full auto** is `CameraSetup.factory` (`CameraSetup.swift:205`), already a required input after UD (209, section 2). The session also starts each camera in continuous auto exposure, focus and white balance (`SystemCaptureHardware.swift:997` to `:1001`). **Assumption:** `CameraModel` applies the setup's manual values after the session starts, so those three lines need no option; UD's first-launch test (209) settles it.

**Tests.** `CapturePolicyTests`: each field at each value through `sessionConfiguration(for:)` and `PhotoSettingsFactory.makeSettings`, asserting every property of the result; the refused combination of A3; A9 with a listed, an unlisted and an empty preference; A11 on a lens with and without RAW. `LensCatalogTests` for A7, A9 and A10. Pinned to 1.1.0: the fixture gives exactly the eleven values of `leastProcessing` and of `bayerRAWSession`, written out, and the app's test pins `NopeConfiguration.app.capture` to the fixture's literals.

### 2.2 (B): more than configuration

| # | Rule | Where | What would break |
| --- | --- | --- | --- |
| B1 | A Bayer RAW photo is taken at `.speed` and at zoom 1.0 | `CapturePolicy.swift:7` to `:8`, `:44`; `SystemCaptureHardware.swift:988` | The platform's rule: the code cites `AVCapturePhotoOutput.h`, "Bayer RAW rules". Another value is refused by the system, so it is not a choice |
| B2 | The only RAW is Bayer RAW; Apple ProRAW is off and never counts as a lens's RAW format | `CapturePolicy.swift:14`, `:104`; `SystemCaptureHardware.swift:489`, `:953`; `LensCatalog.swift:8`, `:83` | A feature, not a value. Every DNG must hold `CFARepeatPatternDim` and `CFAPattern` (`MetadataPlan.swift:109` to `:112`), so a demosaiced DNG fails the read-back and is never saved; the single-frame check refuses it (`CapturePolicy.swift:364`); the clipping meter reads Bayer patterns only (`RAWClippingMeter.swift:44`); the field catalog holds no tag that only such a file has. **Assumption:** a ProRAW DNG has no color filter array tags (DNG 1.7 defines them for CFA data only); a device capture settles it. Question 1 |
| B3 | Every photo of a RAW plan is checked to be one unmerged Bayer frame before it is accepted; a photo that fails is not saved | `CapturePolicy.swift:358` to `:367`; `SystemCaptureHardware.swift:1377` to `:1383` | It is the capture's fail-closed check: the system can resolve a request differently from what was asked (the reason `ZeroShutterLagRefusals` exists). Without it A2 and A3 could deliver a merged frame as RAW |
| B4 | Deferred photo delivery is off; the 24 MP size that needs it is not offered | `CapturePolicy.swift:36`, `:107`, `:233`; `SystemCaptureHardware.swift:956`; `Lens.swift:211` | The save path builds every file from `fileDataRepresentation(with:)` and reads it back (`SystemCaptureHardware.swift:1390` to `:1392`). **Assumption:** a deferred photo arrives as a proxy that only the photo library finishes later, so its final file never passes through the read-back; Apple's documentation of `AVCaptureDeferredPhotoProxy` settles it |
| B5 | Only physical cameras are attached; virtual multi-camera devices are read for their zoom factors only | `SystemCaptureHardware.swift:43` to `:49`, `:197` to `:209`, `:498`; `LensCatalog.swift:31` | A virtual device can switch or fuse cameras under one photo; the model is one lens at a time (`PhotoSettingsPlan.deviceID`, `CapturePolicy.swift:400`), and the single-frame check refuses fusion (`:365`). Using one is a feature with its own zoom model, not a value |
| B6 | The session uses the `.photo` preset; a RAW file is a DNG | `SystemCaptureHardware.swift:31` to `:36`, `:471`; `PhotoSettingsFactory.swift:34` | The setup order depends on the photo format being active (RAW formats and photo sizes are read from it). DNG is the only RAW file type the factory asks for; **Assumption:** it is the only one the system offers |
| B7 | No depth data, Live Photo, embedded thumbnail, preview image or matte is asked for (none is set, so each stays at the system's default) | `PhotoSettingsFactory.swift:28` to `:53` | Features, not values: each adds an image or a second file. The HEIF allowlist has no thumbnail or auxiliary image (`MetadataPlan.swift:84` to `:93`) and the verifier refuses any embedded picture in a HEIF or JPEG (`MetadataVerifier.swift:94`), so such a photo is not saved |
| B8 | The shutter sound is suppressed only where the output supports it | `PhotoSettingsFactory.swift:55` to `:71` | The platform's rule: the output throws where it is unsupported |
| B9 | The comparison shot's second photo keeps the system's metadata and is never saved, signed, written to disk or logged | `ComparisonCapture.swift:69` to `:90`; `SystemCaptureHardware.swift:1606` to `:1610` | It bypasses the allowlist on purpose, so it must never reach the save path. Its switches define the feature ("the phone's processing at its highest setting for apps") |
| B10 | A front photo is mirrored through the orientation value only; the connection never mirrors pixels | `SystemCaptureHardware.swift:1241` to `:1242`; `MetadataPlan.swift:407` | The developed copies are rendered upright from the DNG's orientation (`RAWDeveloper.swift:29`, `:64`); mirrored pixels would be mirrored twice |
| B11 | A second RAW request waits unless responsive capture is on; at most two requests in flight; the save queue's sizes | `CapturePolicy.swift:299`; `CaptureQueue.swift:22`; `SaveQueue.swift:51` to `:60`, `:360` | Measured failures (`AVFoundationErrorDomain` -11800, `CapturePolicy.swift:286` to `:289`) and memory limits. Safety limits, not product choices |

## 3. Development

`PhotoSaver` takes any `PhotoDeveloping` (`PhotoSaver.swift:94`), so an app can already replace the whole develop step. The options below are for the package's own `RAWDeveloper`. Photivra Nope Camera's values are in `App/NopeUI/Configs/DevelopmentConfig.swift`.

| # | Rule today | Where | Class | Field and values | Photivra Nope Camera's value |
| --- | --- | --- | --- | --- | --- |
| — | Luminance and color noise reduction, sharpening and lens correction are off | `RAWDecoderOptions.swift:66` to `:68`, `:73` | Decided (210) | `luminanceNoiseReduction`, `colorNoiseReduction`, `sharpness: Double` 0…1; `lensCorrection: Bool` | 0, 0, 0, `false` |
| A12 | Detail, moiré reduction, local contrast and local tone mapping are set to 0 | `RAWDecoderOptions.swift:69` to `:72` | (A) | `detail: Double` from 0, `moireReduction`, `localContrast`, `localToneMapping: Double` 0…1. The same kind of decoder value as 210's four; one type, `DevelopmentOptions`, holds all eight | 0, 0, 0, 0 |
| A13 | Neutral only: the decoder's global tone curve (`boostAmount`) is 0 after decision 207 (on these branches it is still 1 or 0 by `DevelopedLook`) | `RAWDecoderOptions.swift:74`; `DevelopedLook.swift:12`; #353 | (A), conflicts with 207: question 2 | `globalToneCurve: Double` 0…1 | 0 |
| — | An app's own tone curve or table on copies and in the DNG | plan 5.11 | Decided (208) | — | none |
| B12 | White balance, color matrices, highlight recovery and baseline exposure keep the decoder's values for the file | `CoreImageRAWRenderer.swift:23` to `:24` | (B) | They are the file's own data, not a choice the package makes. An app that edits them develops with its own `PhotoDeveloping` | — |
| B13 | The copy is rendered upright, at 16 bits, in Display P3; its orientation tag is 1 | `CoreImageRAWRenderer.swift:25` to `:27`, `:52` to `:56`; `RAWDeveloper.swift:29`, `:64` | (B) | The orientation tag and the pixels must agree, or every copy shows turned. The output color space is already the person's setting (`DevelopedFileOptions.swift:23`) | — |
| B14 | Copies are encoded with the system encoders only, with no embedded thumbnail | `PhotoEncoder.swift:12`, `:31`; AGENTS.md, "Encoders" | (B) | A thumbnail is an embedded picture the verifier refuses (`MetadataVerifier.swift:94`). A bundled encoder is a dependency (AGENTS.md, "The only non-platform dependency") | — |

Compression, HEIF bit depth, color space and size are the person's settings with built-in values (`DevelopedFileOptions.swift:38` to `:43`); an app sets their starting values through the factory settings (202).

**Tests.** `NeutralDevelopmentTests` with the fake decoder: each field at 0, at a middle value and at its top, and a field the decoder reports unsupported left alone. Pinned to 1.1.0: `DevelopmentOptions.neutral` sets every decoder value as today's `NeutralDevelopment.apply` does for the Neutral look, and the opt-in test with a camera DNG reads them back (`docs/TESTING.md`, "Developed looks"). The app's test pins `NopeConfiguration.app.development`.

## 4. Metadata

| # | Rule | Where | Class | Detail |
| --- | --- | --- | --- | --- |
| — | The allowlist | `MetadataPolicy.swift:23`, `MetadataField.catalog` | Decided (201, 209) | `MetadataPolicy.documented`, named by the app in `App/NopeUI/Configs/MetadataConfig.swift`; an app test pins the list |
| — | The `Software` name and the app's version | `MetadataPlan.swift:129` to `:137` | Decided (BR) | From the brand; `App/NopeUI/Configs/BrandConfig.swift` |
| A14 | The DNG's `UniqueCameraModel` is "Generic camera" when Exact Camera Model is off | `MetadataPlan.swift:16`, `:231` to `:234`, `:319` | (A) | `metadataText.genericCameraModel: String`, not empty, ASCII. The text rule and the share copy follow it. Photivra Nope Camera: `"Generic camera"`, in `MetadataConfig.swift`. Changes "what stays fixed" in DB-wave2-design 3.2: question 8 |
| B15 | Metadata is built from the policy through the capture's replacement metadata, never by deleting from what the system wrote; every file is read back with the package's own reader and a file with any violation is not saved | `SystemCaptureHardware.swift:1390`, `:1505` to `:1525`; `MetadataPlan.swift:294` to `:343`; `PhotoSaver.swift:332` to `:333`, `:428` to `:436`; `MetadataVerifier.swift:45` to `:81` | (B) | The fail-closed check itself (decision 201 keeps it whatever the policy holds). It is what makes any app's statement about its files checkable |
| B16 | A DNG must hold `CFARepeatPatternDim`, `CFAPattern`, `DNGVersion`, `UniqueCameraModel` and `ColorMatrix1` | `MetadataPlan.swift:109` to `:112` | (B) | DNG 1.7, chapter 4: without them the file does not open |
| B17 | A DNG's replacement metadata always has `DateTime`, `Make`, `Model` and `Software`, empty when their switch is off; the blank date is the Exif standard's unknown form | `MetadataPlan.swift:18` to `:37`, `:334` to `:340` | (B) | Measured (issue #65): without all four keys AVFoundation returns no file. `Make` and `Model` are the system's own values or empty, never text the package or an app makes up. An empty date fails `exiftool -validate` |
| B18 | The `Software` format: "name version", or "name version (system version)" | `MetadataPlan.swift:171` to `:184`, `:412` to `:444` | (B) | The copies are developed from the DNG's own `Software`, which is read back by this format (`:424` to `:430`); another format nests the name ("name (name (27.2))", `:415` to `:417`) and fails the text rule, so no copy is saved. The name and version are already the app's |
| B19 | The name and the copyright are written exactly as the person entered them, and only when entered | `MetadataPlan.swift:197` to `:201`, `:228` to `:229`, `:322` to `:325` | (B) | The read-back's `.exactly` rule (`MetadataAllowlist.swift:78`). **Measured: the package sets no length limit on either text**; none was found in `Sources/NopeCore`. If the interface limits them, that limit is the app's |
| B20 | The container blocks of JPEG and HEIF, the keys ImageIO derives, the XMP mirrors, the `{ExifAux}` rule, the standard file tags' values | `MetadataPlan.swift:39` to `:119`, `:360` to `:393` | (B) | They describe what ImageIO writes and reports, measured per system version; a wrong entry rejects every photo (`:378` to `:385` records one such case) |
| B21 | The RAW image data of a saved DNG must equal, byte for byte, the data the camera returned | `MetadataVerifier.swift:73` to `:79`; `SystemCaptureHardware.swift:1399` | (B) | The guarantee that the RAW is the sensor's data, preview or signature added or not |
| B22 | A copy without optional details is made through ImageIO; the DNG copy, which no system API can write, is byte-level code that is bounds-checked and fuzzed; every copy is read back before it is shared | `DetailFreeCopyWriter.swift:10` to `:14`, `:74` to `:90`; `DNGDetailFreeWriter.swift:19` to `:27`; `PhotoSaver.swift:279` to `:290` | (B) | AGENTS.md, "remove metadata through system APIs". The method is the safety property; there is no value in it to set |
| B23 | Location is asked for "while using the app" only, and a photo's GPS directory holds latitude, longitude, altitude and the version only | `CoreLocationProvider.swift:13` to `:16`, `:60` *(int)*; `MetadataField.swift:199` to `:209`; `MetadataPlan.swift:305` to `:308` | (B) | Another access level needs a background mode and an entitlement (AGENTS.md, "no background modes"); more GPS fields need a writer. Features, not values. An app that wants neither passes no `LocationProviding` |

**Tests for A14.** `MetadataPlanTests`: a second text through the written properties, the allowlist's text rule and the read-back; an empty or non-ASCII text refused when the value is made; the share copy with the second text. Pinned: the fixture's "Generic camera" gives today's tag set for every switch combination.

## 5. Signing, files and logs

### 5.1 Signing

| # | Rule | Where | Class | Detail |
| --- | --- | --- | --- | --- |
| — | Signing is off until the person turns it on | `MetadataSettings.swift:127` to `:134` | Decided (202) | The starting value of a setting; an app sets it in its factory settings. Photivra Nope Camera: off, `App/NopeUI/Configs/FactorySettingsConfig.swift` |
| — | The claim generator's name and the certificate's name | `ContentCredentialsSigner.swift:40` | Decided (BR) | From the brand |
| B24 | A new key for every file, never stored | `PerPhotoSigningKey.swift:11` to `:12`, `:34` to `:41`; `PlatformKeyProvider.swift:11` | (B) for the package's own providers | The Secure Enclave provider makes a key per call and never falls back to a software key. `SigningKeyProvider` is a public protocol, so an app that passes its own provider owns that property; the guide says so |
| B25 | The claim's three sentences and its source type (`digitalCapture`) are the package's | `ContentCredentialsManifest.swift:20`, `:163` to `:172` | (B) | The manifest is inside the one block the read-back allows as a whole (`MetadataPlan.swift:98` to `:107`), so nothing checks its content, and "a signed file can't be corrected later" (`:153` to `:154`). The package signs only what it checked: one Bayer frame (B3), developed on the device, or processed by the camera. Each sentence stays true under every (A) item except A11: with `.processedAlways` the words "because this lens can't save RAW" would be false, so UD adds a fourth sentence the package chooses then: "Captured by <app> and processed by the device's camera." **Assumption:** with A1 at `.quality` the IPTC vocabulary may have a better term than `digitalCapture` for a multi-frame photo; the vocabulary is read before UD builds A1. Question 9 |
| B26 | Signing is offline: no network host, no timestamp, no OCSP, no remote manifest, no thumbnail; the certificate is self-issued, anonymous, with one fixed validity range; a signed file is read back, and the unsigned file is saved if it fails | `OfflineC2PAContext.swift:20` to `:28`; `SelfIssuedCertificate.swift:13` to `:29`; `PhotoSaver.swift:373` to `:386` | (B) | No network is the package's guarantee (section 10, question 5). A thumbnail or a time in the manifest would pass the read-back unseen. A certificate from an authority is a feature (a chain, a trust list, key storage, usually a timestamp service), not a value |

### 5.2 Files

| # | Rule | Where | Class | Detail |
| --- | --- | --- | --- | --- |
| A15 | A DNG gets one JPEG preview for file browsers: longest side 1024 pixels, at most 300,000 bytes | `MetadataAllowlist.swift:177` to `:180`; `DNGPreviewWriter.swift:40` to `:44` | (A) | `dngPreview: DNGPreviewOptions` = `.none`, or `.jpeg(longestSide: Int, maximumByteCount: Int)` within set bounds. The writer and the verifier both read it, so the preview is still checked. Photivra Nope Camera: `.jpeg(longestSide: 1024, maximumByteCount: 300_000)`, in `App/NopeUI/Configs/FilesConfig.swift`. The preview's structure (one picture, its tags, `SubIFDs`) stays fixed (`:182` to `:196`) |
| A16 | The viewer keeps 100 records, 20 previews of at most 3072 pixels, and at most 128 MiB of files held for sharing; the thumbnail is 156 pixels and the preview's quality 0.9 | `SessionPhotos.swift:123`, `:126`, `:137`, `:142`; `ImageIOThumbnailer.swift:19`; `ImageIOPreviewer.swift:22` | (A) | `viewer: ViewerLimits` with `maximumRecords`, `maximumPreviews`, `previewMaximumPixelSize`, `maximumHeldFileBytes: Int`, `thumbnailPixelSize: Int`, `previewQuality: Double`, each within set bounds. Photivra Nope Camera: 100, 20, 3072, 134,217,728, 156, 0.9, in `FilesConfig.swift`. What stays fixed: held files are in memory only and are released on a memory warning and on leaving the foreground |
| B27 | A temporary file exists only in the package's two folders, with complete protection (a share) or protection until first unlock (the alternate of a RAW pair), is deleted when its use ends and swept at launch | `TemporaryFiles.swift:31` to `:53`; `ResourceStaging.swift:14` to `:20`; `ShareStaging.swift:17` to `:19` | (B) | A privacy guarantee, and a correctness one: with complete protection a RAW pair saved while the device is locked is split in two (`ResourceStaging.swift:16` to `:19`). The folder names stay too: the sweep finds an earlier version's leftovers by them |
| B28 | The package's Photos adapter asks for add-only access and sets no location or date on the asset | `PhotoKitLibrary.swift:11` to `:19`, `:46` to `:48` | (B) for the adapter | Add-only access cannot read the library. `PhotoLibrary` is a protocol the app passes (`PhotoSaver.swift:95`), so an app that wants another destination or another access level writes its own adapter |

**Tests.** A15: `DNGPreviewWriterTests` and `MetadataVerifierTests` with `.none`, a second size and a size outside the bounds; pinned, the fixture's values give today's preview directory. A16: `SessionPhotosTests` and `HeldFilesTests` with a second set of limits; pinned, the fixture's limits against today's literals.

### 5.3 Logs

| # | Rule | Where | Class | Detail |
| --- | --- | --- | --- | --- |
| — | The log subsystem | `SystemCaptureHardware.swift:163` to `:164`; `PhotoKitLibrary.swift:36` | Decided (179) | From the brand |
| B29 | Every interpolated value in a log is marked private; a signpost carries a stage's name and time only | `PhotoKitLibrary.swift:76`; `SystemCaptureHardware.swift:129` to `:131`; `scripts/check-security.sh`, rule 13 (`:329` to `:355`) | (B) | A privacy guarantee of the package's own code. **Measured:** the package's eleven log calls outside the interface hold two interpolated values, both private; none is public |

## 6. The interface's rules, now in the app

- **The Q menu (decision 180).** After 209 it is this app's code (`App/NopeUI/QuickControls.swift`); the package has no Q menu, tile list or builder. There is nothing in the package for 211 to open. Whether this app's tile list becomes a file in `App/NopeUI/Configs/` is question 3.
- **The Honesty statements.** This app's content and this app's tests (209, questions 1 and 2). With 211 more of them rest on this app's configuration, so `AppConfigurationTests` is the place each one is tied to a value:
  - "single frame … as little processing as the camera allows" rests on `capture` (A1 to A6, A11) and on B1 to B3;
  - "turns off noise reduction, sharpening and local tone mapping" on `development`;
  - the metadata statements on `metadataPolicy`;
  - "no network" on the package's guarantee (question 5).
  The guide tells another app's developer the same: a statement is true for the configuration they pass.

## 7. UD's added size, and the recommendation

**Recommendation:** all 19 (A) items move into the app's configuration in group UD, with no package default, Photivra Nope Camera's values in `App/NopeUI/Configs/`, and the two-halved proof of section 1.

| Part | Items | Days |
| --- | --- | --- |
| `CaptureOptions`, its mapping in NopeCapture, `CapturePolicy` and `LensCatalog` taking it, tests | A1 to A10 | 3 |
| Capture preference and the fourth claim sentence | A11, B25 | 1 |
| `DevelopmentOptions` beyond 210, the tone curve amount | A12, A13 | 0.5 |
| The generic camera model | A14 | 0.25 |
| The DNG preview's values through the writer and the verifier | A15 | 0.75 |
| The viewer's limits | A16 | 0.5 |
| Option lists and ranges (section 8) | A17 | 1.5 |
| Timings and thresholds (section 8) | A18 | 1 |
| Viewfinder and motion values (section 8) | A19 | 0.25 |
| The files in `App/NopeUI/Configs/`, `AppConfigurationTests`, the test fixtures, AGENTS.md, `docs/PRIVACY.md`, `docs/ARCHITECTURE.md`, `docs/research/capture-and-file-settings.md`, the guide's configuration page | all | 1 |
| **Added** | | **about 9.75** |

UD grows from M (about 4 days, DB-209 6.5) to about 13 to 14 days. It can be split so the review stays readable:

- **UD** (about 10 days): 209's list, plus A1 to A16. These are the values that decide what a file is.
- **UL** (about 3 days, in parallel with PK): A17 to A19. These are lists and timings the interface reads; they touch many call sites in `App/NopeUI/` and no file's content.

## 8. Anything else hard-coded

| # | What | Where | Class | Shape, and Photivra Nope Camera's value |
| --- | --- | --- | --- | --- |
| A17 | The lists and ranges a control offers: bracket frame counts and steps; focus bracket counts; astro frame counts; interval, count and duration ranges and their listed values; the burst's most frames; the torch levels; the self-timer's longest delay; a preset name's length | `Bracketing.swift:12`, `:15`, `:377` to `:386`, `:477` to `:480`; `BracketModel.swift:22`, `:25`; `AstroHelper.swift:60`, `:63`; `DriveMode.swift:315`; `Light.swift:98` to `:106`; `SelfTimer.swift:54`; `SettingsPresets.swift:215` | (A) | `drive: DriveOptions`, one field per list or range, each checked against the bounds the lens reports at run time (`maxBracketedPhotoCount`, the ISO and shutter ranges). Today's values, in `App/NopeUI/Configs/DriveConfig.swift` |
| A18 | Timings and thresholds: the idle pause (180 s); the viewfinder's idle delays (10 s, 3 s); the low-battery and low-storage warnings (3%, 25 photos); the astro run's stop level (10%); the dimmed brightness (0.1); the Live Activity's intervals | `IdlePause.swift:105`; `PreviewRate.swift:29`, `:35`; `DeviceStatus.swift:144`, `:150`; `AstroHelper.swift:68`; `SeriesScreenKeeper.swift:43`; `LiveActivity.swift:337` to `:348`; `LiveActivityCoordinator.swift:42`, `:46` | (A) | `timing: TimingOptions`, each within set bounds. Today's values, in `App/NopeUI/Configs/TimingConfig.swift`. What stays fixed: the session stops in the background and on interruptions (AGENTS.md, "Battery") |
| A19 | The viewfinder fills by `.resizeAspect` on a gray of 0.12; the level reads motion 20 times a second | `CameraPreviewView.swift:135`, `Viewfinder.swift:67`, `MotionGravitySource.swift:14` *(int)* | (A) | Arguments of the view and the source, not fields of `NopeConfiguration`: `Viewfinder(…, gravity:, background:)`, `MotionGravitySource(updateInterval:)`, none with a default. Today's values, in `App/NopeUI/Configs/ViewfinderConfig.swift` |
| B30 | Each setting's built-in value, the most private save settings when stored ones can't be read, and the rules of a reset | `NopeSettings.swift:281`; `SaveSettings.swift:23` to `:27`; DB-209, section 2 | (B) | A setting a later release adds needs a value for an app whose snapshot doesn't hold it; the fallback is the fail-closed rule. Question 7 asks whether this app's snapshot is written out in full |
| B31 | The package's modules import no networking, AI or machine-learning framework and no dependency beyond the C2PA library | `scripts/check-architecture.sh:11` to `:36`; `scripts/check-security.sh`; `scripts/check-no-ai.sh` | (B) | Question 5 |

Not listed, because they are measurements or tolerances inside a calculation and no app would see a different product by changing them: the meter's and the level's tolerances, the analysis intervals and bin counts, the pinch steps, the retry delays, the clipping margin, the byte-per-pixel estimates.

## 9. The (B) list, counted

B1 to B11 (capture), B12 to B14 (development), B15 to B23 (metadata), B24 to B26 (signing), B27 and B28 (files), B29 (logs), B30 and B31 (other): **31 rows.**

- **26 are fixed for every app.**
- **5 sit behind a protocol the app passes,** so an app can already replace the package's part with its own: B12 to B14 through `PhotoDeveloping`, B24 through `SigningKeyProvider`, and B28 through `PhotoLibrary`. What an app's own adapter writes is still read back against the policy (B15).

## 10. Conflicts with earlier decisions

Each question stands alone. The first option is the recommendation.

**1. The package's RAW.** On 2026-12-18 the answer was that the package stays Bayer only, with no RAW policy in the package. Decision 211 says configuration is not blocked. Reading the code, the kind of RAW is not a value: a demosaiced RAW file fails the package's read-back, its single-frame check and its clipping meter (B2). What is a value is whether a lens that has Bayer RAW must use it (A11).
- (a) Bayer RAW stays the package's only RAW, and Apple ProRAW stays off. An app may choose, as configuration, to capture processed photos on every lens (`preference: .processedAlways`); Photivra Nope Camera passes `.bayerRAWWhereAvailable`. *Reason: it opens every choice that is only a value and keeps the 2026-12-18 answer for the part that needs new code.*
- (b) As (a), without the capture preference: a lens with Bayer RAW always captures RAW, for every app.
- (c) Apple ProRAW becomes a planned feature of a later release, with its own design (the field catalog, the required tags, the check, the claim's wording).

**2. Decision 207, Neutral development only.** On 2026-12-18 the package's Standard look was removed "from the package too", and an app that wants a tone curve adds its own (decision 208). The decoder's global tone curve is one Core Image value (`boostAmount`), of the same kind as the noise reduction, sharpening and lens correction that decision 210 opened to apps.
- (a) The amount becomes a field of the develop step's options (`globalToneCurve`, 0 to 1), with no default. Photivra Nope Camera passes 0, so its copies stay Neutral, and the Look setting stays removed from this app (decision 206). *Reason: decision 208's curve is one the app draws; the decoder's own curve for each camera is something an app cannot rebuild, and the field costs a few lines beside 210's.*
- (b) Decision 207 stands: the package develops with no tone curve for every app, and an app uses decision 208's curve.

**3. Decision 180, the fixed Q menu.** After 209 the Q menu is this app's code and the package has none. Decision 212 puts this app's configurations in `App/NopeUI/Configs/`.
- (a) No change. The tiles stay fixed in this app's code by this app's own rule, they are not a configuration file, and the README in `Configs/` says that the Q menu is interface code, not a value passed to the package. *Reason: nothing is passed to the package, and decision 180 keeps the tiles fixed.*
- (b) The tile list becomes a file in `Configs/`, still fixed at run time, so another developer who copies this interface changes it in one place. This changes how decision 180's rule is held and comes back to the maintainer before it is built.

**4. AGENTS.md states this app's rules as rules of the code.** With 211 some of them are Photivra Nope Camera's configuration, and some are the package's guarantees for every app.
- (a) AGENTS.md is split in two under "Rules that always apply" and "Code":
  - **"The package's guarantees (every app built on it)":** no network calls and no networking code in the package's modules; no analytics or other SDKs; no AI or machine-learning frameworks; metadata is built from the app's policy and every file is read back against it, fail closed; metadata is removed through system APIs, and byte-level code is fuzzed; a RAW file is one Bayer frame, checked before it is saved; signing is offline with a new key per file from the package's providers; temporary files and their protection; logs mark every value private; the system encoders only.
  - **"Photivra Nope Camera's rules (its configuration, `App/NopeUI/Configs/`)":** as little processing as the device allows, which is the least-processing capture options and Neutral development; single-frame Bayer RAW wherever the lens has it; the documented allowlist as its policy; signing off by default; full auto as the default; the fixed Q menu; the Honesty wording; "No network" as this app's promise, which rests on the package's guarantee and on this app adding none.
  - Rule 3's first bullet becomes: "Photivra Nope Camera captures with as little processing as the device allows: single-frame Bayer RAW where the lens has it, never multi-frame capture. These are its capture options in `App/NopeUI/Configs/CaptureConfig.swift`; a change to them is a change to the Honesty wording and needs a new Honesty review. The package never saves a RAW file that is not one Bayer frame."
  - "Metadata is allowlisted and verified" keeps its method as a package guarantee, and "the documented allowlist (`docs/PRIVACY.md`)" becomes "the policy the app passes; Photivra Nope Camera passes the documented allowlist".
  *Reason: a contributor can then tell which rule a change to the package may not break for any app, and which is this app's choice.*
- (b) AGENTS.md keeps its wording, with one added paragraph saying that the rules describe Photivra Nope Camera and that `docs/PACKAGE.md` lists the package's guarantees.

**5. The check scripts that enforce rules over `Sources/`.**
- (a) Each check is held in two scopes, and its header says which:
  - **Package guarantees, over `Sources/` and the built package:** `check-no-networking.sh` on the package's binaries and the C2PA library; `check-security.sh` rules 1 to 3 (banned code, unsafe pointers, dependencies) and 13 (logs); `check-no-ai.sh` over `Sources/`, `Vendor/` and the package manifest; `check-architecture.sh`'s import table.
  - **This app's rules, over `App/` and the app's built products:** `check-no-networking.sh` on the app's binaries; `check-no-ai.sh` over `App/`, `Config/` and the Xcode project; `check-security.sh` rules 4 to 12 and 14 to 16 (entitlements, the privacy manifest, the assistant entry points, the debug tools, "leave less behind", mail links).
  - The guide tells another app's developer which checks hold for the package whatever they build, and which they would run on their own app to make the same statements.
  - The rule numbers are as read in `scripts/check-security.sh` on `db-XS`; the group confirms each rule's file list when it splits them.

  *Reason: no networking, no AI frameworks and private logs in the package are what let any app make those statements at all; the app-side rules are this app's.*
- (b) All three stay as they are, described as this app's checks; the package states no guarantee of its own.
- (c) As (a), and the AI rule is this app's only: the package's modules may import such a framework if a later feature needs one. Not recommended: the rule costs the package nothing today.

**6. How far decision 211 reaches into lists, ranges and timings.** The package holds the lists a control offers (bracket and astro frame counts, interval ranges, the burst's most frames, the torch levels) and timings (the idle pause, the low-battery level). They are values, and none changes what a file is.
- (a) They become configuration too, in a second group, UL (about 3 days), after UD. Limits that protect memory or follow a measured failure stay fixed (B11). *Reason: they are configuration by the rule's own words, and a second group keeps UD's review about what a file is.*
- (b) They become configuration inside UD (UD is then about 13 to 14 days).
- (c) They stay fixed in 1.2.0 and are listed in the guide as not yet settable.

**7. Photivra Nope Camera's factory settings, written out.** DB-209 keeps a built-in value for each setting in the package, because a setting added later needs one, and has this app pass the empty snapshot. Decision 211 says no package default, and decision 212 wants a developer to see what to change.
- (a) The package keeps the built-in values as a fallback only, and `App/NopeUI/Configs/FactorySettingsConfig.swift` writes out every setting's value for this app. A test fails when a setting exists that the file does not name, and pins each value to 1.1.0's. *Reason: another developer reads one file to see every starting value, and nothing this app does rests on a value hidden in the package.*
- (b) As DB-209: this app passes the empty snapshot, and the package's table of built-in values is the documentation.

**8. The generic camera model's text.** DB-wave2-design 3.2 lists the text rule for the generic camera model among what stays fixed in `MetadataPlan`. The text "Generic camera" is a value.
- (a) The text is the app's (`metadataText.genericCameraModel`, required, not empty); Photivra Nope Camera passes "Generic camera". The rule that a DNG carries it whenever Exact Camera Model is off stays fixed. *Reason: only the words are a choice; the DNG standard requires the tag.*
- (b) The text stays fixed in the package for every app.

**9. The signed claim's sentences.** The plan (5.2) keeps the three sentences in the package as "facts about what the library did", with only the app's name as a value. With configurable capture they stay true in every case but one (processed capture chosen on a lens that has RAW).
- (a) The sentences stay the package's, and the package chooses among them from the configuration and the photo; a fourth sentence covers processed capture by choice. An app cannot supply its own. *Reason: nothing reads a manifest's content back, and a signed claim cannot be corrected, so the package signs only what it checked.*
- (b) The app supplies the sentences as configuration, with no default; Photivra Nope Camera passes today's three. The guide says a signed sentence is the app's own claim.

## 11. Calls in this note that could go the other way

| Call | Alternative |
| --- | --- |
| The new options are fields of `NopeConfiguration` | Separate values passed to each adapter, with no single configuration type |
| A4 to A6 are offered on the processed path only | Offered on a RAW session too, where the single-frame check then refuses the photo; no use |
| A16's limits are bounded by the package | Unbounded, with the memory warning as the only guard |
| A19 is three arguments, not configuration fields | A `viewfinder` field of `NopeConfiguration`, which makes NopeCore name a view's property |
| The certificate's fixed validity range stays in the package (B26) | A configuration value; it has no use, and a range per photo would reveal when it was taken |
| The comparison shot's switches stay fixed (B9) | A third set of capture options for it |
