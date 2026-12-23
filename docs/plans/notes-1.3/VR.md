# VR: slow motion and time-lapse (issue #22)

What the group built is in `docs/ARCHITECTURE.md` ("Video", "Slow motion and time-lapse").

## Not compiled yet

`NopeCore` and its tests were compiled and run on Linux. The code in `Sources/NopeCapture`,
`Sources/NopeSigning`, `App/` and their tests was written without a compiler for Apple's platforms:
build it, and run `NopeCaptureTests` (`TimeLapseWriterTests`, `VideoBackendTests`,
`SystemMovieRewriterTests`), `RecordingSigningTests`, the app's unit tests and
`testVideoRecordsAndReturnsToPhoto`, before the pull request. The new page has no accessibility audit
yet. `docs/api/` and `scripts/package-api-baseline.txt` still have to be regenerated.

## For the device checks

The list is in `docs/TESTING.md`, "Slow motion and time-lapse on a device" (spike VS12). Three answers
can change the code:

- **Two video data outputs.** The histogram, zebras and Viewfinder Look add one of their own beside the
  time-lapse's. If the session refuses both, they have to share one.
- **HEVC with Automatic.** Each frame is encoded on its own at the bit rate the system recommends for a
  normal recording. If the picture is worse than at a fixed interval, the rate has to be raised.
- **Marking slow motion.** Slow Motion Playback (`VideoSettings.slowMotionPlayback`) has no row until a
  documented way is found (decision V16).

## Choices the plan leaves open

- **Automatic** starts at 0.5 seconds and doubles at 1,200 frames, so a recording longer than ten
  minutes plays for 20 to 40 seconds at 30 fps, and 25 to 50 at 24.
- **Frame Rate** is dimmed during a time-lapse, with "Time-lapse has its own playback rate."
- **Show Timecode** shows the elapsed time during a time-lapse: its timecode counts the file's frames.
- **The interval** is written by the system: "1 frame every 2 sec", where the design has "2 s".
- **The storage** has to keep 200 MB free, or the time-lapse ends and is saved. The movie output has its
  own limit for a normal recording.
- **A time-lapse in progress is lost** if the app is closed or crashes: the file is complete only at its
  end. A normal recording's file is deleted at the next launch too.

## Left for other groups

- **VO, status pills:** the Time-lapse pill comes first (decision V22).
- **VX, drives:** ProRes RAW and fast 4K ProRes need a drive, so no time-lapse was planned for ProRes
  RAW beyond its codec. The free space is read where the file is written.
- **VH, What's in This Video:** `VideoText.name(of:)` has the time-lapse's words.
- **VQ, photo while recording:** the time-lapse's output shares the session with the photo output then.
- **Auto-Lock:** done when the groups were combined: every recording keeps the screen awake until it is
  saved (`CameraModel.keepsScreenForRecording`). Only a time-lapse dims it.

## Wording for the Honesty review

New, in `Honesty.xcstrings`: "Time-lapse, 1 frame every %@", "Time-lapse, automatic interval", the line
under the Time-lapse switch, the note under Automatic, and the title and sentence for a time-lapse that
couldn't be evened out. The signed claim gains a sentence: "A time-lapse: one frame every 2 s, played at
30 frames per second."
