---
id: open-raw-files
title: Open your RAW files in other apps
summary: Find the RAW file (DNG) in Photos, and why an editor can show it differently from the copy.
kind: task
keywords: dng, raw editor, lightroom, darktable, export, edit raw, color profile, lens correction, looks different, brighter, darker
index: RAW, in other apps; Editing a RAW (see); RAW editors > #editors
since: 1.0.0
related: shoot-raw, paired-with-raw, where-photos-go, raw-preview
tests: FileCompatibilityTests, PhotoKitMappingTests
---

Photivra Nope Camera saves each photo to the Photos app. Its RAW file is a DNG.

## Find the RAW in Photos {#find}

1. Tap **{ui:Open Photos}** beside the shutter, or **{ui:Open in Photos}** in the last photo's
   viewer.
2. Find the photo. The DNG and each copy are photos of their own.
3. If you chose HEIF or JPEG in [Paired with RAW](topic:paired-with-raw), one photo holds the DNG
   with that copy, and Photos shows the copy.


## Why it can look different {#different}

{ui:Photos and other apps develop a RAW their own way when they show it. The file doesn't change.}
So the same DNG can look different in each app, and from its copy.
A RAW often looks brighter than its copies: see
[Why the RAW can look brighter](topic:neutral-copies#brighter).

With [LUT in RAW Files](topic:picture-style-in-raw) on, RAW editors that read Adobe
settings open a RAW with its LUT. If not, see
[A RAW editor shows no LUT](topic:style-missing-in-editor).

## Help an editor read it {#editors}

Three switches on [Details in Each File](settings:settings.details) help RAW editors:

- [Exact Model for RAW Editors](settings:settings.details.exactCameraModel).
  {ui:Off: some RAW editors can't choose their color profile for this camera and use the file's own color data instead. The DNG standard requires this item, so Photivra Nope Camera writes a generic value instead.}
- [Lens Correction Instructions](settings:settings.details.lensCorrections), off by default.
  {ui:Hold values for this camera's lens, which might help link your RAW files. Off: editors can't use them to correct vignetting (darker corners). The RAW's pixels are never corrected either way.}
- [Noise Data](settings:settings.details.noiseData), off by default.
