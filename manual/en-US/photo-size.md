---
id: photo-size
title: Photo Size
summary: The size of photos from lenses that can't save RAW and offer more than one size.
kind: reference
keywords: megapixels, mp, resolution, 48 mp, 12 mp, pixels, large photos, file size
index: Photo Size = settings.photoSize; Megapixels (see); Resolution (see)
settings: settings.photoSize
screens: settings.photoSize
needs: offersPhotoSize
since: 1.0.0
related: processed-marker, lenses
tests: CaptureSettingsUITests/testPhotoSizeOfALensWithoutRAW, CaptureSettingsUITests/testNoPhotoSizeRowWhenEveryLensHasRAW, CaptureSettingsTests, LensCatalogTests, QualityMenuOrderTests, SettingsRowAlignmentUITests/testPhotoSizeRowsAlignAndListTheLargestFirst, PhotoSizeWhileBusyTests, PhotoSizeWhileBusyUITests/testPhotoSizeIsDimmedWithItsReasonDuringACountdown, PhotoSizeWhileBusyUITests/testTheSizePageClosesWhenASeriesStartsAndReturnsAfterIt
---

Some lenses can't save RAW and can take photos at more than one size. Photo Size sets the
size for each of them. Lenses that save RAW are not listed.

## Where it is {#where}

In [Settings](settings:settings.photoSize). The row shows only on a device with such a lens.
Its value is **{ui:Photo size: Default}** while every lens is at its default size, and
**{ui:Photo size: Custom}** otherwise.

## Choices {#choices}

Each lens has its own row; tap it to see that lens's sizes, largest first. Each size is
shown in megapixels (MP), with its width and height in pixels. The default is
{fact:photoSize.default}. A larger size has more pixels and bigger files.

## Good to know {#notes}

- While a self-timer countdown, burst, interval series, Astro run or focus bracket is under way,
  the sizes are dimmed and the page says why: a new size restarts the camera. A size chosen
  while a photo is taken or saved is applied once it is saved.
- To see whether a lens saves RAW, look at the format at the top of the camera. See
  [Devices and what each supports](topic:devices).
