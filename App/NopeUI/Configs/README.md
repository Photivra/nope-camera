# Photivra Nope Camera's configuration

Every value Photivra Nope Camera passes to the package is in this folder (decision 212). The
package has no default (decision 209), so a value missing here is a compile error. To build
another app on the package, change these files. The rest of the app's wiring only reads them.

| File | What it controls |
| --- | --- |
| `BrandConfig.swift` | The `NopeBrand`: the names written into files and signatures, and the log subsystem |
| `Brand.xcconfig` | What Xcode needs before any Swift runs: the bundle identifier, the App Group, the Home Screen name (`NOPE_DISPLAY_NAME`) and the controls' kind prefix. `Config/Base.xcconfig` includes it |
| `MetadataConfig.swift` | The metadata policy (`MetadataPolicy.documented`, the allowlist `docs/PRIVACY.md` documents), the details that come on when Remove All Optional Details is turned off, and the DNG's camera model when the person hides it ("Generic camera") |
| `FactorySettingsConfig.swift` | Every setting's first value, written out (`FactorySettings`), and the camera the app opens on and Factory Defaults returns to |
| `CaptureConfig.swift` | How photos are captured: single-frame Bayer RAW on every lens that has it (its first Bayer format), on a session that asks for zero shutter lag and responsive capture; on the other lenses a processed photo at `.speed` with every other processing switch off, as HEIF where the lens offers HEVC, otherwise JPEG, compressed at maximum quality; brackets not stabilized |
| `DevelopmentConfig.swift` | How the package's developer processes the HEIF and JPEG copies: noise reduction, sharpening, lens correction, detail, moiré reduction, local contrast and local tone mapping, all off, and no look of the app's own (no tone curve, no color table) |
| `FilesConfig.swift` | The copies' compression (maximum quality, applied to the save settings the camera uses), the DNG's preview for file browsers (a JPEG of at most 1024 pixels and 1,048,576 bytes, at quality 1.0) and the Last Photo viewer's limits: 100 records, 20 previews of at most 3072 pixels at quality 0.9, a 156-pixel thumbnail, and at most 128 MiB of files held for sharing |
| `RedViewfinderConfig.swift` | Red Viewfinder's color table, which the app sets on the viewfinder while Night Mode and Red Viewfinder are on: each color's luminance shown as red only, dimmed and with the darkest tones lifted. Its brightness cap and shadow lift are placeholders until device check 8 |
| `PictureStylesConfig.swift` | Picture styles (issue #362): at most 25 styles, tables applied in sRGB with colors outside it clipped in the styled copy, the hint shown when the person swipes with no style turned on, and the name of the styles' folder in Application Support |
| `NopeConfiguration+App.swift` | `NopeConfiguration.app`, put together from the files above |

Each value is 1.1.0's, so the app writes the same files byte for byte, except maximum quality,
which the maintainer chose on 2026-12-19: HEIF copies, the processed photo of a lens without RAW
and, where it fits, the DNG's preview are now saved at quality 1.0; and Red Viewfinder's table,
which replaces 1.1.0's red multiply on the viewfinder (decision 204 (a)) and changes no file. The
app's unit tests
(`App/NopeAppUnitTests/AppConfigurationTests.swift`) pin every value, and `scripts/check-coverage.sh`
holds this folder to 100% line and branch coverage. The app's statements about privacy and
processing rest on these values: a change here needs the Honesty wording reviewed.

How the targets read it: the folder is a synchronized group of its own in
`App/NopeCamera.xcodeproj`, compiled by the app, the Lock Screen camera, the controls and the
app's unit tests, and left out of the `NopeUI` framework, which takes no configuration. The
declarations are internal to each target. A new Swift file here is picked up by all four; add
it to the `NopeUI` target's membership exceptions too (Xcode: the file's Target Membership,
`NopeUI` unchecked), or the framework compiles a second copy.

Kept where `TRADEMARKS.md` lists them, not here: the app icon and the wordmark.

`scripts/check-brand.sh` checks that the libraries in `Sources/` name no app, and, with
`--products`, that a built app holds no Photivra value.
