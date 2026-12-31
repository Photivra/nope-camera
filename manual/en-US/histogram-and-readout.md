---
id: histogram-and-readout
title: Histogram and Live Camera Readout
summary: A brightness graph of the preview, and a list of the camera's live values over the picture.
kind: reference
keywords: histogram, clipping, blown highlights, overexposed, underexposed, stats, readout, exif, values, technical, nerd
index: Histogram = settings.overlays.histogram; Highlights clipped > #histogram; Shadows clipped > #histogram; Clipping, in the preview > #histogram; Live Camera Readout = settings.overlays.liveReadout; Readout, in Q > #readout = q.liveReadout
settings: settings.overlays.histogram, settings.overlays.liveReadout
controls: q.liveReadout
since: 1.0.0
related: viewfinder-overlays, manual-controls, manual-tools, move-overlays, video-histogram-readout
tests: OverlayUITests, OverlayTextTests, LiveViewTests
---

Both show at the top corner of the picture, under the status and any warnings, or below
the picture at the largest text sizes. Both are {fact:overlays.default} until you turn them
on.

## Histogram {#histogram}

{ui:Shows the brightness of the processed live preview, not of the RAW. For Apple Log video, it shows the Log signal as recorded.}
It reads **{ui:Preview}** under the graph, and **{ui:Highlights clipped}** or
**{ui:Shadows clipped}** when part of the preview is pure white or pure black.

- In [Viewfinder Overlays](settings:settings.overlays.histogram).
- In **{ui:Manual Tools}**, under **{ui:Live Aids}**.

The histogram shows in Auto and with [Manual Controls](topic:manual-controls), and hides with
the other controls unless you [keep it](topic:clean-view-tools).

## Live Camera Readout {#readout}

{ui:The camera's live values, such as shutter, ISO, focus and white balance.} It also
names the lens and the format of the next photo.

- In Q: tap **Q**, then **{ui:Readout}**.
- In [Viewfinder Overlays](settings:settings.overlays.liveReadout).
- In **{ui:Manual Tools}**, under **{ui:Live Aids}**.

The readout hides with the other controls too, unless you keep it.

## Good to know {#notes}

- {ui:Live aids are measured on the preview, a few times a second, only while they show. Nothing is saved.}
- Neither is ever in the photo.
- VoiceOver reads the readout as one item, every line.
- Nothing covers them, and they cover nothing. When an open dial or card needs the room, the
  readout steps aside first, then the histogram, and they come back when it closes. Their
  switches don't change.
