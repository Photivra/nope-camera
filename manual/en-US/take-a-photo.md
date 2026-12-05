---
id: take-a-photo
title: Take a photo
summary: Press the shutter, a volume button or the Camera Control, and see the photo beside the shutter.
kind: task
keywords: shutter, take picture, capture, snap, volume button, camera control, button, haptic
index: Shutter; Take Photo; Volume buttons, as the shutter; Camera Control, as the shutter; Last Photo, beside the shutter
since: 1.0.0
related: shoot-raw, last-photo, photo-not-saved, buttons, open-the-camera, watch-remote
tests: CameraModelTests, ShutterTouchesTests, ThumbnailTests, NopeAppUITests/testCaptureFailureIsExplained, CaptureStatusTests, CaptureStatusUITests
---

The camera is ready as soon as it shows the picture. You don't need to set anything up.

## Take a photo {#take}

1. Frame the photo on the screen.
2. Press the shutter, the large round button at the bottom of the camera.

   ![The bottom of the camera: the Open Photos button, the round shutter and the Q button.](shot:camera-shutter-row)
   The shutter, with Q on one side and the last photo's place on the other.

3. Look beside the shutter. The photo shows there with a ring while it saves, then at full
   strength.
4. Tap it to look at the photo. See [Look at the last photo](topic:last-photo).

{ui:The volume buttons, and the Camera Control on iPhones that have one, take a photo.} They
do so only while the camera is running and the compare view is closed.

## Good to know {#notes}

- The picture dims for a moment as the camera takes a photo, except in a burst.
- A photo that is still saving can't be opened.

::: gate save-while-saving
> **Draft.** Written from the design before group E was built. Confirm against the built group, then ship the gate.

- You can take the next photo while earlier ones save. Up to two photos can wait at sizes up
  to 12 MP, and one at larger sizes. The spot shows how many are saving, and the shutter is
  unavailable while that many wait. If some aren't saved, one message says how many.
:::

- Before your first photo since the app opened, the place beside the shutter holds
  **{ui:Open Photos}**, which opens the Photos app. It isn't shown while a series runs, or in
  the Lock Screen camera.
- The shutter shows what a press does: with the self-timer on it shows the delay, and while a
  series or countdown runs it shows a square, because a press stops it.
- If a photo isn't taken or saved, a message with a warning triangle says why, with
  **{ui:Try Again}** or **{ui:Open Settings}** when one of them can help, and **{ui:Dismiss}**. See
  [A photo was not saved](topic:photo-not-saved).
