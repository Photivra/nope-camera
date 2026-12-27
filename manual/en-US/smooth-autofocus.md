---
id: smooth-autofocus
title: Smooth Autofocus
summary: Lets autofocus move the lens more slowly; on for videos and off for photos until you change it.
kind: reference
keywords: smooth af, autofocus, focus speed, slow focus, fast focus, focus pull, rack focus, video, moving subjects
index: Smooth Autofocus = settings.video.smoothFocus; Smooth Autofocus in Photos > #photos = settings.smoothPhotoFocus; Focus speed (see)
settings: settings.video.smoothFocus, settings.smoothPhotoFocus
since: 1.3.0
related: focus-and-exposure, video-settings, manual-focus-wb, siri-video
tests: SmoothFocusTests, VideoSettingsRowsTests, VideoPillTests
---

Autofocus can move the lens more slowly. It changes how the lens moves, not the picture. Videos and
photos each have a switch, shown where a lens of your device can do it.

## In videos {#videos}

[Smooth Autofocus](settings:settings.video.smoothFocus) is {fact:smoothFocus.videoDefault} until you
change it. {ui:Focus changes more slowly, so it looks smoother in a video.} With it off, the camera
shows **{ui:Smooth AF Off}**.

A change during a recording applies after the recording.

## In photos {#photos}

[Smooth Autofocus in Photos](settings:settings.smoothPhotoFocus) is {fact:smoothFocus.photoDefault}
until you change it. {ui:Focus changes more slowly. It can be too slow for moving subjects.} With it
on, the camera shows **{ui:Smooth AF}**.

## Good to know {#notes}

- When you tap the picture, focus moves to that point more slowly too.
- Focus you set by hand in [Manual Controls](topic:manual-focus-wb) doesn't change.
- On a lens that can't move more slowly, the switches change nothing.
