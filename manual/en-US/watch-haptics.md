---
id: watch-haptics
title: Watch Haptics
summary: Choose which taps you feel on your Apple Watch when a video recording starts, is saved or fails.
kind: task
keywords: watch, haptics, tap, vibration, buzz, recording, pattern
index: Watch Haptics = settings.video.watchHaptics; Try on Apple Watch > #choose; Recording Started > #choose; Recording Saved > #choose; Recording Failed > #choose
settings: settings.video.watchHaptics
screens: settings.video.watchHaptics
needs: offersWatchHaptics
platforms: iphone, watch
since: 1.3.0
related: watch-video, video-settings
tests: WatchHapticChangeTests, WatchVideoTests, VideoSettingsRowsTests
---

{ui:Taps on your Apple Watch when recording starts, stops or fails. The watch can only tap while Photivra Nope Camera is open on it and your wrist is raised.}

## Choose the taps {#choose}

1. Open [Watch Haptics](settings:settings.video.watchHaptics) in Settings on your iPhone.
2. Turn **{ui:Recording Started}**, **{ui:Recording Saved}** or **{ui:Recording Failed}** on or off.
3. Under a switch that is on, choose a **{ui:Haptic: Pattern}**. The patterns are the Apple Watch's
   own.
4. To feel one now, open the app on the watch and tap **{ui:Try on Apple Watch}**.

**{ui:Reset Watch Haptics}** brings back the taps the app came with.
