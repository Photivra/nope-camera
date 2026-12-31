---
id: video-size
title: Video Size
summary: Every video has the largest size the lens can record, so there is no size to choose.
kind: reference
keywords: video size, resolution, 4K, 1080p, HD, open gate, 4:3, 16:9, aspect ratio, crop, largest, maximum
index: Size, video; Resolution, video; Open gate
needs: offersVideo
since: 1.3.0
related: video-settings, frame-guides-false-color, time-lapse-slow-motion, video-stabilization, record-to-a-drive
tests: LargestSizeTests, VideoSettingsRowsTests, AppConfigurationTests
---

There is no size setting. Each video has the largest size the lens can record with your other
choices. The line on the camera says which, such as 4K.

## What the size follows {#follows}

- **The format.** Each [format](settings:settings.video.format) has its own sizes on each lens.
- **The frame rate.** A fast [frame rate](settings:settings.video.frameRate) often has a smaller
  size: 240 fps can mean 1080p.
- **Stabilization.** A [level](topic:video-stabilization) you chose is kept, in the largest size
  that has it.
- **Two files.** With a LUT and {ui:Also Save Unmodified} on, open gate records at up to
  {fact:video.twoOpenGateFilesRate}, and faster rates in 4K.
- **Where it is saved.** Some sizes can be recorded only to an
  [external drive](topic:record-to-a-drive). Without one, the next largest is used.

## Open gate {#open-gate}

On some lenses the largest size is open gate: the sensor's whole picture, about 4:3, taller than
the usual 16:9.

- Nothing is cropped off. To get 16:9, crop the video in an editor.
- [Frame guides](topic:frame-guides-false-color) show a shape such as 16:9 on the picture while
  you record, so you can frame for it.
