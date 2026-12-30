---
id: remove-all-details
title: Remove All Optional Details
summary: One switch that saves each photo with only the details it needs to open, and nothing optional.
kind: reference
keywords: metadata, strip, remove, minimal, exif, clean, details, privacy
index: Remove All Optional Details = settings.details.removeAll; Fewest Details; Required Only (see Fewest Details); Custom, in Details in Each File
settings: settings.details.removeAll
since: 1.0.0
claims: C6
related: color-space-tags
tests: MetadataSettingsTests, MetadataPlanTests, SettingsUITests/testDetailsInEachPhotoPage
---

{ui:On: each photo and video keeps what it needs to open, plus what the separate switches below add. An entry the app doesn't recognize is kept and marked. Off: choose each item below.}

## Where it is {#where}

First on [Details in Each File](settings:settings.details.removeAll).

## Choices {#choices}

- **On**: no optional detail from the list is saved, Location included. The Settings row shows
  **{ui:Fewest Details}**.
- **Off**: you choose each detail. Turning it off turns no detail on by itself; you turn on
  each one you want. The row shows **{ui:Custom}**, or
  **{ui:Custom, Location On}** while Location is on.

It is {fact:details.removeAllDefault} until you change it.

## Good to know {#notes}

- Turning on any one detail turns this switch off. Turning this switch back on turns
  every detail off again.
- The details under **{ui:Always Saved}** stay in every photo either way. See
  [Choose the details in each file](topic:details-in-each-photo#always).
- This switch doesn't change {ui:Lens Correction Instructions} or {ui:Noise Data}, off until you
  turn them on, {ui:Preview in RAW Files}, on until you turn it off,
  [Color Space Tags](topic:color-space-tags) or [Sign Each File](topic:sign-each-photo).
