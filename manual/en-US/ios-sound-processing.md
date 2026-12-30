---
id: ios-sound-processing
title: iOS Sound Processing
summary: Lets iOS process the sound of videos as it does for video recording; off until you turn it on.
kind: reference
keywords: sound processing, audio processing, raw sound, flat sound, measurement, microphone, stereo, mono, level, quiet, loudness, wind
index: iOS Sound Processing = settings.video.soundProcessing; Sound processing (see)
settings: settings.video.soundProcessing
claims: C34
needs: offersVideo
since: 1.3.0
related: video-sound, uncompressed-sound, video-settings, siri-video
tests: SoundHardwareTests, VideoSettingsRowsTests, VideoPlanTests
---

[iOS Sound Processing](settings:settings.video.soundProcessing) is {fact:soundProcessing.default}
until you change it.
{ui:iOS shapes the sound as it does for video. Off, the app asks iOS for the least processing, and iOS may then record with one microphone.}

A change during a recording isn't possible: the switch is dimmed.

## Good to know {#notes}

- Off, the app asks iOS for the mode Apple describes as the least sound processing. iOS may still
  process the sound: the app can ask, not check.
- Apple says that iOS then records with the device's main microphone where there are several. So
  **{ui:Stereo}** and the microphone's direction may not apply while the switch is off. The video is
  then recorded in mono.
- Off, the sound may also be quieter. Set the [Input Gain](topic:video-sound#microphone), or raise
  the level when you edit.
- On, iOS chooses the microphone nearest the camera in use and processes the sound for video.
