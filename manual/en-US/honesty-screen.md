---
id: honesty-screen
title: The Honesty screen
summary: One page in Settings that lists what the app never does, what iOS may still do, and what no app can remove.
kind: concept
keywords: honesty, limits, claims, promises, what it does, ios, icloud, noise pattern, source code
index: Honesty = settings.honesty; What the App Never Does > #never; What Video Formats Still Process > #video = settings.honesty.video; What iOS May Still Do > #ios; What No App Can Remove > #limits; Lenses Never Switch on Their Own = settings.honesty.closeUpFocus
settings: settings.honesty, settings.honesty.video, settings.honesty.closeUpFocus
screens: settings.honesty
since: 1.0.0
claims: C4, C10
related: unprocessed, no-connections, details-in-each-photo, about-and-licenses, assistant-access, focus-on-faces
tests: HonestyVideoRowTests, DeviceFeedbackTests/theCloseUpStatementNamesTheUltraWideLensOnlyWhereItCanFocus, DeviceFeedbackUITests/testAboutCloseUpFocusOpensTheHonestyEntry, ComparisonUITests/testHonestyScreenSaysTheComparisonPhotoIsNeverSaved, NopeAppUITests
---

The Honesty screen in [Settings](settings:settings.honesty) lists short entries in parts.

## What the App Never Does {#never}

Also what the app does only if you turn it on. It starts with **{ui:No Network}**: {ui:Photivra Nope Camera contains no networking code and makes no network connections.} To confirm it, see [Check that the app makes no connections](topic:no-connections).

**{ui:No AI Image Processing}**: {ui:Photivra Nope Camera adds no AI image processing. It has no machine-learning models, no AI enhancement and no generated pixels. A RAW photo is one frame from the sensor. A HEIF or JPEG copy is developed by the app from that same single frame, with no frames merged. On a lens that can't save RAW, the phone processes the photo before the app receives it; the app can't turn that off or say what it includes. The camera also processes video before the app receives it. The comparison shot is the phone's fully processed photo, on purpose.}

## What Video Formats Still Process {#video}

On a device that records video: what the camera still does to each format, and what happens to the sound and the temporary file.

## What iOS May Still Do {#ios}

What the system and Photos may do, which the app can't change. The last entry is about the
[Shutter Sound](topic:shutter-sound).

## What No App Can Remove {#limits}

Limits no camera app avoids, such as a sensor's faint noise pattern.

## From the camera {#camera}

**{ui:About Close-Up Focus}** on the camera opens **{ui:Lenses Never Switch on Their Own}**. See [Close-Up, Far Focus and Magnify](topic:focus-aids).
