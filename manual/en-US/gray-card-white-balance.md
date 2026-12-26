---
id: gray-card-white-balance
title: Measure white balance from a gray card
summary: Set the white balance from a gray card held in the middle of the picture.
kind: task
keywords: grey card, custom white balance
index: Gray card; Measure White Balance, Siri action > #notes = intent.measureWhiteBalance
controls: intent.measureWhiteBalance
since: 1.3.0
related: manual-focus-wb
tests: WhiteBalanceMeasurementTests, WhiteBalanceMeasureTests
---

A gray card, or a plain white or gray surface, shows the camera what has no color in this light.

## Measure {#measure}

1. In the **{ui:White Balance}** dial, tap **{ui:Measure}**. A box appears on the picture.
2. Fill the box with the card, in the same light as your subject.
3. Tap **{ui:Set}**.

The dial shows the measured temperature and tint, with **{ui:Measured}** under the sliders.

## Good to know {#notes}

- The app doesn't check what is in the box. A colored surface gives a wrong white balance.
- If the camera can't reach the value, it sets the closest, and the dial says so.
- **ProRes RAW** keeps one white balance while it records. Measure before you start.
- In Shortcuts, **{ui:Assistant action: Measure White Balance}** measures and sets in one step.
