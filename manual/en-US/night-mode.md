---
id: night-mode
title: Night Mode
summary: Night Mode shows the app in red on black, to keep your eyes used to the dark.
kind: task
keywords: night, dark, red, red light, astronomy, stars, night vision, dark mode
index: Night Mode = settings.nightMode; Night Mode, in Q = q.night; Red Viewfinder = settings.redViewfinder; Keep Night Mode After Astro = settings.keepNightModeAfterAstro; Red light (see); Night vision (see)
settings: settings.nightMode, settings.redViewfinder, settings.keepNightModeAfterAstro
controls: q.night
since: 1.0.0
related: astro, keep-screen-on, flash-and-light, open-the-camera
tests: LightAndNightModeUITests, NightModeViewfinderTests, QuickMenuUITests/testQuickMenuNightMode, AstroNightModeUITests, AstroNightModeTests
---

In Night Mode every screen of the app is red on black: the camera, Q, Settings and the
sheets. Photos keep their colors.

## Turn it on {#on}

1. Tap **Q**, then **{ui:Night Mode}**.

   ![The camera in Night Mode, with the controls drawn in red on black.](shot:camera-night-mode)
   The camera in Night Mode.

2. To turn it off, tap **Q**, then **{ui:Night Mode}** again.

You can also use the switch in [Settings](settings:settings.nightMode), or the
**{ui:Night Mode}** control in Control Center, once you add it there. It is
{fact:nightMode.default} until you turn it on.

## The live picture in red {#red-viewfinder}

The live picture keeps its colors in Night Mode unless you turn on
[Red Viewfinder](settings:settings.redViewfinder).
{ui:In Night Mode, shows the live picture in red too. Only the screen changes; photos keep their colors.}

## With Astro {#astro}

[Astro](topic:astro) turns Night Mode on if it is off, and turns it off again when you leave
Astro. {ui:When Astro turns Night Mode on, it stays on after you leave Astro instead of turning off again.}
That is [Keep Night Mode After Astro](settings:settings.keepNightModeAfterAstro). A Night Mode
you turned on yourself stays on.

::: gate night-status
> **Draft.** Written from the design before group Z was built. Confirm against the built group, then ship the gate.

## The time and battery {#time}

On the camera and in the Last Photo viewer, Night Mode hides the status bar and shows the
app's own time and battery in red: the time in your 12- or 24-hour format, and the battery's
percentage in steps of 5%, with a bolt while the device is plugged in. It shows no reception
bars, which an app can't read.
:::

## Good to know {#notes}

- {ui:Night Mode doesn't change the screen's brightness. Dim it in Control Center, or with Reduce White Point in the Accessibility settings.}
