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
- **VS1, the headers' times.** `AVAssetWriter` always writes them (Simulator, 2026-12-24), so the app
  sets them to zero unless both switches are on (`MovieHeaderTimes`). Check on an iPhone that a
  recording, a time-lapse and a copy with a LUT then play in Photos and in an editor, and what Photos
  shows as their date.
- **VS1, the names.** Dump the handler names and the encoder's name of a recording in every format,
  and of the copy `AVAssetWriter` makes, against `MovieAllowlist.handlerNames` and `compressorNames`.
  A name that isn't listed refuses the video, so a missing one must be added before 1.3.0.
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

## Timecode while Date and Time Taken is off

It counts from zero, whichever source is chosen: the maintainer's decision of 2026-12-23, which
narrows V15. `VideoConfig.metadata(appVersion:)` sets it as `timecodeWithoutDate`, and
`VideoTimecodeText.timecodeExplanation` describes it.

## Left for other groups

- **VX, Settings › Video:** Timecode and Show Timecode are on the page. `ClipNamesSettingRows`
  (`App/NopeUI/VideoTimecodeRows.swift`) is not: only recordings to a drive are named so. Add it
  to "Where it is saved" with the drive rows, with its search entry.
- **VX, drives:** name a clip with `ClipNamePattern.name(for:)` and `ClipName.free(_:isTaken:)`,
  then call `VideoSettings.advanceClipTake(after:pattern:)` once it is saved.
- **VK, signing:** sign after `MoviePreparer` in `RecordingSaver.save`, on the prepared file.
- **VH, Help:** the topic `timecode-clip-names` covers timecode and needs the clip names once VX has them;
  `whats-in-this-video` is not written. The topic
  `details-in-each-photo` keeps its id.

## Wording for the Honesty review

New or changed since 1.2, all marked "Draft for the Honesty review" in the code: the footer of
Remove All Optional Details, Neutral File Names, the Location notices (each now names videos), the
Timecode and Clip Names explanations, and the message for a video saved without its timecode.
