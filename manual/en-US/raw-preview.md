---
id: raw-preview
title: A preview inside RAW files
summary: Unless you turn it off, each RAW file holds a small preview picture made from its own RAW data, so file browsers can show a thumbnail.
kind: reference
keywords: thumbnail, preview, finder, files app, dng, icon, embedded preview, jpeg preview, file browser
index: Preview for file browsers; Thumbnail, of a RAW file; Embedded preview (see); Preview in RAW Files = settings.details.rawPreview
settings: settings.details.rawPreview
since: 1.1.0
related: shoot-raw, open-raw-files, whats-in-this-photo, unprocessed
tests: DNGPreviewTests, DNGPreviewWriterTests, DNGPreviewSigningTests, DNGPreviewUITests
---

{ui:The preview is a small processed picture that Photivra Nope Camera makes from the same RAW data, so Finder and Files can show a thumbnail. The RAW data is not changed by it.}

## What it is {#what}

- One small JPEG picture, made when the photo is saved, from the RAW data in the same file.
- It holds no details of its own: no date, place or camera settings.
- It isn't the photo. The RAW data next to it is the same single frame from the sensor, and
  the app checks it byte for byte before it saves the file.

## Where you see it {#where}

In [What's in This Photo](topic:whats-in-this-photo), under **{ui:Files}**, the row of a RAW
file is followed by **{ui:Preview for file browsers}**, with the preview's format and size.
The RAW file's size says how much of it the preview takes.

## Turn it off {#off}

1. Open [Details in Each File](settings:settings.details.rawPreview).
2. Turn off **{ui:Preview in RAW Files}**, below the other details.

RAW files you take from then on hold no preview. Some apps may then show no thumbnail for them.
Files already saved don't change.

## Good to know {#notes}

- HEIF and JPEG files have no preview inside: file browsers draw them from the picture itself.
- If a preview can't be made, or the file with it fails the app's check, the RAW file is saved
  without one. The photo is saved either way.
