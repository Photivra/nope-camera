---
id: video-not-saved
title: A recording stopped or wasn't saved
summary: What each message about a video that stopped, didn't start or wasn't saved means, and what to do about it.
kind: problem
keywords: video not saved, recording stopped, nothing recorded, storage full, too hot, drive removed, failed, error, lost video, LUT
index: Recording Stopped > #stopped; Nothing Recorded > #nothing; Video Not Saved > #lost; Video Saved Without the LUT > #lut
since: 1.3.0
claims: C6, C8
related: dropped-frames, photo-and-video, record-to-a-drive, finish-saving-while-locked, not-signed, photo-not-saved
tests: VideoControlsTests, RecordingSaverTests
---

A notice on the picture says what happened, and why under it.

## The recording stopped {#stopped}

**{ui:Recording Stopped}** means that you didn't stop it yourself:

- {ui:You left the camera. What was recorded is saved.}
- {ui:Something else used the camera. What was recorded is saved.}
- {ui:The device is too hot. What was recorded is saved. Let it cool before you record again.}
- {ui:Storage is full. What was recorded is saved. Free up space to record again.}
- {ui:The camera stopped by itself. What was recorded is saved.}
- You [paused](topic:pause-recording) it for {fact:recording.pauseLimit}.

If a drive was removed, the notice says what may be on it. See
[Record to a drive](topic:record-to-a-drive).

## The battery is low {#battery}

At {fact:warnings.recordingBattery} without charging, the camera says while it records:
{ui:Stop soon so the recording is saved.} It doesn't stop by itself.

## Nothing was recorded {#nothing}

**{ui:Nothing Recorded}**: storage or the drive is full, the drive isn't connected or allowed,
the lens can't record video, or the camera wasn't ready.

## Saved without the LUT {#lut}

**{ui:Video Saved Without the LUT}**: the video is saved as recorded.

See [LUTs for photos and video](topic:luts-photos-video#video).

## The video wasn't saved {#lost}

**{ui:Video Not Saved}**:

- {ui:Storage filled up while recording, and the video can't be played. Free up space to record.}
- {ui:The camera stopped and left no video that can be played.}
- {ui:Photivra Nope Camera couldn't confirm that the video holds only the details you chose.}
- {ui:Photos couldn't add it.}
- The app isn't allowed to add videos: allow it in [Camera access](topic:camera-access).
