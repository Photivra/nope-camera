---
id: photo-while-recording
title: Take a photo while recording
summary: Take a photo during a video without stopping it, and choose what it is saved as.
kind: task
keywords: photo, still, snapshot, picture, during video, while recording, RAW, HEIF, photo button
index: Still photo during a video; Photo While Recording = settings.video.photoWhileRecording
settings: settings.video.photoWhileRecording
needs: offersVideo
since: 1.3.0
related: photo-and-video, video-settings, take-a-photo, shoot-raw
tests: PhotoWhileRecordingTests, VideoPhotoTests, VideoControlsTests
---

1. In [Video](topic:photo-and-video), press the shutter to record.
2. Tap **{ui:Take Photo}**, the button with a camera in the place of Last Photo. The recording goes on.

The photo is saved to Photos like any other, with the details and copies you chose. The line
on the camera says the photo's format while you record.

## Choose the format {#format}

Open [Photo While Recording](settings:settings.video.photoWhileRecording) in Settings.

- **{ui:RAW When Available}** takes a RAW photo. Where the camera allows none during a recording, it takes a HEIF photo.
- **HEIF** always takes a HEIF photo.
- **{ui:Photo While Recording: Off}** takes the button away.

## Good to know {#notes}

- There is no button when the camera can't take a photo beside the video, for example in Apple Log 2,
  or when [the camera](topic:photo-and-video#choose) is set to **{ui:Video Only}**.
- The flash doesn't fire during a recording. The [light](topic:flash-and-light) can stay on.
- A photo can be smaller than one taken in Photo, because the camera runs in the video's format.
- The microphone can pick up the shutter sound. You can turn
  [Shutter Sound](topic:shutter-sound) off where iOS allows it.
