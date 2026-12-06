# Power: what the camera uses while it waits

Release 1.1.0 (issue #179; plan 1.1.0, 3.56, part 6; design release-1.1.md, 37.2 and 37.3). This
file records how Photivra Nope Camera saves battery while the camera screen is shown and nothing
is being taken, and the energy measurements of device check 28. Until that check is done, no
number here is measured, and no copy may say how much battery any of this saves (AGENTS.md,
rule 1).

## What the app does

| Rule | When | Where in the code | Checked |
| --- | --- | --- | --- |
| The idle pause | After 3 minutes without a touch or a photo, the camera stops and the picture's place says "Camera paused to save battery. Tap to resume." Never during a countdown, a series or a save, while the watch app is in use, while Compare or the Light Meter page is open, or while VoiceOver or Switch Control runs. A touch, a watch, Siri or Shortcuts request, or VoiceOver or Switch Control turned on resumes it | `IdlePause`, `CameraModel.runIdleRules(pauseAfter:)`, `CameraIdlePause` | Unit and UI tests (`IdlePauseTests`, `IdleRulesTests`, `CameraPausedUITests`); the battery it saves is device check 28 |
| A lower viewfinder rate | After 10 seconds without a touch or a photo (3 seconds at serious heat or in Low Power Mode), when nothing moves, the viewfinder runs at half its default rate. Full again at any touch, during a series or a countdown, with the focus magnifier or a focus bracket's range in use, and before every photo | `PreviewRateRule`, `PreviewFrameRate`, `SystemCaptureHardware` | The rule by unit tests; the hardware by device check 28 |
| The lower rate and zero shutter lag | While zero shutter lag is on, the viewfinder keeps its full rate: a photo can be a frame from before the press, and a lower rate could lengthen that frame's exposure. Device check 28 compares a photo taken at the lower rate with one at the full rate; only if they match may the lower rate apply with zero shutter lag on | `PreviewFrameRate.applied(_:isAdjusting:zeroShutterLagOn:)` | Device check 28 |
| The live aids rest | The histogram, focus peaking, zebras and the other live aids ask the camera for no frames while the app is in the background, while Compare is open and while the camera is paused | `LiveViewModel.setResting(_:)` | Unit tests |
| No preview in the background | A photo saved while the app is not in the foreground gets no screen-size preview; the Last Photo viewer says the preview wasn't kept | `CameraModel.keepInSession`, `PhotoSaver.saveReturningFiles` | Unit tests |

The 3 minutes, the 10 and 3 seconds and the factor of two are provisional tool settings; device
check 28 may give a reason to change them.

## Measurements (device check 28)

Not measured yet. Method, on each test device, with the same battery level and brightness for
each run, nothing else running, and Instruments' Energy Log or Power Profiler attached:

1. The camera screen shown, untouched, for 10 minutes with 1.0.0 and with this build (which
   lowers the rate after 10 seconds and pauses after 3 minutes). Record the average power of
   each minute.
2. The same with Low Power Mode on.
3. The same with a live aid on (the histogram), and with Compare open.
4. The battery's thermal state at the end of each run.

| Device | Run | 1.0.0 | 1.1.0 | Note |
| --- | --- | --- | --- | --- |
| | Untouched, 10 min | | | |
| | Low Power Mode | | | |
| | Histogram on | | | |
