---
id: photo-not-saved
title: A photo was not saved
summary: What each message about a photo that wasn't taken or saved means, and what to do about it.
kind: problem
keywords: not saved, failed, error, try again, photos access, photo library, blank, lost photo, missing photo
index: Not saved, message; Try Again, after a failed photo; Photos access, allowing > #access; Saving…, beside the shutter > #saving
since: 1.0.0
claims: C6, C8
related: camera-access, warnings, where-photos-go
tests: PhotoSaverTests, MetadataVerifierTests, CameraModelTests
---

## What you see {#see}

A message with a warning symbol appears near the top of the picture. It says what went wrong. It may have a button, **{ui:Try Again}** or **{ui:Open Settings}**, and it has a close button.

## What each message means {#messages}

- **{ui:The photo wasn't taken. Try again.}** Tap **{ui:Try Again}**.
- **{ui:No photo was taken: the camera is paused.}** Wait for the picture to come back.
- **{ui:No photo was taken: the camera sent a blank picture.}** The picture was empty, so the app didn't keep it. Take the photo again.
- **{ui:Not saved: the photo couldn't be developed. Try again.}** A HEIF or JPEG copy couldn't be made from the RAW, so nothing was saved.
- **{ui:Not saved: nope. couldn't confirm that the photo holds only the details you chose.}** The app checks each finished file before it saves it. If the check fails, nothing is saved. Tap **{ui:Try Again}**.
- **{ui:Not saved: the photo library couldn't add the photo. Try again.}** Photos reported an error.
- **{ui:No photos were taken: the camera wasn't ready for the bracket. Try again.}** This can happen just after you switch lenses.

## If the app isn't allowed to add photos {#access}

**{ui:Not saved: nope. isn't allowed to add photos. You can allow it in the Settings app.}** Tap **{ui:Open Settings}** and allow access to Photos. See [The camera asks for access](topic:camera-access).

## Good to know {#saving}

While a photo is being checked and added to Photos, the spot beside the shutter shows **{ui:Saving…}**.
