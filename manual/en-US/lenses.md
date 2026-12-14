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
tests: LensCatalogTests, LensPinchTests, LensPinchUITests, LensWhileBusyTests, LensWhileBusyUITests, SelectionSlideTests, RowSlideUITests, FrontLensTests, FrontLensUITests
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
   rear lens you used last. While the front camera is in use, the lens buttons are hidden;
   **{ui:Switch Camera}** brings them back. With [two front cameras](topic:two-front-cameras),
   the lens buttons show 0.5× and 1× instead.

## Pinch to switch {#pinch}

{ui:Spread two fingers on the picture for the next longer lens, or pinch for the next wider one. Photivra Nope Camera never enlarges or crops the picture.}

{ui:Used only on the rear cameras. Not used in Astro, while photos are being taken, or at the largest text sizes.}

To turn it off, set [Pinch](settings:settings.pinch) to **{ui:Pinch: Off}**. The default is
{fact:pinch.default}. It's shown only with two or more rear lenses.

## Good to know {#notes}

- While a photo, countdown, burst or series is under way, the other lenses are dimmed and
  can't be chosen.
- Lens numbers are the iPhone Camera app's names, not measurements.
- A lens marked **{ui:No RAW}** can't save RAW. See
  [When a lens says Processed](topic:processed-marker).
- Why the app never switches lenses by itself is in
  [Lenses Never Switch on Their Own](settings:settings.honesty.closeUpFocus).
