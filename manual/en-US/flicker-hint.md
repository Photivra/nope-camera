---
id: flicker-hint
title: Lights That Flicker
summary: What the hint about flickering lights means, which shutter speeds to try, and how to turn it off.
kind: reference
keywords: flicker, banding, bands, stripes, pulsing, LED, fluorescent, lights, shutter speed, 50 Hz, 60 Hz, anti-flicker
index: Flicker; Flicker Hint > #hint = settings.video.flickerHint; Banding (see)
settings: settings.video.flickerHint
screens: settings.video.flickerHint
needs: offersFlickerHint
since: 1.3.0
related: video-settings, manual-controls, manual-exposure
tests: LightFlickerTests, FlickerHintTests, FlickerHintUITests
---

Many lights pulse with the electric power. At some shutter speeds that shows in a video as bands or
pulsing.

## The hint {#hint}

When the camera reports flickering light and your shutter speed may show it, the camera says that lights
may flicker in the video, and names shutter speeds to try that fit your frame rate. Set one in [Manual Controls](topic:manual-controls). The app changes nothing by itself.

- Tap × to close the hint for {fact:flickerHint.quietTime}, or until the app is restarted.
- To hide it always, turn off [Flicker Hint](settings:settings.video.flickerHint).

## Good to know {#notes}

- The camera reports the flicker; the app doesn't measure it. It needs iOS 27 or later and a camera
  that reports it.
- The app can't tell 50 Hz from 60 Hz power, so there is no hint at 1/50 s or 1/60 s. If you see bands at
  1/60 s, try 1/50 s, and the other way around.
- Some LED lights flicker at any shutter speed.
- Nothing about it is saved in the video.
