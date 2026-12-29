# VX: recording to external drives (issue #251)

What the group built is in `docs/ARCHITECTURE.md` ("External drives") and `docs/PRIVACY.md`.

## Not compiled yet

`NopeCore` and its tests were compiled and run on Linux. The code in `Sources/NopeCapture`, `App/`
and their tests was written without a compiler for Apple's platforms: build it, and run
`NopeCaptureTests`, the app's unit tests, `NopeAppUITests/testVideoRecordsAndReturnsToPhoto` and
`testVideoRecordsToADrive`, before the pull request. `docs/api/` and
`scripts/package-api-baseline.txt` still have to be regenerated.

## For the device checks

`docs/TESTING.md`, "External drives" (VS4, VS6 and VD3). What the code assumes until then:

- iOS lets the app rename the file `nextAvailableURLs(withPathExtensions:)` gave it. The documentation
  says only that the app gets access to that file. If iOS refuses, every file keeps iOS's name, Clip
  Names can't be offered, and names by date don't reach a drive.
- The movie output and `AVAssetWriter` write to such a file.
- `AVExternalStorageDevice.uuid` is the same each time a drive is connected. A drive without one is
  known by its name.
- The discovery session's list changes when a drive is removed.

## Different from the design

- **File names aren't shown.** The camera says that a file couldn't get its clip name, not which name it
  has: no interface text shows a file name (`scripts/check-security.sh`, check 15).
- **A removed drive (VT23).** The design says "What was recorded is on the drive." The app can't check
  that, so it says that the video may be on it and wasn't checked, named or signed.
- **"Drive not connected" (VT30)** is short on the format line; the whole sentence is in Settings and
  under the record button's message.
- **Added:** messages for a full drive, a drive the app may not use, and a file that couldn't get its
  clip name.

## A missing drive records to Photos (2026-12-29)

The maintainer's decision of 2026-12-29, after a check on an iPhone: with the chosen drive unplugged, a
video is saved to Photos until the drive is back, as a photo is. `RecordingPlace.missingDrive` means
that now. The format line says "Saving to Photos", both Save To rows in Settings say "Photos · No
drive", and the chosen format (ProRes RAW, or a size that needs a drive) returns with the drive, since
the settings keep it. A drive pulled out during a recording still stops it, as before. `NopeCore`'s
tests ran on Linux; the app's code and tests were not compiled. The maintainer approved the new texts and
the cable note in Help as written on 2026-12-29.

## Not built

- **Pro Video Storage** (iOS 27, `AVCaptureMovieFileOutput.usesProVideoStorage`): which devices and
  formats need it is a device check (VS2).
- **VT75, "On <drive>"** in the Last Photo viewer: the viewer shows no videos yet.
- The Lock Screen camera has no Video yet, and is given no drives.

## Wording for the Honesty review

New in `Honesty.xcstrings`: the explanation of Record To, "Video saved to …" (and "… and signed."),
"Video Saved Under Another Name" with its sentence, and the messages for a drive that is missing,
full, removed or not allowed.
