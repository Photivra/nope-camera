---
id: watch-remote
title: Take a photo from your Apple Watch
summary: Use your watch as a remote shutter for the camera on your iPhone, with a delay if you want one.
kind: task
keywords: watch, remote, shutter, trigger, tripod, group photo, delay, timer
index: Apple Watch; Remote shutter; Delay, on Apple Watch = watch.delay; Take Photo, on Apple Watch = watch.shutter; Cancel Timer, on Apple Watch = watch.cancelTimer; Last result, on Apple Watch > #result = watch.result; Last Photo, on Apple Watch > #result = watch.sheetTitle; Age of the last photo, on Apple Watch > #result = watch.sheetAge; Result, of the last photo on Apple Watch > #result = watch.sheetResult
controls: watch.shutter, watch.cancelTimer, watch.delay, watch.result, watch.sheetTitle, watch.sheetAge, watch.sheetResult
platforms: watch, iphone
since: 1.0.0
related: take-a-photo, self-timer, devices
tests: WatchTests, NopeWatchUITests, WatchScreensUITests, WatchStatusUITests
---

The watch app is a remote shutter. It takes no photos itself: the photo is taken by
the camera on your iPhone and saved there.

## Before you start {#before}

- Open the camera on your iPhone.
- Keep the iPhone unlocked and near your watch.

## Take a photo {#take}

1. Open the app on your watch. Wait for **{ui:watch:Camera ready}**.

   ![The watch app. The status reads Camera ready, above the Take Photo button.](shot:watch-ready)
   The watch when the camera is ready.

2. Tap **{ui:watch:Take Photo}**.
3. Look at the mark at the bottom of the watch's screen. It shows whether the photo
   was saved, and how long ago.

## The last result {#result}

The mark at the bottom shows the last result: a seal for **{ui:watch:Saved and signed}**, and
a warning triangle for a result that needs a look at the iPhone. Tap it to see
**{ui:watch:Last Photo}**: how long ago, the result in words, and after
**{ui:watch:Saved, not signed}**, the reason the iPhone reported. The mark goes after
{fact:watch.resultShownFor}, and when the watch app starts again.

## Use a delay {#delay}

1. Tap **{ui:watch:Delay}** and choose a time.
2. Tap **{ui:watch:Take Photo}**. The iPhone counts down and takes the photo.
3. To stop the countdown, tap **{ui:watch:Cancel Timer}**.

Delay is at the bottom of the screen, beside the last result.

## Good to know {#notes}

- The watch has no picture of what the camera sees. Frame the photo on the iPhone
  first.
- If the watch says it can't reach your phone, see
  [When the watch can't reach the camera](topic:watch-status).
- When the iPhone's camera is in Burst, the button is **{ui:watch:Start Burst}**. See
  [Start a burst from your Apple Watch](topic:watch-burst).
