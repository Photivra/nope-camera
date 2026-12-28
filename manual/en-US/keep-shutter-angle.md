---
id: keep-shutter-angle
title: Keep Shutter Angle
summary: Let a shutter speed you set by hand follow the video's frame rate, so its shutter angle stays the same.
kind: reference
keywords: shutter angle, shutter speed, 180 degrees, frame rate, fps, motion blur, video
index: Keep Shutter Angle = settings.video.keepShutterAngle
settings: settings.video.keepShutterAngle
needs: offersVideo
since: 1.3.0
related: video-settings, manual-exposure, video-histogram-readout, time-lapse-slow-motion
tests: KeptShutterAngleTests, VideoSettingsRowsTests
---

The [Keep Shutter Angle](settings:settings.video.keepShutterAngle) switch is on until you turn it off.
{ui:When the frame rate changes, the shutter speed changes to keep the angle you set, such as 180°. Applies to a shutter you set yourself.}
For example, 1/60 at 30 fps becomes 1/120 at 60 fps. Both are 180°.

- It changes only a shutter speed set in [Manual Controls](topic:manual-exposure), not one on Auto.
- A shorter shutter speed lets in less light. With the ISO set too, the video gets darker.
- Another format or lens can change the frame rate too.
- If the camera can't give that speed, it uses the nearest. The **{ui:Shutter}** readout shows the speed in use, and
  its angle while [Show Shutter Angle](topic:video-histogram-readout#readout) is on.
- It doesn't apply to a [time-lapse](topic:time-lapse-slow-motion).
- Off, the shutter speed stays as you set it, up to the length of a frame, and the camera shows
  **{ui:Keeps Shutter Speed}**.
