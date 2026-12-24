---
id: luts-photos-video
title: LUTs for photos and video
summary: Which photos and videos get a LUT, when a video gets it, and which only preview one.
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

{ui:Video in the format HEVC · Processed gets the LUT after the recording ends, which processes the video again. If the app can't add the LUT, the video is saved without it.}
The app shows the progress, and says so if the LUT couldn't be added, for example because storage is
full or you left the app. Swipe to change the LUT before you record. The camera shows it as you record. The sound isn't changed.

One video is saved, with the LUT. To save the unmodified one too, as a second file, turn on
[Also Save Unmodified](settings:settings.video.alsoSaveUnmodified) in Settings › Video. Photos have their own switch.

{ui:Tone Curve with LUTs} is for photos only.

## Two lists {#lists}

The LUTs in Settings › LUTs are for photos and {ui:HEVC · Processed}. The tables in Viewfinder Look
are for Log video. A look made for Log can be far too strong on other pictures.
