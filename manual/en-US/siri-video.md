---
id: siri-video
title: Video with Siri and Shortcuts
summary: The actions that start and stop a recording, change the camera to Video and turn its sound on or off.
kind: reference
keywords: siri, shortcuts, video, record, start recording with nope, stop recording, sound, camera mode
index: Start Recording, Siri action > #actions = intent.startRecording; Stop Recording, Siri action > #actions = intent.stopRecording; Set Camera Mode, Siri action > #actions = intent.setCameraMode; Set Sound, Siri action > #actions = intent.setSound; Set Video Option, Siri action > #actions = intent.setVideoOption
controls: intent.startRecording, intent.stopRecording, intent.setCameraMode, intent.setSound, intent.setVideoOption
needs: offersVideo
since: 1.3.0
related: siri-and-shortcuts, assistant-access, photo-and-video
tests: VideoShortcutTests, AppShortcutPhrasesTests
---

These actions work only after you turn on
[Assistant Access](settings:settings.assistantAccess).

## The actions {#actions}

- **{ui:Assistant action: Start Recording}**, with an optional delay. The camera must be in Video.
- **{ui:Assistant action: Stop Recording}**.
- **{ui:Assistant action: Set Camera Mode}**: Photo or Video.
- **{ui:Assistant action: Set Sound}**: whether videos have sound.
- **{ui:Assistant action: Set Video Option}**: stabilization, smooth autofocus, Keep Shutter Angle,
  Uncompressed Sound, the timecode, shutter angle, safe area, red frame, flicker hint or too bright hint on the screen, or the taps on
  your Apple Watch.

## Ask Siri {#ask}

Say “Start recording with nope.” For the other actions, make a shortcut in the Shortcuts app and say
its name.

## Good to know {#notes}

- In Photo, Start Recording records nothing and says so. In a shortcut, put
  **{ui:Assistant action: Set Camera Mode}** before it.
- With the camera set to **{ui:Photo Only}**, no action records.
- Siri gets one sentence about what happened, never the video.
