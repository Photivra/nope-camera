---
id: video-stabilization
title: Video Stabilization
summary: What the Stabilization switch does to a video, and why optical stabilization can't be used by itself.
kind: reference
keywords: stabilization, optical stabilization, digital stabilization, OIS, steady, shake, crop, video
index: Optical stabilization, video = settings.video.stabilization
settings: settings.video.stabilization
needs: offersVideo
since: 1.3.0
related: video-settings, photo-and-video, whats-in-this-video, honesty-screen
tests: VideoSettingsRowsTests, VideoControlsTests
---

The [Stabilization](settings:settings.video.stabilization) switch is off until you turn it on.
{ui:Crops and steadies each frame. This is processing.}

- On, the camera uses digital stabilization, which crops and warps each frame. It also uses optical
  stabilization on a lens that has it.
- Due to device limitations, optical stabilization can't be controlled separately from digital
  stabilization in video: iOS and iPadOS give an app one setting for both. So there is no
  optical-only choice.
- Off, Photivra Nope Camera asks for no stabilization.
- On, the camera's line ends with **{ui:Stabilized}**.
- The switch shows only where the format allows it.
