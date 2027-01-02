# Manual controls in 1.3.0

Issue #442. The maintainer's decisions of 2026-12-30. It replaces the readout row and the dials of
[BUILD-SPEC.md](BUILD-SPEC.md) 3.4 and of [release-1.1-final.md](release-1.1-final.md), section 2A.

Code: `ManualControlRow` and `ManualControlLook` (`App/NopeUI/Logic/ManualControlRow.swift`, the rules),
`ManualControlsView.swift` (the row), `ControlDial.swift`, `MeterScale.swift`.

## Why

- Values at 12 points, scaled down to 85% where they were long, were hard to read.
- Whether a control was on Auto or set by hand was one small letter, A or M.
- On a 375-point iPhone the row gave up its insets and then the size of its values to fit.

## The row

- One row, 44 points tall, 8 points between controls. It covers no more of the picture than before (48).
- It is under everything else in the picture's bottom stack but the drive strip (the maintainer's
  decision of 2027-01-02: "Always keep manual settings at the bottom position of the overlay stack"), in
  Photo and Video and on every device. An open dial is right above it. Cards, hints, and Video's sound
  meter and format line where they are in that stack, stand above both.
- The drive strip, where it is on the picture, is under the row (the maintainer's decision of 2027-01-02,
  later that day: "Always have the drive mode below the manual controls"), as it is where it has a row of
  its own under the picture. Not compiled or run yet.
- Order: ISO, shutter, aperture, exposure compensation, focus, white balance. The exposure triangle comes
  first by the maintainer's decision; the order of the other three is a judgment, because the app
  collects no use data.
- Values are 17 points (`body`), at every length. They are never scaled, cut or rounded.
- Each control is as wide as its widest value on any rear lens needs, in bold. Nothing moves when a value,
  a mode or the lens changes.
- Where all six fit, they share the width. Otherwise the row slides sideways, with a fade of 26
  points where more follows. Manual Tools stays in place at the end.
- Opening a control that is cut or under the fade slides the row to it.
- The dial and the meter scale are at most 600 points wide, centered. So is the row at the default text
  size and smaller ones; with larger text it grows as its text does, as far as the picture has room, so
  that larger text hides no control without need (the maintainer's decision of 2026-12-31).
- Small names only where a number could be mistaken for another: "ISO" and "Focus". Exposure compensation
  always has a sign: "+0.7", "−1.3", "±0.0".
- A shutter speed has its unit, "1/120 s" or "2 s", and no thousands separator, "1/8000 s", here and everywhere else in the app (the maintainer's
  decision of 2026-12-31). VoiceOver says "1/120 second".
- In Video with Show Shutter Angle on, the angle follows the shutter in small type.

## States

| State | Look | VoiceOver |
| --- | --- | --- |
| On Auto | Plain tile, regular weight | "Auto, 200" |
| Set by hand | The theme's filled look, bold | "Manual, 200" |
| Held (a locked recording, ProRes RAW's white balance, the aperture with ISO and shutter set) | Plain, with a lock | "Held, 5,200 K" |
| Fixed aperture | Gray, with a lock; in its place, not a button | "f/1.78, fixed on this lens" |
| Can't be set on this lens | The control's short name and "n/a"; the aperture "n/a" alone, as its name would push the exposure triangle off a 375-point iPhone | "Not available" |
| Its dial is open | A ring of 2.5 points around it, 2 points away | Selected |
| Another dial is open | Steps back: secondary text, or the fill 23% toward the panel | Unchanged |

- No state is told by color alone: weight, fill, lock, words and ring differ in shape.
- A control that steps back still works and keeps at least 4.5:1. By calculation the dimmed fill keeps 5.05:1
  or more in every provided theme (the least is Red; `ManualControlContrastTests`).
- In Night Mode nothing steps back, because a darker red falls under 4.5:1.

## The dial

- One line, 60 points tall: Auto, −, the slider with the lens's range in small type at its ends, +.
- While the slider is held, the value shows at 28 points above the knob, because the finger is on the
  dial then. At other times the control itself shows it.
- A lens with up to five aperture stops has them as segments, as before.
- White balance has a second line: Tint, Measure, Presets. In Video the shutter has one with 180°.
- Touching and holding a control set by hand for half a second puts it back on Auto, with a haptic. Auto on
  the dial and the VoiceOver action do the same, so nothing needs the gesture.

## The meter scale

One line of 20 points above the controls, shown while ISO or the shutter is set by hand: −3, the ticks
with the marker, +3, and the offset as a number. It was under the readouts with a number at each stop;
above them, the controls don't move when it appears.

## Choosing the controls (issue #441)

- Settings › Camera › Manual Controls: a switch for each control in the row's order, all on by default. The
  row's value is "All" or "3 of 6". Controls Shown in Manual Tools opens the same page.
- The last one that is on can't be turned off, and the page says why.
- Hiding a control puts it on Auto (exposure compensation at 0) in Photo and in Video, at once, or when a
  recording in progress ends. Shown again, it starts on Auto.
- A hidden control shows while a preset, Astro, the Light Meter or a shortcut has set it by hand, and hides
  again on Auto. If its dial is open, it stays until the dial is closed, so that a slider moved through 0
  doesn't lose its control.
- Before iOS 27 there is no shutter or ISO priority: setting one sets the other too, so a hidden one shows then.
- Exposure Mode lists only modes whose controls show, and the mode in use. Where that leaves Program alone, the
  row isn't there.
- The rules are the package's (`ManualControlVisibility`); the row's order and the dial's rule are
  `ManualControlRow`'s. No preset holds the choice.

## Not measured yet

Heights and widths here are the design's. The unit tests print where each control ends
(`ReadoutWidthTests`), and the UI tests check the targets, the order and the sliding on the Simulator.

## Tools while the controls are hidden (issue #447)

- All Photo Settings and the Video page each have the group "When controls are hidden": Keep Scopes and
  Readout, and Keep Guides and Exposure Aids. All four switches are off by default.
- The first keeps the histogram, waveform, vectorscope and readout, the zebra line and the false color legend;
  in Video also the sound meter and the format and time left line, which is only text then. The second keeps
  the grid, level, frame guide, safe area, focus peaking, zebras and false color.
- Up to 1.2 the second group always stayed. Now it hides with the controls unless it is kept.
- The zebra line and the legend need both switches: they describe marks that the second one keeps.
- What was not hidden before still is not: warnings, the Processed marker, the Light pill, a running series'
  card, the recording's clock, the red frame, the gray card box, and focus peaking while an end of a focus
  bracket's range is set.
- In the iPhone's photo layout the format line stands at the foot of the space the hidden rows keep, where it is
  with the controls.
- The rules are the package's (`CleanViewTools`, `CameraModel.shownTools(keeping:)`); a hidden tool isn't
  measured.
