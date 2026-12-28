---
id: clip-names
title: Clip Names
summary: Name videos on a drive by camera, reel, scene and take, and mark the good takes.
kind: task
keywords: file name, slate, camera, reel, scene, take, good take, circle take, rename, editor, external drive
index: Clip Names = settings.video.clipNames; Good take > #good-take; Reel, in clip names; Slate (see)
settings: settings.video.clipNames
needs: offersDrives
since: 1.3.0
related: record-to-a-drive, timecode-clip-names, video-settings, file-names
tests: MovieMetadataPlanTests, GoodTakeTests, ExternalDriveTests, ExternalDriveTextTests, VideoSettingsRowsTests, VideoUITests
---

Only videos recorded to a [drive](topic:record-to-a-drive) can have these names.

1. Turn on [Clip Names](settings:settings.video.clipNames).
2. If you film with more than one camera, choose a letter under **{ui:Clip Names: Camera}**, and set the
   **{ui:Reel}**.
3. Type the **{ui:Scene}**, and set the **{ui:Take}**.

A video is then named like Kitchen_T3.mov, or A001_Kitchen_T3.mov with camera A and reel 1.

- The take rises by one after each saved video, and starts at 1 for a new scene.
- The reel changes only when you change it.
- All of this is only in the file's name, never inside the file.

## Mark a good take {#good-take}

After such a video is saved, tap **{ui:Mark Good Take}** on the camera. The app adds _G to its name on
the drive, such as Kitchen_T3_G.mov. An unmodified video saved beside it gets _G too.

You can do this until you close the message or record again. The app can't take the mark back.

If the drive isn't there, the camera says: "{ui:The drive isn't connected, so the video keeps its name. Connect the drive to try again.}"
