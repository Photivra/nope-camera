---
id: focus-aids
title: Close-Up, Far Focus and Magnify
summary: Three aids in Q for focusing near, far and precisely: Close-Up, Far Focus and Magnify.
kind: reference
keywords: macro, near, close, landscape, infinity, distance, loupe, focus check, enlarge, too close to focus
index: Close-Up = camera.closeUp; Far Focus = camera.farFocus; Magnify = camera.magnify; Macro (see); Loupe (see); About Close-Up Focus > #too-close; Too close to focus > #too-close; Close-Up, in Q > #close-up = q.closeUp; Far Focus, in Q > #far-focus = q.farFocus; Magnify, in Q > #magnify = q.magnifier
controls: q.closeUp, q.farFocus, q.magnifier, camera.closeUp, camera.farFocus, camera.magnify
since: 1.0.0
related: focus-and-exposure, focus-peaking, lenses, manual-focus-wb
tests: CloseUpDetectorTests, AutoControlsTests, DeviceFeedbackUITests, SettingScopeUITests, CaptureSettingsUITests, NopeAppUITests
---

Each aid is a tile in Q. While one is on, the camera shows it at the top; tap it there to
turn it off.

## Close-Up {#close-up}

**{ui:Close-Up}** keeps autofocus on near subjects, for small things close to the lens. Q
shows it while autofocus is in use, on a lens that can limit its focus range. To turn it off,
tap the pill.

## Far Focus {#far-focus}

**{ui:Far Focus}** keeps autofocus on far subjects, such as a landscape seen past near
branches. Q shows it while Manual Controls are on and focus is on Auto, on a lens that
can limit its focus range. To turn it off, tap the pill.

Only one of the two can be on: turning one on turns the other off. Neither does anything
while you set focus by hand or lock it.

## Magnify {#magnify}

**{ui:Magnify}** shows the picture {fact:magnify.scale} larger around the point you tapped,
or around the middle, so you can check focus. Only the screen is enlarged: the photo is
the whole picture, as without it. To turn it off, tap the pill.

## If the subject is too close {#too-close}

Every lens has a closest distance it can focus at. When the subject seems nearer than
that on the main or a telephoto lens, the camera may suggest the ultra wide lens, with a
button that switches to it. The app never switches by itself. **{ui:About Close-Up Focus}**
explains why.

## Good to know {#notes}

- To see which edges are sharp, use [Focus Peaking](topic:focus-peaking).
