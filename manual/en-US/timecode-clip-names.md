---
id: timecode-clip-names
title: Timecode
summary: The hours, minutes, seconds and frames in each video, for lining up clips in an editor.
kind: task
keywords: video, timecode, time code, sync, clips, editor, frames, clock, time of day, from zero
index: Timecode = settings.video.timecode; Show Timecode > #show = settings.video.showTimecode
settings: settings.video.timecode, settings.video.showTimecode
needs: offersVideo
since: 1.3.0
related: video-settings, record-to-a-drive, photo-and-video, details-in-each-photo
tests: MovieMetadataPlanTests, VideoSettingsRowsTests, VideoControlsTests
---

Each video holds a timecode: hours, minutes, seconds and frames. Editing apps use it to line up
clips.

1. Open [Timecode](settings:settings.video.timecode).
2. Choose **{ui:Time of Day}** to start at the time you recorded, or **{ui:From Zero}** to start
   each video at 00:00:00:00.

While **{ui:Date and Time Taken}** is off, every video starts at zero, whichever you chose. The
timecode then says nothing about when you recorded.

If the timecode can't be added, the video is saved without it, and the camera says so.

## On the camera {#show}

**{ui:Show Timecode}** shows it while you record: {ui:In place of the elapsed time, while recording.}
