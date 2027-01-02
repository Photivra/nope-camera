---
id: whats-in-this-video
title: What's in This Video
summary: See what the file of a video you just recorded holds: picture, sound, lens, details kept and left out, signature, timecode and every tag.
kind: reference
keywords: video details, metadata, tags, info, file info, resolution, frame rate, timecode, sound, read back, inspect
index: What's in This Video; Video Details; Every Tag, of a video > #every-tag; Timing, of a video > #sections
screens: sheet.videoDetails, screen.everyVideoTag
since: 1.3.0
claims: C6, C9, C10
related: last-photo, whats-in-this-photo, video-settings, details-in-each-photo, sign-each-photo
tests: VideoFactsTests, VideoDetailsTests
---

What's in This Video lists what the app read back from a video's file before it was saved.
{ui:Only for videos recorded since Photivra Nope Camera opened: the app can't read your photo library, and these details aren't stored.}

## Where it is {#where}

- In the [Last Photo viewer](topic:last-photo): tap **{ui:Video Details}**.

## What it shows {#sections}

- **{ui:Video details: Picture}** and **{ui:Video: Sound}**: the size, the frame rate,
  [missing frames](topic:dropped-frames) if the app found any, the format of the sound, its channels and the kind of microphone. {ui:Only the kind of microphone is shown here. Its name isn't written into the video.}
- **{ui:Lens and Camera}** and **{ui:Video details: File}**: the names in the file, its size and
  where it was saved.
- **{ui:Processing}**: what the camera did to the picture, and whether the app applied a
  [LUT](topic:luts-photos-video#video).
- **{ui:Details in This Video}**: which optional details the file holds, and which were left out.
  To see the hidden location, tap **{ui:Show Value}**.
- **{ui:Content Credentials}**: whether the video is signed. See
  [Sign Each File](topic:sign-each-photo).
- **{ui:Video details: Timing}**: when the recording started and stopped, whether it was
  [paused](topic:pause-recording), and its timecode.

## Every Tag {#every-tag}

The metadata, the tracks, the parts of the file and the signature, by their names in the file.
Tap **{ui:Show Hidden Values}** to see a hidden location.

## Good to know {#notes}

- {ui:To change what the next videos hold, open Details in Each File in Settings. The file of this video stays as it is.}
  See [Choose the details in each file](topic:details-in-each-photo).
