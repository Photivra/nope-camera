---
id: interval
title: Interval
summary: Take a photo every so often, for a number of photos or for a set time, until the series ends or you stop it.
kind: task
keywords: interval, intervalometer, time-lapse, timelapse, series, every few seconds, unattended
index: Interval; Interval Shooting; Interval Settings > #set; Stop After > #set; Time-lapse (see); Intervalometer (see); Screen dimmed, during a series > #notes
screens: sheet.interval
since: 1.0.0
related: live-activity, astro, keep-screen-on
tests: IntervalScheduleTests, IntervalTimeTests, IntervalPauseTests, IntervalScheduleUITests, IntervalTimeUITests, DriveCardsUITests
---

Interval takes a series of photos at a fixed time apart. Keep the iPhone steady.

## Set up the series {#set}

1. In the row above the shutter, tap **{ui:Drive strip: Interval}**.
2. Tap **{ui:Drive strip: Interval}** again. **{ui:Interval Shooting}** opens.
3. Choose the **{ui:Interval}**: the time from the start of one photo to the start of the next.
4. In **{ui:Stop After}**, choose **{ui:Number of Photos}** and how many, or **{ui:Time}**
   and the hours and minutes.
5. Tap **{ui:Start}**, or tap **{ui:Done}** and press the shutter.

The first series is {fact:interval.default}. You can choose {fact:interval.photoRange}.

## Stop the series {#stop}

1. Press the shutter, or tap **{ui:Stop}**. Every photo already taken is kept.

## Good to know {#notes}

- {ui:Each photo is separate. Nothing is combined. Keep nope. open while the series runs.}
- {ui:Each photo is taken in full auto, or with your manual settings while Manual Controls are on.}
- The screen stays on and dims while the series runs. Tap it to make it bright again.
- If you leave the app or the camera is interrupted, the series pauses and goes on when
  the camera is back. For a series that stops after a time:
  {ui:The time keeps running while the series is paused, so the series ends on time.}
- **{ui:Start}** is not available while [Astro](topic:astro) is on, or while the
  self-timer or a burst runs.
- To follow the series from the Lock Screen, see
  [Follow or stop a series from the Lock Screen](topic:live-activity).
