---
id: neutral-copies
title: How HEIF and JPEG copies are developed
summary: The app develops each HEIF and JPEG copy from the RAW with no tone curve, so copies look flat and low in contrast.
kind: reference
keywords: look, tone curve, contrast, flat, neutral, standard, log, picture style, profile, developed, copies
index: Development, of HEIF and JPEG copies = settings.copies.development; Look, of HEIF and JPEG copies (see); Tone curve > #what; Flat look (see); Standard look (see); Neutral development > #what
settings: settings.copies.development
screens: settings.copies.development
since: 1.2.0
claims: C3
related: viewfinder-preview, unprocessed, save-copies, picture-style-copies
tests: NeutralDevelopmentTests, DevelopmentOptionsTests, CopyRenderingTests, AppConfigurationTests, SettingsUITests
---

On a lens that saves RAW, the app develops each HEIF and JPEG copy from the RAW. There is
nothing to choose: every copy is developed the same way.

## What the app does {#what}

- {ui:Copies have no tone curve: closest to the sensor, so they look flat and low in contrast. Edit them to taste.}
- The app develops each copy from the same single frame, with no frames merged, and with
  noise reduction, sharpening and local tone mapping turned off.
- {ui:This changes only the HEIF and JPEG copies. The RAW is never changed.}

You can read this in [Settings](settings:settings.copies.development), under
**{ui:Settings section: Development}**.

## Good to know {#notes}

- Before version 1.2, a Look setting offered Standard, with a tone curve, and Flat, with none.
  Copies are now always developed as Flat was, and a stored or preset Standard is read the same
  way.
- A [picture style](topic:picture-style-copies) can add the standard tone curve before the
  style, with **{ui:Tone Curve with Styles}**.
- The viewfinder is a preview that iOS processes, so copies look flatter than it. See
  [The viewfinder is a preview](topic:viewfinder-preview).
- The size and color space of the copies are set apart. See
  [File options for HEIF and JPEG copies](topic:copy-file-options).
