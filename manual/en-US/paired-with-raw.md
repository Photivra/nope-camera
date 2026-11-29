---
id: paired-with-raw
title: Paired with RAW
summary: Which copy Photos keeps together with the RAW when you save RAW, HEIF and JPEG.
kind: reference
keywords: pair, paired, raw plus jpeg, raw and heif, two photos, duplicate, alternate
index: Paired with RAW = settings.formats.pairedWithRAW; Two photos for one shot (see)
settings: settings.formats.pairedWithRAW
screens: settings.formats.pairedWithRAW
since: 1.0.0
related: shoot-raw
tests: PhotoKitMappingTests, CaptureSettingsTests
---

When you save RAW and a copy, Photos keeps them together as one photo. With RAW, HEIF and
JPEG all on, only one copy can be kept with the RAW; this setting chooses which.

## Where it is {#where}

In [Settings](settings:settings.formats.pairedWithRAW), on the Formats page. It shows only while
RAW, HEIF and JPEG are all on, on a device that can save RAW. See
[Save a HEIF or JPEG copy](topic:save-copies).

## Choices {#choices}

- **HEIF**. This is the default, {fact:pairedWithRAW.default}.
- **JPEG**.

{ui:Photos keeps one copy with the RAW as a single photo. The other copy is saved as a separate photo.}

## Good to know {#notes}

- With RAW and one copy, that copy is always the one kept with the RAW.
- Without RAW, each copy is a photo of its own.
- If the two files can't be added together, for example while the iPhone is locked, the
  RAW and the copy are saved as separate photos instead. The files are the same either way.
