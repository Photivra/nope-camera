---
id: save-photos-to-a-drive
title: Save photos to a drive
summary: Save photos straight to an external drive instead of Photos, and what happens when the drive can't take them.
kind: task
keywords: external drive, SSD, USB-C, disk, storage, save, files, photos to, not connected, full
index: Save Photos To = settings.savePhotosTo; Drive, saving photos to; Saving to Photos, warning > #missing = warning.photoDrive; Drive Almost Full > #missing; SSD, saving photos to
settings: settings.savePhotosTo
screens: settings.savePhotosTo
controls: warning.photoDrive
claims: C9
needs: offersPhotoDrives
since: 1.3.0
related: record-to-a-drive, where-photos-go, save-copies
tests: PhotoDriveTests, PhotoDriveTextTests, SettingsRootRowsTests, VideoUITests
---

1. Connect the drive.
2. In Settings › Photos, open [Save Photos To](settings:settings.savePhotosTo).
3. The first time, tap **{ui:Save to a Drive…}** and allow access.
4. Choose the drive.

{ui:Photos saved to a drive are only there, not in Photos. When the drive isn't connected or a photo doesn't fit, the photo is saved to Photos and the camera says so. Photos taken from the Lock Screen are always saved to Photos.}
Each photo is checked, and signed if signing is on.

While photos go there, the top of the camera shows **{ui:Video: Drive}** after the format.

One photo's files share a name. [Paired with RAW](topic:paired-with-raw) changes nothing on
a drive. For videos, see [Record to a Drive](topic:record-to-a-drive).

A drive can keep its own date and time for each file, also while **{ui:Date and Time Taken}** is off.

## If the drive can't take a photo {#missing}

- **{ui:Saving to Photos}**, on the camera: the drive isn't connected, the app isn't allowed to use
  it, or the last photo didn't fit or couldn't be saved there. Tap it to read which.
- **{ui:Drive Almost Full}**: only a few more photos fit.

Keep the drive connected until the ring by the shutter is gone. If you remove it earlier, the photo is
saved to Photos, and an unfinished file may stay on the drive.

## In Last Photo {#last-photo}

A photo on a drive names the drive, and a tap on **{ui:Last Photo}** opens the viewer, not
Photos. Open the full photo in the Files app or on another device.
