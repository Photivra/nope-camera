---
id: ipad
title: iPad
summary: On iPad the controls sit in a column beside the picture, and Settings and some sheets open as popovers.
kind: reference
keywords: ipad, tablet, split view, slide over, stage manager, window, landscape, popover
index: iPad; Split View (see); Column layout, on iPad
platforms: ipad
since: 1.0.0
related: camera-screen, buttons, iphone-duo
tests: NopeUITests, CameraShellTests, CameraShellUITests/testColumnLayoutOrder, PhotoViewerUITests/testIPadDetailsHidesTheViewersFactsAndButtons
---

The camera and its settings are the same on iPad as on iPhone. The layout is different.

## The layout {#layout}

- In a full-size window, the picture is beside a column on the trailing edge:
  **{ui:Settings}**, the lenses and **{ui:Manual Controls}** at the top; **Q**, the
  shutter and the last photo in the middle; **{ui:Switch Camera}** at the bottom.
- The interface turns with the iPad.
- In a narrow window, such as one beside another app, the camera uses the iPhone's
  layout, with the controls above and below the picture.
- At the accessibility text sizes, the camera scrolls, as on iPhone. See
  [Larger text and display settings](topic:larger-text).

## Settings and sheets {#sheets}

- In a full-size window, **{ui:Settings}** and the format sheet open as popovers. With
  Night Mode on they open as sheets instead. Night Mode turned on while Settings is open
  moves it to a sheet at the same page, with a preset name you were typing kept.
- What's in This Photo and Interval Shooting always open as sheets. While What's in This
  Photo is open over the Last Photo viewer in a wide window, the viewer's buttons and text
  are hidden.

## Good to know {#notes}

- With a keyboard, the **{ui:Camera}** menu has **{ui:Take Photo}**. See
  [Buttons and a keyboard](topic:buttons).
