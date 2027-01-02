# Photos on an external drive (issue #251)

Asked for by the maintainer on 2026-12-26, with two decisions of the same day: a photo saved to a drive
is only on the drive, and one the drive can't take goes to Photos with a warning on the camera. What was
built is in `docs/ARCHITECTURE.md` ("External drives") and `docs/PRIVACY.md`.

## Still to run on the Mac

The package and the app compile for iOS. `NopeCore`'s tests ran on Linux. Still to run: `NopeCaptureTests`,
the app's unit tests, `VideoUITests/testVideoRecordsToADrive` and `testPhotosAreSavedToADrive`. `docs/api/`
and `scripts/package-api-baseline.txt` have to be regenerated.

## For the device checks

`docs/TESTING.md`, "Photos on an external drive". The code assumes that iOS gives one place for each file
type in one request, as the documentation of `nextAvailableURLs(withPathExtensions:)` says, and that it
lets the app rename them. Two files of one type (Also Save Unmodified) take a second request.

## Name

The 1.1 plan used "Save Photos To" for another idea, Photos or the app only (issue #83), which wasn't
built. The setting here is Settings › Save Photos To, in the Photos group.

## Wording

The maintainer approved the 12 new sentences in `Honesty.xcstrings` and the two in `AGENTS.md` as written on
2026-12-26.

## The drive sign on the camera

The maintainer asked for it on 2026-12-27: in Photo, a drive symbol and "Drive" after the format
(`FormatChip`), the symbol filled while a photo is being saved, and "Photo saved to" with the drive's
name from VoiceOver. At accessibility text sizes only the symbol is drawn; the value still names the
drive. In clean view it hides with the controls, as the video format line does. A photo that failed on the
drive removes the sign until one is saved there, since "Saving to Photos" shows then.

To check on the Mac: the row on the narrowest iPhone with three formats, a LUT's name and several pills.
