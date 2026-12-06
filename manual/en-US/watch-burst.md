---
id: watch-burst
title: Start a burst from your Apple Watch
summary: When the camera on your iPhone is in Burst, the watch's button starts a burst, and Stop on the watch ends it.
kind: task
keywords: burst, watch, continuous, stop, remote, sequence, rapid
index: Start Burst, on Apple Watch > #start; Stop, on Apple Watch = watch.stopBurst; Burst, from Apple Watch; Last Burst, on Apple Watch > #after
controls: watch.stopBurst
platforms: watch, iphone
since: 1.1.0
related: burst, watch-remote, watch-status
tests: WatchBurstUITests, WatchBurstTests, WatchTests
---

The watch starts and stops the burst; the camera on your iPhone takes and saves the photos.

## Start a burst {#start}

1. On your iPhone, choose **{ui:Burst}** in the drive strip.
2. On the watch, wait for **{ui:watch:Burst ready}**.
3. Tap **{ui:watch:Start Burst}**. The iPhone takes photos until you stop it, and the watch
   shows the iPhone's count.
4. Tap **{ui:watch:Stop}**. The burst ends after the photo being taken.

Stop on the iPhone, its shutter and a volume button end the burst too.

## With a delay {#delay}

With a **{ui:watch:Delay}** set on the watch, the line under the button says how long the
iPhone counts down before the burst. **{ui:watch:Cancel Timer}** stops the countdown.

## After the burst {#after}

While the iPhone saves, the watch says how many photos it is saving. Then the mark at the
bottom shows how long ago, with the number of photos where it fits. Tap it to see **{ui:watch:Last Burst}**:
the photos saved, the time from the first to the last and the photos per second, with
**{ui:watch:Photos saved and signed}** or **{ui:watch:Photos saved, not all signed}**.

## Good to know {#notes}

- If the watch goes out of reach of the iPhone during a burst, it says
  {ui:watch:The burst ends on your phone if the watch stays out of reach.} After a short wait
  the iPhone ends the burst as Stop does, and **{ui:watch:Last Burst}** says
  {ui:watch:The burst ended because the watch lost its connection.}
- The usual limits of a burst apply. See [Burst](topic:burst).
