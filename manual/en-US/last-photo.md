---
id: last-photo
title: Look at the last photo
summary: Open the photos you took since the app opened, zoom in, page through them, and open them in Photos.
kind: task
keywords: last photo, viewer, review, playback, thumbnail, zoom, preview, gallery, camera roll
index: Last Photo; Viewer (see); Open in Photos > #view; Close, in the viewer > #view; Details, in the viewer > #view; Photos couldn't be opened, in the viewer > #notes; Photos Couldn't Be Opened, on the camera > #notes; New Photo > #notes; Open Photos, beside the shutter > #notes; Zoom, in the viewer > #view
since: 1.0.0
related: whats-in-this-photo, where-photos-go, take-a-photo
tests: PhotoViewerTests, SessionPhotosTests, ThumbnailTests, PhotosOpenStatusTests, PhotoViewerUITests
---

The small picture beside the shutter is **{ui:Last Photo}**. It shows the photos you took
since the app opened.

## View your photos {#view}

1. Tap **{ui:Last Photo}**. The viewer opens on the newest photo.
2. Swipe left or right to go to another photo.
3. Double-tap or pinch to zoom in. Double-tap again to zoom out.
4. Tap the photo to hide or show the controls.
5. Tap the facts ending in **{ui:Details}** to see
   [what's in this photo](topic:whats-in-this-photo), **{ui:Share…}** to
   [share it](topic:share-a-copy), or **{ui:Open in Photos}** to open the Photos app.
6. Tap **{ui:Close}**, which is where Last Photo was at most text sizes, or swipe down to
   return to the camera. The swipe is off while zoomed in and at the largest text sizes.

## Good to know {#notes}

- {ui:A screen-size preview, not the full photo.} The full photo is in Photos.
- The viewer keeps the last {fact:lastPhoto.sessionLimit} of this session. Only the newest
  {fact:lastPhoto.previews} keep a preview; older ones show a note instead.
- If a new photo arrives while you look at an older one, tap **{ui:New Photo}**.
- If **{ui:Share…}** is dimmed, a note says why.
- If Photos doesn't open, the viewer says {ui:Photos couldn't be opened.} until Photos opens,
  you take a photo or the viewer closes. After **{ui:Open Photos}**, the camera shows
  **{ui:Photos Couldn't Be Opened}**.
- When you leave the app, the viewer closes and the previews are cleared from memory.
  See [Where your photos go](topic:where-photos-go).
- In the Lock Screen camera there are no previews, no **{ui:Share…}** and no
  **{ui:Open in Photos}**.
