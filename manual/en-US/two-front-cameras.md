---
id: two-front-cameras
title: Two front cameras
summary: On iPad Air (5th generation), whose front camera offers 0.5× and 1×, the camera uses the wider 0.5× view only.
kind: reference
keywords: front ultra wide, two front cameras, 0.5x front, 1x front, ipad front camera, selfie, wider selfie, front camera size
index: Front Ultra Wide; Two front cameras; Front camera, two (see)
platforms: iphone, ipad
since: 1.1.0
related: lenses, photo-size, processed-marker, mirror-front-camera
tests: FrontLensTests, FrontLensUITests, LensCatalogTests
---

Some devices offer two front views to apps, such as 0.5× and 1× on iPad Air (5th generation).
Photivra Nope Camera uses only the wider one, **{ui:Front Ultra Wide}**, because the other is a
crop of its picture, and the app never crops or enlarges the picture. There is no setting for
it. A front camera beside each display, as on the iPhone Duo, is a separate camera, and both are
used.

## Use the front camera {#choose}

1. Tap **{ui:Switch Camera}**; it fills, and the front camera opens.
2. With two or more rear lenses, the lens buttons keep showing them, none of them filled. Tap
   one to go back to it.
3. Or tap **{ui:Switch Camera}** again to go back to the rear lens you used last.

Pinching never reaches the front camera. In Siri and Shortcuts, the lenses Front and Front Ultra
Wide both use this front camera.

## Why one {#why}

The 1× view is a crop of the 0.5× picture. Apple's technical specifications list one front
camera, a 12 MP Ultra Wide camera.

## How they differ {#differences}

On iPad Air (5th generation), 0.5× sees about 83° across, up to 4032 × 3024 pixels; 1× sees
about 63°, up to 3088 × 2316. Both report a 1.65 mm focal length; in 35 mm terms 1× is 28 mm
and 0.5× 19 mm, so 1× shows a smaller part of the same picture.

The front camera can't save RAW, so it is marked **{ui:No RAW}** where lenses are listed. It has
its own [Photo Size](topic:photo-size).
