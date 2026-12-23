---
id: honesty-screen
title: The Honesty screen
summary: One page in Settings that lists what the app never does, what iOS may still do, and what no app can remove.
kind: concept
keywords: honesty, limits, claims, promises, what it does, ios, icloud, noise pattern, source code
index: Honesty = settings.honesty; What the App Never Does > #never; What iOS May Still Do > #ios; What No App Can Remove > #limits; Lenses Never Switch on Their Own = settings.honesty.closeUpFocus
settings: settings.honesty, settings.honesty.closeUpFocus
screens: settings.honesty
since: 1.0.0
claims: C4, C10
related: unprocessed, no-connections, details-in-each-photo, about-and-licenses, assistant-access, focus-on-faces
tests: DeviceFeedbackTests/theCloseUpStatementNamesTheUltraWideLensOnlyWhereItCanFocus, DeviceFeedbackUITests/testAboutCloseUpFocusOpensTheHonestyEntry, ComparisonUITests/testHonestyScreenSaysTheComparisonPhotoIsNeverSaved, NopeAppUITests
---

The Honesty screen in [Settings](settings:settings.honesty) lists short entries in three parts.

## What the App Never Does {#never}

**{ui:What the App Never Does}** also lists what the app does only if you turn it on. It starts with **{ui:No Network}**: {ui:Photivra Nope Camera contains no networking code and makes no network connections.} See [Check that the app makes no connections](topic:no-connections).

**{ui:No AI Image Processing}**: {ui:Photivra Nope Camera adds no AI image processing. It has no machine-learning models, no AI enhancement and no generated pixels. A RAW photo is one frame from the sensor. A HEIF or JPEG copy is developed by the app from that same single frame, with no frames merged. On a lens that can't save RAW, the phone processes the photo before the app receives it; the app can't turn that off or say what it includes. The camera also processes video before the app receives it. The comparison shot is the phone's fully processed photo, on purpose.}

## What iOS May Still Do {#ios}

**{ui:What iOS May Still Do}** lists what the system and Photos may do, which the app can't change.
Its last entry is **{ui:The Shutter Sound}**; see [Shutter Sound](topic:shutter-sound).

## What No App Can Remove {#limits}

**{ui:What No App Can Remove}** lists limits no camera app avoids, such as a sensor's noise pattern.

## From the camera {#camera}

When the camera suggests that a subject may be too close, its **{ui:About Close-Up Focus}** button opens this page at **{ui:Lenses Never Switch on Their Own}**. See [Close-Up, Far Focus and Magnify](topic:focus-aids).
