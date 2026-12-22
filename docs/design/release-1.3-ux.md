# Designs for 1.3.0, part 2: the UX review and what was not yet designed

Status: proposed 2026-12-21 for release 1.3.0. It adds to
[release-1.3.md](release-1.3.md) (part 1) and [the 1.3.0 plan](../plans/1.3.0.md), and changes
neither: where this page proposes a change to part 1, it says so and the change waits for the
maintainer. Not built, and not in the screen counts of [README.md](README.md). All wording is a
draft until the Honesty review.

The maintainer asked on 2026-12-21 for everything 1.3.0 still needs to be planned and designed,
following the project's guide documents:

- [nope-site.md](nope-site.md), the site's design and rules;
- `docs/design/marketing-1.1.md` on branch `plan-1.1.0`, the store page and home page of 1.1.0;
- issue 74, the UX guidelines and the review checklist: Apple's Human Interface Guidelines (HIG),
  the App Store Review Guidelines, WCAG 2.2 AA, Nielsen Norman Group's ten heuristics, the Laws of
  UX (Fitts, Hick, Jakob), deceptive patterns, privacy by default and plain language.

How this was made, and its limits:

- **Read:** part 1 and the plan at pull request 382's head; issue 74 with its comments; the two
  guide documents; `release-1.2.md`; the manual's topics, the store description and the site's
  content files on `int-1.2.0`.
- **Apple's pages read on 2026-12-21:** HIG, [Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy)
  ("Requesting permission", "Pre-alert screens, windows, or views") and
  [App Shortcuts](https://developer.apple.com/design/human-interface-guidelines/app-shortcuts)
  ("Each app can include up to 10 App Shortcuts"). Other statements about iOS come from part 1 and
  the plan, with their sources there.
- **Nothing was built, run or measured.** No contrast was measured: the figures are sketches, and
  every color pair is measured when it is built (AGENTS.md, "Vision settings"). A statement that
  no source backs is marked **Assumption**, with the check that settles it.
- **The moderated usability test** of issue 74's checklist was not done and can't be before there
  is a build. It is listed in section 14.
- **Numbering** continues part 1's: findings **F1** and up are this page's own; decisions for the
  maintainer **V20** and up; draft strings **VT64** and up ("H" marks a string for
  `Honesty.xcstrings`). Another branch may take the same numbers; they are settled when the
  branches meet.
- This page is written in U.S. English ("color"). Part 1 writes "colour" in places; see F12.

Figures, in [`release-1.3/`](release-1.3/): [camera-video.html](release-1.3/camera-video.html),
[settings-video.html](release-1.3/settings-video.html), [watch-video.html](release-1.3/watch-video.html)
and [site-store.html](release-1.3/site-store.html). They are sketches at point sizes in the
Standard colors, not pixel-exact screens.

| Section | What |
| --- | --- |
| 1 | What part 1 covers, and what was missing |
| 2 | The checklist of issue 74, applied to the 1.3.0 design |
| 3 | Findings, each with its fix |
| 4 | The camera screen in Video, as one layout |
| 5 | Asking for the microphone, and for a drive |
| 6 | Settings › Video in groups |
| 7 | After a recording: saving, Last Photo, What's in This Video |
| 8 | iPad, sideways, iPhone Duo, the smallest iPhone |
| 9 | Apple Watch: every state |
| 10 | Siri and Shortcuts, Control Center, the Lock Screen and the Action button |
| 11 | First run, Quick Start and Help |
| 12 | The store page |
| 13 | The site |
| 14 | Decisions for the maintainer, and what stays open |
| 15 | Draft strings |

## 1. What part 1 covers, and what was missing

Part 1 designs the Photo and Video switch, the record button, the tally, the format line, the
tools in Video, the settings list, the viewfinder for Log and RAW, the Honesty section, and the
warnings. It has no figures. The table lists what a release needs and where it stands.

| Needed for 1.3.0 | Part 1 | This page |
| --- | --- | --- |
| The camera screen in Video as one layout, with every part placed | Parts described one by one | Section 4, figure |
| Microphone access: when the app asks, and what happens after "Don't Allow" | Not designed. The app has never asked for the microphone | Section 5 |
| Access to a drive | Left to spike VS6 | Section 5 |
| Settings › Video | One table of 25 rows, some listed twice | Section 6, figure |
| The time between stopping and "Video saved" | Not designed | Section 7 |
| Last Photo and the viewer for a recording; the details of a recording | Not designed | Section 7 |
| iPad, sideways, iPhone Duo, the smallest iPhone | Not designed | Section 8 |
| Apple Watch | The recording screen, haptics and the failure text | Section 9: every state, figure |
| Siri and Shortcuts | "A Siri action and a Shortcuts action set it" | Section 10: the actions, their answers, the ten-phrase limit |
| Control Center, the Lock Screen control, the Action button, the Live Activity | Not designed | Section 10 |
| First run, Quick Start, Help topics | A list of five new topics in the plan | Section 11: every topic, new and changed |
| The store page: text, screenshots, privacy answers, the microphone purpose string | "The subtitle and description gain video" | Section 12 |
| The site: home page, privacy policy, support, accessibility | The same line | Section 13, figure |
| A review against issue 74's checklist | Not done | Sections 2 and 3 |

## 2. The checklist of issue 74, applied to the 1.3.0 design

Each item is checked against part 1 and this page. "Passes" means the design says how it is met;
whether the built app meets it is the accessibility pass and the device checks of the plan.

| Item | Result | Where |
| --- | --- | --- |
| HIG, accessibility (VoiceOver, Voice Control, Dynamic Type, contrast, Reduce Motion, Bold Text, Large Content Viewer, button shapes) | Passes in part 1 for the switch, record button, meter and format line. Fixed here: targets and labels for the parts part 1 left open | F7, F8, sections 4 and 9 |
| HIG, color: one meaning per color, never color alone | Fixed here: red gains a meaning, "recording", and it is written down | F5 |
| HIG, typography and SF Symbols | Passes. Fixed here: digits that don't shift | F8 |
| HIG, layout: every device and orientation | Fixed here | Section 8 |
| HIG, motion | Passes: nothing blinks, the record button changes shape without animating under Reduce Motion | Part 1, section 2 |
| HIG, privacy: explain before every permission prompt | Fixed here: the microphone and a drive were not designed | Section 5, V20 |
| HIG, writing: errors say what happened and what to do | Fixed here: six messages gain their next step | F4 |
| HIG, patterns: onboarding; feedback; loading; modality; settings | Fixed here: saving after a recording; Settings › Video in groups; no new first-run step | F1, F17, sections 6, 7, 11 |
| HIG, components: system controls | Passes: `Picker`, `Toggle`, `Slider`, `Form`. Custom drawing only for the record button, meter, tally frame, guides and false color, which are viewfinder overlays | Part 1 |
| HIG, inputs: each gesture has a visible alternative; Camera Control; volume buttons; keyboard | Passes for start and stop. Fixed here: the keyboard | Section 8 |
| HIG, technologies: Live Activity, controls, Action button, App Intents, watchOS | Fixed here | Sections 9 and 10 |
| App Store Review Guidelines: design, privacy, accurate claims | Fixed here: every store sentence about video has a gate | Section 12 |
| App Privacy details, privacy manifest, purpose strings | Fixed here: the microphone purpose string; the answers that stay the same and why | Section 12.6 |
| Accessibility Nutrition Labels | Passes if the accessibility pass (group AX) passes. Captions and Audio Descriptions are not claimed and do not apply: the app plays no video | Section 12.7 |
| WCAG 2.2 AA: contrast, target size, focus order, timing, motion | Passes in the design. Contrast is measured when built | F6, F7 |
| BBC Mobile Accessibility Guidelines | Passes where they match the rows above. Not checked rule by rule | Section 14 |
| Inclusive design: one hand, bright sun, gloves, tremor, low vision | Passes: the record button is the shutter's size and place; hardware buttons start and stop; the tally frame reads from a distance | Part 1, F6 |
| Nielsen Norman, 1: system status | Fixed here: saving state; a long recording's dimmed controls | F14, F17 |
| Nielsen Norman, 2: match with real cameras | Passes: red disc, "REC", elapsed time, timecode, tally | Part 1 |
| Nielsen Norman, 3: user control | Passes: stop is always one press; nothing recorded is thrown away on a stop or a failure | Part 1, section 8 |
| Nielsen Norman, 4: consistency | Fixed here: three names used two ways; "color" | F12, F13 |
| Nielsen Norman, 5: error prevention | Fixed here: the Lock Screen control opens Video without starting to record; Time-lapse is marked | F3, section 10 |
| Nielsen Norman, 6: recognition over recall | Passes: the format line and pills show every choice that isn't the default | Part 1, 4b |
| Nielsen Norman, 7: efficiency | Kept, with a reason: video settings are in Settings only (V5). Fixed here: the path from the camera is one tap | F2 |
| Nielsen Norman, 8: minimal design | Fixed here: one settings page of 25 rows becomes six groups | F1 |
| Nielsen Norman, 9: error recovery | Fixed here | F4 |
| Nielsen Norman, 10: help | Fixed here: the topic list | Section 11 |
| ISO 9241-110 | Covered by the rows above. Not checked principle by principle | Section 14 |
| Fitts's law | Passes: one large record button; a second, smaller button for a photo while recording, 48 points | F7 |
| Hick's law | Fixed here | F1 |
| Jakob's law | Passes for the record button and "REC". Kept, with a reason: Time-lapse is a setting, not a mode | F3, V22 |
| Deceptive patterns | Passes. The microphone step follows Apple's rule of one button | Section 5 |
| Privacy by default | Passes for the files (least detail by default). One departure, already decided: Sound is on by default (V3), so entering Video asks for the microphone | Section 5 |
| Plain language | Fixed here: jargon gets a plain line; four names are proposed again | F12, V25 |
| Moderated usability test | Not done | Section 14 |

## 3. Findings, each with its fix

**F1. Settings › Video is one page of 25 rows.** Issue 74 asks for groups named by what people
want to do, each option in one place and nothing more than two levels deep; Hick's law says a
long flat list is slow to choose from. Part 1's table also lists Monitor Volume twice, lists False
Color as a setting and as a viewfinder tool, lists Lens Correction Instructions under Video though
it lives in Details in Each File, and names one setting "Viewfinder LUT" in section 6 and
"Viewfinder Look" in section 5. **Fix:** section 6.

**F2. Video settings are reachable only through Settings** (V5, decided 2026-12-19), and issue 74
says "avoid burying options in Settings where possible". V5 stays. What keeps it usable: the
format line opens Settings › Video at the Format page in one tap; each pill opens its own row; and
Settings opens as a sheet over the camera, so the person never leaves it. **Proposed:** three
choices that change only the screen and are needed while framing (Viewfinder Look, Frame Guides,
False Color) are also in Pro Tools › Live Aids, beside zebras and focus peaking, as shortcuts to
the same settings. Part 1 already puts False Color there. The maintainer agreed on 2026-12-21
(V21).

| Task, from the camera in Video | Taps |
| --- | --- |
| Change the format, resolution or frame rate | 1 (the format line), then the choice |
| Turn Sound off | 2 (Q, Sound) |
| Turn on the normal-contrast preview for Log | 2 with V21 (Live Aids, Viewfinder Look); 3 without (format line, back, Viewfinder Look) |
| Turn on a frame guide | 2 with V21; 3 without |
| Choose a microphone | 3 (format line, back, Microphone) |
| Turn off a setting that isn't at its default | 1 (its pill) |

**F3. Time-lapse changes what the record button does, from a switch in Settings.** AGENTS.md
asks for "no surprise modes", and camera apps people know show time-lapse as a mode (Jakob's
law). V5 keeps it in Settings. **Fix, within V5:** while Time-lapse is on, the format line starts
with the words "Time-lapse" (not ends), the record button carries a small clock glyph, VoiceOver
reads the button as "Record time-lapse", and its pill is always first. Slow motion needs none of
this: it is a frame rate, shown in the format line. The maintainer kept it a setting on 2026-12-21
(V22), over a row of words on the camera.

**F4. Six messages say what happened but not what to do next** (HIG, Writing; Nielsen Norman,
9). Proposed text, replacing part 1's:

| # | Part 1 | Proposed |
| --- | --- | --- |
| VT19 | Recording stopped: storage is full. What was recorded is saved. | Recording stopped: storage is full. What was recorded is saved. Free up space to record again. |
| VT21 | Recording stopped because the phone is too hot. What was recorded is saved. | Recording stopped because the phone is too hot. What was recorded is saved. Let it cool before you record again. |
| VT23 | Recording stopped: the drive was removed. What was recorded is on the drive. | Recording stopped: the drive was removed. What was recorded is on the drive. Connect it again, or choose This iPhone in Record To. |
| VT26 | Video saved, not signed (with the reason) | Unchanged, and the reason ends with what to do where there is something to do, as for photos |
| VT30 | Drive not connected | Drive not connected. Connect it, or choose This iPhone in Record To. |
| VT36 | Recording stopped. Check your iPhone. | Unchanged: it says where to look |

On iPad the words are "iPad" and "This iPad".

**F5. Red gains a meaning.** The design system gives teal to verified facts and amber to
warnings, and Night Mode is red on black. Part 1 uses red for the record disc, the "REC" dot and
the tally frame. **Fix:** a token `recording` (the system red), used only for the state "this
camera is recording now", always with a shape or the text "REC". An error stays amber with its
symbol and words, never red. **The record button is red in Video by default, and a theme may match it to its own colors**
(the maintainer, 2026-12-21: "make the record button red in video mode", then "it can match theme
colors, but default them yes red"). In the default theme the disc before recording and the square
while recording use `recording`. A theme, or Custom Colors, may give `recording` its own color;
the dot beside "REC", the red frame and the watch's recording screen follow the same token, so
one recording state has one color in a theme. Because the color can change, recording is never
told by color: the square, the text "REC" and the frame carry it in every theme, and each theme's
`recording` color is measured for 3:1 against what is behind it like any other control. In Photo the shutter is unchanged. In Night Mode, where everything is red, recording is told apart by
shape and text alone: the square in the button, "REC", and the frame (part 1 already says so).
False color uses several colors by its nature; its legend carries the level of each band as text,
and zebras stay as the tool that doesn't depend on color. The band colors are chosen and checked
for the common color vision deficiencies when built (**Assumption:** a scale that works for them
exists within the app's own colors; the build's check settles it).

**F6. The tally frame and "the photo is the focus".** Issue 74 asks that nothing cover the frame
that isn't needed. **Fix:** the frame is 4 points wide on iPhone and 6 on iPad, and 2 points wider
with Increase Contrast. Where the layout has a margin around the picture, the frame is drawn in
the margin, outside the picture; where the picture runs to the screen's edge, it is drawn inside
the edge. It is excluded from Smart Invert, as the viewfinder is.

**F7. Targets.** The photo-while-recording button is "small" in part 1. **Fix:** 48 points, to
the leading side of the record button, where Last Photo sits when not recording; Last Photo
returns when the recording ends. The audio meter's tap area (to clear "Clipped") is 44 points
high though the bars are thin. Each pill keeps its 44-point target.

**F8. Digits that don't shift.** The elapsed time and the timecode use monospaced digits
(`monospacedDigit()`), so the line doesn't jitter each second. VoiceOver reads the time when
asked, and reads timecode as hours, minutes, seconds and frames, not as a row of digits.

**F9. Hearing.** Nothing in Video is told by sound alone: the meter is drawn, "No sound" and
"Clipped" are text, and a failure is text, a haptic and an announcement. Headphone Monitoring is
the person's own listening. No change.

**F10. Battery.** Part 1 warns about storage and heat, not about a battery that runs out during a
recording. **Proposed:** at 10% and not charging, a banner "Battery is low. Stop soon so the
recording is saved." (VT64). **Assumption:** a recording still open when the phone shuts down can
be lost or left unfinished; spike VS5 checks what remains, and the banner's wording follows what
it finds. No battery level is saved anywhere.

**F11. Sound is on by default, so Video asks for the microphone.** Privacy by default would start
with Sound off. V3 decided Sound on, and a silent recording by surprise is the worse mistake. The
design keeps V3 and makes the ask fair: section 5.

**F12. Words.** U.S. English is the project's language, so "False Colour" becomes "False Color"
everywhere, part 1's prose included. Four names are film-set or engineering words that the app
can say more plainly. The maintainer accepted the first three rows and the spelling on 2026-12-21
(V25); the fourth row is a proposal for the Honesty review:

| Part 1 | Proposed | Why |
| --- | --- | --- |
| Viewfinder LUT (section 6), Viewfinder Look (section 5) | **Viewfinder Look**, with the values **As Recorded** and **Normal Contrast** | One name; the values say what the person sees. "LUT" stays in Help's A to Z as a word people search for |
| On the picture: "LUT: Log to Rec. 709" | **Preview: normal contrast. Not recorded.** | Says what it means for the file |
| Tally Frame | **Red Frame While Recording** | "Tally" is a broadcast word. A to Z keeps "Tally" pointing to it |
| "Standard · least processed" in Format, "HEVC · Processed" in the format line | **HEVC · Processed** in both, with the line under the row saying "The least processed standard video this device records." | One label for one format |

Format names (ProRes RAW, Apple Log, Apple Log 2, HEVC, Open Gate) are kept: they are the names
editors and other cameras use, and each has its one-line explanation in Format and in Honesty.
"dBFS" does not appear in the interface; the meter's marks are unlabeled and its VoiceOver value
is a word.

**F13. One word for the thing recorded.** Part 1 uses "video" and "recording" for the file.
**Fix:** "video" is the file ("Video saved", What's in This Video); "recording" is the act
("Recording started", "Stop recording to…"). "Clip" appears only in Clip Names.

**F14. Dimmed controls during a recording, against issue 303.** Release 1.2.0 decided that the
lens buttons keep their look while the camera is busy and only the shutter shows progress (the
maintainer, 2026-12-15); `lens-while-busy.md` records it as an exception "for the length of a
capture". Part 1 dims the lens buttons and the pills while recording. A recording lasts minutes,
not a moment, and a control that looks ready but ignores a tap for minutes hides the system's
state (Nielsen Norman, 1). **Proposed:** keep part 1's dimming for recordings, and say in
`lens-while-busy.md` that the 1.2.0 exception covers captures and series, not recordings. The
maintainer agreed on 2026-12-21 (V26).

**F15. A stray press.** Stopping needs no confirmation (it loses nothing, and every camera works
so). Starting from a control outside the app is the risk: section 10 has the Lock Screen control
open Video without recording.

**F16. The mode at launch.** The app opens in the mode it was left in (part 1). If that is Video
and the microphone was never asked for, the ask of section 5 comes then, not before the picture
shows.

**F17. Nothing is shown between stopping and "Video saved".** A long ProRes file takes time to
move into Photos, and signing a large file takes longer (plan, risk "Signing very large files").
**Fix:** section 7.

**F18. Photo-only and video-only people.** Settings › Shooting Modes › Camera chooses Photo and
Video, Photo Only or Video Only (V29, part 1 section 1; it replaces the switch that hid Video).
In Photo Only the app never asks for the microphone, shows no Video pills and looks as 1.2.0
does. The Video page stays in Settings and in search, so the choice can be found again; a search
for "video" in Photo Only answers with "The camera is set to Photo Only. Change Camera in
Shooting Modes." (VT65), and a search for a photo setting in Video Only answers the same with
"Video Only".

**F19. Sound in a time-lapse and at high frame rates is not said.** Part 1 doesn't say whether a
time-lapse has a sound track. **Proposed:** a time-lapse records no sound (one frame every few
seconds has no sound that matches it); the meter's place reads "No sound", the Sound row is
dimmed with "Time-lapse records no sound." (VT90), and the microphone is not used or asked for.
Recordings at 120 and 240 fps keep their sound, recorded at normal speed, as the frames are kept
at the rate recorded (V16). **Assumption:** the device records sound beside a high frame rate
format; VD1 lists where it doesn't, and those formats then say "No sound" the same way.

## 4. The camera screen in Video, as one layout

Figure: [camera-video.html](release-1.3/camera-video.html) (ready; recording; recording to a
drive with Time-lapse; Night Mode; the largest text size).

Upright iPhone, top to bottom. Nothing here is new behavior; it places part 1's parts.

1. **Status line:** the short format name, then the pills. While recording: the `recording` dot,
   "REC" and the elapsed time or timecode first, then the format name; the pills that can't change
   are dimmed (F14).
2. **The picture,** with the overlays where the person put them (#259). The audio meter sits at
   the picture's top edge on the leading side, on a solid backing, level with the elapsed time.
   The frame guide, false color and its legend, the "Preview" label and the tally frame are the
   only new things drawn over or around it. **A video held upright is shown whole** (V30,
   decided 2026-12-22): a 16:9 recording is a tall 9:16 picture, fitted to the height of the
   picture area with a bar on each side, never cropped and never running behind the controls.
   On a 393-point-wide iPhone the picture area is 393 by 524 points, so the video is 295 points
   wide with a 49-point bar on each side (computed, not measured on a device). Open gate (4:3)
   fills the area as a photo does.
3. **Lens row,** with the Photo and Video button at its end, after Switch Camera (V27, part 1
   section 1). No row is added for it.
4. **The format line,** where the shooting modes row is in Photo. The drive indicator is its
   first item when Record To is a drive; "Time-lapse" is its first words when that is on (F3).
5. **Bottom row:** Last Photo, the record button, Q. While recording, the photo button takes Last
   Photo's place if Photo While Recording is on (F7).

Reading order for VoiceOver follows the list, and the record button is reachable first with the
existing "jump to shutter" rotor action. Clean view hides everything but the picture, the record
button, "REC" with the time, and the tally frame.

## 5. Asking for the microphone, and for a drive

**The microphone.** The app has never used it; the security audit records that no purpose string
exists. Apple's rules, read 2026-12-21: wait "until people actually use an app feature that
requires access"; a custom screen before the alert may have "only one button", titled like
"Continue", and no way to leave without seeing the alert.

- **When:** the first time the camera is in Video with Sound on. That is when the meter first
  needs the microphone, and it is before the person presses record, so a take is never
  interrupted. Never at launch, never in Photo, never in Photo Only (F18).
- **How:** no screen of the app's own. The switch to Video is the context, and the system alert
  carries the purpose string: "Photivra Nope Camera records sound with your videos. It is saved
  only in the video file." (VT66, in `InfoPlist.xcstrings`; the name follows the catalog's rule
  for permission prompts). The maintainer chose this on 2026-12-21 (V20) over a one-button
  explanation first and over asking at the first press of record.
- **After "Don't Allow":** Video works and records no sound. The meter's place shows "No sound"
  with the struck-through microphone (part 1), the Sound row in Q and in Settings reads "Off:
  microphone access is off" with **Open Settings** (VT67), and the format line and What's in This
  Video say "No sound". Nothing asks again, and nothing nags.
- **With Sound off before the first switch to Video,** the app does not ask until Sound is turned
  on.
- **Siri, the Watch and the Lock Screen camera** never raise the alert. A recording started from
  them before the microphone was asked for is recorded without sound, and the result says so
  ("Video saved, no sound. Open the app to allow the microphone.", VT68). **Assumption:** the
  Lock Screen capture extension can use the microphone once the app has access; VD4 checks.
- The watch gains no microphone state of its own: sound is the phone's business.

**A drive.** Record To lists a drive only after iOS has given access to it. Choosing "Record to a
drive…" in Settings › Video is the person's act that starts iOS's own request (spike VS6 records
what iOS shows). If iOS refuses or the person declines, the row stays on This iPhone and says
"Photivra Nope Camera isn't allowed to use drives. You can allow it in the Settings app."
(VT69) with **Open Settings**. The app never asks for a drive from the camera screen or during a
recording.

**Location in videos** follows the photo switch and its existing ask; nothing new.

## 6. Settings › Video in groups

Figure: [settings-video.html](release-1.3/settings-video.html).

One page, six groups, each named for what it decides. A row that needs more than one control
opens its own page; nothing is deeper than Settings › Video › a page. Every row keeps part 1's
values and defaults; only the place and, for V25, four names change.

| Group | Rows | Opens a page |
| --- | --- | --- |
| **What is recorded** | Format; Resolution; Frame Rate; Stabilization; Also Save Unmodified (HEVC with a style); Timecode | Format (the list, least processed first, each with its line) |
| **Sound** | Sound; Microphone; Headphone Monitoring | Microphone (the inputs, then Input Gain); Headphone Monitoring (the switch, Monitor Volume, the wireless note) |
| **Where it is saved** | Record To; Clip Names | Clip Names (the switch, Scene, Take, and an example of the next name) |
| **Other ways to record** | Time-lapse; Photo While Recording; Slow Motion Playback (only where VS12 allows) | Time-lapse (the switch, Interval, Playback) |
| **On the screen only** | Viewfinder Look; Frame Guides; False Color; Show Timecode; Red Frame While Recording | None. The group's footer: "These change what you see. They are never recorded." (VT70) |
| **Apple Watch** | Watch Haptics | Watch Haptics (part 1's rows) |

Under the groups, two links: **Details in Each File** (Settings › Privacy, where Lens Correction
Instructions lives) and **What video formats still process** (the Honesty screen's Video
section). They are links, not copies, so each setting has one home.

- Rows the device doesn't offer are hidden; a group with no rows is hidden with its heading.
- The page's first line, above the groups, is the format line as the camera shows it, so the
  person sees the result of the rows below.
- Each group heading is a real heading for VoiceOver's rotor. Search finds every row and lands on
  it, as today.
- In Night Mode the page is red on black. On iPad it is the Settings popover's page.
- Presets, Factory Defaults and Reset Watch Haptics are as part 1 says.

## 7. After a recording: saving, Last Photo, What's in This Video

**Saving.** When a recording stops, the status line reads "Saving video…" (VT71); with signing on,
"Signing video…" (VT72) follows, each with a progress bar where the length is known and the
system's spinner where it isn't. They stay until the result replaces them.

- The record button shows the shutter's existing in-progress look, and a new recording can't
  start until the last one is saved. **Assumption:** the device can't finish one large file and
  record the next without dropping frames; VS5 measures it, and if it can, the next recording may
  start as the next photo can in 1.1.0.
- Switching to Photo is allowed while a video saves; photos can be taken.
- Leaving the app while a video saves: the save continues only as long as iOS allows a task that
  has started to finish (no background mode is added). On return the result is shown. If the save
  did not finish, the recording file is still in the app's protected storage and the save resumes
  (**Assumption**, VS3 and VS4: the file can be kept across the gap under the plan's "Photos
  never linger" change; if not, the message is "Video not saved. Keep the camera open until a
  video is saved.", VT73).
- VoiceOver announces "Saving video" once and then the result.

**Last Photo.** The thumbnail shows the video's first frame with a small video glyph and its
length, so it is not told by the picture alone. Tapping it follows Last Photo Opens.

**The viewer.** A video has its own page among this session's photos: the first frame, the
length, "Video", the facts line ending in Details, and Open in Photos. **It does not play the
video.** The app can only add to Photos, never read from it, and it keeps no file after the save
(AGENTS.md, "Photos never linger"), so there is nothing in the app to play; the frame is kept in
memory like a photo's preview. The page says "Play it in Photos." (VT74) beside Open in Photos. A
video saved to a drive shows "On <drive name>" (VT75) and no Open in Photos. Share… is not offered
for a video in 1.3.0 for the same reason; the page doesn't show the button, and Help says why.

**What's in This Video.** The photo sheet, with the same groups in the same order, so nothing new
has to be learned:

| Group | For a video |
| --- | --- |
| Summary card | Format in words with its label ("Apple Log · ProRes · some processing"), length, size, signed or not, sound or no sound |
| Picture | Resolution, frame rate, color (the curve), bit depth, stabilization, a picture style if one was applied |
| Sound | Channels, sample rate, the microphone's kind (never its name, which can identify a device), gain if set |
| Lens and camera | As a photo's |
| Files | Each file with its size and where it went; with Also Save Unmodified, both |
| Processing | What the format still processes, in the Honesty row's words |
| Details in This File | Each switch and whether its item is in the file |
| Content Credentials | As a photo's |
| Every Tag | The boxes, tracks and keys the read-back found, grouped, with search |
| Timing | Start, stop, the timecode at the start |

Identifying values stay hidden until Show Value, as for photos. With a time-lapse, the summary
says "Time-lapse, 1 frame every 2 s"; with a high frame rate, "240 fps, recorded as is".

## 8. iPad, sideways, iPhone Duo, the smallest iPhone

The rule of `layouts.html` holds: each window gets its layout from its size, and Video adds no
new layout.

- **Sideways iPhone:** as in 1.2.0, the layout stays as it is upright and only the symbols and
  words turn (seen on a screenshot of the app held sideways). The Photo and Video button stays in
  the lens row and its symbol turns with Switch Camera's (V27). The tally frame follows the
  picture. **The words go in the bars beside the picture** (V32, decided 2026-12-22): a video
  shown whole (V30) leaves a bar along each long side of the picture, 49 points deep on a
  393-point iPhone. "REC" with the time, then the format line, turn and sit on one line in the
  bar that is on top as the iPhone is held; the audio meter sits in the other bar. Nothing
  covers the picture, and the shooting modes row's place stays empty in Video. With open gate
  (4:3), which leaves no bars, they stay in their upright places and turn, as the RAW label
  does (V41, decided 2026-12-22). Drawn over a screenshot of the app held sideways, not run on a device.
- **iPad:** the switch and the format line take the place of the shooting mode capsule (issue
  293); the format line can be one line at regular width. Settings › Video is a page of the
  Settings popover. Split View and Stage Manager: recording goes on while the window is resized.
  **Assumption:** iOS keeps the camera running for an app that shares the screen, as it does for
  photos today; if another app takes the camera, the "Interrupted" row of part 1's warnings
  applies. A hardware keyboard starts and stops with the shutter's existing key; the switch is
  reachable with Full Keyboard Access.
- **iPhone Duo:** outer and inner displays use the stacked and wide layouts they use for photos.
  Folding or unfolding during a recording does not stop it (**Assumption**; the Duo device check
  of `docs/TESTING.md` gains this step). Half-open is as for photos.
- **The smallest iPhone (4.7-inch):** the format line always wraps to two lines; the status line
  shows at most two pills and "+N" (the existing rule).
- **The largest text size:** the format line moves into the scrolling panel that the camera's
  controls already use at accessibility sizes; "REC" and the time stay on the picture's backing
  and never clip; the Large Content Viewer covers the switch, the pills and the photo button.
- **Right to left:** the layout mirrors; the time and timecode stay left to right, as numbers do.

## 9. Apple Watch: every state

Figure: [watch-video.html](release-1.3/watch-video.html).

The watch stays a remote: it follows the phone's mode and has no switch or settings of its own.
One status at a time, as in 1.1.0 (issue 171).

| Phone | Status line | Button | Bottom mark |
| --- | --- | --- | --- |
| Video, ready | Camera ready · Video | **Start Recording** (VT76), filled | Last result |
| Video, ready, Sound off or no microphone access | Camera ready · Video, no sound | Start Recording | Last result |
| Recording | The red recording screen: "REC", the time counted on the watch | **Stop** (VT77), full width, at the bottom | None |
| Recording to a drive | The same, with "Drive" under the time | Stop | None |
| Recording, wrist down (Always On) | "REC" and the time in minutes, dimmed, updated as watchOS allows | None until the wrist is raised | None |
| Saving | Saving video… | Outline, not available | None |
| Saved | Camera ready · Video | Start Recording | Seal or mark, "Saved and signed" or "Saved, not signed"; in the Last Photo sheet: "Video", its length, the result |
| Failed, or the drive was removed | Warning triangle, "Recording stopped. Check your iPhone." (VT36) | Start Recording once the phone is ready | Warning triangle |
| Time-lapse on | Camera ready · Time-lapse | **Start Time-lapse** (VT78) | Last result |
| Photo, as today | Unchanged | Take Photo | Unchanged |

- The delay picker shows in Video too: it delays the start, as the self-timer does on the phone.
- The red screen is the `recording` red with white text, and in the watch's Night Mode state (if
  the phone is in Night Mode) red on black with "REC" in text, so it is never color alone.
- Starting from the watch gives the watch's own haptic (part 1) and the phone's announcement.
- The watch's Last Photo sheet is renamed in neither mode; its title stays "Last Photo" in 1.3.0
  and the row says "Video". Renaming it is a wording question for the Honesty review.
- Largest text size: "REC" and the time stack; Stop keeps its full width. Right to left mirrors.
- What the watch still doesn't have, said in Help: no picture, no switch between Photo and Video,
  no settings, no sound.

## 10. Siri and Shortcuts, Control Center, the Lock Screen and the Action button

**Actions** (App Intents, each through Assistant Access, each calling `NopeCore`):

| Action | Parameter | What the assistant gets back |
| --- | --- | --- |
| **Start Recording** (VT79) | A delay, as Take Photo has | "Recording started." or why not ("The camera is in Photo. Switch to Video first.", "Storage is full.", "The drive is not connected.") |
| **Stop Recording** (VT80) | None | "Video saved." / "Video saved, signed." / "Video saved, not signed." / "No recording to stop." |
| **Set Camera Mode** (VT81) | Photo or Video (the app's own enumeration) | "Camera set to Video." or "Stop recording to switch to Photo." |
| **Set Sound** (VT82) | On or off | "Sound is on." / "Sound is off." |

- Start Recording does not switch from Photo by itself: one action, one effect, and a person who
  said "take a photo" a minute ago is not surprised by a recording. A shortcut can run Set Camera
  Mode first.
- No action returns a video, a frame, a location or a file's details. No action changes a Privacy
  setting; Sound is not one (it is a Video setting), and turning it on never raises the
  microphone alert from Siri (section 5).
- Apply Preset already carries the mode and the Video settings (part 1).
- Every other Video setting gets its Shortcuts action with the settings actions of 1.2.0, without
  a Siri phrase, as AGENTS.md asks ("every user action is exposed as an App Intent").

**The ten phrases.** Apple allows ten App Shortcuts, and after 1.2.0 the app uses all ten. The
ten are Take Photo, Take Bracket, Open the Camera, Switch Lens, the Light, Start and Stop Interval
Shooting, Night Mode, Open Help and Open Quick Start. The maintainer chose on 2026-12-21 (V23)
that "Start recording with nope." takes Open Quick Start's slot: Quick Start is opened once, and
Open Help leads to it. Open Quick Start stays an action in the Shortcuts app, as does Stop
Recording, and a person can give either a phrase of their own there.

**Control Center, the Lock Screen and the Action button.** Today "Open nope." opens the camera and
"Night Mode" switches it. **Proposed:** one more control, **Open nope. in Video** (VT83). It opens
the camera in Video and does not start recording: a control pressed in a pocket should not start
a recording with sound (F15). It is offered only where the device records video from where the
control opens it (on the Lock Screen, only if VD4 allows).

**Live Activity and the Dynamic Island: none for recording.** A recording stops when the person
leaves the camera (part 1, section 8), so there is nothing to follow from the Lock Screen. iOS
shows its own camera and microphone indicators while the app records; the app adds nothing to
them. Help's Live Activity topic says a recording is not a series.

## 11. First run, Quick Start and Help

- **First run** is unchanged. It makes no claim about video and adds no step: the microphone ask
  waits for Video (section 5).
- **No "what's new" screen** on the first launch after the update: it would be a mode nobody
  asked for. The switch on the camera is the announcement; the store's What's New and the
  CHANGELOG say the rest.
- **Quick Start** gains one page, "Record a video": the switch, the record button, the format
  line and where its settings are; and its "Where things are" page gains Settings › Video.
- **A one-time tip** under the format line the first time the camera is in Video: "This line says
  what is recorded and how much the camera still processes. Tap it to change it." (VT84), closed
  with its own button, never on a timer, never shown again.

**Help topics** (`manual/en-US/`, group VH). Interface names are `{ui:...}` tokens and values the
code decides are `{fact:...}` tokens, as the manual requires.

| Topic id | Title | Kind | New or changed |
| --- | --- | --- | --- |
| `record-a-video` | Record a video | task | New |
| `video-formats` | Video formats, and what each still processes | reference | New |
| `video-sound` | Sound, microphones and levels | task | New |
| `headphone-monitoring` | Listen while you record | task | New |
| `record-to-a-drive` | Record to a drive | task | New |
| `video-settings` | Video settings | reference | New |
| `viewfinder-look` | See Log video with normal contrast | task | New |
| `frame-guides-false-color` | Frame guides and false color | reference | New |
| `time-lapse-slow-motion` | Time-lapse and slow motion | task | New |
| `timecode-clip-names` | Timecode and clip names | reference | New |
| `photo-while-recording` | Take a photo while recording | task | New |
| `recording-stopped` | A recording stopped | fix | New |
| `video-not-saved` | A video was not saved | fix | New |
| `microphone-access` | (a section of `camera-access`) | reference | Changed |
| `whats-in-this-video` | What's in this video | reference | New |
| `watch-recording` | Record from your Apple Watch | task | New |
| `camera-screen`, `histogram-and-readout`, `honesty-screen`, `siri-and-shortcuts`, `open-the-camera`, `last-photo`, `live-activity`, `presets`, `warnings`, `devices`, `ipad`, `iphone-duo`, `shooting-modes`, `picture styles' topic`, `remove-all-details`, `location`, `sign-each-photo`, `not-signed`, `find-a-setting`, `watch-status`, `watch-remote` | | | Changed: each gains what Video changes in it |
| `details-in-each-photo` | Details in each file | reference | Renamed with the setting; the old address keeps a pointer, as the site does for a moved topic |

A to Z gains every new setting and these words people search for: 4K, Apple Log, clip, drive,
false color, frame rate, HEVC, LUT, microphone, open gate, ProRes, ProRes RAW, record, REC, slow
motion, sound, SSD, stabilization, tally, time-lapse, timecode, USB-C, video.

## 12. The store page

This follows `marketing-1.1.md`: its message order, its wording rules and its gates stay, and
video is added inside them. Every sentence below is shown only when its gate is recorded.

### 12.1 Where video sits in the message order

The audience and the lead promise are fixed ("mainly RAW photographers"; "Unprocessed RAW. One
frame."), and `marketing-1.1.md` says what is new is never a headline. Video is more than a new
feature, so it gets a place of its own, after the three reasons and before control (the maintainer,
2026-12-21, V24).

| Order | Message | Headline | The one sentence under it |
| --- | --- | --- | --- |
| 1, 1a, 2, 3 | Unchanged | | |
| 3a | **Video, labeled** | Video, labeled for what it is. | The app records the video formats your device offers, least processed first, and says what the camera still does to each. |
| 4, 5, 6 | Unchanged | | |

### 12.2 Wording rules for video

| Say | Never say | Why |
| --- | --- | --- |
| "The least processed video format your device records", "each format is labeled with what the camera still processes" | "Unprocessed video", "RAW video" as a general claim, "zero processing", "cinema quality", "pro" | AGENTS.md, Honesty. "Unprocessed RAW" names the single-frame photo file only |
| "ProRes RAW, on iPhones that record it" | "RAW video on iPhone" | Plan 5.1a: few devices, and perhaps only to a drive (VS2) |
| "Apple Log", "Apple Log 2", "ProRes", "HEVC" as plain names of formats | Any claim about another app or maker | `marketing-1.1.md`, decision 6. **Assumption:** Apple's trademark guidelines allow the plain names in store text, as with ProRAW; checked before submission |
| "Stabilization is off unless you turn it on" | "No stabilization" | V4: it is a setting |
| "Sound as the microphones give it, with no noise or wind removal by the app" | "Unprocessed sound", "studio sound" | VS7 settles what the default path still applies |
| "Record to a USB-C drive, on iPhones that allow it" | "Unlimited recording" | VD3 |
| "Recordings are signed too, when signing is on" with "It is not proof" nearby | "Proves the video is real" | The signing rules of `marketing-1.1.md`, section 3 |

### 12.3 Text

- **Name:** unchanged.
- **Subtitle:** unchanged, "Unprocessed RAW. No tracking." (29 of 30). The lead promise is the
  photo, and no true video claim fits beside it in 30 characters.
- **Promotional text** (170): "Unprocessed RAW wherever the lens allows: one frame per photo,
  never ProRAW. Video in the least processed format your iPhone records, labeled. No network. No
  analytics." (counted when final; it must fit 170).
- **Description, first paragraph:** gains one sentence after the RAW sentence: "It records video
  in the least processed format your device offers, and says what that format still processes."
- **Description, a new group after signing:**

```text
VIDEO, LABELED FOR WHAT IT IS
• Choose from the video formats your device records, listed least processed first. Each one says what the camera still does to it. ⟨V1, V12, VD1⟩
• On iPhones that record it, ProRes RAW keeps the sensor's data for an editor to develop. Apple Log keeps more light and color than standard video; the camera still reduces noise and develops each frame. ⟨VS2, VD1⟩
• Stabilization is off unless you turn it on. Video HDR is off, and no frames are merged. ⟨V4, VS1⟩
• Sound is recorded as the microphones give it, with no noise or wind removal added by the app. Turn Sound off to record none. ⟨V3, VS7⟩
• Recordings follow the same switches as photos: optional details are removed by default, and location is off. ⟨VM, VS1⟩
• With signing on, each recording is signed too, with a new key each time. ⟨VK, VS3⟩
• On iPhones that allow it, record straight to a USB-C drive. ⟨#251, VD3⟩
```

- "You choose what each photo keeps" becomes "what each file keeps" in the privacy group, with the
  setting's new name.
- The watch group: "The Apple Watch app is a remote for the iPhone: take a photo, start a timer,
  or start and stop a recording. It takes no photos and records nothing itself."
- **Keywords** (100 bytes). `video` is a claim once the feature ships. Proposed: `raw,dng,bayer,unprocessed,video,prores,log,manual,privacy,metadata,exif,c2pa,offline,astro`
  (counted and adjusted when final). "apple log" is not used as two words; "log" and "prores" are
  format names (the assumption of 12.2 applies).
- **What's New in 1.3.0:** written from the CHANGELOG's lines when the list is final, video first,
  a line only for an item that shipped with its check recorded, no "bug fixes and improvements".

### 12.4 Screenshots

`marketing-1.1.md` set five or six iPhone images, one feature each, RAW first. **Proposed:** a
seventh, placed sixth, after signing as in the message order; the first three still carry
messages 1, 1a and 2:

| # | File | Caption | Second line | App screen and state | Gate |
| --- | --- | --- | --- | --- | --- |
| 6 | `06-video.png` | Video, labeled for what it is. | The format line says what is recorded. | Camera in Video, recording, on a lens with Apple Log: "REC", the time, the red frame, the format line | VU built; VD1 for the format shown |

- The picture in the viewfinder is one frame the developer shot with the app, as section 5.3 of
  `marketing-1.1.md` sets out; the store-only line covers it. No image shows a result of a
  recording, a grade or a "before and after".
- Manual Controls becomes `07-manual-controls.png`.
- **iPad:** the same image as the fifth of six. **Apple Watch:** the red recording screen
  replaces the countdown or burst image, so the four stay four.
- The capture script (issue 286) gains the Video state through a Debug-only launch argument that
  puts the simulated camera in "recording".

### 12.5 Custom product pages

The two pages of `marketing-1.1.md`, section 11 (privacy first, signing first), each gain the
video sentence of their own subject and nothing else. A third page, video first, is not proposed
for 1.3.0.

### 12.6 Privacy answers and the purpose string

- **App Privacy details: "Data Not Collected" stays.** Sound and video stay in the file the
  person saves; the app has no network code, so nothing leaves the device through it.
- **Purpose strings:** the microphone's (VT66) is new. Camera, Photos (add only) and Location are
  unchanged. No Bluetooth or local network string is added: headphones and microphones come
  through the audio session. **Assumption:** choosing a Bluetooth microphone with
  `AVAudioSession` needs no Bluetooth permission; VS7 confirms on a device.
- **The privacy manifest:** no tracking, no tracking domains; any required-reason API the drive
  or free-space code uses (disk space is one) is declared with its reason. The security audit's
  line that the app has no microphone string is changed in the same pull request.
- **App Review notes** say that the microphone is used only while the camera is in Video with
  Sound on, and where to turn it off.

### 12.7 Accessibility labels

No label is added or dropped. Captions and Audio Descriptions are for apps that play video with
speech; this app records and does not play. The seven labels the app declares must hold on every
new screen, which is group AX and the manual pass before release.

## 13. The site

`nope-site.md`'s rules hold unchanged: no cookies, analytics, JavaScript or outside requests; only
shipped, checked features; the statements are the store description's, word for word, placed by
the build. Nothing here names how the site is hosted or served.

Figure: [site-store.html](release-1.3/site-store.html).

- **Home page:** one new section between Signing and Control, built from the new description
  group like the others: headline "Video, labeled for what it is.", one sentence ("Every format is
  listed with what the camera still does to it."), the group's statements, and the Video image
  with its caption as a `figcaption`. If the group's gates are open, the section is not built.
- **The tagline stays whole.** "Processing? Nope." keeps its sentence about one frame of sensor
  data; it is not stretched to cover video. The Video section says what video still processes.
- **`title` and the meta description:** the title is unchanged. The description gains "Video in
  the least processed format the device records." if it still fits the length the site's checks
  allow.
- **`/privacy/`:** the policy gains, in its own words: the microphone and when it is used; that
  sound and video are saved only in the file; that a recording to a drive is written to the drive
  the person chose and nowhere else; that "photo" means "photo or video" where a statement covers
  both. These are changes to `docs/store/privacy-policy-draft.md` and need the maintainer's
  approval word for word, as in `nope-site.md`, section 5.1; "Last updated" changes with them.
- **`/support/`:** questions added: "Why does my video have no sound?", "Where did my video go?"
  (Photos, or the drive), "Why can't I play a video in the app?", "Why did recording stop?", "Why
  is my Log video gray?". Each answer is the Help topic's first paragraph and a link to it.
- **`/accessibility/`:** the "what the app has" list gains recording announcements, the level
  meter's words, the red frame and haptics; "what has and hasn't been checked" is updated only
  after the 1.3.0 pass, and says what was not checked.
- **`/help/`:** the new and changed topics of section 11, built by the manual's build as today;
  `/help/details-in-each-photo/` keeps a pointer page to the renamed topic.
- **`llms.txt` and `llms-full.txt`** pick up the new pages from the build.
- **Checks:** the site's existing checks cover the new section (contrast, headings in order, alt
  text that states only the caption's fact, no script, size). The claim table of
  `docs/store/README.md` gains a row for each sentence of 12.3 with its gate.
- A site-only change is published without app test runs (the maintainer, 2026-12-15); the Video
  section goes out with the 1.3.0 release, not before the app has it.

## 14. Decisions for the maintainer, and what stays open

Each is asked one at a time. V20 to V26 were answered on 2026-12-21, V27 to V41 on 2026-12-22.

| # | Question | Recommended | Other options |
| --- | --- | --- | --- |
| V20 | How does the app ask for the microphone the first time the camera is in Video? | **Decided 2026-12-21, as recommended:** the system alert alone, with the purpose string; the switch to Video is the context | A one-button explanation first ("Continue"), as at first run; or ask only at the first press of record |
| V21 | Are Viewfinder Look and Frame Guides also in Pro Tools › Live Aids, beside False Color? | **Decided 2026-12-21, as recommended:** yes; they change only the screen and are needed while framing | No: Settings › Video only, as V5 |
| V22 | Is Time-lapse a setting (part 1) or a word on the camera? | **Decided 2026-12-21, as recommended:** a setting, with the markers of F3 | A row in Video with "Video" and "Time-lapse", as Photo has its modes |
| V23 | Does video get one of the ten Siri phrases? | **Decided 2026-12-21:** yes; "Start recording with nope." takes Open Quick Start's slot. Open Quick Start stays an action in Shortcuts, and Open Help keeps its phrase | Take Bracket's slot; or no phrase in 1.3.0 |
| V24 | Where does video sit on the store page and the site? | **Decided 2026-12-21, as recommended:** its own group and section after signing; subtitle unchanged; a seventh iPhone image | Video as sentences under RAW and control only, no section and no image; or video in the subtitle |
| V25 | The names of F12 | **Decided 2026-12-21:** Viewfinder Look (As Recorded, Normal Contrast), Red Frame While Recording and "False Color", as proposed. The one label for HEVC was not part of the question and stays a proposal for the Honesty review | Keep part 1's names |
| V26 | Are the lens buttons and pills dimmed during a recording (F14)? | **Decided 2026-12-21, as recommended:** yes, and `lens-while-busy.md` says recordings are not covered by the 1.2.0 exception | No: they keep their look, as in 1.2.0 |
| V27 | Where is the Photo and Video switch, and what shape? (Asked after the merge, on drawings over a screenshot of the app.) | **Decided 2026-12-22:** one round button in the lens row, after Switch Camera, in its size and style; its symbol shows what a tap does. The picture keeps its 1.2.0 size | V2's two-item switch on its own row (44 points taller, picture 8% smaller on a 393-point iPhone); the words Photo and Video as a switch in the lens row (the Manual Controls button shortens to "M") |
| V28 | Does the Manual Controls button read a word or a letter? | **Decided 2026-12-22:** "A" or "M" at every size in 1.3.0, a round button; the spoken names stay "Auto" and "Manual"; Quick Start and Help explain the letters (part 1 section 1) | The words where they fit and the letters where they don't, as in 1.2.0 (uneven gaps beside the centered lens buttons) |
| V29 | Can the camera be set up as only a photo camera or only a video camera? (The maintainer's ask; four questions, each on a card.) | **Decided 2026-12-22:** Settings › Shooting Modes › Camera: Photo and Video, Photo Only, Video Only. Only the camera screen changes; actions for the other mode say why not; Video Only takes no photo while recording; Presets save it (part 1 section 1) | Also hiding the other mode's settings pages, or its Siri, Watch and Lock Screen actions; doing the action anyway; keeping Photo While Recording in Video Only; keeping it outside Presets |
| V30 | How is an upright 16:9 video shown in the viewfinder? | **Decided 2026-12-22, as recommended:** whole, with a bar on each side (section 4) | Taller, running behind the controls; filling the photo area, cropped |
| V31 | Can manual values be changed while recording? | **Decided 2026-12-22, as recommended:** yes, all of them; white balance stays locked for ProRes RAW (part 1 section 4) | Only focus and exposure compensation; nothing, with the readouts dimmed |
| V32 | Where do "REC", the format line and the audio meter go when the iPhone is held sideways? | **Decided 2026-12-22, as recommended:** in the bars beside the picture (section 8) | In their upright places, turned, with the format line wrapping along the short edge |
| V33 | Where can a DaVinci Resolve log table be used (#393)? | **Decided 2026-12-22, as recommended:** as the Viewfinder Look for Log video only; the recording is never changed (part 1 section 5) | Also as a picture style for photos and HEVC video; also recorded into Log video (against V9) |
| V34 | What if iOS writes details into a video that the app can't switch off (VS1)? | **Decided 2026-12-22, in the maintainer's words:** they are documented as details that can't be switched off, as the photo ones are in `docs/PRIVACY.md`; the file is not rewritten and the format is not dropped (plan 3.2) | Rewriting each recording to remove them; not offering the format |
| V35 | How does ProRes RAW appear when it needs a drive and none is connected? | **Decided 2026-12-22, as recommended:** in the Format list, dimmed, with the reason (VT95) | Hidden until a drive is connected; selectable, with the record button asking for the drive |
| V36 | Does a time-lapse record sound (F19)? | **Decided 2026-12-22, as recommended:** no | Sound as a choice, at normal speed |
| V37 | Does the app warn about a low battery while recording (F10)? | **Decided 2026-12-22, as recommended:** a banner at 10% and not charging; the app does not stop the recording itself | Also stopping and saving at 3%; no warning |
| V38 | Is there a control that opens the camera in Video (section 10)? | **Decided 2026-12-22, as recommended:** yes, "Open nope. in Video" (VT83); it never starts recording | One that also starts recording; no new control |
| V39 | One label for HEVC (F12)? | **Decided 2026-12-22, as recommended:** "HEVC · Processed" in Format and in the format line, with "The least processed standard video this device records." under the row | Keeping "Standard · least processed" in Format |
| V40 | Do the stop messages say what to do next (F4)? | **Decided 2026-12-22, as recommended:** yes, the texts of F4 | Keeping them short |
| V41 | Where do "REC" and the format line go for open gate held sideways? | **Decided 2026-12-22, as recommended:** in their upright places, turned | On a solid strip over the picture's edge |

**Changes made to part 1 with the answers (2026-12-21):** the names of V25; "color" (also in the
plan); the Live Aids places of V21; the dimming note of V26; a pointer from its settings table to
the groups of section 6. The proposals this page still held were decided on 2026-12-22 (V34 to V41) and are in part 1:
the messages of F4 (V40), the battery banner of F10 (V37), the single HEVC label of F12 (V39),
the time-lapse sound rule of F19 (V36) and the control of section 10 (V38).

**Added to the plan's groups if accepted** (sizes as the plan's): VU gains the saving state and
the layout rules (S); a new group **VV**, the viewer page and What's in This Video (M); VW gains
the watch states, the control and the actions (S); VH gains the topic list, store and site work
(from M to L); AX is unchanged in kind and larger in screens. About 7 more building days.

**Open, and not settled here:**

- The moderated usability test and the System Usability Scale of issue 74: after a build exists.
  Proposed tasks: record a first video; find what the format processes; turn sound off; record to
  a drive; find a video afterwards; stop from the watch.
- The BBC guidelines and ISO 9241-110 were not checked item by item.
- Every **Assumption** above waits for its spike or device check.
- Contrast of every new color pair, in Standard, the sixteen themes, Night Mode and Increase
  Contrast: measured when built.

## 15. Draft strings

| # | Where | Text |
| --- | --- | --- |
| VT64 | Banner, battery at 10% while recording | Battery is low. Stop soon so the recording is saved. |
| VT65 | Settings search, Photo Only or Video Only (V29) | The camera is set to Photo Only. Change Camera in Shooting Modes. (and the same with "Video Only") |
| VT66 | Microphone purpose string | Photivra Nope Camera records sound with your videos. It is saved only in the video file. |
| VT67 | Sound row, microphone refused | Off: microphone access is off |
| VT68 | Result, no microphone access yet | Video saved, no sound. Open the app to allow the microphone. |
| VT69 | Record To, drive access refused | Photivra Nope Camera isn't allowed to use drives. You can allow it in the Settings app. |
| VT70 | Settings › Video, footer of "On the screen only" | These change what you see. They are never recorded. |
| VT71 | Status line after stopping | Saving video… |
| VT72 | Status line, signing | Signing video… |
| VT73 | Result, save did not finish | Video not saved. Keep the camera open until a video is saved. |
| VT74 | Viewer, a video's page | Play it in Photos. |
| VT75 | Viewer, a video on a drive | On %@ |
| VT76 | Watch button | Start Recording |
| VT77 | Watch button | Stop |
| VT78 | Watch button, Time-lapse on | Start Time-lapse |
| VT79 to VT82 | Assistant actions | Start Recording; Stop Recording; Set Camera Mode; Set Sound |
| VT83 | Control | Open nope. in Video |
| VT84 | One-time tip under the format line | This line says what is recorded and how much the camera still processes. Tap it to change it. |
| VT85 | Settings › Video, group headings | What is recorded; Sound; Where it is saved; Other ways to record; On the screen only; Apple Watch |
| VT86 | Viewfinder Look values (V25) | As Recorded; Normal Contrast |
| VT87 | On the picture (V25) | Preview: normal contrast. Not recorded. |
| VT88 | Setting (V25) | Red Frame While Recording |
| VT89 | Record button, VoiceOver, Time-lapse on | Record time-lapse |
| VT90 | Sound row, Time-lapse on | Time-lapse records no sound. |
| VT91 | Photo action, Video Only (V29) | The camera is set to Video Only. Change Camera in Settings, Shooting Modes. |
| VT92 | Recording action, Photo Only (V29) | The camera is set to Photo Only. Change Camera in Settings, Shooting Modes. |
| VT93 | Photo While Recording row, Video Only (V29) | The camera is set to Video Only. |
| VT94 | Setting and its values (V29) | Camera: Photo and Video; Photo Only; Video Only |
| VT95 | Format row, drive needed and not connected (V35) | Connect an external drive to record ProRes RAW. |
