---
id: unprocessed
title: What "as little processing as the camera allows" means
summary: What the app turns off, what the device still does, and where the limits are listed.
kind: concept
keywords: unprocessed, natural, no filter, noise reduction, sharpening, tone mapping, flat, noisy
index: As little processing; Unprocessed photos; Noise reduction, turned off; Sharpening, turned off; Tone mapping, turned off
since: 1.0.0
claims: C1, C2, C3, C10
related: shoot-raw, look, processed-marker, honesty-screen, compare
tests: NeutralDevelopmentTests, ProcessedMarkerUITests, CapturePolicyTests
---

{ui:nope. saves each photo with as little processing as the camera allows, so it can look flatter or noisier at first.}

On a lens that can save RAW, each photo is one frame from the sensor, saved as a RAW file
(DNG). It is never ProRAW, and frames are never merged into it. A HEIF or JPEG copy, if you
choose one, is developed by the app from that RAW, with noise reduction, sharpening and local
tone mapping turned off. {ui:The HEIF and JPEG look in Settings changes only the copies nope. develops from the RAW. The RAW itself is never changed by it.}
See [Shoot RAW](topic:shoot-raw) and [Choose the look of copies](topic:look).

Where iOS supports it for a lens with RAW, the photo can be a frame the sensor exposed just
before your press registered. The app checks that each RAW photo
is one unprocessed frame before it saves it, and doesn't save one that isn't.

What the device still does: {ui:Even a RAW has passed through the camera's own electronics before any app gets it.}
On a lens that can't save RAW, the device processes the photo, and the camera says so before
you shoot. See [When a lens says Processed](topic:processed-marker).
{ui:Photos and other apps develop a RAW their own way when they show it. The file doesn't change.}

The [Honesty](settings:settings.honesty) page in Settings lists what the app never does, what
iOS may still do, and what no app can remove. See
[The Honesty screen](topic:honesty-screen).
