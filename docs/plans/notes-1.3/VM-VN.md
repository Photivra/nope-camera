# VM and VN: video metadata, timecode and clip names (issue #22)

What the groups built is in `docs/PRIVACY.md` ("Videos") and `docs/ARCHITECTURE.md` ("Video").

## Not compiled yet

`NopeCore` and its tests were compiled and run on Linux. The code in `Sources/NopeCapture`, `App/`
and their tests was written without a compiler for Apple's platforms: build it, and run
`NopeCaptureTests`, the app's unit tests and the affected UI tests, before the pull request.
`docs/api/` and `scripts/package-api-baseline.txt` still have to be regenerated.

## For the device checks

- **VS1, each format.** Which items iOS writes, in the movie or its tracks, against
  `MovieMetadataField.catalog`. `MovieMetadataMappingTests` compares the names with AVFoundation's
  constants on the Mac.
- **VS1, the headers' times.** With Date and Time Taken or Time Zone off, a file whose `mvhd`,
  `tkhd` or `mdhd` holds a time is refused. If `AVAssetWriter` always writes one, no video can be
  saved with the default settings, and the maintainer decides what follows (decision V34).
- **VS1, ProRes RAW.** That distortion correction off leaves the correction data out, and on keeps
  it (decision V14).
- **VS10, the copy.** That every format passes through `AVAssetWriter` unchanged, how long a long
  recording takes, and what happens when the writer fails halfway: a refused sample must end every
  track's copy, not wait. A copy needs the recording's size again in free space.
- **VS10, the timecode.** That editors read it. `AVCaptureTimecodeGenerator` has no documented way
  into `AVCaptureMovieFileOutput`, so the track is added by the copy. The first frame's time is
  taken when the camera confirms the start, so it can be some frames late: measure it.
- **VS4.** A copy reads the recording again, which the file's protection may refuse while the
  device is locked.

## One value to switch

`VideoConfig.metadata(appVersion:)` sets `timecodeWithoutDate`: what a time-of-day timecode does
while Date and Time Taken is off. It is `.fromZero` until the maintainer decides; decision V15 as
written is `.timeOfDay`. The text beside it is `VideoTimecodeText.timecodeExplanation`.

## Left for other groups

- **VU, Settings › Video:** `TimecodeSettingRow`, `ShowTimecodeSettingRow` and
  `ClipNamesSettingRows` (`App/NopeUI/VideoTimecodeRows.swift`) take a binding to the video
  settings. Show the clip names only where drives are offered. Search entries go with the page.
- **VX, drives:** name a clip with `VideoSettings.nextClipName` and `ClipName.free(_:isTaken:)`,
  then call `VideoSettings.advanceClipTake()` once it is saved.
- **VK, signing:** sign after `MoviePreparer` in `RecordingSaver.save`, on the prepared file.
- **VH, Help:** the topics `timecode-clip-names` and `whats-in-this-video`. The topic
  `details-in-each-photo` keeps its id.

## Wording for the Honesty review

New or changed since 1.2, all marked "Draft for the Honesty review" in the code: the footer of
Remove All Optional Details, Neutral File Names, the Location notices (each now names videos), the
Timecode and Clip Names explanations, and the message for a video saved without its timecode.
