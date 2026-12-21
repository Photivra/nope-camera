---
id: remove-all-details
title: Remove All Optional Details
summary: One switch that saves each photo with only the details it needs to open, and nothing optional.
kind: reference
keywords: metadata, strip, remove, minimal, exif, clean, details, privacy
index: Remove All Optional Details = settings.details.removeAll; Required Only; Custom, in Details in Each Photo
settings: settings.details.removeAll
since: 1.0.0
claims: C6
related: standard-file-tags
tests: MetadataSettingsTests, MetadataPlanTests, SettingsUITests/testDetailsInEachPhotoPage
---

{ui:On: each photo keeps only what it needs to open. Off: choose each item below.}

## Where it is {#where}

First on [Details in Each Photo](settings:settings.details.removeAll).

## Choices {#choices}

- **On**: no optional detail is saved, Location included. The Settings row shows
  **{ui:Required Only}**.
- **Off**: you choose each detail. Turning it off turns no detail on by itself; you turn on
  each one you want. The row shows **{ui:Custom}**, or
  **{ui:Custom, Location On}** while Location is on.

It is {fact:details.removeAllDefault} until you change it.

## Good to know {#notes}

- Turning on any one detail turns this switch off. Turning this switch back on turns
  every detail off again.
- The details under **{ui:Always Saved}** stay in every photo either way. See
  [Choose the details in each photo](topic:details-in-each-photo#always).
- This switch doesn't change [Standard File Tags](topic:standard-file-tags) or
  [Sign Each Photo](topic:sign-each-photo).
