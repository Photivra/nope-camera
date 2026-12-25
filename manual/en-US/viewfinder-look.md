---
id: viewfinder-look
title: Viewfinder Look
summary: See Log video with normal contrast or through your own color table, without changing the recording.
kind: task
keywords: LUT, table, cube, DaVinci Resolve, Log, Apple Log, Rec. 709, contrast, flat, preview, video
index: Viewfinder Look = settings.video.viewfinderLook; Normal Contrast > #normal; LUT, for Log video > #import; DaVinci Resolve tables > #import
settings: settings.video.viewfinderLook
screens: settings.video.viewfinderLook
needs: offersVideo
since: 1.3.0
related: luts-photos-video, video-settings, photo-and-video, get-cube-files
tests: NormalContrastTableTests, ViewfinderLookTests, ViewfinderTablesTests, ShapedCubeFileTests
---

Log video looks flat until it is edited. Viewfinder Look can show it with normal contrast on the
camera. {ui:This changes only what the camera shows while it records Log. The recording stays as the camera made it.}

## Normal Contrast {#normal}

1. In [Video](settings:settings.video), choose a Log format.
2. Open [Viewfinder Look](settings:settings.video.viewfinderLook) and tap **{ui:Normal Contrast}**, or
   **{ui:As Recorded}** for the flat picture.

{ui:Normal Contrast shows Apple Log as Rec. 709 video, through a table made from ACES 2.0. It is an approximation: an editor may show the video differently.}

## Use your own table {#import}

1. In [Viewfinder Look](settings:settings.video.viewfinderLook), tap **{ui:Import .cube Tables}**.
2. Pick one or more files.
3. Tap a table to use it.

Tables (LUTs) for DaVinci Resolve work too. Choose one made for the Log format you record, with
Rec. 709 output: the file doesn't say, so the app can't check it. Swipe a table left to rename or delete it. They have their own list, apart from the [LUTs for photos and other video](topic:luts-photos-video).

## While you record {#record}

The picture says that it is a preview and is not recorded. **{ui:Red Viewfinder}** replaces it while
it is on.
