---
id: timecode-clip-names
title: Timecode
summary: The hours, minutes, seconds and frames in each video, for lining up clips in an editor.
kind: task
keywords: video, timecode, time code, sync, clips, editor, frames, clock, time of day, from zero, record run, rec run, drop frame, drop-frame, non-drop, semicolon, 29.97, 59.94, 23.98
index: Timecode = settings.video.timecode; Show Timecode > #show = settings.video.showTimecode
settings: settings.video.timecode, settings.video.showTimecode
needs: offersVideo
since: 1.3.0
related: pause-recording, video-settings, record-to-a-drive, photo-and-video, details-in-each-photo
tests: MovieMetadataPlanTests, VideoSettingsRowsTests, VideoControlsTests
---

Each video holds a timecode: hours, minutes, seconds and frames. Editing apps use it to line up
clips.

1. Open [Timecode](settings:settings.video.timecode).
2. Choose **{ui:Time of Day}** to start at the time you recorded, **{ui:From Zero}** to start
   each video at 00:00:00:00, or **{ui:Record Run}** to start each video where the last one ended.

While **{ui:Date and Time Taken}** is off, **{ui:Time of Day}** starts at zero, so the timecode says nothing
about when you recorded.

If the timecode can't be added, the video is saved without it, and the camera says so.

## Record Run {#record-run}

The page shows where the next video starts. **{ui:Reset Record Run}** goes back to zero, and so
does **{ui:Factory Defaults}**. After a change of frame rate, the next video starts at the next whole second. A video that isn't saved doesn't count. The Lock
Screen camera counts on its own, from zero each time it opens.

It never holds the time, but it shows how much you recorded since the last reset.

## At 23.98, 29.97 and 59.94 fps {#drop-frame}

Some cameras run slightly off these rates with automatic exposure; a shutter you set by hand, such
as 180°, keeps closer.

At 29.97 and 59.94 fps the timecode is drop-frame: it skips a few numbers, never a frame, so
that it stays with the clock. A semicolon marks it. At 23.98 fps it skips none, and falls about 4 seconds
behind the clock in an hour.

## On the camera {#show}

**{ui:Show Timecode}**: {ui:In place of the elapsed time, while recording.}
