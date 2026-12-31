---
id: clean-view-tools
title: Keep tools when controls are hidden
summary: Choose which viewfinder tools stay on the camera in clean view, in Photo and in Video.
kind: task
keywords: clean view, hide controls, keep histogram, keep grid, keep level, scopes, guides, overlays, sound meter, time left
index: Keep Scopes and Readout = settings.cleanViewScopes; Keep Guides and Exposure Aids = settings.cleanViewGuides; Keep Scopes and Readout, in Video = settings.video.cleanViewScopes; Keep Guides and Exposure Aids, in Video = settings.video.cleanViewGuides; Tools in clean view; Grid, in clean view > #what; Histogram, in clean view > #what
settings: settings.cleanViewScopes, settings.cleanViewGuides, settings.video.cleanViewScopes, settings.video.cleanViewGuides
since: 1.3.0
related: clean-view, viewfinder-overlays, histogram-and-readout, grid-and-level, zebras-and-false-color, focus-peaking
tests: CleanViewToolsTests, CleanViewToolRowTests, CleanViewToolsUITests
---

[Hiding the controls](topic:clean-view) hides the viewfinder tools too. You can keep the ones you
work with.

## Choose what stays {#choose}

1. For photos, open [All Photo Settings](settings:settings.cleanViewScopes). For videos, open
   [All Video Settings](settings:settings.video.cleanViewScopes).
2. Under **{ui:When controls are hidden}**, turn on what to keep.

All four switches are off until you turn them on. Photo and Video each keep their own.

## What each switch keeps {#what}

- **{ui:Keep Scopes and Readout}**: the histogram, waveform, vectorscope and Live Camera Readout, with
  the zebra line and the false color legend. In Video also the sound meter, and the line with the
  format and the time left.
- **{ui:Keep Guides and Exposure Aids}**: the grid, level, frame guides and safe area, focus peaking,
  zebras and false color.

A tool stays only while it is turned on itself, in
[Viewfinder Overlays](topic:viewfinder-overlays) or elsewhere.

## Good to know {#notes}

- Before 1.3.0 the grid, level, focus peaking, zebras and false color always stayed. Turn on
  **{ui:Keep Guides and Exposure Aids}** to have that back.
- Controls never stay. The line with the format is only text then.
- A tool that is hidden isn't measured, which saves battery.
- Presets don't hold these switches. **{ui:Factory Defaults}** turns them off.
