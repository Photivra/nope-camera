---
id: paired-with-raw
title: Paired with RAW
summary: Each file is saved as its own photo, unless you pair a copy with the RAW.
kind: reference
keywords: combine, separate, embed, pair, paired, none, raw plus jpeg, raw and heif, two photos, three photos, duplicate, alternate
index: Paired with RAW = settings.formats.pairedWithRAW; Two photos for one shot (see); Separate photos (see)
settings: settings.formats.pairedWithRAW
screens: settings.formats.pairedWithRAW
since: 1.0.0
related: shoot-raw, picture-style-copies, save-photos-to-a-drive
tests: PhotoKitMappingTests, CaptureSettingsTests
---

Each file you save is its own photo in Photos: RAW and HEIF add two photos for every shot, and
RAW, HEIF and JPEG add three. This setting can keep the RAW and one copy together instead.

## Where it is {#where}

In [Settings](settings:settings.formats.pairedWithRAW), on the Formats page. It shows while RAW and
a copy are on, on a device that can save RAW. See
[Save a HEIF or JPEG copy](topic:save-copies).

## Choices {#choices}

{ui:None: each file is a separate photo. HEIF or JPEG: that copy and the RAW are one photo, and Photos shows the copy.}

- The default is {fact:pairedWithRAW.default}.
- HEIF and JPEG are listed only while that format is on.
- With both on, the copy you didn't choose is a photo of its own.
- If you turn off the chosen format, nothing is paired.

## Where a LUT shows {#styles}

- **{ui:Paired with RAW: none}**: in the HEIF and JPEG photos. Photos shows the RAW without the LUT.
- **HEIF** or **JPEG**: in the paired photo, because Photos shows its copy.

## Good to know {#notes}

- The files are the same either way.
- On an external drive every file is separate; this setting is only for Photos.
- Photos you already took stay as they are.
- If the two files can't be added together, the RAW and the copy are saved as separate
  photos instead.
