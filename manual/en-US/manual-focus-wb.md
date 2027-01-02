---
id: manual-focus-wb
title: Manual focus and white balance
summary: Set focus on the lens's own near-to-far scale, and set white balance by temperature, tint or a preset.
kind: reference
keywords: manual focus, mf, focus distance, white balance, wb, kelvin, color temperature, tint, tungsten, daylight
index: Focus, manual; White Balance; WB (see); Kelvin (see); Tint > #wb; White balance presets > #wb
since: 1.0.0
related: manual-controls, focus-aids, focus-peaking
tests: ManualControlsUITests/testManualDialForEachControl, ManualControlsModelTests, ManualValueTests
---

These are the last two [Manual Controls](topic:manual-controls). Tap one to open its dial.

## Focus {#focus}

The **{ui:Focus}** dial moves the lens on its own scale, from its closest focus to far, in
{fact:manual.focusSteps} steps. The control shows a number from 0, the closest, to 100, far, so you
can come back to a focus. VoiceOver and the list at the largest text sizes add **{ui:Near}**,
**{ui:Middle}** or **{ui:Far}**, as in **Far 82**. These are positions, not distances: iPhone doesn't report focus as a distance.

To see what is sharp while you focus, use Magnify or Focus Peaking: see
[Close-Up, Far Focus and Magnify](topic:focus-aids) and [Focus Peaking](topic:focus-peaking).

## White balance {#wb}

The **{ui:White Balance}** dial sets the color temperature in kelvin, in steps of
{fact:manual.whiteBalanceStep}, from {fact:manual.whiteBalanceRange}. Under the slider:

- **{ui:Tint}** moves the color between green and magenta.
- **{ui:Presets}** sets a temperature and tint for a kind of light: **{ui:Tungsten}**,
  **{ui:Fluorescent}**, **{ui:Daylight}**, **{ui:Cloudy}** or **{ui:Shade}**.
- **{ui:Measure}** sets it [from a gray card](topic:gray-card-white-balance).

**ProRes RAW** needs one white balance for the whole video. On automatic, the camera measures it
once and holds it, and the control shows a lock. To measure again, choose **{ui:Auto}**.

## Good to know {#notes}

- Tap **{ui:Auto}** on a dial to give that control back to the camera.
- A lens that can't set focus or white balance shows **{ui:n/a}** for it.
