---
id: too-bright-hint
title: Too Bright for the Shutter
summary: What the hint about a too bright video means, what helps, and how to turn it off.
kind: reference
keywords: too bright, overexposed, blown highlights, ND filter, neutral density, 180 degree shutter, sun, daylight, lowest ISO
index: Too Bright Hint > #hint = settings.video.tooBrightHint; ND filter > #hint; Overexposed video (see)
settings: settings.video.tooBrightHint
screens: settings.video.tooBrightHint
needs: offersVideo
since: 1.3.0
related: keep-shutter-angle, manual-exposure, manual-controls, flicker-hint
tests: TooBrightTests, TooBrightHintTests, TooBrightHintUITests
---

In daylight, a shutter chosen for motion, such as 1/60 s, can let in more light than the camera can
make up for.

## The hint {#hint}

In Video, the camera says that it is too bright when you set the shutter by hand, ISO is at its
lowest, the aperture can't close further and the meter still reads 1 EV or more over. Two things help:

- **An ND filter**, a gray filter in front of the lens. It takes light away, and the shutter stays.
- **A faster shutter**, which makes motion look sharper and less smooth. Set it in
  [Manual Controls](topic:manual-controls).

The app changes nothing by itself.

- Tap × to close the hint for {fact:tooBrightHint.quietTime}, or until the app is restarted.
- To hide it always, turn off [Too Bright Hint](settings:settings.video.tooBrightHint).

## Good to know {#notes}

- With the shutter on Auto there is no hint: the camera chooses a faster one.
- Exposure you raise on purpose with Exposure Compensation doesn't count as too bright.
- Nothing about it is saved in the video.
