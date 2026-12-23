---
id: viewfinder-look
title: Viewfinder Look
summary: See Log video through your own color table on the camera, without changing the recording.
kind: task
keywords: LUT, table, cube, DaVinci Resolve, Log, Apple Log, Rec. 709, contrast, flat, preview, video
index: Viewfinder Look = settings.video.viewfinderLook; LUT, for Log video > #import; DaVinci Resolve tables > #import; Color tables, for Log video > #import
settings: settings.video.viewfinderLook
screens: settings.video.viewfinderLook
needs: offersViewfinderLook
since: 1.3.0
related: video-settings, photo-and-video, get-cube-files
tests: ViewfinderLookTests, ViewfinderTablesTests, ShapedCubeFileTests
---

Log video looks flat until it is edited. A color table, also called a LUT, can show it with normal
contrast on the camera. {ui:A table changes only what the camera shows while it records Log. The recording stays as the camera made it.}

## Import a table {#import}

1. In [Video](settings:settings.video), choose a Log format.
2. Open [Viewfinder Look](settings:settings.video.viewfinderLook) and tap **{ui:Import .cube Tables}**.
3. Pick one or more files.
4. Tap a table to use it, or **{ui:As Recorded}** for none.

Tables made for DaVinci Resolve work too, also the ones that hold two tables in one file. Choose one
made for the Log format you record, with Rec. 709 output. The file doesn't say what it was made
for, so the app can't check it. With another table the colors on the screen are wrong; the recording is not affected.

## While you record {#record}

The picture says that it is a preview, with the name of the table, and that it is not recorded.
**{ui:Red Viewfinder}** replaces the table while it is on.

## Rename or delete a table {#manage}

Swipe the table left, or touch and hold it. These tables are not picture styles: they are never used
for photos.
