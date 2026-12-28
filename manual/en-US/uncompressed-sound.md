---
id: uncompressed-sound
title: Uncompressed Sound
summary: Records the sound of videos without compression, where iOS allows it, and how much room it takes.
kind: reference
keywords: PCM, Linear PCM, lossless, AAC, WAV, sound quality, audio format, compression, bit depth, file size
index: Uncompressed Sound = settings.video.uncompressedSound; Linear PCM; AAC, in videos
settings: settings.video.uncompressedSound
needs: offersVideo
since: 1.3.0
related: video-sound, whats-in-this-video, video-settings, siri-video
tests: SoundEncodingTests, VideoFactsTests, VideoSettingsRowsTests
---

[Uncompressed Sound](settings:settings.video.uncompressedSound) is {fact:uncompressedSound.default}
until you change it. {ui:Records sound without compression, as Linear PCM, where iOS allows it. Off, iOS chooses the format.}

A change during a recording isn't possible: the switch is dimmed.

## Good to know {#notes}

- Linear PCM in stereo at 48 kHz takes about 12 to 17 MB a minute.
- To see how a video's sound was stored, open [What's in This Video](topic:whats-in-this-video).
- The switch shows while [Sound](topic:video-sound#sound) is on. A time-lapse has no sound.
