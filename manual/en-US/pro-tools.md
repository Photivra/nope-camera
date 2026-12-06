---
id: pro-tools
title: Pro Tools
summary: Exposure Mode, Metering, Exposure Lock and Focus Lock for Manual Controls, with switches for the live aids.
kind: reference
keywords: exposure mode, program, shutter priority, iso priority, metering, spot, ae lock, af lock, ae-l, af-l
index: Pro Tools = sheet.proTools; Exposure Mode; Program; Shutter Priority; ISO Priority; Metering; Spot metering (see); Exposure Lock (AE-L) > #locks; AE-L (see); Focus Lock (AF-L) > #locks; AF-L (see); Live Aids > #aids
screens: sheet.proTools
since: 1.0.0
related: manual-controls, manual-exposure
tests: ManualControlsUITests/testManualMoreMenu, ManualControlsUITests/testProToolsHasNoIntervalSection, ManualControlsModelTests
---

Pro Tools holds the settings that go with [Manual Controls](topic:manual-controls). It shows
only what this lens supports.

## Where it is {#where}

With Manual Controls on, tap **{ui:More Manual Controls}** at the end of the readouts, then
**{ui:Pro Tools}**. Tap **{ui:Done}** to close it.

## Exposure Mode and Metering {#modes}

- **{ui:Exposure Mode}**: **{ui:Program}** (the camera sets ISO and the shutter),
  **{ui:Shutter Priority}** (you set the shutter), **{ui:ISO Priority}** (you set ISO) or
  **{ui:Manual}** (you set both). Shown when the lens offers more than one.
- **{ui:Metering}**: how auto exposure measures the scene: **{ui:Center}**, **{ui:Spot}** or
  **{ui:Whole Frame}**. The default is {fact:proTools.meteringDefault}.
- **{ui:Light Meter}**, below Metering: opens the [Light Meter](topic:light-meter).

## Locks {#locks}

- **{ui:Exposure Lock (AE-L)}** holds the camera's exposure. It can be turned on only while
  ISO, the shutter and the aperture are on Auto.
- **{ui:Focus Lock (AF-L)}** holds autofocus where it is. It can be turned on only while focus
  is on Auto.

Setting the value of a locked control by hand turns its lock off.

## Live Aids {#aids}

Switches for [Focus Peaking](topic:focus-peaking), the
[histogram and the Live Camera Readout](topic:histogram-and-readout). They are the same
switches as in Settings.

## Good to know {#notes}

- **{ui:All Auto}** turns both locks off and sets Metering back to its default.
