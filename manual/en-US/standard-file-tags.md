---
id: standard-file-tags
title: Standard File Tags
summary: The fixed tags the photo file standard asks for, such as version numbers and the color space.
kind: reference
keywords: exif version, flashpix, color space, gps version, standard, tags, required, minimal
index: Standard File Tags = settings.details.standardFileTags; Exif version (see); Flashpix version (see)
settings: settings.details.standardFileTags
screens: settings.details.standardFileTags
since: 1.0.0
claims: C6
related: details-in-each-photo, remove-all-details
tests: StandardFileTagsTests, StandardFileTagsUITests
---

Standard File Tags are fixed values that the photo file standard asks for, such as
version numbers and the color space.

## Where it is {#where}

On [Details in Each Photo](settings:settings.details.standardFileTags), below the other
details.

## Choices {#choices}

- **On**: a HEIF or JPEG copy gets the standard's version numbers and color space
  values. A photo with a location also gets the version of the location tags. A RAW file
  with no date taken gets the standard's value for an unknown date.
- **Off**: files leave these values out, for the smallest set of details.

It is {fact:standardFileTags.default} until you turn it off.

## Good to know {#notes}

- A value the file already has is kept either way.
- This switch is separate from **{ui:Remove All Optional Details}**: turning that on or off
  doesn't change it.
