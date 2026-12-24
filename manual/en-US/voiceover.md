---
id: voiceover
title: Take photos with VoiceOver
summary: What the camera says with VoiceOver on, and how to focus, change controls and take a photo.
kind: task
keywords: voiceover, screen reader, blind, low vision, spoken, rotor, actions
index: VoiceOver; Viewfinder, VoiceOver actions; Screen reader (see)
since: 1.0.0
gate: accessibility-pass
related: accessibility-settings, voice-switch-keyboard, manual-controls
tests: CameraModelTests, ManualControlsUITests, DeviceFeedbackUITests, CameraShellUITests
---

Every control on the camera has a name VoiceOver reads, from the top of the screen to
the bottom.

## Take a photo {#take}

1. Move to **{ui:Take Photo}** and double-tap. Or press a volume button.
2. Listen for the result. {ui:VoiceOver says when each photo is saved and signed, or what went wrong.}

## Focus and lock {#focus}

1. Move to **{ui:Viewfinder}**.
2. Swipe up or down to choose an action: **{ui:Focus on Center}**, or
   **{ui:Lock Focus and Exposure}**. Double-tap. A lens that can't focus by touch has
   neither.
3. To unlock, choose **{ui:Unlock Focus and Exposure}** the same way.

With VoiceOver on, the focus square and **{ui:Lock}** stay on the screen until the
scene changes.

## Change a manual control {#manual}

1. Turn on [Manual Controls](topic:manual-controls).
2. Move to a readout, such as ISO, and swipe up or down to change its value. Double-tap
   to open its dial.
3. To return every control to automatic, choose the action **{ui:Set All Controls to Auto}**.

## Good to know {#notes}

- When you choose a drive mode, VoiceOver says its name.
- In Burst, the shutter has the action **{ui:Start Burst}**, so you don't need to hold it.
- In the viewer, a zoomed photo has the actions **{ui:Move Picture Up}**, **{ui:Move Picture Down}**,
  **{ui:Move Picture Left}** and **{ui:Move Picture Right}**, so it needs no drag.
- More on the [Accessibility page](topic:accessibility-settings).
