---
id: last-photo
title: Look at the last photo
summary: Open Photos from Last Photo, or the app's viewer of the photos you took since it opened, to zoom in and page through them.
kind: task
keywords: last photo, viewer, review, playback, thumbnail, zoom, preview, gallery, camera roll, photos app, touch and hold
index: Last Photo; Video, in the viewer > #notes; Clear, in the viewer > #notes; Last Photo Opens = settings.lastPhotoOpens; Photos, open from Last Photo > #open; Open Viewer > #open; Viewer (see); Open in Photos > #view; Close, in the viewer > #view; Details, in the viewer > #view; Photos couldn't be opened, in the viewer > #notes; Photos Couldn't Be Opened, on the camera > #notes; New Photo > #notes; Open Photos, beside the shutter > #notes; Zoom, in the viewer > #view
settings: settings.lastPhotoOpens
since: 1.0.0
related: whats-in-this-photo, whats-in-this-video, where-photos-go, take-a-photo
tests: PhotoViewerTests, VideoFactsTests, SessionPhotosTests, ClearReleasedPhotosTests, ThumbnailTests, PhotosOpenStatusTests, PhotoViewerUITests, LastPhotoTapTests, LastPhotoOpensUITests
---

The small picture beside the shutter is **{ui:Last Photo}**.

## Open Photos or the viewer {#open}

A tap on **{ui:Last Photo}** opens what [Last Photo Opens](settings:settings.lastPhotoOpens) chooses:

- **{ui:Last Photo Opens: Photos}**: the Photos app. Touch and hold to open the viewer instead,
  or use the VoiceOver action **{ui:Open Viewer}**. While the camera is busy, a tap doesn't leave
  the app.
- **{ui:Last Photo Opens: Viewer}**: the viewer of this session's photos.

## Choose what Last Photo opens {#choose}

In Settings › Screen, set [Last Photo Opens](settings:settings.lastPhotoOpens). A new install starts with {fact:lastPhoto.opensDefault}.

## View your photos {#view}

1. Open the viewer on the newest photo.
2. Swipe left or right to go to another photo.
3. Double-tap or pinch to zoom. Tap the photo to hide the controls.
4. Tap the facts ending in **{ui:Details}** to see
   [what's in this photo](topic:whats-in-this-photo) or
   [video](topic:whats-in-this-video), **{ui:Share…}** to
   [share it](topic:share-a-copy), or **{ui:Open in Photos}**.
5. Tap **{ui:Close}** or swipe down. Swiping is off while zoomed in or at the largest text sizes.

## Good to know {#notes}

- {ui:A screen-size preview, not the full photo.}
- Only the newest {fact:lastPhoto.previews} of the last {fact:lastPhoto.sessionLimit} keep a
  preview; older ones show **{ui:Saved in Photos}**. **{ui:Viewer: Clear}** there empties Last
  Photo until your next photo. Photos keeps them.
- A video shows its first frame and length. {ui:Play it in Photos. The app keeps no copy of the video.}
- After you change to Photo, a spinner stands here while your last video is still saving.
- If a new photo arrives, tap **{ui:New Photo}**.
- Leaving the app closes the viewer and empties Last Photo.
- The Lock Screen camera has no previews, **{ui:Share…}** or **{ui:Open in Photos}**, and
  Last Photo opens the viewer.
