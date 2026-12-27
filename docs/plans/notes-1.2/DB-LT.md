# Developer base: group LT, the package parts (#350, #358)

Plan: `docs/plans/1.2.0-developer-base.md` on `plan-1.2.0`, section 5.11, decisions 203, 204, 208 and 212, spike S6. Issue #358 was added to the group by the maintainer.

Built on branch `db-LT` from `int-1.2.0` at `50ed7d53`, on the maintainer's Mac, with Xcode 27.3 and the iOS 27.3 SDK. The work was compile only: no Simulator was booted and no test was run. The unit tests below compile, and run later (section 8).

## 1. What was built

| Part | Where | Notes |
| --- | --- | --- |
| Spike S6 | `docs/plans/notes-1.2/LT-S6.md`, `LT-S6-measure.swift` | Section 5 of this note. Nothing for the DNG profile was built. |
| The color table and the `.cube` reader (decision 203, stable tier) | `Sources/NopeCore/ColorLookupTable.swift` | `ColorLookupTable`, `ColorLookupTable.Color`, `OneDimensionalColorLookupTable`, `CubeFile`, `ColorLookupTableError`. Foundation only, with full DocC. Tests: `Tests/NopeCoreTests/ColorLookupTableTests.swift`. |
| The look inputs of decision 208 (#358) | `Sources/NopeCore/LookInputs.swift` | `ToneCurve`, `ProfileName`, `DNGLookTableSize`, `LookInputError`. Tests: `Tests/NopeCoreTests/LookInputsTests.swift`. |
| One video output for the analyses and the table mode | `Sources/NopeCapture/PreviewFrames.swift` (new), `CaptureSessionPreviewSource.swift`, `SystemLiveView.swift`, `SystemCaptureHardware.swift` (one argument) | `PreviewFrame`, `PreviewFrameHandler` and `CaptureSessionPreviewSource.setPreviewFrameHandler(_:)` are public. `PreviewFrameFeed` and `LiveVideoOutputRule` are internal. Tests: `Tests/NopeCaptureTests/PreviewFramesTests.swift`. |
| The viewfinder's table mode | `Sources/NopeViewfinder/ColorTableMode.swift`, `TableFrameRenderer.swift` (new), `CameraPreviewView.swift`, `NopeViewfinder.docc` | `View.viewfinderColorTable(_:)` is public. `TableMode`, `TableFrameRate`, `TableCubeData`, `TableFrameGeometry`, `TableFrameRenderer` and `TableFrameView` are internal. Tests: `Tests/NopeViewfinderTests/ColorTableModeTests.swift`. |
| Imports | `scripts/check-architecture.sh`, `scripts/test-check-architecture.sh`, `AGENTS.md` (module table), `docs/ARCHITECTURE.md` | `NopeViewfinder` may import Core Image and Metal. There is one passing case and three failing cases: MetalKit, ImageIO, and Core Image in NopeCore. |
| Coverage exclusions | `scripts/coverage-exclusions.txt` | Comment only. `SystemLiveView`'s line now names `PreviewFrameFeed` and `LiveVideoOutputRule` among the tested files its decisions live in. No line was added. |

**Photivra Nope Camera's output is unchanged.**

- No app code passes a table, so the viewfinder stays the preview layer.
- The video output is added only while an analysis or a table wants frames, as before for the analyses alone.
- Nothing in the develop step or in any file's metadata changed.

### 1.1 Design choices

These are within 5.11.

- **Turning the mode on.** An app sets the table with an environment value, `.viewfinderColorTable(_:)`. It isn't a `Viewfinder` initializer argument, so group UL's change to `Viewfinder(…)` doesn't conflict with it.
- **The preview layer stays.** In table mode the preview layer stays connected but is hidden, under a Metal view that draws the frames. So tap to focus keeps converting points through the layer's `captureDevicePointConverted(fromLayerPoint:)`. The layer's rotation and mirroring stay as they are.
- **How a frame is drawn.** The frames come from the live view's own video output. They are not rotated or mirrored, the same as the analysis's frames. The viewfinder turns each one by the rotation coordinator's preview angle and mirrors it for the front camera, the same way `LumaFrame.oriented` does. Then it draws the frame through `CIColorCubeWithColorSpace` with an sRGB color space and fits it whole over black, as the layer's `resizeAspect` gravity does.
- **The frame cap.** The cap is 30 frames a second, or 15 in Low Power Mode or at a serious or critical heat level (`TableFrameRate`). Both values are provisional until device check 8.
- **A table with another input domain.** Core Image's cube reads inputs from 0 to 1. A table whose domain isn't 0 to 1 is sampled over 0 to 1 at its own size, so Core Image gets the same table.
- **A device without Metal.** It shows the preview layer as it is.

### 1.2 Assumptions for device check 8

None of these is measured. Each is labeled as an assumption in the code.

1. **Drawing off the main thread.** Drawing into the `CAMetalLayer` from the video queue is allowed. `CAMetalLayer.nextDrawable()`'s documentation names no thread.
2. **The hidden layer's cost.** A hidden `AVCaptureVideoPreviewLayer` may still draw. Device check 8's energy measurement compares the table mode with the preview layer, so its cost shows up there. If it costs too much, the layer's connection can be disabled while the mode is on.
3. **Tap to focus.** Converting a tap through the hidden layer gives the same camera point as before. The drawn frame uses the same gravity, rotation and mirroring as the layer.
4. **The camera's preview rate.** It is 30 frames a second for the formats the app uses.
5. **Common table sizes.** The sizes 17, 33 and 65 are the ones look-making tools commonly export, and a `.cube` line is about 26 bytes. Both of these set the limits in section 2.
6. **Core Image's largest cube.** It is 128 on iOS. This was read on macOS 27.3 from the attributes of `CIColorCubeWithColorSpace`.

### 1.3 Behavior to know

- **Two viewfinders of one session.** Only the viewfinder with a table asks for frames. If the camera screen's viewfinder has a table and the Light Meter page's doesn't, the camera screen goes on drawing under the page while it is in a window. That costs energy and shows nothing wrong. Device check 8 covers it.
- **`PreviewHost` gained a `colorTable` property and an explicit `init(source:colorTable:)`.** Group UD adds an `init(source:)` to the same struct, so the integration keeps one initializer with both arguments.

## 2. The `.cube` reader's limits and why

The reader follows the Cube LUT Specification 1.0 (Adobe, 2013) and fails closed: each refusal is a typed `ColorLookupTableError`.

| Limit | Value | Why |
| --- | --- | --- |
| File size | 16 MiB, checked before anything is read | A 65³ table is 274,625 data lines, about 7 MB at six decimals; 16 MiB leaves room for longer numbers and bounds the file's copy in memory. |
| Line length | 250 bytes | The specification's own limit (section 5.3). A longer line is refused, also as the last line without a newline. |
| 3D size | 2 to 65 | The format allows 2 to 256, but notes that 256 is too big for some readers. 65 covers the common export sizes and stays under Core Image's 128. A table holds at most 3.3 MB of entries, and its Core Image copy at most 4.4 MB. |
| 1D size | 2 to 65,536 | The format's own range (section 6.1); at most 786 KB of entries. |
| Allocation | entries reserved only after the size passes, never beyond it; one extra line is refused at once | No input can make the reader allocate more than the limits above. |
| Numbers | decimal grammar of section 5.4 only; finite, and at most 1e37 in magnitude | `nan`, `inf`, hexadecimal and overflow are refused. 1e37 is section 5.4's range. |
| Domain | each lower bound below its upper bound, all finite | Section 5.6. |
| Header against data | exactly `size³` (or `size`) data lines; data before the size, a keyword after data, both table kinds, or a repeated keyword are refused | Sections 5.5, 6.2 and 7.2. |
| Unknown keywords | refused (`unsupportedKeyword`) | Section 5.3 says each line is a keyword, a comment or data, and only five keywords are defined. The specification's sample reader (Annex B) refuses others. |
| Characters | printable ASCII and tab only | Section 4, "text character". A carriage return is accepted only directly before a newline, as the sample reader accepts it. Section 5.3 calls such files not valid, but many tools write them. |
| Comments | `#` in the first column | Section 5.8. An indented `#` line is refused. |

**Fuzzing.** `ColorLookupTableTests` runs 3,000 seeded mutations of three valid files and 1,000 random byte strings. The mutations are byte changes, inserted separators and digits, deletions, truncations, inserted keyword lines and repeated runs of bytes. The seeds are `0x350` and `0xC0BE`, with `SeededGenerator`, which is SplitMix64. Every file that is read is checked against the table's invariants, and the test requires both outcomes to occur.

### 2.1 One-dimensional tables (the coordinator's addition, for group PS)

**Chosen: a parsed one-dimensional result.**

- **How a 1D file is read.** `CubeFile(data:)` reads a one-dimensional file into `CubeFile.oneDimensional(OneDimensionalColorLookupTable)`. A 1D file has the same limits as a 3D one: the file size, the line length, its own size range, the entry count and finite values.
- **The 3D initializer refuses it.** `ColorLookupTable(cubeFile:)` reads the whole file first, then refuses a valid one-dimensional file with `.oneDimensionalTable(size:)`. That case is separate from the malformed-file cases.
- **What group PS adds later.** PS can add a conversion, for example `ColorLookupTable(oneDimensional:size:)`, without changing this API.

### 2.2 The specification's terms

The Cube LUT Specification 1.0 is "© 2013 Adobe Systems Incorporated" and is "licensed for use under the terms of the Creative Commons Attribution Non-Commercial 3.0 License". The link it gives is to the BY-NC-SA 3.0 license, so the name and the link don't match.

That license governs copying and distributing the document. The repository holds no copy of it. The code was written from its text, and comments cite section numbers only (the few short quotes the first version had were replaced with section numbers, 2026-12-19).

**Reading, not legal advice:** the terms are clear for this use, because implementing the format copies nothing of the document. So the parser was written.

**Decided by the maintainer, 2026-12-19: the reader is OK as written.** It was written from the specification's text, the repository holds no copy of it, and its comments cite section numbers only. The format is listed in `THIRD_PARTY.md`.

## 3. Issue #358: the look inputs

Built in NopeCore, every rule with a passing and a failing case:

- **`ToneCurve`.**
  - It has 2 to 64 points. 64 points keep the DNG's `ProfileToneCurve` at most 512 bytes.
  - Every coordinate is finite and from 0 to 1.
  - Inputs increase strictly.
  - The first point is (0, 0) and the last (1, 1) (added after UD, section 3.1).
- **`ProfileName`.**
  - The DNG Specification 1.6.0.0 gives `ProfileName` (tag 50936) as "A UTF-8 encoded string", of type ASCII or BYTE, stored as a "Null-terminated string". So `dngBytes` is the UTF-8 bytes and a NUL.
  - The name is 1 to 255 bytes long.
  - Control characters are refused: general category Cc, which includes NUL, and U+2028 and U+2029.
  - Bidirectional formatting characters are refused: U+061C, U+200E, U+200F, U+202A to U+202E, and U+2066 to U+2069 (UAX #9, section 2).
- **`DNGLookTableSize`.**
  - Hue divisions are 1 to 90, saturation divisions 2 to 30 and value divisions 1 to 32. These are the specification's minimums and spike S6's fine grid.
  - So the data is at most 1,036,800 bytes. The size is checked before any conversion.
- **No supplied text or values.** No error carries them, and nothing is logged.

### 3.1 The tone curve: decided by the maintainer, 2026-12-19

**Decision.** A `ToneCurve` of any size from 2 to 64 points is applied exactly as given, through a documented Core Image filter that takes any number of points. NaN and infinity stay out, as `ToneCurve` already checks. The curve is applied in the develop step, which waits for group UD, so nothing of it is built here.

**The filter: `CIColorCurves`.**

- Apple documents it as the Color Curves filter: it "uses a three-channel one-dimensional color table to transform the source image pixels" (Core Image `CIFilterBuiltins.h`, protocol `CIColorCurves`, iOS 27.3 SDK; also Apple's Core Image Filter Reference, entry `CIColorCurves`, which the filter's own attributes link to). The filter's attributes give iOS 11 as its first version.
- Its inputs are `curvesData` (floating-point RGB values), `curvesDomain` (the input range, default 0 to 1) and `colorSpace` (the space the table's values are in). The develop step gives it the same curve in all three channels, sampled from the points, with a linear-gamma color space, because the DNG gives `ProfileToneCurve` in linear gamma.
- **How the points become the table** (proposed for the wiring, labeled): the DNG Specification 1.6.0.0 says readers "should interpolate the curve using a cubic spline" for `ProfileToneCurve`. Using the same spline for the HEIF and JPEG copies keeps them in step with the DNG. A spline can overshoot between points, so values are clamped to 0 to 1. Whether the spline keeps a monotonic curve monotonic is checked by the tests below; if it doesn't, the wiring uses a monotone cubic and says so.
- **Assumptions, unmeasured.** The filter interpolates linearly between table entries (Apple's documentation doesn't say), so the table is sampled densely, 4,096 entries, to keep the error under one 8-bit step. Also, the DNG requires the first point to be (0, 0) and the last (1, 1); `ToneCurve` doesn't check that yet, so the wiring either adds that rule or writes the curve to the DNG with those end points.

**The end-point rule: decided when the curve was wired (after UD).** `ToneCurve` itself requires the first point to be (0, 0) and the last (1, 1), and throws `LookInputError.endPointsNotFixed` otherwise. The other option, the DNG writer adding the end points, doesn't work for every curve: a curve with a point at input 0 whose output isn't 0 can't get a (0, 0) point added, because inputs must increase strictly, and the DNG requires that first point ("The first point must be (0.0, 0.0), and the last point must be (1.0, 1.0)", DNG Specification 1.6.0.0, ProfileToneCurve). So the copies and the DNG could only get the same curve if the end points are fixed in the value itself. The cost: a look that lifts black or dims white can't be a `ToneCurve`; it can be a `ColorLookupTable`. With the end points fixed, every two-point curve is the identity.

**The spline: a monotone cubic, not the natural cubic spline.** Worked on monotonic points (0, 0), (0.25, 0.2), (0.3, 0.7), (0.6, 0.75), (1, 1) with a natural cubic spline (zero second derivative at both ends), written here and evaluated at 4,096 inputs: it rises to about 1.19 near 0.42 and dips to about −0.29, so even clamped to 0 to 1 it falls from 1 back to 0.75 between 0.42 and 0.6. A brighter input would come out darker. The natural spline doesn't keep monotonic curves monotonic, so the develop step uses the monotone piecewise cubic of Fritsch and Carlson ("Monotone Piecewise Cubic Interpolation", SIAM Journal on Numerical Analysis 17(2), 1980), written from the paper's method: secant slopes, inner slopes the mean of their secants or 0 at a peak, a dip or a flat, both slopes of an interval scaled when α² + β² > 9, then the cubic Hermite form. It still passes through every point and is the straight line for two points, so it agrees with a DNG reader's spline wherever that spline doesn't overshoot. `ToneCurveTable`'s doc comment says so.

**Measured (iOS 27.3 Simulator and macOS 27.3, 2026-12-20):**

- `CIColorCurves` interpolates linearly between table entries: a 5-entry table of x² gave the linear interpolation between entries exactly. The assumption above holds there.
- The filter has a small error of its own: with an identity table its output was off by up to about 1/4,096 of full scale at 4,096 entries (about 1/4,096 to 1/512 at the other sizes tried, from 2 to 16,384). So 4,096 entries stays. An identity curve run through the filter would change a 16-bit copy (42,068 of 131,072 bytes differed on a test image), so `CopyLookFilter` doesn't run an identity curve (`ToneCurve.isIdentity`), and the copy is the same byte for byte.
- Core Image's default working format on the Simulator is 16-bit half floats (`CIContext.workingFormat` 2056, `RGBAh`): a plain ramp comes back up to about 0.00049 off, with or without a look. The develop step keeps the default context, as before, so a copy without a look is rendered by the same call; the tests measure the filters in a 32-bit float context.
- **`CIColorCubeWithColorSpace` keeps a table's outputs to about 8 bits.** For tables of size 4 or more its outputs were whole multiples of 1/255 (up to 0.00196 off at size 17; up to 0.0064 at sizes 60, 61 and 64), on the Simulator and on macOS; sizes 2 and 3 were exact to about 1e-5. Values above 1 or below 0 in the table didn't change that. So a copy made with a color table has about 8-bit precision from that step on, also in a 10-bit HEIF. Apple's documentation doesn't state the precision; it isn't measured on a device. The viewfinder's table mode uses the same filter, where 8 bits is what the screen shows anyway.
- On macOS 27.3 (not the Simulator), the cube filter rendered black for sizes 62 to 65 in a test program; on the Simulator every size from 2 to 65 worked. The package runs on iOS only, but a device check of the largest sizes is worth doing.

**Per-copy rendering (decisions PS23 and PS24, asked for on 2026-12-20).** The tone curve amount and the look are chosen for each copy, not once for the app, so the save path can develop a styled copy (`boostAmount` 1 and a table) and an unmodified Neutral copy (`boostAmount` 0, no look) from one RAW. `CopyRendering` (NopeCore) holds one copy's `toneCurveAmount` (0 to 1, `CIRAWFilter.boostAmount`) and `look` (`CopyLook`), with `.neutral` and `init(developedLook:look:)`, which keeps the Look's mapping (Standard 1, Flat 0). `PerCopyPhotoDeveloping` (NopeCore) adds `develop(_:to:rendering:options:metadata:)`; `RAWDeveloper` conforms, and its `DevelopedLook` methods call it with the Look's amount and the app's look (`DevelopmentOptions.look`), so `PhotoSaver` and the app's configuration are unchanged. The decoder's other settings stay the app's for every copy. Group PS builds the second copy and the Tone Curve with Styles setting. The unit test renders one RAW twice through a renderer that sets a recording decoder by the same call as Core Image's and stands in a curve for the decoder's; the real decoder's curve is checked by the opt-in camera-DNG test.

**Tests (built, in the develop step's tests):**

- Curves of 2, 5 and 64 points, and the natural spline's counterexample, are sampled and checked against a reference worked out in the test from the same points, within 1e-12 (`ToneCurveTableTests`); one value is worked by hand.
- The 5- and 64-point curves and the counterexample go through Core Image and match the reference within half a 10-bit step, 1/2,046 (`CopyLookFilterTests.curvesMatchTheReference`).
- Monotonic curves, including the 64-point largest, stay monotonic in the table and in Core Image's output.
- The identity curve (2 and 64 points) leaves the image unchanged byte for byte, and with neither a curve nor a table, or only a profile name and size, the image is rendered byte for byte as before.
- A 17-point table comes back at its grid points in Display P3 within 1/400; the curve comes before the table (table(curve(x)) within both tolerances, and at least 0.05 from curve(table(x))).
- The save pipeline with the largest look (64-point curve, 65³ table, 255-byte name, 90 × 30 × 32 look table size) writes the same tags with the same values as with no look in the DNG, HEIF and JPEG, with every optional item on; no file violates the allowlist; the DNG is the same file and its RAW image data is the camera's; no file holds the profile name; the copies' pixels change (`NopeSigningTests/CopyLookSaveTests`).

## 4. The package's license

The maintainer changed decision 186. No license text, `LICENSE`, `NOTICE` or license wording was touched here; that belongs to groups PK and UD.

## 5. Spike S6 and the decision it needs

The full result is in [LT-S6.md](LT-S6.md).

- **`CGImageDestination` can't write DNG at all.** `com.adobe.raw-image` isn't a destination type on macOS 27.3, and the repository measured the same on the iOS 27.2 Simulator earlier. So the profile can't be written through it.
- **DNG 1.6's `RGBTables`, the near-exact path, has no ImageIO key.**
- **The approximate path loses accuracy.** The hue, saturation and value look table measured a mean ΔE 2000 of 0.07 to 0.37 on a fine grid, but single colors reach 5 to 19, and a brightness-to-red look can't be held.

**Decided (2026-12-22).** The device probe (a) ran on an iPhone: the system kept `ProfileName` and `ProfileToneCurve` but dropped the look table and the hue and saturation map ([LT-S6.md](LT-S6.md), section 6). The maintainer then chose (b): the DNG profile is dropped from 1.2.0.

**The choices were:**

- **(a)** One device capture to see whether AVFoundation's `replacementMetadata` writes the profile keys, then build or drop.
- **(b)** Drop the DNG profile from 1.2.0.
- **(c)** Ask Adobe or Apple for a system path.

## 6. Checks run

| Check | Command | Result |
| --- | --- | --- |
| Package compiles with tests | `xcodebuild build-for-testing -scheme NopeKit-Package -destination 'generic/platform=iOS Simulator' -derivedDataPath <dd>` | Passed (exit 0). The log shows "command failed with exit code 0" lines for files in `Tests/NopeUITests/`, from existing main-actor warnings in those tests. None is in a file of this group. |
| App | `xcodebuild build -project App/NopeCamera.xcodeproj -scheme NopeApp -destination 'generic/platform=iOS Simulator' -derivedDataPath <dd> CODE_SIGNING_ALLOWED=NO` | Passed. |
| Watch app | the same with `-scheme NopeWatch -destination 'generic/platform=watchOS Simulator'` | Passed. |
| Repository | `scripts/check-repo.sh` | Passed. |
| Architecture | `scripts/check-architecture.sh` | Passed. |
| Security | `scripts/check-security.sh` | Passed. |
| Documentation | `scripts/check-docs.sh <dd>` | Fails, on warnings that are all on lines this group didn't change. They are in `MetadataComparison.swift`, `PhotoDetailsValues.swift`, `ShareWithoutDetails.swift` and NopeCapture's `NopeBrand` and `init()` links. The missing-comment pass lists only `LocationFix.init` and `SystemDeviceMotion.init()`, which are also not this group's. `docs/api/` was already out of date at the base (`AVFoundationCaptureBackend.init(brand:)`) and is regenerated at integration (plan 6.1). The two warnings this group's code raised were fixed. |
| Script tests | every `scripts/test-*.sh` (29) | 28 passed. `scripts/test-check-site.sh` stopped with "site/node_modules is missing: run npm ci --ignore-scripts in site/". The worktree has no site packages installed, and this group touches no site file. |

## 7. Left for after UD

**Built on 2026-12-20, after group UD** (section 9 has the commits and runs). Each item below says whether it is built.

- **The red table. Built.** The brightness-to-red table goes in `App/NopeUI/Configs/` (decision 212), as one configuration file with its DocC comment. Its unit tests in `App/NopeAppUnitTests/` cover rules 1 to 5 of 5.11 and check that pure green and pure blue lights stay visible. The cap and the shadow lift are set in device check 8. Built as `RedViewfinderConfig`: a 33 × 33 × 33 table whose output is red only, `cap × encoded(luminance)^lift`, with the luminance of linear sRGB (IEC 61966-2-1 weights 0.2126, 0.7152, 0.0722) encoded with the sRGB transfer function. **Placeholders until device check 8:** the cap 0.5 (the brightest red is half of full red) and the shadow lift exponent 0.8 (below 1 lifts the darkest tones). With them, pure green shows at about 0.44, pure red at about 0.29 and pure blue at about 0.19 of full red (`RedViewfinderTableTests` pins the order and that each stays above a tenth of the cap).
- **The coverage gate. Already done by group UD.** `App/NopeUI/Configs/` is a gated root.
- **The app sets the table. Built.** The Red Viewfinder line in `App/NopeUI/CameraScreen.swift` changes from the red multiply to `.viewfinderColorTable(redTable)` while Night Mode and Red Viewfinder are on (decision 204 (a)). Photo thumbnails keep the multiply. Built with an environment value, `drawsViewfinderInRed`, which `CameraScreen` sets on the viewfinder; the app and the Lock Screen camera read it in `RedViewfinder` (App/NopeApp/Camera/), which sets `viewfinderColorTable(RedViewfinderConfig.table)`, because NopeUI can't import NopeViewfinder. The decision is one line (`tintsViewfinder`, already tested), so no new Logic file. In Debug builds the simulated viewfinder's plain colors and target are drawn as the table maps them; the UI tests that sampled the red viewfinder (`LightAndNightModeUITests.testRedViewfinderOption`, `AstroUITests`' magnifier test) now expect a dimmed red class, `dimRed` (red above 60 of 255, green and blue under 24). Those UI tests were not run here.
- **The develop step (decision 208). Built.** The app's `ToneCurve` and `ColorLookupTable` are applied to the HEIF and JPEG copies in `Sources/NopeDevelop`. Its tests cover the hand-worked values, the order, Neutral byte for byte with neither set, and the RAW unchanged.
- **The tone curve (decided 2026-12-19, section 3.1). Built.** Apply a 2- to 64-point `ToneCurve` exactly as given with `CIColorCurves`, from a table sampled from the points. Decide the end-point rule. Tests: 2, 5 and 64 points, and monotonic curves checked against a reference computed in the test.
- **Issue #358's wiring. Built for the develop step; the DNG part waits.** The checked values are wired into the develop step and the DNG, with the metadata test that uses the largest allowed curve, table and name. `ProfileName` and `DNGLookTableSize` are carried in `CopyLook` but nothing writes them until the DNG profile is built.
- **The DNG profile. Not built.** It waits for the device spike (section 5).
- **The example app sets its own table. Not built.** That is groups EX and DG.
- **The manual. Built.** The Night Mode topic says to turn the screen's brightness down as well (5.11). **Wording approved by the maintainer, 2026-12-20 ("Approve as written"):** the new sentences under "The live picture in red" and the three sentences shortened to keep the topic within 250 words.
- **Integration. Done on this branch.** `docs/api/` is regenerated with `scripts/check-docs.sh <dd> --write`, and `llms.txt`'s lines for these notes are checked.
- **Device check 8. Not done.** It also sets the red table's cap and shadow lift, which are placeholders now.

## 8. Commands for the later unit test and coverage run

```sh
# The package's unit tests with coverage, on one Simulator lane (docs/TESTING.md):
xcodebuild test -scheme NopeKit-Package \
  -destination 'platform=iOS Simulator,name=<device>,OS=<version>' \
  -derivedDataPath <dd> -enableCodeCoverage YES \
  -only-testing:NopeCoreTests/ColorLookupTableTests -only-testing:NopeCoreTests/LookInputsTests \
  -only-testing:NopeCaptureTests/PreviewFramesTests -only-testing:NopeViewfinderTests
# The coverage gate (100% lines and regions of NopeCore and NopeCapture, the new files included),
# after a full package run rather than the subset above:
scripts/check-coverage.sh <dd>
# Or, the run of what this branch affects:
scripts/run-all-tests.sh --affected int-1.2.0
```

`ColorLookupTableTests/theLargestTablesAreRead` generates and reads a 65³ file and a 65,536-line one-dimensional file, and the fuzz tests run 4,000 inputs. Both take longer than the other tests.

## 9. The work after UD: commits and runs

Commits on `db-LT` after the merge of `int-1.2.0` (968bfa7c), each signed off:

- 8c8d81d2 Add an app's copy look to the development options (#358)
- 15bd7d0a Apply an app's tone curve and color table to the copies (#358)
- a6205205 Add Red Viewfinder's brightness-to-red table to the app's configuration (#350)
- 907f3458 Draw Red Viewfinder through the red table in Night Mode (#350)
- 980d8d9c Describe the red table and screen brightness in the Night Mode topic (#350)
- 99b3f9c6 Choose the tone curve amount and look for each developed copy (#358)
- 215cd950 Mark the red table's entries as table values for the color check (#350)
- and the commit with these notes, the regenerated `docs/api/` and the coverage fix.

Runs, on the iOS 27.3 Simulator "b9 iPhone 18 Pro", 2026-12-20: the package's unit tests with coverage, the app's unit tests (the `NopeUI` scheme) with coverage, `scripts/check-coverage.sh`, `scripts/check-repo.sh`, `check-architecture.sh`, `check-security.sh`, `check-no-ai.sh`, `check-manual.sh` and `check-docs.sh`. The results are in the group's report. Then the 23 UI tests of `LightAndNightModeUITests.swift` and `AstroUITests.swift`, including the two changed for the dimmer red, passed on the same Simulator.

**What remains:** the example app's own table (groups EX and DG); device check 8, which sets the red table's cap and shadow lift and measures its energy; a device measurement of `CIColorCubeWithColorSpace`'s precision and of the largest cube sizes; the UI tests that expect the dimmed red; and group PS's second copy and Tone Curve with Styles setting, on `CopyRendering`.

