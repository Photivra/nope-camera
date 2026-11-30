# Group L: a preview inside RAW files (#131)

Branch `n110-L`, from `int-1.1.0` (`8e40237`, T1 merged). Plan: [1.1.0.md](../1.1.0.md) on `plan-1.1.0`, 3.15, 4.5 (row R11), 5.1, 5.3 (row L), 5.9 and 5.10; design: `docs/design/release-1.1.md`, sections 19, 39.1 (strings 145 to 147), 39.3 (243, 244) and 40; figure `release-1.1/small-changes.svg`, panel A. Decision 52 (a): the app makes the preview from the same RAW data.

There is no research phase, no flag and no setting (plan 4.5): every DNG the app saves holds a preview from the moment this group is merged. What the research would have measured is device check 19, below.

## What was built

- **Who makes it (decision 52 (a)):** the app. `NopeDevelop/DNGPreviewWriter.swift` decodes the DNG's own RAW data with ImageIO (`CGImageSourceCreateThumbnailAtIndex`, always from the RAW data, the decoding the Last Photo viewer's preview uses), at most 1024 px on the long side (the design's default, sections 19 and 40), draws it into an 8-bit sRGB bitmap and encodes it with the system JPEG encoder at quality 0.8, 0.6 or 0.4, the first within the 300,000-byte budget; if none fits at 1024 px, the same three at 768 px; if none fits then either, no preview (values provisional until device check 19; the owner, 2026-11-30). The time the step takes is a new `SaveTimings.preview`, shown as "Making the Preview" in Photo Details › Timing, so device check 19 can read what it adds to a save. `RAWDeveloper` conforms to the new `DNGPreviewing` protocol through the writer, so the app's and the Lock Screen camera's pipelines get previews with no change to `NopeApp.swift` or `NopeCaptureExtension.swift`. The camera's own thumbnail (52 (b)) is not used, so string 244 is not used.
- **Where it sits:** a directory reached through a new `SubIFDs` (`0x014A`) entry in IFD0, with `NewSubFileType` 1, `Compression` 7 (one JPEG strip), `PhotometricInterpretation` 6, 8-bit RGB and `PlanarConfiguration` 1. No `PreviewColorSpace`: in the file-compatibility matrix ImageIO reported it as a `{DNG}.PreviewColorSpace` key of the RAW itself, which the read-back rejects (found and fixed in this group's first unit run); a JPEG preview is read as sRGB without it. IFD0 stays where it is and keeps the RAW. Measured with ImageIO on macOS 27 on this Mac (2026-11-29, a 256 × 256 test DNG): ImageIO finds a preview placed in `SubIFDs`, in a directory chained after IFD0 (`Compression` 7 or 6), and returns it as the file's thumbnail; with the chained directory, ImageIO also reports that directory's `Compression` and `Orientation` as the RAW's own (`{TIFF}.Compression` 7 instead of 1), and with `SubIFDs` it does not. `SubIFDs` is also where DNG 1.7 puts previews. `qlmanage` did not finish on the test files within two minutes, so Finder and Quick Look are not measured here: device check 19.
- **How iOS's ImageIO describes a DNG with a preview (measured in the iOS 27.2 Simulator, 2026-11-29):** it still opens it as one `com.adobe.raw-image` with the RAW's `{TIFF}` values, but its top-level `Depth` becomes 8 and `ProfileName` sRGB, the preview's, where macOS 27 reports the RAW's 16 and Display P3. For the hand-built 256 × 256 test DNG, whose RAW data ImageIO can't decode, it also reports the preview's pixel size (512 × 384 for a 512 × 384 preview). The same happens with the preview chained after IFD0, and with any of the preview directory's optional tags left out. A DNG from an iPhone's own camera that holds a JPEG preview (one file, read locally and not kept) also reads as `Depth` 8 on iOS, with its full pixel size. So the file-compatibility matrix now checks a preview DNG's bit depth from IFD0's `BitsPerSample` with the project's reader, not from ImageIO's `Depth`. Whether iOS on a device reports a camera DNG with the app's preview at its full size, and whether Photos or other apps use `Depth` or the pixel size from ImageIO, is part of device check 19.
- **Orientation:** ImageIO applies IFD0's `Orientation` to a `SubIFDs` preview (measured as above: orientation 6 turned a 256 × 192 preview into 192 × 256), so the preview is stored in the RAW's own orientation, decoded without the orientation applied, and shows upright. A mirrored front-camera photo works the same way, through the orientation value only.
- **The byte-level code:** `DNGPreviewLayout` in the same file. It walks every directory once (64 at most), records every offset field and every out-of-line value and image strip, inserts the 12-byte entry at its ascending place in IFD0, moves every offset at or after it by 12, and appends the preview's directory and the JPEG on a word boundary. It refuses (and the DNG is then saved as the camera wrote it): anything but a classic TIFF, a directory or value outside the file, an unknown field type, a loop, a tag of image data given twice, an IFD0 that already has `SubIFDs` (a file that already has a preview) or a Content Credentials store, directories, values or image data that share bytes (data that crosses the insertion point among them), a SHORT offset that would overflow, a full IFD0, and a file that would pass 4 GB. It removes and rewrites no tag. It is the same insertion `DNGManifestSlot` makes for the signature, written again here because `NopeDevelop` can't import `NopeSigning`.
- **The save (`PhotoSaver`):** the order is the plan's: the preview, the read-back of the file with it, the signature (the signer makes its slot in the file with the preview, so the signature covers it), the signed file's read-back. The read-back fails closed: a file with a preview that fails it is dropped and the DNG as the camera wrote it is checked and saved instead, so a preview never costs a photo. A DNG that can be signed only without its preview is saved signed without it, so a preview never costs a signature. With signing off or unavailable the preview is kept. HEIF and JPEG files are developed from the DNG without the preview and are unchanged; a processed fallback gets none. Every frame of a burst, bracket, interval or Astro series is saved through the same path, so each DNG holds one.
- **The RAW stays the same single unprocessed Bayer frame:** the preview is extra data. The read-back compares IFD0's image data with the camera's byte for byte, with and without the preview, as before.
- **The allowlist:** `MetadataField.preview` adds `SubIFDs` and the preview directory's eleven tags (locked, DNG only, not required). `DNGPreviewRules` (in `MetadataAllowlist.swift`) checks each value, and the preview's JPEG: only the segments the system encoder writes (`APP0` JFIF, `APP1` EXIF, `APP2` ICC, the empty IPTC `APP13`, structure segments), and in its EXIF only the pointer, `ColorSpace`, `PixelXDimension` and `PixelYDimension`. A second embedded picture, a preview in a HEIF or JPEG, or any other tag, segment, XMP or value fails as `MetadataViolation.unexpectedPreview` or as an unexpected tag or value. `TIFFReader` records each `SubIFDs` directory of a DNG as a `MetadataInventory.EmbeddedPreview`, reading its JPEG with `JPEGReader` only for a DNG, so the readers can't call each other without end.
- **Photo Details:** in the Files group, directly under a RAW file with a preview, "Preview for file browsers" with "JPEG, 1024 px" (VoiceOver: "Preview for file browsers, JPEG, 1024 pixels"), the RAW file's size as "24.6 MB, of which preview 0.2 MB" in the system's byte-count format, and string 146 as the group's footer. A HEIF or JPEG has neither; for a RAW pair they belong to the RAW only. At the largest text sizes the value goes under the title, as for every `DetailRow`. The preview's tags show in Every Tag under TIFF with "(preview)" in their names.
- **Docs:** `docs/PRIVACY.md`, "Exact tags by format" (one row) and a paragraph on the preview before "ImageIO's own keys".

## Files outside the row

- `App/NopeApp/DebugTools/SimulatedSaving.swift` (no group's file in wave 1): the simulated developer gives the simulated DNG a preview and the simulated read-back reports it, so the UI tests reach the row through the real save. Every UI test that saves a simulated RAW now has the preview row in Photo Details. This is a simulation of the writer, not a switch.
- `Tests/NopeCoreTests/TestFiles.swift`, `MetadataPlanTests.swift`, `Tests/NopeSigningTests/FileCompatibilityTests.swift`: the metadata tests and the file-compatibility fixtures, as the row says. `CleanFiles.dng(for:)` now includes the preview whenever the allowlist allows it, so every existing property and fuzz test runs with it.

## Tests

New:

- `Tests/NopeCoreTests/DNGPreviewTests.swift`: `DNGPreviewReadBackTests` (the reader records the preview in both byte orders; with and without the preview the RAW data is the same and both pass; only a DNG's previews are read; a preview that isn't one JPEG strip; every rule of `DNGPreviewRules` failing on its own; no details of its own in the JPEG or the directory; at most one preview; only a DNG may hold one; the exact tag set for 222 switch combinations, signed and unsigned, with any other tag in the preview directory failing; 3,000 damaged previews never crash the reader and pass only when clean; the details' values) and `DNGPreviewSaveTests` (the DNG saved with its preview and the HEIF without; no preview made; three ways a preview fails the read-back; the preview is in the file the signer gets and in the saved signed DNG; signed without the preview when it signs only without; unsigned with the preview when no signature can be made, the retry included; signing off and no signer; HEIF-only and a processed fallback; a series of three).
- `Tests/NopeDevelopTests/DNGPreviewWriterTests.swift`: `DNGPreviewLayoutTests` (the preview added and nothing else changed in both byte orders, the RAW data byte for byte, exactly the new tags, word alignment, the read-back passes, a second preview refused; every refusal; loops and too many directories; data across the insertion point; overflows; every kind of offset moved; 8,000 damaged files never crash the writer, and whenever it adds a preview the RAW data the reader finds is unchanged) and `ImageIOTests.DNGPreviewWriterTests` (the whole step on a DNG ImageIO opens: the read-back passes, the preview decodes at 1024 × 768; upright for all eight orientations through ImageIO's thumbnail; no preview when it can't be made or placed; the first JPEG quality within the budget; the decoder keeps the stored orientation).
- `Tests/NopeSigningTests/DNGPreviewSigningTests.swift`: a signed DNG with its preview verifies (data hash match, only the untrusted credential failing), opens in ImageIO as one DNG, and still holds the preview and the camera's RAW data; one bit changed in the preview makes it `Invalid` with `assertion.dataHash.mismatch`.
- `App/NopeAppUITests/DNGPreviewUITests.swift`: the row, its spoken value, the size line and the footer for a RAW; a RAW pair (one row, the HEIF without); a HEIF (none); the largest text size, Night Mode (all red) and right to left, each with audits.

Changed: `MetadataPlanTests` (`ExpectedTags.preview` in the DNG's locked set), `CleanFiles` (the preview), `FileCompatibilityTests` (every DNG of the 260-file matrix holds a preview placed by the app's writer, with a stand-in picture because ImageIO doesn't decode a hand-built DNG; HEIF and JPEG hold none).

Results: see "Results" at the end.

## Strings added (for the owner's Honesty review)

All in `Sources/NopeUI/Resources/Honesty.xcstrings`, each with its translator comment, marked as draft wording for the Honesty review:

| Design | Key | Where |
| --- | --- | --- |
| 145 | `Preview for file browsers` | Photo Details, Files, the row under the RAW file |
| 145 | `JPEG, %@ px` | Its value; the number is written without grouping, "1024" |
| 145 (spoken) | `Preview for file browsers, JPEG, %@ pixels` | The row's VoiceOver label, "px" said as "pixels" (section 19); one whole sentence, not joined fragments |
| 146 | `The preview is a small processed picture that nope. makes from the same RAW data, so Finder and Files can show a thumbnail. The RAW data is not changed by it.` | The footer of the Files group when the RAW file holds a preview |
| 243 | `%@, of which preview %@` | The RAW file's size with the preview's share |

One more string, in `Sources/NopeUI/Resources/Localizable.xcstrings` (not a Honesty claim): `Making the Preview`, the Timing row for the preview step (added for device check 19, decision 3).

Not added here: string 147 (the Honesty screen entry, group K's, below) and string 244 (the camera's own thumbnail, not built).

Honesty points for the review: 146 says "so Finder and Files can show a thumbnail"; that the browsers actually use this preview is device check 19 and is not yet seen on a device. "The RAW data is not changed by it" is checked on every save by the byte-for-byte read-back.

## Hand-offs

- **Group K (Honesty screen, wave 4):** string 147, "A Preview Inside RAW Files", directly after "The RAW Is Never Changed" (design 19). Its "a signature covers it with the rest of the file" is what `DNGPreviewSigningTests` checks; "The preview holds no details of its own" is what `DNGPreviewRules` enforces.
- **Integration:**
  - `docs/research/capture-and-file-settings.md`, the embedded thumbnail line, per decision 54 (4): "off for HEIF and JPEG; each DNG holds one preview made from its own RAW data."
  - `scripts/ui-test-shards.txt`: the six new tests are listed (the brief asked for it so `scripts/ui-test-shards.sh check` passes); reconcile the shards at integration.
  - `llms.txt`: this file.
  - `docs/api/`: regenerate for `DNGPreviewing`, `DNGPreviewRules`, `MetadataInventory.EmbeddedPreview`, `MetadataInventory.previews`, `MetadataViolation.unexpectedPreview`, `PhotoDetails.Preview`, `PhotoDetails.File.preview`, `DNGPreviewWriter` and `RAWDeveloper.addingPreview(to:)`.
  - `docs/TESTING.md`: "Metadata tests" and "File compatibility" can name the preview tests; the device check below belongs in "On-device checks".
  - `docs/ARCHITECTURE.md`, "From capture to Photos": the preview step between building the files and the read-back.
  - Comments that are no longer true, in files outside this row: `ImageIOThumbnailer` ("the app's files embed no thumbnail": a DNG now does; the thumbnailer still decodes from the RAW data, `kCGImageSourceCreateThumbnailFromImageAlways`), and `docs/PRIVACY.md`'s other sections are unchanged.
  - `CHANGELOG.md`: every RAW file now holds a small preview when one can be made, so file browsers can show a thumbnail (worded by what device check 19 saw, decision 4 below).
  - The design's example size line "24.6 MB, of which preview 0.2 MB": the system's byte-count format writes a preview of that size as "245 KB", so the line reads "24.6 MB, of which preview 245 KB"; the mockup's example should follow.
  - The YCbCr tags (`YCbCrSubSampling`, `YCbCrPositioning`, `ReferenceBlackWhite`) are not written; whether `dng_validate` or a raw editor wants them is a question for after device check 19.
  - The Lock Screen camera's memory limit during the preview step is measured at device check 19.
- **Group G (wave 2, takes `PhotoSaver.swift` and the metadata files next):** the preview is image data, not an optional detail; a DNG copy without optional details keeps it (design 7 and 19). `DNGPreviewRules` and the `previews` inventory are what a copy's read-back should check too.

## Help topics affected (for MW)

`manual/en-US/whats-in-this-photo.md` (the new row, the size line and the footer), `manual/en-US/open-raw-files.md` and `manual/en-US/shoot-raw.md` (a RAW file now shows a thumbnail in file browsers, once device check 19 shows it), `manual/en-US/details-in-each-photo.md` (the preview is in every RAW file and holds no details). `scripts/check-manual.sh --touched origin/int-1.1.0` reports no topic touched by this branch.

## Review fixes (Fable's review, 2026-11-30)

- F1: `everyKindOfOffsetMovesWithTheBytes` now puts SHORT FreeOffsets, JPEGInterchangeFormat and TileOffsets data after the insertion point, and checks each offset is its old value plus 12 and still points at the same bytes; the tiles, which the reader takes as the RAW data, read back the same.
- F2: `docs/PRIVACY.md` says a DNG holds a preview "when one can be made", and gives the 768-px step.
- F4: quality 0.4 and the 768-px size (decision 3), tested with a budget only the 768-px picture meets.
- F5: the orientation test marks the stored top-left corner and checks where ImageIO shows it for all eight orientations.
- F6: `SaveTimings.preview` and the "Making the Preview" Timing row.
- F8: the writer's fuzz test also checks that every tag after the insertion was there before or is the preview's. A new byte-for-byte test, in both byte orders, removes the 12-byte entry and cuts off what was appended, then compares with the original: only IFD0's count and offset fields differ, each by exactly 12.
- F9 and F10: the read-back rejects a JPEG preview with a JFIF thumbnail (`EmbeddedPreview.jfifThumbnailPixels`) or with EXIF `ColorSpace`, `PixelXDimension` or `PixelYDimension` that don't match the picture. The writer pairs FreeOffsets with FreeByteCounts (an unpaired one, or one whose SHORT offset would overflow, is refused) and refuses any file whose directories, values or image data share bytes (`overlappingData`, which also covers data across the insertion point). The writer's fuzz test found such a damaged file, whose value overlapped IFD0's entries and so changed with them.
- F11: the Honesty catalog keys are in the catalog's order; the NopeCore tests are the suite `DNGPreviewTests` (`ReadBack` and `Save`); the visible "JPEG, 1024 px" and the spoken form are asserted in `Tests/NopeUITests/DNGPreviewTextTests.swift`.

## Owner decisions (2026-11-30)

1. **The preview ships in 1.1.0, and device check 19 is a hard release gate.** Besides the criteria below, two more are required: (a) on the device, ImageIO's `PixelWidth` and `PixelHeight` for the app's DNG equal the RAW's; (b) Photos on the iPhone and on the Mac, at 100%, shows RAW detail, not the 1024-px preview. If either fails, the preview is removed by deleting `extension RAWDeveloper: DNGPreviewing` (`DNGPreviewWriter.swift`), with the row, the strings and the Honesty entry.
2. **If Finder ignores the `SubIFDs` preview,** there is no preview in 1.1.0 (no row, no strings), and the camera's own thumbnail (decision 52 (b)) is for 1.2.0. Check 19 has a control: the same photo saved without a preview.
3. **Smaller steps before giving up:** quality 0.4, then 768 px (built; provisional until check 19). The added save time is measured with the new Timing row, and the burst threshold is a tenth of the burst rate (plan 4.4).
4. **String 146 stays;** check 19 must see Finder and Files both show the preview's thumbnail against the control. Otherwise strings 146 and 147 and the sentence in `docs/PRIVACY.md` say only what was seen.
5. **A DNG that signs only without its preview is saved signed without it:** as built.
6. **No preview, no row:** as built.

## Device check 19 (takes the place of R11; plan 4.5 and 7) — a hard release gate

Made in the first sitting with the phone, on a build of the integrated branch from the Mac. A RAW, a RAW pair, a burst frame, a bracket frame, a Lock Screen camera RAW and a signed RAW, taken in each of the four orientations and with the front camera mirrored, and **a control: the same scene saved by a build without the preview.**

1. Moved to a Mac (macOS 27): Finder's icon view and Quick Look show the preview as the thumbnail (and not for the control); Preview and `sips` open the file; `exiftool -a -G1 -u` lists exactly the allowlist with the preview's directory, and nothing in its JPEG beyond `DNGPreviewRules`.
2. On the iPhone and an iPad: Files shows the preview as the thumbnail (and not for the control).
3. **ImageIO on the device:** `PixelWidth` and `PixelHeight` of the app's DNG equal the RAW's (`DefaultCropSize`), with and without the preview. (In the Simulator a hand-built DNG reads at the preview's size, and every DNG with a preview reads `Depth` 8.)
4. **Photos on the iPhone and the Mac at 100%:** the photo shows RAW detail, not the 1024-px preview, compared with the control.
5. The file-compatibility checks (#58) on those files: `scripts/check-file-compat.sh` with `exiftool`, `dng_validate` and `c2patool`.
6. The signature verifies; the preview is upright for every orientation and for the mirrored front camera.
7. What it costs: the preview's size in bytes (within 300,000), its long side, and which quality and size it took; the time from Photo Details › Timing › Making the Preview; the burst rate with it against the control build (`docs/TESTING.md`, "Burst rate"); the Lock Screen camera's memory during the step.

**Pass:** all of the above. In particular, 3 and 4 hold, Finder and Files show the preview where the control has none, the tag set is the allowlist's, the signature verifies, the preview is upright, and the burst rate drops by less than a tenth. **Fail:** fixed, or the preview removed (decision 1). If Finder ignores the `SubIFDs` preview: no preview in 1.1.0 (decision 2). If only Files or only Finder shows it: strings 146 and 147 and the `docs/PRIVACY.md` sentence say only what was seen (decision 4).

## Questions that were open (all decided on 2026-11-30)

1. Decided (decision 2 above): if Finder ignores `SubIFDs`, no preview in 1.1.0.
2. Decided (decision 1 above): ImageIO's pixel size on the device and Photos at 100% are required criteria of check 19.
3. Decided (decision 3 above): qualities 0.8, 0.6, 0.4, then 768 px, provisional until check 19.
4. Decided (decision 3 above): the burst rate may drop by less than a tenth.
5. Decided (decision 4 above).

## Results after the review (2026-11-30, on `int-1.1.0` at `57ef8cc` merged in)

- `build-for-testing`, scheme `NopeApp`: passes on the slot's iPhone 18 Pro and iPad Air 11-inch (M4) Simulators (iOS 27.2).
- Unit tests with coverage: **1,865 tests pass** (runs of 317, 58, 50, 1,288 and 152). `scripts/check-coverage.sh`: **100% of lines and regions** (NopeCore 9,645/9,645 lines and 5,103/5,103 regions; NopeDevelop 469/469 and 271/271; NopeCapture 1,050/1,050 and 477/477; NopeSigning 413/413 and 220/220).
  - One failure found and fixed: the writer's fuzz test (F8's new tag check) found a damaged file whose value overlapped IFD0's entries (`overlappingData`, above). It was not rerun to pass.
- UI tests, `scripts/run-ui-test-shard.sh --only`, each once with retry off: 45 tests on each device. They are the six preview tests, all of `PhotoDetailsUITests`, `testLastPhotoDetailsListWhatWasSaved`, and every test of `PrivacyCoverUITests` (I), `CaptureStatusUITests` (D) and `ShutterSoundUITests` (C). iPhone: 44 passed and 1 skipped (`testDetailsOnIPad`). iPad: 45 passed. They ran on `9a3cb97`; the one change since (`146d5af`) is in the byte-level writer and its unit tests, which the simulated save of the UI tests doesn't use.
- `check-architecture.sh`, `check-security.sh`, `check-manual.sh`, `check-localization.sh` and `ui-test-shards.sh check` (489 tests) pass. `check-repo.sh` fails only on `llms.txt` not listing the notes files.

## Results (2026-11-29 and 30, iOS 27.2 Simulator, Xcode 27.2, the Mac's Simulator slots)

- `xcodebuild build-for-testing`, scheme `NopeApp`: passes on iPhone 18 Pro and iPad Air 11-inch (M4).
- Unit tests, scheme `NopeKit-Package`, with coverage and the atomic counters (TESTING.md, "Unit tests and coverage"): **1,658 tests pass** (runs of 253, 58, 47, 1,171 and 129). `scripts/check-coverage.sh`: **100% of lines and regions** (NopeCore 9,169/9,169 lines and 4,880/4,880 regions; NopeDevelop 461/461 and 262/262; NopeCapture and NopeSigning unchanged at 100%).
- Failures found and fixed on the way, none rerun to pass:
  1. The writer's fuzz test crashed the test process: a header whose IFD0 offset is 0 made the writer read past the end. The writer now refuses it, with a test.
  2. The file-compatibility matrix had no previews: ImageIO reports `PreviewColorSpace` as a `{DNG}` key of the RAW, which the read-back rejects. The tag was dropped from the preview.
  3. The matrix's bit depth check: the iOS Simulator's ImageIO reports `Depth` 8 for a DNG with a preview (see "How iOS's ImageIO describes a DNG with a preview"). The check now reads IFD0's `BitsPerSample`.
  4. A test's random range could be empty after a truncation.
  5. UI: the value was written "1,024"; the design writes "1024". The spoken "pixels" text replaced the value's own label, and the accessibility audit reported that text as clipped. The number is now ungrouped, and the spoken form is the row's label.
  6. UI: `testPreviewRowForARAWPairBelongsToTheRAW` counted two elements for the one size line (the row and its text). The test now checks that every element reading it is on the same row.
  7. A stale coverage profile from the first run, on another Simulator in the same DerivedData, made `check-coverage.sh` read the wrong profile. The run script now removes old profiles first.
- UI tests, `scripts/run-ui-test-shard.sh --only`, each test once (retry off), on iPhone and iPad: the six new tests, the fourteen `PhotoDetailsUITests` tests and `testLastPhotoDetailsListWhatWasSaved`. Last full run: iPhone 19 passed, 1 skipped (`testDetailsOnIPad`), 1 failed; iPad 20 passed, 1 failed. In both, the failure was `testPreviewRowForARAWPairBelongsToTheRAW` (item 6). After the fix it passed once on iPhone 18 Pro and once on iPad Air 11-inch (M4).
- `scripts/check-architecture.sh`, `check-security.sh`, `check-manual.sh`, `check-localization.sh`: pass. `scripts/check-repo.sh`: fails only on `llms.txt` not listing the notes files (this one included). `scripts/ui-test-shards.sh check`: passes (444 tests).
- Not run: the full UI shards, the watch tests, `check-docs.sh`, and `check-file-compat.sh` with the external validators (none is installed on this Mac).
