---
id: lock-exposure-white-balance
title: Lock exposure and white balance
summary: Keep the brightness and color of a video from changing while you record.
kind: task
keywords: video, lock, AE lock, AWB, AEL, hold, held, constant, exposure changes, color shift, flicker, padlock
index: Lock Exposure and White Balance = settings.video.lockExposureAndWhiteBalance; Exposure, locked in videos; White balance, locked in videos; Lock, on manual controls while recording > #held; Lock When Recording
settings: settings.video.lockExposureAndWhiteBalance
needs: offersVideo
since: 1.3.0
related: video-settings, manual-controls, time-lapse-slow-motion, manual-tools
tests: RecordingLockTests, VideoPillTests, VideoReadoutTests
---

In full auto, a video gets brighter or darker, and its color changes, as the camera follows the light.
This setting stops that for each recording.

1. Open [Lock Exposure and White Balance](settings:settings.video.lockExposureAndWhiteBalance) in
   Settings and turn it on.
2. In Video, point the camera at your subject and wait until the picture looks right.
3. Press the record button.

{ui:When a recording starts, the camera keeps its exposure and white balance until the recording stops. Focus still changes.}

The setting is off until you turn it on. While it is on, the camera shows **{ui:Lock When Recording}**.
Changing it during a recording counts for the next one.

## What is held {#held}

- Only what the camera set by itself. What you set or locked in
  [Manual Controls](topic:manual-controls) stays yours, and you can change it while you record.
- While you record, a lock stands before each held value in Manual Controls.
- In full auto, exposure compensation still makes the video brighter or darker.
- A large change of light is not followed. In a long [time-lapse](topic:time-lapse-slow-motion) of a
  sunset, the video goes dark.
