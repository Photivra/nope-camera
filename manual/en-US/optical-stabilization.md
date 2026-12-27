---
id: optical-stabilization
title: Optical Stabilization
summary: Asks the camera to steady a photo by moving its lens; off until you turn it on.
kind: reference
keywords: OIS, optical image stabilization, lens stabilization, sensor shift, steady, shake, blur, handheld, slow shutter
index: Optical Stabilization = settings.opticalStabilization; Lens stabilization (see); Shake, steadying a photo (see)
settings: settings.opticalStabilization
since: 1.3.0
related: fast-shutter, bracketing, flash-and-light, video-settings
tests: LensStabilizationTests, LensStabilizationCaptureTests, SettingsRootRowsTests
---

[Optical Stabilization](settings:settings.opticalStabilization) is {fact:opticalStabilization.default}
until you change it. {ui:The lens moves to counter hand shake while a photo is taken. The picture isn't processed.}
The switch is shown where a lens of your device can do it.

## What changes {#what-changes}

- A photo is still one frame, and a RAW photo is still single-frame Bayer RAW.
- Brackets are steadied too.
- **{ui:Hold it steady or use a tripod.}** allows a slower shutter on a lens that is steadied.
- Nothing is added to the file.

## When it isn't used {#not-used}

- With the flash. The camera steadies a photo only without it.
- On a lens that can't be steadied.
- For photos taken in Video.

## Good to know {#notes}

- It helps with the shake of your hands, not with a subject that moves. For that, see
  [Fast Shutter](topic:fast-shutter).
- On a tripod, you can leave it off.
- Videos have their own switch, Stabilization, in [Video](topic:video-settings).
