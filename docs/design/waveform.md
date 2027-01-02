# The waveform and the vectorscope in the viewfinder (issue 417)

Status: proposed 2026-12-26, for 1.3.0. The maintainer decided that the waveform works in Photo and in Video and that it is controlled like the histogram (issue 417), and on 2026-12-26 that 1.3.0 also gets red, green and blue graphs and a vectorscope. Everything else below is the design's proposal until the maintainer accepts it; section 10 lists the choices that are the maintainer's.

Evidence note: what is said about the code was read from the code. The waveform's detail was tried on two photos with a script (section 3). The measuring code's unit tests pass. The code that reads the color of a frame and the views have not been compiled or run yet, and nothing here was tried on a device; section 9 lists the checks.

## 1. What it is for

A histogram shows how much of the picture is at each brightness, but not where. The waveform keeps the picture's left-to-right position: each column of the graph shows the brightness levels found in that part of the picture, dark at the bottom and bright at the top. It answers three questions the other aids don't:

- Which side of the picture is close to clipping, and by how much?
- Is a wall, a backdrop or a green screen lit evenly from side to side?
- Is a face or a gray card at the same level as in the last shot? This matters most in Apple Log, where the picture on the screen looks flat.

| Aid | What it answers |
| --- | --- |
| Histogram | How much of the picture is at each level |
| Zebras | Which areas are above one chosen level |
| False color | Which brightness band each area is in |
| Waveform | Which levels are in each part of the picture, from left to right |
| RGB waveform | The same for red, green and blue, each in its own graph: a color cast shows as graphs of different heights, and one color can clip before the others |
| Vectorscope | Which colors the picture holds and how strong they are, whatever their brightness |

## 2. What it shows

- **Brightness, or red, green and blue.** The waveform has two styles. Brightness, the default, is one graph of brightness (luma). RGB is three graphs side by side in the same box, red, then green, then blue, each the whole picture from left to right, with the letters R, G and B under them. The trace is the same color in both styles; the letters tell the graphs apart, not color.
- **Across:** the picture as shown, from its left edge to its right edge, turned and mirrored as the viewfinder shows it. The graph is not mirrored in right-to-left languages, because the picture isn't.
- **Up:** the level, from 0 at the bottom to 100 at the top, as a percentage of the signal's range from black to white.
- **Brighter trace, more picture.** Each point of the trace is brighter the more of that column is at that level, in four steps. A single cell still shows.
- **Clipping.** The top line of the graph holds exactly the levels the histogram counts as clipped highlights (`Histogram.highlightThreshold`), and the bottom line the clipped shadows (`shadowThreshold`). Trace on either line is drawn in the warning color and twice as thick, so it differs by shape as well as by color. Under the graph, "Highlights clipped" and "Shadows clipped" show by the histogram's rule (more than 1% of the picture), with the histogram's symbols and words.
- **Scale.** Lines at 0, 25, 50, 75 and 100, with the numbers 0, 50 and 100 beside them.
- **Caption.** What is measured, in the histogram's words: "Preview", or "Log signal" while the camera records Apple Log.

### The vectorscope

A second overlay with its own switch. A round graph: the middle is no color, the distance from the middle is how strong a color is, and the direction is which color it is. Each point is brighter the more of the picture has that color, in the waveform's four steps.

- **Marks.** A cross at the middle, a circle at the edge, and six small boxes where red, magenta, blue, cyan, green and yellow fall at 75% strength, lettered R, Mg, B, Cy, G and Yl. The boxes are worked out from the frame's own color standard (BT.601, BT.709 or BT.2020), so they are in the right place for each format.
- **No skin tone line.** Other scopes draw one. It would be a statement about how skin should look, which the app doesn't make.
- **Caption:** as the waveform's, "Preview" or "Log signal". In Apple Log the colors are weak by design, so the trace stays near the middle; Help says so.
- **Size:** 96 × 96 points at the default text size, growing with the text size.

### How color is measured

The live aids' grid holds brightness only. While the RGB waveform or the vectorscope shows, and only then, the sampler also reads the two color values (Cb and Cr) of each cell of the same grid from the frame's color plane. The vectorscope counts those values as they are. The RGB waveform works red, green and blue out of brightness, Cb and Cr with the equations of the frame's color standard, read from the frame itself; values past the range are kept at its ends. A frame that names no standard, or has no color plane, gives no color graphs: the standard is never guessed. The values are the encoded ones (gamma or Log), as for brightness, not linear light.

### What it measures

The waveform reads the same reduced frames as the histogram, zebras and false color, so the four agree by construction. The RGB waveform and the vectorscope read the same cells' color.

| Camera | Measured | Caption |
| --- | --- | --- |
| Photo, RAW or not | The processed live preview, not the RAW. The RAW may hold detail the preview shows as clipped | Preview |
| Standard video (HEVC) | The live preview | Preview |
| Apple Log and Apple Log 2 | The Log signal as recorded, whatever Normal Contrast LUT shows (decision V19; an assumption until device check VS1) | Log signal |
| ProRes RAW | Whatever the live frames hold; if they have no brightness plane, no waveform shows, as no histogram does (device check VS1) | Preview |

In Apple Log a gray card at the right exposure sits near 49: Apple's Log curve puts 18% gray at 0.488 of the range (`AppleLogCurve`, from Apple's Log profile paper). The app draws no mark there: where a gray card should sit is the person's choice. Help gives the number.

## 3. Detail and rate

**The shared grid is enough, with 64 levels.** Tried on 2026-12-26 with a script on two photos, sampled as `LumaSampler` samples a frame (160 × 120 cells, one pixel per cell):

| Variant | Result |
| --- | --- |
| Shared grid, 64 levels | Readable: the clipped columns, the level of each area and the slope of the light across the frame show clearly |
| Shared grid, 128 levels | Too sparse: 120 cells in a column spread over 128 levels reads as noise |
| Four times the rows, 128 levels | Smoother, at four times the sampling cost |

So the waveform has **64 levels**, the histogram's bin count, and one column for each column of the grid (160 for a wide picture, 120 for an upright one). Each level is 1.6% of the range. In the Brightness style it adds no sampling: the cost is one count per cell that is already read.

The RGB waveform's three graphs have the same columns and levels, drawn at a third of the width each. The vectorscope has 64 × 64 steps of Cb and Cr. Neither was tried on photos with a script; whether they read well at this detail is a device check.

**Rate.** As the other aids: four updates a second, two in Low Power Mode or when the device is hot, none at a critical heat level, and nothing while it is hidden (`LiveUpdateRate`). Whether four a second feels live enough for a waveform is a device check.

A denser waveform (more rows per column) stays possible later without a change to the design. It would cost more per update and needs its own energy measurement.

## 4. How it looks

The histogram's look: a graph on the dark backing, with small type under it.

- **Size:** 160 × 64 points at the default text size, growing with the text size as the histogram does (128 × 48). 64 points is one point for each level. With its scale, padding and caption the overlay is about 196 × 96 points.
- **Trace:** the picture guide color (white), at four strengths. The scale's lines are the same color, fainter than the weakest trace.
- **Numbers:** 0, 50 and 100 in the caption type, at the graph's leading side.
- **RGB style:** the same box, split into three graphs with a small gap, and R, G and B under them. The clipping warnings in words belong to the Brightness style; in RGB a clipped color shows as the thick warning line at the top or bottom of its graph.
- **Vectorscope:** 96 × 96 points, the same backing, trace and caption type.
- **Night Mode and themes:** the backing and label colors come from the design tokens, as for the histogram, so Night Mode's red look applies without new colors.
- **Reduce Motion:** nothing animates. The graph is redrawn with each update.

No tap action, no size choice and no brightness choice in 1.3.0.

## 5. Controls: the histogram's

- **A Waveform switch** in Settings › Viewfinder Overlays, under Live Aids, after Histogram, and the same switch in Manual Tools under Live Aids. Off by default. A change in one shows in the other.
- **Waveform Style,** under the switch in both places while it is on: Brightness (the default) or RGB.
- **A Vectorscope switch** after them, in both places. Off by default. It is an overlay of its own, with its own place.
- **Independent of the histogram and of each other.** All three can be on.
- **Shows in Auto and with Manual Controls,** in Photo and in Video, before and while recording. It hides with the other controls (Hide Controls, or a swipe down).
- **Switching it while recording doesn't end the recording:** in Video the live frames' output stays attached and only its connection is switched, as for the other aids.
- **Never recorded or saved.** It changes only what is on the screen.
- **Movable.** Drag it anywhere on the picture. VoiceOver, Voice Control and Switch Control get Move Up, Move Down, Move Leading, Move Trailing and Move to Original Place.
- **Its place** is remembered for each layout, saved in presets, and put back by Reset All Settings.
- **No Q tile and no Siri action,** as the histogram has none.
- **Search** finds it in Settings by "waveform", "scope" and "exposure".

Three stored settings are added: `NopeSettings.overlays.showsWaveform`, `NopeSettings.overlays.waveformStyle` ("luma" or "rgb") and `NopeSettings.overlays.showsVectorscope`. The two places go into the existing `NopeSettings.overlays.places` value, as "wave" and "scope".

**The Lock Screen camera** gets the three settings but not the two places: its copy of the settings has a size limit (3,584 bytes in the tests, of Apple's 4,096), and the two places at their longest would add about 80 bytes that don't fit beside the other settings of 1.3.0. On that camera both graphs stand where the app puts them, in the aids column, where no other overlay stands. Presets keep the places.

## 6. Where it goes, and what makes way

- **Their place:** in the aids column at the picture's top trailing corner: the histogram, the waveform, the vectorscope, then the readout. At the accessibility text sizes the aids are below the picture, and the two graphs are there with them.
- **When the column doesn't fit,** aids are left out in this order until it does: the readout, the histogram, the vectorscope, the waveform, the zebra line, the legend. The histogram goes before the waveform because the waveform holds what the histogram shows: the trace's height in each column is that column's histogram. The vectorscope goes before the waveform because exposure is what the camera's controls change first.
- **A waveform the person moved** keeps its place, never covers a control or another overlay, and makes way while an open dial or card needs the room, by the rules of the other movable overlays (`OverlayPlacement`). When moved overlays compete for one place, they are placed in this order: legend, histogram, waveform, vectorscope, readout (the legend first, then top to bottom in the column).
- **Small iPhones:** on a 375-point-wide picture the waveform (about 196 points) fits beside the false-color legend only if the legend is narrow. If it doesn't fit, the rule above leaves it out; nothing overlaps. To check in the UI tests at 375 points.

## 7. Accessibility

- **VoiceOver** reads it as one element, "Waveform", on request; changes aren't announced. Its value is the text equivalent: the lowest and highest level in each third of the picture, and what is clipped. For example: "Left: 4 to 52 percent. Middle: 10 to 100 percent. Right: 31 to 100 percent. Highlights clipped."
- "Left", "Middle" and "Right" are the picture's own sides, in every language direction.
- **RGB style:** the value is the lowest and highest level of each color over the whole picture: "Red: 4 to 100 percent. Green: 3 to 92 percent. Blue: 0 to 71 percent."
- **Vectorscope:** one element, "Vectorscope". Its value names the color most of the colored part of the picture is nearest to, and the strongest color found: "Mostly red. Strongest color: 62 percent." A picture with color in less than 5% of it reads "Little color." instead of a color's name.
- **Not color alone:** clipped trace is thicker as well as colored, and the warnings have symbols and words.
- **Contrast:** the trace, the numbers and the caption are on the solid backing, never on the picture.
- **Largest text sizes:** the graph grows with the text and is never wider than the room it is offered, as the histogram.
- **Voice Control and Switch Control:** the Move actions, as for the histogram. The overlay has no other action.
- **Audits:** `performAccessibilityAudit()` on the camera with the waveform on, in Photo and Video, upright and at the largest text size, in Night Mode and right to left.

## 8. Battery

- Brightness style: no new frames and no new sampling. The waveform counts the cells of the grid the other aids already read (`docs/POWER.md`).
- RGB style and the vectorscope: no new frames, but new sampling. Two more bytes are read for each of the grid's 19,200 cells, from the frame's color plane, at the same rate, and only while one of the two shows. This cost is not measured yet.
- Counting is at most 19,200 additions per update. Drawing is at most 64 marks per column, grouped into five fills.
- It asks for frames only while it shows: not in the background, under Compare, while the camera is paused for being idle, or with the controls hidden.
- Its energy is measured on a device before release, alone and with the histogram, by the method of `docs/POWER.md`.

## 9. Device checks (none run yet)

1. **Levels.** A gray card and a step chart: the waveform's levels match the histogram's and false color's bands, in Photo, standard video and Apple Log.
2. **Log.** In Apple Log the trace doesn't change with Normal Contrast LUT, and the caption says "Log signal".
3. **Recording.** Turning the waveform on and off, and hiding the controls, doesn't end a recording.
4. **Rate.** Four updates a second read as live while panning; two in Low Power Mode.
5. **Legibility.** The trace reads in daylight, in Night Mode and at the smallest text size.
6. **Room.** With the histogram, readout, legend and waveform all on: iPhone upright and sideways, a 375-point iPhone, iPad.
7. **ProRes RAW.** What shows, or that nothing shows.
8. **Energy.** `docs/POWER.md`'s runs with the waveform on.
9. **Sides.** Front camera: the trace's left is the picture's left as shown.
10. **Color plane.** Every format the app uses (Photo, HEVC, Apple Log, Apple Log 2, ProRes RAW) hands frames with a color plane of two bytes per pair (or two 16-bit values in 10-bit formats) and names its color standard; where one doesn't, the color graphs show nothing.
11. **Color.** A color chart or a screen showing color bars: the vectorscope's points fall in the six boxes at 75% bars, a gray card sits at the middle, and the RGB graphs are level on gray. Photo, standard video and Apple Log.
12. **Color cost.** `docs/POWER.md`'s runs with the RGB waveform and with the vectorscope on, and dropped frames while recording with either on.
13. **Detail.** The RGB graphs at a third of the width, and the vectorscope's 64 steps, read well on the screen.

## 10. Choices that are the maintainer's

1. **Red, green and blue graphs and a vectorscope.** Decided by the maintainer on 2026-12-26: both are in 1.3.0. The design's own choices within that: RGB is a style of the waveform, not a third overlay; the vectorscope has no skin tone line; the traces aren't colored.
2. **Wording.** The sentences under the Waveform and Vectorscope switches were approved by the maintainer on 2026-12-26 (section 11).

## 11. Wording

The maintainer approved the sentences under the Waveform and Vectorscope switches on 2026-12-26. Their second sentences still rest on the device check of the Log signal.

| Where | Text |
| --- | --- |
| Switch | Waveform |
| Under the switch | Shows the brightness of the processed live preview across the picture, from left to right, not of the RAW. For Apple Log video, it shows the Log signal as recorded. |
| Style | Waveform Style: Brightness, RGB |
| Switch | Vectorscope |
| Under the Vectorscope switch | Shows which colors the processed live preview holds and how strong they are, not those of the RAW. For Apple Log video, it shows the Log signal's colors, which are weak by design. |
| VoiceOver value | Left: 4 to 52 percent. Middle: … Right: … |
| VoiceOver value, RGB | Red: 4 to 100 percent. Green: … Blue: … |
| VoiceOver value, vectorscope | Mostly red. Strongest color: 62 percent. / Little color. Strongest color: 8 percent. |
| Captions and warnings | The histogram's: Preview, Log signal, Highlights clipped, Shadows clipped |

## 12. Plan

One branch, handed to the 1.3 build as one commit.

| Step | Where | Tests |
| --- | --- | --- |
| The waveform's counts, its thirds and clipping | `NopeCore/Waveform.swift` | `WaveformTests` |
| A need and a result for it in the live analysis | `FrameAnalysis.swift`, `LiveViewModel` | `LiveViewTests` |
| The switch, its stored key, presets and factory settings | `OverlayOptions.swift`, `FactorySettingsConfig` | `ViewfinderOverlayTests`, `SharedSettingsTests` |
| The color of each cell, the RGB waveform and the vectorscope | `NopeCore/ColorScopes.swift`, `FrameAnalysis.swift` | `ColorScopesTests` |
| Reading the color plane and the frame's color standard | `NopeCapture/LumaSampler.swift`, `SystemLiveView.swift` | `LiveViewHardwareTests` |
| A fourth and a fifth movable overlay; their places stay out of the Lock Screen camera's copy | `OverlayPlacement.swift`, `NopeSettingsSnapshot.swift`, `MovableOverlayFrames` | `OverlayPlacementTests`, `SharedSettingsTests`, `MovableOverlayFramesTests` |
| The simulated camera's waveform, for tests and previews | `SimulatedCaptureBackend+LiveView.swift` | `LiveViewTests` |
| The views, their marks and their words | `App/NopeUI/ScopeViews.swift`, `Logic/ScopeMarks.swift` | `ScopeMarksTests`, `ScopeTextTests` |
| The aids column and what makes way | `LiveAidsPanel`, `PictureOverlay` | `PictureOverlayTests` |
| The switches, search and Help | `OverlaySettingsView`, `ManualToolsSheet`, `SettingsSearch`, `manual/` | `SettingsSearchTests`, `ManualFactsTests` |
| The running app: the switch shows the waveform, it moves, audits | `OverlayUITests`, `MoveOverlaysUITests`, `OverlapUITests` | UI tests, because only the running app shows the wiring and the audit |
| Documents | `docs/ARCHITECTURE.md`, `docs/POWER.md`, `docs/TESTING.md`, `CHANGELOG.md`, `llms.txt` | |

For the Brightness style the capture adapter needs no change: `FrameAnalysis(frame:needs:signal:)` makes the waveform from the frame the adapter already samples. For color, the adapter reads the color plane when the needs ask for it (`LiveAnalysisNeeds.needsColor`).

## Sources

- Apple, Final Cut Camera User Guide, "Use video scopes and overlays": a waveform shows the signal level vertically and "the horizontal position corresponds to the horizontal position of each pixel in the image". Its scopes need iOS 27. <https://support.apple.com/guide/final-cut-camera/deva751720e2/ios>
- Apple, `AVCaptureVideoDataOutput`: the frames the app's aids already read. <https://developer.apple.com/documentation/avfoundation/avcapturevideodataoutput>
- No scope or waveform API for other apps was found in Apple's capture documentation (searched 2026-12-17 and 2026-12-26). The iOS 27 SDK's headers were not searched. The app draws its own waveform, so it doesn't depend on one, and it works on iOS 26.
- ITU-R BT.601-7, BT.709-6 and BT.2020-2: the equations between red, green, blue and brightness, Cb and Cr, and their weights (0.299 and 0.114; 0.2126 and 0.0722; 0.2627 and 0.0593). <https://www.itu.int/rec/R-REC-BT.709>
- Apple, `kCVImageBufferYCbCrMatrixKey`: the attachment that names a frame's standard. <https://developer.apple.com/documentation/corevideo/kcvimagebufferycbcrmatrixkey>
- Kdenlive manual, "Video Waveform Monitor": "Each column of the waveform corresponds to a column of pixels in the source video." <https://docs.kdenlive.org/en/effects_and_filters/video_effects/utility/video_waveform_monitor.html>
