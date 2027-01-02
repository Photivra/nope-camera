---
id: keep-shutter-angle
title: Keep Shutter Angle
summary: Let a shutter speed you set by hand follow the video's frame rate, so its shutter angle stays the same.
kind: reference
keywords: shutter angle, shutter speed, 180 degrees, 180 rule, double the frame rate, matching shutter, frame rate, fps, motion blur, video
index: Keep Shutter Angle = settings.video.keepShutterAngle; 180° shutter > #matching
settings: settings.video.keepShutterAngle
needs: offersVideo
since: 1.3.0
related: video-settings, manual-exposure, video-histogram-readout, time-lapse-slow-motion
tests: KeptShutterAngleTests, VideoSettingsRowsTests
---

The [Keep Shutter Angle](settings:settings.video.keepShutterAngle) switch is on until you turn it off.
{ui:When the frame rate changes, the shutter speed changes to keep the angle you set, such as 180°. Applies to a shutter you set yourself.}
For example, 1/60 s at 30 fps becomes 1/120 s at 60 fps. Both are 180°.

- It changes only a shutter speed set in [Manual Controls](topic:manual-exposure), not one on Auto.
- A shorter shutter lets in less light. With the ISO set too, the video gets darker.
- Another format or lens can change the frame rate.
- If the camera can't give that speed, it uses the nearest. The **{ui:Shutter}** readout shows the speed in use, and
  its angle while [Show Shutter Angle](topic:video-histogram-readout#readout) is on.
- It doesn't apply to a [time-lapse](topic:time-lapse-slow-motion).
- Off, the shutter speed stays as you set it, up to the length of a frame, and the camera shows
  **{ui:Keeps Shutter Speed}**.

## 180° shutter {#matching}

A common rule for video is a shutter speed of half of each frame's time, such as 1/48 s at 24 fps: a 180° shutter. It
gives the motion blur of film.

In Video, tap **{ui:Shutter}** in [Manual Controls](topic:manual-exposure), then **180°**. That speed is also a step on
the slider. It isn't always the best choice:

- **Bright light.** Outdoors, 1/48 s can be too bright, even at the lowest ISO, without a neutral density filter.
- **Flickering lamps.** Use 1/50 s or 1/100 s where the mains is 50 Hz, 1/60 s or 1/120 s where it is 60 Hz.
