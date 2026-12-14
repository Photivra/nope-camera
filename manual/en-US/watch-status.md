---
id: watch-status
title: When the watch can't reach the camera
summary: What each status on the watch means, and what to do so the watch can take photos with your iPhone again.
kind: problem
keywords: watch, can't reach, unreachable, unavailable, update, status, warning, no photo, out of reach
index: Can't reach your phone > #states; Camera not available, on Apple Watch > #states; Update the app on your phone and watch > #states; Status, on Apple Watch = watch.status; Watch screen = watch.screen; Try Again, on Apple Watch > #looking = watch.tryAgain; Can't reach your iPhone > #looking; No photo taken, on Apple Watch > #results; Photos saved, some of several, on Apple Watch > #results
controls: watch.status, watch.screen, watch.tryAgain
platforms: watch, iphone
since: 1.1.0
related: watch-remote, camera-access, devices
tests: WatchStatusUITests, WatchRetryTests, WatchTests, WatchRowUITests
---

The line at the top of the watch says what your iPhone's camera is doing. When the watch
can't take a photo, the line has a warning triangle, the button is an outline, and a line
under it says what to do.

## While the watch looks for the iPhone {#looking}

**{ui:watch:Connecting…}** shows while the watch reaches your iPhone. With no answer for
about 30 seconds, **{ui:watch:Try Again}** shows: tap it to ask again. It also asks
when the iPhone is in reach or the app opens.

## What each warning means {#states}

- **{ui:watch:Can't reach your phone}**: {ui:watch:Unlock it and open the app.} Keep the
  iPhone near your watch.
- **{ui:watch:Camera not available}**: {ui:watch:Open the app on your phone.}
- **{ui:watch:Camera access needed}**: {ui:watch:Open the app on your phone to allow it.}
- **{ui:watch:Camera access is off}**: {ui:watch:Turn it on in your phone's Settings app.}
  See [The camera asks for access](topic:camera-access).
- **{ui:watch:No camera to use}**: {ui:watch:Your phone has no camera the app can use.}
- **{ui:watch:Update the app on your phone and watch}**: the two apps' versions differ.

## Results that need a look at the iPhone {#results}

- {ui:watch:The camera was busy. No photo taken.} The iPhone was busy with a photo, a
  countdown or a burst.
- {ui:watch:No photo taken.} The camera wasn't available, or was no longer in Burst.
- {ui:watch:Can't confirm the photo. Check your phone.} The iPhone's screen shows
  whether it was saved.
- {ui:watch:Not saved. Your phone shows why.} See
  [A photo was not saved](topic:photo-not-saved).
- How many photos were saved, then
  {ui:watch:Your iPhone shows why the others weren't.}
