---
id: photo-not-saved
title: A photo was not saved
summary: What each message about a photo that wasn't taken or saved means, and what to do about it.
kind: problem
keywords: not saved, failed, error, try again, photos access, photo library, blank, lost photo, missing photo
index: Not saved, message; Try Again, after a failed photo; Photos access, allowing > #access; Saving, beside the shutter > #saving
since: 1.0.0
claims: C6, C8
related: camera-access, warnings, where-photos-go
tests: PhotoSaverTests, MetadataVerifierTests, CameraModelTests, SaveQueueUITests/testSeveralPhotosNotSavedAreReportedOnce
---

## What you see {#see}

A message near the top of the picture says what went wrong, with **{ui:Try Again}** or
**{ui:Open Settings}** when one can help.

## What each message means {#messages}

- **{ui:The photo wasn't taken. Try again.}**
- **{ui:No photo was taken: the camera is paused.}**
- **{ui:No photo was taken: the camera sent a blank picture.}** The app restarts the camera and tries once more by itself. If that fails, switch lenses or reopen the app.
- **{ui:Not saved: the photo couldn't be developed. Try again.}**
- **{ui:Not saved: Photivra Nope Camera couldn't confirm that the photo holds only the details you chose.}**
- **{ui:Not saved: the photo library couldn't add the photo. Try again.}**
- **{ui:No photos were taken: the camera wasn't ready for the bracket. Try again.}**
- **{ui:Not saved: this version of the app can't save photos.}**
- "Bracket stopped:" and the number of photos saved, then the reason: a frame of an exposure bracket couldn't be saved. Only **{ui:Dismiss}** is offered.
- How many of several waiting photos weren't saved, then the reason. The others are in
  Photos.
- **{ui:Photo Not Saved}**, in the last photo's viewer: a photo taken while it was open wasn't saved. Tap it to go back to the camera, which says why.

## If the app isn't allowed to add photos {#access}

**{ui:Not saved: nope. isn't allowed to add photos. You can allow it in the Settings app.}** Tap **{ui:Open Settings}** to allow it.

## Good to know {#saving}

A ring by the shutter means a photo is saving; a warning triangle, that it wasn't saved.
