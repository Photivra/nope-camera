# Notes: HEVC's data rate and 8-bit standard video (issue #22)

Working notes for whoever combines the 1.3.0 branches; removed before the release pull request.

## Decisions

- **V42** (the maintainer, 2026-12-24): there is no HDR video format. Apple Log and ProRes RAW are the
  path to HDR, by editing; the other formats stay in standard range. It replaces an earlier answer of the
  same day, whose format was written and taken out again. V12 stands: one format without Log or RAW.
- **V43** (the maintainer, 2026-12-24): HEVC is recorded at a high data rate, with no setting. The
  numbers are a proposal: 100 Mbit/s in 4K up to 30 fps, 150 up to 60 fps, 200 above, and as much for
  each pixel in other sizes, or iOS's own rate where that is higher. They are the rates Sony's
  ILCE-7RM5 offers for 10-bit 4:2:0 HEVC (`HEVCDataRate.high` has the source).

## Also changed

Standard video now takes 8-bit pixels where a camera has no 10-bit format with standard colors.
Before, such a camera had no standard video at all.

## What was tested

- `NopeCore` compiles with Swift 6.3.3 on Linux. Its unit tests were not run.
- **Not compiled:** `NopeCapture`, `NopeSigning`, the app and all their tests.
- `docs/api` and `scripts/package-api-baseline.txt` are not regenerated.
- The device checks are in `docs/TESTING.md`, "Standard video's formats and HEVC's data rate on a device".

## For the plan (branch `plan-1.2.0`)

`docs/plans/1.3.0.md`: V42 and V43 in the table of section 4. Section 5.1a says "10-bit HEVC" for every
other iPhone; it is 8-bit where the camera has no 10-bit format with standard colors.

## Left open

Time left isn't shown for HEVC: it needs the rates measured on an iPhone.
