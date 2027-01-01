---
id: manual-controls
title: Turn on Manual Controls
summary: Set ISO, shutter, focus and white balance yourself, one control at a time, and hand any of them back to the camera.
kind: task
keywords: manual, manual mode, pro mode, m mode, readouts, lock, dial, touch and hold, auto, all auto, set all controls to auto, manual tools, exposure, iso, shutter
index: Manual Controls = camera.manualControls; Manual mode (see); Pro mode (see); All Auto (see); Readouts, Manual Controls > #readouts; Lock, on a manual control > #readouts; Dial, of a manual control > #dial; Auto, every control back to > #auto
controls: camera.manualControls
since: 1.0.0
related: manual-controls-shown, manual-exposure, manual-focus-wb, manual-tools
tests: ManualControlsUITests, ReadoutWidthUITests, ManualControlsModelTests, ManualControlsTests, ReadoutWidthTests
---

Manual Controls are {fact:manualControls.default} until you turn them on.

## Turn them on {#on}

1. Tap **{ui:Manual Controls}** at the start of the lens row. It reads
   **{ui:Manual Controls button: Auto}** while they are off, and
   **{ui:Manual Controls button: Manual}** while they are on. Where there is less room,
   as beside the picture, it shows **A** or **M**.
2. A row of controls shows at the bottom of the picture.

## The row of controls {#readouts}

The order is ISO, shutter, aperture, exposure compensation, focus and white balance. Each shows its
value. Where they don't all fit, swipe the row sideways; **{ui:Manual Tools}** stays at its end and
opens [Manual Tools](topic:manual-tools).

- **Plain:** the camera sets the value.
- **Filled, in bold:** you set it.
- **A lock:** the value is held, or the lens has only one.
- **{ui:n/a}:** this lens can't set it.

## Set a value {#dial}

1. Tap a control. Its dial opens above the row.
2. Move the slider, or tap **{ui:Decrease}** or **{ui:Increase}** for one step.
3. To give the control back to the camera, tap **{ui:Auto}** on its dial, or touch and hold the
   control.
4. Tap the control again to close the dial.

## Go back to auto {#auto}

- To put every control on Auto, open
  [Manual Tools](topic:manual-tools#auto) and tap **{ui:Set All Controls to Auto}**.
- To turn Manual Controls off, tap **{ui:Manual Controls}** again.
- They always start on Auto. An Exposure value set in full auto goes back to 0.

## Good to know {#notes}

- During the self-timer and any series, they are hidden.
- At the largest text sizes, the controls are a list under the picture, each with a
  **{ui:Manual}** switch.
