---
id: shoot-raw
title: Shoot RAW
summary: Save each photo as a single-frame RAW file (DNG), and see when a lens can't.
kind: task
keywords: raw, dng, digital negative, bayer, unprocessed, proraw, format, file type
index: RAW; DNG (see); Formats = settings.formats; Format, of the next photo
settings: settings.formats
screens: settings.formats, sheet.formatDetails
since: 1.0.0
claims: C1, C2
tests: CaptureSettingsTests, CaptureSettingsUITests, PhotoSaverTests
---

RAW is on from the start, with a HEIF copy. On a lens that can save it, each photo is one
RAW file (DNG) from a single exposure, plus the copy. You don't need to set anything up;
this topic shows how to check.

## Check the format of the next photo {#check}

1. Look at the top of the camera. The status line names the format of the next photo,
   such as **RAW + HEIF**. If the controls are hidden (clean view), the status line is hidden too:
   tap **{ui:Controls}** first.

   ![The top of the camera. The status line reads RAW + HEIF.](shot:camera-format-status)
   The format is at the top of the camera.

2. Tap the format. **{ui:Formats}** opens.
3. Make sure **{fact:formats.rawName}** is on. Tap **{ui:Done}**.

## If a lens says Processed {#processed}

Some lenses can't save unprocessed RAW. On one of those, the camera shows
**{ui:Processed}** before you shoot, unless you turned off **{ui:Show Processed Marker}**. It
saves the photo in another format, and labels it.
To shoot RAW, switch to a lens that doesn't show it.
See [When a lens says Processed](topic:processed-marker).

## Good to know {#notes}

- A RAW file holds the sensor's data, not a finished picture. The app you open it in
  decides how it looks.
- The HEIF copy is ready to send right away. To change it, or to save RAW only,
  see [save a HEIF or JPEG copy](topic:save-copies).
- Once you have [picture styles](topic:picture-styles), **{ui:Formats}** also shows
  **{ui:Active Style}**. The RAW file holds the style as settings; its data stays the same.
- The RAW file is one frame, never several frames merged into one.
