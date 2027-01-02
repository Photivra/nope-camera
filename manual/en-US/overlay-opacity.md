---
id: overlay-opacity
title: Overlay Opacity
summary: Choose how much of the picture shows through the controls, graphs and hints drawn over it.
kind: reference
keywords: opacity, transparency, transparent, see-through, background, solid, dim
index: Overlay Opacity > #where = settings.overlayOpacity; Transparency, of what is over the picture (see); Backgrounds, over the picture > #choices
settings: settings.overlayOpacity
screens: settings.overlayOpacity
since: 1.3.0
related: viewfinder-overlays, grid-and-level, appearance, night-mode
tests: OverlayOpacityTests, OverlayOpacityViewsTests, OverlayContrastUITests/testOverlayOpacityPage
---

The controls, graphs and hints over the picture have a background so you can read them. One
slider sets how solid those backgrounds are.

## Where it is {#where}

[Overlay Opacity](settings:settings.overlayOpacity) is under Screen in Settings. The page shows a
sample over a light and a dark picture.

## Choices {#choices}

- The slider goes from {fact:overlayOpacity.lowest}, almost clear, to 100%, solid.
- It is {fact:overlayOpacity.default} until you change it: the lowest value at which text is easy to
  read over any picture, whatever the app's colors are. Below it more of the picture shows, and
  text can be harder to read. At low values text and symbols get a thin edge that helps.
- **Use the Default (90%)** appears once you have moved the slider.

## Good to know {#notes}

- Only backgrounds change. Text and symbols stay solid.
- The quick menu (Q), the notices at the top and the messages of a paused camera are always solid.
- The grid, the level, frame guides, the focus square and focus peaking get fainter and
  stronger with the slider too. Zebras and false color don't change.
- While Night Mode, Reduce Transparency or Increase Contrast is on, backgrounds are solid
  whatever the slider says. Your value comes back when it is off.
- It applies in Photo, in Video and to the camera on the Lock Screen. Nothing in a saved photo or
  video changes. Presets don't hold it, and Factory Defaults returns it to
  {fact:overlayOpacity.default}.
