---
id: zebras-and-false-color
title: Zebras and False Color
summary: Zebras stripe the bright parts of the preview; False Color shows its brightness as colors, with a legend.
kind: reference
keywords: zebras, zebra stripes, stripes, false color, false colour, clipping, blown highlights, highlights, shadows, overexposed, brightness, middle gray, gray card, legend, exposure
index: Zebras = settings.overlays.zebras; Zebra Level = settings.overlays.zebraLevel; False Color = settings.overlays.falseColor; Zebra stripes (see); Middle gray > #false-color; Near clipping > #false-color
settings: settings.overlays.zebras, settings.overlays.zebraLevel, settings.overlays.falseColor
since: 1.1.0
gate: exposure-aids
related: histogram-and-readout, viewfinder-overlays, manual-tools, move-overlays, frame-guides-false-color
tests: ExposureAidsUITests, ExposureBandsTests, ManualFactsTests
---

Zebras and False Color show how bright the parts of the preview are. Both
measure the preview the Histogram uses, are {fact:overlays.default} until you turn them on, and
don't need Manual Controls. Both are in [Viewfinder Overlays](settings:settings.overlays.zebras)
and **{ui:Manual Tools}**, under **{ui:Live Aids}**.

## Zebras {#zebras}

{ui:Stripes over the parts of the preview at or above the Zebra Level.}

While **{ui:Zebras}** is on, [Zebra Level](settings:settings.overlays.zebraLevel) shows below
it: {fact:zebraLevel.choices}, **{fact:zebraLevel.default}** at first. The camera
shows it, such as **{ui:Zebras: Clipping}**.

## False Color {#false-color}

The [False Color](settings:settings.overlays.falseColor) legend lists the bands, brightest
first: **{ui:Highlights clipped}**, **{ui:Near clipping}**, **{ui:Bright}**,
**{ui:Middle gray}**, **{ui:Deep shadows}** and **{ui:Shadows clipped}**. It ends with
**{ui:Preview · other areas in gray}**: brightness outside the bands is gray.

The legend is opposite the histogram, and steps aside while an open dial or card needs the room.

While False Color is on, zebras aren't drawn. In Night Mode every band is red, so each band
has its own pattern, and the legend ends with **{ui:Preview · other areas plain}**. Differentiate
Without Color, in iOS Settings, also shows the patterns.

## Good to know {#notes}

- {ui:Live aids measure the preview on the screen, not the RAW file. They change nothing in a saved photo or video. While Apple Log is the video format, the histogram shows the Log signal.}
- {ui:Live aids are measured on the preview, a few times a second, only while they show. Nothing is saved.}
- Both hide with the controls unless you [keep them](topic:clean-view-tools).
