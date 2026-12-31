---
id: photo-and-video
title: Photo and Video
summary: Change the camera between photos and video, record, and choose which of the two it offers.
kind: task
keywords: video, record, recording, movie, film, switch, mode, photo only, video only, REC, microphone, sound
index: Photo and Video; Camera Modes = settings.cameraModes; Video, recording > #record; Record a video > #record; Photo Only > #choose; Video Only > #choose
settings: settings.cameraModes
screens: settings.cameraModes
since: 1.3.0
claims: C9
related: pause-recording, video-settings, video-histogram-readout, video-sound, watch-video, siri-video, sign-each-photo, shooting-modes, take-a-photo, camera-screen, video-not-saved
tests: VideoModelTests, VideoControlsTests, VideoUITests
---

On a device that can record video, the round button at the end of the lens row changes the camera.
It is named for what it does: **{ui:Switch to Video}** or **{ui:Switch to Photo}**.

## Record {#record}

1. Tap **{ui:Switch to Video}**. The first time, iOS asks to use the microphone. If you say no,
   videos have no sound. See [Sound in videos](topic:video-sound).
2. Read the format at the top: it says what is recorded. Tap it to change it.
3. Press the shutter to start, and again to stop.

Right after you change a setting, the shutter can show a spinner first: the recording starts by itself.

While it records, a red dot, "{ui:REC}" and the time show, in a red frame.
The lens and the mode can't change. You can [pause](topic:pause-recording). Leaving the app stops the recording and saves
it.

After a recording, the shutter shows a spinner until the video is saved. With
[Sign Each File](topic:sign-each-photo) on, it is signed first. Signing needs as much free storage again as the video. Without it, the video is saved
unsigned and the camera says so.

## Choose what the camera offers {#choose}

In Settings, under Camera, tap [Camera Modes](settings:settings.cameraModes) and choose
**{ui:Photo and Video}**, **{ui:Photo Only}** or **{ui:Video Only}**. With one of them only, the
button is not shown.

## Good to know {#notes}

- While the camera offers both, Manual Controls reads "A" (Auto) or "M" (Manual) where space is
  tight.
- The [Apple Watch](topic:watch-video) and [Siri](topic:siri-video) can start and stop a
  recording too.
- For a delay, see [Self-timer](topic:self-timer#video). Other shooting modes are for
  photos.
