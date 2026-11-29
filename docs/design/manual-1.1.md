# The user manual for 1.1.0

Proposed 2026-11-28 for release 1.1.0, and accepted by the owner the same day with all sixteen decisions as recommended (section 18); not yet built; not in the screen counts of [README.md](README.md). A design and a plan, not a record of work done: no app code was changed, nothing was built or run, and no size was measured. The figures are HTML sketches in [`manual-1.1/`](manual-1.1/index.html). The build groups, the issues to file and the effect on the timeline are in [docs/plans/1.1.0.md](../plans/1.1.0.md), sections 3.62, 5.4e and 5.8.

Contents: 1. What was decided · 2. Names · 3. Information architecture · 4. Search · 5. Help from each screen · 6. Entry points · 7. The topics for 1.1.0 · 8. One source · 9. The app's pages · 10. The site's pages · 11. Pictures · 12. Accessibility in the app · 13. Size · 14. Keeping a topic true · 15. Draft topics · 16. Figures · 17. What is unverified · 18. Decisions (owner, 2026-11-28) · 19. Decisions after the first review of topics · 20. What the builders need (gap audit, 2026-11-29)

## 1. What was decided

The owner's goal (2026-11-28): a user manual, so that a person can easily find how to use each feature, on the site (nope.photivra.com) and in the app. The manual in the app is part of the build and works with no connection, as everything in the app does (AGENTS.md, rule 4).

| # | Decision (owner, 2026-11-28) | Where this design answers it |
| --- | --- | --- |
| 1 | A full manual is added. The short guide (How to Use nope., `GuideView`) stays as the quick tour. Its last page and Settings link into the manual | Sections 2 and 6 |
| 2 | Four ways to find something: search (offline in the app), topics by task, help from each screen, and an A to Z of every feature and setting | Sections 3, 4 and 5 |
| 3 | Pictures where seeing the screen helps, captured from the app by a test so they stay current, sized for the app bundle | Section 11 |
| 4 | One source in the repository builds the app's pages and the site's pages. A check fails if they drift | Section 8 |
| 5 | It ships with 1.1.0 and covers 1.1.0. A topic for an item that waits on a gate or a research result is marked, and is left out if the item does not ship | Sections 7 and 8.5 |
| 6 | The site's pages follow the same practices as the rest of the site for search engines, accessibility, performance and use by software agents, each with a check | Section 10 |

Rules this design keeps, with where:

- **No network.** The app's manual is text and pictures inside the app bundle, drawn with SwiftUI. No web view (`scripts/check-security.sh` bans `WebKit`), no remote content, no link that the app opens by itself. Search runs on the device and stores nothing (section 4.4).
- **Q is not changed.** The manual adds no tile, notice, link or control to Q, and none to the camera screen itself (section 6.3).
- **Honesty.** A topic describes only what shipped and was verified. A statement about processing, privacy or signing is one of the app's own reviewed sentences or carries a claim number of the store's claim table (section 8.3). The manual's text goes through the owner's Honesty review like any other string (plan 5.6, step 2).
- **Names.** The manual's pages are documentation: they say "Photivra Nope Camera" where the product is named, and quote interface text as the app shows it, "nope." included (AGENTS.md, "Name and wordmark").
- **Native controls, tokens and themes.** The reader is a `List` inside the existing Settings navigation, drawn with the design tokens, so the themes of issue 138 and Night Mode apply with no code of its own (section 12).
- **Ready for translation.** 1.1.0 is English (U.S.). The source is one folder per language, and interface names in a topic are taken from the String Catalog of that language (section 8.4).

## 2. Names

Two documents, two names, so that neither is taken for the other and neither is taken for Manual Controls:

| Thing | Name in the interface | Name in documents |
| --- | --- | --- |
| The seven-page quick tour (1.0.0) | How to Use nope. (unchanged) | The guide |
| The full manual (1.1.0) | **Help** | The manual, or "Help" when quoting the interface |

"Manual" is not used as an interface name: on a camera, "Manual" means Manual Controls, and Settings search already answers "manual" with the Manual Controls button. A search for "manual", "user guide", "instructions" or "how to" finds Help through its keywords. The site's section is "Help" at `/help/`, with "Photivra Nope Camera manual" in its title and description, which is what a person types into a search engine. Decided by the owner on 2026-11-28 (decision M1).

## 3. Information architecture

### 3.1 The home page

Help opens on one page with three parts, top to bottom (figure `app-home.html`):

1. **Search** (section 4).
2. **Topics by task.** First a short "Start here" group of three topics, then one row for each task group. A row names the group in the words of a task, not of a screen, with a second line of examples.
3. **A to Z.** One row, "A to Z", with the line "Every feature and setting".

At the foot: the row "How to Use nope." (the quick tour), and one sentence: "Help is part of the app. It works without a connection. It describes version 1.1.0."

### 3.2 The task groups

| # | Group (the row's title) | Second line | Topics |
| --- | --- | --- | --- |
| – | Start here | | 3 |
| 1 | Choose what gets saved | RAW, HEIF and JPEG copies, size, look | 10 |
| 2 | Frame and focus | Lenses, focus, exposure, flash, the grid | 11 |
| 3 | Use Manual Controls | ISO, shutter, focus, white balance | 5 |
| 4 | Timer, burst and series | Self-timer, Burst, Bracket, Interval, Astro | 8 |
| 5 | Check what you took | The last photo, its details, sharing a copy | 5 |
| 6 | Privacy and signing | Details in each photo, location, signatures | 10 |
| 7 | The screen and how the app looks | Clean view, Q, Night Mode, themes, presets | 8 |
| 8 | Apple Watch | The remote shutter | 3 |
| 9 | Open the camera, Siri and buttons | Lock Screen, Control Center, Siri, iPad | 5 |
| 10 | Accessibility | VoiceOver, larger text, Voice Control | 4 |
| 11 | If something goes wrong | A photo not saved, warnings, getting help | 8 |

Eleven groups and "Start here" fit one screen and a half at the default text size. A group page is a plain list of its topics, each with its one-line summary. A topic belongs to exactly one group; "Related" links at the foot of a topic cross between groups.

### 3.3 Kinds of topic

| Kind | Shape | Example |
| --- | --- | --- |
| **Task** | A sentence on what it is for, numbered steps, a picture where it helps, "Good to know", Related | Shoot RAW |
| **Reference** | What the setting or control does, where it is, its choices in a list with the default named, what it does not affect, Related. Ends with an "Open in Settings" button in the app | Fast Shutter |
| **Concept** | Two to five short paragraphs on one idea, with links to the Honesty screen for the limits | What "as little processing" means |
| **Problem** | What you see, why, what to do | A photo was not saved |

Every topic opens with a one-line summary (also the search result's line, the site's meta description and the A to Z line) and is short: at most about 250 words, and a task has at most nine steps. A topic that would be longer is two topics.

### 3.4 The A to Z

One page: every feature, control, setting and term in alphabetical order, with a section index on the trailing edge (the system's, as Contacts has) and the Search Help field of section 4.1 at its top. Each entry is a name and, on a second line, where it is ("Settings › Camera", "In Q", "On the camera, above the shutter") in the words Settings search already uses (`SettingsSearch.place(of:)`, `CameraPointer.Place`). A tap opens the topic that covers it, at the heading for that entry.

An entry is not always a topic: "Color Space" is an entry that opens the topic "File options for HEIF and JPEG copies" at its Color Space heading. Entries also cover the words people use that the app does not ("DNG" for RAW, "EXIF" for Details in Each Photo, "Dark mode" for Night Mode and Appearance), marked "see".

**What must be in it (checked, section 14):** every row and page of Settings (`SettingsID`), every camera control Settings search points to (`CameraPointer.all`), every drive mode, every Q tile, every Pro Tools row, every Siri and Shortcuts action, every warning chip, and each status of the watch app. About 150 entries for 1.1.0.

## 4. Search

### 4.1 What it searches

One field, "Search Help", at the top of the home page and of the A to Z. It searches, in the language of the interface:

1. topic titles;
2. A to Z entries and each topic's keywords (the words people use that the app does not: "bokeh", "EXIF", "GPS", "silent");
3. headings inside topics;
4. the text of topics.

It also lists matching **settings**, with the existing Settings search (`SettingsSearch.results`), in a second section, so that a person who types "location" in Help can go straight to the switch as well as to the topic (figure `app-search.html`).

### 4.2 How it matches

The same rule as Settings search, so the two never disagree: the search is split into words; a topic matches when it has every word (ignoring case and diacritics, `localizedStandardContains`); when nothing has every word, a topic with any word matches. Order: a match in the title first, then in an entry or keyword, then in a heading, then in the text; inside each, the order of the task groups.

Each result shows the title, the group, and one line: the summary for a title or keyword match, or the sentence that holds the match for a text match, with the matching words in the semibold weight (not color). A tap opens the topic at the matching heading.

No result: "No Results for “…”" and one line under it, then two rows: "A to Z" and "Report a problem or ask a question" (the support topic, when it is in the output). The states and the exact strings are in section 20.

### 4.3 How it works with no connection

- The build step of section 8 writes, for each topic, its title, summary, keywords, entries, headings and plain text into the one bundled file. That file is the index; there is no separate index to go stale.
- At about 13,000 words for 1.1.0, a search is a scan of that text in memory: no database, no library, no network API. The scan is a pure function in `NopeCore` (`ManualSearch`), tested like `SettingsSearch` (assumption to confirm by measurement when built: under 50 ms on the oldest supported iPhone; if not, the scan moves off the main actor with the same results).
- It does not use Core Spotlight or any system index, so no topic or search text leaves the app's process.

### 4.4 What search leaves behind

Nothing. The search text is view state only: not saved, no recent searches, not offered to Siri or Spotlight, not written to a log, and the field is cleared when Help closes. The guards and tests of issue 135 (leave less behind) include the Help search field. In Night Mode the field is the app's own red search field (`night-search-field.md`), as in Settings.

### 4.5 Search on the site

Section 10.5.

## 5. Help from each screen

### 5.1 The two forms

- **A Help button, "?"** (`questionmark.circle`), in the navigation bar of a Settings page or a sheet, on the trailing side. It opens the topic for that page. Its accessibility label is "Help: " and the topic's title, its Voice Control name is "Help", and its hint is "Opens Help at this topic."
- **Learn More**, a link at the end of a setting's explanation text, where one setting on a page has a topic of its own and its explanation cannot say everything. It is drawn on a line of its own under the explanation, with a full-size target (section 20.4), and is a separate element for VoiceOver ("Learn more about Fast Shutter, link").

One rule decides which: a page gets one "?"; a row gets Learn More only when its topic is not the page's topic. No row gets both, and no page has more than three Learn More links, so the forms never crowd a page (figure `app-entry.html`). On the Settings list, which is one page with five groups, the limit is three in each group, and a row that opens a page of its own has none (decided by the owner on 2026-11-29; section 20.10).

### 5.2 How a topic opens and closes

- **Inside Settings** the topic is pushed onto the Settings navigation stack. Back returns to the page and the scroll position the person left.
- **From a sheet opened on the camera** (Formats, a drive mode's settings, Pro Tools, Presets, What's in This Photo, Appearance, Light Meter) the topic opens as a sheet with its own Done button. Done returns to the sheet below, unchanged. On iPad, where these are popovers, Help opens as a sheet over the window.
- A topic opened this way shows a "Help" back link to the home page only after the person asks for it (a row "All Help Topics" at the foot), so "?" is a detour, not a move into another place.
- The topic's own "Open in Settings" button is left out when the topic was opened from that setting.

### 5.3 The map: which screen opens which topic

The complete map, with each screen's identifier, the sheets added by 1.1.0 and what is drawn for a topic behind a gate, is in section 20.4, which governs where the two differ. The map is data, not code: each topic's source names the screens it serves (`screens:` in section 8.2), each screen is a stable identifier, and a check fails if a screen that must have help has none, or two topics claim one screen (section 14).

| Screen or setting | Form | Topic |
| --- | --- | --- |
| Settings (the list) | ? | Help home |
| Presets | ? | `presets` |
| Formats (the page, and the Formats sheet on the camera) | ? | `shoot-raw` |
| Formats › Paired with RAW | Learn More | `paired-with-raw` |
| HEIF and JPEG Copies | ? | `copy-file-options` |
| HEIF and JPEG Copies › Look | Learn More | `look` |
| Photo Size | ? | `photo-size` |
| Settings › Photos › Mirror Front Camera | Learn More | `mirror-front-camera` |
| Details in Each Photo | ? | `details-in-each-photo` |
| Details in Each Photo › Location | Learn More | `location` |
| Details in Each Photo › Standard File Tags | Learn More | `standard-file-tags` |
| Settings › Privacy › Sign Each Photo | Learn More | `sign-each-photo` |
| Settings › Privacy › When Sharing (#132) | Learn More | `share-a-copy` |
| Settings › Privacy › Neutral File Names (#133) | Learn More | `file-names` |
| Assistant Access | ? | `assistant-access` |
| Settings › Camera › Fast Shutter (the row and the page) | ? on the page, Learn More on the row | `fast-shutter` |
| Settings › Camera › Focus on Faces | Learn More | `focus-on-faces` |
| Settings › Camera › Pinch | Learn More | `lenses` |
| Settings › Camera › Half-Press (#130, if it ships) | Learn More | `half-press` |
| Settings › Camera › Shutter Sound (#128) | Learn More | `shutter-sound` |
| Shooting Modes (#172) | ? | `shooting-modes` |
| Viewfinder Overlays | ? | `viewfinder-overlays` |
| Settings › Screen › Start in Clean View | Learn More | `clean-view` |
| Settings › Screen › Night Mode, Red Viewfinder | Learn More (one, under the group) | `night-mode` |
| Settings › Screen › Keep Screen On, Dim After | Learn More (one) | `keep-screen-on` |
| Settings › Screen › Live Activity | Learn More | `live-activity` |
| Accessibility | ? | `accessibility-settings` |
| Honesty | ? | `honesty-screen` |
| About and Licenses | ? | `about-and-licenses` |
| Appearance sheet (#138) | ? | `appearance` |
| Bracket Settings | ? | `bracketing` |
| Interval Settings | ? | `interval` |
| Astro Settings | ? | `astro` |
| Pro Tools | ? | `pro-tools` |
| Light Meter sheet (#184, if it ships) | ? | `light-meter` |
| What's in This Photo, Every Tag | ? | `whats-in-this-photo` |
| Share a copy: the summary before sharing (#132) | Learn More | `share-a-copy` |
| Compare | ? | `compare` |
| The camera-access screens (not asked, declined) | Learn More | `camera-access` |
| The explanation a warning chip opens | Learn More | `warnings` |
| The Lock Screen settings notice (#134) | Learn More | `lock-screen-settings` |
| How to Use nope., last page | Link | Help home |

**Not on the map, on purpose:** Q and its tiles; the camera screen's rows, pills and status line; the Last Photo viewer's own bar (its sheet, What's in This Photo, has the "?"); the Lock Screen camera (it has no Settings; the manual is read in the app); the watch app. The camera's controls are reached through search, the A to Z and the topic "The camera screen, piece by piece", which names each part in the order it is on the screen.

## 6. Entry points

### 6.1 In the app

| # | Where | What | Notes |
| --- | --- | --- | --- |
| 1 | Settings › More | A row, **Help**, directly under How to Use nope. | `SettingsID.help` (`settings.help`), found by Settings search: "manual, user guide, instructions, how to, help, questions" |
| 2 | How to Use nope., the last page | A link, "More in Help", in the place the two key pages have their Settings links | Uses the guide's existing link mechanism (`GuidePage.link`); the guide closes and Help opens in Settings |
| 3 | About and Licenses | A row, Help, with How to Use nope. | |
| 4 | Settings search | A last section, "Help", with up to three matching topics and "Search Help for “…”" | The field and the rest of the results are unchanged |
| 5 | Every Settings page and each sheet of 5.3 | "?" | |
| 6 | The settings of 5.3 | Learn More | |
| 7 | iPad with a keyboard | Help in the app's Help menu, Command-? | With the commands `CameraCommands.swift` already has. Decided (M9): built in 1.1.0 if `CameraCommands.swift` is free in its wave, otherwise in 1.2.0 |
| – | Siri and Shortcuts | "Open Help": not in 1.1.0 | AGENTS.md has every user action as an App Intent. Opening the guide has none today (read from `App/NopeApp/Intents/`), Decided (M10): not in 1.1.0; one issue is filed for later, covering Help and the guide |

### 6.2 On the site

"Help" in the header and footer navigation of every page; a "How to use the app" link on the landing page, in the place the marketing design gives it (`docs/design/marketing-1.1.md`, section 6.1, row 11; that document owns the landing page, this one owns `/help/`); the support page's "Get help" section opens with it. The App Store's support URL stays `/support/`.

### 6.3 Where there is none

- **Q:** no tile, no row at its foot, no notice. Q's foot keeps Hide Controls and Settings; Help is one tap past Settings.
- **The camera screen:** no "?" over the picture or in any row.
- **The Lock Screen camera, Control Center, the Live Activity, the watch app.**

Fewest taps from the camera: Q, Settings, Help (three), or Q, Settings, typing in search (three and typing). From a page that has a "?": one.

## 7. The topics for 1.1.0

Eighty topics. "Source of truth" names the code or design a topic is written from and the tests that prove it; names of tests that 1.1.0 adds are from the plan and are confirmed when the topic is written. **Gate** names what must be true for the topic, or the marked part of it, to ship; a blank means the feature shipped in 1.0.0 or has no gate in 1.1.0.

### Start here

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Take a photo (`take-a-photo`) | Task | Press the shutter, a volume button or the Camera Control; what the app says when the photo is saved | `CameraModel`, `CaptureFeedback`; `CameraModelTests`, `NopeAppUITests`; capture status (#129): `CaptureStatusTests` | The Saving state: #129 steps 1 and 2 |
| What "as little processing as the camera allows" means (`unprocessed`) | Concept | What the app turns off, what the device still does, and where the limits are listed | Honesty strings; `docs/PRIVACY.md`; `NeutralDevelopmentTests`, `ProcessedMarkerUITests` | |
| The camera screen, piece by piece (`camera-screen`) | Reference | Each part of the screen from top to bottom, and what a tap on it does | `docs/design/navigation.md`; `CameraShellUITests`, `StatusLineUITests` | Row spacing: #169 |

### 1. Choose what gets saved

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Shoot RAW (`shoot-raw`) | Task | Save each photo as a single-frame RAW file (DNG), and see when a lens can't | Formats sheet and page; `CaptureSettingsTests`, `CaptureSettingsUITests`, `PhotoSaverTests` | |
| Save a HEIF or JPEG copy (`save-copies`) | Task | Keep a ready-to-view copy beside the RAW, or instead of it | `FileOptionsTests`, `EncodingSettingsTests`, `CaptureSettingsUITests` | |
| Choose the look of copies (`look`) | Reference | Standard or Flat, and what neither does | `NeutralDevelopmentTests`; TESTING.md, "Developed looks" | |
| File options for HEIF and JPEG copies (`copy-file-options`) | Reference | HEIF Compression, HEIF Bit Depth, JPEG Compression, Color Space, Copy Size, Restore Defaults | `EncodingSettingsTests`, `FileOptionsTests` | |
| Paired with RAW (`paired-with-raw`) | Reference | Which copy Photos keeps together with the RAW | `PhotoKitMappingTests`; TESTING.md, "RAW pairs" | |
| Photo Size (`photo-size`) | Reference | The size of photos from lenses that offer more than one | `CaptureSettingsTests`, `SettingsUITests` | |
| When a lens says Processed (`processed-marker`) | Concept | Why some lenses can't save unprocessed RAW, what is saved, and Show Processed Marker | `ProcessedMarkerUITests`; Honesty strings | |
| Mirror Front Camera (`mirror-front-camera`) | Reference | Front-camera photos saved as the viewfinder showed them, or not | `FileLocationMirrorTests` | |
| Open your RAW files in other apps (`open-raw-files`) | Task | Find the DNG in Photos, and what an editor shows | `FileCompatibilityTests`; TESTING.md, "File compatibility" | |
| A preview inside RAW files (`raw-preview`) | Reference | Why file browsers show a thumbnail for the app's RAW files | #131; `DNGPreviewTests` | **R11, decision 52** |

### 2. Frame and focus

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Switch lenses and cameras (`lenses`) | Task | The lens buttons, Switch Camera, pinching, and the Pinch setting | `LensCatalogTests`, `LensPinchTests`, `LensPinchUITests`, `LensWhileBusyUITests` | |
| Set focus and exposure by touch (`focus-and-exposure`) | Task | Tap to set the point, hold to lock, and Exposure in Q | `CameraModelTests`, `DeviceFeedbackUITests` | |
| Close-Up, Far Focus and Magnify (`focus-aids`) | Reference | Three aids for focusing near, far and precisely | `CloseUpDetectorTests`, `DeviceFeedbackUITests` | |
| Focus Peaking (`focus-peaking`) | Reference | Edges in focus are highlighted | `ViewfinderOverlayTests`, `OverlayUITests` | |
| Grid and Level (`grid-and-level`) | Reference | Guide lines, the horizon level and its tap; the level when pointing straight up | `LevelTapTests`, `LevelHapticUITests`; #152: `LevelUpUITests` | Pointing up: #152 |
| Histogram and Live Camera Readout (`histogram-and-readout`) | Reference | The brightness graph and the camera's live values | `OverlayUITests`, `OverlayTextTests` | |
| Viewfinder Overlays (`viewfinder-overlays`) | Reference | The page that holds every overlay switch, and where else each one is | `SettingsUITests`, `OverlayUITests` | |
| Focus on Faces (`focus-on-faces`) | Reference | Autofocus and auto exposure follow faces; off by default | `AutoControlsTests`; Honesty strings | |
| Flash and Light (`flash-and-light`) | Task | Flash for the photo, Light as a steady lamp | `LightModelTests`, `LightCaptureTests`, `LightAndNightModeUITests` | |
| Fast Shutter (`fast-shutter`) | Reference | A faster shutter in full auto to freeze motion; used only while Manual Controls are off | `SETTING-SCOPE.md`; `SettingScopeTests`, `FastShutterScopeUITests` | |
| Half-Press (`half-press`) | Reference | A light press of the Camera Control locks focus, or focus and exposure | #130 | **R6 go** |

### 3. Use Manual Controls

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Turn on Manual Controls (`manual-controls`) | Task | The button beside the lenses, the readouts, a dial, Auto for one control, All Auto | `ManualControlsModelTests`, `ManualControlsUITests` | |
| ISO, shutter and exposure (`manual-exposure`) | Reference | What each readout sets and its range on this device | `ManualValueTests`, `ManualControlSupportTests` | |
| Manual focus and white balance (`manual-focus-wb`) | Reference | The focus dial with Magnify and Focus Peaking; white balance | `ManualControlsUITests` | |
| Pro Tools (`pro-tools`) | Reference | Exposure Mode, Metering, Exposure Lock, Focus Lock, and the overlay switches | `ManualControlsTests`, `ManualControlsUITests` | |
| Light Meter (`light-meter`) | Task | Read the light with the camera's own exposure reading | #184; `LightMeterTests`, `LightMeterUITests` | **R16 go, decision 59** |

### 4. Timer, burst and series

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Self-timer (`self-timer`) | Task | 3 or 10 seconds, and how to cancel | `DriveTests`, `DriveCardsUITests` | |
| Burst (`burst`) | Task | Hold the shutter, or Start Burst; the speed; what stops a burst | `BURST.md`; `BurstTests`, `BurstUITests` | Without Burst Limit: #180 |
| Bracketing (`bracketing`) | Task | A series at different exposures, or at different focus distances where the device allows | `BRACKETING.md`; `BracketDriveTests`, `BracketUITests`, `FocusBracketUITests` | |
| Interval (`interval`) | Task | A photo every so often, for a number of photos or until Stop | `IntervalScheduleTests`, `IntervalTimeUITests` | |
| Astro (`astro`) | Task | Long exposures in a series, with Night Mode | `AstroTests`, `AstroUITests`, `AstroNightModeUITests` | |
| Choose which modes are shown (`shooting-modes`) | Reference | The Shooting Modes page | #172 | #172 |
| Follow or stop a series from the Lock Screen (`live-activity`) | Task | The Live Activity for Interval and Astro, and its Stop | `LiveActivityTests`, `LiveActivityUITests`; #150 | |
| Compare (`compare`) | Task | Take the app's photo and the system's processed photo of the same scene | `ComparisonTests`, `ComparisonUITests` | |

### 5. Check what you took

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Look at the last photo (`last-photo`) | Task | The viewer, zoom, paging, Close, Open in Photos | `PhotoViewerTests`, `PhotoViewerUITests`; #143, #148 | |
| What's in This Photo (`whats-in-this-photo`) | Reference | Every detail the files of the last photo hold, and Every Tag | `PhotoDetailsTests`, `PhotoDetailsUITests` | |
| Where your photos go (`where-photos-go`) | Concept | Into Photos; why the app can't show older photos | `PhotoSaverTests`; store claim table | |
| Share a copy (`share-a-copy`) | Task | Share… in the viewer, and When Sharing: As Saved, Without Optional Details, Ask Each Time | #132; group G's tests | #132; **the DNG part: R9** |
| File names (`file-names`) | Reference | No date or time in a name unless the file holds it; Neutral File Names | #133 | #133; **names in Photos: R7** |

### 6. Privacy and signing

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Choose the details in each photo (`details-in-each-photo`) | Task | The page, each switch, Always Saved | `docs/PRIVACY.md`; `MetadataSettingsTests`, `MetadataPlanTests`, `MetadataVerifierTests` | |
| Location (`location`) | Reference | Off by default; what turning it on saves | `FileLocationMirrorTests`; Honesty strings | |
| Remove All Optional Details (`remove-all-details`) | Reference | One switch for only what a file needs | `MetadataSettingsTests` | |
| Standard File Tags (`standard-file-tags`) | Reference | The fixed tags other apps expect, and what leaving them out does | `StandardFileTagsTests`, `StandardFileTagsUITests` | |
| Sign Each Photo (`sign-each-photo`) | Concept | Content Credentials: what a signature shows and what it does not | `ContentCredentialsSignerTests`, `ReadBackTests`; Honesty strings; #139 | |
| Assistant Access (`assistant-access`) | Reference | Whether Siri, Shortcuts and assistants may use the app's actions; Ask First | `AssistantAccessTests`, `AssistantAccessUITests` | |
| The privacy cover (`privacy-cover`) | Reference | The picture is covered while the app is not active | #136; `PrivacyCoverTests`, `PrivacyCoverUITests` | #136, R10 |
| Check that the app makes no connections (`no-connections`) | Task | App Privacy Report in the Settings app | `scripts/check-no-networking.sh`; store claim table | |
| The Honesty screen (`honesty-screen`) | Concept | What the app does and doesn't do, and the limits no app can remove | `HonestyScreen.swift`; #137, #168: `HonestyLimitsUITests` | The four limits: #137 |
| When the Lock Screen camera hasn't got a changed setting (`lock-screen-settings`) | Problem | The notice and Try Again | #134; `LockScreenCopyTests`, `LockScreenCopyUITests` | #134, R8 |

### 7. The screen and how the app looks

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Hide the controls (`clean-view`) | Task | Clean view: swipe down, Show Controls, Start in Clean View | `CameraShellUITests`; #166, #175: `CleanViewSwipeUITests`, `SystemBarsUITests` | The bars: #175 |
| Q, the Quick Menu (`quick-menu`) | Reference | What each tile does. Q opens from its button | `QuickPanelTests`, `QuickMenuUITests` | Appearance tile: #138 |
| Night Mode (`night-mode`) | Task | Red on black for dark places; Red Viewfinder; the app's own time and battery | `NightModeViewfinderTests`, `LightAndNightModeUITests`; #176: `NightStatusTests` | Time and battery: #176 |
| Appearance (`appearance`) | Task | Themes and your own two colors | #138; `AppearanceTests`, `AppearanceSheetUITests` | #138 |
| Keep Screen On (`keep-screen-on`) | Reference | The screen stays awake on the camera; Dim After; the 30-minute limit | `keep-screen-on.md`; `KeepScreenOnTests`, `KeepScreenOnUITests` | |
| Shutter Sound (`shutter-sound`) | Reference | Off by default; when a sound still plays | #128; `ShutterSoundTests`, `ShutterSoundUITests` | #128; wording by R2 |
| Presets (`presets`) | Task | Save every setting under a name, apply it, Factory Defaults | `SettingsPresetsTests`, `PresetsUITests` | |
| Find a setting (`find-a-setting`) | Task | Settings search, and Show Steady Hint and the other single switches of Settings › Screen | `SettingsSearchTests`, `SettingsUITests`; #178: `SteadyHintTests` | Show Steady Hint: #178 |

### 8. Apple Watch

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Take a photo from your Apple Watch (`watch-remote`) | Task | The watch is a remote shutter: Take Photo, Delay, the last result | `WatchTests`, `NopeWatchUITests`, `WatchScreensUITests` | The status layout: #171, decision 56 |
| Start a burst from your Apple Watch (`watch-burst`) | Task | Start Burst and Stop while the phone is in Burst | #181; `WatchBurstTests` | #181 |
| When the watch can't reach the camera (`watch-status`) | Problem | Each status the watch shows and what to do | #170, #171; `WatchRetryTests` | #171, decision 56 |

### 9. Open the camera, Siri and buttons

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Open the camera quickly (`open-the-camera`) | Task | Lock Screen, Control Center, the Action button | `SystemSurfacesUITests`, `LaunchHandOffUITests` | |
| Siri and Shortcuts (`siri-and-shortcuts`) | Reference | Every action, and what none of them can do | `ShortcutTests`, `ShortcutUITests`, `TakePhotoIntentUITests`; #149 | |
| Buttons, a keyboard and headphones (`buttons`) | Reference | Volume buttons, Camera Control, Space, a headphone remote | `ShutterTouchesTests`; TESTING.md device checks (#81) | The headphone remote: device check 35 |
| iPad (`ipad`) | Reference | What is different on iPad: layout, popovers, Split View | `docs/design/ipad.html`; the iPad UI test jobs | |
| iPhone Duo (`iphone-duo`) | Reference | The outer and inner displays | `docs/design/duo.html`; TESTING.md, "iPhone Duo" | |

### 10. Accessibility

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| Take photos with VoiceOver (`voiceover`) | Task | What the camera announces, and adjusting controls | `ACCESSIBILITY.md`; the audits of every UI test | The manual pass recorded in `store/accessibility-status.json` |
| Larger text and display settings (`larger-text`) | Reference | How the app follows text size, contrast, motion and color settings | `AppearanceUITests`, `ScreenAppearanceTests` | |
| Voice Control, Switch Control and a keyboard (`voice-switch-keyboard`) | Reference | Names to say, and the keyboard commands | `ACCESSIBILITY.md` | As `voiceover` |
| The Accessibility page (`accessibility-settings`) | Reference | The page's six information sections (Taking Photos, Siri and Shortcuts, Self-Timer and Burst, Focus and Exposure Lock, Feedback, Night Mode); it has no switches | `SettingsUITests`, `LevelHapticUITests` | |

### 11. If something goes wrong

| Topic (`id`) | Kind | One line | Source of truth | Gate |
| --- | --- | --- | --- | --- |
| A photo was not saved (`photo-not-saved`) | Problem | Each message and what to do: Photos access, storage, a file that failed its check | `PhotoSaverTests`, `MetadataVerifierTests`, `CameraModelTests` | |
| A photo was saved but not signed (`not-signed`) | Problem | The three reasons and where the app says so | `KeyAndManifestTests`, `PhotoDetailsUITests` | |
| The camera asks for access (`camera-access`) | Problem | Camera, Photos and Location access, and where to change each | `CameraPermissionMappingTests`, `NopeAppUITests` | |
| What a warning means (`warnings`) | Reference | Each chip over the picture (Not Signed, Storage Low and Storage Full, Battery Low, Light Unavailable, Location On), and each message that pauses the camera; heat is a pause message, not a chip | `CameraWarnings.swift`, `SessionStatusView.swift`; `StatusLineUITests`, `LightAndNightModeUITests`, `KeepScreenOnTests` | |
| The camera paused (`camera-paused`) | Problem | Why the camera stops after a while without use, and how to resume | #179; `IdlePauseTests` | **R15** |
| Devices and what each supports (`devices`) | Reference | Supported devices, and features that depend on the device | README.md, "Requirements" (word for word, as the support page) | |
| Report a problem or ask a question (`get-help`) | Task | Send Feedback, GitHub, and what to include | #144; `FeedbackMessageTests`; `site/content/support.json` | #144 |
| About and Licenses (`about-and-licenses`) | Reference | The version, the license, the source, how "Photivra" is said | `AboutScreen.swift`; #183 | |

**Counts:** 80 topics: 30 tasks, 39 references, 5 concepts, 6 problems. Fifty-three describe what shipped in 1.0.0 and can be written at once; 27 are new in 1.1.0 or have a part that 1.1.0 changes. **Whole topics behind a go or no-go: 4** (`half-press`, `light-meter`, `raw-preview`, `camera-paused`). **Marked parts inside a topic: 6** (the DNG copy in `share-a-copy`, names in Photos in `file-names`, shooting during a save in `take-a-photo`, the status layout in the two watch topics, the headphone remote in `buttons`).

## 8. One source

### 8.1 Files

```
manual/
  manual.json            the groups, their order, and the topics in each
  gates.json             each gate: pending, shipped or dropped (8.5)
  shots.json             each picture: device, state, what is cropped (11)
  en-US/
    shoot-raw.md         one file per topic
    fast-shutter.md
    …
  shots/                 the captured pictures, lossless (11)
```

`manual/` is at the top level because both the app and the site are built from it and neither owns it.

### 8.2 A topic file

A topic is a header and a body. The header is a list of `key: value` lines between two `---` lines, read by a parser of the build's own (Python standard library, as every script in `scripts/`); it is not full YAML, and a line the parser does not know fails the build.

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | Yes | The file's name, the address on the site, and the identifier in the app. Never changes once released (8.6) |
| `title`, `summary` | Yes | The summary is one sentence of at most 150 characters |
| `kind` | Yes | `task`, `reference`, `concept` or `problem` |
| `keywords` | No | Words people use, for search; commas between them |
| `index` | Yes | The A to Z entries that lead here; `Entry` or `Entry > #heading`, or `Entry (see)` |
| `settings` | No | The `SettingsID` raw values the topic documents |
| `controls` | No | Camera controls, Q tiles, drive modes, Siri actions and watch statuses it documents, by their stable identifiers |
| `screens` | No | The screens whose "?" or Learn More opens it (5.3) |
| `platforms` | No | `iphone`, `ipad`, `watch`; all when absent |
| `needs` | No | A device capability (the names of `SettingsSearch.Availability`), when the feature is not on every device |
| `since` | Yes | The app version the topic first describes |
| `gate` | No | A gate of `gates.json` for the whole topic |
| `claims` | No | Claim numbers of the store's claim table that the topic's statements rest on, as `site/content/*.json` has them |
| `tests` | Yes | The tests that prove what the topic says, as `File/testName` or a test file; or a check script, `scripts/check-*.sh`, where a script is the proof (section 19) |

The body is a small, fixed subset of Markdown: paragraphs, `##` headings (each with a stable anchor, `## Choices {#choices}`), numbered steps, bullets, `**strong**`, notes (`> **Good to know.** …`), and five tokens:

| Token | Becomes | Why |
| --- | --- | --- |
| `{ui:Key}` | The English value of that key in the app's String Catalogs | An interface name is never retyped. A renamed button changes the manual with it; a removed one fails the build |
| `{fact:id}` | A value stated by the app's code, from `manual/facts.json` | A default, a number or a list of choices is never retyped (14.3) |
| `[text](topic:id#anchor)` | A link to another topic | Checked to exist |
| `[text](settings:settings.fastShutter)` | In the app, a button that opens that setting; on the site, the words of the path ("Settings › Camera › Fast Shutter") | One description of where a setting is: the app's own |
| `![alt](shot:name)` | A picture of `shots.json` with its alternative text and, on the line below, its caption | Section 11 |

A block between `::: gate name` and `:::` is a marked part (8.5). Raw HTML, tables, nested lists, images from anywhere else and links to other sites are not in the subset; a topic that needs to send a person to a web page names it in words and the site's version links it (the app opens no link by itself).

### 8.3 Statements that need a source

The manual explains how to use the app; it does not make new claims about it. A sentence about processing, tracking, the network, signing or what a file holds is written in one of two ways, and the build fails on a third:

- as `{ui:Key}` of a string in the Honesty catalog, so it is the sentence the owner already reviewed; or
- under a `claims:` entry of the header, with the claim's number from the store's claim table (the table `scripts/build-site.py` checks site content against).

The build has a list of words that mark such a sentence ("processing", "track", "network", "connection", "sign", "metadata", "location", "anonymous", "private") and fails when a topic uses one with neither form present. The list finds candidates; the owner's Honesty review decides the wording.

### 8.4 What the build writes

`scripts/build-manual.py` (new; its logic in `scripts/manual_tool.py`, standard library only) reads `manual/` and the String Catalogs and writes:

| Output | For | Committed |
| --- | --- | --- |
| `Sources/NopeUI/Resources/Manual/en.lproj/manual.json` | The app: groups, topics as blocks of text, entries, the help map, the search text | Yes |
| `Sources/NopeUI/Resources/Manual/images/*.heic` | The app's pictures (written at capture time, section 11) | Yes |
| `/help/…` pages, `index.json`, `*.md`, `llms.txt`, `llms-full.txt` in `_site/` | The site (section 10), written when `scripts/build-site.py` runs | No (built) |

The app's file is committed, like `docs/api`, so that building the app needs no Python and a pull request shows the text the app will carry.

**Other languages.** A language is a folder beside `en-US/` with the same file names. The build resolves `{ui:…}` from that language's catalog, so a translated topic always uses the translated interface's own names, and writes `<language>.lproj/manual.json`. A translation must have the same topics, headings, anchors, steps, tokens and pictures as English (checked); only the sentences differ. Until a folder exists the app shows English, as iOS does for any resource. Nothing here is built for 1.1.0 beyond not preventing it.

### 8.5 Gates

`manual/gates.json` lists each gate with one of three states and the issue or research step that decides it:

```json
{ "half-press": { "state": "pending", "decides": "R6, issue 130" } }
```

- **pending:** the topic or part is written and reviewed but is in no output: not in the app's file, not on the site, not in search, not in the A to Z.
- **shipped:** included. Set in the same pull request that merges the feature.
- **dropped:** the file or the part is deleted in the pull request that drops the feature; the state stays as a record until the release.

`scripts/check-manual.sh --release` fails while any gate is pending, so a release cannot go out with the question open. The coverage tests of section 14 catch the other direction: a topic left in for a feature that is not in the code names a setting or a control that does not exist, and fails.

### 8.6 The drift check

`scripts/check-manual.sh` (new, in `repo-checks` and in `scripts/run-all-tests.sh`; seconds, no build):

1. Builds the app's file again from `manual/` and compares it byte for byte with the committed file. A difference fails with "run scripts/build-manual.py".
2. Validates every topic: the header's keys, the body's subset, every token resolved, every link and anchor found, every picture in `shots.json` with a file and alternative text, the summary's length, the topic's length and step count.
3. Checks the structure: every topic in exactly one group, every `screens:` identifier claimed once, every A to Z entry unique, no `id` or anchor of `manual/released-ids.txt` missing (an identifier that shipped never changes; a topic that is removed keeps a line there and a stub on the site, 10.2).
4. Checks each `tests:` entry names a test that exists in the repository.
5. With `--site DIR` (run by `scripts/check-site.sh`): every topic of the app's file has a page on the site and the reverse, and each page's text hash, carried in a `meta name="manual-hash"` element, equals the hash in the app's file. The app and the site are built by the same function from the same parse, so this fails only if one of them was built from different source; that is the drift it is there to find.
6. `scripts/test-check-manual.sh` tests the check itself with small fixture manuals: one passing, and one failing for each rule.

## 9. The app's pages

Figures: `app-home.html`, `app-topic.html`, `app-search.html`, `app-entry.html`.

- **Structure.** New files only, apart from the lines of section 6: `NopeCore/Manual.swift` (the model, decoded from the bundled file), `ManualSearch.swift`, `ManualTopicID.swift`; `NopeUI/ManualHomeView.swift`, `ManualGroupView.swift`, `ManualTopicView.swift`, `ManualIndexView.swift` (A to Z), `ManualSearchResults.swift`, `ManualFigure.swift`, `HelpLink.swift` (the "?" and Learn More), `ManualText.swift` (the reader's own strings, in the String Catalog with translator comments).
- **Drawing.** `NopeList` and the Settings row styles, so a topic looks like a Settings page: the title as the navigation title, the summary in the secondary color, headings as section headers, steps as rows with their number, a note as a row with the info symbol, pictures as rows. System fonts with Dynamic Type; colors from the tokens only; no custom drawing.
- **A topic's foot.** Related (links to topics), a button that opens each setting the topic has ("Open Formats in Settings"; section 20.1), and for a topic whose `needs` this device lacks, a first row: "This iPhone doesn't have this feature." (the topic stays readable; the A to Z marks such entries the same way, and search lists them last).
- **No feedback control.** "Was this helpful?" would need somewhere to send the answer. The topic "Report a problem or ask a question" is the way.
- **Copying text.** Text selection is not turned on in 1.1.0 (decision M7). The same text is on the site; issue 135 is reducing what the app puts on the clipboard, and this design adds nothing to that question.
- **State.** Help remembers nothing between launches: no last topic, no history, no bookmarks. While the app runs, going back to Help from Settings returns to the page that was open, as the Settings stack does.
- **The Lock Screen camera** has no Settings and so no Help. The watch app has none (decision M8).
- **Strings.** The reader's own strings (the 30 of section 20.2) go through `Localizable.xcstrings` at integration, with comments, the pseudo-language and right-to-left tests.

## 10. The site's pages

Figures: `site-home.html`, `site-topic.html` (each a page that reflows; `index.html` shows both at phone and desktop width).

The manual's pages are pages of nope.photivra.com and keep every rule of [nope-site.md](nope-site.md), section 2: no cookies, no analytics, no JavaScript, no request to another site, the Content-Security-Policy of every page, the site's tokens, Inter, one breakpoint. This section says what is added and which check proves each point. "Existing" names a check `scripts/site_checks.py` or `scripts/check-site.sh` already runs on every built page, which the manual's pages get by being pages; "new" is added by group MS.

### 10.1 Pages and addresses

| Address | Page | In the sitemap |
| --- | --- | --- |
| `/help/` | Help home: every group with every topic and its summary | Yes |
| `/help/<id>/` | One topic | Yes |
| `/help/a-z/` | The A to Z | Yes |
| `/help/all/` | Every topic on one page, for the browser's Find and for printing | No (`noindex, follow`; its content is the topic pages') |
| `/help/index.json` | The machine-readable topic index (10.6) | – |
| `/help/<id>/index.md` | The topic as Markdown (10.6) | – |
| `/llms.txt`, `/llms-full.txt` | The site's guide for software agents (10.6) | – |

A topic's address is its `id`, lowercase words with hyphens, with a trailing slash, and is its one canonical address. It never changes (8.6). A topic that is removed leaves a page at its address with one sentence and a link to its replacement, marked `noindex`.

Each page says which version it describes: "This page describes version 1.1.0. Help in the app describes the version you have."

### 10.2 Search engines

| Point | Design | Check |
| --- | --- | --- |
| Title | `<Topic title> · Photivra Nope Camera Help`, unique | Existing: a title on every page, no two the same. **New:** at most 90 characters under `/help/` (section 20.6) |
| Meta description | The topic's summary (one sentence, at most 150 characters), unique | Existing: present. **New:** no two the same; length 70 to 160, the same range as the rest of the site (section 20.6) |
| Canonical | `https://nope.photivra.com/help/<id>/` | Existing |
| Headings | One `h1` (the title); the topic's `##` headings are `h2`; "Related" is an `h2`; no level skipped | Existing: exactly one `h1`. **New:** no skipped level, no empty heading |
| Internal links | Breadcrumbs (Help › group › topic); Related topics (at least two per topic); previous and next in the group; every topic linked from the home page and the A to Z | Existing: every internal link resolves. **New:** every topic page has at least two links in from other topics, and no page is more than two links from `/help/` |
| Sitemap | Every page of 10.1 marked Yes, `lastmod` the release date | Existing rule, with the expected list now read from the built manual |
| Open Graph | `og:type` `article`, title, description, address, the site's one social image, locale | Existing: each present |
| Structured data (JSON-LD, the one `script` type the site allows) | `BreadcrumbList` on every help page. `HowTo` on a task topic: its name, its steps in order with each step's text, and a step's image only when that step has a picture on the page. `TechArticle` on reference, concept and problem topics: headline, description, `dateModified`, `inLanguage`, and `about` the app. Nothing else | Existing: parses; no ratings, reviews or awards. **New:** the type matches the topic's kind; a `HowTo` has exactly the page's steps, word for word; every address in it is a page that was built |
| What is left out | `FAQPage` (topics are not questions and answers; the support page's questions are unchanged), ratings, `SoftwareApplication` repeated from the landing page | New: only the three types above appear under `/help/` |

### 10.3 Accessibility

WCAG 2.2 AA, as the rest of the site ([nope-site.md](nope-site.md), section 9).

| Point | Design | Check |
| --- | --- | --- |
| Landmarks | The site's `header`, `nav`, `main`, `footer`; breadcrumbs in `nav aria-label="Breadcrumb"`; the list of topics in `nav aria-label="Help topics"`; a skip link first | Existing: axe on every page at two widths. **New:** the browser checks' page list is read from the build, so every help page is run |
| Steps | An `ol`; a step's picture inside its `li` | New: a task topic has an `ol` |
| Pictures | `figure` with `figcaption`; `alt` says what the picture shows, never "screenshot"; written once in the source for the app and the site | New, in `check-manual.sh`: every picture has alternative text of 20 to 250 characters, different from its caption |
| Keyboard | Every link reachable in reading order; the focus outline is the site's `focus` token; no control needs a pointer | Existing: axe. The A to Z's letter links are ordinary links |
| Contrast | The site's tokens only, which are checked against the app's | Existing: `tokens`, axe |
| Text size and zoom | `rem` sizes; one column under 48rem; no sideways scrolling at 320 CSS pixels wide or at 200% text | Existing: the browser checks' sideways-scrolling rule at each width |
| Motion | None: no animation or transition, so there is nothing to reduce | Existing: `promises` |
| Finding | 10.5 | |

### 10.4 Performance

| Item | Budget (compressed as served) | Check |
| --- | --- | --- |
| HTML, a topic page | 12 KB (the site's existing page budget) | Existing |
| HTML, `/help/` and `/help/a-z/` | 16 KB each (decision M12) | **New** entry in `BUDGETS` |
| HTML, `/help/all/` | 70 KB (the one long page; not in the sitemap) | New |
| CSS | The site's one file stays within its 10 KB | Existing. The budget is not raised by this design |
| Fonts | The site's two files; the manual's characters are added to `site/assets/fonts/charset.txt` only if a topic uses one that is missing | Existing: `font_characters` |
| A picture, the size a phone loads | 45 KB | New |
| A topic page, everything | 200 KB | New |
| A topic page, first view (HTML, CSS, fonts, icon; the first picture only if it is above the fold on a phone) | 110 KB | New |
| JavaScript | 0 | Existing |
| Requests to other hosts | 0 | Existing |

- **Static HTML.** Every page is written whole by the build; nothing is assembled in the browser.
- **Pictures.** Each as AVIF and WebP with a PNG fallback in a `picture` element, in two widths with `srcset` and `sizes`, `width` and `height` set, `loading="lazy"` and `decoding="async"` except a picture in the first step, written by the site's existing image tool (`site/tools/render-images.mjs`) from `manual/shots/`, with no metadata. Existing check: `lazy`, sizes present. New: every `img` under `/help/` has `width`, `height` and non-empty `alt`.
- **Lighthouse.** The existing run (mobile, median of three) gains three pages: `/help/`, one task topic with pictures and `/help/a-z/`. Not every topic: they share one template.

### 10.5 Finding a topic on the site, with no script

The site has no JavaScript, and says so on its landing page and in the privacy policy. So the site's "search" is made of things that work in every browser and for every agent:

1. `/help/` lists every topic under its group with its one-line summary: one page, about 80 lines, that the browser's Find searches.
2. `/help/a-z/` lists every entry, with letter links at the top.
3. `/help/all/` holds every topic's full text for Find in page.
4. Each topic's title and description are written for the words people search with (10.2), so a web search for a feature finds its page.

A text field that filters the list as a person types needs a script. The owner decided on 2026-11-28 that the site has no such script in 1.1.0 (decision M2): the site's "no JavaScript" statement stays true, and the pages are drawn without one.

### 10.6 Software agents

| Point | Design | Check |
| --- | --- | --- |
| Clean HTML | Semantic elements only; all content in the HTML as served; no content behind a script or a control | Existing: `promises`. New: the text of each page equals the text of its topic (the hash of 8.6) |
| A topic index | `/help/index.json`: the app version, the release date, and for each topic its `id`, title, summary, kind, group, keywords, the page's address, the Markdown address and the text hash | New: it parses, lists exactly the built topics, and every address in it exists |
| Markdown | `/help/<id>/index.md`: the topic with its tokens resolved, plain Markdown, linked from the page with `link rel="alternate" type="text/markdown"` | New: one for each topic, same hash |
| `llms.txt` | `/llms.txt` on the site (the site now has enough pages to need one): the app in one paragraph, then the pages, the help home, `index.json` and every topic's Markdown address with its summary (how this fits the home page's check of the same file: section 20.6). `/llms-full.txt`: every topic's Markdown in one file | New: both exist, every link resolves, `llms-full.txt` holds every topic once |
| The repository's `llms.txt` | Gains `manual/` (the source), this design and `/help/` | Existing: `scripts/check-repo.sh` checks its links |
| Stable anchors | Every heading has an `id` from the source's `{#anchor}`; the A to Z entries have ids; none changes after release | New: `manual/released-ids.txt` (8.6) |
| `robots.txt` | Unchanged: everything allowed | Existing |

### 10.7 How it fits the build

- New `scripts/site_manual.py` holds the manual's pages; `scripts/build-site.py` gains one import, one call and the "Help" navigation item. New templates `site/templates/help-home.html`, `help-topic.html`, `help-index.html`, `help-all.html`; new content file `site/content/help.json` for the site-only sentences (the version line, the Find hint), with `claims` as the other content files have.
- `scripts/site_checks.py`: `PUBLIC` (the list of expected pages) is read from the built manual in place of a fixed list; the new rules above are a new group, `manual`, beside `promises`, `links`, `search`, `truth` and `size`; `scripts/test_check_site.py` gains a case for each.
- `site/checks/browser-checks.mjs` and `lighthouse.mjs` read their page lists as described in 10.3 and 10.4.
- The `pages.yml` workflow needs no change: it already builds and checks the whole site on a pull request that touches `site/**`. Its path filter gains `manual/**` and `scripts/site_manual.py` (new).

## 11. Pictures

### 11.1 Which topics get one

A picture is there when seeing the screen is quicker than reading where something is: where a control is on the camera, what a state looks like (the Processed marker, a warning, Night Mode), and the one step of a task a person is most likely to miss. A reference topic about a switch has none. Estimate for 1.1.0: **44 pictures on 30 topics** (38 from the iPhone, 6 from the watch), at most three on one topic.

Each picture shows its point plainly and large: it is cropped to the part of the screen the step is about (a row, the lens row with the button, a sheet), never a whole screen where a row would do. Nothing is drawn onto a picture: no arrows, rings or labels. The step's words and the caption do that work.

### 11.2 How they are captured

- **A test takes them.** New `App/NopeAppUITests/ManualShotsUITests.swift` (and `ManualShotsWatchUITests.swift` in the watch tests): one test per picture of `manual/shots.json`. The test launches the app with the simulated camera and the launch arguments that set the state, goes to the screen the way the topic's steps say, **asserts that each control the topic names is there** by its accessibility identifier, and attaches the screenshot.
- **Same picture every time.** One iPhone Simulator and one watch Simulator, named in `shots.json`; English; the default text size; the dark appearance; the Standard theme; the status bar set to a fixed time and full battery; the simulated viewfinder showing a still (`-NopeSimulatedViewfinderImage`, the argument the store screenshots use), a photo of the project's own recorded in `THIRD_PARTY.md`, the same one as the store's set.
- **A script files them.** New `scripts/capture-manual-shots.sh` runs those tests, exports the attachments from the result bundle, crops each to the element or region `shots.json` names, removes all metadata, and writes two things: the lossless PNG to `manual/shots/`, and the app's copy to `Sources/NopeUI/Resources/Manual/images/` as HEIC at 780 pixels wide (two pixels per point of the widest phone column) with the system encoder (`sips`; no encoder is added to the project or the app). It records each file's SHA-256 and the app version in `manual/shots/manifest.json`.
- **When.** The tests run in the normal UI test shards, so every CI run proves every pictured screen is still reached the way the manual says and still has the controls it names. The script is run once, at integration, on the maintainer's Mac when it is idle (plan 5.6, step 1, where the design screens are redrawn), and the changed pictures are looked at in the pull request.

### 11.3 The checks

The list of pictures, and how "plainly and large" is checked, are in section 20.5. `scripts/check-manual.sh`: every `shot:` in a topic is in `shots.json` and has both files; each file's hash equals the manifest's (so the app's copy was made from the committed capture); every file in the two folders is used; each app picture is within its size limit; with `--release`, every picture was captured for the version being released.

### 11.4 In Night Mode and the themes

The pictures are drawn inside the reader, so Night Mode's red multiply covers them like everything else: a picture is shown in red on black and no white light reaches the screen (figures, the two night panels). They are excluded from Smart Invert, as the viewfinder and photos are. Under another theme the pictures still show the Standard theme; the Appearance topic says so in one sentence.

## 12. Accessibility in the app

| Point | Design |
| --- | --- |
| VoiceOver | The title and each heading are headers, so the rotor moves between them. A step reads as "Step 2 of 5" and its text. A picture is one element with its alternative text; its caption is not read twice. Search results read the title, then the group, then the line. The "?" reads "Help: Fast Shutter, button" |
| Announcements | Search announces the number of results after typing stops ("4 results"). Settings search has no announcement of its own, so this one is Help's (section 20.3) |
| Larger Text | Everything is rows of a list, so it reflows to the largest accessibility size with nothing cut: a step's number moves above its text, a result's group moves under its title (figures, the "largest" panels). A picture keeps the full width and can be opened full screen and zoomed |
| Voice Control, Switch Control, keyboard | Every row is a standard button or link named by its visible text. The A to Z's index is the system's |
| Right to left | The list mirrors. Step numbers follow the language. Pictures are not mirrored (they show the interface as captured). The A to Z sorts by the language's own order |
| Night Mode | Red on black through the existing style, with the Night Mode search field; nothing in Help has a color of its own. Unaffected by themes, as everywhere |
| Themes (#138) | Tokens only; the lint rule of group T1 applies |
| Contrast, color | Matches are marked by weight, not color; a note has a symbol and the word; no status uses color alone |
| Motion | No animation of its own |
| Cognitive | One idea per topic, short sentences, the same shape for every topic of a kind, the interface's own words |
| Tests | Audits (`performAccessibilityAudit()`) on the home page, a group, the A to Z, search results, no results and three topics (a task with pictures, a reference, a problem), each in light, dark and Night Mode, at the default and the largest text size, right to left, on iPhone and iPad. Not every topic is audited in the interface: all topics are drawn by the same views, and a unit test draws every topic's blocks to confirm each has a view |

## 13. Size

Nothing was measured; these are estimates to be replaced by measurements when the pictures exist.

| Part | Estimate | How | Budget |
| --- | --- | --- | --- |
| Text: `manual.json` | 80 topics × about 165 words ≈ 13,000 words ≈ 80 KB of text, about 150 KB with structure, entries and search text | Counted from the four drafts of section 15 | **250 KB** in the bundle, for each language |
| Pictures | 44 × about 30 KB ≈ 1.3 MB | The interface is mostly flat black with text, which HEIC holds well at 780 pixels wide; a guess until captured | **2.0 MB** in all, **60 KB** each, at most **50** pictures |
| Code | Small | Not counted | – |
| **Total added to the installed app** | **About 1.5 MB** | | **2.25 MB** for English |

- Each further language adds its text (at most 250 KB) and shares the pictures. Pictures in another language's interface would add up to 2 MB each; that is a decision for the release that adds the language.
- `scripts/check-manual.sh` fails over any of the four limits. The limits are the owner's: a pull request does not raise one. The 2.25 MB budget is decided (M11) and is confirmed, or brought back to the owner, once the first ten pictures are captured and measured.
- The repository grows by the lossless captures, about 44 × 100 KB ≈ 4.5 MB for a release's set (the design folder's PNG files are 15.1 MB today).
- If the pictures do not fit: crop tighter, then lower the HEIC quality for pictures without fine text, then drop the pictures that add least. The text is never the part to cut.

## 14. Keeping a topic true

A topic can go wrong in five ways. Each has a check that fails without anyone remembering to look.

| What could go wrong | What catches it |
| --- | --- |
| **A name changed.** A button, row or message was renamed | The topic holds `{ui:Key}`, not the word. A changed value changes the manual at the next build, and the drift check (8.6) fails until the app's file is rebuilt. A removed key fails the build |
| **A feature or setting was added with no topic** | `ManualCoverageTests` (new unit tests): every `SettingsID` that search lists, every `CameraPointer`, every drive mode, every Q tile, every Pro Tools row, every App Intent and every watch status is named by exactly one topic's `settings:` or `controls:` and has an A to Z entry. A new setting fails the test until a topic names it |
| **A feature or setting was removed but its topic stayed** | The same tests, the other way: a topic names an identifier that no longer exists. Burst Limit (#180) is the first case |
| **A number, default or list of choices changed** | 14.3 |
| **The steps no longer work** | The picture tests (11.2) follow the steps and assert each named control. For a task with no picture, the topic's `tests:` entry names the UI test that covers the flow, and the check confirms it exists |
| **The screen looks different** | Pictures are captured again at every release; `--release` fails on a picture from an earlier version |
| **A gated feature did not ship** | 8.5 |
| **The app and the site differ** | 8.6 |

### 14.1 One rule for contributors

AGENTS.md, "Documentation", gains one paragraph (written by group MT): a pull request that changes what a person sees or does changes the topic in the same pull request, and a new setting or control comes with its topic or an A to Z entry. The coverage tests enforce the second half; the first half is a review point, helped by 14.2.

### 14.2 Which topic a change touches

`scripts/check-manual.sh --touched <base>` prints, for a diff, the topics whose `tests:`, `settings:` or `{ui:…}` keys are touched by it. It never fails; it is a list for the author and the reviewer, and the release's code review (plan 5.6, step 4) runs it for everything since the last release.

### 14.3 Facts

A value the code decides is written as `{fact:id}`. `manual/facts.json` holds each fact's English text, and one unit test file, `ManualFactsTests`, has one case per fact that reads the value from the code and compares:

| Fact | Text | Compared with |
| --- | --- | --- |
| `selfTimer.delays` | 3 or 10 seconds | `SelfTimerDelay.allCases` |
| `fastShutter.choices` | Standard, Freeze Motion (1/500 s), Freeze Fast Motion (1/1000 s) | `FastShutter.allCases` and their strings |
| `signing.default` | off | A new `NopeSettings()`'s value |
| `keepScreenOn.limit` | 30 minutes | The constant in `KeepScreenOn` |

The test also fails when `facts.json` has a fact with no case, or a case has no fact, so the list cannot fall behind. About 40 facts for 1.1.0. A fact that differs by device is not a fact of this kind: the topic says "where the device allows" and the app's own screen shows the value.

### 14.4 What stays a person's job

Whether a topic is clear, and whether a sentence promises more than is true. The owner's Honesty review reads every topic before release (plan 5.6, step 2), on the site's preview build, where the whole manual is one page (`/help/all/`).

## 15. Draft topics

Four drafts to set the voice: plain, factual, short, U.S. English, the interface's own words in the interface's capitals, "you" for the reader, no exclamation, no selling. They are drafts until the Honesty review, and each fact in them is checked against its source when the topic is written; the tokens are shown as they would be in the source.

### 15.1 A task topic: Shoot RAW

```markdown
---
id: shoot-raw
title: Shoot RAW
summary: Save each photo as a single-frame RAW file (DNG), and see when a lens can't.
kind: task
keywords: raw, dng, digital negative, bayer, unprocessed, proraw, format, file type
index: RAW; DNG (see); Formats; Format, of the next photo
settings: settings.formats
screens: settings.formats, sheet.formats
since: 1.0.0
claims: C1, C2
tests: CaptureSettingsTests, CaptureSettingsUITests, PhotoSaverTests
---

RAW is on from the start. On a lens that can save it, each photo is one RAW file (DNG)
from a single exposure. You don't need to set anything up; this topic shows how to check.

## Check the format of the next photo {#check}

1. Look at the top of the camera. The status line names the format of the next photo,
   such as **{ui:RAW}**.

   ![The top of the camera. The status line reads RAW.](shot:camera-format-status)
   The format is at the top of the camera.

2. Tap the format. **{ui:Formats}** opens.
3. Make sure **{ui:RAW}** is on. Tap **{ui:Done}**.

## If a lens says Processed {#processed}

Some lenses can't save unprocessed RAW. On one of those, the camera shows
**{ui:Processed}** before you shoot, saves the photo in another format, and labels it.
To shoot RAW, switch to a lens that doesn't show it.
See [When a lens says Processed](topic:processed-marker).

## Good to know {#notes}

- A RAW file holds the sensor's data, not a finished picture. The app you open it in
  decides how it looks.
- RAW files are large. A photo is about {fact:raw.typicalSize}.
- To get a picture you can send right away, also
  [save a HEIF or JPEG copy](topic:save-copies).
- {ui:Honesty.neverProRAW}
```

To settle when it is written: whether a typical RAW size is something the code can state (if not, the bullet goes), and the exact key of the Honesty sentence about ProRAW and merged frames.

### 15.2 A setting reference: Fast Shutter

```markdown
---
id: fast-shutter
title: Fast Shutter
summary: Ask full auto for a faster shutter to freeze motion. Used only while Manual Controls are off.
kind: reference
keywords: blur, motion, freeze, action, sports, kids, pets, shutter speed, 1/500, 1/1000
index: Fast Shutter; Freeze Motion; Freeze Fast Motion; Blur, avoiding (see)
settings: settings.fastShutter
controls: q.fastShutter
screens: settings.fastShutter
since: 1.0.0
tests: SettingScopeTests, FastShutterScopeUITests
---

Fast Shutter tells the camera to prefer a faster shutter when it sets the exposure
for you, so that moving subjects are less blurred.

## Where it is {#where}

- In Q: tap **Q**, then **{ui:Fast Shutter}**.
- In [Settings](settings:settings.fastShutter).

## Choices {#choices}

- **{ui:Standard}** (the default). The camera chooses the shutter speed.
- **{ui:Freeze Motion}**. The camera aims for 1/500 of a second or faster.
- **{ui:Freeze Fast Motion}**. The camera aims for 1/1000 of a second or faster.

## Good to know {#notes}

- {ui:Used only while Manual Controls are off.} With Manual Controls on, you set the
  shutter speed yourself, and Q doesn't show Fast Shutter.
- A faster shutter lets in less light. In dim light the camera raises the ISO to make
  up for it, and the photo has more noise.
- While a choice other than Standard is on, the status line shows it. Tap it there to
  go back to Standard.
```

To settle when it is written: the three choices come from `{fact:fastShutter.choices}` rather than typed numbers, and "aims for … or faster" is checked against `AutoControlsTests`.

### 15.3 A watch topic: Take a photo from your Apple Watch

```markdown
---
id: watch-remote
title: Take a photo from your Apple Watch
summary: Use your watch as a remote shutter for the camera on your iPhone, with a delay if you want one.
kind: task
keywords: watch, remote, shutter, trigger, tripod, group photo, delay, timer
index: Apple Watch; Remote shutter; Delay, on Apple Watch; Take Photo, on Apple Watch
controls: watch.takePhoto, watch.delay, watch.lastResult
platforms: watch, iphone
since: 1.0.0
tests: WatchTests, NopeWatchUITests, WatchScreensUITests
---

The watch app is a remote shutter. It takes no photos itself: the photo is taken by
the camera on your iPhone and saved there.

## Before you start {#before}

- Open the camera on your iPhone. The watch can take a photo only while the camera
  is showing.
- Keep the iPhone unlocked and near your watch.

## Take a photo {#take}

1. Open the app on your watch. Wait for **{ui:watch:Camera ready}**.

   ![The watch app. The status reads Camera ready, above the Take Photo button.](shot:watch-ready)
   The watch when the camera is ready.

2. Tap **{ui:watch:Take Photo}**.
3. Look at the mark at the bottom of the watch's screen. It shows whether the photo
   was saved. Tap it to see more.

## Use a delay {#delay}

1. Tap **{ui:watch:Delay}** and choose a time.
2. Tap **{ui:watch:Take Photo}**. The iPhone counts down and takes the photo.
3. To stop the countdown, tap **{ui:watch:Cancel Timer}**.

## Good to know {#notes}

- The watch has no picture of what the camera sees. Frame the photo on the iPhone
  first.
- If the watch says it can't reach your phone, see
  [When the watch can't reach the camera](topic:watch-status).
- When the iPhone's camera is in Burst, the button is Start Burst. See
  [Start a burst from your Apple Watch](topic:watch-burst).
```

Step 3 and the status words follow the watch design of issue 171, which waits for decision 56; the topic is finished after group V is merged.

### 15.4 A topic behind a gate: Half-Press

```markdown
---
id: half-press
title: Half-Press
summary: A light press of the Camera Control locks focus, or focus and exposure, until you let go.
kind: reference
keywords: half press, light press, camera control, focus lock, af lock, ae lock, recompose
index: Half-Press; Camera Control, light press; Focus lock, with a light press
settings: settings.halfPress
screens: settings.halfPress
needs: cameraControl
since: 1.1.0
gate: half-press
tests: HalfPressTests, HalfPressUITests
---

With Half-Press on, pressing the Camera Control lightly locks focus where it is,
as a half-press does on many cameras. Press all the way to take the photo.
Let go to unlock.

## Turn it on {#on}

1. Open [Settings](settings:settings.halfPress).
2. Choose **{ui:Focus and Exposure}** or **{ui:Focus}**.

It is {fact:halfPress.default} until you turn it on.

## Use it {#use}

1. Point the camera at what should be sharp.
2. Press the Camera Control lightly and keep it there. The camera shows the lock.
3. Move the camera to frame the photo.
4. Press all the way.

## Good to know {#notes}

- If you have already locked focus on the screen, or Manual Controls are on, a light
  press changes nothing.
- The lock ends when you let go. It never stays on by itself.
- This iPhone needs a Camera Control. On one without it, the setting is shown as
  not available.
```

**Gate.** `half-press` is `pending` in `gates.json`: research step R6 decides whether an app receives the light press at all. Until issue 130 is merged the topic is in no output. If R6 is a no-go, the file is deleted with the setting. Every sentence above is from the plan's draft behavior (plan 3.8) and is rewritten from the built feature.

## 16. Figures

In [`manual-1.1/`](manual-1.1/index.html). Self-contained HTML with inline CSS and SVG, no scripts and no outside requests; pictures inside them are drawn placeholders, not captures. The app figures use the system font; the site figures embed the Inter subset the other site figures use.

| File | Shows |
| --- | --- |
| `index.html` | The entry page: every figure, and the two site pages at phone and desktop width |
| `app-home.html` | Help home: search, Start here, the task groups, A to Z. Four panels: default, largest text, Night Mode, Night Mode at the largest text |
| `app-topic.html` | A task topic (Shoot RAW) with steps, a picture, notes, Related and Open in Settings. The same four panels |
| `app-search.html` | Search results for "raw": topics with the matching line, then settings. The same four panels |
| `app-entry.html` | The Fast Shutter page with its "?" and the Fast Shutter row with Learn More, in the four panels; and Settings › More with the Help row |
| `app-states.html` | The pages and states the others do not show (section 20.1): a group page, the A to Z, no result, a topic for a feature the device lacks, a picture that can't be shown and a picture opened, a topic opened from a "?" on a sheet, Help topics in Settings search, and the file that can't be read |
| `site-home.html` | `/help/`: the groups with every topic, the A to Z link, the Find hint. Reflows from phone to desktop |
| `site-topic.html` | `/help/shoot-raw/`: breadcrumbs, steps, a picture, Related, previous and next. Reflows |

The figures are not added to the screen counts; they are folded into `settings.html` and `nope-site.html` when the manual is built (plan 5.6, step 1).

## 17. What is unverified

- **Nothing was built, run or measured.** Sizes in section 13 are estimates. Search speed (4.3) is an assumption with its check.
- **Names of tests** for 1.1.0 features are the plan's and may differ when built. Names of existing tests were read from the file list of branch `plan-1.1.0`, which holds the code of `n100-H`, not of the released 1.0.0.
- **The feature list** was read from the design documents, the store description, `SettingsSearch.swift` and the plan, not by using the app. The first step of writing (group MW) is an inventory against the released code, and the coverage tests are the proof that it is complete.
- **Draft wording** (section 15) is a draft. Statements in it about how the camera behaves ("aims for 1/500 of a second or faster", "raises the ISO") are to be confirmed from the tests named, or cut.
- **`sips` writes HEIC** on the maintainer's Mac: to confirm when the script is written. If it does not hold the quality needed, the app's pictures are PNG and the picture budget is revisited with the owner.
- **A "?" in a navigation bar beside an existing trailing button** (Done on a sheet) is to be checked at the largest text size on the smallest iPhone. If the two do not fit, the "?" moves to the foot of the page as a "Help with this page" row.
- **`HowTo` structured data** is valid schema.org; whether a search engine shows anything for it is not something the design depends on.

## 18. Decisions (owner, 2026-11-28)

The owner answered all sixteen questions on 2026-11-28, each as recommended. They are fixed; the options that were not chosen are kept for the record.

| # | Question | Decided | Options considered | Reason | Was blocking |
| --- | --- | --- | --- | --- | --- |
| M1 | What is the manual called in the interface and on the site? | **Help**, at `/help/`. Documents may still say "the manual" | (a) **Help**, at `/help/`; (b) Manual, at `/manual/`; (c) User Guide | "Manual" already means Manual Controls in the app and in Settings search; "Guide" is the quick tour. "Help" is the word the system uses and is short in every language. Documents may still say "the manual" | MA, MS |
| M2 | Site search: allow one small script of the site's own to filter the topic list as you type? | **No script on the site in 1.1.0.** The home list, the A to Z and the one-page version, with the browser's Find | (a) No script: the home list, the A to Z and the all-on-one-page, with the browser's Find; (b) one self-hosted script under 6 KB, the list working the same without it, the Content-Security-Policy and the "no JavaScript" sentences on the landing page and in the privacy policy changed to match | The site states "no JavaScript" as a promise in two reviewed places; (b) changes a published statement for a convenience the three pages mostly give. Revisit with reader feedback | MS |
| M3 | Does Help search also list matching settings (4.1)? | **Yes:** Help search lists matching settings in a second section | (a) Yes, in a second section; (b) topics only | A person searching "location" most often wants the switch | MA |
| M4 | Does Settings search list Help topics (6.1, row 4)? | **Yes:** Settings search lists up to three Help topics, last | (a) Yes, up to three, last; (b) no | One field finds everything; the existing results keep their place | ML |
| M5 | Learn More on single settings, as well as "?" on pages (5.1)? | **Both** "?" on pages and Learn More on settings, at most three Learn More links on a page | (a) Both, by the rule of 5.1; (b) "?" on pages only | With at most three Learn More links on a page | ML |
| M6 | Pictures: iPhone and watch only, in the dark appearance and the Standard theme? | **One set:** iPhone and watch only, the dark appearance, the Standard theme | (a) Yes; (b) also iPad pictures for the iPad topic; (c) light and dark sets | One set keeps the bundle within budget; the iPad topic is words | MP |
| M7 | Is text selection on in Help? | **Off** in 1.1.0 | (a) Off in 1.1.0; (b) on | Until issue 135's clipboard work is settled; the site has the same text | MA |
| M8 | Does the watch app carry any help? | **No Help on the watch.** Watch topics are in the iPhone's Help and on the site | (a) No: watch topics are in the iPhone's Help and on the site; (b) a short "How it works" sheet on the watch | The watch redesign (#171) puts the instruction for each state on the screen itself | – |
| M9 | A Help menu command with Command-? on iPad (6.1, row 7)? | **Yes, if `CameraCommands.swift` is free in its wave;** otherwise in 1.2.0 | (a) Yes; (b) not in 1.1.0 | If `CameraCommands.swift` is free in its wave (it is group W's in wave 2); otherwise 1.2.0 | ML |
| M10 | A Siri and Shortcuts action "Open Help"? | **Not in 1.1.0.** One issue is filed for later, covering Help and the guide | (a) Yes, through Assistant Access like every action; (b) no: the guide has none either; file one issue for both | It reads nothing and changes nothing, but it adds an intent, its phrases and its tests to a full release; AGENTS.md's rule is met by filing it | – |
| M11 | The size budget: 2.25 MB added to the installed app (250 KB text, 2.0 MB pictures, 60 KB each, 50 at most)? | **2.25 MB** (250 KB text, 2.0 MB pictures, 60 KB each, 50 at most), confirmed after the first ten pictures are measured | (a) As proposed; (b) a lower picture limit (1.0 MB, about 25 pictures); (c) text only in the app, pictures on the site only | Confirmed or changed once the first ten pictures are captured and measured | MP |
| M12 | A site page budget of 16 KB for `/help/` and `/help/a-z/`, and 70 KB for `/help/all/`? | **As proposed:** 16 KB for `/help/` and `/help/a-z/`, 70 KB for `/help/all/`. No existing budget is raised | (a) As proposed; (b) keep 12 KB and split the home page by group | These are new budgets for new pages; no existing budget is raised | MS |
| M13 | Is `/help/all/` (everything on one page) published? | **Published,** with `noindex` | (a) Yes, `noindex`; (b) no | It is the site's Find in page, the print version and the Honesty review's reading copy | MS |
| M14 | Does the manual ship complete or not at all? | **Complete:** all 80 topics, less dropped gates, or the release waits | (a) All 80 topics (less dropped gates) or the release waits; (b) ship with the 1.0.0 topics and the 1.1.0 topics that are ready, the rest as an A to Z entry that names the setting and its place | A to Z entries with no topic are what the coverage tests exist to prevent; the writing is not the longest group in any wave | MW |
| M15 | Who reads every topic before release? | **The owner reads every topic** for this first edition; later releases, changed topics only | (a) The owner's Honesty review covers the manual, about three to four hours for 13,000 words; (b) the owner reviews the claims-marked sentences only (8.3) and a sample | For 1.1.0, the first edition; (b) for later releases, where only changed topics are read | The release |
| M16 | Structured data on topic pages: `HowTo`, `TechArticle` and `BreadcrumbList` as in 10.2? | **All three:** `BreadcrumbList`, `HowTo` and `TechArticle` | (a) All three; (b) `BreadcrumbList` only | Each is what the page is; none makes a claim | MS |

## 19. Decisions after the first review of topics

Made by the design lead on 2026-11-28, after the review of group MW's first batch of topics (`docs/plans/notes-1.1/MW.md`). They correct or add to the sections named; none changes an owner decision of section 18.

**Corrections to section 7.**

- `warnings`: the camera has five warning chips, the builders of `CameraWarnings`: Not Signed, Storage (Low and Full), Battery Low, Light Unavailable and Location On. Heat is not a chip: it is one of the messages shown while the camera is paused (`SessionStatusView`), and the topic covers those messages under their own heading. The earlier line ("heat, low light, storage, the lens") was written from the design documents, not the code.
- `accessibility-settings`: the Accessibility page holds six information sections and no switches. The topic says what each section explains and links to the topics of the features it names.
- `buttons`: the code has nothing of its own for a headphone remote, so the topic has no headphone part for now and its title is "Buttons and a keyboard". The gate `headphone-remote` stays pending until device check 35 (issue 81) is done; it is then marked shipped, with a part added to the topic, or dropped.
- The gate `accessibility-pass` holds the topics `voiceover` and `voice-switch-keyboard` until the manual pass is recorded in `store/accessibility-status.json`, as section 7 already says in words.

**Tooling: group MT, now.**

| Change | Why |
| --- | --- |
| `q.` identifiers are read from every Swift file of `Sources/NopeUI`, not only `QuickControls.swift` | The tiles Grid, Level, Focus Peaking, Readout, Compare and Presets are declared in other files and could not be named by a topic or an A to Z entry |
| `tests:` accepts a check script, `scripts/check-*.sh`, that exists in the repository | For `no-connections` the proof is `scripts/check-no-networking.sh`, not a Swift test |

**Tooling: with group MA**, together with `ManualCoverageTests` (section 14), which needs the same lists from the code.

| Change | Until then |
| --- | --- |
| Namespaces for drive modes, App Intents (Siri and Shortcuts actions), warning chips, Pro Tools rows and the camera-access screens | Their A to Z entries carry no identifier |
| A checked list of interface names that are drawn in code and have no String Catalog key ("Q", "AE/AF", the lens labels such as "0.5×" and "1×"), so that a renamed one fails the build | They are written in bold, as words |
| Optional: `{ui:Key}` for a string with device variants, by naming the variant | The string is paraphrased, saying no more than the app's own sentence |

A string with a placeholder (a Siri phrase with the application's name, a sentence with a measured value) stays paraphrased in a topic, never stronger than the app's sentence. Where the sentence is a statement of section 8.3, the app's string is split instead, as below.

**For group K's wording sweep.**

- **Compare.** The sentence in the comparison view about the second photo (`ComparisonScreen.swift`) holds a measured delay, so a topic cannot quote it. It is split into two strings: the first keeps the delay; the second, with no placeholder, is "It may combine several frames, and it may differ from what other camera apps save." The topic `compare` then quotes the second with `{ui:…}`. Until then the topic's paraphrase stays and is read in the Honesty review. No claim is added to the store's claim table for it.
- **Astro.** The sentence at the head of Astro Settings (`AstroText.honesty`) says "single RAW frames" and "doesn't … process them". Astro saves each frame in the formats chosen, so with RAW off the saved files are developed copies. The string is to be corrected in the sweep, with the owner's Honesty review; the topic `astro` uses its own sentence until the corrected string can be quoted. The proposed sentence is string 255 of [release-1.1.md](release-1.1.md), section 35.1 (issue 197; the plan, 3.64); when it is built the topic quotes it with `{ui:…}`.

## 20. What the builders need (gap audit, 2026-11-29)

Added by the gap audit of the 1.1.0 design. It fills what a builder of groups MA, ML, MP and MS would otherwise have to invent, and records what is left for MT and MW. Where it differs from an earlier section, that section was corrected in place and says so. Nothing here changes an owner decision of section 18; the question it raised for the owner was answered on 2026-11-29 and is recorded in 20.10. Figure: [`manual-1.1/app-states.html`](manual-1.1/app-states.html).

### 20.1 The reader: every page and state (group MA)

| Page or state | What is drawn | Figure |
| --- | --- | --- |
| **Help home** | Section 3.1. "Start here" and the group names are the file's. The header over the task groups is string R4. The row "How to Use nope." has the second line R7 and opens the guide as Settings › More does | `app-home.html` |
| **A group** | Navigation title: the group's title, large; under it the group's second line in the secondary color; then one row for each topic in the group's order: the title and, under it, the summary. A topic whose `needs` this device lacks keeps its row, with R12 as a third line. A group with no topic in the output is not in the file and has no row on the home page | `app-states.html`, A |
| **A topic** | Section 9. One layout for the four kinds; a kind adds nothing of its own to the page. Blocks in the file's order: `heading` is a section header; `paragraph` a row; `steps` one row for each step, with its number in a circle; `bullets` one row for each; `note` a row with the `info.circle` symbol and its label in the semibold weight; `figure` a picture row (below). Then **Related** (R9), one row for each id of `related`; then one button for each `SettingsID` in the topic's `settings` that Settings shows on this device, at most three, in the header's order (R10); then, only when the topic was opened from a "?" or Learn More, the row R19 | `app-topic.html`; `app-states.html`, E |
| **A link inside a sentence** (a span with `topic`) | The words underlined in the text color; a tap pushes that topic at its `anchor`. A span with `setting` is the same and opens Settings at that row, as a result of Settings search does. A sentence with a link is one VoiceOver element whose links are in the rotor's Links, and each link is also a custom action named by its words | |
| **A topic opened at a heading** | The list scrolls so that the heading is the first row under the navigation bar, with no highlight. With Reduce Motion the page opens there without scrolling | |
| **A feature this device lacks** | The topic stays readable. Its first row is R11 with the `info.circle` symbol. The buttons R10 are left out for a setting Settings does not show on this device (`SettingsSearch.Availability.offers`). The A to Z and the group page add R12 to the entry; search lists such topics last | `app-states.html`, A and D |
| **A picture** | Full width of the row, at most its natural size (one point for each two pixels of the 780-pixel file), centered, on black, with corners of `NopeRadius.small`; the caption under it in the footnote style and the secondary color. A tap opens it over the page: black, the picture at the full width, pinch and double tap to zoom (1× to 4×), the caption under it, and Done. Night Mode's red covers both | `app-topic.html`; `app-states.html`, D |
| **A picture that can't be shown** (the file is missing or does not decode) | Its alternative text in its place, in the secondary color, inside a dashed outline with the `photo` symbol; the caption stays. No tap. `scripts/check-manual.sh` makes this state unreachable in a release; the view still draws it | `app-states.html`, D |
| **The A to Z** | Navigation title R5. The search field; then one section for each first letter (the system's sorting for the language; entries that start with a digit or a symbol under "#", last), each entry a row: the entry, and under it its place. The place is `SettingsSearch.place(of:)` for an entry whose `id` is a setting, `CameraPointer.Place` text for a camera control, the title of its topic otherwise, and R13 with the entry's target for a "see" entry. The section index on the trailing edge is the system's (`sectionIndexLabel`); it is left out at accessibility text sizes, where the system hides it, and in Night Mode if a check at build time shows the system draws it in a color the red filter does not reach (then the letter headers alone remain). A tap opens the topic at the entry's `anchor` | `app-states.html`, B |
| **Search, typing** | Section 4. Results replace the page's list under the field, on the home page and on the A to Z alike: the header R14, the topic rows, then the header "In Settings" (the existing string of Settings search) and the setting rows, drawn by the existing row of `SettingsSearchResults`. Searching starts at the first character that is not a space and follows each keystroke; nothing is shown for a search of spaces only | `app-search.html` |
| **Search, no result** | The app's own view, not the system's empty state, because two rows follow it: R16 with the search text, R17 under it, then the rows A to Z and, when the topic `get-help` is in the output, that topic by its title | `app-states.html`, C |
| **Help opened from "?" or Learn More over the camera** | Section 5.2: a sheet with the topic's title in the bar and Done. R19 as the last row pushes the Help home page inside the same sheet; from there the whole of Help is reachable, and Done closes the sheet | `app-states.html`, E |
| **The bundled file can't be read** | R20 and R21 in the place of the list, and the row "How to Use nope.". A "?" or Learn More whose topic can't be found is not drawn (20.4). `ManualTests` decodes the committed file, so this is not expected in a release | `app-states.html`, E |
| **Loading** | None. The file is decoded once, the first time Help, a "?" or Settings search needs it, and kept while the app runs. To confirm by measurement when built: decoding takes under 50 ms on the oldest supported iPhone; if not, it is decoded off the main actor when Settings opens, and a page that needs it earlier shows the system's `ProgressView` in the place of its list | |
| **iPad** | The same lists inside the Settings popover or sheet, at its width; the reading width is the list's. A topic opened from a "?" on a popover is a sheet over the window (5.2). With a hardware keyboard: Command-F puts the cursor in the search field; the arrow keys and Return move through rows as in Settings; Escape closes a sheet | |
| **Landscape, iPhone Duo** | The list reflows; a picture keeps its natural size and is centered. Nothing is laid out specially | |
| **Right to left** | The lists mirror; the step numbers stay Western digits unless the language's own digits are the system's choice; pictures and interface names quoted from the catalog are not mirrored; the section index moves to the other edge | `app-states.html`, B |
| **Largest text** | Section 12. The title wraps; nothing is truncated; a step's number goes above its text; the place line of an A to Z entry goes under the entry (it already is); the A to Z has no section index | The "largest" panels |
| **Night Mode** | Red on black through `NightModeStyle`; the search field is `NightSearchField` with its placeholder "Search" and the accessibility name R2, used as it is (`night-search-field.md`). The system keyboard is the system's and is not red, as in Settings search. Pictures are under the red filter. The full-screen picture's background is black | The night panels |
| **Themes (#138)** | `NopeColor` and `CameraStyle` tokens only; no color literal (`scripts/check-architecture.sh`, group T1's rule). Pictures keep the Standard theme (11.4) | |
| **Reduce Motion, Increase Contrast, Differentiate Without Color, Reduce Transparency** | Nothing in Help moves, uses color alone or is translucent. Links are underlined; a search match is semibold; the outline of the missing picture and of the Night Mode field follow Increase Contrast as the tokens do | |

State that is kept: the navigation path of Help while Settings stays open (section 9). The search text is cleared when Help's home page or the A to Z leaves the stack, when Settings closes and when Night Mode changes, as Settings search is.

### 20.2 The reader's strings (groups MA and ML)

Drafts for the Honesty review, written by the naming rule of release-1.1.md, section 24. They go in `Localizable.xcstrings` through `ManualText` (MA) and `HelpLink` (ML), each with a translator comment. H marks a string for the Honesty catalog. Titles, summaries, group names, entries, alternative text and captions are not here: they come from the manual's file.

| # | Where | Text | H |
| --- | --- | --- | --- |
| R1 | The Settings row, the About row, the home page's title, the header of the Help section in Settings search | Help | |
| R2 | The search field's prompt on the home page and the A to Z; the accessibility name of the Night Mode field | Search Help | |
| R3 | A page where "?" does not fit in the bar (20.4): the last row | Help with This Page | |
| R4 | Home, the header over the task groups | What do you want to do? | |
| R5 | Home, the A to Z row; the A to Z's title; the first row after no result | A to Z | |
| R6 | Home, the A to Z row's second line | Every feature and setting | |
| R7 | Home, the second line of the row How to Use nope. | The quick tour | |
| R8 | Home, the foot | Help is part of the app. It works without a connection. It describes version %@. | H |
| R9 | A topic, the header over the related topics | Related | |
| R10 | A topic, the button that opens a setting | Open %@ in Settings | |
| R11 | A topic, the first row when the device lacks the feature | This iPhone doesn't have this feature. · iPad: This iPad doesn't have this feature. | |
| R12 | A group page and the A to Z, the added line for such a topic or entry | Not on this iPhone · iPad: Not on this iPad | |
| R13 | The A to Z, the place line of a "see" entry | See %@ | |
| R14 | Search, the header over the topics | Help Topics | |
| R15 | Search, the announcement after typing stops | %lld results · one: 1 result · none: No results | |
| R16 | Search, no result | No Results for “%@” | |
| R17 | Search, no result, the line under it | Check the spelling, or look in the A to Z. | |
| R18 | A step, VoiceOver, before the step's text | Step %1$lld of %2$lld | |
| R19 | A topic opened from "?" or Learn More, the last row | All Help Topics | |
| R20 | The file can't be read | Help Couldn't Be Opened | |
| R21 | The file can't be read, the line under it | Update the app, or read the same topics at nope.photivra.com/help. | |
| R22 | A picture, VoiceOver hint | Shows the picture larger. | |
| R23 | The "?" on a page or sheet: accessibility label; the Settings list's "?" reads R1 alone | Help: %@ | |
| R24 | The "?": VoiceOver hint | Opens Help at this topic. | |
| R25 | Learn More, the visible words | Learn More | |
| R26 | Learn More, accessibility label, with the setting's title | Learn more about %@ | |
| R27 | The guide's last page, the link | More in Help | |
| R28 | Settings search, the last row of the Help section | Search Help for “%@” | |
| R29 | Settings search keywords of the Help row | manual, user guide, instructions, how to, help, questions | |
| R30 | The iPad menu command (decision M9), in the system's Help menu, Command-? | Photivra Nope Camera Help | |

- The existing strings "Done", "Search" (the Night Mode field's placeholder), "Cancel", "In Settings" and "How to Use nope." are used as they are.
- R8's version is the app's own (`CFBundleShortVersionString`): the file is built from the same commit. Its second sentence is a statement about the network, so it is an H string; it rests on claim C4.
- R11 and R12 use the catalog's device variation. No watch form: the watch has no Help (decision M8).
- R16 is in the capitals of the system's own empty search state, which Settings search shows beside it. Section 4.2 said "No results for"; it is corrected.
- VoiceOver for a result row is one element: the title, the group's title, the line. For a picture: the alternative text, the image trait and R22. For the "?": R23 or R1, the button trait and R24; its Voice Control name is "Help" (`accessibilityInputLabels`). Learn More: R26 with the link trait.
- R21 names an address in words. The app opens no link by itself, and the sentence is not a link.

### 20.3 Search: what section 4 leaves open (group MA)

- **When.** Each change of the text searches at once; the scan is the pure function `ManualSearch.results(for:in:availability:)` in `NopeCore`. The announcement R15 is posted 0.5 s after the last change, once for each result set, and not at all while the text is empty. Settings search posts no announcement of its own today (`ACCESSIBILITY.md`: the system's count); section 12 said "as Settings search does" and is corrected.
- **Order.** Section 4.2, then: topics whose `needs` the device lacks after all others; within one rank, the order of the groups and of the topics in them. A topic appears once, at its best rank.
- **The line under a result.** For a title, entry or keyword match: the summary. For a heading match: the heading. For a text match: the block that holds the first match (a paragraph, a step, a bullet or a note), cut at a word to at most 120 characters around the match, with "…" where it was cut. Matches are semibold in the title and in the line.
- **Where a result opens.** At the entry's anchor for an entry match; at the heading for a heading match; at the heading above the block for a text match; at the top otherwise.
- **The settings section** lists `SettingsSearch.results(for:availability:)`'s settings for the same text, not its camera pointers (the topics cover the camera's controls). The Help row itself is left out.
- **The count** in R15 is topics and settings together. The header R14 shows no count (the figure `app-search.html` shows one; the announcement carries it).
- **Leaves nothing behind (4.4):** the field sets `autocorrectionDisabled`, takes no part in Handoff or Spotlight, and its text is in no `@AppStorage`, `@SceneStorage` or log. Issue 135's guard tests gain the field's two places.
- **In Settings search (ML, decision M4):** after the settings, a section headed R1 with the first three topics of the same scan and the row R28, which opens Help's home page with the same text already searched. With no setting found but a topic found, the section is shown alone, and the system's empty state is not.

### 20.4 The help map, complete (group ML)

This table replaces the one in 5.3 where they differ. "Id" is the screen identifier a topic's `screens:` names. Identifiers in the namespaces `settings` and `sheet` exist today; the namespace `screen` is new and is a fixed list in code, `HelpScreen` in `NopeCore/ManualTopicID.swift` (MA), which the tool reads as it reads the others. A topic may serve several screens; a screen has one topic.

| Screen | Id | Form | Topic | Waits for |
| --- | --- | --- | --- | --- |
| Settings, the list | `settings` | ? | Help home | |
| Presets, the page and the sheet from Q | `settings.presets`, `sheet.presets` | ? | `presets` | |
| Formats, the page and the sheet on the camera | `settings.formats`, `sheet.formatDetails` | ? | `shoot-raw` | |
| Formats › Paired with RAW | `settings.formats.pairedWithRAW` | Learn More | `paired-with-raw` | |
| HEIF and JPEG Copies | `settings.copies` | ? | `copy-file-options` | |
| HEIF and JPEG Copies › Look | `settings.copies.look` | Learn More | `look` | |
| Photo Size | `settings.photoSize` | ? | `photo-size` | |
| Photos › Mirror Front Camera | `settings.mirrorFrontCamera` | Learn More | `mirror-front-camera` | |
| Details in Each Photo | `settings.details` | ? | `details-in-each-photo` | |
| Details in Each Photo › Location | `settings.details.location` | Learn More | `location` | |
| Details in Each Photo › Standard File Tags | `settings.details.standardFileTags` | Learn More | `standard-file-tags` | |
| Details in Each Photo › Neutral File Names | the row's `SettingsID`, added by group G | Learn More | `file-names` | #133 |
| Privacy › Sign Each Photo | `settings.signEachPhoto` | Learn More | `sign-each-photo` | |
| When Sharing, the page | the page's `SettingsID`, added by group G | ? | `share-a-copy` | #132 |
| Privacy › When Sharing, the row | the same | None (20.10): reached through the page's "?", search and the A to Z | `share-a-copy` | #132 |
| Assistant Access | `settings.assistantAccess` | ? | `assistant-access` | |
| Fast Shutter, the page | `settings.fastShutter` | ? | `fast-shutter` | |
| Camera › Fast Shutter, the row | `settings.fastShutter` | None (20.10): reached through the page's "?", search and the A to Z | `fast-shutter` | |
| Camera › Focus on Faces | `settings.focusOnFaces` | Learn More | `focus-on-faces` | |
| Camera › Pinch | `settings.pinch` | None (20.10): reached through the page's "?", search and the A to Z | `lenses` | |
| Camera › Half-Press | the row's `SettingsID`, added by group F | Learn More | `half-press` | #130, R6 |
| Camera › Shutter Sound | the row's `SettingsID`, added by group C | Learn More | `shutter-sound` | #128 |
| Shooting Modes | the page's `SettingsID`, added by group SE | ? | `shooting-modes` | #172 |
| Viewfinder Overlays | `settings.overlays` | ? | `viewfinder-overlays` | |
| Screen › Start in Clean View | `settings.startInCleanView` | Learn More | `clean-view` | |
| Screen › Night Mode, Keep Night Mode After Astro, Red Viewfinder | `settings.nightMode` | Learn More, once, under Red Viewfinder | `night-mode` | |
| Screen › Keep Screen On, Dim After | `settings.keepScreenOn`, `settings.dimAfter` | Learn More, once, under Dim After | `keep-screen-on` | |
| Screen › Live Activity | `settings.liveActivity` | None (20.10): reached through the page's "?", search and the A to Z | `live-activity` | |
| Accessibility | `settings.accessibility` | ? | `accessibility-settings` | |
| Honesty | `settings.honesty` | ? | `honesty-screen` | |
| About and Licenses | `settings.about` | ? | `about-and-licenses` | |
| Appearance, the sheet | `sheet.appearance` | ? | `appearance` | #138 |
| Bracket Settings, Interval Settings, Astro Settings | `sheet.bracket`, `sheet.interval`, `sheet.astro` | ? | `bracketing`, `interval`, `astro` | |
| Pro Tools | `sheet.proTools` | ? | `pro-tools` | |
| Light Meter, the sheet | `sheet.lightMeter` | ? | `light-meter` | #184, R16 |
| What's in This Photo, and its Every Tag page | `sheet.photoDetails`, `screen.everyTag` | ? | `whats-in-this-photo` | |
| Share…: the step with the two options (Ask Each Time) | `screen.shareStep` | Learn More, under the note | `share-a-copy` | #132 |
| Share…: the summary of a copy without optional details | `screen.shareSummary` | Learn More, under the note | `share-a-copy` | #132 |
| Compare, the comparison view | `screen.comparison` | ? | `compare` | |
| The camera-access screens (not asked, declined) | `screen.cameraAccess` | Learn More, under the explanation | `camera-access` | |
| The explanation a warning chip opens | `screen.warning` | Learn More | `warnings` | |
| The Lock Screen settings notice | `screen.lockScreenNotice` | Learn More, after Try Again | `lock-screen-settings` | #134 |
| How to Use nope., the last page | `screen.guideLastPage` | The link R27 | Help home | |

Corrections to 5.3: Neutral File Names is on the Details in Each Photo page, not in Settings › Privacy (release-1.1.md, section 8); When Sharing is a page (release-1.1.md, section 7.2), so it has a "?" as well as the Learn More on its row; the step of Share… is added beside its summary; the Every Tag page is named.

**Pages with no "?", on purpose:** License, Notices and Trademarks (documents, not settings); Rename Preset; the full-screen picture; the system's color picker, share sheet and alerts. Section 5.3's list of what is not on the map stands.

**How the forms are drawn.**

- **"?"** is a toolbar button, `questionmark.circle`, on the trailing side; on a page or sheet with Done, it is the item before Done. At the largest text size on the narrowest iPhone, if the title, "?" and Done do not fit without truncating the title to fewer than eight characters (to check when built, section 17), the "?" leaves the bar on that page and a last row, R3, takes its place, with the accessibility label R23.
- **Learn More** is a button on a line of its own under the setting's explanation, in the explanation's text style, underlined, in the text color, with a target at least 44 pt high. Section 5.1 and the figure `app-entry.html` draw it as the last words of the explanation; a line of its own is what gives it a full target and makes it a separate element. A row that is itself a link or a switch keeps its own action for the rest of the row.
- **In the Lock Screen camera** (`offersHelp` false in the environment): no "?" and no Learn More is drawn, as that camera has no Help (5.3).
- **A topic that is not in the file** (its gate is pending or was dropped, or the file could not be read): the "?" or Learn More for that screen is not drawn. `helpMap` in the file is the only source: `HelpLink` looks the screen's id up and draws nothing when there is none.
- **Opening** follows 5.2. `HelpLink` reads from the environment whether it is inside the Settings stack (push) or on a sheet or popover over the camera (present a sheet).

**The check that the map is complete.** `ManualCoverageTests` fails when a `SettingsPage`, a view named `…Sheet` that the camera presents, or a case of `HelpScreen` is claimed by no topic's `screens:`, unless it is in the test's short list of pages with no "?" above, and when two topics claim one. `scripts/check-manual.sh --release` fails when a claimed screen has no entry in the built `helpMap`.

### 20.5 Pictures: the list, and how "clear and big" is checked (group MP)

**The list.** `manual/shots.json` holds eight pictures today. The plan for 1.1.0 is 44 (38 from the iPhone, 6 from the watch). Group MW adds each entry with its topic's step; this is the list it works from. A picture is dropped where the step reads clearly without it, and none is added past 50 (decision M11).

| Topic | Pictures: what each shows (the crop) |
| --- | --- |
| `take-a-photo` | The shutter row (in `shots.json`) |
| `camera-screen` | The whole camera screen: the one whole-screen picture, because the topic is about the whole screen |
| `shoot-raw` | The status line reading RAW (in `shots.json`) |
| `save-copies` | The Formats sheet with RAW and HEIF on |
| `processed-marker` | The status line with the Processed marker, on a simulated lens without RAW |
| `lenses` | The lens row (in `shots.json`) |
| `focus-and-exposure` | The focus square with Lock (in `shots.json`) |
| `focus-aids` | The Close-Up hint over the picture |
| `focus-peaking` | A part of the picture with edges highlighted |
| `grid-and-level` | The middle of the picture with the grid and the level; the level when pointing straight up (#152) |
| `histogram-and-readout` | The histogram and the readout over the picture |
| `fast-shutter` | The status line with the Fast Shutter pill |
| `flash-and-light` | Q's Flash and Light tiles |
| `manual-controls` | The lens row with Manual Controls on and the readout row; one dial open |
| `manual-focus-wb` | The focus dial with Magnify |
| `pro-tools` | The Pro Tools sheet |
| `light-meter` | The meter scale under the readouts; the Light Meter sheet's reading (#184, R16) |
| `self-timer` | The mode row with Timer chosen; the countdown with Cancel Timer |
| `burst` | The shutter row during a burst, with its count |
| `bracketing` | Bracket Settings |
| `interval` | The running card with Stop |
| `astro` | Astro Settings |
| `compare` | The comparison view in Split |
| `last-photo` | The Last Photo spot beside the shutter; the viewer's bar |
| `whats-in-this-photo` | The summary rows at the top of the sheet |
| `share-a-copy` | The summary of a copy without optional details (#132) |
| `details-in-each-photo` | The top of the page: Remove All Optional Details and the first switches |
| `not-signed` | The Not Signed chip over the picture |
| `warnings` | A warning chip (Storage Low) with its explanation open |
| `photo-not-saved` | The message on the camera |
| `camera-access` | The declined-access screen |
| `clean-view` | The shutter and Show Controls (in `shots.json`) |
| `quick-menu` | Q's panel (in `shots.json`) |
| `night-mode` | The lower rows in Night Mode (in `shots.json`) |
| `appearance` | The Appearance sheet (#138) |
| `presets` | The Presets page with one saved preset |
| `find-a-setting` | Settings search with a result |
| `shooting-modes` | The Shooting Modes page (#172) |
| `lock-screen-settings` | The notice with Try Again (#134) |
| `watch-remote` | Camera ready (in `shots.json`); Delay; the last result |
| `watch-burst` | Start Burst (#181) |
| `watch-status` | Can't reach your phone; Camera not available (#171) |

**The requirement** (11.1): each picture obviously shows the one thing its step is about, at a size a person can read without opening it.

**How it is checked.** Three mechanical rules, in the picture tests, and one look by a person.

1. **The point is in the picture.** Each entry of `shots.json` gains `shows`: the accessibility identifiers of the controls its step names. The test fails unless each exists, and its frame lies wholly inside the crop.
2. **Cropped to the point.** The crop is at most 45% of the screen's height, unless the entry has `whole` with a reason in words (the camera screen; a sheet or page that is the subject). The test fails on a taller crop without it.
3. **At a size to read.** A crop is the full width of the screen or narrower, never wider than one screen, and the reader draws it at its natural size (20.1), so text in a picture is the size it is in the app. On the site the `sizes` attribute gives a picture the column's width, at most its natural width. The test fails if the smallest control named in `shows` is under 44 pt in either direction inside the crop, measured in the capture.
4. **A person looks at each one.** The capture script writes `manual/shots/review.html` (not committed): each picture at the size the reader draws it, with its step, its caption and its alternative text. For each picture the reviewer answers three questions, and the pull request records the answers in group MP's notes: is the thing the step names the most prominent thing in the picture; can its label be read at arm's length on the smallest supported iPhone without opening the picture; would the picture still make its point with the caption covered. The owner sees the first ten this way when confirming the size budget (M11), and all of them in the Honesty review's reading copy (14.4).

`shows` and `whole` are new keys of `shots.json`: MP adds them to `scripts/manual_tool.py`'s validation, to `manual/FORMAT.md` and to `docs/TESTING.md`, with a passing and a failing fixture in `scripts/test-check-manual.sh`.

### 20.6 The site: what section 10 leaves open (group MS)

**Site-only sentences**, in `site/content/help.json`, each with its claims as the other content files have:

| Key | Text | Claims |
| --- | --- | --- |
| `title` (the `/help/` page) | Help · Photivra Nope Camera manual | none |
| `lede` | How to use Photivra Nope Camera: every feature and setting, by what you want to do. | none |
| `findHeading`, `find` | Find a topic. / Every topic is listed on this page with one line on what it covers, so your browser's Find works here. Or use the [A to Z of every feature and setting](/help/a-z/), or [every topic on one page](/help/all/). | none |
| `version` | This page describes version {version}. Help in the app describes the version you have. | none |
| `versionHome` | This page describes version {version}. Help in the app describes the version you have, and works without a connection. | C4 |
| `where` | Where it is in the app: | none |
| `related`, `previous`, `next`, `allTopics` | Related / Previous: / Next: / Help: all topics | none |
| `markdown` | This topic as Markdown | none |
| `azTitle`, `azLede` | A to Z / Every feature, control, setting and term, in alphabetical order. | none |
| `allTitle`, `allLede` | Every topic on one page / For your browser's Find, and for printing. | none |
| `removed` | This topic is no longer part of Help. See [{title}]({address}). | none |
| `navHelp` (in `site/content/common.json`) | Help | none |
| `helpLink` (in `site/content/home.json`; marketing-1.1.md, 6.2) | How to use the app | none |

A topic whose `needs` names a device capability gets no marker on the site: the topic's own words say "where the device allows".

**Three points where this design and marketing-1.1.md, section 7.5, set one check two ways.** Both groups build in wave 4, K first; the rule for each is:

| Check | Marketing 7.5 | This design | Settled as |
| --- | --- | --- | --- |
| Title length | At most 60 characters | `<Topic title> · Photivra Nope Camera Help`; nine of the 67 topics written so far are 61 to 82 characters with the suffix | The 60-character limit applies to pages outside `/help/`. Under `/help/` the title is checked to be unique and at most 90 characters; the topic's own title comes first, so a shortened title in a search result still names the topic |
| Meta description | 70 to 160 characters, unique | 50 to 160 | 70 to 160 everywhere. The description is the topic's summary; the shortest written so far is 75 characters. `scripts/check-manual.sh` gains the lower limit (a summary is 70 to 150 characters), so a short summary fails in seconds and not in the site build |
| `/llms.txt` | Lists exactly the sitemap's pages | Also lists `/help/index.json` and each topic's Markdown address | The check is: every sitemap page is listed with its own title and description, and nothing else is listed except, under a "Help" heading, `/help/index.json`, `/llms-full.txt` and one Markdown address for each topic page that is listed |

**Also MS's:** `scripts/check-site.sh` runs `scripts/check-manual.sh --site _site`; the site checks confirm each page's text equals its topic's text and fail on a stray folder under `help/` (group MT's review finding 12); the pictures are written by `site/tools/render-images.mjs` from `manual/shots/`; the header's fifth link, Help, and the home page's link (`helpLink`) are added by MS, because they must not exist before `/help/` does.

### 20.7 Tests, by group

| Group | Tests |
| --- | --- |
| MA | `ManualTests`: the committed file decodes; every block type has a view; a topic's text by the rule of `manual/FORMAT.md` equals `block_text`'s for a fixture. `ManualSearchTests`: the matching and order of 4.2 and 20.3, the line and its cut, the count, the device-lacks order, an empty and a spaces-only search, diacritics, a 13,000-word fixture inside the time limit. `ManualCoverageTests`: section 14, the namespaces of section 19, and the map check of 20.4. `ManualFactsTests`: 14.3. A NopeUI unit test: every entry of `manual/settings.json` against `SettingsText.title(of:)` and `SettingsSearch.place(of:)`. `ManualUITests`: each row of 20.1, opened with the debug argument of 20.8; audits by section 12 in light, dark and Night Mode, at the default and the largest text size, right to left, on iPhone and iPad; in Night Mode the count of pixels that are not black or red is 0 on the home page, a topic with a picture, the A to Z, the results and the full-screen picture (the keyboard hidden); the search text is gone after Help closes and reopens |
| ML | `HelpLinksUITests`: for each row of 20.4 that is in the file, the control exists, opens its topic (the navigation title is the topic's title) and returns to the same page at the same scroll position; a sheet's "?" opens a sheet and Done returns to the sheet below; R19 reaches the home page; the Settings list's "?" opens the home page; no "?" or Learn More in the Lock Screen camera; a screen whose topic is not in the file draws no control (a fixture file through the debug argument); the Help row is found by each word of R29; Settings search shows the Help section and R28 opens Help with the text; the guide's last page opens Help after the guide closes; the About row; with M9, Command-? opens Help. Audits on one page with "?", one with Learn More and one sheet, in the modes of section 12. Unit: the lookup of a screen's topic and the push-or-sheet choice |
| MP | `ManualShotsUITests`, `ManualShotsWatchUITests`: one test for each picture, with the three rules of 20.5. `scripts/test-check-manual.sh`: fixtures for `shows` and `whole`. The capture script has a dry run that checks every crop against the capture's size without writing |
| MS | The `manual` group of `scripts/site_checks.py` with a passing and a failing page for each new rule of section 10 and of 20.6 in `scripts/test_check_site.py`; `scripts/check-manual.sh --site`; axe and the sideways-scrolling rule on every help page; Lighthouse on the three pages of 10.4 |
| MT | Built. `scripts/test-check-manual.sh` gains a case for the summary's lower limit (20.6) |
| MW | None of its own: `scripts/check-manual.sh` on every push, and the coverage and facts tests once MA is merged |

### 20.8 Files the plan's lists do not name

| Group | File | Why |
| --- | --- | --- |
| MA | new `App/NopeApp/DebugTools/SimulatedHelp.swift`, and one line in `App/NopeApp/NopeApp.swift` (handed to the group that has that file in wave 1, or added at integration) | The Debug-only launch argument `-NopeOpenHelp <home, a-z, a topic id, or search:text>`, which shows Help in a Settings sheet over the camera; `-NopeHelpFile <fixture name>` reads a fixture in place of the bundled file. MA's and MP's UI tests use them until ML's entry points exist |
| MA | `scripts/manual_tool.py`, `docs/TESTING.md` | Remove the skip for a missing app file (MT's hand-off); add the namespaces of section 19 and `screen`; the summary's lower limit |
| MA | new `Tests/NopeUITests/ManualSettingsPlacesTests.swift` | The `settings.json` comparison |
| ML | `Sources/NopeUI/SettingsScreen.swift` also for the environment value `offersHelp` and the destination of the Help row; `PhotoDetailsTags.swift` (the Every Tag page's "?"); the views of the share step and summary, the camera-access screens, the warning explanation and the Lock Screen notice (one Learn More each); `SettingsSearchTests` (the Help row's keywords) | 20.4 |
| MP | `scripts/manual_tool.py`, `scripts/test-check-manual.sh`, `manual/FORMAT.md`, `docs/TESTING.md` | `shows` and `whole` (20.5) |
| MS | `scripts/check-site.sh`; `site/tools/render-images.mjs`; `site/content/common.json`, `site/content/home.json` and `site/templates/home.html` (one key and one line each); the base template that holds the header | 20.6 |
| Integration | `docs/RELEASING.md` (`scripts/check-manual.sh --release` before the release, `scripts/build-manual.py --record-released` at it), `llms.txt`, `CHANGELOG.md` | MT's hand-off |

### 20.9 Done when, by group

| Group, issue | Done when |
| --- | --- |
| MT, #189 | Built and merged. Left: the summary's lower limit of 20.6, and the namespaces of section 19, which come with MA |
| MA, #190 | Every row of 20.1 is drawn and covered by `ManualUITests` with its audits; the four unit test files pass with every line and branch of the new `NopeCore` code covered; the committed file is compared byte for byte and a missing one fails; search meets its time limit on the oldest supported iPhone or runs off the main actor; nothing of a search is stored |
| MW, #191 | Every topic of section 7 has a file or its gate is dropped; each of the thirteen topics with a 1.1.0 part (group MW's notes) had its pass after its group merged; `astro` and `compare` quote the app's corrected strings once group K's sweep is merged; `scripts/check-manual.sh --release` reports no planned topic and no link to a topic in no output |
| ML, #192 | Every row of 20.4 whose topic is in the file has its control, and `HelpLinksUITests` passes; no control is drawn for a topic that is not in the file or in the Lock Screen camera; Q and the camera screen are unchanged (Q's rule tests pass untouched) |
| MP, #193 | Every picture of `shots.json` is captured from the release commit and passes the three rules of 20.5; the review of rule 4 is recorded for each; the first ten were measured and the budget confirmed by the owner (M11); the app's pictures are within 60 KB each and 2.0 MB in all |
| MS, #194 | Every topic in the app's file has a page with the same hash and text; the new checks of section 10 and 20.6 pass with their failing cases; no existing size budget is raised; `/help/` is in the header of every page and linked from the home page |

### 20.10 Decided, and what is still open

**Decided by the owner on 2026-11-29.**

1. **How many Learn More links** (the plan's decision 76). Decision M5 allows at most three on a page, and the Settings list is one page on which the map of 5.3 would put twelve. **The limit is three in each group of the Settings list, and a row that opens a page of its own (Fast Shutter, When Sharing) has none,** because that page has the "?". Photos keeps its one; Privacy keeps one; Camera keeps Focus on Faces, Half-Press and Shutter Sound; Screen keeps Start in Clean View, Night Mode and Keep Screen On. Pinch and Live Activity have none and are reached through "?", search and the A to Z. The table of 20.4 shows this. `HelpLinksUITests.swift` counts the links in each group and fails on a fourth.
2. **The sentence at the foot of Help** (R8): "It works without a connection." is a new statement about the network in the app, resting on claim C4. For the Honesty review with the other H strings.

**Waits on research or a device.** Each topic or part behind a gate of section 8.5 (20.11). Whether "?" fits beside Done at the largest text size (section 17; the fallback row is in 20.4). Whether the system's section index can be red in Night Mode (20.1). The search and decoding times (4.3, 20.1). Whether `sips` writes HEIC of the needed quality (section 17).

### 20.11 Groups MT and MW: where they stand

**Changed by the owner on 2026-11-29: there is no research phase.** The topics that waited on a research result (`half-press`, `light-meter`, `camera-paused`, `raw-preview`, the DNG part of `share-a-copy`, the names-in-Photos part of `file-names`, `shutter-sound`, `privacy-cover`, `lock-screen-settings`) are written once their groups are merged, from the merged code, with the defaults of [release-1.1.md](release-1.1.md), section 40. A topic says only what the build's own wording says: `file-names` follows string 292, `light-meter` says "approximate" unless device check 33 gave a number, and `lock-screen-settings` does not say the app checks that each change arrived. If a device check takes a feature out, its topic and gate go with it.

**MT** is built and merged in `int-1.1.0` (issue 189). Against this design, what is left: the summary's lower limit (20.6); the keys `shows` and `whole` (20.5, with MP); the namespaces of section 19 and `screen` (with MA); the check of a translation's structure (8.4), which 1.1.0 does not need. The plan placed MT in wave 0 and MW from wave 1; both were built earlier.

**MW:** 67 topic files are in `int-1.1.0`. Sixty-four are in the output; `voiceover` and `voice-switch-keyboard` wait behind `accessibility-pass`, and `half-press` behind its gate. Fourteen topics wait for their feature:

| Topic | Waits for | Build group | What it must cover is in |
| --- | --- | --- | --- |
| `shutter-sound` | #128; wording by R2 | C | release-1.1.md, section 2: the switch, off by default, "Always On" where the system does not allow silence, each row of the behavior table |
| `half-press` | #130; R6 go or no-go | F | The plan, 3.8 (a draft; the design follows R6). The file exists as a draft of section 15.4 and is rewritten from the built feature |
| `share-a-copy` | #132; the DNG part by R9 | G | release-1.1.md, section 7: When Sharing and its three choices, Share… in the viewer, the step, the summary, what a copy without optional details holds and what it loses (the date, the signature) |
| `file-names` | #133; names in Photos by R7 | G | release-1.1.md, section 8: the rule, random names, Neutral File Names and its place |
| `lock-screen-settings` | #134; R8 | H | release-1.1.md, section 9: the notice, Try Again, the too-large copy, what the Lock Screen camera uses with no copy |
| `privacy-cover` | #136; R10 | I | release-1.1.md, section 10: what is covered and when, the viewfinder, what is not covered |
| `raw-preview` | #131; R11, decision 52 | L | release-1.1.md, section 19 |
| `appearance` | #138 | T1, T2 | release-1.1.md, section 13: the tile, the sheet, the themes, Custom Colors, Night Mode, presets, Factory Defaults; and that the manual's pictures show the Standard theme (11.4) |
| `get-help` | #144 | M | release-1.1.md, section 14: Send Feedback, Report a Problem, what the message holds |
| `shooting-modes` | #172 | SE | release-1.1.md, section 27: the page, Single always shown, what hiding does and does not do |
| `watch-burst` | #181 | V | release-1.1.md, section 26.5 |
| `watch-status` | #170, #171 (decision 56) | V | release-1.1.md, sections 26.2 to 26.4: each status, its instruction and what to do |
| `light-meter` | #184; R16, decision 59 | LM | release-1.1.md, section 36: the scale, the sheet, Use and Hold, out of range, What This Measures. If R16 passes only for auto exposure, the topic has no scale and no suggestions |
| `camera-paused` | #179; R15 | CP | release-1.1.md, section 37.2. What the pause is and how long it waits is decided by R15, so nothing more can be said until then |

Each is covered by its design section except `half-press` and `camera-paused`, whose behavior is not designed until R6 and R15.

**`astro` and issue 197.** The topic types its own sentence ("saves each one as its own photo, in the formats you chose") because the app's sentence at the head of Astro Settings says "single RAW frames" (section 19). When group K's corrected string is merged, after the owner's Honesty review, the topic quotes it with `{ui:…}` and the typed sentence goes.

**The same kind of statement elsewhere in the manual.** The topic `unprocessed` says "On a lens that can save RAW, each photo is one frame from the sensor, saved as a RAW file (DNG)", and the draft of 15.1 says "each photo is one RAW file (DNG)" after "RAW is on from the start". RAW can be turned off in Formats, so both are true by default and not always. They follow the store description's sentence of claim C1; the owner decided on 2026-11-29 that the store and the site say RAW is the default (marketing-1.1.md, section 8.4), and the topics follow: `unprocessed` says "With RAW on, as it is from the start, each photo from a lens that can save RAW is one frame from the sensor, saved as a RAW file (DNG)", and the draft of 15.1 already says that RAW is on from the start. Group MW makes the change to `unprocessed` in its last pass.

**Burst Limit and Monochrome.** No topic, entry, fact or picture counts on Monochrome (#188, removed). The topic `burst` describes Burst Limit as the code has it and loses that part when #180 is merged (group SE); `ManualCoverageTests` then fails until it does (section 14).

**The issues.** #189 MT, #190 MA, #191 MW, #192 ML, #193 MP, #194 MS, all in milestone 1.1.0; #195 (Siri and Shortcuts actions to open Help and the guide, decision M10) has no milestone.
