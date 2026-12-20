---
id: look
title: Choose the look of copies
summary: Standard or Flat: how the app develops HEIF and JPEG copies from the RAW, and what neither look does.
kind: reference
keywords: look, tone curve, contrast, flat, log, picture style, profile, developed, copies
index: Look, of HEIF and JPEG copies = settings.copies.look; Standard look > #choices; Flat look > #choices; Tone curve (see); Picture style (see)
settings: settings.copies.look
screens: settings.copies.look
since: 1.0.0
claims: C3
related: viewfinder-preview, unprocessed, save-copies
tests: NeutralDevelopmentTests, CaptureSettingsTests, SettingsUITests
---

The look decides how the app develops the HEIF and JPEG copies from the RAW. It matters
only while a copy is saved.

## Where it is {#where}

- In [Settings](settings:settings.copies.look), under **{ui:Look}**.
- On the camera: tap the format at the top, then **{ui:Look}**, which opens it in Settings.
  The row is there on a lens that saves RAW, while a HEIF or JPEG copy is saved.

## Choices {#choices}

- **{ui:Standard}**. {ui:One overall tone curve, so the photo looks normal.}
- **{ui:Flat}**. {ui:No contrast curve: closest to the sensor, so it looks flat and low in contrast.}

The default is {fact:look.default}.

## What neither look does {#neither}

- The app develops each copy from the same single frame, with no frames merged, and with
  noise reduction, sharpening and local tone mapping turned off. Neither look adds them.
- {ui:This changes only the HEIF and JPEG copies. The RAW is never changed.}
- The viewfinder doesn't show the look: it is a preview that iOS processes. See
  [The viewfinder is a preview](topic:viewfinder-preview).
- The size and color space of the copies are set apart from the look, and the copies are always
  saved at maximum quality. See [File options for HEIF and JPEG copies](topic:copy-file-options).
