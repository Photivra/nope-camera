---
id: astro
title: Astro
summary: Take a series of long exposures of the night sky, each saved as its own photo, with Night Mode on.
kind: task
keywords: astro, astrophotography, night sky, stars, milky way, long exposure, stacking, tripod
index: Astro; Astro Settings > #set; Start Delay, in Astro > #set; Frames, in Astro > #set; Night sky (see); Stars (see); Stacking (see)
screens: sheet.astro
needs: offersAstro
since: 1.0.0
related: night-mode, manual-controls, interval
tests: AstroTests, AstroPauseTests, AstroNightModeTests, AstroUITests, AstroNightModeUITests
---

{ui:nope. takes single RAW frames one after another and saves each one as its own photo. It doesn't stack, merge or process them: stack them in other software.}

## Set up {#set}

1. Put the iPhone on a tripod.
2. In the row above the shutter, tap **{ui:Astro}**. Manual Controls and
   [Night Mode](topic:night-mode) turn on. {ui:Set when Astro is turned on: focus at the far end, and the longest shutter and highest ISO this lens allows. Change them with the manual controls.}
3. Tap **{ui:Astro}** again. **{ui:Astro Settings}** opens.
4. Choose the number of **{ui:Frames}** and the **{ui:Start Delay}**. The
   sheet estimates the storage they need.
5. Tap **{ui:Done}**.

The first time, it is {fact:astro.defaults}.

## Take the frames {#take}

1. Press the shutter. The start delay counts down, then the frames begin.
2. To stop early, press the shutter again. Frames already taken are kept.

## Good to know {#notes}

- {ui:Use a tripod. Turn on Magnify to check focus on a bright star or a distant light, and fine-tune it with the Focus control.}
- {ui:The frames take longer than their exposure time: each one also needs time to save. They stop early if storage runs out, the battery is nearly empty, or the camera stops.}
- **{ui:Astro}** is shown only on a lens that can save RAW and be set by hand.
- To leave Astro, choose another word in the row above the shutter. Night Mode turns off
  again if Astro turned it on, unless you turn on
  [Keep Night Mode After Astro](settings:settings.keepNightModeAfterAstro).
