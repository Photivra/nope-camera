---
id: zebras-and-false-color
title: Zebras and False Color
summary: Zebras stripe the bright parts of the preview; False Color shows its brightness as colors, with a legend.
kind: reference
keywords: zebras, zebra stripes, false color, clipping, blown highlights, overexposed, brightness, middle gray, gray card, exposure
index: Zebras = settings.overlays.zebras; Zebra Level = settings.overlays.zebraLevel; False Color = settings.overlays.falseColor; Zebra stripes (see); Middle gray > #false-color; Near clipping > #false-color
settings: settings.overlays.zebras, settings.overlays.zebraLevel, settings.overlays.falseColor
since: 1.1.0
gate: exposure-aids
related: histogram-and-readout, viewfinder-overlays, manual-tools
tests: ExposureAidsUITests, ExposureBandsTests, ManualFactsTests
---

Both read the same preview as the histogram. Both are {fact:overlays.default} until you turn
them on.

## Zebras {#zebras}

{ui:Stripes over the parts of the preview at or above the Zebra Level.}

- In [Viewfinder Overlays](settings:settings.overlays.zebras).
- In **{ui:Manual Tools}**, under **{ui:Live Aids}**.

While **{ui:Zebras}** is on, [Zebra Level](settings:settings.overlays.zebraLevel) shows below
it. It is **{fact:zebraLevel.default}** until you change it: the stripes cover what the
histogram counts as clipped.

## False Color {#false-color}

{ui:Shows the preview's brightness as colors, with a legend.} The legend lists the bands,
brightest first: **{ui:Highlights clipped}**, **{ui:Near clipping}**, **{ui:Bright}**,
**{ui:Middle gray}**, **{ui:Deep shadows}** and **{ui:Shadows clipped}**. It ends with
**{ui:Preview · other areas in gray}**.

- In [Viewfinder Overlays](settings:settings.overlays.falseColor).
- In **{ui:Manual Tools}**, under **{ui:Live Aids}**.

The legend sits at the top of the picture, on the side opposite the histogram, under the
status and any warnings. When an open dial or card leaves no room for it, it steps aside
after the readout, the histogram and the zebra line, and comes back when there is room.

While False Color is on, zebras aren't drawn. In Night Mode each band also has its own
pattern.

## Good to know {#notes}

- {ui:Live aids measure the preview on the screen, not the RAW file. They change nothing in a saved photo.}
- In clean view the stripes and the colors stay, and the legend hides with the controls.
