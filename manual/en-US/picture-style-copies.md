---
id: picture-style-copies
title: What a LUT changes
summary: Which files get the LUT, sRGB clipping, Tone Curve with LUTs, Also Save Unmodified and the LUT's name.
kind: reference
keywords: LUT, picture style, sRGB, clipping, tone curve, contrast, unmodified, original, content credentials
index: Presets, LUTs > #presets; Tone Curve with LUTs > #tone-curve = settings.pictureStyles.toneCurve; Also Save Unmodified > #unmodified = settings.pictureStyles.alsoSaveUnmodified; LUT Name > #name = settings.details.pictureStyleName; sRGB, LUTs > #changes
settings: settings.pictureStyles.toneCurve, settings.pictureStyles.alsoSaveUnmodified, settings.details.pictureStyleName
since: 1.2.0
related: luts-photos-video, picture-styles, picture-style-in-raw, copy-file-options, details-in-each-photo, presets
tests: PhotoSaverStyleTests, PictureStyleStoreTests, CopyLookFilterTests, AppConfigurationTests
---

## Which files {#changes}

- The HEIF and JPEG copies get the LUT's colors. The RAW data is never changed; see
  [A LUT in the RAW file](topic:picture-style-in-raw).
- In Photos, the copies show the LUT and a RAW doesn't; see
  [Paired with RAW](topic:paired-with-raw#styles).
- The LUT's table is applied in sRGB, the color space most .cube files are made for. Colors
  outside sRGB are clipped in the copy or video with the LUT.
- The Lock Screen camera can't read your LUTs, so it applies none and shows no LUT name.

## Tone Curve with LUTs {#tone-curve}

{ui:Develops the copy with Apple's standard tone curve before the LUT, as most LUTs expect. Off, the LUT goes on the neutral development.}
It is off by default. If a LUT looks flat or dull, turn it on.

## Also Save Unmodified {#unmodified}

{ui:With a LUT in use, also saves the copy without the LUT, as a separate photo.}
It is off by default.

## The LUT's name {#name}

**{ui:LUT Name}** is in [Details in Each File](settings:settings.details).
{ui:Names the LUT in use in the Content Credentials when Sign Each File is on, and in the RAW file when LUT in RAW Files is on. Off, they say only that a LUT was applied. A unique name can link your photos and videos to each other and to your device.}

## Presets {#presets}

[Presets](topic:presets) save the LUT in use, which LUTs are turned on, and these options,
never the LUTs themselves. If a preset's LUT was deleted, applying it leaves no LUT in use,
and Presets says so.
