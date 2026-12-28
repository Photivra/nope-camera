---
id: video-settings
title: Video Settings
summary: Choose the format, size, frame rate, stabilization and sound of your videos.
kind: task
keywords: video, format, codec, Apple Log, ProRes, ProRes RAW, HEVC, resolution, 4K, 1080p, open gate, frame rate, fps, 23.98, 23.976, 29.97, 59.94, broadcast, stabilization, sound, red frame, time left, data rate, bitrate, file size
index: Video settings = settings.video; Format, video > #format = settings.video.format; Resolution, video > #format = settings.video.resolution; Frame Rate > #format = settings.video.frameRate; Stabilization > #stabilization = settings.video.stabilization; Sound in videos > #sound = settings.video.sound; Red Frame While Recording > #screen = settings.video.redFrame; Theme Color for Recording > #screen = settings.video.themeColor; Time left, video > #line
settings: settings.video, settings.video.format, settings.video.resolution, settings.video.frameRate, settings.video.sound, settings.video.redFrame, settings.video.themeColor
screens: settings.video, settings.video.format
needs: offersVideo
since: 1.3.0
related: video-stabilization, smooth-autofocus, lock-exposure-white-balance, luts-photos-video, finish-saving-while-locked, normal-contrast-lut, frame-guides-false-color, time-lapse-slow-motion, photo-while-recording, photo-and-video, video-sound, uncompressed-sound, record-to-a-drive, timecode-clip-names, watch-haptics, shooting-modes, presets
tests: VideoSettingsRowsTests, VideoChoicesTests, VideoControlsTests, VideoUITests
---

Under Video, Settings lists [Format](settings:settings.video.format) and
[Record To](topic:record-to-a-drive). **{ui:All Video Settings}** opens the
[Video](settings:settings.video) page with every other choice.

## The line on the camera {#line}

In Video, the format is named at the top. The line under the lens row says size, frame rate
and about how much time is left. Tap either to choose another format. Held sideways, the
line's values are stacked beside the record button.

## Format, size and frame rate {#format}

1. Open [Format](settings:settings.video.format).
2. Tap one. The checkmark marks it.
3. In **{ui:All Video Settings}**, choose **{ui:Resolution}** and **{ui:Frame Rate}**.

- The line under each format says what it is for.
- **{ui:HEVC · Processed}** is ordinary video: {ui:The least processed standard video this device records.}
- HEVC takes about 750 MB a minute in 4K at 30 fps.
- 23.98, 29.97 and 59.94 fps are television's rates.
- A dimmed format can be recorded only to an [external drive](topic:record-to-a-drive).
- A lens without your format uses another; the camera says which.
- [Time-lapse and slow motion](topic:time-lapse-slow-motion).
- [Lock exposure and white balance](topic:lock-exposure-white-balance).
- [Photo while recording](topic:photo-while-recording).
- **{ui:What Video Formats Still Process}** opens [Honesty](topic:honesty-screen).

## Stabilization {#stabilization}

{ui:Crops and steadies each frame. This is processing.} Off by default. You choose the level:
[More](topic:video-stabilization).

## Sound {#sound}

**{ui:Video: Sound}**, [Microphone](topic:video-sound),
[Uncompressed Sound](topic:uncompressed-sound) and
[Headphone Monitoring](topic:headphone-monitoring).

## On the screen only {#screen}

[Frame Guides and False Color](topic:frame-guides-false-color).

**{ui:Red Frame While Recording}**: {ui:Shows a red frame around the picture while recording, so you can see it from a distance.}

[Theme Color for Recording](settings:settings.video.themeColor) replaces the red with your [theme](topic:appearance)'s color.

{ui:These change what you see. They are never recorded.}
