---
id: lenses
title: Switch lenses and cameras
summary: Choose a rear lens with its button or a pinch, and turn to the front camera with Switch Camera.
kind: task
keywords: lens, lenses, zoom, ultra wide, telephoto, 0.5x, 1x, 2x, 5x, selfie, front camera, flip, pinch
index: Lens buttons; Switch Camera; Pinch = settings.pinch; Zoom (see); Front camera
settings: settings.pinch
screens: settings.pinch
since: 1.0.0
claims: C2
related: shoot-raw, processed-marker, focus-aids, mirror-front-camera, photo-size, two-front-cameras
tests: LensCatalogTests, LensPinchTests, LensPinchUITests, LensWhileBusyTests, LensWhileBusyUITests, SelectionSlideTests, RowSlideUITests, FrontLensUITests
---

Each lens of your iPhone is a separate camera. The app has no digital zoom: it uses the
lens you choose, and never changes lenses for you.

## Switch lenses {#buttons}

1. Find the lens buttons, such as **0.5×** and **1×**, on iPhone in the row under
   the picture.

   ![The row of lens buttons on the camera, with the lens in use filled.](shot:camera-lens-row)
   The lens buttons.

2. {ui:Tap a lens to switch to it.}
   Or slide along them; lift on a lens.
3. To take a selfie, tap **{ui:Switch Camera}** at the row's end; tap it again for the
   rear lens you used last. It fills while the front camera is in use; the rear lenses
   stay, none filled. With [two front views](topic:two-front-cameras), the wider is used.

## Pinch to switch {#pinch}

{ui:Spread two fingers for the next longer lens, or pinch for the next wider one. This never enlarges or crops the picture.}

{ui:Rear cameras only. Not in Astro, while shooting, or at the largest text sizes.}

To turn it off, set [Pinch](settings:settings.pinch) to **{ui:Pinch: Off}**. The default is
{fact:pinch.default}. The setting is shown only on a device with two or more rear lenses.

## Good to know {#notes}

- While photos are taken, other lenses and **{ui:Switch Camera}** can't be chosen.
- Lens numbers are the iPhone Camera app's names, not measurements. To show focal lengths
  instead, see [Lens Buttons in mm](topic:lens-buttons-in-mm).
- On a lens that can't save RAW, the format line says **{ui:Processed}**. See
  [When a lens says Processed](topic:processed-marker).
- Why the app never switches lenses by itself, not even for a close-up, is in
  [Lenses Never Switch on Their Own](settings:settings.honesty.closeUpFocus).
