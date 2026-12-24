---
id: where-photos-go
title: Where your photos go
summary: Every photo goes into the Photos app, and the app can add photos there but can't see the ones already in your library.
kind: concept
keywords: photos app, library, camera roll, saved, gallery, older photos, add only, permission
index: Photos app; Camera roll (see); Library, Photos (see); Older photos > #older
since: 1.0.0
claims: C8
related: last-photo, paired-with-raw, open-raw-files, camera-access, no-connections
tests: PhotoSaverTests, PhotoKitMappingTests, SessionPhotosTests
---

Each photo you take is added to the Photos app. When you also save a copy, the RAW file and
one copy are added as one photo; see [Paired with RAW](topic:paired-with-raw) for which copy Photos keeps with the
RAW.

## Why the app can't show older photos {#older}

{ui:Photivra Nope Camera asks to add photos and videos, never to read them. With that permission, iOS doesn't let the app see or change what is in your library. The small pictures the app shows of the photos and videos you just took are kept in memory only, until the app closes. So each time the app opens, the Last Photo spot starts with a button that opens the Photos app.}

To see a photo you took earlier, open the Photos app. Before your first photo, the spot
beside the shutter has a button for it, **{ui:Open Photos}**. To work with the RAW file, see
[Open your RAW files in other apps](topic:open-raw-files).

## While the app is open {#session}

The photos you take while the app is open are also in the
[Last Photo viewer](topic:last-photo), and their details are in
[What's in This Photo](topic:whats-in-this-photo).
