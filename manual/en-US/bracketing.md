---
id: bracketing
title: Bracketing
summary: Take a series of photos at different exposures, or at different focus positions where the lens allows, with one press.
kind: task
keywords: bracket, bracketing, aeb, hdr, exposure bracket, focus bracket, focus stacking, stack, ev steps
index: Bracket = drive.bracket; Bracket Settings = sheet.bracket; Exposure bracket; Focus bracket > #focus; Focus stacking (see); HDR (see); Start Delay, of a bracket > #exposure; Return Focus When Done > #focus
screens: sheet.bracket
controls: drive.bracket
since: 1.0.0
related: manual-exposure, self-timer, burst
tests: BracketUITests, FocusBracketUITests, BracketDriveTests, BracketControlsTests, FocusBracketControlsTests
---

{ui:Each frame is a separate single-frame photo. Nothing is merged.}
{ui:A bracket never fires the flash.}

## Take an exposure bracket {#exposure}

1. In the row of modes above the shutter, tap **{ui:Drive strip: Bracket}**. A card shows the
   bracket. Tap **{ui:Drive strip: Bracket}** again, or the card, to open
   **{ui:Bracket Settings}**.
2. Choose **{ui:Frames}**, **{ui:Step}** (the difference between frames, in EV) and
   **{ui:Order}**: **{ui:Darkest First}**, **{ui:Metered First}** or **{ui:Brightest First}**.
   The first time, it is {fact:bracket.default}.
3. Choose a **{ui:Start Delay}** if you want one: it waits before the first frame, so
   touching the phone doesn't shake it.
4. Check **{ui:The Frames}**: each frame's exposure. A frame the lens can't reach is marked.
5. Tap **{ui:Done}**, then press the shutter.

## Take a focus bracket {#focus}

1. In **{ui:Bracket Settings}**, set **{ui:Bracket Settings: Type}** to
   **{ui:Bracket type: Focus}**.
2. Tap **{ui:Nearest Focus}**. On the picture, tap the nearest thing you want sharp, or move
   the slider, then tap **{ui:Set Nearest Focus}**. Do the same for **{ui:Farthest Focus}**.
3. Choose **{ui:Frames}** and **{ui:Order}**, and whether to **{ui:Return Focus When Done}**.
   A focus bracket has its own **{ui:Start Delay}**; the first time, it is
   {fact:focusBracket.startDelayDefault}.
4. Press the shutter. Press it again to stop.

{ui:Use a tripod. Nothing in the picture should move between frames.}

## Good to know {#notes}

- Bracket is shown only on a lens that can take one. A lens whose focus can't be set offers
  the exposure bracket only.
- The exposure bracket works with Manual Controls off, too: it starts from the camera's own
  exposure.
