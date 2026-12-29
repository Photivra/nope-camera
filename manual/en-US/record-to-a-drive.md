---
id: record-to-a-drive
title: Record to a Drive
summary: Save videos straight to an external drive, and what happens when the drive isn't there.
kind: task
keywords: external drive, SSD, USB-C, cable, slow, disk, storage, save, record to, removed, not connected
index: Save To, videos = settings.video.recordTo; Drive, recording to; Drive not connected > #missing; Saving to Photos, in Video > #missing; SSD, recording to
settings: settings.video.recordTo
screens: settings.video.recordTo
claims: C9
needs: offersDrives
since: 1.3.0
related: clip-names, save-photos-to-a-drive, video-settings, sign-each-photo, drive-not-recommended
tests: ExternalDriveTests, RecordingSaverTests, ExternalDriveTextTests, VideoSettingsRowsTests, VideoUITests
---

1. Connect the drive.
2. In Settings › Video, open [Save To](settings:settings.video.recordTo).
3. The first time, tap **{ui:Record to a Drive…}** and allow access.
4. Choose the drive.

{ui:New videos are saved in the Photos app. If you choose a drive, they are saved only there. Keep it connected until the video is saved. If the drive is missing, videos are saved in the Photos app until it is connected again. If it is full, you can't record. The Lock Screen camera always saves to the Photos app.}
Each video is checked, and signed if signing is on.

In Video, the line on the camera starts with **{ui:Video: Drive}**. While you record, it names the
drive. A time left is the drive's.

A drive can keep its own date and time for each file, also while **{ui:Date and Time Taken}** is off.

Use the drive's own cable, or one made for fast data: a slow one can
[lose frames](topic:dropped-frames#cable).

## If the drive isn't there {#missing}

The line says **{ui:Saving to Photos}**, and Save To says **{ui:Photos · No drive}**, until
the drive is back.

A format that needs a drive, such as ProRes RAW, gives way to the nearest one the Photos app can
take, which the line names. It returns with the drive.

If a drive is removed while you record, the recording stops. The video may be on the drive, but the
app couldn't check, name or sign it.

To name the videos by scene and take, see [Clip Names](topic:clip-names).
