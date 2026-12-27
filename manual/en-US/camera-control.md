---
id: camera-control
title: Camera Control settings
summary: Choose what a light press on the iPhone's Camera Control changes; a full press stays the shutter.
kind: task
keywords: camera control, camera button, light press, half press, slide, swipe, overlay, exposure compensation, ISO, shutter, aperture, lens, hardware button
index: Camera Control, what a light press changes = settings.cameraControl; Light press, on the Camera Control (see); Slide, on the Camera Control (see)
settings: settings.cameraControl
screens: settings.cameraControl
needs: offersCameraControl
since: 1.3.0
related: buttons, manual-controls, manual-exposure, lenses, presets
tests: CaptureControlsTests, CaptureControlsBackendTests, CameraControlSettingsTests, CameraControlUITests
---

On an iPhone with a Camera Control, a light press on the button can show a setting, and a slide
along the button changes it. A light press changes nothing until you choose what.
[Camera Control](settings:settings.cameraControl) is {fact:cameraControl.default} until you change it.

## Choose the settings {#choose}

1. Open [Camera Control](settings:settings.cameraControl) in Settings.
   {ui:Choose what a light press on the Camera Control changes.}
2. Turn on each setting the button should change. Each has a line that says what it does.
3. Close Settings.

- **{ui:Exposure Compensation}**: {ui:Makes the picture brighter or darker.}
- **ISO**, **{ui:Shutter}** and **{ui:Aperture}** work while
  [Manual Controls](topic:manual-controls) are on; Aperture needs a lens that can change it.
- **{ui:Camera Control: Lens}**: {ui:Switches between the rear lenses.}

The row in Settings shows **{ui:Camera Control: Off}**, or how many settings are on, such as
"2 of 5".

## Use the button {#use}

{ui:Press the Camera Control lightly to show a setting, and slide to change it. Press lightly twice to choose another setting.}

{ui:A full press still takes the photo, or starts and stops a video. The settings are the same in Photo and Video.}

- The button changes the same values, in the same steps, as the controls on the screen.
- A setting that can't be changed at the moment is shown dimmed by iOS.

## Good to know {#notes}

- Lens is offered with two or more rear lenses, while a rear lens is in use.
- The choice is saved in [presets](topic:presets).
- An iPad has no Camera Control. For the buttons as a shutter, see
  [Buttons and a keyboard](topic:buttons).
