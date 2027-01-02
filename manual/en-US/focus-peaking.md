---
id: focus-peaking
title: Focus Peaking
summary: Focus Peaking marks the sharpest edges in the picture, so you can see what is in focus.
kind: reference
keywords: peaking, focus check, sharp, sharpness, edges, color, colour, magenta, red, green, blue, white, strength, sensitivity, manual focus
index: Focus Peaking = settings.overlays.focusPeaking; Peaking Color = settings.overlays.peakingColor; Peaking Strength = settings.overlays.peakingStrength; Peaking (see); Sharp edges, highlighted; Focus Peaking, in Q > #where = q.focusPeaking
settings: settings.overlays.focusPeaking, settings.overlays.peakingColor, settings.overlays.peakingStrength
controls: q.focusPeaking
since: 1.0.0
related: focus-aids, manual-focus-wb, bracketing
tests: ViewfinderOverlayTests, OverlayUITests, LiveViewTests, FocusPeakingStrengthTests, FocusPeakingTests, ManualFactsTests
---

{ui:Highlights the sharpest edges.} It helps most when you set focus by hand.

## Where it is {#where}

- In Q: tap **Q**, then **{ui:Focus Peaking}**.
- In [Viewfinder Overlays](settings:settings.overlays.focusPeaking).
- In **{ui:Manual Tools}**, under **{ui:Live Aids}**. See [Manual Tools](topic:manual-tools).

## Choices {#choices}

It is on or off. It is {fact:overlays.default} until you turn it on. While it is on, two rows
show below it, for Photo and Video alike:

- [Peaking Color](settings:settings.overlays.peakingColor): {fact:peakingColor.choices},
  **{fact:peakingColor.default}** at first. Choose one your scene doesn't have: white marks are
  hard to see on bright parts. In Night Mode, the marks are always red.
- [Peaking Strength](settings:settings.overlays.peakingStrength): {fact:peakingStrength.choices},
  **{fact:peakingStrength.default}** at first. {ui:Low marks only the sharpest edges. High marks more.}
  High can help with a soft lens or low contrast, and can also mark edges that aren't in focus.

## Good to know {#notes}

- {ui:Live aids are measured on the preview, a few times a second, only while they show. Nothing is saved.}
- The marks are on the screen only, never in a photo or video. They hide with the controls unless you
  [keep them](topic:clean-view-tools).
- While you set an end of a focus bracket's range, the marks show even with the switch
  off, in the same color and strength. See [Bracketing](topic:bracketing).
- To check focus closer, also turn on [Magnify](topic:focus-aids#magnify).
