---
id: copies-lens-correction
title: Lens Correction for HEIF and JPEG copies
summary: A switch that develops the HEIF and JPEG copies with the camera's lens correction data, off by default.
kind: reference
keywords: lens correction, vignetting, vignette, dark corners, corner shading, lens profile, copies
index: Lens Correction, of HEIF and JPEG copies = settings.copies.lensCorrection; Vignetting (see); Darker corners (see)
settings: settings.copies.lensCorrection
screens: settings.copies.lensCorrection
since: 1.3.0
related: neutral-copies, copy-file-options, unprocessed
tests: CopiesLensCorrectionTests, CopyLensCorrectionTests, DNGLensCorrectionsTests
---

**{ui:Lens Correction}** is a switch in
[HEIF and JPEG Copies](settings:settings.copies.lensCorrection). It is off by default.

{ui:Develops the copies with the camera's lens correction data, where the camera gives any. This is processing. Off, the copies are developed without it.}

## What it changes {#what}

- Only the HEIF and JPEG copies developed from a RAW. The RAW is never changed.
- The data comes from the camera with each RAW. In the files checked so far, it describes
  the darker corners of the picture, not the bending of straight lines.
- How much a copy changes depends on the camera and the lens. A copy may not change at all.

## Good to know {#notes}

- [Lens Correction Instructions](settings:settings.details.lensCorrections) is a different
  switch: it keeps the same data in the RAW file, for other apps to use.
- **{ui:Restore Defaults}** turns Lens Correction off.
- With it off, copies are developed as
  [How HEIF and JPEG copies are developed](topic:neutral-copies) describes.
