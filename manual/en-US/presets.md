---
id: presets
title: Presets
summary: Save every setting under a name, apply it later with one tap, or go back to Factory Defaults.
kind: task
keywords: preset, presets, profile, saved settings, reset, restore, defaults, factory, custom mode
index: Presets = settings.presets; Presets, in Q = q.presets; Factory Defaults = settings.presets.factoryDefaults; Save Current Settings = settings.presets.saveCurrent; Undo, after a preset > #apply; Reset all settings (see)
settings: settings.presets, settings.presets.factoryDefaults, settings.presets.saveCurrent
controls: q.presets
screens: settings.presets, sheet.presets
since: 1.0.0
related: find-a-setting, quick-menu, assistant-access
tests: SettingsPresetsTests, RememberedDriveTests, PresetsUITests
---

{ui:A preset saves your settings, theme, lens, exposure and drive mode. Location still asks for access.}

Open [Presets](settings:settings.presets) in Settings, or tap **Q**, then **{ui:Presets}**.

## Save a preset {#save}

1. Set the camera and Settings as you want them.
2. In Presets, tap **{ui:Save Current Settings}**.
3. Type a name, of up to {fact:presets.nameLength} characters. Tap **{ui:Save}**.

## Apply a preset {#apply}

1. In Presets, under **{ui:Apply a Preset}**, tap the preset's name.
2. Presets shows that the preset was applied, with anything it couldn't apply as saved.
   To go back, tap **{ui:Undo}**.

**{ui:Factory Defaults}**: {ui:Resets your settings. Keeps saved presets.}

## Rename or delete a preset {#rename}

1. Tap the **…** button beside the preset, or swipe left on it.
2. Choose **{ui:Rename}** or **{ui:Delete}**.

{ui:Deleting a preset doesn't change your current settings.}

## Good to know {#notes}

- {ui:The app doesn't sync or send presets. Device backups include them.}
- {ui:The camera is taking photos. Try again when it's done.} It shows when you apply a preset
  during a countdown, burst or series.
- Presets save the timer's delay and burst speed.
- Presets don't hold nine settings: [Assistant Access](topic:assistant-access),
  [Shutter Sound](topic:shutter-sound), **{ui:When Sharing}**, **{ui:Neutral File Names}**,
  [Shooting Modes](topic:shooting-modes), [Overlay Opacity](topic:overlay-opacity),
  [which manual controls show](topic:manual-controls-shown), the tools
  [kept in clean view](topic:clean-view-tools) and
  [Last Photo Opens](topic:last-photo#choose).
  In the app, **{ui:Factory Defaults}** resets all but Neutral File Names, and turns Shutter
  Sound on.
- Without a lens like the preset's, the lens stays, and values the lens can't use
  change to ones it supports. Presets says so.
