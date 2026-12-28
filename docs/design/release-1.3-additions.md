# Designs for 1.3.0, part 3: five additions to Video

Status: proposed 2026-12-26 for release 1.3.0. It adds to [release-1.3.md](release-1.3.md)
(part 1) and [release-1.3-ux.md](release-1.3-ux.md) (part 2). Not built when written, and not in
the screen counts of [README.md](README.md). All wording is a draft until the Honesty review.

The maintainer asked on 2026-12-26 for five additions: smoother autofocus, a notice when frames
were dropped, the shutter angle kept when the frame rate changes, exposure and white balance
locked when a recording starts, and a flicker hint. This page designs them as one set, so that
they share places, names and forms, and plans their build.

How this was made, and its limits:

- **Read:** parts 1 and 2, [NOTICES.md](NOTICES.md), the Video settings and camera screen code at
  the 1.3.0 build branch's commit 53044d6d, and what each building group reported about iOS.
- **Nothing was built, run or measured for this page.** What iOS does is taken from Apple's
  documentation as the groups read it, or marked as an assumption with the check that settles it.

## 1. The rule for this set: nothing new on the camera screen

An earlier check found 1.3.0 gaining settings quickly. So:

- **No new element on the camera screen.** Each addition uses a form that exists: the readouts,
  the pills for a setting that isn't at its default, the saved result's banner, the hint stack.
- **Five switches, no pages.** Four go on Settings › Video and one in Settings' Camera group. One
  group is added to Settings › Video; no page is deeper than today.
- **Full auto needs none of them.** At their defaults the camera screen is unchanged, except the
  flicker hint and the dropped frames result, which show only when their cause is there.
- **The dropped frames notice has no setting**: the maintainer asked for none, and a result that
  says frames are missing is not something to switch off.

## 2. Where each setting lives

Settings › Video gains one group, **Focus and exposure**, after "What is recorded"
(part 2, section 6, then has seven groups). "What is recorded" keeps its six rows.

| Setting | Place | Default | Decision |
| --- | --- | --- | --- |
| Smooth Autofocus | Settings › Video › Focus and exposure, first row | On (the maintainer, 2026-12-26) | V44 |
| Smooth Autofocus in Photos | Settings, Camera group, after Focus on Faces | Off (recommended to the maintainer, 2026-12-26) | V44 |
| Keep Shutter Angle | Settings › Video › Focus and exposure, second row | On (recommended to the maintainer, 2026-12-26) | V46 |
| Lock Exposure and White Balance | Settings › Video › Focus and exposure, third row | Off (recommended to the maintainer, 2026-12-26) | V47 |
| Flicker Hint | Settings › Video › On the screen only, after Red Frame While Recording | On | V48 |

Each is an explained switch (`ExplainedToggle`), saved in presets, returned by Factory Defaults
and found by search. A row is hidden where no camera of the device supports it. Siri's Set Video
Option lists the three rows of Focus and exposure; Flicker Hint follows what Red Frame While
Recording does. A recommended default becomes decided when the maintainer confirms it or the
release ships with it.

## 3. How the notices share the camera screen

| Addition | While ready | While recording | After saving |
| --- | --- | --- | --- |
| Smooth Autofocus | Nothing at the default. Off: pill "Smooth AF Off". In Photo, on: pill "Smooth AF" | The pill, dimmed | Nothing |
| Keep Shutter Angle | Nothing at the default. Off: pill "Keeps Shutter Speed". The readout shows the speed and angle, as today | The pill, dimmed | Nothing |
| Lock Exposure and White Balance | On: pill "Lock When Recording" | "H" on the readouts of what is held and "Held" in Live Camera Readout, both existing marks; the pill, dimmed | Nothing |
| Flicker hint | A hint in the lower stack | The same hint; it stays if it was showing | Nothing |
| Dropped frames | Nothing | Nothing: the count is known only from the finished file | The saved result's banner, and a row in What's in This Video |

Rules:

1. **One hint at a time in Video.** When two apply, the order is: what an assistant did, the
   Close-Up suggestion, the flicker hint. Hints are hidden in clean view, as today.
2. **One banner per recording.** Dropped frames join the saved result (signed, not signed);
   they never add a second banner. A failure ("Video not saved") takes the banner's place alone.
3. **Pills follow part 1's rule** (section 4b): one for each Video setting that isn't at its
   default, a tap opens its row, dimmed while recording with "Stop recording to change this".
4. **No chip at the top of the picture is added.** The top keeps the status line, the sound meter
   and the warning chips it has.

## 4. Smooth autofocus (V44)

- **What it is:** iOS can move the lens more slowly when autofocus changes
  (`AVCaptureDevice.isSmoothAutoFocusEnabled`, where `isSmoothAutoFocusSupported`). It changes
  how the lens moves, not the picture.
- **Video:** on by default. **Photo:** off by default, because slower focus can miss a moving
  subject; a person who wants it turns it on. The property is set on the camera, not on a movie
  session, so it applies in Photo too (Apple's documentation; Apple says the slower movement is
  "a behavior that you may want for video capture"). **Untested until an iPhone check:** how it
  looks, which lenses have it, and a change while recording.
- It applies only while focus is automatic: the manual dial and a focus lock don't change. A
  tapped point is still focused, more slowly.
- A lens without it ignores the setting; no note on the camera. Manual focus is unaffected.
- Help: a section in `focus-and-exposure.md`, a line in `video-settings.md`, an A to Z entry.

## 5. Dropped frames (V45)

- **What the app can know** (the group's finding): the movie file output, which records every
  format, reports no dropped frame. So the app reads the finished file's frame times: a gap of
  1.5 frames or more at the camera's fixed rate is counted as missing frames. A time-lapse is
  judged by its own schedule. **Untested until an iPhone check:** that iOS leaves a gap for each
  dropped frame and none otherwise. Frames lost before the first or after the last frame can't be
  counted.
- **When:** only after the video is saved. Nothing shows while recording.
- **Form:** the saved result becomes a Camera banner at warning severity (NOTICES.md, need B),
  not failure: the video is saved. It stays until dismissed or the next recording is saved, and
  is announced with the result. The Apple Watch's last result and Siri's result say the same.
- **What's in This Video:** a row "Missing Frames" with the count, only when it is above zero,
  with a note on how it was counted. With two files (the original and a copy with a LUT) the
  higher count, and the note names the file when they differ.
- **Zero and "couldn't tell" show nothing.** The app never says that no frames were dropped.
- Nothing is written into the file. Help says what causes it (heat, a slow drive, a high data
  rate) and what to try, with an A to Z entry "Dropped frames".

## 6. Keep Shutter Angle (V46)

- **Rule:** it applies to a shutter the person set (Manual, or a mode where the shutter is
  theirs). When the frame rate changes, by the Frame Rate row, a preset, Siri or a format that
  forces another rate, the shutter speed changes so that the angle stays the same. A shutter the
  camera sets is left to the camera. Off: the speed stays and the angle changes.
- **When the camera can't give that speed,** the nearest it can is used and the readout shows
  the real speed and angle. The readout is the sign; nothing else is shown.
- Changing the lens keeps the angle too, when the new lens records at another rate. A preset
  that carries both a rate and a speed keeps its saved speed. Time-lapse takes frames
  by interval, so the setting does not apply there, and Help says so.
- Help: its own short topic, "Keep Shutter Angle", and an A to Z entry beside "Shutter angle".

## 7. Lock Exposure and White Balance (V47)

- **Rule** (the group's reading of Apple's documentation; not run on a device): one switch. When
  a recording starts, whatever the camera was setting automatically is held at its value until
  the recording stops, then returned to automatic. Values set by hand, AE-L and a point locked by
  touch and hold stay as they are. Focus is left alone. The camera gets up to half a second to
  finish adjusting first (an assumption, a `TimingConfig` value). A change of the switch during a
  recording applies to the next one.
- Exposure compensation still works on a held automatic exposure. ProRes RAW already holds white
  balance, so there the switch adds only exposure. Gray card Measure still works while recording
  where it works today.
- Help: a section in `video-settings.md`, and a sentence in `time-lapse-slow-motion.md` that a
  long change of light, such as a sunset, goes dark or bright while held.

## 8. Flicker hint (V48)

- **What the app can know** (the group's finding in the iOS 27.3 SDK): the camera reports
  flicker from artificial light (`AVCaptureDevice.activeExposureSignals`, where
  `supportedExposureSignals` has it). The app measures nothing, and uses no location and no
  machine learning. iOS never says whether the power is 50 Hz or 60 Hz. **Untested until an
  iPhone check:** which devices report it, and whether they do with a manual shutter and in Log.
  On a device or system without the report there is no hint and no setting.
- **When:** in Video, the camera reports flicker, and the shutter in use would show bands under
  both 50 Hz and 60 Hz light. So 1/50, 1/60, 1/100 and 1/120 never show it. Known limit, stated
  in Help: 1/60 under 50 Hz light can band without a hint, because the app can't tell the two
  apart.
- **Form:** a Hint (NOTICES.md, need C) with a light bulb symbol, Learn More and Dismiss. It
  names the shutter speeds that fit the frame rate, or none where none fits.
- **After Dismiss it stays away for one hour,** kept in memory only, as the steady hint's hour
  but counted apart (`TimingOptions.flickerHintQuietTime`, set in `TimingConfig`). The Flicker
  Hint switch turns it off for good. Off shows no pill: it changes nothing recorded.
- The speeds named: 1/50 or 1/60 up to 50 fps, 1/60 or 1/100 at 60 fps, 1/100 or 1/120 at
  100 fps, 1/120 at 120 fps, none at 240 fps.
- Help: its own topic, "Lights That Flicker" (`flicker-hint.md`), and an A to Z entry "Flicker".

## 8a. Show Shutter Angle (the maintainer, 2026-12-28)

Added after the five: a switch for the angle that part 1 showed beside every shutter speed in Video.

- **Setting:** Show Shutter Angle, an explained switch in Settings › Video › On the screen only,
  after Show Timecode. Off by default. Siri's Set Video Option lists it.
- **Off:** the Shutter readout, its dial, the list of controls, VoiceOver's values and the Live
  Camera Readout show the shutter speed alone, as in Photo. **On:** they show the angle beside
  the speed, as part 1 section 4b describes. The speed is never replaced.
- **With Keep Shutter Angle:** that switch works with the angle shown or hidden, and its text and
  its pill ("Keeps Shutter Speed") don't change. Show Shutter Angle's own line says so.
- No pill when on: it changes only what the readouts show.
- Draft strings: "Show Shutter Angle"; under it, "Shows the shutter's angle, such as 180°, beside
  the shutter speed. Keep Shutter Angle works with it on or off." Help: the Live Camera Readout
  section of `video-histogram-readout.md`.

## 9. What the app may say

- Smooth autofocus changes how the lens moves. No text says it changes, or does not change, how
  much the picture is processed.
- "Missing" is said only for a count read from the file. "Dropped" names the cause, in the
  banner's title and in Help. No text says a video has no dropped frames.
- "May flicker", never "flickers": the camera reports the light, not the result in the video.
- "Keeps" and "held" describe what iOS documents for a locked exposure and white balance; the
  half second before the lock is an assumption until measured.
- "Keeps the angle" is true to the nearest speed the camera has; the readout shows the real one.
- None of the five writes anything into a file, and the privacy allowlist does not change.

## 10. Draft strings

"H" marks a string for `Honesty.xcstrings`. Numbers continue part 2's.

| No. | Where | Text |
| --- | --- | --- |
| VT96 | Row, Settings › Video | Smooth Autofocus |
| VT97 | Under it | Focus changes more slowly, so it looks smoother in a video. |
| VT98 | Row, Settings, Camera | Smooth Autofocus in Photos |
| VT99 | Under it | Focus changes more slowly. It can be too slow for moving subjects. |
| VT100 H | Banner title | Video Saved With Dropped Frames |
| VT101 H | Banner sentence (plural string) | 1 frame is missing from this video. / 12 frames are missing from this video. |
| VT102 H | Row, What's in This Video | Missing Frames |
| VT103 H | Note under it | Counted from gaps in the file's frame times. Frames lost before the first or after the last frame can't be counted. |
| VT104 H | Apple Watch and Siri result | Video saved, frames missing |
| VT105 | Row, Settings › Video | Keep Shutter Angle |
| VT106 | Under it | When the frame rate changes, the shutter speed changes to keep the angle you set, such as 180°. Applies to a shutter you set yourself. |
| VT107 | Pill, when off | Keeps Shutter Speed |
| VT108 | Row, Settings › Video | Lock Exposure and White Balance |
| VT109 H | Under it | When a recording starts, the camera keeps its exposure and white balance until the recording stops. Focus still changes. |
| VT110 | Pill, when on | Lock When Recording |
| VT111 | Group heading | Focus and exposure |
| VT112 H | Hint, two speeds | Lights may flicker in the video. Try a shutter of 1/50 or 1/60. |
| VT113 H | Hint, one speed | Lights may flicker in the video. Try a shutter of 1/60. |
| VT114 H | Hint, no speed fits | Lights may flicker in the video at this shutter speed. |
| VT115 | Row, Settings › Video | Flicker Hint |
| VT116 | Under it | Shows a hint when the camera reports flickering lights and the shutter speed may show them as bands. After you close it, it stays away for an hour. |
| VT117 | Pills | Smooth AF Off (Video); Smooth AF (Photo) |

Speeds in VT112 and VT113 are placeholders formatted by the system.

## 11. Build plan

One group builds each addition on its own branch from the 1.3.0 build branch; the build branch
merges them, with no pull request per feature (as the rest of 1.3.0).

1. **Shared files.** All five add to `VideoSettings`, `VideoConfig`, `VideoSettingsRows`,
   `VideoStatePills`, the string catalogs and `manual/settings.json`. Each group adds single
   lines only. The group case `focusAndExposure` and VT111 are added by whichever of V44, V46 and
   V47 merges first.
2. **Merge order:** V47, V46, V44 (the new group's rows), then V48, then V45. The order only
   eases the merges; no addition depends on another.
3. **Each group delivers:** the model logic with unit tests at 100% of lines and branches; the
   row and its strings with translator comments; the Help section and A to Z entry (a short
   topic of its own where the named topic is at its word limit)
   (`scripts/build-manual.py` output committed); the row in
   `docs/research/capture-and-file-settings.md`; and its notice in [NOTICES.md](NOTICES.md)'s
   inventory (V45 under need B, V48 under need C).
4. **Device checks, added to `docs/TESTING.md` and labelled untested until run:** smooth
   autofocus in a photo session (V44); a dropped frame leaves a gap and nothing else does (V45);
   the nearest speed at each rate (V46); the hold and its half second (V47); which devices report
   flicker, with a manual shutter and in Log (V48).
5. **Reviews before release:** the H strings go to the Honesty review; part 2's figures
   `settings-video.html` and `camera-video.html` gain the new group and the hint.
