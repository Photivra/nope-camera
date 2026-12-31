---
id: finish-saving-while-locked
title: Finish Saving While Locked
summary: What happens to a video that is still being saved when the device locks.
kind: reference
keywords: video, lock, locked, screen, saving, save, lost, temporary file, protection, privacy, passcode
index: Finish Saving While Locked = settings.video.finishSavingWhileLocked; Locking the device while a video saves
settings: settings.video.finishSavingWhileLocked
needs: offersVideo
since: 1.3.0
related: photo-and-video, video-settings, record-to-a-drive, sign-each-photo
tests: VideoModelTests, VideoSettingsRowsTests, LeftBehindTests
---

After you stop recording, the app checks the video and adds it to Photos. A long video
takes longer. Locking the device while you record ends the recording, and the save starts
then.

[Finish Saving While Locked](settings:settings.video.finishSavingWhileLocked) is on until you turn it
off:

- **On:** {ui:If the device locks while a video is saving, the app can go on saving it for a short time. Until it is saved, the app can still read its temporary file. Off, the video may be lost.}
- **Off:** the temporary file is locked too. Wait until the shutter no longer shows a
  spinner before you lock the device.

iOS decides how long the app can go on. For a long video, keep the app open until it is saved. The
app deletes the temporary file when the save ends.

The setting doesn't change a video recorded to an external drive.

## From the Lock Screen {#lock-screen}

{ui:The Lock Screen camera records while the device is locked, so the app can read a video's temporary file then, also with Finish Saving While Locked off. Otherwise it couldn't save the video. If you close that camera while it records, it saves what it can in the short time iOS gives, and the video may be lost.}
- After you change to Photo, a spinner stands in Last Photo's place while your last video is still saving.
