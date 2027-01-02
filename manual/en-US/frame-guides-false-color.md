---
id: frame-guides-false-color
title: Frame Guides and False Color
summary: Show the shape of another frame while you record, and read the brightness of a video as colors.
kind: reference
keywords: frame guides, aspect ratio, 2.39, 2.35, 2:1, 1.85, 16:9, 4:3, 1:1, 4:5, 9:16, letterbox, safe area, title safe, action safe, crop, cinema, vertical video, false color, false colour, log, gray card, exposure
index: Frame Guides > #guides = settings.video.frameGuides; Aspect ratio, video > #guides; Safe Area > #safe-area = settings.video.safeArea; False Color, in Video > #false-color = settings.video.falseColor; Letterbox (see)
settings: settings.video.frameGuides, settings.video.safeArea, settings.video.falseColor
needs: offersVideo
since: 1.3.0
related: zebras-and-false-color, video-histogram-readout, video-settings, manual-tools
tests: FrameGuideGeometryTests, FrameGuideTests, ExposureBandsTests, VideoReadingsTests
---

These change only what you see, also while you record, and are never recorded. You can
[keep them in clean view](topic:clean-view-tools).

## Frame Guides {#guides}

{ui:Lines on the picture that show the shape of another frame.} The picture outside them is darker.
The file keeps the whole picture.

Choose the shape in [Frame Guides](settings:settings.video.frameGuides), or in Video in
**{ui:Manual Tools}**, under **{ui:Live Aids}**: 2.39:1, 2.35:1, 2:1,
1.85:1, 16:9, 4:3, 1:1, 4:5 or 9:16. The line on the camera names it, such as Guide 2.39:1.

Turning the device while recording changes neither.

## Safe Area {#safe-area}

[Safe Area](settings:settings.video.safeArea), also in **{ui:Manual Tools}**, is off at first.
{ui:Draws a box at 90% of the picture's width and height, or of the frame guide's while one is on.}
Keep titles and faces inside it.

## False Color {#false-color}

[False Color](settings:settings.video.falseColor) shows brightness as colors, as it does
[for photos](topic:zebras-and-false-color#false-color), with the same colors and names.

For Apple Log it measures the flat picture as it is recorded, so the bands have other levels. In
percent of full brightness:

- **{ui:Shadows clipped}**: up to 16%
- **{ui:Deep shadows}**: 16% to 21%
- **{ui:Middle gray}**: 47% to 51%, where an 18% gray card falls
- **{ui:Bright}**: 63% to 68%
- **{ui:Near clipping}**: 91% to 98%, the last stop of light Apple Log can hold
- **{ui:Highlights clipped}**: 99% and more

The bands are worked out from Apple Log's curve, so the legend ends with
**{ui:Approximate · other areas in gray}**. For ProRes RAW it says so too, because the colors measure
the camera's preview, not the RAW.
