---
id: privacy-cover
title: The cover when you leave the app
summary: While the app isn't the one in use, a black cover with the app's mark hides the camera, your photos and their details.
kind: reference
keywords: app switcher, multitasking, cover, snapshot, hide, black screen, control center, leave the app
index: Cover, in the app switcher; App switcher, what it shows (see); Black screen, with the app's mark > #what
since: 1.1.0
related: last-photo, whats-in-this-photo, compare, night-mode
tests: PrivacyCoverTests, PrivacyCoverUITests
---

When the app stops being the one in use, it covers each screen that can show a photo with
black and the app's mark in the middle. The cover goes as soon as you are back in the app.
There is nothing to set: it is always used.

## When it shows {#when}

- In the app switcher.
- While Control Center or the notification list is over the app.
- Under an alert from iOS.

## What it covers {#what}

- The camera, with the live picture and the last photo beside the shutter. The camera
  behind Settings and the camera's other sheets is covered too.
- The Last Photo viewer, Photo Details and the compare view.

## Good to know {#notes}

- Settings itself isn't covered: it shows no photo.
- The Lock Screen camera isn't covered: it isn't in the app switcher.
- The cover is only drawn. It doesn't stop the camera.
- In a theme other than Standard, the period in the mark takes a color of the theme.
- In Night Mode the mark is red.
- VoiceOver doesn't read the cover. When you are back in the app, the screen is as you left
  it.
