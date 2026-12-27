---
id: night-mode
title: Night Mode
summary: Night Mode shows the app in red on black, to keep your eyes used to the dark.
kind: task
keywords: night, dark, red, red light, astronomy, stars, night vision, dark mode
index: Night Mode = settings.nightMode; Time and battery, in Night Mode > #time; Status bar, in Night Mode > #time; Night Mode, in Q = q.night; Red Viewfinder = settings.redViewfinder; Keep Night Mode After Astro = settings.keepNightModeAfterAstro; Red light (see); Night vision (see)
settings: settings.nightMode, settings.redViewfinder, settings.keepNightModeAfterAstro
controls: q.night
screens: settings.nightMode
since: 1.0.0
related: astro, keep-screen-on, flash-and-light, open-the-camera
tests: LightAndNightModeUITests, RedViewfinderTableTests, SystemBarsUITests/testNightModeShowsItsOwnTimeAndBattery, PhotoViewerUITests/testViewerNightModeHidesTheStatusBarAndShowsTheNightStatus, NightStatusTests, NightModeViewfinderTests, QuickMenuUITests/testQuickMenuNightMode, NightBarUITests, AstroNightModeUITests, AstroNightModeTests
---

In Night Mode every screen of the app is red on black. Photos keep their colors.

## Turn it on {#on}

1. Tap **Q**, then **{ui:Night Mode}**.

   ![The camera in Night Mode, with the controls drawn in red on black.](shot:camera-night-mode)
   The camera in Night Mode.

2. To turn it off, tap **{ui:Night Mode}** in Q again.

You can also use the switch in [Settings](settings:settings.nightMode), or the
**{ui:Night Mode}** control you add to Control Center. It is
{fact:nightMode.default} until you turn it on.

## The live picture in red {#red-viewfinder}

The live picture keeps its colors unless you turn on
[Red Viewfinder](settings:settings.redViewfinder).
{ui:In Night Mode, shows the live picture in red too. Only the screen changes; photos keep their colors.}
It shows brightness in red, so lights of every color stay visible. Turn the screen's brightness
down too.

## With Astro {#astro}

[Astro](topic:astro) turns Night Mode on, and off again when you leave Astro. {ui:When Astro turns Night Mode on, it stays on after you leave Astro instead of turning off again.}
That is [Keep Night Mode After Astro](settings:settings.keepNightModeAfterAstro). A Night Mode
you turned on yourself stays on.

## The time and battery {#time}

On the camera and in the Last Photo viewer, Night Mode hides the status bar and shows its
own time and battery level in red, in steps of 5%, with a bolt while plugged in. Where the battery level can't be read, only the time shows.
They stay in clean view and with Settings open.

## Good to know {#notes}

- {ui:Night Mode doesn't change the screen's brightness. Dim it in Control Center, or with Reduce White Point in the Accessibility settings.}
