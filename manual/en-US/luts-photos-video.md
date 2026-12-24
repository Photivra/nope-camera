---
id: luts-photos-video
title: LUTs for photos and video
summary: Which photos and videos a LUT changes, and which only show it on the camera.
kind: reference
keywords: LUT, video, photo, Log, HEVC, ProRes, preview, slow motion, time-lapse, Lock Screen, picture style
index: Video, LUTs for > #video; Photos, LUTs for > #photos; Two lists of LUTs > #lists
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

- No video is recorded with a LUT in it. That goes for every format, for slow motion and for
  time-lapse.
- **Log video:** [Viewfinder Look](topic:viewfinder-look) can show the camera's picture through a LUT
  you import. It is a preview, and the recording stays as the camera made it.
- **Other video:** the camera shows it with no LUT.

## Two lists {#lists}

The LUTs in Settings › LUTs are for photos. The tables in Viewfinder Look are for Log video. A file
imported in one isn't in the other, because a look made for Log
can be far too strong on a photo.
