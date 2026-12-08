# Group CAP: every RAW photo refused as "not a single unprocessed frame"

Branch `n110-CAP`, from `int-1.1.0` at `4051f9d8`. A fix for release 1.1.0; no flag.

## Symptom

On an iPhone 16 Pro Max (iOS 27.2), with Single mode, 1×, RAW on, Auto exposure and the rear camera, every press of the shutter showed "The photo wasn't taken. Try again." The viewfinder worked.

## Evidence

- The Debug tag check (`-NopeTagCheckRun`, docs/TESTING.md, "Tag check") run with `devicectl ... --console` and `OS_ACTIVITY_DT_MODE=enable` failed the RAW file on all four lenses (`failed (captureFailed)`), each time after this log line: `Capture: a photo was not a single unprocessed frame; zero shutter lag is off for this camera`.
- A temporary Debug log of each field of `DeliveredPhotoReport` (not committed) showed, for every RAW photo on every lens: `isRAW` true, Bayer buffer true, `photoDimensions` 4032 × 3024, `rawPhotoDimensions` 4032 × 3024, no deferred proxy, no fusion, no content-aware distortion correction, no fast capture prioritization, `expectedPhotoCount` 1, `sequenceCount` 0. Only `hasProcessedImage` was true.

## Cause

`CapturePolicy.isSingleUnprocessedFrame` (added in 5c85b337, "Capture speed (1.1.0): zero shutter lag only for a single unprocessed Bayer frame (#179)") treated any `resolvedSettings.photoDimensions` other than 0 × 0 as a processed companion image, following `AVCapturePhotoOutput.h` ("If you request a RAW capture with no processed companion image, photoDimensions resolve to { 0, 0 }"). On the device, a RAW-only request resolves `photoDimensions` to the RAW's own size, so every RAW photo was refused and the capture failed closed with `CaptureError.captureFailed`.

Release 1.0.0 (`v1.0.0`, `main`) doesn't have this check and isn't affected.

## Fix

- Superseded by group FX1 (2026-12-07): `hasProcessedImage` and this function are removed; `CapturePolicy.isSingleUnprocessedFrame` no longer reads the sizes. A processed companion is refused by `expectedPhotoCount == 1`, and a processed or ProRAW photo by `isRAW` and `isBayerRAW` (see `notes-1.1/FX1.md`, item 3). The two items below describe the earlier change.
- `CapturePolicy.hasProcessedImage(photoDimensions:rawPhotoDimensions:)` (new): the sizes show a processed image only when `photoDimensions` is set and differs from `rawPhotoDimensions`. A companion of the same size is still refused, because it is delivered as a photo of its own and `expectedPhotoCount` counts it (the check requires 1, or one per bracket frame). Every other condition of the rule from #179 is unchanged.
- `SystemCaptureHardware` builds `DeliveredPhotoReport.hasProcessedImage` with it.
- Test: `CaptureSpeedTests.aRAWOnlyPhotoWhosePhotoSizeIsTheRAWSizeHasNoProcessedImage`, with the device's values. The old rule marks these sizes as a processed image, so the report was refused before the fix.

## Device check (iPhone 16 Pro Max, dev bundle, Debug)

- Tag check after the fix: the RAW and processed files were done on all four lenses.
- A Take Photo request on the camera screen (`-NopeSimulatedShortcut 0 -NopeSimulatedShortcutAfter 5`, Single, 1×, RAW, Auto, rear camera) passed the capture. Saving then waited on the system's "add photos" permission prompt for the dev bundle, which was left for the owner to answer.

- Scope of the evidence: 12 MP Bayer RAW (4032 × 3024) only. nope takes only 12 MP Bayer RAW,
  so a 48 MP RAW, where the processed size could differ from the RAW size, doesn't arise; it
  wasn't checked.

## Handed to the integrator

- No string, manual or UI change.
- The owner's answer to the dev bundle's Photos prompt is needed before a save can be confirmed on the device.

## Integration (int-1.1.0)

- The owner confirmed on the phone that photos save after the fix.
- No CHANGELOG line: the refusal came from a check added during 1.1.0 (#179) and never shipped;
  1.0.0 isn't affected.
