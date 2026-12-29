---
id: lock-controls
title: Lock Controls
summary: Stop accidental touches from changing anything while you record or take photos.
kind: task
keywords: touch lock, lock the screen, locked, unlock, hold to unlock, accidental touch, gimbal, tripod, controls locked
index: Lock Controls = settings.lockControls; Lock Controls, in Q > #lock = q.lockControls; Controls Locked, pill; Touch lock (see); Unlock the controls (see)
settings: settings.lockControls
controls: q.lockControls
since: 1.3.0
related: quick-menu, buttons, photo-and-video
tests: ControlsLockTests, ControlsLockViewTests, ControlsLockUITests/testLockedControlsDoNothingUntilThePillIsHeld
---

While the controls are locked, a touch on the picture, a dial, a lens or **Q** does nothing.
It works in Photo and in Video, before and during a recording.

## Turn it on {#turn-on}

[Lock Controls](settings:settings.lockControls) in Settings is {fact:lockControls.default} until you turn it on. It adds a tile to
[Q](topic:quick-menu) and locks nothing itself.

## Lock and unlock {#lock}

1. Tap **Q**, then **{ui:Lock Controls}**. The pill **{ui:Controls Locked}** appears.
2. To unlock, press and hold the pill for {fact:lockControls.hold}. A tap only shows **{ui:Hold to Unlock}**.

With VoiceOver, Voice Control or Switch Control, activate **{ui:Unlock Controls}**; there is nothing to hold.

## What still works {#works}

- The shutter, which is the record button in Video, [Pause Recording](topic:pause-recording), the volume
  buttons and a full press of the Camera Control.
- The Apple Watch, Siri and Shortcuts.

## Good to know {#notes}

- The controls unlock when you leave the app, and when you turn the setting off.
- Presets save the setting, never the lock.
