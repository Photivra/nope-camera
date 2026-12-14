---
id: copy-file-options
title: File options for HEIF and JPEG copies
summary: Compression, HEIF bit depth, color space and size of the copies, and Restore Defaults.
kind: reference
keywords: quality, compression, bit depth, 10-bit, 8-bit, color space, color profile, p3, srgb, resize, resolution, smaller files
index: HEIF and JPEG Copies = settings.copies; HEIF Compression > #compression = settings.copies.heifCompression; JPEG Compression > #compression = settings.copies.jpegCompression; HEIF Bit Depth > #bit-depth = settings.copies.heifBitDepth; Color Space > #color-space = settings.copies.colorSpace; Display P3 > #color-space; sRGB > #color-space; Copy Size > #copy-size = settings.copies.copySize; Restore Defaults, for copies > #restore = settings.copies.restoreDefaults; Quality, of copies (see)
settings: settings.copies, settings.copies.heifCompression, settings.copies.heifBitDepth, settings.copies.jpegCompression, settings.copies.colorSpace, settings.copies.copySize, settings.copies.restoreDefaults
screens: settings.copies
since: 1.0.0
related: save-copies, look
tests: FileOptionsTests, EncodingSettingsTests, QualityMenuOrderTests, SettingsUITests/testCopiesPageWithRAWOnly, SettingsMenuOpenUITests/testFilesRowsStayDrawnWhileTheirMenusAreOpen
---

These options change only the HEIF and JPEG copies. They are in
[HEIF and JPEG Copies](settings:settings.copies), with the [look](topic:look). While only
RAW is saved, the page starts with
{ui:No HEIF or JPEG copy is saved now. Turn one on in Formats.}
The compression, bit depth and size menus list the highest quality first.

## Compression {#compression}

**{ui:HEIF Compression}** and **{ui:JPEG Compression}**: **{ui:Maximum Quality}**,
**{ui:High Quality}** or **{ui:Medium Quality}**, then, set apart at the end,
**{ui:System Default}**, where the system's encoder chooses a quality Apple doesn't publish.
{ui:Lower quality makes smaller files, with visible compression in fine detail.}
HEIF starts at {fact:copies.heifCompressionDefault}, JPEG at {fact:copies.jpegCompressionDefault}.

## HEIF Bit Depth {#bit-depth}

**{ui:10-bit}** or **{ui:8-bit}**; the default is {fact:copies.heifBitDepthDefault}.
{ui:10-bit keeps smoother gradients. 8-bit files are smaller.}

## Color Space {#color-space}

{fact:copies.colorSpaces}; the default is {fact:copies.colorSpaceDefault}.
{ui:Display P3 keeps the camera's colors. sRGB suits sites and screens that show only sRGB; colors outside it are clipped.}

## Copy Size {#copy-size}

- **{ui:Full Size}**: the same width and height as the RAW.
- **{ui:Half Size}**: half the width and height.
- **{ui:Quarter Size}**: a quarter of the width and height.

The default is {fact:copies.copySizeDefault}.
{ui:Smaller copies are quicker to share and take less space. The RAW keeps every pixel.}

## Restore Defaults {#restore}

**{ui:Restore Defaults}** shows when an option is not at its default. It sets the options
on this page back, and leaves the look as it is.
