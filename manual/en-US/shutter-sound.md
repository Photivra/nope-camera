---
id: shutter-sound
title: Shutter Sound
summary: Whether iOS plays its shutter sound for each photo: on unless you turn it off.
kind: reference
keywords: sound, shutter sound, silent, silent mode, quiet, mute, click, noise, camera sound
index: Shutter Sound = settings.shutterSound; The Shutter Sound, on the Honesty screen = settings.honesty.shutterSound; Where iOS always plays the sound > #always; Always On, Shutter Sound > #always; Silent Mode, and the shutter sound > #notes; Silent photos (see); Camera sound (see); Click, of the shutter (see)
settings: settings.shutterSound, settings.honesty.shutterSound
screens: settings.shutterSound
since: 1.1.0
related: honesty-screen, accessibility-settings, presets
tests: ShutterSoundTests, ShutterSoundCaptureTests, ShutterSoundUITests
---

The shutter sound belongs to iOS. The app plays no sound of its own; this setting decides
whether it asks iOS for silence.

## Where it is {#where}

In [Settings](settings:settings.shutterSound), under Camera. The
[Accessibility page](topic:accessibility-settings) has a **{ui:Shutter Sound}** row that shows
its value and opens the switch.

## Choices {#choices}

It is {fact:shutterSound.default} unless you turn it off.

- On: iOS plays its shutter sound for each photo, except when your iPhone is in Silent Mode.
- {ui:Off: Photivra Nope Camera asks iOS to take photos silently. iOS still plays the sound where it is required.}

## Where iOS always plays the sound {#always}

Where iOS doesn't let an app take photos silently, Settings and the Accessibility page have no
Shutter Sound row: iOS plays the sound for each photo, also in Silent Mode, so there is nothing
to choose. The Honesty entry says so.

## Good to know {#notes}

- It applies to every photo: each photo of a burst, every frame of a bracket, each photo of
  Interval and Astro, and the photos of Compare.
- Photos you take with your Apple Watch, Siri, Shortcuts, the volume buttons or the Camera
  Control follow it too, and so does the Lock Screen camera.
- With Shutter Sound on, Silent Mode still mutes the sound, except where iOS always plays it.
- Presets don't hold it, and applying one leaves it as it is. **{ui:Factory Defaults}** turns
  it on.
- A change applies from the next photo.
- The Honesty screen has an entry about it, **{ui:The Shutter Sound}**.
