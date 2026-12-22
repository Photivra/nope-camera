---
id: unprocessed
title: What "as little processing as the camera allows" means
summary: What the app turns off, what the device still does, and where the limits are listed.
kind: concept
keywords: unprocessed, natural, no filter, noise reduction, sharpening, tone mapping, flat, noisy
index: As little processing; Unprocessed photos; Noise reduction, turned off; Sharpening, turned off; Tone mapping, turned off
since: 1.0.0
claims: C1, C2, C3, C10
related: viewfinder-preview, shoot-raw, neutral-copies, processed-marker, honesty-screen, compare
tests: NeutralDevelopmentTests, ProcessedMarkerUITests, CapturePolicyTests
---

{ui:Photivra Nope Camera saves each photo with as little processing as the camera allows, so it can look flatter or noisier at first.}

With RAW on, as it is from the start, each photo from a lens that can save RAW is one frame
from the sensor, saved as a RAW file (DNG). It is one frame, never several frames merged into one. You can also save HEIF
or JPEG, or save them in place of the RAW: the app develops each copy from the same single
frame, with no frames merged and, by default, no tone curve, and with noise reduction, sharpening and local
tone mapping turned off.
See [Shoot RAW](topic:shoot-raw) and [How HEIF and JPEG copies are developed](topic:neutral-copies).

Where iOS supports it on a lens with RAW, the photo can be a frame exposed just before your press registered. The app checks that each RAW photo
is one unprocessed frame, and doesn't save one that isn't.

What the device still does: {ui:Even a RAW has passed through the camera's own electronics before any app gets it.}
On a lens that can't save RAW, the device processes the photo, and the camera says so before
you shoot. See [When a lens says Processed](topic:processed-marker).
{ui:Photos and other apps develop a RAW their own way when they show it. The file doesn't change.}

The [Honesty](settings:settings.honesty) page in Settings lists what the app never does, what
iOS may still do, and what no app can remove. See
[The Honesty screen](topic:honesty-screen).
