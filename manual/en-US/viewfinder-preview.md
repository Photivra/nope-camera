---
id: viewfinder-preview
title: The viewfinder is a preview
summary: Why the photo you save can look different from the picture on the camera screen.
kind: concept
keywords: viewfinder, preview, live view, match, different, looks different, brighter, sharper, noisier
index: Viewfinder, differs from the photo; Preview, live; Live view (see)
since: 1.0.0
claims: C3, C10
related: unprocessed, look, camera-screen, histogram-and-readout, last-photo
tests: NeutralDevelopmentTests
---

The picture on the camera screen is a live preview that iOS makes and processes for the
screen, with its own contrast, color, noise reduction and sharpening. iOS doesn't give apps
a live picture that can be developed the way the RAW is, so the app can't show the photo
itself before you take it.

## What matches and what doesn't {#match}

- Framing, focus and exposure in the preview follow the photo.
- Contrast, color, noise and sharpness can differ. The RAW, and the copies the app develops
  from it, have no noise reduction or sharpening, so they can look noisier or softer than
  the preview. See [What "as little processing as the camera allows" means](topic:unprocessed).
- The look of HEIF and JPEG copies isn't shown in the preview. With **{ui:Flat}**, copies
  look flatter than the preview. See [Choose the look of copies](topic:look).
- The histogram measures the preview, not the RAW. See
  [Histogram and Live Camera Readout](topic:histogram-and-readout).

## See the photo itself {#photo}

Open the photo after you take it. See [Look at the last photo](topic:last-photo).
