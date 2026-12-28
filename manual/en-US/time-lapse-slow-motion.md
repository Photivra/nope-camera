---
id: time-lapse-slow-motion
title: Time-lapse and slow motion
summary: Record a video that plays faster than life, or one with enough frames to slow down.
kind: task
keywords: time-lapse, timelapse, slow motion, slo-mo, 120 fps, 240 fps, high frame rate, interval, playback, speed up, slow down, flicker
index: Time-lapse, video = settings.video.timeLapse; Interval, time-lapse > #time-lapse; Playback, time-lapse > #time-lapse; Slow motion > #slow-motion; Slow Motion Playback > #slow-motion = settings.video.slowMotionPlayback; Flicker in a time-lapse > #flicker
settings: settings.video.timeLapse, settings.video.slowMotionPlayback
screens: settings.video.timeLapse
needs: offersVideo
since: 1.3.0
related: lock-exposure-white-balance, video-settings, interval, photo-and-video, manual-controls
tests: TimeLapseTests, TimeLapseWriterTests, VideoPlanTests, VideoControlsTests
---

## Record a time-lapse {#time-lapse}

1. Open [Time-lapse](settings:settings.video.timeLapse) in Settings and turn it on.
2. Choose the **{ui:Time-lapse: Interval}**, the time between two frames, and the
   **{ui:Time-lapse: Playback}**, the frames that play each second.
3. In Video, press the record button, which now shows a small clock. The line on the camera then says
   “Time-lapse”.
4. Press it again to stop.

One frame every 2 seconds, played at 30 frames a second, turns one minute into one second.

**{ui:Time-lapse interval: Automatic}**: {ui:Spaces the frames by how long you record. A recording longer than 10 minutes plays for 20 to 50 seconds.}

- A time-lapse records no sound, and doesn't use the microphone.
- Keep Photivra Nope Camera open. The screen stays on and dims. Leaving the app ends the time-lapse,
  and what was recorded is saved.
- For separate photos instead of a video, use [Interval](topic:interval).

## Avoid flicker {#flicker}

In full auto the exposure follows the light, and a time-lapse can flicker. Turn on
[Manual Controls](topic:manual-controls) and set ISO, shutter and white balance, or use
[the recording lock](topic:lock-exposure-white-balance). While locked, a sunset goes dark.

## Record for slow motion {#slow-motion}

In [Format](settings:settings.video.format) in Settings, choose a **{ui:Frame Rate}** of 120 or 240 fps. It
is listed where the lens has it in your format, often at a smaller [size](topic:video-size).

The file keeps every frame: slow it down in a video editor. Each gets less light than at 30 fps.

**{ui:Slow Motion Playback}**: {ui:For videos above 60 fps. Tells other apps how to play them. Not every app follows it.}
**{ui:At the Rate Recorded}** is full speed.
