---
id: pause-recording
title: Pause a recording
summary: Pause while recording a video and go on in the same file, without a gap in the picture or the sound.
kind: task
keywords: pause, resume, paused, video, recording, break, continue, one file, join
index: Pause Recording; Resume Recording; PAUSED, while recording
needs: offersVideo
since: 1.3.0
claims: C9
related: photo-and-video, timecode-clip-names, photo-while-recording, video-not-saved
tests: RecordingPauseTests, VideoControlsTests
---

1. While [Video](topic:photo-and-video) records, tap **{ui:Pause Recording}**, the round button beside the
   shutter. It is dimmed until a recording runs. The camera says "{ui:PAUSED}", the time stands still and the red frame goes away.
2. Tap the button again, now **{ui:Resume Recording}**.

The recording goes on in the same video, with no gap where you paused.

## Good to know {#notes}

- The shutter stops and saves the video, also while it is paused.
- After {fact:recording.pauseLimit} paused, the recording stops and is saved.
- While paused you can take a photo and change the manual controls, but not the lens.
- The [timecode](topic:timecode-clip-names) goes on without a jump. **{ui:Time of Day}** then runs behind
  the clock by the length of the pause.
- [What's in This Video](topic:whats-in-this-video) says that the video was paused, and so does the signature
  of a [signed](topic:sign-each-photo) one.
- A time-lapse can't be paused. The Apple Watch shows a pause, but has no button for it.
