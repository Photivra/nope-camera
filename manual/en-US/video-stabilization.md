---
id: video-stabilization
title: Video Stabilization
summary: The levels that steady a video, what they do to it, and why optical stabilization can't be used by itself.
kind: reference
keywords: stabilization, stabilization level, cinematic, cinematic extended, optical stabilization, digital stabilization, OIS, steady, shake, crop, video
index: Optical stabilization, video = settings.video.stabilization
settings: settings.video.stabilization
needs: offersVideo
since: 1.3.0
related: video-settings, video-size, photo-and-video, whats-in-this-video, honesty-screen
tests: VideoSettingsRowsTests, VideoControlsTests
---

[Stabilization](settings:settings.video.stabilization) is **{ui:Stabilization level: Off}** until
you choose a level. {ui:Crops and steadies each frame. This is processing.}

The levels are iOS's own, from the weakest to the strongest:

- **{ui:Stabilization level: Standard}**
- **{ui:Stabilization level: Cinematic}** crops more than Standard.
- **{ui:Stabilization level: Cinematic Extended}** is steadier.
- **{ui:Stabilization level: Cinematic Extended Enhanced}** is steadier again, and crops more.

## Good to know {#notes}

- Only the levels your iPhone or iPad has for the lens, format and frame rate are listed.
  With none, the setting isn't shown. If you change one of those and your level isn't there, the
  strongest weaker one is used. A level can mean a smaller [size](topic:video-size).
- The camera's line names the level in use, such as **{ui:Stabilized: Cinematic}**.
- The Cinematic levels don't blur the background: they aren't Apple's Cinematic mode.
- Every level uses digital stabilization, which crops and warps each frame. It also uses optical
  stabilization on a lens that has it.
- Due to device limitations, optical stabilization can't be controlled separately from digital
  stabilization in video: iOS and iPadOS give an app one setting for both. So there is no
  optical-only choice.
- Off, Photivra Nope Camera asks for no stabilization.
