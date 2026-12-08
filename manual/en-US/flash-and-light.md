---
id: flash-and-light
title: Flash and Light
summary: Use the flash for one photo, or the Light as a steady lamp that stays on while you shoot.
kind: task
keywords: flash, torch, flashlight, lamp, led, dark, brightness, fill light
index: Flash = camera.flash; Flash Off > #flash; Flash Auto > #flash; Flash On > #flash; Light = camera.light; Torch (see); Flashlight (see); Brightness, of the Light > #light; Flash, in Q > #flash = q.flash; Light, in Q > #light = q.light
controls: q.flash, q.light, camera.flash, camera.light
since: 1.0.0
related: quick-menu, night-mode, warnings
tests: LightModelTests, LightCaptureTests, LightAndNightModeUITests, SceneChangeTests
---

Q has the flash and the Light on a lens that has them. On a lens without them, Q doesn't
show them.

## Use the flash {#flash}

1. Tap **Q**, then **{ui:Flash}**.
2. Choose **{ui:Flash Off}**, **{ui:Flash Auto}** or **{ui:Flash On}**. The default is
   {fact:flash.default}.
3. While the flash is on Auto or On, the camera shows it at the top. Tap it there to turn
   the flash off.

The flash never fires in Burst, in a bracket or in Astro; Q doesn't show it then.

## Use the Light {#light}

1. Tap **Q**, then **{ui:Light}**. The Light comes on at {fact:light.defaultBrightness}, and
   the camera shows its brightness at the top.
2. To change the brightness, tap it there and choose one of {fact:light.brightnessLevels}.
   Your choice is kept for next time.
3. To turn it off, tap it there and choose **{ui:Turn Off Light}**.

The Light stays on while you take photos. While it is on, the flash doesn't fire.

## Good to know {#notes}

- The Light's brightness stays on the screen in clean view, so you can always turn it off.
- The Light turns off when you leave the app, and isn't offered in Astro.
- If iOS doesn't allow the Light, the camera shows **{ui:Light Unavailable}**.
  Turn the Light off in Q to clear it.
