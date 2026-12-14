---
id: voice-switch-keyboard
title: Voice Control, Switch Control and a keyboard
summary: The names to say with Voice Control, what changes with Switch Control, and the keys that work on the camera.
kind: reference
keywords: voice control, switch control, full keyboard access, keyboard, escape, arrow keys, spoken commands, names
index: Voice Control; Switch Control; Full Keyboard Access; Escape key; Arrow keys, in the last photo; Command and left bracket, in Night Mode > #keyboard
since: 1.0.0
gate: accessibility-pass
related: voiceover, buttons, accessibility-settings
tests: CameraShellUITests, PhotoViewerUITests/testViewerEscapeAndHardwareShutterClose, NopeAppUITests/testSpaceTakesAPhoto, QuickMenuUITests, NightBarUITests/testNightBackCommandBracket
---

## Voice Control {#voice}

Say "Tap" and the name you see on a control, such as "Tap {ui:Take Photo}". Some
controls also answer to a second name:

- **Q**: "{ui:Quick Menu}" or "Q".
- **{ui:Manual Controls}**: its name, or the word it shows, such as "{ui:Manual Controls button: Auto}".
- The format at the top of the camera: "{ui:Photo Format}", or the format it shows.
- A manual readout: its short name or its full name.

## Switch Control {#switch}

With Switch Control on, the focus square and **{ui:Lock}** stay on the screen until the
scene changes, so you have time to reach them.

## A keyboard {#keyboard}

- Space takes a photo, from the keyboard's **{ui:Camera}** menu.
- Escape closes Q and the last photo.
- In the last photo, the left and right arrow keys show the photo before or after.
- In Night Mode, Command and the left bracket key go back to the page before, as the back
  button at the top does.

## Good to know {#notes}

- Each gesture on the camera has a button too: **{ui:Hide Controls}** in Q for the
  swipe down, the lens buttons for a pinch, and **{ui:Lock}** for touch and hold.
- The volume buttons take photos too. See [Buttons and a keyboard](topic:buttons).
