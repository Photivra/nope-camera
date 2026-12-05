---
id: file-names
title: File names
summary: A name the app gives a file holds the date and time only when the file holds them, and Neutral File Names makes every name random.
kind: reference
keywords: file name, filename, name, rename, random name, date in name, timestamp
index: File names; Neutral File Names > #neutral; Random file names > #rule; Filename (see)
since: 1.1.0
gate: file-names
related: share-a-copy, details-in-each-photo, where-photos-go
tests: ExportFileNameTests, ShareCopyTests
---

> **Draft.** Written from the design before group G was built. Confirm against the built group, then ship the gate.

## The rule {#rule}

A name the app gives a file holds the date and time only when the file itself holds the Date
and Time detail. Otherwise the name is random, and new each time, so two copies of one photo
can't be matched by their names. The two files of a RAW pair share one name.

With the default details, no name the app gives holds a date. A copy without optional details
never does.

## Where you see it {#where}

In the share step and its summary. See [Share a copy](topic:share-a-copy).

::: gate photos-file-names
The app gives each photo it saves to Photos a name by the same rule. Photos may show or keep a
name of its own.
:::

## Neutral File Names {#neutral}

**Neutral File Names** is on [Details in Each Photo](settings:settings.details), under Date
and Time. With it on, every name the app gives is random, also for a file that holds the date.

- It is off until you turn it on.
- Remove All Optional Details doesn't change it: a name isn't a detail in the file.
- Presets don't hold it.
