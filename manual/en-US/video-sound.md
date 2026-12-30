---
id: video-sound
title: Sound in Videos
summary: Record with or without sound, read the level meter, and choose the microphone and its gain.
kind: task
keywords: sound, audio, microphone, mic, level, meter, clipping, clipped, too loud, gain, stereo, mono, USB microphone, bluetooth microphone, silent, mute, direction, front, back, bottom
index: Sound, in Q = q.sound; Microphone > #microphone = settings.video.microphone; Level meter, for sound > #meter; Clipped > #meter; Input Gain > #microphone; Direction, of the microphone > #direction; Stereo and mono > #microphone
controls: q.sound
settings: settings.video.microphone
screens: settings.video.microphone
needs: offersVideo
since: 1.3.0
related: photo-and-video, video-settings, uncompressed-sound, ios-sound-processing, headphone-monitoring
tests: SoundModelTests, SoundMeterTests, SoundControlsTests
---

{ui:Records sound with no effects added by the app and, where iOS allows it, without wind noise removal.}

## Turn sound on or off {#sound}

Sound is on until you turn it off with **{ui:Video: Sound}** in [Q](topic:quick-menu) or in Settings.
If microphone access is off, the same tile opens the Settings app.

## Read the level meter {#meter}

In Video, thin bars at the top of the picture show how loud the sound is, also before you record.

- Aim for sound that stays under the first mark most of the time.
- A line holds the loudest sound for two seconds.
- "{ui:Clipped}" means that the loudest parts were cut off. Move back, or lower the gain. It stays
  until you stop recording or tap the meter.
- "{ui:No sound}" means that the video will have none.

## Choose the microphone {#microphone}

1. In Settings › Video, open [Microphone](settings:settings.video.microphone).
2. Choose one, or leave it on **{ui:Microphone: Automatic}**, where iOS chooses. A Bluetooth
   microphone is used only when you choose it.
3. For the built-in microphones, choose **{ui:Stereo}** or **{ui:Mono}**.
4. Set the **{ui:Input Gain}**, also while you record. Some microphones set their own level.

## Choose the direction {#direction}

**{ui:Microphone direction}** sets the side the built-in microphones record from.
**{ui:Microphone direction: Front}** is the side of the screen. The page says where a
direction has no stereo.

## Good to know {#notes}

- The camera uses the microphone in Video, also before you record, and never in Photo.
- You can't change the microphone or its direction while you record.
- The microphone's name is never saved in a video.
