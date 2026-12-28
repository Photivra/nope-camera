---
id: normal-contrast-lut
title: Normal Contrast LUT
summary: See Log video with normal contrast on the camera, without changing the recording.
kind: task
keywords: LUT, Log, Apple Log, Rec. 709, contrast, flat, preview, video, viewfinder
index: Normal Contrast LUT = settings.video.normalContrast; Log video, preview of
settings: settings.video.normalContrast
needs: offersVideo
since: 1.3.0
related: luts-photos-video, video-settings, photo-and-video
tests: NormalContrastTableTests, LogPreviewTests
---

Log video looks flat until it is edited. This LUT (a color look) comes with the app and shows Log with
normal contrast on the camera. The recording stays as the camera made it.

## Turn it on {#turn-on}

1. In Settings, under Video, choose a Log format in [Format](settings:settings.video.format).
2. In **{ui:All Video Settings}**, turn on
   [Normal Contrast LUT](settings:settings.video.normalContrast).

Manual Tools has the same switch while the camera records Log. With it off, the camera shows the flat
picture as it is recorded.

It shows Apple Log as Rec. 709 video, through a table made from ACES 2.0. It is an approximation: an
editor may show the video differently.

## While you record {#record}

The switch changes only what the camera shows, not the video. **{ui:Red Viewfinder}** replaces it
while it is on.
