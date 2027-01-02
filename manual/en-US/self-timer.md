---
id: self-timer
title: Self-timer
summary: Take a photo or start a video a few seconds after you press the shutter, and cancel the countdown if you need to.
kind: task
keywords: timer, self timer, countdown, delay, group photo, tripod, 3 seconds, 10 seconds
index: Self-timer = camera.selfTimer; Self-Timer, sheet > #take; Delay, of the self-timer > #take; Timer card > #take; Timer, drive mode = drive.timer; Countdown, self-timer (see); Cancel Timer; Timer, in Video > #video = q.videoTimer; Drive modes; Single, drive mode > #notes = drive.single
controls: camera.selfTimer, q.videoTimer, drive.timer, drive.single
screens: sheet.selfTimer
since: 1.0.0
related: burst, bracketing, watch-remote
tests: DriveTests, RememberedDriveTests, DriveCardsUITests/testTimerCardCountsDown, ModeOptionsUITests/testTimerAndBurstAreRememberedAfterARelaunch, DriveCardsTests
---

The self-timer waits {fact:selfTimer.delays} after you press the shutter, then takes one
photo, or starts a recording.

## Take a photo with the timer {#take}

1. In the row of modes above the shutter, tap **{ui:Drive strip: Timer}**.
2. To change the delay, tap the card, or **{ui:Drive strip: Timer}** again, to open
   **{ui:Self-Timer sheet: title}**. Choose one, then tap **{ui:Done}**. The first time, it is
   {fact:selfTimer.firstDelay}. The camera keeps the delay you chose, and opens on the timer if
   you left it there. [Presets](topic:presets) save it.
3. Frame the photo and press the shutter. A large number counts down in the middle of the
   picture, and a card shows the time left.
4. At zero, the camera takes the photo.

## Cancel the countdown {#cancel}

Press the shutter again, or tap **{ui:Cancel Timer}** on the card. No photo is taken.

## Start a video with the timer {#video}

In Video, open the quick menu with **Q**, tap **{ui:Drive strip: Timer}** and choose a delay. The
status line shows it. Press the shutter: the count runs, then the recording starts. A second press
cancels the count. The delay stays until you turn it off or the app closes.

## Good to know {#notes}

- To take one photo with each press again, tap **{ui:Drive strip: Single}**.
- With VoiceOver on, it says each second of the countdown.
- A volume button or the Camera Control starts and cancels the timer as the shutter does.
- The timer is also the start delay of an exposure bracket: see [Bracketing](topic:bracketing).
