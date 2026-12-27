---
id: neutral-copies
title: How HEIF and JPEG copies are developed
summary: The app develops each HEIF and JPEG copy from the RAW with no tone curve, so copies look flat and low in contrast.
kind: reference
keywords: look, tone curve, contrast, flat, neutral, standard, log, picture style, profile, developed, copies, brighter, darker, exposure
index: Development, of HEIF and JPEG copies = settings.copies.development; Look, of HEIF and JPEG copies (see); Tone curve > #what; Flat look (see); Standard look (see); Neutral development > #what
settings: settings.copies.development
screens: settings.copies.development
since: 1.2.0
claims: C3
related: viewfinder-preview, unprocessed, save-copies, picture-style-copies, copies-lens-correction
tests: NeutralDevelopmentTests, DevelopmentOptionsTests, CopyRenderingTests, AppConfigurationTests, SettingsUITests
---

On a lens that saves RAW, the app develops each HEIF and JPEG copy from the RAW,
always the same way.

## What the app does {#what}

- {ui:Copies have no tone curve: closest to the sensor, so they look flat and low in contrast. Edit them to taste.}
- Local tone mapping is off too.
- {ui:This changes only the HEIF and JPEG copies. The RAW is never changed.}

You can read this in [Settings](settings:settings.copies.development), under
**{ui:Settings section: Development}**.

## Why the RAW can look brighter {#brighter}

{ui:A RAW can look brighter than its HEIF and JPEG copies, though the exposure is the same. Photos and other apps add contrast to a RAW when they show it.}
With [Lens Correction Instructions](settings:settings.details.lensCorrections) on, apps can also
correct a RAW's darker corners.

{ui:For a clean start to your edit, the app leaves the RAW data unmodified and saves the copies at maximum quality. It adds no contrast, noise reduction or sharpening to them, unless you choose a LUT.}

## Good to know {#notes}

- Before version 1.2, a Look setting offered Standard, with a tone curve, and Flat, with none.
  Copies are now always developed as Flat was, also with a stored or preset Standard.
- A [LUT](topic:picture-style-copies) can add the standard tone curve before the
  LUT, with **{ui:Tone Curve with LUTs}**.
- iOS processes the viewfinder's preview, so copies look flatter than it. See
  [The viewfinder is a preview](topic:viewfinder-preview).
- [Lens Correction](topic:copies-lens-correction) is your choice.
- The size and color space of the copies are set apart. See
  [File options for HEIF and JPEG copies](topic:copy-file-options).
