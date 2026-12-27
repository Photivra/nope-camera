---
id: style-missing-in-editor
title: A RAW editor shows no picture style
summary: An .xmp file beside the DNG can hide the picture style that the DNG holds.
kind: problem
keywords: xmp, sidecar, Lightroom, LUT, style missing, no style, export, IPTC, profile
index: XMP file, beside a DNG; Export IPTC as XMP; Picture style, missing in a RAW editor
since: 1.2.0
related: picture-style-in-raw, open-raw-files
tests: DNGLookSettingsTests, DNGLookSaveTests
---

## Look for an .xmp file {#xmp}

Photos on a Mac can export a second file beside the DNG, with the same name and ending in .xmp.
With that file there, Lightroom left out the style that the DNG holds.

- Delete the .xmp file, or move it to another folder, and open the DNG again.
- Next time, in Photos, choose File > Export > Export Unmodified Original, and turn off
  **Export IPTC as XMP**.

## Check the switch {#switch}

[Picture Style in RAW Files](settings:settings.pictureStyles.storeInRAW) must be on, with a style in
use, when you take the photo. RAW files you already took don't change.

## If the name is wrong {#name}

RAW editors list the style as "Picture Style" unless
[Picture Style Name](settings:settings.details.pictureStyleName) was on when you took the photo.
