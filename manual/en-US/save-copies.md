---
id: save-copies
title: Save a HEIF or JPEG copy
summary: Keep a ready-to-view HEIF or JPEG copy beside the RAW, or save a copy instead of the RAW.
kind: task
keywords: heif, heic, jpeg, jpg, copy, copies, raw plus jpeg, both formats, ready to share
index: HEIF; JPEG; HEIC (see); JPG (see); RAW plus JPEG (see); Save Each Photo As > #turn-on
since: 1.0.0
claims: C3
related: open-raw-files, save-photos-to-a-drive
tests: StatusLineTests, StatusLineTests/theViewfinderSaysTheLensAndTheFormat, CaptureSettingsTests, CaptureSettingsUITests, FileOptionsTests, EncodingSettingsTests, SettingsUITests/testCopiesPageWithRAWOnly
---

A HEIF or JPEG copy is a finished picture that you can view and send right away. On a lens
that saves RAW, the app develops each copy from the same RAW, with noise reduction,
sharpening and local tone mapping turned off.

## Turn on a copy {#turn-on}

1. Open [Formats](settings:settings.formats), or, on a lens that saves RAW, tap the format at
   the top of the camera.
2. Under **{ui:Save Each Photo As}**, tap **HEIF**, **JPEG** or both. A check mark shows
   each format that is saved.
3. To save only the copy, tap **{fact:formats.rawName}** to turn it off.

## Good to know {#notes}

- A new install saves {fact:formats.rawName} and HEIF. If you updated from an earlier version
  without choosing formats, only {fact:formats.rawName} stays on.
- {ui:At least one format is required.} The last format that is on can't be turned off.
- The copies have no tone curve, and their color space and size are set in
  [HEIF and JPEG Copies](settings:settings.copies). See
  [How HEIF and JPEG copies are developed](topic:neutral-copies) and
  [File options for HEIF and JPEG copies](topic:copy-file-options). The copies are always saved
  at maximum quality.
- Each file is its own photo in Photos, unless you
  [pair a copy with the RAW](topic:paired-with-raw).
- With VoiceOver, and in the live readout, the camera names the files of the next photo, such as
  **{ui:HEIF and JPEG from one RAW frame}**.
- On a lens that can't save RAW, the Formats sheet says:
  {ui:Photo Format sheet: choices are for the other lenses}
