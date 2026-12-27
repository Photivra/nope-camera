---
id: record-to-a-drive
title: Record to a Drive
summary: Save videos straight to an external drive, and name them by scene and take.
kind: task
keywords: external drive, SSD, USB-C, disk, storage, save, record to, clip names, scene, take, file name, removed
index: Record To = settings.video.recordTo; Drive, recording to; Drive not connected > #missing; Clip Names > #names = settings.video.clipNames; SSD, recording to
settings: settings.video.recordTo, settings.video.clipNames
screens: settings.video.recordTo
claims: C9
needs: offersDrives
since: 1.3.0
related: save-photos-to-a-drive, video-settings, timecode-clip-names, sign-each-photo
tests: ExternalDriveTests, RecordingSaverTests, ExternalDriveTextTests, VideoSettingsRowsTests, VideoUITests
---

1. Connect the drive.
2. In Settings › Video, open [Record To](settings:settings.video.recordTo).
3. The first time, tap **{ui:Record to a Drive…}** and allow access.
4. Choose the drive.

{ui:Videos recorded to a drive are saved only there, not in Photos. Keep the drive connected until the video is saved.}
Each video is checked, and signed if signing is on, as every video is.

In Video, the line on the camera starts with **{ui:Video: Drive}**. While you record, it names the
drive. A time left is the drive's.

A drive can keep its own date and time for each file, also while **{ui:Date and Time Taken}** is off.

## If the drive isn't there {#missing}

The line says **{ui:Drive not connected}**, and nothing is recorded, not even to this device. Connect
the drive, or change Record To.

If a drive is removed while you record, the recording stops. The video may be on the drive, but the
app couldn't check, name or sign it.

## Clip names {#names}

1. Turn on [Clip Names](settings:settings.video.clipNames).
2. Type the **{ui:Scene}**, and set the **{ui:Take}**.

A video is then named like Kitchen_T3.mov. The take rises by one after each saved video, and starts at
1 for a new scene. The scene is only in the file's name, never inside the file.
