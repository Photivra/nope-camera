---
id: camera-access
title: The camera asks for access
summary: When the app asks for camera, Photos and location access, and where to turn each one on again.
kind: problem
keywords: permission, access, allow, denied, declined, camera access, photos access, settings app, first run
index: Camera Access Is Off > #camera; Camera access, allowing > #camera; No Camera Available > #camera; Continue, first start > #camera; Photos access, add only > #photos; Location access > #location
screens: screen.cameraAccess
since: 1.0.0
claims: C7, C8
related: photo-not-saved, location, where-photos-go
tests: NopeAppUITests, CameraPermissionMappingTests, StatusLineUITests
---

The app asks iOS for access only when it needs it. If you said no, the app tells you, and you turn access on again in the Settings app.

## Camera {#camera}

The first time you open the app, it says what it does. Tap **{ui:Continue}**, and iOS asks for camera access.

If camera access is off, the camera shows **{ui:Camera Access Is Off}**: {ui:To take photos, turn on camera access for nope. in the Settings app.} Tap **{ui:Open Settings}** to go to the app's page in the Settings app, and turn on Camera.

**{ui:No Camera Available}** appears on a device that has no camera the app can use.

## Photos {#photos}

iOS asks for Photos access the first time you save a photo. The app asks only to add photos, never to read them, so it can't see the photos already in your library.

If you didn't allow it, the camera says {ui:Photo Not Saved}: {ui:Photivra Nope Camera isn't allowed to add photos. You can allow it in the Settings app.} Tap **{ui:Open Settings}** and allow access to Photos.

## Location {#location}

Location is off until you turn it on. When you do, iOS asks for location access while the app is in use. If you declined, the switch stays off, says why and offers **{ui:Open Settings}**. See [Location](topic:location).
