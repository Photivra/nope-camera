---
id: clean-view
title: Hide the controls
summary: Clean view hides every control but the shutter, so you see more of the picture.
kind: task
keywords: clean view, hide controls, minimal, full screen, uncluttered, distraction free
index: Clean view; Status bar, in clean view > #notes; Hide Controls = q.hideControls; Show Controls; Start in Clean View = settings.startInCleanView; Full screen (see); Minimal screen (see)
settings: settings.startInCleanView
controls: q.hideControls
screens: settings.startInCleanView
since: 1.0.0
claims: C2
related: quick-menu, camera-screen
tests: NopeAppUITests/testCleanViewHidesControlsButKeepsTheShutter, CleanViewSwipeUITests, SystemBarsUITests/testCleanViewHidesTheStatusBarAndThePictureStays, NopeAppUITests/testStartInCleanViewSetting, NopeAppUITests/testCleanViewKeepsTheNoRAWWarning, CameraShellUITests/testCleanViewHidesManualControlsButton, OverlayUITests/testPinnedReadoutStaysInCleanView, CleanViewContrastUITests
---

In clean view the camera shows the picture and the shutter, and hides the other controls,
including Q. You can still take photos as usual.

## Hide the controls {#hide}

1. Tap **Q**, then **{ui:Hide Controls}**. Or swipe down on the picture, or on the empty
   space below it (beside it on iPad).

   ![The camera in clean view: the picture, the shutter, and the Show Controls button beside it.](shot:camera-clean-view)
   Clean view keeps the shutter and Show Controls.

2. To bring the controls back, tap **{ui:Show Controls}**, in the place of the last photo.
   Or swipe up in the same places.

## Start in clean view {#start}

Turn on [Start in Clean View](settings:settings.startInCleanView) to open the camera this
way each time. It is {fact:cleanView.startDefault} unless you turn it on.

## Good to know {#notes}

- {ui:The camera opens with only the viewfinder and the shutter. Warnings about the photo always show.}
- **{ui:Processed}** stays when the lens can't save RAW, while Show Processed Marker is on. See
  [When a lens says Processed](topic:processed-marker).
- The {ui:Light} pill stays while the light is on, so you can still turn it off: tap it, then
  **{ui:Turn Off Light}**.
- The live readout stays only if you choose **{ui:Keep Readout in Clean View}**. See
  [Histogram and Live Camera Readout](topic:histogram-and-readout).
- In clean view the status bar is hidden too, and the picture stays where it was. iOS may
  fade the Home indicator, and a swipe up from the bottom edge still goes Home.
- A swipe that starts on a control doesn't hide or show the controls. At the largest text
  sizes the swipe is off. Use **{ui:Hide Controls}** and
  **{ui:Show Controls}** instead.
