---
id: fast-shutter
title: Fast Shutter
summary: Ask full auto for a faster shutter to freeze motion, used only while Manual Controls are off.
kind: reference
keywords: blur, motion, freeze, action, sports, kids, pets, shutter speed, 1/500, 1/1000
index: Fast Shutter = settings.fastShutter; Freeze Motion; Freeze Fast Motion; Blur, avoiding (see)
settings: settings.fastShutter
controls: q.fastShutter
screens: settings.fastShutter
since: 1.0.0
related: burst, focus-and-exposure, manual-exposure
tests: SettingScopeTests, FastShutterScopeUITests
---

Fast Shutter tells the camera to prefer a faster shutter when it sets the exposure
for you, so that moving subjects are less blurred.

## Where it is {#where}

- In Q: tap **Q**, then **{ui:Fast Shutter}**. Q shows it only while Manual Controls are off.
- In [Settings](settings:settings.fastShutter).

## Choices {#choices}

- **{ui:Fast shutter: Standard}**. The camera aims for a shutter speed you can hold by hand.
- **{ui:Freeze Motion (1/500 s)}**.
- **{ui:Freeze Fast Motion (1/1000 s)}**.

The default is {fact:fastShutter.default}.

## Good to know {#notes}

- {ui:Used only while Manual Controls are off. The camera keeps the shutter at least as fast as your choice while there is enough light, and uses a higher ISO to do it. In low light the shutter can be slower. Standard aims for a speed you can hold by hand.}
- With Manual Controls on, you set the shutter speed yourself, and Q has no Fast Shutter
  tile.
- While Manual Controls are off and a choice other than Standard is on, the camera shows
  its shutter speed. Tap it to go back to Standard.
