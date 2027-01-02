---
id: warnings
title: What a warning means
summary: Each warning chip over the picture, and each message that pauses the camera, and what to do.
kind: reference
keywords: warning, chip, alert, amber, triangle, storage, battery, heat, hot, torch, paused
index: Warning chips; Storage Low > #storage = warning.storage; Storage Full > #storage; Battery Low > #battery = warning.battery; Light Unavailable > #light = warning.lightUnavailable; Location On, warning > #location = warning.location; Not Signed, chip > #chips = warning.signing; Heat, camera paused > #paused; Paused camera, messages > #paused
screens: screen.warning
controls: warning.signing, warning.storage, warning.battery, warning.lightUnavailable, warning.location
since: 1.0.0
claims: C7, C9
related: save-photos-to-a-drive, photo-not-saved, not-signed, keep-screen-on, flash-and-light
tests: StatusLineUITests, NopeAppUITests, LightAndNightModeUITests, KeepScreenOnTests
---

## The chips {#chips}

A warning chip is an amber label with a triangle near the top of the picture. Tap it to read more.

- **{ui:Not Signed}**: Sign Each File is on, but the last photo was saved without a signature. See [A photo was saved but not signed](topic:not-signed).
- **{ui:Saving to Photos}**, **{ui:Drive Almost Full}**: see
  [Save photos to a drive](topic:save-photos-to-a-drive).

## Storage {#storage}

- **{ui:Storage Low}**: fewer than {fact:warnings.lowStoragePhotos} more photos fit, with the lens and formats you chose.
- **{ui:Storage Full}**: {ui:The next photo won't fit. Free up storage on this device to keep taking photos.}

## Battery {#battery}

**{ui:Battery Low}**: the battery is at {fact:warnings.lowBattery} or less and the device isn't charging. While it shows, Keep Screen On is not used.

## Light {#light}

**{ui:Light Unavailable}**: the system turned the light off, for example because the device is too warm. Turn Light off and on again in Q, or choose a lower brightness.

## Location {#location}

**{ui:Location On}**: new photos include where they were taken. Without location access, photos are saved without one. See [Location](topic:location).

## When the camera pauses {#paused}

A message over or above the picture says why the camera stopped:

- {ui:The camera is paused to let your device cool down.}
- {ui:The camera is in use by another app or a call. It comes back when that ends.}
- {ui:The camera is paused by the system. It comes back by itself.}
- {ui:The camera couldn't start. Tap to try again, or choose another lens.}
- {ui:The camera isn't sending a picture.}
- {ui:The camera works only when Photivra Nope Camera fills the screen.}
