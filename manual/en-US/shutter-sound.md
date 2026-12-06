---
id: shutter-sound
title: Shutter Sound
summary: Whether iOS plays its shutter sound for each photo: off until you turn it on, except where iOS always plays it.
kind: reference
keywords: sound, shutter sound, silent, quiet, mute, click, noise, camera sound
index: Shutter Sound = settings.shutterSound; The Shutter Sound, on the Honesty screen = settings.honesty.shutterSound; Always On, Shutter Sound > #always; Silent photos (see); Camera sound (see); Click, of the shutter (see)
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

It is {fact:shutterSound.default} until you turn it on, also after you update from an earlier
version.

- {ui:Off: Photivra Nope Camera asks iOS to take photos silently. iOS still plays the sound where it is required.}
- {ui:On: iOS plays its shutter sound for each photo.}

## Where iOS always plays it {#always}

Where iOS doesn't let an app take photos silently, the row shows
**{ui:Shutter Sound: Always On}** in place of the switch, with a sentence that says iOS always
plays the shutter sound on this device and the app can't turn it off.

## Good to know {#notes}

- It applies to every photo: each photo of a burst, every frame of a bracket, each photo of
  Interval and Astro, and the photos of Compare.
- Photos you take with your Apple Watch, Siri, Shortcuts, the volume buttons or the Camera
  Control follow it too, and so does the Lock Screen camera.
- Presets don't hold it, and applying one leaves it as it is. **{ui:Factory Defaults}** turns
  it off.
- A change applies from the next photo.
- The Honesty screen has an entry about it, **{ui:The Shutter Sound}**.
