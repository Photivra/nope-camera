---
id: video-histogram-readout
title: Histogram and Readout in Videos
summary: What the histogram measures in Video, what the readout adds, and the pills on the status line.
kind: reference
keywords: histogram, video, log, shutter angle, readout, timecode, frame rate, status line, pills, clipping
index: Histogram, in Video > #histogram; Shutter angle > #readout; Show Shutter Angle > #readout = settings.video.showShutterAngle; Status line, in Video > #status
settings: settings.video.showShutterAngle
needs: offersVideo
since: 1.3.0
related: histogram-and-readout, manual-controls, photo-and-video, video-settings, camera-screen
tests: VideoReadingsTests, VideoReadoutTests, VideoPillTests
---

The [histogram and the Live Camera Readout](topic:histogram-and-readout) work in Video too. You can
turn them on and off while you record.

## Histogram {#histogram}

For Apple Log, the graph measures the picture as it is recorded, and says
**{ui:Log signal}** under it. Normal Contrast LUT doesn't change it. For other formats it says
**{ui:Preview}**.

## Live Camera Readout {#readout}

It names the format of the video. With Show Timecode on, it also shows the timecode while you record.

With [Show Shutter Angle](settings:settings.video.showShutterAngle) on, it adds the shutter's angle at
the video's frame rate: 1/60 s at 30 frames a second is 180°. [Manual Controls](topic:manual-controls)
then show the angle too: beside **A** or **M** on the **{ui:Shutter}** readout, rounded to a whole
degree from 10° up, and beside the value on its dial. The switch is off until you turn it on.

## The status line {#status}

It starts with the short name of the video's format; tap it to choose another. After it comes a pill
for each Video setting that isn't at its default. Tap a pill to change or reset it. While you
record, a pill that can't change is dimmed. Size, frame rate and Stabilization have no pill: the
line above the record button says them.
