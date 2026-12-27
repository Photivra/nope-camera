---
id: focus-and-exposure
title: Set focus and exposure by touch
summary: Tap the picture to focus and expose there, lock both with Lock, and make photos brighter or darker with Exposure in Q.
kind: task
keywords: tap to focus, focus point, exposure, brightness, ae lock, af lock, ae/af, exposure compensation, ev, darker, brighter
index: Tap to focus; Focus and exposure lock > #lock; AE/AF > #lock; Lock, under the focus square > #lock; Lock, at the top of the camera > #lock; Exposure, in Q = q.exposure; Brightness, of a photo (see); Exposure, making photos brighter or darker > #exposure = camera.exposure
controls: q.exposure, camera.exposure
since: 1.0.0
related: manual-controls, focus-aids, focus-on-faces, smooth-autofocus
tests: AutoControlsTests, DeviceFeedbackUITests, CameraModelTests
---

The camera focuses and sets the exposure by itself. A tap tells it where to look.

## Focus and expose at a point {#tap}

1. Tap the picture where it should be sharp. A square shows there, with **{ui:Lock}**
   under it.

   ![The focus square on the picture, with the Lock button under it.](shot:camera-focus-lock)
   The focus square and Lock.

2. {ui:Tap the picture to focus there. Lock appears under the focus square for a few seconds. Touch and hold the picture to lock right away.}

When the scene changes, focus and exposure go back to the middle of the picture, unless
they are locked.

## Lock focus and exposure {#lock}

1. Tap **{ui:Lock}**, or touch and hold the picture. The button then reads **AE/AF**, and
   a lock shows at the top of the camera.
2. To unlock, tap **AE/AF**, or tap the lock at the top.

## Make photos brighter or darker {#exposure}

1. Tap **Q**, then **{ui:Exposure}**.
2. Drag the slider, or tap **{ui:Darker}** or **{ui:Brighter}**. **{ui:Reset}** goes back
   to 0.
3. Tap **{ui:Close Exposure}**. While the value isn't 0, the camera shows it at the top. Tap
   it to go back to 0.

## Good to know {#notes}

- Q shows **{ui:Exposure}** only while Manual Controls are off, on a lens that can change
  it. With Manual Controls on, see [Turn on Manual Controls](topic:manual-controls).
- Changing lenses clears the point you tapped.
- While **{ui:Metering}** is **{ui:Whole Frame}**, a tap moves focus only.
- On a camera with no focus point, a tap sets exposure only; where it has neither, a tap
  does nothing.
