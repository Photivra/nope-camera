---
id: larger-text
title: Larger text and display settings
summary: How the app follows the text size, contrast, motion and transparency settings of your device.
kind: reference
keywords: text size, dynamic type, larger text, bold text, contrast, reduce motion, reduce transparency, smart invert, dark mode, light mode, large content viewer
index: Text size; Dynamic Type (see); Increase Contrast; Reduce Motion; Reduce Transparency; Smart Invert; Large Content Viewer; Dark mode (see); Light mode (see)
since: 1.0.0
related: accessibility-settings, camera-screen, night-mode
tests: CameraShellUITests/testCameraShellAtTheLargestTextSize, ScreenAppearanceTests, AppearanceUITests, DesignTokensTests
---

Photivra Nope Camera uses the settings you choose for your device in the Settings app, under
Accessibility and Display & Brightness. It has no text size of its own.

## Text size {#text}

- Text in the app grows and shrinks with your text size.
- At the accessibility sizes, the camera scrolls: a shorter picture, then each
  control as a full-width row. The shutter stays at the bottom.
- The shutter, Q, the Manual Controls button, the format at the top and some other controls
  keep their size.
  At the accessibility sizes, touch and hold one to see it larger in the Large Content
  Viewer.

## Contrast, transparency and motion {#display}

- The backgrounds of the controls over the picture let a little of it show through. With
  Increase Contrast or Reduce Transparency on, or in [Night Mode](topic:night-mode), they are
  solid. [Q](topic:quick-menu) is always solid.
- With Reduce Motion on, panels on the camera and the last photo fade in and out instead of moving.

## Light and dark {#appearance}

- Every screen is dark, whether your device is set to light or dark.
- A theme with dark text, such as **{ui:Theme: White}**, is light. See [Appearance](topic:appearance).
- With [Night Mode](topic:night-mode) on, every screen is red on black.
- Smart Invert leaves the picture and your photos as they are.
