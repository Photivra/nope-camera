# Group VP: LUTs in HEVC recordings (issue #362, decisions V9 to V11)

Built on 2026-12-24, after the recording ends rather than while it runs. docs/ARCHITECTURE.md, "A LUT in
a recording", says how.

## Why after the recording

Nothing on the capture path changes, so a frame can't be dropped by the LUT, and the unmodified file
exists first: a recording is never lost for its LUT. The cost is time after the recording and room
for a second file. Device check VS8 measures both, with heat, before release. If it shows that
drawing while recording is fine, `MovieLookRenderer` can be used there too.

## Decisions

- One Also Save Unmodified for photos and one for video: a second video can be many gigabytes.
- The LUT and the switch are taken when the recording starts. The LUT can't be changed until it ends.
- Tone Curve with LUTs is for RAW development only. A standard video already has the camera's curve.
- The file with the LUT is saved first, and Last Photo shows it.

## Not checked yet

- On an iPhone: speed, heat, space, and that Photos and other players show the copy's colors as the
  viewfinder did (VS8).
- What happens when the app leaves the foreground at each step: expected is a video saved without the
  LUT, with the notice.
- The encoder name iOS writes into the copy, against the allowlist (VS1). If it isn't listed, the copy
  is refused and the video is saved without the LUT.
