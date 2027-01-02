---
id: headphone-monitoring
title: Listen While You Record
summary: Hear the sound being recorded in your headphones, and why wireless ones play it late.
kind: task
keywords: headphones, monitor, monitoring, listen, AirPods, earphones, delay, latency, echo, volume
index: Headphone Monitoring = settings.video.monitoring; Headphones, listening with; Monitor Volume > #listen; Delay, in wireless headphones > #delay
settings: settings.video.monitoring
screens: settings.video.monitoring
needs: offersVideo
since: 1.3.0
related: video-sound, photo-and-video
tests: SoundModelTests, PCMSamplesTests, SoundHardwareTests, SoundControlsTests
---

{ui:Headphone Monitoring} is off until you turn it on.

## Listen {#listen}

1. Plug in your headphones, or pair them.
2. In Settings › Video, open [Headphone Monitoring](settings:settings.video.monitoring) and turn it on.
3. Set **{ui:Monitor Volume}**. It changes only what you hear, never the video.

The sound plays in Video, before and while you record. Without headphones nothing plays.

## Wireless headphones play it late {#delay}

Bluetooth headphones need time to receive the sound, so you hear it after it happens. The video isn't
affected. For sound without that delay, use wired or USB-C headphones.

## Good to know {#notes}

- iOS doesn't tell a Bluetooth or USB speaker from headphones. Don't use a speaker: the microphone
  would record it.
