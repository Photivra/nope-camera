---
id: color-space-tags
title: Color Space Tags
summary: The tags that name the color space of HEIF and JPEG copies, and the other fixed tags in your files.
kind: reference
keywords: exif version, flashpix, color space, components configuration, standard file tags, standard, tags, required
index: Color Space Tags = settings.details.colorSpaceTags; Exif version (see); Flashpix version (see); Standard file tags (see)
settings: settings.details.colorSpaceTags
screens: settings.details.colorSpaceTags
since: 1.3.0
claims: C6
related: details-in-each-photo, remove-all-details
tests: StandardFileTagsTests, StandardFileTagsUITests
---

{ui:The tags that name the color space and the order of the color channels in HEIF and JPEG copies. Off: the app doesn't add them, though the photo file standard asks for them. The color profile is always saved.}

## Where it is {#where}

On [Details in Each File](settings:settings.details.colorSpaceTags), below the other
details.

## Choices {#choices}

- **On**: a HEIF or JPEG copy gets both tags.
- **Off**: the app doesn't add them. A picture still opens.

It is {fact:colorSpaceTags.default} until you turn it off. If you turned off Standard File
Tags in an earlier version, it is off.

## Good to know {#notes}

- A value the file already has is kept either way.
- The switch changes nothing in a RAW file or a video.
- This switch is separate from **{ui:Remove All Optional Details}**: turning that on or off
  doesn't change it.

## The exact tags {#tags}

Color Space Tags adds these to HEIF and JPEG copies:

- **ComponentsConfiguration**: 1 2 3 0 (Y, Cb, Cr).
- **ColorSpace**: 1 for an sRGB copy, in HEIF and JPEG. 65535 (uncalibrated) for a
  Display P3 copy, in HEIF only.

These fixed tags have no switch of their own. None of them says anything about you:

- **ExifVersion** (0232) and **FlashpixVersion** (0100) are in every HEIF and JPEG copy.
- **GPSVersionID** (2.3.0.0) is in every photo with a [location](topic:location).
- **DateTime** holds only blanks and colons in a RAW file while
  [Date and Time Taken](settings:settings.details.dateAndTime) is off.
