# VA and VI: sound for video (issue #22)

What the groups built is in `docs/ARCHITECTURE.md` ("Sound") and `docs/PRIVACY.md`.

## Not compiled yet

`NopeCore`, `PCMSamples` and `SoundAccumulator`, with their tests, were compiled and run on Linux.
The rest of `Sources/NopeCapture`, `App/` and their tests was written without a compiler for Apple's
platforms: build it, and run `NopeCaptureTests`, the app's unit tests and the affected UI tests,
before the pull request. `docs/api/` and `scripts/package-api-baseline.txt` still have to be
regenerated.

## For the device checks

`docs/TESTING.md`, "Sound for video on a device" (VS7 and VD6).

## Wording for the Honesty review

New in `Honesty.xcstrings` and not from the design's string table: "Bluetooth: lower sound quality",
"The microphone you chose isn't connected. Until it is, iOS chooses one." and "Input gain makes the
recorded sound louder or quieter. It changes the file."

## Left open

- Held sideways, the meter belongs in the bar beside the picture (decision V32). It sits at the
  picture's top corner until the sideways placement of the camera's video readouts is built.
- A recording started from Siri or the watch before the microphone was asked for (VT68), and Set
  Sound (VT82), belong to the group for Siri and the watch (VW).
- The limit on the app's Help text went from 260 KB to 280 KB: the shared 1.3 branch was at 259 KB,
  and the two topics here bring it to 264 KB. It is the project's own budget; at about 2.6 KB a
  topic, the 1.3 topics still to come fit in it.
