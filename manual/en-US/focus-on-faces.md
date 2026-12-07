---
id: focus-on-faces
title: Focus on Faces
summary: Lets autofocus and auto exposure follow faces the camera finds; off until you turn it on.
kind: reference
keywords: face detection, faces, people, portrait, eye, autofocus
index: Focus on Faces = settings.focusOnFaces; Face detection (see); Faces and Autofocus, Honesty > #notes
settings: settings.focusOnFaces
screens: settings.focusOnFaces
since: 1.0.0
related: focus-and-exposure, honesty-screen, siri-and-shortcuts
tests: CaptureSettingsUITests/testFaceDetectionIsOffByDefaultAndCanBeTurnedOn, NopeSettingsTests, AutoControlsTests
---

{ui:Autofocus and auto exposure follow faces the camera finds.}

## Where it is {#where}

In [Settings](settings:settings.focusOnFaces). With Assistant Access on, the Shortcuts
action **{ui:Set Focus on Faces}** changes it too. See
[Siri and Shortcuts](topic:siri-and-shortcuts).

## Choices {#choices}

It is on or off. It is {fact:focusOnFaces.default} until you turn it on.

## Good to know {#notes}

- {ui:iOS may detect faces in the viewfinder to decide where to focus. Focus on Faces in Photivra Nope Camera's settings decides only whether the app's autofocus and auto exposure follow them. The app doesn't read or save which faces it found. With Exposure Settings on in Details in Each Photo, the files can record the area the camera focused on.}
- With focus and exposure set by hand in Manual Controls, it changes nothing.
