---
id: compare
title: Compare
summary: See your photo next to a second photo of the same scene finished by iOS; only your photo is saved.
kind: task
keywords: compare, comparison, side by side, before and after, iphone camera, difference, split
index: Compare = camera.compare; Compare, turning off > #notes; Split, in Compare > #look; Side by side (see); Compare, in Q > #take = q.compare
controls: q.compare, camera.compare
screens: screen.comparison
since: 1.0.0
related: unprocessed, whats-in-this-photo, quick-menu
tests: ComparisonTests, ComparisonCaptureTests, MetadataComparisonTests, ComparisonUITests
---

Compare shows what the app's photo looks like next to a second photo of the same scene,
finished by iOS the way it does when an app asks for the highest quality. That photo may
combine several frames.

## Take a comparison {#take}

1. Tap **Q**, then **{ui:Compare}**.
2. Hold the camera steady, or use a tripod. Press the shutter. Two photos are taken, a
   moment apart.
3. The comparison opens once your photo is saved.

## Look at the two {#look}

1. Choose **{ui:This App Only}**, **{ui:Split}** or the phone's side alone.
2. In **{ui:Split}**, drag the divider. Pinch to zoom both photos together, and drag
   to move them while zoomed. The picture's actions **{ui:Move Picture Up}**,
   **{ui:Move Picture Down}**, **{ui:Move Picture Left}** and **{ui:Move Picture Right}** move
   them too, for VoiceOver, Voice Control and Switch Control.
3. Tap **{ui:Details}** to see what each photo is and what each file holds, side by side.
4. Tap the checkmark, **{ui:Done}**. {ui:Not saved: it is discarded when you close this view.}

## Good to know {#notes}

- Only your photo goes to Photos.
- Compare works with Single and the self-timer. It doesn't apply to a burst, a bracket,
  Interval or Astro, and isn't offered in [Video](topic:photo-and-video).
- While Compare is on, the camera shows a **{ui:Compare}** pill. Tap it to turn Compare off.
- Compare is off each time the app opens, and isn't offered in the Lock Screen camera.
