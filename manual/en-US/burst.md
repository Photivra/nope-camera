---
id: burst
title: Burst
summary: Take separate photos one after another while you hold the shutter, or with Start Burst, at the speed you choose.
kind: task
keywords: burst, continuous, rapid, sports, action, hold shutter, frames per second, fps, burst speed
index: Burst = camera.burst; Continuous shooting (see); Start Burst; Stop Burst > #start; Burst speed > #speed; Burst, sheet > #speed; Burst, drive mode = drive.burst
controls: camera.burst, drive.burst
screens: sheet.burst
since: 1.0.0
related: self-timer, fast-shutter, bracketing
tests: BurstTests, RememberedDriveTests, BurstUITests, DriveCardsUITests/testBurstCardShowsCountAndStops, ModeOptionsUITests/testTimerAndBurstAreRememberedAfterARelaunch
---

In Burst, each photo is a separate single-frame photo, saved on its own.

## Hold the shutter {#hold}

1. In the row of modes above the shutter, tap **{ui:Burst}**. A card says
   **{ui:Hold the shutter. A tap takes one photo.}**
2. Hold the shutter, or a volume button. Photos are taken until you let go.
3. Let go. The card shows the photos saved while the last ones are saved.

## Start a burst without holding {#start}

Tap **{ui:Start Burst}** on the card. The burst runs until you tap **{ui:Stop Burst}** or press
the shutter.

## Choose the speed {#speed}

Where the lens offers two speeds, tap the card, or **{ui:Burst}** again, to open the
**{ui:Burst sheet: title}** sheet. Choose a speed, then tap **{ui:Done}**:

- **{ui:Burst speed: Fast}**: {ui:As fast as the camera is ready}.
- **{ui:Burst speed: Slow}**: up to {fact:burst.slowRate} photos a second.

The first time, it is {fact:burst.speedDefault}. The camera keeps the speed you chose.
[Presets](topic:presets) save it. Slow isn't offered on a lens where a Fast
burst took fewer than {fact:burst.slowMinimum} photos a second.

## Good to know {#notes}

- A burst stops by itself at {fact:burst.maximum} photos, when storage is full, when the
  camera stops, or at a photo that can't be taken or saved. The photos taken before that are
  saved.
- Burst never fires the flash.
