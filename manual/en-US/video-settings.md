---
id: video-settings
title: Video Settings
summary: Choose the format, frame rate, stabilization and sound of your videos.
kind: task
keywords: video, format, codec, Apple Log, ProRes, ProRes RAW, HEVC, resolution, 4K, 1080p, open gate, frame rate, fps, 23.98, 23.976, 29.97, 59.94, broadcast, stabilization, sound, red frame, time left, data rate, bitrate, file size
index: Video settings = settings.video; Format, video > #format = settings.video.format; Frame Rate > #format = settings.video.frameRate; Stabilization > #stabilization = settings.video.stabilization; Sound in videos > #sound = settings.video.sound; Red Frame While Recording > #screen = settings.video.redFrame; Theme Color for Recording > #screen = settings.video.themeColor; Time left, video > #line
settings: settings.video, settings.video.format, settings.video.frameRate, settings.video.sound, settings.video.redFrame, settings.video.themeColor
screens: settings.video, settings.video.format
claims: C34
needs: offersVideo
since: 1.3.0
related: video-formats, video-size, video-stabilization, smooth-autofocus, lock-exposure-white-balance, luts-photos-video, finish-saving-while-locked, normal-contrast-lut, frame-guides-false-color, time-lapse-slow-motion, photo-while-recording, photo-and-video, video-sound, uncompressed-sound, record-to-a-drive, timecode-clip-names, watch-haptics, shooting-modes, presets
tests: VideoSettingsRowsTests, VideoChoicesTests, VideoControlsTests, VideoUITests
---

Under Video, Settings lists [Format](settings:settings.video.format) and
[Save To](topic:record-to-a-drive). **{ui:All Video Settings}** opens the
[Video](settings:settings.video) page with every other choice.

## The line on the camera {#line}

In Video, the format is named at the top. The line beside the sound meter says size, frame
rate and about how much time is left. Tap either to choose another format.

## Format and frame rate {#format}

1. Open [Format](settings:settings.video.format).
2. At the top, choose **{ui:Frame Rate}**.
3. Tap a format. The checkmark marks it.

- [Video Formats](topic:video-formats): the groups, and how large their files are.
- **{ui:HEVC · Processed}** is ordinary video, on every lens: {ui:The least processed standard video this device records.}
- [Video Size](topic:video-size): always the largest.
- 23.98, 29.97 and 59.94 fps are television's rates.
- A dimmed format can be recorded only to an [external drive](topic:record-to-a-drive).
- A lens without your format uses another; the camera says which.
- [Time-lapse and slow motion](topic:time-lapse-slow-motion).
- [Lock exposure and white balance](topic:lock-exposure-white-balance).
- [Photo while recording](topic:photo-while-recording).
- **{ui:What Video Formats Still Process}** is a section of [Honesty](topic:honesty-screen).

## Stabilization {#stabilization}

{ui:Crops and steadies each frame. This is processing.} Off by default. You choose the level:
[More](topic:video-stabilization).
[Low Light Noise Reduction](topic:low-light-noise-reduction) is off by default too.

## Sound {#sound}

**{ui:Video: Sound}**, [Microphone](topic:video-sound),
[Uncompressed Sound](topic:uncompressed-sound), [iOS Sound Processing](topic:ios-sound-processing) and
[Headphone Monitoring](topic:headphone-monitoring).

## On the screen only {#screen}

[Frame Guides and False Color](topic:frame-guides-false-color).

Under **{ui:Signs and hints}**:

**{ui:Red Frame While Recording}**: {ui:Shows a red frame around the picture while recording, so you can see it from a distance.}

[Theme Color for Recording](settings:settings.video.themeColor) replaces the red with your [theme](topic:appearance)'s color.

{ui:These change what you see. They are never recorded.}
