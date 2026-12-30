---
id: low-light-noise-reduction
title: Low Light Noise Reduction
summary: Lets iOS reduce the noise of videos in low light; off until you turn it on.
kind: reference
keywords: noise reduction, noise, grain, grainy, dark, night, low light, denoise, NR, video processing, clean video
index: Low Light Noise Reduction = settings.video.lowLightNoiseReduction; Noise, in videos (see); Grain, in videos (see)
settings: settings.video.lowLightNoiseReduction
claims: C34
needs: offersLowLightNoiseReduction
since: 1.3.0
related: video-settings, video-stabilization, video-formats, siri-video
tests: LowLightNoiseReductionTests, VideoSettingsRowsTests, VideoPlanTests
---

[Low Light Noise Reduction](settings:settings.video.lowLightNoiseReduction) is
{fact:lowLightNoiseReduction.default} until you change it.
{ui:In low light, iOS reduces noise in the video, where the camera can. This is processing.}

A change during a recording isn't possible: the switch is dimmed.

## Good to know {#notes}

- iOS turns this on by itself unless an app says no. Photivra Nope Camera says no until you turn the
  switch on.
- Off, a video in low light shows more noise. Nothing is added to hide it.
- Apple doesn't say how the noise is reduced, or in which formats. Where the camera doesn't have it
  for the format, the frame rate or the stabilization in use, the switch changes nothing.
- The switch shows from iOS 27 and iPadOS 27, where an app can make this choice.
