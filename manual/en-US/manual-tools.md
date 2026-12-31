---
id: manual-tools
title: Manual Tools
summary: Set All Controls to Auto, Exposure Mode, Metering, the Light Meter, Exposure Lock and Focus Lock, with switches for the live aids.
kind: reference
keywords: pro tools, set all controls to auto, all auto, reset, exposure mode, program, aperture priority, shutter priority, iso priority, metering, spot, ae lock, af lock, ae-l, af-l
index: Manual Tools = sheet.manualTools; Pro Tools (see); Set All Controls to Auto > #auto = manualTools.setAllAuto; Exposure Mode = manualTools.exposureMode; Program; Aperture Priority; Shutter Priority; ISO Priority; Metering = manualTools.metering; Spot metering (see); Light Meter, in Manual Tools > #modes = manualTools.lightMeter; Exposure Lock (AE-L) > #locks = manualTools.exposureLock; AE-L (see); Focus Lock (AF-L) > #locks = manualTools.focusLock; AF-L (see); Live Aids > #aids
controls: manualTools.setAllAuto, manualTools.exposureMode, manualTools.metering, manualTools.lightMeter, manualTools.controlsShown, manualTools.exposureLock, manualTools.focusLock
screens: sheet.manualTools
since: 1.0.0
related: manual-controls, manual-exposure
tests: ManualControlsUITests/testManualToolsOpensInOneTap, ManualControlsUITests/testSetAllControlsToAuto, ManualControlsUITests/testManualToolsHasNoIntervalSection, ReadoutWidthTests, ManualControlsModelTests
---

Manual Tools holds the settings that go with [Manual Controls](topic:manual-controls). It shows
only what this lens supports.

## Where it is {#where}

With Manual Controls on, tap **{ui:Manual Tools}**, at the end of the controls.

## Set All Controls to Auto {#auto}

**{ui:Set All Controls to Auto}** puts every manual control back on Auto, turns both locks off
and sets Metering back to its default. Manual Controls stay on, and Manual Tools closes. It is
dimmed while every control is on Auto.

## Exposure Mode and Metering {#modes}

- **{ui:Exposure Mode}**: **{ui:Program}** (the camera sets ISO and the shutter),
  **{ui:Aperture Priority}** (you set the aperture, where the lens can change it),
  **{ui:Shutter Priority}** (you set the shutter), **{ui:ISO Priority}** (you set ISO) or
  **{ui:Manual}** (ISO and the shutter).
- **{ui:Metering}**: how auto exposure measures the scene: **{ui:Center}**, **{ui:Spot}** or
  **{ui:Whole Frame}**. The default is {fact:manualTools.meteringDefault}.
- **{ui:Light Meter}**, below Metering: opens the [Light Meter](topic:light-meter).
- **{ui:Controls Shown}**: [choose which controls show](topic:manual-controls-shown).

## Locks {#locks}

- **{ui:Exposure Lock (AE-L)}** holds the camera's exposure. It can be turned on only while
  ISO, the shutter and the aperture are on Auto.
- **{ui:Focus Lock (AF-L)}** holds autofocus where it is. It can be turned on only while focus
  is on Auto.

Setting a locked control by hand turns its lock off.

## Live Aids {#aids}

Switches for [Focus Peaking](topic:focus-peaking), the
[histogram and the Live Camera Readout](topic:histogram-and-readout), and the
[waveform and vectorscope](topic:waveform-and-vectorscope). Video adds
[Frame Guides](topic:frame-guides-false-color), and Log
[Normal Contrast LUT](topic:normal-contrast-lut). They are the same as in Settings.

::: gate exposure-aids
Also the switches for [Zebras and False Color](topic:zebras-and-false-color).
:::
