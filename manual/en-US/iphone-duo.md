---
id: iphone-duo
title: iPhone Duo
summary: On iPhone Duo the outer display uses the iPhone layout and the unfolded inner display uses the iPad layout.
kind: reference
keywords: duo, foldable, fold, unfold, inner display, outer display, folding phone
index: iPhone Duo; Foldable iPhone (see); Inner display, of iPhone Duo; Outer display, of iPhone Duo
platforms: iphone
since: 1.0.0
related: ipad, camera-screen
tests: NopeUITests/duoOuterDisplayStacksInBothOrientations, NopeUITests/duoInnerDisplayUsesTheColumnAndRotatesForReal
---

The app lays out the camera for the display you are using.

## The outer display {#outer}

- The camera uses the iPhone layout: the controls above and below the picture.
- The layout stays upright when you turn the phone; the icons and text turn instead.
- Where the whole picture and the rows don't fit one above the other, the lens row and
  the drive modes sit over the bottom of the picture.

## The inner display {#inner}

- Unfolded, the camera uses the [iPad layout](topic:ipad): the picture beside a column
  of controls.
- The interface turns with the phone.
- Held sideways, Night Mode's own time and battery don't show: there is no room for them.

## Good to know {#notes}

- When you fold or unfold the phone, the camera changes layout and keeps what you had
  open, such as a dial or Q. Settings stays on the same page.
- In the last photo, folding or unfolding returns the zoom to fit.
