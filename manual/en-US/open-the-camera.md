---
id: open-the-camera
title: Open the camera quickly
summary: Open the camera from the Lock Screen, Control Center or the Action button with the Open nope. control.
kind: task
keywords: lock screen, control center, action button, quick launch, shortcut, widget, control, fast open
index: Open nope., control; Lock Screen camera; Control Center; Action button; Night Mode, control; Light Meter, control; Open nope. in Video, control; Widget (see)
since: 1.0.0
related: siri-and-shortcuts, buttons, night-mode
tests: SharedSettingsTests, PhotoViewerTests/theLockScreenCameraSaysItMakesNoPreviews, AssistantAccessUITests/testAssistantAccessIsReadOnlyInTheLockScreenCamera
---

Photivra Nope Camera has a control, **{ui:Open nope.}**, that opens its camera. You add it where
iOS lets you place controls.

## Add the control {#add}

1. Edit Control Center or the Lock Screen, as iOS lets you, and add a control.
2. Choose **{ui:Open nope.}**.
3. On an iPhone with an Action button, you can also choose the control for that button
   in the Settings app.

## Open the camera {#open}

1. Tap **{ui:Open nope.}**, or press the Action button.
2. On a locked iPhone, the camera opens over the Lock Screen. Take photos and
   [record videos](topic:photo-and-video) as usual.

## Good to know {#notes}

- The camera on the Lock Screen starts with the settings you chose in the app.
- {ui:On the Lock Screen, Photivra Nope Camera doesn't make previews. The photo is saved in Photos.}
- A video from the Lock Screen has sound only if you allowed the microphone in the app before. Wait
  until it is saved before you close the camera.
- On the Lock Screen there are no presets, LUTs or drives, and Assistant Access can't be changed.
- A second control, **{ui:Night Mode}**, turns Night Mode on or off. See
  [Night Mode](topic:night-mode).
- A third, **{ui:Light Meter}**, opens the [Light Meter](topic:light-meter). A locked iPhone
  asks to unlock first.
- A fourth, **{ui:Open nope. in Video}**, opens the camera ready to record. It doesn't start a
  recording, and a locked iPhone asks to unlock first.
- Siri can open the camera too. See [Siri and Shortcuts](topic:siri-and-shortcuts).
