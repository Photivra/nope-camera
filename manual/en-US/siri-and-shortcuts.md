---
id: siri-and-shortcuts
title: Siri and Shortcuts
summary: The actions Siri and the Shortcuts app can run in the app, and what they need first.
kind: reference
keywords: siri, shortcuts, automation, voice, hey siri, action, intent, take a photo with nope
index: Siri; Shortcuts app; Actions, for Siri and Shortcuts; Take Photo, Siri action > #actions = intent.takePhoto; Take Bracket, Siri action > #actions = intent.takeBracket; Apply Preset, Siri action > #actions = intent.applyPreset; Choose Picture Style, Siri action > #actions = intent.choosePictureStyle; Automation (see); Switch Lens, Siri action > #actions = intent.switchLens; Turn On the Light, Siri action > #actions = intent.turnOnLight; Turn Off the Light, Siri action > #actions = intent.turnOffLight; Start Interval Shooting, Siri action > #actions = intent.startInterval; Stop Interval Shooting, Siri action > #actions = intent.stopInterval; Set Night Mode, Siri action > #actions = intent.setNightMode; Set Focus Range, Siri action > #actions = intent.setFocusRange; Set Photo Size, Siri action > #actions = intent.setPhotoSize; Set Fast Shutter, Siri action > #actions = intent.setFastShutter; Set Focus on Faces, Siri action > #actions = intent.setFaceDetection; Open Assistant Access, Siri action > #actions = intent.openAssistantAccess; Open Help, Siri action > #actions = intent.openHelp; Open Quick Start, Siri action > #actions = intent.openQuickStart
controls: intent.takePhoto, intent.takeBracket, intent.switchLens, intent.turnOnLight, intent.turnOffLight, intent.startInterval, intent.stopInterval, intent.setNightMode, intent.setFocusRange, intent.setPhotoSize, intent.setFastShutter, intent.setFaceDetection, intent.applyPreset, intent.choosePictureStyle, intent.openAssistantAccess, intent.openHelp, intent.openQuickStart
since: 1.0.0
related: assistant-access, open-the-camera, presets, picture-styles
tests: ShortcutTests, ShortcutUITests, TakePhotoIntentUITests, OpenHelpIntentsUITests, AssistantAccessTests, ShortcutLimitTests
---

An action that takes a photo or changes something works only after you turn on
[Assistant Access](settings:settings.assistantAccess). [Assistant Access](topic:assistant-access) says how the app asks.

## The actions {#actions}

- **{ui:Assistant action: Take Photo}**, with an optional delay.
- **{ui:Assistant action: Take Bracket}**.
- **{ui:Assistant action: Switch Lens}**.
- **{ui:Assistant action: Turn On the Light}** and **{ui:Assistant action: Turn Off the Light}**.
- **{ui:Assistant action: Start Interval Shooting}** and **{ui:Assistant action: Stop Interval Shooting}**.
- **{ui:Assistant action: Set Night Mode}**.
- **{ui:Assistant action: Set Focus Range}**, **{ui:Assistant action: Set Photo Size}**,
  **{ui:Assistant action: Set Fast Shutter}** and **{ui:Assistant action: Set Focus on Faces}**.
- **{ui:Assistant action: Apply Preset}** and **{ui:Assistant action: Choose Picture Style}**.
- **{ui:Assistant action: Open the Camera}**, **{ui:Assistant action: Open Assistant Access}**,
  **{ui:Open Help}** and **{ui:Open Quick Start}**. They change nothing and work with
  Assistant Access off.

Ask Siri, for example: “Take a photo with nope.”

## What they get and can't do {#limits}

- {ui:After an action, the assistant gets one sentence about what happened, such as “Photo saved.” It never gets a photo, a location or a photo’s details from Photivra Nope Camera.}
- {ui:While access is on, assistants can see the names of your presets. No action changes a Privacy setting, and a preset applied this way leaves your privacy settings as they are.}
- {ui:When you ask Siri to use Photivra Nope Camera, Siri may send your request to Apple.}

## Good to know {#notes}

- {ui:This covers Photivra Nope Camera’s own actions. The shutter, the volume buttons, Camera Control, the Apple Watch app and the Control Center controls are not affected. Photos saved to Photos, and what Siri or other apps can see or do outside the app, are up to iOS.}
- If Siri can't confirm a photo, the camera shows whether it saved.
