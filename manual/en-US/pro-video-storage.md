---
id: pro-video-storage
title: Pro Video Storage
summary: Keep space free on the iPhone for ProRes videos, see how much is left, and have it filled up again.
kind: task
keywords: Pro Video Storage, ProRes, reserved space, free space, storage, dropped frames, time left
index: Pro Video Storage = settings.video.proVideoStorage; ProRes, space for; Reserved space for video
settings: settings.video.proVideoStorage
needs: offersReservedStorage
since: 1.3.0
related: video-settings, record-to-a-drive, finish-saving-while-locked
tests: ReservedVideoStorageTests, VideoSettingsRowsTests
---

ProRes videos write a lot of data. Some iPhones can keep space free just for them.

1. In Settings › Video, tap [Pro Video Storage](settings:settings.video.proVideoStorage). It opens iOS
   Settings.
2. Choose how much space to keep free.
3. Go back to the app. The row shows how much is left.

{ui:Space iOS keeps free for ProRes. The app records ProRes videos to it while it has at least 10 GB left. Set its size in iOS Settings.}

- The time left on the camera is then that space's.
- ProRes videos with a LUT are recorded to it too.
- After each video the app asks iOS to fill the space again. It doesn't when too little free space would
  be left for photos. The row then says {ui:It couldn't be filled up again: there is too little free space.}
- While iOS is at work on the space, the row says {ui:Pro Video Storage: Filling Up} or {ui:Pro Video Storage: Changing Size}. A ProRes video
  starts when that is done.
- While a ProRes format is dimmed for want of the space, the row is also on the Format page.
- An iPhone 18 Pro records ProRes to its own storage only there. Without at least 10 GB, choose HEVC or use
  a [drive](topic:record-to-a-drive). Earlier iPhones record ProRes without it too.
- HEVC videos, time-lapses and videos recorded to a drive don't use it.
