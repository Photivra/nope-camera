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

## Zebras and false color (issue #207)

Zebras and false color (plan 1.1.0-final, 3.10) read the grid the histogram and focus peaking
already read: the same video output, the same rate and the same cells. They ask the camera for
nothing more.

### The limits built in

| Limit | Value | Where in the code |
| --- | --- | --- |
| Cells | About 160 × 120 per update, the histogram's grid | `LumaSampler.longSideCells` |
| Rate | At most 4 updates a second; 2 in Low Power Mode or at serious heat; none at critical heat, where the map is removed rather than left on screen | `LiveUpdateRate`, `LiveViewModel.setResting(_:)`, `ViewfinderOverlays` (no needs unless the camera runs) |
| One aid at a time | With both switches on, only false color is measured and drawn | `LiveAnalysisNeeds.needed(for:isCleanView:)` |
| No timer | The stripes and patterns don't move; nothing is drawn between updates | `ZebraOverlay`, `PatternShape` |
| Off by default | All three settings | `OverlayOptions` |

The energy limit for the device check: with zebras or false color on, the camera screen uses no
more than 10% more energy than with the histogram and focus peaking on together.

## Waveform and vectorscope (issue #417)

The waveform in its Brightness style counts the cells the histogram already reads: no new
frames and no new sampling (`Waveform`). The RGB style and the vectorscope also read each
cell's two color values from the frame's color plane, at the same rate, and only while one of
them shows (`LiveAnalysisNeeds.needsColor`, `LumaSampler`). That is two more bytes for each of
about 19,200 cells per update.

Not measured yet. The device check: the camera screen with the waveform on, with the RGB style,
and with the vectorscope, each against the histogram alone, and dropped frames while recording
with either color graph on (`docs/design/waveform.md`, section 9).

### CPU time per update, measured on a Mac (estimate, not the device check)

Measured 2026-12-09 on a Mac with an Apple M5 Pro, Swift 6, `-O`, the code of
`ExposureBands.swift` and `FrameAnalysis.swift` on a 160 × 120 frame (a ramp with noise), the mean
of 2,000 runs after 50 to warm up, three runs each. The image is built as `FalseColorImage`
builds it. These are CPU times on a Mac, not on a phone, and say nothing about the GPU's share or
the energy; they bound the analysis's cost, which the device check measures.

| Work | 160 × 120 cells | 320 × 240 cells |
| --- | --- | --- |
| Histogram and focus peaking (today's analysis) | 26 to 27 µs | 110 µs |
| Zebras: the map, and the cells and share at a level | 48 to 49 µs more | 190 to 193 µs more |
| False color: the map | 47 µs more | 194 µs more |
| False color: the 160 × 120 image | 184 to 193 µs | 681 µs |
| **Added per update** | zebras about 48 µs; false color about 235 µs | zebras about 190 µs; false color about 870 µs |
| **Added per second at 4 updates** | zebras 0.19 ms; false color 0.94 ms (under 0.1% of one core) | zebras 0.77 ms; false color 3.5 ms |

Two changes came from this measurement: the false-color map counts its bands in an array rather
than a dictionary (the map was about three times as slow), and the image is written in place with
one pixel chosen by a switch on the band (appending bytes, or a dictionary lookup per cell, made it
about twice as slow).

Assumption, to be replaced by the device check: on an iPhone the CPU time is of the same order,
and the energy difference is dominated by drawing (the scaled image, or the striped and patterned
shapes) at 4 updates a second, not by the analysis.

### The device check (on the owner's iPhone, before the store text, the site or the manual describe the aids)

Not measured yet. Method, on each test device, at the same battery level and brightness, nothing
else running, Instruments' Power Profiler (or Energy Log) and Time Profiler attached to a Release
build, the camera pointed at the same still scene for 5 minutes per run:

1. Histogram and focus peaking on (Manual Controls on): the baseline.
2. The baseline with Zebras on, at Clipping, then at 70%.
3. The baseline with False Color on.
4. Each run again in Low Power Mode.
5. For each run: the average power, and the CPU time per update of
   `FrameAnalysisDelegate.captureOutput` and of the main thread's drawing.
6. Usefulness: whether 4 updates a second on about 160 × 120 cells is enough while framing; if
   not, the same runs at 8 a second or 320 × 240 cells.
7. A gray card, a step chart and a bright window: the bands and the Clipping zebra against the
   histogram; the six patterns told apart in Night Mode.

| Device | Run | Average power | Above the baseline | CPU per update | Note |
| --- | --- | --- | --- | --- | --- |
| | Histogram and peaking | | | | |
| | + Zebras, Clipping | | | | |
| | + Zebras, 70% | | | | |
| | + False Color | | | | |
| | Low Power Mode, + False Color | | | | |

The check passes when each aid is within 10% of the baseline. If it isn't at a usable rate, the
owner decides: a lower rate, zebras alone, or the next release (plan 1.1.0-final, 3.10).


## The energy check of 1.3 (to be run)

A reading of 1.3's code on 2026-12-29 found five places where the camera may use more energy
than it needs. None is measured, so none is changed yet (AGENTS.md, rule 1). This check gives
the numbers that decide which are worth changing, and the baseline every later change is
compared with.

### The candidates

| | Candidate | Where in the code | The run that shows it |
| --- | --- | --- | --- |
| 1 | In Video the viewfinder's rate is never lowered while idle; until the idle pause the camera runs at the recording's size and rate | `CameraModel.isPreviewSeriesRunning` | V1 against P1 |
| 2 | In Video a live aid without a LUT gets every frame at 1,600 pixels or more along the long side (10-bit while the camera records Log), for an analysis of about 160 × 120 cells four times a second | `LiveVideoFrameSize`, `LiveFrameFormat` | V2 against V1; V6 against V4 |
| 3 | A viewfinder that draws through a LUT draws up to 60 frames a second, and in Video never slower while idle | `TableFrameRate` | V3 against V1; V7 against V4 |
| 4 | The timecode in place of the clock is drawn up to 30 times a second while recording | `RecordingStatusView` | V5 against V4 |
| 5 | Low Power Mode and the heat level are read for every frame | `FrameAnalysisDelegate`, `TableFrameRenderer` | Time Profiler in V6 and V7 |

### Method

On each test device: a Release build, the battery between 50% and 80%, Low Power Mode off, the
same fixed screen brightness with Auto-Brightness off, nothing else running, the device on a
tripod pointed at the same still, evenly lit scene, and cool (thermal state nominal) before each
run. Instruments' Power Profiler records each run. A device that charges over its cable while
it is measured may read differently from one on its battery; record how the device was
connected, and prefer a recording made without the cable. This is an assumption to confirm
against Apple's documentation of the Power Profiler when the check is run.

Every run lasts 3 minutes and the screen is not touched after it starts. The default settings
apply except where a run names a change. Video runs use the format a new install starts with;
run V1 once more with the largest size at 60 frames a second where the device offers it.

| Run | Mode | What is on |
| --- | --- | --- |
| P1 | Photo | Nothing: the rate lowers after 10 seconds, the camera pauses at 3 minutes |
| P2 | Photo | The histogram |
| V1 | Video, not recording | Nothing |
| V1 again | Video, not recording | Nothing: the same run a second time, which gives the spread between two equal runs |
| V2 | Video, not recording | The histogram |
| V3 | Video, not recording | A LUT in the viewfinder |
| V4 | Video, recording | Nothing, Show Timecode off |
| V5 | Video, recording | Show Timecode on |
| V6 | Video, recording | The histogram |
| V7 | Video, recording | A LUT in the viewfinder |

For each run record the average power of the whole run and of its CPU, GPU and display parts as
the Power Profiler reports them, the thermal state at the end, and for P1 the average of the
first 10 seconds apart from the rest. For V6 and V7 also record, with Time Profiler, the share
of `FrameAnalysisDelegate.captureOutput` and `TableFrameRenderer.receive`.

### Reading the results

A candidate is taken up only when its run differs from the run it is compared with by more than
the spread between the two V1 runs. Candidate 1 changes what a person sees while the camera
waits in Video, so it also needs the maintainer's decision.

| Device | Run | Average power | CPU | GPU | Display | Thermal state at the end | Connection | Note |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| | P1 | | | | | | | |
| | P2 | | | | | | | |
| | V1 | | | | | | | |
| | V1 again | | | | | | | |
| | V2 | | | | | | | |
| | V3 | | | | | | | |
| | V4 | | | | | | | |
| | V5 | | | | | | | |
| | V6 | | | | | | | |
| | V7 | | | | | | | |
