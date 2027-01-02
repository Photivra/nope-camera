---
id: uncompressed-sound
title: Uncompressed Sound
summary: Records the sound of videos without compression, and what is saved where iOS does not allow it.
kind: reference
keywords: PCM, Linear PCM, lossless, Apple Lossless, ALAC, AAC, WAV, sound quality, audio format, compression, bit depth, file size
index: Uncompressed Sound = settings.video.uncompressedSound; Linear PCM; Apple Lossless; AAC, in videos
settings: settings.video.uncompressedSound
needs: offersVideo
since: 1.3.0
related: video-sound, whats-in-this-video, video-settings, siri-video
tests: SoundEncodingTests, VideoFactsTests, VideoSettingsRowsTests
---

[Uncompressed Sound](settings:settings.video.uncompressedSound) is {fact:uncompressedSound.default}
until you change it. {ui:Records sound without compression, as Linear PCM. Off, or where iOS doesn't allow it, sound is saved in the best compressed format iOS offers.}

A change during a recording isn't possible: the switch is dimmed.

## Good to know {#notes}

- Linear PCM in stereo at 48 kHz takes about 12 to 17 MB a minute.
- Compressed sound is Apple Lossless, which keeps every sample. Where iOS refuses that too, it is AAC
  at the highest rate iOS lists, or iOS's own choice.
- iOS says what it allows once Video is open in a format. If it refuses Linear PCM there, the switch is
  hidden.
- To see how a video's sound was stored, open [What's in This Video](topic:whats-in-this-video).
- The switch shows while [Sound](topic:video-sound#sound) is on. A time-lapse has no sound.
