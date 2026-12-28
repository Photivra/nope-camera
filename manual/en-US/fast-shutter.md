---
id: fast-shutter
title: Fast Shutter
summary: Ask full auto for a faster shutter to freeze motion, used only while Manual Controls are off.
kind: reference
keywords: blur, motion, freeze, action, sports, kids, pets, shutter speed, 1/500, 1/1000
index: Fast Shutter = settings.fastShutter; Fast Shutter, in Q > #where = q.fastShutter; Show Steady Hint = settings.showSteadyHint; Hold it steady or use a tripod > #steady; Freeze Motion; Freeze Fast Motion; Blur, avoiding (see)
settings: settings.fastShutter, settings.showSteadyHint
controls: q.fastShutter
screens: settings.fastShutter
since: 1.0.0
related: burst, focus-and-exposure, manual-exposure
tests: SettingScopeTests, FastShutterScopeUITests, SteadyHintTests, SteadyHintUITests
---

Fast Shutter tells the camera to prefer a faster shutter when it sets the exposure
for a photo, so that moving subjects are less blurred. In [Video](topic:photo-and-video) it changes
nothing.

## Where it is {#where}

- In Q: tap **Q**, then **{ui:Fast Shutter}**. Q shows it only in Photo, while Manual Controls are off.
- In [Settings](settings:settings.fastShutter).

## Choices {#choices}

- **{ui:Fast shutter: Standard}**. The camera aims for a shutter speed you can hold by hand.
- **{ui:Freeze Motion (1/500 s)}**.
- **{ui:Freeze Fast Motion (1/1000 s)}**.

The default is {fact:fastShutter.default}.

## The steady hint {#steady}

In Photo, while Manual Controls are off, the camera shows **{ui:Hold it steady or use a tripod.}** when
the shutter is slow for hand-holding. Tap × on the hint to close it for
{fact:steadyHint.quietTime}, or until the app is restarted. After that, it comes back the next
time the shutter becomes too slow. Closing it doesn't change any setting. To hide this hint
always, turn off
[Show Steady Hint](settings:settings.showSteadyHint). Only the hint goes. Presets hold this switch.

## Good to know {#notes}

- {ui:Used only while Manual Controls are off. The camera keeps the shutter at least as fast as your choice while there is enough light, and uses a higher ISO to do it. In low light the shutter can be slower. Standard aims for a speed you can hold by hand.}
- With Manual Controls on, you set the shutter speed yourself.
- While Manual Controls are off and a choice other than Standard is on, the camera shows
  its shutter speed. Tap it to go back to Standard.
