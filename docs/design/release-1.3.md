# Designs for 1.3.0: video

Status: proposed 2026-12-19 for release 1.3.0, with [docs/plans/1.3.0.md](../plans/1.3.0.md). Not
built, and not in the screen counts of [README.md](README.md). Part 2,
[release-1.3-ux.md](release-1.3-ux.md), reviews this design against issue 74's checklist and
designs what this page leaves open; its decisions V20 to V26 (2026-12-21) are applied here. Sections follow the maintainer's
answers to decisions V1 to V8 (plan, section 4) as they come; a section that rests on a decision
not yet answered is written to the recommended option and says so. All wording is a draft until
the Honesty review.

How this was made, and its limits:

- Issues #22 and #251 were read with their comments on 2026-12-19.
- **Nothing was built, run or measured.** Statements about what iOS does cite Apple's
  documentation (plan, section 5) or are marked as assumptions with the spike that settles them.

Rules every section follows (as in 1.2.0): shared parts and a form chosen by need; Quick Controls
(Q) gains only the Sound switch; no setting copies an iOS setting; Night Mode stays red on black
for everything the app draws; accessibility is part of each design (contrast, Dynamic Type with no
clipping, 44-point targets, VoiceOver labels and order, Reduce Motion, Differentiate Without
Color, right-to-left); U.S. English, "Photivra Nope Camera" in full where the app is named in
documentation. Draft strings are numbered VT1 and up (section 9); "H" marks a string for
`Honesty.xcstrings`.

| Section | Issues | What |
| --- | --- | --- |
| 1 | 22 | Switching between Photo and Video (V2, decided; its place and shape changed by V27) |
| 2 | 22 | The record button and recording state |
| 3 | 22 | The format line and its labels (V1) |
| 4 | 22 | Tools in Video: what carries over, the audio level meter |
| 5 | 22, 251 | Video settings (V3, V4, V5, V7) |
| 6 | 22 | The viewfinder for Log and RAW (V6, decided) |
| 7 | 22 | The Honesty screen's Video section |
| 8 | 22, 251 | Warnings and results |
| 9 | | Draft strings |

## 1. Switching between Photo and Video (V2, decided 2026-12-19; V27, decided 2026-12-22)

- **One round button in the lens row** (V27, decided 2026-12-22; it replaces V2's two-item
  switch on a row of its own above the shooting modes). It sits after Switch Camera, at the end of
  the row, and has Switch Camera's size and style. It shows only on devices that can record video
  (every supported device), and only while Settings › Shooting Modes › Camera is Photo and Video
  (V29, below). "The switch" in this design and in part 2 means this button.
  - **The symbol shows what a tap does,** as Switch Camera's does: a video camera in Photo, a
    still camera in Video. The mode the camera is in is shown by the rest of the screen: the
    shooting modes row and the white shutter in Photo; the format line and the `recording` disc in
    Video.
  - **Names:** "Switch to Video" in Photo and "Switch to Photo" in Video (VT1, VT2), for
    VoiceOver, Voice Control and the Large Content Viewer. VoiceOver also announces the new mode
    after the change.
  - **No row is added,** so the picture keeps the size it has in 1.2.0.
  - **The lens buttons stay centered under the picture,** where they are in 1.2.0 (the
    maintainer, 2026-12-22). Switch Camera and the Photo and Video button share the space after
    them.
  - **The Manual Controls button reads "A" or "M" at every size** (V28, the maintainer,
    2026-12-22; 1.3.0 only, 1.2.0 stays as built). It is a round button of Switch Camera's size:
    "A" in the row's plain style while the camera sets everything, "M" filled while Manual
    Controls are on, as the word button is filled in 1.2.0.
    - Its spoken names stay whole: VoiceOver reads "Manual Controls", with the value "Auto" or
      "Manual"; Voice Control answers to "Manual Controls"; the Large Content Viewer shows
      "Auto" or "Manual".
    - A letter is less clear than a word to someone new. Quick Start's camera page names the
      button and its two letters, and Help's Manual Controls topic and A to Z entry say "A" and
      "M" where they said "Auto" and "Manual" (`manual/`, the `{ui:Manual Controls button: ...}`
      tokens). Not tested with people.
  - **Spacing** (the maintainer, 2026-12-22). The rule, in order:
    1. The lens buttons are centered. The Manual Controls button starts at the leading margin
       and the Photo and Video button ends at the trailing margin, each the same distance from
       its edge of the screen (14 points at 393 points wide), so the row's two ends mirror each
       other.
    2. The gap from the lens buttons to Switch Camera and the gap from it to the Photo and Video
       button are equal.
    3. Where those two gaps would be under 6 points, the lens buttons move toward the leading
       side until the three gaps in the row are equal. No button is dropped and no target goes
       under 44 points.
  - **The gaps this gives** (measured on a screenshot of the app at 393 points with three lens
    buttons; every other row is computed from those sizes and drawn, not run on a device, and
    assumes the buttons and margins keep those sizes):

    | Width | Rear lens buttons | Gap before the lens buttons | The two gaps after them | Lens buttons |
    | --- | --- | --- | --- | --- |
    | 393 points | Three | 77 points | 19 points each | Centered |
    | 393 points | Four (an estimate) | 55 points | 8 points each | Centered |
    | 375 points | Three (iPhone 11 Pro) | 68 points | 14 points each | Centered |
    | 375 points | Two (iPhone 12 mini, 13 mini) | 90 points | 25 points each | Centered |
    | 375 points | One (iPhone SE) | 112 points | 36 points each | Centered |
    | 320 points (Display Zoom) | Three | 14 points | 14 points each | 27 points toward the leading side (rule 3) |
    | 320 points | Two | 62 points | 11 points each | Centered |
    | 320 points | One | 84 points | 23 points each | Centered |

    More lens buttons than these, and the larger text sizes, follow the row's existing rules for
    tight widths. **Assumption:** 320 points is the narrowest width, an iPhone with a 375-point
    screen and Display Zoom on. The other placement drawn, the Manual Controls button one equal
    gap before the lens buttons, was not chosen: the maintainer keeps the button at the edge.
  - **Known weak point:** in Video the still camera symbol sits beside Switch Camera, which is
    also a camera shape. The two symbols must be told apart at a glance; this is checked in the
    design comps and in the release's UX review, with people if it can be. Not tested: the row at
    the larger text sizes.
- **Photo Only and Video Only** (V29, decided 2026-12-22). Settings › Shooting Modes gains a
  picker, **Camera**: Photo and Video (the default), Photo Only, Video Only. It replaces the
  switch that hid Video.
  - **Only the camera screen changes.** In Photo Only or Video Only the Photo and Video button
    is not shown, the camera stays in that mode, and Switch Camera ends at the trailing margin
    as it does in 1.2.0. The other mode's settings stay in Settings, unchanged.
  - **The Manual Controls button is full size again** in Photo Only and Video Only (the
    maintainer, 2026-12-22): its icon and the word "Auto" or "Manual", as in 1.2.0, in the room
    the Photo and Video button leaves. With Photo and Video it stays "A" or "M" (V28). The
    lens buttons stay centered. The word is used where "Manual" leaves at least 6 points before
    the lens buttons; where it doesn't, the button reads "A" or "M" in both states, so it never
    changes shape when Manual Controls are turned on. Computed from the sizes measured at 393
    points ("Manual" is taken as 109 points wide from the 1.2.0 mockup, an estimate; not run on
    a device):

    | Width | Rear lens buttons | Manual Controls button | Gap before the lens buttons, Auto and Manual |
    | --- | --- | --- | --- |
    | 393 points | Three | Word | 36 and 7 points |
    | 393 points | Four (an estimate) | Letter | 55 points |
    | 375 points | Three (iPhone 11 Pro) | Letter | 68 points |
    | 375 points | Two (iPhone 12 mini, 13 mini) | Word | 49 and 20 points |
    | 375 points | One (iPhone SE) | Word | 71 and 42 points |
    | 320 points (Display Zoom) | Three | Letter | 40 points |
    | 320 points | Two | Letter | 62 points |
    | 320 points | One | Word | 44 and 14 points |
  - **Photo Only** never uses or asks for the microphone, shows no Video pills and looks as
    1.2.0 does apart from the "A" or "M" button.
  - **Video Only** takes no photos at all: the photo button never shows while recording, and
    Settings › Video › Photo While Recording is dimmed with "The camera is set to Video Only."
    (VT93). The shooting modes row is never shown; the Timer stays in the Q menu.
  - **Actions for the other mode say why not** and capture nothing: Siri, Shortcuts, the Lock
    Screen and Control Center controls, the Apple Watch, Camera Control and the volume buttons
    act only on the mode the camera has. A photo action in Video Only answers "The camera is
    set to Video Only. Change Camera in Settings, Shooting Modes." (VT91); a recording action in
    Photo Only answers the same with "Photo Only" (VT92). Set Camera Mode answers the same way.
  - **Presets save it,** with the mode. Loading a preset can make the camera Photo Only or
    Video Only; the preset's summary names it.
  - Changing it during a recording, a series or a countdown waits until that ends, as the switch
    does (VT3).
- **In Video,** the shooting modes row (Single, Timer, Burst, Interval) is replaced by the format
  line (section 3); the shutter becomes the record button (section 2). The self-timer stays
  available in Video (it delays the start of a recording), from the Q menu.
- **The switch is locked while recording** and while a photo series or countdown runs; tapping it
  then says why (VT3).
- The choice is remembered across launches and saved in Presets. A Siri action and a Shortcuts
  action set it.
- Not a swipe: left and right swipes on the picture choose picture styles (#362, PS6).
- **Lock Screen camera** (V8, decided 2026-12-19): the same switch, where VD4 shows iOS lets the
  capture extension record video. Recordings made while locked follow the extension's rules for
  captured content; Record To a drive is not offered there.
- **Accessibility:** VoiceOver reads "Camera mode, Photo, 1 of 2"; a haptic marks the change
  (AGENTS.md: haptics "signal a lens or mode change"); Voice Control names "Photo" and "Video".

## 2. The record button and recording state

- The shutter's ring, with a red disc inside (the system's convention for record). The disc and
  the square are red by default; a theme may match them to its own colors (the maintainer,
  2026-12-21; [release-1.3-ux.md](release-1.3-ux.md), F5). While
  recording, the disc becomes a rounded square; with Reduce Motion it changes without animating.
  Differentiate Without Color: the shape changes, not only the color. Night Mode draws it red on
  black like the rest (the disc becomes a filled red ring with a "REC" glyph, so it is not color
  alone).
- **Starting and stopping:** a tap, the volume buttons, Camera Control, the Watch, Siri and
  Shortcuts. Each start and stop gives a haptic and a VoiceOver announcement (VT5, VT6). Holding
  the button does nothing different in Video.
- **Elapsed time** shows above the picture on its solid backing, in hours, minutes and seconds
  (`Duration.formatted(.time(pattern: .hourMinuteSecond))`), with a red dot and "REC" text beside
  it. VoiceOver reads it on request, not every second.
- **Tally** (the maintainer, 2026-12-21: "Do the on screen and Apple Watch option"): iPhones
  have no small light an app can control (the only light on the back is the flash, which would
  light the scene), so the tally is shown on screens:
  - **On screen:** while recording, a solid red frame around the picture's edge, drawn by the app
    (custom drawing is allowed for viewfinder overlays), thick enough to see from a distance, plus
    the red dot and "REC" text (so it is not color alone). It is never part of the recording. It
    does not blink (Reduce Motion, and nothing important on a timer). In Night Mode it stays red
    on black. Settings › Video has a Red Frame While Recording switch (V25, decided 2026-12-21;
    first drafted as Tally Frame), on by default, for people who find it in
    the way; the dot and "REC" always show.
  - **Apple Watch:** while the phone records, the watch app shows a red recording screen with
    "REC" and the elapsed time, readable at a glance by someone off camera, and its stop button.
    It extends the package's Watch link (decisions 199, 200): a recording state message the phone
    sends at start and stop, not every second (the watch counts the time itself). VoiceOver on the
    watch reads "Recording, <time>".
  - **Watch haptics** (the maintainer, 2026-12-21: "Can we use watch haptics to inform the user of
    the state of recording?"): the watch plays a distinct haptic for each change of recording
    state, sent with the same Watch link message, so the person knows without looking:
    - recording started: `.start`;
    - recording stopped and saved: `.stop`;
    - recording failed, or the drive was disconnected: `.error`, with the failure text on screen
      (VT36) until it is seen and read by VoiceOver.

    The watch app has no settings of its own, so the settings are on the phone, in Settings ›
    Video › Watch Haptics (VT35), and are sent to the watch over the Watch link (the maintainer,
    2026-12-21: "Ok add settings that can be configured for haptics"):
    - **Watch Haptics** (VT35): the main switch, on by default. Off hides the rows below.
    - One row per event, each with its own switch (on by default) and a **Pattern** picker:
      **Recording Started** (VT38, default Start), **Recording Saved** (VT39, default Stop),
      **Recording Failed** (VT40, default Error; covers a disconnected drive).
    - The patterns are the system's own watch haptics only, never custom ones (`SensoryFeedback`):
      Start, Stop, Success, Warning, Error, Increase, Decrease (VT41 to VT47). The pickers allow the
      same pattern for two events; the row's footer says the events then feel the same.
    - **Try on Apple Watch** (VT48) under each picker plays that pattern on the watch, through the
      Watch link. It works only while the watch app is open; otherwise the row says "Open nope. on
      your Apple Watch to feel it" (VT49).
    - **Reset Watch Haptics** (VT50) returns these rows to their defaults. Factory Defaults resets
      them too, and presets save them like other Video settings.
    - These are configs Nope passes to the package's Watch link (principles 211, 212): the
      package carries an event and a pattern; Nope's defaults live in `App/NopeUI/Configs/`.

    No repeating or "still recording" tap is offered: it would need a timer running on the watch
    (AGENTS.md, Battery) and would play only with the wrist raised. The haptics are never the only
    signal: the watch screen and the phone show the same state in text. They follow the watch's own
    haptic settings (Settings › Sounds & Haptics on the watch), as the existing remote shutter's do.

    **Limit (Apple's documentation):** `WKInterfaceDevice.play(_:)` "has no effect" while the watch
    app is in the background or inactive; only an active workout session can play haptics in the
    background. Extended runtime sessions are limited to self care, mindfulness, physical therapy
    and smart alarm uses, and must match the app's real use, so a camera remote can't use one. So
    the haptics play only while the watch app is open and active (wrist raised, Nope on screen). A
    change that happens while the wrist is down is shown on the watch the next time it is raised,
    without a haptic. Whether the `sensoryFeedback` haptics play with the wrist down and the
    always-on display showing the app is an **Assumption** (no, per the documentation) until device
    check VD5. The watch's help text says this in plain words (VT37).
- **Lenses** can be switched before recording; while recording, the lens buttons are dimmed (V26,
  decided 2026-12-21: issue 303's rule of no dimming covers captures and series, not recordings) and
  say why (VT4). **Assumption:** switching lenses mid-recording on a single-lens device input is
  not seamless; the plan does not offer it.

## 3. The format line and its labels (V1, decided)

One line in place of the shooting modes row, tappable to open Video settings' Format page:

| Device and choice | Line (VT7 to VT10) |
| --- | --- |
| ProRes RAW, open gate | "ProRes RAW · Open Gate · 30 fps · 12 min left" |
| ProRes RAW, 4K | "ProRes RAW · 4K · 30 fps · 18 min left" |

With ProRes RAW, the line adds "· Lens data kept" (VT10a) and the viewfinder shows the distortion-corrected picture (V14); the file's pixels are not corrected. The Honesty row for ProRes RAW adds: "The file keeps the lens's correction data for your editor. The picture is not corrected." (VT11a, H)
| Apple Log 2 or Apple Log, ProRes (V13) | "Apple Log 2 · ProRes · 4K · 30 fps · 40 min left" |
| Apple Log 2 or Apple Log, HEVC (V13) | "Apple Log 2 · HEVC · 4K · 30 fps · 9 h left" |
| Apple Log on a Log 2 device (V13) | "Apple Log · ProRes · 4K · 30 fps · 40 min left" (each curve is its own choice in Format) |
| Standard | "HEVC · Processed · 4K · 30 fps · 3 h 10 min left" |

- The time left is worked out from the free space (or the drive's, or Pro Video Storage's) and the
  format's data rate, and leaves room for the signed copy when signing is on (plan, 3.4).
- The format name links to the Honesty screen's row for that format (section 7).
- At accessibility text sizes the line wraps onto two lines; the time left stays whole.

## 4. Tools in Video

Carry over unchanged: lens buttons, manual exposure (with the shutter shown also as a shutter
angle at the current frame rate), focus and white balance (with ProRes RAW it holds a set value, as Apple
requires: plan, 5.1; see Manual Controls in Video below), histogram, zebras, focus peaking, grid, level, Light Meter,
overlays and their positions (#259), clean view, Night Mode, privacy cover.

**Manual Controls in Video** (V31, decided 2026-12-22). The same button, readout row and dials
as in Photo: exposure compensation, ISO, shutter, aperture, focus and white balance on the lower
edge of the picture, each marked "A" or "M", then Manual Tools.

**The rule** (the maintainer, 2026-12-22): manual controls get as much flexibility as possible. A
manual control is limited in Video only where iOS, the lens or the recording format forces it,
and then the control says so. The app adds no limit of its own.

- **Every value can be changed while recording** (V31): exposure compensation, ISO, shutter,
  focus and white balance. The readouts and dials are not dimmed during a recording (V26 dims
  only what changes the file's format), and each change shows in the video. Turning Manual
  Controls on or off, and Set All Controls to Auto in Manual Tools, stay available.
- **The shutter readout shows its angle** beside the "A" or "M" mark ("1/60" with "180°" at 30
  frames a second), so the readout keeps its width. The dial's title shows both.

**The limits that remain, and what forces each:**

| Control | Limit | Forced by |
| --- | --- | --- |
| Shutter | The dial offers every exposure time iOS accepts for the format at the chosen frame rate. **Assumption:** that stops at the frame's duration (1/30 s at 30 frames a second), since a longer exposure can't fit in one frame; VS1 measures the real range, and the dial follows what it finds, not this assumption | iOS and the frame rate |
| ISO | The range of the video format, which can be narrower than the photo format's | iOS (`activeFormat`) |
| White balance with ProRes RAW | No continuous Auto: the camera holds one set of gains (`setWhiteBalanceModeLocked(with:)`, plan 5.1). The value can still be chosen: the dial sets it before recording, and "Auto" there means measure the scene once and hold it. The readout shows the held value with "M", or "Held" after a one-time measure; it never says only "Locked". **Assumption:** the held value can also be changed during a recording by locking again with new gains; VS1 checks. The editor can change white balance afterward in any case, since ProRes RAW leaves it to the editor | Apple's requirement for ProRes RAW |
| Aperture | "n/a" where the lens has a fixed aperture, as in Photo | The lens |
| Focus | "n/a" on a lens with fixed focus, as in Photo | The lens |
| Exposure compensation | As in Photo: it acts only while the camera sets ISO or shutter | How exposure works |

Not manual controls, and unchanged: the format, resolution and frame rate can't change inside
one file, and the lens buttons are dimmed while recording (V26).

Not in Video: Burst, Bracket, Interval, Astro, Photo Size, copies settings (they are photo only).
Their controls are hidden in Video, not dimmed.

New:

- **Audio level meter:** two thin bars (one when mono) beside the elapsed time, drawn by the app
  (custom drawing is allowed for viewfinder overlays). Peak marks at -12 and 0 dBFS; clipping turns
  the bar's end into a filled block with a "!" mark (not color alone). VoiceOver value: "Sound
  level, normal / loud / clipping". With Sound off, the meter is replaced by "No sound" with a
  struck-through microphone symbol.
  Monitoring (the maintainer, 2026-12-21: "Add audio monitoring suggestions to 1.3"): the meter
  shows before and during recording, so levels can be checked first. A thin peak-hold line stays
  at the loudest level for two seconds; a clip stays marked, with "Clipped" text (VT51), until the
  recording stops or the meter is tapped, so a short clip is not missed (nothing important
  disappears on a timer). The levels are measured from the same sound the file gets, through an
  `AVCaptureAudioDataOutput` beside the movie output (allowed together from iOS 26, WWDC25 session
  251), with Accelerate; they are not taken from `AVCaptureAudioChannel`'s power levels, which
  read a constant -120 dB on iOS 26.4 (Apple forum 820658, FB22272504, fixed in iOS 27). The
  meter never changes the sound recorded.
- **Headphone monitoring** (same request): Settings › Video › Headphone Monitoring (VT52), off by
  default, plays the incoming sound to connected headphones while the camera is in Video, before
  and during recording, so the person hears what is recorded. iOS has no built-in monitor feed
  for capture (`AVCaptureAudioPreviewOutput` is macOS only), so the app plays the
  `AVCaptureAudioDataOutput` samples itself. Rules:
  - Headphones only (wired, USB-C or Bluetooth); never the speaker, which would feed back into the
    microphones. With no headphones connected, the row says "Connect headphones to listen"
    (VT53) and nothing plays.
  - A Monitor Volume slider (VT54) under the switch; it changes only what is heard, never the
    file.
  - Wireless delay: Bluetooth headphones, AirPods included, play the sound late, so it does not
    match the lips or the picture. The row's explanation (VT55), the Help topic and the manual say
    so in plain words and recommend wired or USB-C headphones for monitoring. While Bluetooth
    headphones are the output, the row shows a note "Wireless headphones play the sound late"
    (VT56). The delay is measured on devices in VD6, and no number is stated until then.
  - **Assumption:** playing to Bluetooth headphones does not move the recording input to the
    headset's microphone (the audio session keeps the built-in microphones as input, with
    Bluetooth used only for output). VD6 checks; if iOS moves the input, monitoring on Bluetooth
    is not offered and the row says why.
  - The monitor is the person's own listening; nothing is announced by sound alone (AGENTS.md,
    Hearing). VoiceOver speech and the monitored sound share the headphones; VoiceOver keeps
    priority.
- **Storage:** the time left (section 3).
- **Recording to a drive** (the maintainer, 2026-12-21: "when video is being saved to external
  drive, display an indicator to the user confirming that is happening"): while Record To is set
  to a drive and the camera is in Video, a drive indicator sits beside the time left: an external
  drive symbol with the text "Drive" (VT28), so it is not a symbol or color alone. While
  recording, the indicator reads "Recording to <drive name>" (VT29) and the time left is the
  drive's. If the drive is missing or not writable, it reads "Drive not connected" (VT30), the
  record button explains why it cannot start, and nothing records to the iPhone instead. VoiceOver
  reads the indicator as part of the format line, and announces "Recording to <drive name>" when a
  recording starts. When the recording ends, the result reads "Video saved to <drive name>"
  (VT31) in place of "Video saved".

## 4a. Standard video tools (the maintainer, 2026-12-21)

The maintainer asked which features standard for a video app the plan lacked, and chose to add
all of them except anamorphic desqueeze ("Add all but 7"). Pre-record stays out (it would keep the
camera recording all the time; AGENTS.md, Battery) and wind noise removal stays out (V3). Each tool
below is shown only where the device supports it, and none changes the recorded picture or sound
unless its row says so. Questions V15 to V18 were decided on 2026-12-21 (plan, section 4).

- **Frame guides** (group VG): Settings › Video › Frame Guides: Off (default), 2.39:1, 1.85:1,
  16:9, 9:16, 4:5, 1:1. Thin lines with shaded outside on the viewfinder, drawn by the app (an
  overlay, like the grid), never recorded; the format line names the ratio ("Guide 2.39:1",
  VT57). VoiceOver reads the guide in the format line.
- **False color** (group VG): a viewfinder tool beside zebras, off by default. It colors the
  picture by brightness in bands, with a legend of the bands and their levels on a solid backing,
  so it is not color alone. It is a viewfinder lookup table through 1.2.0's live LUT path (#350,
  group LT), never recorded. On Log and ProRes RAW the levels are read through the curve's
  published conversion; the legend says "Approximate" there (VT58). The band colors are the
  app's own scale, documented in Help; no other product's scale is copied.
- **Microphone and input gain** (group VI): Settings › Video › Microphone lists the inputs iOS
  offers (built-in, USB-C, Bluetooth, each by its name), with Automatic as the default (the input
  iOS picks, as today); the choice is made with `AVAudioSession.setPreferredInput`. Input Gain is
  a slider shown only where `AVAudioSession.isInputGainSettable` is true for that input; elsewhere
  the row says "This microphone sets its own level" (VT59). Bluetooth inputs are labelled with
  their lower quality unless iOS 26's high-quality Bluetooth recording is in use (WWDC25 session
  251). VS7 settles what the default path applies; gain changes the sound recorded and is labelled
  so.
- **Slow motion** (group VR): the frame rate row offers 120 and 240 fps where the format has them
  (usually HEVC, not Log or ProRes RAW; VD1 lists them). The file keeps every frame at the rate recorded, with no slowing written into it (V16, decided 2026-12-21); editors slow it down, and Photos may play it at normal speed. Help says so.
- **Time-lapse** (group VR): a Time-lapse switch in Settings › Video with an Interval picker
  (0.5, 1, 2, 5, 10, 30, 60 seconds), off by default. Frames are taken at the interval and the file
  plays at 30 fps; the format line says "Time-lapse, 1 frame every 2 s" (VT60). Each frame is taken as is at the chosen interval and written to the file in the chosen format, Log allowed; nothing is merged (V17, decided 2026-12-21).
  Exposure follows the person's manual settings, so a fixed exposure gives no flicker; auto
  exposure is allowed and the Help topic explains the flicker it can cause. **A time-lapse
  records no sound** (V36, decided 2026-12-22): the meter's place reads "No sound", the Sound row
  is dimmed with "Time-lapse records no sound." (VT90), and the microphone is not used or asked
  for.
- **Timecode** (group VN): every recording carries a timecode track, generated with
  `AVCaptureTimecodeGenerator` (iOS 26). The source is the time of day by default (V15, decided 2026-12-21); Settings › Video › Timecode offers Time of Day or From Zero (each clip starts at 00:00:00:00), and MIDI timecode where the device offers it. The elapsed time on screen can show
  timecode instead (Settings › Video › Show Timecode, off). **Assumption:** the movie output writes
  the generator's timecode track for every format; VS10 checks.
- **Clip names** (group VN): for recordings saved to a drive only (Photos names its own files):
  Settings › Video › Clip Names with Scene (text) and Take (number, rises by one after each
  recording, reset when the scene changes). Files are named "<scene>_T<take>.mov", with a number
  added if the name exists. Off by default: files are then named by the date and time, as now. The
  names stay out of the file's metadata (the privacy allowlist, 3.2). VoiceOver announces the
  name with "Video saved to <drive>".
- **Photo while recording** (group VQ): a small shutter button beside the record button while
  recording, where the device allows a photo output beside the movie output; hidden with Apple Log
  2 (Apple: the photo output is inactive then). The photo is the least processed one the device allows while recording: Bayer RAW where VS11 shows it is possible, else HEIF, and the result and format line say which (V18, decided 2026-12-21). It follows the photo privacy rules and signing like any other photo.

## 4b. Histogram, status line and live readout in Video (the maintainer, 2026-12-21)

The maintainer asked whether these work with video, and said yes to adding them.

- **Histogram:** in Video, before and during recording, with the same settings and placement
  as photos (Viewfinder Overlays, Pro Tools › Live Aids; shown with the manual controls). It is
  measured on the live picture a few times a second, never saved. With Log and ProRes RAW it measures
  the signal as recorded, the flat Log picture, also while the real-time LUT changes the
  viewfinder (V19, decided 2026-12-21): it reads the frames before the LUT is applied. Its caption
  names what it measures ("Log signal" or "Preview", VT61), and
  the clipping words stay ("Highlights clipped", "Shadows clipped"). During recording it runs on
  reduced frames at a reduced rate, as today (AGENTS.md, Battery), and VS5 checks it adds no
  dropped frames.
- **Status line:** in Video its first item is the short format ("Apple Log", "ProRes RAW",
  "HEVC", VT62) in place of the next photo's format, and it links to Video settings' Format page;
  the format line (section 3) still gives the full detail and time left. Then a pill for each
  Video setting that isn't at its default (for example Stabilization On, 60 fps, Time-lapse 2 s,
  Frame Guide 2.39:1, Monitoring, a chosen microphone), tap to change or reset, as photo pills.
  Photo-only pills hide in Video. While recording, the pills can't change what is recording: they
  are dimmed and say "Stop recording to change this" (VT63), except those that change only the
  screen (frame guides, false color, the viewfinder look). Elapsed time or timecode and "REC"
  show on the line while recording (section 2).
- **Live camera readout:** in Video it shows the shutter as speed and angle ("1/50 · 180°"),
  ISO, white balance, focus, the lens, frame rate and the format, plus the timecode while
  recording when Show Timecode is on. Values the camera sets itself are marked "Auto" as today;
  with ProRes RAW, white balance shows the held value (section 4, Manual Controls in Video). Same settings as
  photos (Q › Readout, Keep Readout in Clean View). Nothing is saved.
- The Help topic "Histogram and Live Camera Readout" and "Camera screen" gain their Video
  sections (group VH).

## 5. Video settings

A new page, Settings › Video, after Shooting Modes. The rows are laid out in six groups, each
setting in one place, in [release-1.3-ux.md](release-1.3-ux.md), section 6; this table keeps the
values, defaults and decisions:

| Row | Values | Default | Decision |
| --- | --- | --- | --- |
| Format | Every format the lens in use offers, least processed first, each with its one-line label; on a lens with Log or RAW, one non-log profile, the most unprocessed the device has, is offered beside them (V12), labelled "HEVC · Processed", the same words as the format line, with the line under the row "The least processed standard video this device records." (V39, decided 2026-12-22). A format that needs an external drive while none is connected stays in the list, dimmed, with "Connect an external drive to record ProRes RAW." (VT95; V35, decided 2026-12-22); the camera records the next format until a drive is connected | Apple Log where the lens has it (ProRes if the storage can take it, else HEVC); else the non-log profile | V1, V5, V12, V13 |
| Resolution | The device's sizes for that format (Open Gate, 4K, 1080p) | Largest | V5 |
| Frame Rate | The format's rates (24, 25, 30, 60, ...) | 30 | V5 |
| Sound | On / Off; when on, Stereo / Mono where both exist | On, stereo where offered | V3 |
| Stabilization | Off / On (the device's standard mode); the row shows only where the format supports it; its line says "Crops and steadies each frame. This is processing." | Off | V4, decided |
| Headphone Monitoring | On / Off, with Monitor Volume; plays only to headphones | Off | Section 4 |
| Record To | This iPhone / the drive's name | This iPhone | V7 |
| Also Save Unmodified | On / Off, HEVC only | Off | V11 |
| Microphone | Automatic / each input iOS offers, by name | Automatic | Section 4a |
| Input Gain | Slider, only where the input allows it | The input's current level | Section 4a |
| Monitor Volume | Slider, under Headphone Monitoring | The system volume | Section 4 |
| Timecode | Time of Day / From Zero / MIDI timecode (where offered) | Time of Day | V15 |
| Show Timecode | On / Off (timecode in place of the elapsed time) | Off | Section 4a |
| Slow Motion Playback | At the Rate Recorded / Marked as Slow Motion (shown only if VS12 shows an app can mark it) | At the Rate Recorded | V16 |
| Time-lapse | On / Off | Off | V17 |
| Time-lapse Interval | 0.5, 1, 2, 5, 10, 30, 60 s, or Automatic (the app spaces frames by the recording length) | 2 s | V17 |
| Time-lapse Playback | 24 / 25 / 30 fps | 30 fps | V17 |
| Photo While Recording | Least Processed / HEIF / Off | Least Processed | V18 |
| Frame Guides | Off / 2.39:1 / 1.85:1 / 16:9 / 9:16 / 4:5 / 1:1; also in Pro Tools › Live Aids (V21) | Off | Section 4a |
| False Color | On / Off (also a viewfinder tool) | Off | Section 4a |
| Clip Names | Off / On, with Scene and Take (drive recordings only) | Off | Section 4a |
| Red Frame While Recording | On / Off | On | Section 2, V25 |
| Watch Haptics | Main switch, per-event switch and pattern, Try, Reset | On; Start, Stop, Error | Section 2 |
| Lens Correction Instructions | On / Off (ProRes RAW correction data), in Details in Each File | On, also while "Remove all optional details" is on (the maintainer, 2026-12-21; plan 3.2) | V14 |
| Viewfinder Look | As Recorded / Normal Contrast (the real-time LUT); also in Pro Tools › Live Aids (V21) | As Recorded | V6, V25 |

Every choice the maintainer decided for video is a default the person can change here, not fixed
behaviour (the maintainer, 2026-12-21: "Make video settings configurable"). Where a choice
depends on a device check (Marked as Slow Motion, MIDI timecode, RAW photo while recording), the
value is shown only where the check shows the device allows it. Every row is saved in presets,
returned by Factory Defaults and searchable in Settings, as photo settings are.

The format is chosen per lens, as photos choose RAW or processed per lens: a lens without the chosen
format uses its least processed one, and the format line says which. Each row explains itself in one line underneath, as Settings does today. Rows hide what the
device does not offer (progressive enhancement). Full auto needs none of them.

## 6. The viewfinder for Log and RAW (V6, decided 2026-12-19)

- **By default the viewfinder shows the unmodified video:** Log and RAW look flat and grey, as
  recorded. Nothing is converted unless the person turns it on.
- **Viewfinder Look** (V25, decided 2026-12-21: As Recorded or Normal Contrast; first drafted as
  the Viewfinder LUT switch. Settings › Video and, by V21, Pro Tools › Live Aids; As Recorded by
  default; V5 keeps other video settings out
  of the Q menu): when on, Log video is converted in real time to normal contrast (Apple Log or
  Log 2 to Rec. 709) through the viewfinder lookup table of #350. A "Preview: normal contrast. Not recorded." label (V25)
  on the picture's backing says so. The recording is never changed.
- **A table of the person's own as the Viewfinder Look** (#393, the maintainer, 2026-12-22; group
  VY). Viewfinder Look gains a third value after As Recorded and Normal Contrast: a table the
  person imported, chosen by name. It is how a DaVinci Resolve log table is used: the reader
  takes a `.cube` file with a 1D shaper and a 3D table together and input ranges other than 0 to
  1 (plan, VS13 and group VY; #357's rules apply). The table changes the viewfinder only; the
  label on the picture reads "Preview: " and the table's name, then "Not recorded." The
  recording is never changed (V9 stands), and the histogram still measures the signal as
  recorded (V19). The app can't tell which log curve a table expects, so the person chooses
  the table that matches the format; Help says so. **Preview only** (V33, decided 2026-12-22):
  these tables are not picture styles and can't be chosen for photos or HEVC video, where a log
  table would look wrong; picture styles stay as 1.2.0 built them. They are imported from
  Settings › Video › Viewfinder Look, into a list of their own, through the same importer and
  limits as picture styles (a 3D table of at most 65 steps; the count limit is set with VS13).
- **No picture styles with Log** (V9, the maintainer, 2026-12-19): in a Log format the style
  swipe and the chosen style do not apply; the preview LUT is the only conversion. ProRes RAW is
  treated the same way (it is also footage to grade in an editor); its preview conversion depends
  on what VS2 finds the preview holds. A chosen style stays chosen for Photo and HEVC.
- **HEVC takes picture styles** (V10, decided 2026-12-19): the swipe chooses a style as in Photo;
  the viewfinder shows it. **One file is saved** (V11): unmodified when no style is chosen (the
  default), the styled recording when one is. **Also Save Unmodified** (Settings › Video, a
  switch, off by default, shown only for HEVC; VT14c: "Also save the recording without the style,
  as a second file.") saves the unmodified recording at the same time, so there is an unmodified
  start to edit from; the time left then counts both files. The format line adds the
  style's name ("HEVC · Processed · Style: Warm · 4K · 30 fps"), and the Honesty row for HEVC adds
  "A picture style you choose is applied to the recording. Turn on Also Save Unmodified to keep a version without it." (VT14a, H). The Viewfinder Look row
  is hidden for HEVC: there is nothing to convert. If VS8 shows a format cannot keep up with a
  style, that format's row in Settings says "No picture styles at this frame rate." (VT14b)
- Night Mode's red table wins over both, as in Photo (PS18).
- **Assumption:** ProRes RAW's preview frames arrive already developed by the device, so a
  Log conversion does not apply to them; VS2 checks what the preview of a ProRes RAW format holds.

## 7. The Honesty screen's Video section

A new section after Photos, one row per format the device offers, each saying what it still
processes (H strings VT11 to VT14), then:

- "Stabilization is off unless you turn it on. When it is on, the camera crops and warps each frame to steady it." (VT15, V4)
- "Sound is recorded as the microphones give it, with no noise or wind removal." (VT16, V3)
- "Video HDR and frame merging are off." (VT17)

## 8. Warnings and results

| Case | What the person sees (strings) | Recording |
| --- | --- | --- |
| Storage low (under 2 minutes left) | Banner "Space for about 1 minute" (VT18) | Continues |
| Storage full | "Recording stopped: storage is full. What was recorded is saved. Free up space to record again." (VT19; V40) | Stopped, saved |
| Too hot (thermal serious) | "Phone is getting hot. Recording may stop." (VT20) | Continues |
| Too hot (critical) | "Recording stopped because the phone is too hot. What was recorded is saved. Let it cool before you record again." (VT21; V40) | Stopped, saved |
| Interrupted (call, app left) | On return: "Recording stopped when you left the camera. What was recorded is saved." (VT22) | Stopped, saved |
| Drive removed | "Recording stopped: the drive was removed. What was recorded is on the drive. Connect it again, or choose This iPhone in Record To." (VT23; V40) | Stopped, kept on the drive (VS4) |
| Saved | "Video saved" / "Video saved, signed" (VT24, VT25) | |
| Not signed | "Video saved, not signed" with the reason (VT26), as for photos; the reason ends with what to do where there is something to do (V40) | |
| Battery low | At 10% and not charging, a banner: "Battery is low. Stop soon so the recording is saved." (VT64; V37, decided 2026-12-22). It stays until the recording stops or the phone is charging. The app does not stop the recording by itself. No battery level is saved | Recording goes on |
| Metadata could not be removed | "Video not saved: it held details Photivra Nope Camera could not remove." (VT27) | Deleted |

None disappears on a timer; each stays until announced and dismissed (AGENTS.md, "Motion and
timing").

## 9. Draft strings

| # | Where | Text |
| --- | --- | --- |
| VT1 | Photo and Video button, in Video (V27) | Switch to Photo |
| VT2 | Photo and Video button, in Photo (V27) | Switch to Video |
| VT3 | Switch locked | Stop recording to switch to Photo. |
| VT4 | Lenses while recording | Stop recording to change lenses. |
| VT5 | Announcement | Recording started. |
| VT6 | Announcement | Recording stopped. |
| VT7 to VT10 | Format line | As section 3 |
| VT11 H | Honesty, ProRes RAW | ProRes RAW keeps the sensor's data, one frame at a time, for an editor to develop. As little processing as the camera allows. |
| VT12 H | Honesty, Apple Log 2 | Apple Log 2 keeps more light and color than standard video. The camera still reduces noise and develops each frame. |
| VT13 H | Honesty, Apple Log | Apple Log keeps more light and color than standard video. The camera still reduces noise and develops each frame. |
| VT14 H | Honesty, HEVC | Standard video is processed by the camera: noise reduction, sharpening and tone. Photivra Nope Camera turns off HDR, and stabilization unless you turn it on. |
| VT14a H | Honesty, HEVC with a style | A picture style you choose is applied to the recording. Turn on Also Save Unmodified to keep a version without it. |
| VT14c | Video settings, Also Save Unmodified | Also save the recording without the style, as a second file. |
| VT14b | Video settings | No picture styles at this frame rate. |
| VT15 H | Honesty | Stabilization is off unless you turn it on. When it is on, the camera crops and warps each frame to steady it. |
| VT15a | Format line, stabilization on | Adds "· Stabilized" to the line |
| VT16 H | Honesty | Sound is recorded as the microphones give it, with no noise or wind removal. |
| VT17 H | Honesty | Video HDR and frame merging are off. |
| VT18 to VT27 | Warnings and results | As section 8 |
| VT28 | Drive indicator | Drive |
| VT29 | Drive indicator, recording | Recording to %@ |
| VT30 | Drive indicator, missing | Drive not connected. Connect it, or choose This iPhone in Record To. (V40) |
| VT31 | Result | Video saved to %@ |
| VT32 | Video settings | Red Frame While Recording |
| VT33 | Red Frame While Recording explanation | Shows a red frame around the picture while recording, so you can see it from a distance. |
| VT34 | Watch, recording | REC |
| VT35 | Video settings | Watch Haptics |
| VT36 | Watch, recording failed | Recording stopped. Check your iPhone. |
| VT37 | Watch Haptics explanation | Taps on your Apple Watch when recording starts, stops or fails. The watch can only tap while nope. is open on it and your wrist is raised. |
| VT38 | Watch Haptics row | Recording Started |
| VT39 | Watch Haptics row | Recording Saved |
| VT40 | Watch Haptics row | Recording Failed |
| VT41 to VT47 | Pattern names | Start, Stop, Success, Warning, Error, Increase, Decrease |
| VT48 | Watch Haptics button | Try on Apple Watch |
| VT49 | Watch Haptics, watch app closed | Open nope. on your Apple Watch to feel it. |
| VT50 | Watch Haptics button | Reset Watch Haptics |
| VT51 | Audio meter | Clipped |
| VT52 | Video settings | Headphone Monitoring |
| VT53 | Headphone Monitoring, none connected | Connect headphones to listen. |
| VT54 | Video settings | Monitor Volume |
| VT55 | Headphone Monitoring explanation | Plays the sound being recorded to your headphones. Wired or USB-C headphones play it right away; wireless headphones play it late. |
| VT56 | Headphone Monitoring, Bluetooth | Wireless headphones play the sound late. |
| VT57 | Format line | Guide %@ |
| VT58 | False color legend | Approximate |
| VT59 | Input Gain, not settable | This microphone sets its own level. |
| VT60 | Format line | Time-lapse, 1 frame every %@ |
| VT61 | Histogram caption, Log or ProRes RAW | Log signal |
| VT62 | Status line, Video | (the short format name: Apple Log, Apple Log 2, ProRes RAW, HEVC) |
| VT63 | Status line pill, recording | Stop recording to change this. |
