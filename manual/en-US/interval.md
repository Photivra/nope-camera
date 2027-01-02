---
id: interval
title: Interval
summary: Take a photo every so often, for a number of photos or for a set time, until the series ends or you stop it.
kind: task
keywords: interval, intervalometer, time-lapse, timelapse, series, every few seconds, unattended, start delay, missed
index: Interval = drive.interval; Interval Shooting = camera.interval; Start Delay, in Interval > #set; Stop After > #set; During the Series > #options; Missed photos > #options; Time-lapse (see); Intervalometer (see)
screens: sheet.interval
controls: camera.interval, drive.interval
since: 1.0.0
related: live-activity, astro, keep-screen-on, time-lapse-slow-motion
tests: RememberedIntervalTests, IntervalScheduleTests, IntervalTimeTests, IntervalPauseTests, IntervalOptionsTests, IntervalScheduleUITests, IntervalTimeUITests, IntervalOptionsUITests, DriveCardsUITests
---

{ui:Each photo is separate. Nothing is combined. Keep Photivra Nope Camera open while the series runs.}

## Set up the series {#set}

1. In the row above the shutter, tap **{ui:Drive strip: Interval}**, then tap it again.
   **{ui:Interval Shooting}** opens.
2. Choose the **{ui:Interval}**.
3. In **{ui:Stop After}**, choose **{ui:Number of Photos}** or **{ui:Time}**.
4. For a countdown, choose a **{ui:Interval: Start Delay}** of {fact:selfTimer.delays}. It counts
   again when a paused series continues.
5. Tap **{ui:Start}**, or tap **{ui:Done}** and press the shutter.

Choose {fact:interval.photoRange}. The first is {fact:interval.default}; later ones
start from the last, across relaunches. **{ui:Show Estimate}** shows time or photos, and storage,
above **{ui:Start}**.

## During the series {#options}

- **{ui:Stop When Battery Is Low}**, off at first: stops at low battery unless charging.
- **{ui:Check Storage Before Each Photo}**, on at first: stops before a photo that might not fit.
- **{ui:Retake Interrupted Photos}**, on at first. Off, a photo cut short by a call or leaving the
  app counts as missed.

The card and the [Live Activity](topic:live-activity) count missed photos and say if battery or
storage ended it.

## Stop the series {#stop}

Press the shutter, or tap **{ui:Stop}**. Photos taken are kept.

## Good to know {#notes}

- Leaving the app pauses the series. With **{ui:Time}**: {ui:The time keeps running while the series is paused, so the series ends on time.}
- The battery and storage switches and the estimate aren't in the Lock Screen camera.
- For [Astro](topic:astro), turn on **{ui:Astro}** at the top.
