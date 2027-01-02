---
id: luts-photos-video
title: LUTs for photos and video
summary: Which photos and videos get a LUT, how a video gets it, and what previews Log video.
kind: reference
keywords: LUT, video, photo, Log, HEVC, ProRes, preview, slow motion, time-lapse, Lock Screen, unmodified, picture style
index: Video, LUTs for > #video; Photos, LUTs for > #photos; Also Save Unmodified, video > #video = settings.video.alsoSaveUnmodified
settings: settings.video.alsoSaveUnmodified
since: 1.3.0
related: picture-styles, picture-style-copies, normal-contrast-lut, video-settings
tests: VideoFormatTests, LogPreviewTests, PhotoSaverStyleTests
---

## Photos {#photos}

- **HEIF and JPEG copies:** saved with the LUT you choose in
  [LUTs](settings:settings.pictureStyles).
- **RAW:** the RAW data is never changed. The file can hold the LUT as settings for RAW editors; see
  [A LUT in the RAW file](topic:picture-style-in-raw).
- **A photo from a lens that can't save RAW:** no LUT.
- **Lock Screen camera:** no LUT.

## Video {#video}

- **{ui:Standard Video · Processed}** ({ui:HEVC · Processed} and its ProRes 422 formats), slow motion and
  time-lapse included: gets the same LUT as photos, whatever photo formats you save.
- **Apple Log and ProRes RAW:** never get a LUT. [Normal Contrast LUT](topic:normal-contrast-lut) can show Log
  video with normal contrast on the camera, as a preview.

The LUT is recorded into the video and can't be removed from it afterward.

Swipe to choose the LUT before you record. The camera shows it as you record, and it can't change until
you stop. The sound isn't changed.

With [Also Save Unmodified](settings:settings.video.alsoSaveUnmodified) on, both videos are recorded at
the same time, as two files, so they need twice the storage. In 4K they record at up to
{fact:video.twoFilesRate}: faster rates are dimmed in {ui:Frame Rate}, and your own rate comes back when you turn
the LUT or the switch off. [Open gate](topic:video-size) then records at up to {fact:video.twoOpenGateFilesRate}, and
faster rates in 4K. If only the one with the LUT fails, the
other is saved and the camera says so. Photos have their own switch.

{ui:Tone Curve with LUTs} is for photos only.
