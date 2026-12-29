---
id: video-formats
title: Video Formats
summary: The formats a video can be recorded in, how they are grouped, and how large their files are.
kind: reference
keywords: video format, codec, ProRes, ProRes 422 HQ, ProRes 422, ProRes 422 LT, ProRes RAW, ProRes RAW HQ, Apple Log, Apple Log 2, HEVC, file size, data rate, bitrate, quality, default, proxy
index: Formats, video; ProRes; Apple Log; HEVC; File size, video
needs: offersVideo
since: 1.3.0
related: video-settings, video-size, luts-photos-video, record-to-a-drive, honesty-screen
tests: VideoFormatTests, VideoChoicesTests, VideoSettingsRowsTests, VideoCatalogTests
---

[Format](settings:settings.video.format) lists the formats your iPhone and lens record, in groups.

## The groups {#groups}

- **{ui:ProRes RAW}:** {ui:The sensor's data, for an editor to develop. Very large files.}
- **{ui:Apple Log 2}** and **{ui:Apple Log}:** {ui:For color grading. ProRes 422 HQ keeps the most detail. Each one after it makes smaller files and keeps less.}
- **{ui:Standard Video · Processed}:** {ui:The least processed standard video this device records.}
  {ui:HEVC · Processed} is on every lens.

In each group, the first format keeps the most detail and makes the largest files.

ProRes RAW opens only in editors that develop it. On Windows, they need Apple's ProRes RAW for
Windows. AirDrop sends a ProRes video unchanged only to a device that supports ProRes; others get
HEVC or H.264.

## File sizes {#sizes}

The line under a format says about how large its files are with your other choices. In 4K at 30 fps,
a minute takes about:

- ProRes 422 HQ: 6.6 GB
- ProRes 422: 4.4 GB
- ProRes 422 LT: 3.1 GB
- HEVC: 750 MB

## What the camera uses {#default}

- Before you choose a format, the camera uses the highest quality the lens records to where your
  videos go. A format that can't record 4K there is passed over if another can.
- A dimmed format can be recorded only to an [external drive](topic:record-to-a-drive).
- A format the camera turns out not to record leaves the list, and the nearest one is used. The
  camera says which.
- Apple Log and ProRes RAW never get a [LUT](topic:luts-photos-video).
