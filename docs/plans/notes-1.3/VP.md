# Group VP: LUTs in HEVC recordings (issue #362, decisions V9 to V11)

First built on 2026-12-24 as a second pass after the recording ended. The maintainer's decision of
2026-12-25: the LUT goes into the video while it records. docs/ARCHITECTURE.md, "A LUT in a recording",
says how.

## What that changes

- The picture is encoded once instead of twice, and nothing is waited for after the recording.
- The iPhone draws every frame while it records. If it can't keep up, frames are missing from the video.
- With Also Save Unmodified off there is no unmodified video to fall back to: if the LUT can't be drawn,
  the recording doesn't start, or ends with what there is.
- With it on, two videos are encoded at the same time.

## Decisions

- One Also Save Unmodified for photos and one for video: a second video can be many gigabytes.
- The LUT and the switch are taken when the recording starts. The LUT can't be changed until it ends.
- Tone Curve with LUTs is for RAW development only. A standard video already has the camera's curve.
- The file with the LUT is saved first, and Last Photo shows it.
- One file ending ends the recording: nobody goes on filming with half of what they asked for.

## Not checked yet

VS8, on an iPhone: docs/TESTING.md, "A LUT in a video on a device". If a frame rate can't be recorded
through a LUT, the format's row has to say so, and the app has to stop offering the two together.

The time left isn't shown for HEVC yet, because its data rate isn't known (`VideoPlan.estimatedBytesPerSecond`).
Once it is, it has to count two files while the unmodified video is recorded too.
