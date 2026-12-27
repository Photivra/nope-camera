---
id: viewfinder-overlays
title: Viewfinder Overlays
summary: The Settings page that holds every switch for what is drawn over the picture, and where else each one is.
kind: reference
keywords: overlays, guides, live aids, grid, level, peaking, histogram, readout
index: Viewfinder Overlays = settings.overlays; Guides, overlays > #page; Overlays (see)
settings: settings.overlays
screens: settings.overlays
since: 1.0.0
related: grid-and-level, focus-peaking, histogram-and-readout, quick-menu, move-overlays
tests: OverlayUITests, SettingsUITests, ViewfinderOverlayTests
---

Overlays are drawn over the picture on the screen. None of them is saved in the photo.
Each is {fact:overlays.default} until you turn it on.

## The page {#page}

Open [Viewfinder Overlays](settings:settings.overlays). Its row in Settings shows which
overlays are on, or how many when three or more are on.

- **{ui:Guides}**: **{ui:Grid}** and **{ui:Level}**. See
  [Grid and Level](topic:grid-and-level).
- **{ui:Live Aids}**: **{ui:Focus Peaking}**, **{ui:Histogram}**, **{ui:Waveform}**,
  **{ui:Vectorscope}** and **{ui:Live Camera Readout}**. See [Focus Peaking](topic:focus-peaking),
  [Histogram and Live Camera Readout](topic:histogram-and-readout) and
  [Waveform and Vectorscope](topic:waveform-and-vectorscope).

::: gate exposure-aids
**{ui:Live Aids}** also has **{ui:Zebras}** and **{ui:False Color}**. See
[Zebras and False Color](topic:zebras-and-false-color).
:::

{ui:Live aids are measured on the preview, a few times a second, only while they show. Nothing is saved.}

## Where else they are {#elsewhere}

- In Q: **{ui:Grid}**, **{ui:Level}**, **{ui:Focus Peaking}** and **{ui:Readout}**.
- In **{ui:Manual Tools}**: the three live aids, under **{ui:Live Aids}**. See
  [Manual Tools](topic:manual-tools).

A change in one place shows in the others.
