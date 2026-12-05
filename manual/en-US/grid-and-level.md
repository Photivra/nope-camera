---
id: grid-and-level
title: Grid and Level
summary: Guide lines over the picture, and a level that shows when the camera is straight and taps when it is.
kind: reference
keywords: grid, rule of thirds, thirds, square, guide lines, composition, horizon, level, straight, tilt, spirit level, haptic, vibration, top down, flat lay
index: Grid = settings.overlays.grid; Grid Style = settings.overlays.gridStyle; Thirds > #grid; 4 × 4 > #grid; Square, grid > #grid; Level = settings.overlays.level; Horizon (see); Rule of thirds (see); Top-down level > #level; Grid, in Q > #grid = q.grid; Level, in Q > #level = q.level
settings: settings.overlays.grid, settings.overlays.gridStyle, settings.overlays.level
controls: q.grid, q.level
since: 1.0.0
related: viewfinder-overlays, accessibility-settings
tests: OverlayUITests, ViewfinderOverlayTests, LevelTapTests, LevelHapticUITests
---

{ui:Guide lines over the viewfinder. They aren't saved in the photo.}

## Grid {#grid}

- In Q: tap **Q**, then **{ui:Grid}**, and choose a style or **{ui:Off}**.
- In [Viewfinder Overlays](settings:settings.overlays.grid). While the grid is on,
  [Grid Style](settings:settings.overlays.gridStyle) shows below it.

The styles are **{ui:Thirds}**, **{ui:4 × 4}** and **{ui:Square}**, a centered square for
photos you crop square later. Until you choose one, the style is {fact:gridStyle.default}.

## Level {#level}

{ui:A horizon bar, or a two-axis level when you point straight down or straight up. On iPhone, you feel a tap when it's level. Uses the motion sensors only while it shows.}

- In Q: tap **Q**, then **{ui:Level}**.
- In [Viewfinder Overlays](settings:settings.overlays.level).

## Good to know {#notes}

- The grid and the level are {fact:overlays.default} until you turn them on.
- The level's tap waits while a sheet is open over the camera, and while the app isn't
  in front.
- With VoiceOver, the level says how far the camera is tilted.
