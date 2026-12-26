---
id: waveform-and-vectorscope
title: Waveform and Vectorscope
summary: Graphs of the preview's brightness from left to right, and of its colors.
kind: reference
keywords: scope, parade, colour
index: Waveform = settings.overlays.waveform; Waveform Style = settings.overlays.waveformStyle; Vectorscope = settings.overlays.vectorscope
settings: settings.overlays.waveform, settings.overlays.waveformStyle, settings.overlays.vectorscope
since: 1.3.0
related: histogram-and-readout, move-overlays
tests: WaveformTests, ColorScopesTests, ScopeMarksTests, ScopeTextTests
---

Both are in
[Viewfinder Overlays](settings:settings.overlays.waveform) and **{ui:Manual Tools}**, and can
be [moved](topic:move-overlays). Neither is ever in a photo or a video.

## Waveform {#waveform}

{ui:Shows the brightness of the processed live preview across the picture, from left to right, not of the RAW. For Apple Log video, it shows the Log signal as recorded.}

Trace on the top or bottom line is clipped.

**{ui:Waveform Style}**: **{ui:Brightness}** is one graph. **{ui:RGB}** is three, for red,
green and blue.

## Vectorscope {#vectorscope}

{ui:Shows which colors the processed live preview holds and how strong they are, not those of the RAW. For Apple Log video, it shows the Log signal's colors, which are weak by design.}

Gray is in the middle; stronger colors are farther out.

RGB and the vectorscope need a live picture whose color the app can read.
