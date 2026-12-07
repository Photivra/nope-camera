---
id: siri-and-shortcuts
title: Siri and Shortcuts
summary: The actions Siri and the Shortcuts app can run in the app, and what they need first.
kind: reference
keywords: siri, shortcuts, automation, voice, hey siri, action, intent, take a photo with nope
index: Siri; Shortcuts app; Actions, for Siri and Shortcuts; Take Photo, Siri action; Take Bracket, Siri action; Apply Preset, Siri action; Automation (see)
since: 1.0.0
related: assistant-access, open-the-camera, presets
tests: ShortcutTests, ShortcutUITests, TakePhotoIntentUITests, AssistantAccessTests, ShortcutLimitTests
---

An action that takes a photo or changes something works only after you turn on
[Assistant Access](settings:settings.assistantAccess). [Assistant Access](topic:assistant-access) says how the app asks.

## The actions {#actions}

- **{ui:Assistant action: Take Photo}**, with a delay if you ask for one.
- **{ui:Assistant action: Take Bracket}**.
- **{ui:Assistant action: Switch Lens}**.
- **{ui:Assistant action: Turn On the Light}** and **{ui:Assistant action: Turn Off the Light}**.
- **{ui:Assistant action: Start Interval Shooting}** and **{ui:Assistant action: Stop Interval Shooting}**.
- **{ui:Assistant action: Set Night Mode}**.
- **{ui:Assistant action: Set Focus Range}**, **{ui:Assistant action: Set Photo Size}**,
  **{ui:Assistant action: Set Fast Shutter}** and **{ui:Assistant action: Set Focus on Faces}**.
- **{ui:Assistant action: Apply Preset}**.
- **{ui:Assistant action: Open the Camera}** and **{ui:Assistant action: Open Assistant Access}**.
  These two change nothing, so they work while Assistant Access is off.

To ask Siri, say for example “Take a photo with nope.”

## What they get and can't do {#limits}

- {ui:After an action, the assistant gets one sentence about what happened, such as “Photo saved.” It never gets a photo, a location or a photo’s details from Photivra Nope Camera.}
- {ui:While access is on, assistants can see the names of your presets. No action changes a Privacy setting, and a preset applied this way leaves your privacy settings as they are.}
- {ui:When you ask Siri to use Photivra Nope Camera, Siri may send your request to Apple.}

## Good to know {#notes}

- {ui:This covers Photivra Nope Camera’s own actions. The shutter, the volume buttons, Camera Control, the Apple Watch app and the Control Center controls are not affected. Photos saved to Photos, and what Siri or other apps can see or do outside the app, are up to iOS.}
- If Siri can't confirm a photo, the camera shows whether it saved.
