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
| `CaptureConfig.swift` | How photos are captured: single-frame Bayer RAW on every lens that has it (its first Bayer format), on a session that asks for zero shutter lag and responsive capture; on the other lenses a processed photo at `.speed` with every other processing switch off, as HEIF where the lens offers HEVC, otherwise JPEG, compressed at maximum quality; brackets not stabilized; where the front camera offers more than one view (0.5× and 1×), only the uncropped one (0.5× on the iPad Air (5th generation)), as the only front camera (issue #297) |
| `DevelopmentConfig.swift` | How the package's developer processes the HEIF and JPEG copies: noise reduction, sharpening, lens correction, detail, moiré reduction, local contrast and local tone mapping, all off, and no look of the app's own (no tone curve, no color table) |
| `FilesConfig.swift` | The copies' compression (maximum quality) and size (the RAW's own) and the HEIF's bit depth (10-bit), all applied to the save settings the camera uses, the DNG's preview for file browsers (a JPEG of at most 1024 pixels and 1,048,576 bytes, at quality 1.0) and the Last Photo viewer's limits: 100 records, 20 previews of at most 3072 pixels at quality 0.9, a 156-pixel thumbnail, and at most 128 MiB of files held for sharing |
| `RedViewfinderConfig.swift` | Red Viewfinder's color table, which the app sets on the viewfinder while Night Mode and Red Viewfinder are on: each color's luminance shown as red only, dimmed and with the darkest tones lifted. Its brightness cap and shadow lift are placeholders until device check 8 |
| `NormalContrastConfig.swift` | Normal Contrast LUT: which bundled tables, made from ACES 2.0, show Apple Log and Apple Log 2 video as ordinary video on the viewfinder only |
| `PictureStylesConfig.swift` | Picture styles (issue #362): at most 25 styles, tables applied in sRGB with colors outside it clipped in the styled copy, the hint shown when the person swipes with no style turned on, how a style is written into the DNG as settings a RAW editor applies (the base curve fitted to this app's development, the group "Picture Styles" and the generic name "Picture Style"), and the name of the styles' folder in Application Support |
| `DriveConfig.swift` | The lists and limits the controls offer: exposure brackets of 3, 5 or 7 frames, 1/3, 2/3, 1 or 2 EV apart; focus brackets of 3 to 50 frames; astro runs of 5 to 300 frames; Interval Shooting's listed intervals (1 second to 1 hour) and photo counts (2 to 999); bursts of up to 50 frames; the torch at 10%, 25%, 50%, 75% or full; preset names of up to 40 characters. The lens's own limits still apply at run time, and the Siri and Shortcuts actions repeat some of these as compile-time constants |
| `TimingConfig.swift` | The timings and warning thresholds: the camera pauses after 3 minutes idle; the viewfinder's rate is lowered after 10 seconds untouched (3 when hot or in Low Power Mode); the storage warning below 25 photos and the battery warning at 3%; a series stops at 10% battery; the screen dims to 0.1 during a series; and the Live Activity's times (30, 60 and 600 seconds out of date, 30 seconds between count updates, 2 minutes on the Lock Screen after it ends) |
| `VideoConfig.swift` | Video: the formats offered (all of them) and the ones it starts with (Apple Log, in ProRes where the storage can take it, else in HEVC; standard video on a lens without Log), how a clip on a drive is named (camera and a reel of three digits, scene, `T` and the take, and `_G` for a good take), and every video setting's first value: 30 frames per second, no stabilization, stereo sound, a red frame while recording, everything that adds or processes off. Also how many tables for previewing Log video the person can keep (25) and the name of their folder in Application Support |
| `ViewfinderConfig.swift` | The viewfinder's color while it has no picture (a dark gray, gray level 0.12) and how often the level reads motion (20 times a second). They are arguments of `Viewfinder`, `ViewfinderPlaceholder` and `MotionGravitySource`, not fields of `NopeConfiguration` |
| `SkinConfig.swift` | The skins of the camera screen (issue #449): the flat screen and Camera Body Look, with every material, length, strength and metal color. It configures the interface, not the package |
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
`NopeUI` unchecked), or the framework compiles a second copy. `SkinConfig.swift` is the other way
round: only the `NopeUI` framework compiles it, and the other four leave it out, because the
interface itself reads it.

Kept where `TRADEMARKS.md` lists them, not here: the app icon and the wordmark.

`scripts/check-brand.sh` checks that the libraries in `Sources/` name no app, and, with
`--products`, that a built app holds no Photivra value.
