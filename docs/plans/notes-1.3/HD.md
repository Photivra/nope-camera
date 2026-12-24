# Notes: HDR video and HEVC's data rate (issue #22)

Working notes for whoever combines the 1.3.0 branches; removed before the release pull request.

## Decisions

- **V42** (the maintainer, 2026-12-24): 1.3.0 has one HDR format, labeled as processed and never the
  default. It ships only after a check on an iPhone. It adds to V12, which allowed one format without
  Log or RAW.
- **V43** (the maintainer, 2026-12-24): HEVC is recorded at a high data rate, with no setting. The
  numbers are a proposal: 100 Mbit/s in 4K up to 30 fps, 150 up to 60 fps, 200 above, and as much for
  each pixel in other sizes, or iOS's own rate where that is higher. They are the rates Sony's
  ILCE-7RM5 offers for 10-bit 4:2:0 HEVC (`HEVCDataRate.high` has the source).

## Why this format

10-bit HEVC with Hybrid Log-Gamma in BT.2020 is the least processed HDR an iPhone records that plays
without an editor. In that color space iOS ignores `isVideoHDREnabled`: HDR "is effectively always on
and can't be disabled"
(<https://developer.apple.com/documentation/avfoundation/avcapturedevice/isvideohdrenabled>). The camera
takes a short exposure beside the normal one when the scene needs it, and adds Dolby Vision data to each
frame (<https://developer.apple.com/wwdc21/10047>). Apple Log and ProRes RAW hold a wide range with less
processing, but need an editor.

## Also changed

Standard video now takes 8-bit pixels where a camera has no 10-bit format with standard colors.
Before, such a camera had no standard video at all.

## What was tested

- `NopeCore` compiles with Swift 6.3.3 on Linux. Its unit tests were not run.
- **Not compiled:** `NopeCapture`, `NopeSigning`, the app and all their tests.
- `docs/api` and `scripts/package-api-baseline.txt` are not regenerated.
- The device checks are in `docs/TESTING.md`, "HDR and HEVC's data rate on a device".

## Waiting on the maintainer

- Five texts in `Honesty.xcstrings` whose comments name V42, and the signature's sentence for HDR video
  (`ContentCredentialsManifest`).
- `AGENTS.md`, "Honesty", says of video: "Frames are never merged." That is not true of HDR video, where
  the camera can combine exposures. Proposed: "The app never merges frames; the camera may combine
  exposures only in the HDR format, which says so and is recorded only when the person chooses it."
  Not changed on this branch.

## For the plan and the design (branch `plan-1.2.0`)

- `docs/plans/1.3.0.md`: V42 and V43 in the table of section 4; video HDR in section 3.1 and in the
  table of section 3.5 is off except in the HDR format; the HDR format in the table of section 5.1a, on
  every device whose camera has `HLG_BT2020`.
- `docs/design/release-1.3.md`: VT17 becomes "Video HDR Is Your Choice" on a device that records HDR,
  and the Format row of section 5 lists "HEVC HDR · Processed" last.

## Left open

Time left isn't shown for HEVC: it needs the rates measured on an iPhone.
