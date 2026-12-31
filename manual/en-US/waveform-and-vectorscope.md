---
id: waveform-and-vectorscope
title: Waveform and Vectorscope
summary: Graphs of the preview's brightness from left to right, and of its colors.
kind: reference
keywords: scope, video scope, RGB, parade, luma, levels, exposure, clipping, colour, color, hue, saturation, cast, gray card, Log
index: Waveform = settings.overlays.waveform; Waveform Style = settings.overlays.waveformStyle; Vectorscope = settings.overlays.vectorscope
settings: settings.overlays.waveform, settings.overlays.waveformStyle, settings.overlays.vectorscope
since: 1.3.0
related: histogram-and-readout, move-overlays
tests: WaveformTests, ColorScopesTests, ScopeMarksTests, ScopeTextTests
---

Both are in [Viewfinder Overlays](settings:settings.overlays.waveform) and in
**{ui:Manual Tools}**, under **{ui:Live Aids}**. They work in Photo and Video, hide with the
other controls unless you [keep them](topic:clean-view-tools), and can be [moved](topic:move-overlays). Neither is ever in a photo or a video.

## Waveform {#waveform}

{ui:Shows the brightness of the processed live preview across the picture, from left to right, not of the RAW. For Apple Log video, it shows the Log signal as recorded.}

The graph's left edge is the picture's left edge, and its right edge the picture's right.
Dark is at the bottom and bright at the top, from 0 to 100, and the trace is brighter where more of the picture is at that level. Trace on the top
or bottom line is clipped, and drawn thicker. In Apple Log, a gray card at the usual exposure
is near 49.

**{ui:Waveform Style}**: **{ui:Brightness}** is one graph. **{ui:RGB}** is three, for red,
green and blue, level on a neutral gray.

## Vectorscope {#vectorscope}

{ui:Shows which colors the processed live preview holds and how strong they are, not those of the RAW. For Apple Log video, it shows the Log signal's colors, which are weak by design.}

Gray is in the middle. Stronger colors are farther out, toward the box of their color: R,
Mg, B, Cy, G or Yl.

RGB and the vectorscope need a live picture whose color the app can read. The Lock Screen
camera shows both graphs in their usual places, not where you moved them.
