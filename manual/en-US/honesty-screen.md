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
tests: DeviceFeedbackUITests/testHonestyEntriesInBothForms, DeviceFeedbackUITests/testAboutCloseUpFocusOpensTheHonestyEntry, ComparisonUITests/testHonestyScreenSaysTheComparisonPhotoIsNeverSaved, NopeAppUITests
---

The Honesty screen is in [Settings](settings:settings.honesty). It says, in short entries, what the app does and doesn't do, and where its limits are. Each entry is a heading and a few sentences. The page has three parts.

## What the App Never Does {#never}

**{ui:What the App Never Does}** lists what the app itself never does, and what it does only if you turn it on. It starts with **{ui:No Network}**: {ui:Photivra Nope Camera contains no networking code and makes no network connections.} Its **{ui:Check It Yourself}** entry says how to confirm that; see [Check that the app makes no connections](topic:no-connections).

## What iOS May Still Do {#ios}

**{ui:What iOS May Still Do}** lists what the system, Photos and other Apple features may do with your photos and your device. The app can't change these. {ui:iOS itself, for example iCloud Photos, makes its own connections.}
Its last entry, **{ui:The Shutter Sound}**, is about the sound iOS plays; see
[Shutter Sound](topic:shutter-sound).

## What No App Can Remove {#limits}

**{ui:What No App Can Remove}** lists limits that no camera app can get around, such as the faint noise pattern every camera sensor leaves in its photos.

## From the camera {#camera}

When the camera suggests that a subject may be too close to focus, its **{ui:About Close-Up Focus}** button opens this page at **{ui:Lenses Never Switch on Their Own}**. See [Close-Up, Far Focus and Magnify](topic:focus-aids).
