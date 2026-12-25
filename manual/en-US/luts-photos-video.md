---
id: luts-photos-video
title: LUTs for photos and video
summary: Which photos and videos get a LUT, how a video gets it, and which only preview one.
kind: reference
keywords: LUT, video, photo, Log, HEVC, ProRes, preview, slow motion, time-lapse, Lock Screen, unmodified, picture style
index: Video, LUTs for > #video; Photos, LUTs for > #photos; Also Save Unmodified, video > #video = settings.video.alsoSaveUnmodified; Two lists of LUTs > #lists
settings: settings.video.alsoSaveUnmodified
since: 1.3.0
related: picture-styles, picture-style-copies, viewfinder-look, video-settings
tests: PictureStyleVideoNoteTests, ViewfinderLookTests, PhotoSaverStyleTests
---

## Photos {#photos}

- **HEIF and JPEG copies:** saved with the LUT you choose in
  [LUTs](settings:settings.pictureStyles).
- **RAW:** the RAW data is never changed. The file can hold the LUT as settings for RAW editors; see
  [A LUT in the RAW file](topic:picture-style-in-raw).
- **A photo from a lens that can't save RAW:** no LUT.
- **Lock Screen camera:** no LUT.

## Video {#video}

- **{ui:HEVC · Processed}**, slow motion and time-lapse included: gets the same LUT as photos,
  whatever photo formats you save.
- **Apple Log and ProRes RAW:** never get a LUT. [Viewfinder Look](topic:viewfinder-look) can show Log
  video through one on the camera, as a preview.

{ui:Video in the format HEVC · Processed is recorded through the LUT, which can't be removed from it afterward. To keep the video without the LUT too, turn on Also Save Unmodified in Settings › Video.}

Swipe to choose the LUT before you record. The camera shows it as you record, and it can't change until
you stop. The sound isn't changed.

With [Also Save Unmodified](settings:settings.video.alsoSaveUnmodified) on, both videos are recorded at
the same time, as two files, so they need twice the storage. If only the one with the LUT fails, the
other is saved and the camera says so. Photos have their own switch.

{ui:Tone Curve with LUTs} is for photos only.

## Two lists {#lists}

The LUTs in Settings › LUTs are for photos and {ui:HEVC · Processed}. The tables in Viewfinder Look
are for Log video. A look made for Log can be far too strong on other pictures.
