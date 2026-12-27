---
id: camera-paused
title: When the Camera Pauses
summary: Why the camera pauses after 3 minutes without a touch or a photo, and how a touch resumes it.
kind: concept
keywords: paused, idle, battery, sleep, resume, standby, power
index: Camera paused; Idle pause (see); Resume > #resume
since: 1.1.0
gate: camera-paused
related: keep-screen-on, honesty-screen
tests: IdleRulesTests, IdlePauseTests, CameraPausedUITests
---

After 3 minutes without a touch or a photo, the app pauses the camera to save battery. The
picture's place then says so:

{ui:Camera paused to save battery. Tap to resume.}

## Resume the camera {#resume}

- A touch anywhere on the camera screen resumes the camera. It doesn't press the control under
  your finger and doesn't take a photo.
- With Voice Control, say "{ui:Resume}".
- A photo asked for from the Apple Watch, Siri or Shortcuts resumes the camera and is then taken.

## When it never pauses {#never}

- During a self-timer countdown, a burst, a bracket, an interval or astro series, or while a
  photo is still saving.
- While the Apple Watch app is in use, while Compare or the Light Meter page is open, and while
  VoiceOver or Switch Control is running. Turning one of them on while the camera is paused
  resumes it.

The 3 minutes count again from the moment one of these ends. With
[Keep Screen On](topic:keep-screen-on), the camera instead pauses when the screen dims.
