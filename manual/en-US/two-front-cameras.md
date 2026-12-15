---
id: two-front-cameras
title: Two front cameras
summary: On devices that offer two front cameras, such as iPad Air (5th generation), choose 0.5× or 1× while the front camera is in use.
kind: reference
keywords: front ultra wide, two front cameras, 0.5x front, 1x front, ipad front camera, selfie, wider selfie, front camera size
index: Front Ultra Wide; Two front cameras; Front camera, two (see)
platforms: iphone, ipad
since: 1.1.0
related: lenses, photo-size, processed-marker, mirror-front-camera
tests: FrontLensTests, FrontLensUITests, LensCatalogTests
---

Some devices offer two front cameras to apps, such as iPad Air (5th generation). The app shows
two only where the device reports two front cameras with different zoom names; on other devices
the front camera is unchanged.

## Choose a front camera {#choose}

1. Tap **{ui:Switch Camera}**, now filled. The front camera opens at **1×**, then at the one
   you used last.
2. The lens buttons now show **0.5×** (**{ui:Front Ultra Wide}**) and **1×** (**{ui:Front}**)
   in place of the rear lenses. Tap one to use it.
3. Tap **{ui:Switch Camera}** again to go back to the rear lens you used last.

Pinching never reaches the front cameras. In Siri and Shortcuts, the lens Front is 1× and
Front Ultra Wide is 0.5×.

## Why two {#why}

Apple's technical specifications for iPad Air (5th generation) list one front camera, a 12 MP
Ultra Wide camera. The system reports two front cameras to apps, each with its own view and photo
size, and the app shows each one the system reports.

## How they differ {#differences}

On iPad Air (5th generation):

- **0.5×** sees wider, about 83° across, and takes photos up to 4032 × 3024 pixels.
- **1×** sees narrower, about 63° across, and takes photos up to 3088 × 2316 pixels. It's a
  crop of the wider front camera's picture: both report a 1.65 mm focal length; 1× is 28 mm
  in 35 mm terms, 0.5× 19 mm.
- Neither can save RAW, so both are marked **{ui:No RAW}**. Each has its own
  [Photo Size](topic:photo-size); the smaller size is the default.
