---
id: watch-video
title: Record a video from your Apple Watch
summary: When the camera on your iPhone is in Video, the watch starts and stops the recording and shows how long it runs.
kind: task
keywords: watch, video, record, recording, remote, REC, stop, red screen, time-lapse, haptics
index: Start Recording, on Apple Watch > #start; Stop, recording on Apple Watch = watch.stopRecording; REC, on Apple Watch > #recording = watch.recording; Video, from Apple Watch; Start Time-lapse, on Apple Watch > #start
controls: watch.stopRecording, watch.recording
platforms: watch, iphone
since: 1.3.0
related: watch-remote, photo-and-video, watch-haptics, watch-status
tests: WatchVideoUITests, WatchVideoTests
---

The watch starts and stops the recording; the camera on your iPhone records and saves the video.

## Start a recording {#start}

1. On your iPhone, change the camera to [Video](topic:photo-and-video).
2. On the watch, wait for **{ui:watch:Camera ready · Video}**. It says **{ui:watch:Camera ready · Video, no sound}**
   when the video will have no sound.
3. Tap **{ui:watch:Start Recording}**. With Time-lapse on, the button is **{ui:watch:Start Time-lapse}**.

With a **{ui:watch:Delay}** set on the watch, the iPhone counts down first.

## While it records {#recording}

The watch turns red and shows "{ui:watch:REC}" and the time. For a recording to an external drive it
also says **{ui:watch:Drive}**. In [Night Mode](topic:night-mode) the screen is black with red words.
With your wrist down it shows the time in minutes. While the recording is
[paused](topic:pause-recording) on the iPhone the screen is black and says "{ui:watch:PAUSED}".

Tap **{ui:watch:Stop}** to end the recording. The shutter on the iPhone ends it too.

## After it {#after}

- The mark at the bottom shows the result. Tap it for the video's length and the result in words.
- **{ui:watch:Recording stopped. Check your iPhone.}** means the recording ended by itself. The iPhone
  says why.
- **{ui:watch:Video saved, frames missing}**: see [A video has dropped frames](topic:dropped-frames).

## Good to know {#notes}

- The watch can tap your wrist when a recording starts, is saved or fails. See
  [Watch Haptics](topic:watch-haptics).
- The watch has no picture, no switch between Photo and Video, no pause button, no settings and no sound.
