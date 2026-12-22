---
id: histogram-and-readout
title: Histogram and Live Camera Readout
summary: A brightness graph of the preview, and a list of the camera's live values over the picture.
kind: reference
keywords: histogram, clipping, blown highlights, overexposed, underexposed, stats, readout, exif, values, technical, nerd
index: Histogram = settings.overlays.histogram; Highlights clipped > #histogram; Shadows clipped > #histogram; Clipping, in the preview > #histogram; Live Camera Readout = settings.overlays.liveReadout; Readout, in Q > #readout = q.liveReadout; Keep Readout in Clean View = settings.overlays.keepReadout
settings: settings.overlays.histogram, settings.overlays.liveReadout, settings.overlays.keepReadout
controls: q.liveReadout
since: 1.0.0
related: viewfinder-overlays, manual-controls, manual-tools, move-overlays
tests: OverlayUITests, OverlayTextTests, LiveViewTests
---

Both show at the top corner of the picture, under the status and any warnings, or below
the picture at the largest text sizes. Both are {fact:overlays.default} until you turn them
on.

## Histogram {#histogram}

{ui:Shown with the manual controls. It measures the processed live preview, not the RAW.}
It reads **{ui:Preview}** under the graph, and **{ui:Highlights clipped}** or
**{ui:Shadows clipped}** when part of the preview is pure white or pure black.

- In [Viewfinder Overlays](settings:settings.overlays.histogram).
- In **{ui:Manual Tools}**, under **{ui:Live Aids}**.

The histogram shows only while [Manual Controls](topic:manual-controls) are on and the
controls aren't hidden.

## Live Camera Readout {#readout}

{ui:The camera's live values, such as shutter, ISO, focus and white balance.} It also
names the lens and the format of the next photo.

- In Q: tap **Q**, then **{ui:Readout}**, and choose **{ui:Off}**, **{ui:On}** or
  **{ui:Keep Readout in Clean View}**.
- In [Viewfinder Overlays](settings:settings.overlays.liveReadout). While it is on,
  [Keep Readout in Clean View](settings:settings.overlays.keepReadout) shows below it.
- In **{ui:Manual Tools}**, under **{ui:Live Aids}**.

{ui:Keeps the readout on screen when the other controls are hidden.} Without it, the
readout hides with the controls.

## Good to know {#notes}

- {ui:Live aids are measured on the preview, a few times a second, only while they show. Nothing is saved.}
- Neither is ever in the photo.
- VoiceOver reads the readout as one item, every line.
- Nothing covers them, and they cover nothing. When an open dial or card needs the room, the
  readout steps aside first, then the histogram, and they come back when it closes. Their
  switches don't change.
