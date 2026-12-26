---
id: picture-style-copies
title: What a picture style changes
summary: Which files get the style, sRGB clipping, Tone Curve with Styles, Also Save Unmodified and the style's name.
kind: reference
keywords: LUT, style, sRGB, clipping, tone curve, contrast, unmodified, original, content credentials
index: Presets, picture styles > #presets; Tone Curve with Styles > #tone-curve = settings.pictureStyles.toneCurve; Also Save Unmodified > #unmodified = settings.pictureStyles.alsoSaveUnmodified; Picture Style Name > #name = settings.details.pictureStyleName; sRGB, picture styles > #changes
settings: settings.pictureStyles.toneCurve, settings.pictureStyles.alsoSaveUnmodified, settings.details.pictureStyleName
since: 1.2.0
related: picture-styles, picture-style-in-raw, copy-file-options, details-in-each-photo, presets
tests: PhotoSaverStyleTests, PictureStyleStoreTests, CopyLookFilterTests, AppConfigurationTests
---

## Which files {#changes}

- The HEIF and JPEG copies get the style's colors. The RAW data is never changed; see
  [A picture style in the RAW file](topic:picture-style-in-raw).
- In Photos, the copies show the style and a RAW doesn't; see
  [Paired with RAW](topic:paired-with-raw#styles).
- The style's table is applied in sRGB, the color space most .cube files are made for. Colors
  outside sRGB are clipped in the styled copy.
- The Lock Screen camera can't read your styles, so it applies none and shows no style name.

## Tone Curve with Styles {#tone-curve}

{ui:Develops a styled copy with Apple's standard tone curve before the style, as most styles expect. Off, the style goes on the neutral development.}
It is off by default. If a style looks flat or dull, turn it on.

## Also Save Unmodified {#unmodified}

{ui:With a style in use, also saves the copy without the style, as a separate photo.}
It is off by default.

## The style's name {#name}

**{ui:Picture Style Name}** is in [Details in Each Photo](settings:settings.details).
{ui:Names the style in use in the Content Credentials when Sign Each Photo is on, and in the RAW file when Picture Style in RAW Files is on. Off, they say only that a style was applied. A unique name can link your photos to each other and to your device.}

## Presets {#presets}

[Presets](topic:presets) save the style in use, which styles are turned on, and these options,
never the styles themselves. If a preset's style was deleted, applying it leaves no style in use,
and Presets says so.
