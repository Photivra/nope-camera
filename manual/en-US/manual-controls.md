---
id: manual-controls
title: Turn on Manual Controls
summary: Set ISO, shutter, focus and white balance yourself, one control at a time, and hand any of them back to the camera.
kind: task
keywords: manual, manual mode, pro mode, m mode, readouts, dial, auto, all auto, exposure, iso, shutter
index: Manual Controls = camera.manualControls; Manual mode (see); Pro mode (see); All Auto; Readouts, Manual Controls > #readouts; Dial, of a manual control > #dial; More Manual Controls > #readouts
controls: camera.manualControls
since: 1.0.0
related: manual-exposure, manual-focus-wb, pro-tools
tests: ManualControlsUITests, ManualControlsModelTests, ManualControlsTests
---

Manual Controls are {fact:manualControls.default} until you turn them on.

## Turn them on {#on}

1. Tap **{ui:Manual Controls}** at the start of the lens row. It reads
   **{ui:Manual Controls button: Auto}** while they are off, and
   **{ui:Manual Controls button: Manual}** while they are on. Where the row is tight, it
   shows **A** or **M**.
2. A row of readouts shows at the bottom of the picture.

## The readouts {#readouts}

The readouts are, in order, exposure compensation, ISO, shutter, aperture, focus and white
balance. Each shows **A** while the camera sets it, and **M** once you set it. A readout that
this lens can't set shows **{ui:n/a}**. The last button, **{ui:More Manual Controls}**, holds
**{ui:All Auto}** and **{ui:Pro Tools}**.

## Set a value {#dial}

1. Tap a readout. Its dial opens above the readouts.
2. Move the slider, or tap **{ui:Decrease}** or **{ui:Increase}** for one step.
3. To give that one control back to the camera, tap **{ui:Auto}** on its dial.
4. Tap the readout again to close the dial.

## Go back to auto {#auto}

- To put every control on Auto and keep Manual Controls on, tap **{ui:More Manual Controls}**,
  then **{ui:All Auto}**. This also turns off the locks and sets metering back to its default.
- To turn Manual Controls off, tap **{ui:Manual Controls}** again. Every control goes back to
  automatic.

## Good to know {#notes}

- While the self-timer counts down, or a burst, bracket or other series runs, the readouts
  and dials are hidden.
- At the largest text sizes, the controls are a list under the picture, each with a
  **{ui:Manual}** switch.
