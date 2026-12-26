---
id: move-overlays
title: Move the Histogram, Legend and Readout
summary: Drag the histogram, the false-color legend or the live camera readout to another place on the picture.
kind: task
keywords: move, drag, position, place, histogram, legend, readout, overlay, rearrange, reset
index: Moving overlays > #drag; Move Up, Move Down > #voiceover; Move to Original Place > #voiceover; Overlays, moving > #drag; Drag (see)
since: 1.2.0
related: histogram-and-readout, zebras-and-false-color, presets
tests: MovableOverlayFramesTests, OverlayPlacementTests, OverlayUITests
---

The histogram, the waveform, the vectorscope, the false-color legend and the live camera
readout can each go anywhere on the picture. Each stays where you put it.

## Drag one {#drag}

1. Drag one of them. There is no need to hold it first.
2. Let go where you want it.

It stays inside the picture and never covers a control or another overlay. Let go over
a control or an overlay you moved, and it goes to the nearest free place. An overlay you
haven't moved makes way when there is room. A tap on one does nothing; a tap on
the picture still focuses.

## With VoiceOver, Voice Control or Switch Control {#voiceover}

Each has the actions **{ui:Move Up}**, **{ui:Move Down}**, **{ui:Move Leading}** and
**{ui:Move Trailing}**, a tenth of the picture at a time. VoiceOver then says where it is,
such as "top leading". Once moved, **{ui:Move to Original Place}** puts it back.

## Good to know {#notes}

- Each layout keeps its own places: the iPhone upright, the iPhone on its side, and iPad.
- A new window size keeps the same place on the picture.
- [Presets](topic:presets) save the places. A preset saved before version 1.2.0 leaves them
  as they are.
- **{ui:Factory Defaults}**, in [Presets](topic:presets), puts every overlay back.
