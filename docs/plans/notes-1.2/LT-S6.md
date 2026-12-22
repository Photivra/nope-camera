# Spike S6: an app's look as a DNG camera profile (#350, decision 208)

Plan: `docs/plans/1.2.0-developer-base.md` on `plan-1.2.0`, section 4 and section 5.11 ("Embedded in the DNG"). Run on 2026-12-19 for group LT, on the maintainer's Mac (macOS 27.3, Xcode 27.3, iOS SDK 27.3), with no Simulator and no device. Nothing for the DNG profile was built.

## Result in one paragraph

**The DNG profile can't be written the way 5.11 assumes, and the part comes back to the maintainer.** ImageIO has keys for the profile tags, but `CGImageDestination` can't write a DNG at all, so the profile can't be written through it. The one system path left is AVFoundation's `replacementMetadata(for:)`, which the app already uses to write each DNG; whether it writes the profile tags is unmeasured and needs a device. The DNG 1.6 tag that could hold a `.cube` table nearly as is, `RGBTables`, has no ImageIO key, so only byte editing could write it, which AGENTS.md rules out. The approximate path, a hue, saturation and value look table, loses accuracy as 5.11 expected: mean ΔE 2000 0.07 to 0.37 with a fine grid, but single colors up to 5 to 19 for ordinary looks and 76 for a brightness-to-red table (section 4).

## 1. Can ImageIO write the profile tags through `CGImageDestination`?

**No, because ImageIO can't write DNG at all.**

- **The keys exist.** The iOS 27.3 SDK's `ImageIO/CGImageProperties.h` declares these keys of `kCGImagePropertyDNGDictionary`, each available from iOS 12.0:
  - `kCGImagePropertyDNGProfileName`;
  - `kCGImagePropertyDNGProfileToneCurve`;
  - `kCGImagePropertyDNGProfileLookTableDims`;
  - `kCGImagePropertyDNGProfileLookTableData`;
  - `kCGImagePropertyDNGProfileLookTableEncoding`;
  - `kCGImagePropertyDNGProfileEmbedPolicy`;
  - `kCGImagePropertyDNGProfileCopyright`.
- **No DNG writer (measured).** `CGImageDestinationCopyTypeIdentifiers()` on macOS 27.3 lists 22 types, and `com.adobe.raw-image` isn't one of them. The repository recorded the same for the iOS 27.2 Simulator and macOS 27.2: `DetailFreeCopyWriter` says "ImageIO can't write DNG", which is why `DNGDetailFreeWriter` exists.
  - **Assumption:** a device has the same list. It isn't measured on iOS 26 or 27 hardware.
- **The system path the app already uses.** The app's DNG is written by AVFoundation: `AVCapturePhoto.fileDataRepresentation(with:)`, with a customizer whose `replacementMetadata(for:)` returns the allowlisted dictionary (`SystemCaptureHardware.swift`, `MetadataCustomizer`). `AVCapturePhotoOutput.h` says the dictionary takes keys from `CGImageProperties.h`.
  - **Not measured:** whether AVFoundation writes the `DNGDictionary` profile keys into the DNG, or drops them. A unit test can't check it, because the Simulator has no camera. It needs one capture on a device, with the keys in the replacement dictionary, read back with ExifTool.
- **No RGB table key.** There is no key for `RGBTables` (DNG 1.6.0.0, tag 52543) in the iOS 27.3 SDK. A table in that tag could be written only by editing bytes, which AGENTS.md rules out ("remove metadata through system APIs, never by editing bytes"). The plan says this case comes back to the maintainer rather than editing bytes (5.11).

## 2. Can a newer DNG version store a `.cube` table exactly?

**Nearly, in a narrow case, and not through system APIs.** These points are from the text of the DNG Specification 1.6.0.0 (Adobe, December 2021), "Additional Tags for Version 1.6.0.0", `RGBTables`:

- **The tag.** `RGBTables` holds RGB-to-RGB lookup tables "associated with Semantic Masks". One table with no semantic name is a "background table".
  - **Reading of the text:** with only that table, the background weight is 1 for every pixel, so the table applies to the whole picture. This is not tested in any editor.
- **Size.** Divisions must be 2 to 32, so a 33 or 65 `.cube` table must be resampled. A table of size 2 to 32 could be copied with its entries reordered: the tag loops red outermost and blue innermost, the opposite of `.cube`'s red-fastest order.
- **Encoding and values.** Each table declares its gamma (linear, sRGB, 1.8, 2.2 or Rec. 2020) and primaries (sRGB, Adobe RGB, Display P3, Rec. 2020 or ProPhoto). A 32-bit float entry is "0.0 to 1.0".
  - So a `.cube` table with an input domain other than 0 to 1, or with outputs outside 0 to 1, can't be stored as is.
  - A `.cube` file names neither its gamma nor its primaries (Cube LUT Specification 1.0, section 5.6), so the app would have to declare them. **Assumption:** most looks are made for sRGB or Rec. 709-encoded values.
- **Order in processing.** The tables "should be applied after the ProfileToneCurve tag".
- **ImageIO.** As section 1 says, the tag has no ImageIO key.
- **Do Lightroom and Apple Photos honor it? Not measured.** Lightroom isn't on this Mac. Without a system API, a test file with the tag could be made only by editing bytes, which this spike doesn't do.

The DNG 1.7 specification (2023) was not read for this spike, because Adobe's address for it returned 404 on 2026-12-19. The 1.6.0.0 text was read from a third-party copy of Adobe's PDF. Before anything is built, the maintainer should obtain a copy from Adobe and check whether 1.7 changed `RGBTables`.

## 3. The approximate path: a hue, saturation and value look table

`ProfileLookTableDims`, `ProfileLookTableData` and `ProfileLookTableEncoding` (DNG 1.6.0.0, tags 50981, 50982 and 51108):

- **The table.** It holds a hue shift in degrees, a saturation scale and a value scale for each node of a hue, saturation and value grid. Hue divisions must be at least 1, saturation divisions at least 2 and value divisions at least 1.
- **The color space.** The table is applied to linear ProPhoto RGB converted to hue, saturation and value. With encoding 1, the value is indexed in sRGB encoding.
- **When it applies.** It applies "after any exposure compensation and/or fill light stages, but before any tone curve stage".
- **A rule for its entries.** "All zero input saturation entries are required to have a value scale factor of 1.0". So a table can't brighten or darken grays through this tag, and a look that changes grays needs the tone curve too.
- **The tone curve.** `ProfileToneCurve` (tag 50940) is a list of points "in linear gamma", from (0, 0) to (1, 1), which readers "should interpolate … using a cubic spline". So an app's curve can be stored only after its points are converted to linear values.

## 4. Conversion error, measured (ΔE 2000)

**Method.** The measurement program is [LT-S6-measure.swift](LT-S6-measure.swift), which runs with `swiftc -O` on a Mac. It is a model of the DNG text above, not any editor's output.

- **The tables.** Eight tables of size 33 are generated in code. None is a third-party file.
- **Applying a table.** Each table is applied to sRGB-encoded values with trilinear interpolation.
- **Fitting the look table.** The program fits a look table with `ProfileLookTableEncoding` 1. At each node it converts the node to linear sRGB, clips it, applies the `.cube` table and reads back the hue shift and the saturation and value scales. Zero-saturation entries are kept at a value scale of 1, as the specification requires.
- **The comparison.** 20,000 seeded random sRGB colors go through the look table in linear ProPhoto RGB, with hue interpolated around the circle. Each result is compared with the `.cube` result, in CIE Lab with a D50 white point, by CIEDE2000 (Sharma, Wu and Dalal, 2005).
  - **The ΔE check.** The ΔE 2000 code reproduces that paper's first test pair, 2.0425.
- **Two grids.** 36 × 8 × 16 is a coarse grid. 90 × 30 × 32 is a fine one.
  - **Assumption:** the fine grid is close to what editors' own profiles use. It wasn't measured.

| Table | Grid H × S × V | Mean ΔE 2000 | 95th percentile | Maximum |
| --- | --- | --- | --- | --- |
| identity | 36×8×16 | 0.54 | 2.57 | 4.64 |
| identity | 90×30×32 | 0.08 | 0.43 | 1.77 |
| warm (R ×1.06, B ×0.90) | 36×8×16 | 0.77 | 3.08 | 12.26 |
| warm (R ×1.06, B ×0.90) | 90×30×32 | 0.11 | 0.49 | 19.42 |
| contrast S-curve, per channel | 36×8×16 | 0.43 | 1.39 | 6.93 |
| contrast S-curve, per channel | 90×30×32 | 0.07 | 0.23 | 5.28 |
| half saturation | 36×8×16 | 0.85 | 3.17 | 7.54 |
| half saturation | 90×30×32 | 0.20 | 0.93 | 3.06 |
| black and white | 36×8×16 | 0.71 | 3.36 | 10.14 |
| black and white | 90×30×32 | 0.17 | 0.81 | 4.27 |
| teal shadows, orange highlights | 36×8×16 | 0.70 | 2.84 | 9.50 |
| teal shadows, orange highlights | 90×30×32 | 0.12 | 0.54 | 15.11 |
| channel mix (film-like) | 36×8×16 | 0.78 | 2.96 | 6.60 |
| channel mix (film-like) | 90×30×32 | 0.16 | 0.76 | 2.55 |
| brightness to red | 36×8×16 | 1.31 | 4.50 | 75.12 |
| brightness to red | 90×30×32 | 0.37 | 0.81 | 76.50 |

**Reading.**

- **Most colors are close.** With the fine grid, the mean is below 0.4 for every table and the 95th percentile below 1. Both are under the roughly 1 to 2 ΔE that is often quoted as just noticeable, which is a rule of thumb and not a specification.
- **Single colors are not.** The maximum reaches 5 to 19 for ordinary looks. **Assumption:** this is where saturated colors meet the sRGB gamut edge. The `.cube` table defines nothing outside sRGB, so the fit clips there.
- **The identity table isn't exact either,** for the same reason.
- **Brightness to red can't be held.** A hue shift and saturation scale can't send a gray to red, because a gray has no hue and its saturation scale multiplies 0, so grays stay gray (maximum 76). That is the kind of look a DNG look table can't hold. It doesn't affect Photivra Nope Camera, which embeds no profile.

## 5. What this means for decision 208's extension

**What is settled.** Nothing for the DNG profile is built. The parser and the viewfinder's table mode don't depend on it.

**The maintainer's choice.** Which of these to do (5.11: "this part comes back to the maintainer"):

- **(a)** Measure the AVFoundation path on a device first: one capture whose replacement dictionary carries `ProfileName`, `ProfileLookTableDims`, `ProfileLookTableData`, `ProfileLookTableEncoding` and `ProfileToneCurve`, read back with ExifTool. If they are written, build the approximate look table path with the error above documented. If not, the extension is dropped.
- **(b)** Drop the DNG profile from 1.2.0 and keep the look for the HEIF and JPEG copies only, as decision 208 first said.
- **(c)** Ask Adobe or Apple for a system path for `RGBTables`. A system path is the only exact one, and there is none today.

**Result (2026-12-22).** The maintainer chose (a). On the maintainer's iPhone 16 Pro Max (2026-12-22), AVFoundation kept `ProfileName` and `ProfileToneCurve` in the DNG but dropped the look table (`ProfileLookTableDims`, `ProfileLookTableData`, `ProfileLookTableEncoding`) and the hue and saturation map. 2 of the probe's 9 tags survived, so a DNG can't carry a color table's look (section 6). The maintainer then chose (b): the DNG look is dropped from 1.2.0, and picture styles go on the HEIF and JPEG copies only.

**The terms of the specification.** The DNG specification's notice says no part "may be reproduced" without Adobe's consent. This note cites sections and keeps quotes short, as AGENTS.md asks for specifications. The DNG patent license that AGENTS.md already names covers the app writing DNG files.

## 6. Device result (2026-12-22)

The probe of `docs/plans/notes-1.2/DB-LT.md`, section 9, on an iPhone 16 Pro Max, one photo from a rear camera, read back with `LT-S6-readback.swift`:

| Tag | Written |
| --- | --- |
| `ProfileName` | Yes, the value given |
| `ProfileToneCurve` | Yes, the values given |
| `ProfileLookTableDims`, `ProfileLookTableData`, `ProfileLookTableEncoding` | No |
| `ProfileHueSatMapDims` and its data | No |

- The DNG opens in Apple's RAW decoder on macOS, and its tone curve changes the decoded picture. It was not opened in Preview's or Photos' windows or in another editor.
- With the probe's tags, the app's read-back refused the photo, as section 9 expected, so nothing reached Photos.
- **Decision.** A missing look table is a no-go (section 9), so the maintainer dropped the DNG look from 1.2.0. He then had the unused `ProfileName`, `DNGLookTableSize` and `CopyLook`'s two DNG fields removed from the package before 1.2.0 shipped them (2026-12-22).
