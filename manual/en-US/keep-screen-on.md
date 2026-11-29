---
id: keep-screen-on
title: Keep Screen On
summary: Keep the screen from locking by itself while the camera is showing, and choose when it dims.
kind: reference
keywords: awake, auto-lock, sleep, lock, dim, tripod, battery, screen timeout
index: Keep Screen On = settings.keepScreenOn; Dim After = settings.dimAfter; Auto-Lock (see); Screen timeout (see)
settings: settings.keepScreenOn, settings.dimAfter
screens: settings.keepScreenOn, settings.dimAfter
since: 1.0.0
related: night-mode, interval, astro
tests: KeepScreenOnTests, KeepScreenOnUITests
---

Keep Screen On stops the screen from locking by itself while the camera is showing, for
example on a tripod. It is {fact:keepScreenOn.default} until you turn it on.

## Where it is {#where}

[Keep Screen On](settings:settings.keepScreenOn), with
[Dim After](settings:settings.dimAfter) under it.

{ui:While the camera is showing, the screen stays on for 30 minutes after your last touch or photo. Uses more battery. Not used while Battery Low shows.}

## Dim After {#dim-after}

{ui:With Keep Screen On, the screen dims after this long without a touch or photo.}
A touch or a photo brightens it again.

- {fact:dimAfter.choices}, or **{ui:Dim After: Never}**. The default is {fact:dimAfter.default}.
- **{ui:Dim After: Never}** uses more battery and can warm the phone.

## Good to know {#notes}

- In Low Power Mode and when the phone is hot, the screen dims after
  {fact:keepScreenOn.hotDim}.
- After {fact:keepScreenOn.limit} without a touch or a photo, the phone's Auto-Lock applies
  again.
- It is not used while Settings or another sheet covers the camera, or in the Lock Screen
  camera.
