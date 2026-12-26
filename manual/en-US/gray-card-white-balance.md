---
id: gray-card-white-balance
title: Measure white balance from a gray card
summary: Set the white balance from a gray card or a plain white or gray surface held in the middle of the picture.
kind: task
keywords: gray card, grey card, white card, custom white balance, measure, neutral, wb, kelvin, tint, color cast
index: Gray card; Measure, white balance; White balance, measured; Custom white balance (see); Measure White Balance, Siri action > #notes = intent.measureWhiteBalance
controls: intent.measureWhiteBalance
since: 1.3.0
related: manual-focus-wb, manual-controls, siri-and-shortcuts
tests: WhiteBalanceMeasurementTests, WhiteBalanceMeasureTests, ManualControlSupportTests
---

A gray card, or a plain white or gray surface, shows the camera what has no color in this light.
It works in Photo and in Video, with [Manual Controls](topic:manual-controls) on.

## Measure {#measure}

1. Open the **{ui:White Balance}** dial and tap **{ui:Measure}**. A box appears in the middle of
   the picture.
2. Hold the card in the same light as your subject, so that it fills the box.
3. Tap **{ui:Set}**. The picture changes only now. **{ui:Cancel}** leaves the white balance as
   it was.

The dial then shows the temperature and tint the camera measured, with **{ui:Measured}** under
the sliders. Moving a slider adjusts the value from there, and **{ui:Auto}** gives the white
balance back to the camera.

## Good to know {#notes}

- The app doesn't check what is in the box. A colored surface gives a wrong white balance.
- The measured value can lie outside the dial's range. If the camera can't reach it, the closest
  white balance is set, and the dial says so.
- While **ProRes RAW** is recording, **{ui:Measure}** isn't offered: the recording keeps the
  white balance it started with. Measure before you start.
- In the Shortcuts app, **{ui:Assistant action: Measure White Balance}** measures and sets in
  one step, without the box. Hold the card first.
