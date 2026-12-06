---
id: find-a-setting
title: Find a setting
summary: Search Settings by name or by the words you use, and see which camera controls match too.
kind: task
keywords: search, find, settings search, where is, look up
index: Search, in Settings; Settings search; On the Camera, in search results > #results; In Settings, in search results > #results
since: 1.0.0
related: presets, quick-menu
tests: SettingsSearchTests, SettingsUITests/testSettingsSearchFindsLocationByKeyword, SettingsUITests/testSettingsSearchPointsToCamera, SettingsUITests/testSettingsSearchNoResults, NightSearchUITests
---

Settings has a search field at the top. It finds a setting by its name, and by words people
often use for it, such as "torch" for {ui:Light} or "timer" for {ui:Self-Timer}.

## Search {#search}

1. Tap **Q**, then **{ui:Settings}**.
2. Type in the search field at the top of Settings.
3. Tap a setting in the results. Settings opens its page, at that setting.
4. If it opened a page, go back to return to your results.

## The results {#results}

- **{ui:On the Camera}** lists controls that are on the camera, not in Settings, with where
  they are: **{ui:In Q}**, **{ui:On the camera, above the shutter}** or
  **{ui:On the camera, beside the lenses}**. Close Settings to use them.
- Settings follow, each with the group or page it is on. The header **{ui:In Settings}**
  shows only when camera results are listed too.

## Good to know {#notes}

- A result has every word you typed. When nothing has every word, results with any of them
  are listed.
- Case and accents don't matter.
- A setting this device doesn't offer is not listed.
- A notice at the top of Settings can say that the Lock Screen camera hasn't received a
  change. See [When the Lock Screen camera hasn't received a changed setting](topic:lock-screen-settings).
- In Night Mode the search field is red, like the rest of Settings. See
  [Night Mode](topic:night-mode).
