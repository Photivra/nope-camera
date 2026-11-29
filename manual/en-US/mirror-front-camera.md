---
id: mirror-front-camera
title: Mirror Front Camera
summary: Save front camera photos mirrored, as the viewfinder shows them, or the right way around.
kind: reference
keywords: selfie, flip, mirror, mirrored, front camera, reversed, backwards text
index: Mirror Front Camera = settings.mirrorFrontCamera; Selfie, mirrored (see); Flip, front camera photos (see)
settings: settings.mirrorFrontCamera
screens: settings.mirrorFrontCamera
needs: hasFrontCamera
since: 1.0.0
related: lenses, take-a-photo
tests: FileLocationMirrorTests/onlyFrontCameraPhotosAreMirroredWhenOn, SettingsUITests
---

On the front camera, the viewfinder shows you as in a mirror. Mirror Front Camera decides
whether the photo is saved that way too.

## Where it is {#where}

In [Settings](settings:settings.mirrorFrontCamera). The switch is there only on a device with
a front camera.

## Choices {#choices}

- **On**: {ui:Saves front camera photos mirrored, as the viewfinder shows them.}
- **Off**: front camera photos are saved the right way around, so text reads normally.

It is {fact:mirrorFrontCamera.default} until you turn it on.

## Good to know {#notes}

- It changes only photos from the front camera. Photos from the other lenses are never
  mirrored.
- The photo is mirrored by the orientation saved with it. In the RAW, the picture from the
  sensor is not changed; in a HEIF or JPEG copy, the pixels themselves are turned and mirrored
  to match.
- To switch to the front camera, see [Switch lenses and cameras](topic:lenses).
