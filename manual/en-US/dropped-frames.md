---
id: dropped-frames
title: A video has dropped frames
summary: What it means when a saved video is missing frames, why it happens, and what to try before you record again.
kind: problem
keywords: dropped frames, missing frames, skipped, stutter, jump, choppy, jerky, heat, slow drive, cable, USB-C, USB 2
index: Dropped frames; Video Saved With Dropped Frames; Missing Frames, of a video > #count; Cable, for a drive > #cable
needs: offersVideo
since: 1.3.0
related: video-not-saved, whats-in-this-video, record-to-a-drive, video-settings
tests: MovieFrameTimesTests, VideoControlsTests, VideoFactsTests
---

**{ui:Video Saved With Dropped Frames}** means that the video is saved, but frames are missing from it.
Movement can look like it jumps there.

## Why it happens {#why}

The device couldn't keep up while it recorded. It may have been hot, the drive too slow, or the
format too much data at that size and frame rate.

## What to try {#try}

- Let the device cool before you record again.
- Choose a lower **{ui:Frame Rate}** or an HEVC format in
  [Format](settings:settings.video.format).
- With a [drive](topic:record-to-a-drive), use a faster one, or record to this device.
- Record without a [LUT](topic:luts-photos-video#video), or without the unmodified video beside it.

## The drive's cable {#cable}

Use the cable that came with the drive, or one made for fast data. Some USB-C cables only charge or
are slow (USB 2, at most 60 MB a second), and 4K ProRes 422 HQ at 30 fps needs about 110 MB a second.
With a slow cable, a video can lose frames and takes longer to save.

## How they are counted {#count}

After a recording, the app looks for gaps in the times of the video's frames. A time-lapse is judged
by its interval instead.

[What's in This Video](topic:whats-in-this-video) shows the number as **{ui:Missing Frames}**.
Frames lost before the first or after the last can't be counted. When the app finds no gap, or
can't tell, it says nothing.
