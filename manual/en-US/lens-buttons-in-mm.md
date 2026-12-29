---
id: lens-buttons-in-mm
title: Lens Buttons in mm
summary: Show each lens button as a focal length in millimeters, such as 24, in place of 1×.
kind: reference
keywords: focal length, millimeters, mm, 35 mm equivalent, 24 mm, lens labels, lens names, zoom
index: Lens Buttons in mm > #where = settings.lensButtonsInMillimeters; Focal length, on lens buttons (see); Millimeters (see)
settings: settings.lensButtonsInMillimeters
screens: settings.lensButtonsInMillimeters
needs: offersLensFocalLengths
since: 1.3.0
related: lenses, no-raw-on-lens-buttons
tests: LensFocalLengthTests, NopeSettingsTests/theFocalLengthsSwitchIsOffByDefaultAndStored
---

The lens buttons can name each lens by its focal length in millimeters, as lenses for
cameras are named, in place of **0.5×**, **1×** and **5×**.

## Where it is {#where}

[Lens Buttons in mm](settings:settings.lensButtonsInMillimeters) is under Screen in Settings. The
switch is there only on a device that shows lens buttons.

## Choices {#choices}

- **Off**: a lens button shows the lens's name in the iPhone Camera app, such as **1×**.
- **On**: it shows the lens's 35 mm equivalent focal length, such as **24**.

It is {fact:lensButtonsInMillimeters.default} until you turn it on.

## Good to know {#notes}

- The number is the focal length that gives the same angle of view on a 35 mm film camera.
  The app works it out from the angle of view the camera reports, so it is approximate and
  can differ a little from the number the device's maker gives.
- It names the lens. A video's picture can be narrower than the lens's photo.
- It applies in Photo and in Video, to the pinch label and to the lens rows at the largest
  text sizes, which add **mm**. VoiceOver reads the millimeters.
- Nothing about a photo or a video changes. Presets hold this switch.
