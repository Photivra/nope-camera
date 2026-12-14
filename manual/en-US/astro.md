---
id: astro
title: Astro
summary: Take a series of long exposures of the night sky, each saved as its own photo, with Night Mode on.
kind: task
keywords: astro, astrophotography, night sky, stars, milky way, long exposure, stacking, tripod
index: Astro = camera.astro; Astro Settings > #set; Start Delay, in Astro > #set; Frames, in Astro > #set; Night sky (see); Stars (see); Stacking (see)
needs: offersAstro
screens: sheet.astro
controls: camera.astro
since: 1.0.0
related: night-mode, manual-controls, interval, live-activity
tests: AstroTests, AstroPauseTests, AstroNightModeTests, AstroUITests, AstroNightModeUITests
---

{ui:Photivra Nope Camera takes single frames one after another and saves each one as its own photo, in the formats you chose. It never stacks or merges them: stack them in other software.}

## Set up {#set}

1. Put the iPhone on a tripod.
2. In the row above the shutter, tap **{ui:Drive strip: Interval}**, then tap it again.
   **{ui:Interval Shooting}** opens.
3. Turn on **{ui:Astro}**. Manual Controls and [Night Mode](topic:night-mode) turn on, with
   focus at the far end and the longest shutter and highest ISO the lens allows.
4. Choose the number of **{ui:Frames}** and the **{ui:Start Delay}**. At first, it is
   {fact:astro.defaults}.
5. Tap **{ui:Done}**.

**{ui:Astro Settings}** on Astro's card opens the same sheet.

## Take the frames {#take}

1. Press the shutter. The start delay counts down, then the frames begin.
2. To stop early, press the shutter or tap **{ui:Stop Frames}**. Frames taken are kept.
   Each frame saves while the next is taken.

When the frames end, Astro's card and VoiceOver give the number saved.

## Good to know {#notes}

- {ui:The frames take longer than their exposure time: each one also needs time to save. They stop early if storage runs out, the battery is nearly empty, or the camera stops.}
- On a lens that can't use it: {ui:Astro isn't available on this lens.} Hiding Interval in
  [Shooting Modes](topic:shooting-modes) hides Astro too.
- To leave Astro, turn it off or choose another mode. Night Mode turns off
  if Astro turned it on, unless you turn on
  [Keep Night Mode After Astro](settings:settings.keepNightModeAfterAstro).
