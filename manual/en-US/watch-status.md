---
id: watch-status
title: When the watch can't reach the camera
summary: What each status on the watch means, and what to do so the watch can take photos with your iPhone again.
kind: problem
keywords: watch, can't reach, unreachable, unavailable, update, status, warning, no photo, out of reach
index: Can't reach your phone > #states; Camera not available, on Apple Watch > #states; Update the app on your phone and watch > #states; Status, on Apple Watch = watch.status; Watch screen = watch.screen; No photo taken, on Apple Watch > #results
controls: watch.status, watch.screen
platforms: watch, iphone
since: 1.1.0
related: watch-remote, camera-access, devices
tests: WatchStatusUITests, WatchRetryTests, WatchTests
---

The line at the top of the watch's screen says what the camera on your iPhone is doing. When
the watch can't take a photo, the line has a warning triangle, the button is drawn as an
outline, and a line under the button says what to do.

## While the watch looks for the iPhone {#looking}

**{ui:watch:Connecting…}** shows while the watch reaches your iPhone. While the watch app is
open, it keeps asking by itself.

## What each warning means {#states}

- **{ui:watch:Can't reach your phone}**: {ui:watch:Unlock it and open the app.} Keep the
  iPhone near your watch.
- **{ui:watch:Camera not available}**: {ui:watch:Open the app on your phone.}
- **{ui:watch:Camera access needed}**: {ui:watch:Open the app on your phone to allow it.}
- **{ui:watch:Camera access is off}**: {ui:watch:Turn it on in your phone's Settings app.}
  See [The camera asks for access](topic:camera-access).
- **{ui:watch:No camera to use}**: {ui:watch:Your phone has no camera the app can use.}
- **{ui:watch:Update the app on your phone and watch}**: the two apps are different versions.

## Results that need a look at the iPhone {#results}

- {ui:watch:The camera was busy. No photo taken.} The iPhone was taking a photo, counting
  down or in a burst.
- {ui:watch:No photo taken.} The camera wasn't available, or was no longer in Burst.
- {ui:watch:Can't confirm the photo. Check your phone.} The iPhone stopped waiting before the
  photo was saved. Its screen shows whether it was.
- {ui:watch:Not saved. Your phone shows why.} See
  [A photo was not saved](topic:photo-not-saved).
- The photos saved of those planned, then
  {ui:watch:Your iPhone shows why the others weren't.}
