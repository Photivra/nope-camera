# VO: histogram, live readout, status line and pills in Video (issue #22)

What the group built is in `docs/ARCHITECTURE.md` ("Video", "Live aids").

## Not compiled yet

`NopeCore`, `VideoPill`, `LumaSampler` and `LiveVideoFrameSize`, with their tests, were compiled and
run on Linux on 2026-12-23 (every line of the new code covered). The rest of `Sources/NopeCapture`, `App/` and their tests was written without a compiler
for Apple's platforms: build it, and run `NopeCaptureTests`, the app's unit tests and
`VideoUITests`, `OverlayUITests` and `StatusLineUITests`, before the pull request. `docs/api/` and
`scripts/package-api-baseline.txt` still have to be regenerated.

## A fault fixed on the way

The groundwork added and removed the live frames' output when an aid was switched. Apple documents
that a recording stops when the session's outputs change, so turning the histogram on or off, or
hiding the controls, would have ended the recording. In Video the output now stays attached and only
its connection is switched. This follows Apple's documentation; it is not reproduced on a device.

## For the device checks

`docs/TESTING.md`, "Live aids in Video on a device" (VS1 and VS5).

## Wording for the Honesty review

- New in `Honesty.xcstrings`: "Log signal", "Apple Log" and "Apple Log 2".
- "Shows the brightness of the processed live preview, not of the RAW.", under the Histogram switch,
  isn't true for Log video, where the recorded signal is measured. The sentence is unchanged: VH
  decides its wording.

## Left for other groups

- **VG:** frame guides and false color in Video. False color uses the same frames, so in Log it
  measures the Log signal too, and its bands may need other bounds.

## To watch in the first Xcode run

`VideoReadoutTests.theAngleKeepsTheReadoutsWidth` holds the design's rule that the angle beside "A" or
"M" doesn't widen the shutter's readout. That it fits is an estimate from the font sizes. If the test
fails, the six readouts could take two rows on a 390-point iPhone: change the angle's size, not the test.

## Watch in the first Xcode run

`VideoReadoutTests.theAngleKeepsTheReadoutsWidth` rests on an estimate from font sizes. If it fails,
change the angle's size, not the test: wider readouts could take two rows on a 390-point iPhone.
