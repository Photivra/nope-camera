# VG: frame guides and false color in Video (issue #22)

What the group built is in `docs/ARCHITECTURE.md` ("Video", "Live aids"). It is built on VO's branch.

## Not compiled yet

`NopeCore` with its tests was compiled and run on Linux on 2026-12-23 (every line of the new code
covered). `Sources/NopeCapture/SystemLiveView.swift`, `App/` and their tests were written without a
compiler for Apple's platforms: build them, and run the app's unit tests, `VideoUITests`,
`ExposureAidsUITests` and `OverlayUITests`, before the pull request. `docs/api/` and
`scripts/package-api-baseline.txt` still have to be regenerated.

## Faults found on the way

- **The aids didn't lie on a 16:9 picture.** The grid, zebras, false color and focus peaking were
  stretched over the whole 4:3 picture area, while a 16:9 video fills only part of it (decision V30).
  They are now fitted to the video's picture. Found by reading the code; not reproduced on a device.
- **`VideoText.timeLeft`** passed an interpolated string as a `StaticString` key, which doesn't
  compile. The key is now `Video time left: %@`, as in the catalog.

## Choices to know about

- **No lookup table.** The design draws false color through the viewfinder's color table. The app
  already draws it from the measured cells, and its rule is that no table indexed by brightness is
  used, so Video uses the same path. It updates a few times a second, not with every frame.
- **The Log bands** are the photo bands' light, through the sRGB curve and Apple's log curve. "Near
  clipping" is the exception: the last stop the curve holds.
- **The legend** names the bands and has no numbers, as for photos. The levels are in Help.
- **Zebras** in Log stripe a share of the recorded signal, as their level says.
- **The histogram's clipped shadows** stay at 3 of 255 in Log, where no light at all is about 38, so
  that warning doesn't show in Log. False color uses 40.
- **ProRes RAW** uses the photo bands, with "Approximate", until check VS1 says what its live frames
  hold.
- **No Siri action** changes the guide or False Color, as for the other viewfinder overlays.

## The band colors and color vision

Worked out on 2026-12-23 with the model of Machado et al. (2009) at full strength and CIEDE2000. The
nearest two of the six band colors:

| Vision | Nearest two bands | Difference |
| --- | --- | --- |
| Usual | Near clipping, Bright | 22.7 |
| Without red cones | Deep shadows, Shadows clipped | 4.4 |
| Without green cones | Deep shadows, Shadows clipped | 5.0 |
| Without blue cones | Highlights clipped, Near clipping | 15.1 |

Deep shadows (blue) and Shadows clipped (purple) are hard to tell apart without red or green cones.
Differentiate Without Color adds a pattern to each band, and VoiceOver reads the shares. The colors
are 1.1.0's and are unchanged; changing one is a design decision for photos too.

## For the device checks

`docs/TESTING.md`, "Live aids in Video on a device", 8 to 10.

## Wording for the Honesty review

New in `Honesty.xcstrings`: "Approximate · other areas in gray" and "Approximate · other areas plain".
