# AGENTS.md

Photivra Nope Camera™ is a free, open-source (GPLv3) camera app for iPhone and iPad, with
Android planned. It captures a photo with as little processing as the device allows, can sign it
with C2PA Content Credentials (off by default), and saves it to Photos. Neither the app nor its
files track the user. The full design is in issue #1.

The repository holds two things: a Swift package (`Sources/`, with `Package.swift`)
that any camera app can be built on, and Photivra Nope Camera itself (`App/`), built on that
package. The rules come in two parts (decision 211): "The package's guarantees" hold for every
app built on the package, whatever configuration it passes; "Photivra Nope Camera's own rules"
hold for this app, and the values behind them are set in its configuration folder,
`App/NopeUI/Configs/` (decision 212). The rules that always apply, "Code", and the sections from
"Third-party licenses" on cover the whole repository.

## Rules that always apply

1. **Evidence-based.** Every change and every suggestion must be backed by evidence: Apple or
   Android documentation, or a cited specification (DNG, EXIF, C2PA), for platform behavior; and
   a test, measurement or reproduction on a real device for any bug fix, behavior change,
   performance claim or privacy claim. Label assumptions as assumptions. Never present a guess,
   an untested API behavior or an unmeasured result as fact. If the evidence isn't there, say so
   instead of changing the code.
2. **Full test coverage, with unit tests first.** Every feature and every fix ships with tests
   that cover it. New and changed code is covered 100%, lines and branches (owner's decision of
   2026-12-15). Content needs no coverage: the text of String Catalogs, the manual's topics
   (`manual/`), store listings (`store/metadata/`), the site's pages and copy, documentation,
   and images and other assets. Code that reads or builds content (`scripts/build-manual.py`, a
   view that shows a string) is still code and is covered.
   - **Tests are unit tests.** Use a UI or other functional test only where a unit test truly
     can't check the behavior, and say why in the pull request. Logic that a UI test exercises
     is still unit-tested.
   - Unit tests cover all logic, including every state and variation of a flow (permissions,
     no-RAW fallback, each privacy switch).
   - UI tests cover only what needs the running app: that each user flow is wired end to end,
     and the accessibility audit of every screen and state ("Accessibility").
   - Metadata tests assert the exact tags written for each switch combination.

   CI enforces 100% line and branch coverage of non-UI code, and coverage may never drop.
   Non-UI app code lives in `App/NopeUI/Logic/` and `App/NopeUI/Configs/`, and both are gated at
   100% by `scripts/check-coverage.sh`. Code that can only run on hardware is isolated behind a
   protocol, tested with a fake, and verified on a device before release.
3. **Honesty.** These rules are not traded away for convenience:
   - As little processing as the device allows: single-frame Bayer RAW, never ProRAW or
     multi-frame capture. For Photivra Nope Camera this is set in its capture configuration
     file, `App/NopeUI/Configs/CaptureConfig.swift`. The package's RAW is single-frame Bayer RAW
     only, for every app ("The package's guarantees").
   - Where iOS lets an app turn processing off, the app turns it off. A setting, off by default
     and labeled as processing, turns it on only where off breaks something people need (the
     maintainer's decision of 2026-12-29).
   - Video (from 1.3.0) offers the least processed format the device has, and each format says what
     it processes. The app never merges frames; the camera's own noise reduction may.
     Stabilization is off unless the person turns it on, and is labeled as processing.
     "Single-frame Bayer RAW" is said of photos only.
   - Signing is the person's choice and off by default. When it is on, every photo and video is
     signed, with a fresh key per file, and one that could not be signed says so.
   - Nothing in the app or its files can track the user.
   - Anything in a file that could tie it to a person, a device or another file is off by
     default; a setting turns it on. What can't be removed is said plainly (the maintainer's
     decision of 2026-12-29).
   - User-facing wording never claims more than is true. Say "as little processing as the camera
     allows", never "zero processing". "Unprocessed RAW" may name the single-frame Bayer RAW file
     in a headline, a subtitle or a caption, but only with "one frame" or "as little processing as
     the camera allows" in the same view, and never with "truly", "zero" or "no processing".
4. **No network, no analytics.**
   - The app makes no network calls of any kind: no server, remote configuration, update check,
     downloaded asset or certificate check.
   - Android has no `INTERNET` permission; iOS links no networking code.
   - No analytics, crash-reporting, advertising or other SDKs.
5. **The maintainer approves releases.** Get explicit approval before any action that reaches
   users: an App Store, Google Play or F-Droid submission, a release tag, or a change to signing.
   Ask for each one separately; an earlier approval does not carry over.
6. **No private deployments in this public repository.** Never name, link or describe private
   pre-release or test deployments of any Photivra app (their host names, URLs or measurements
   "on" them) in files, commits, issues, pull requests or release notes.
   `scripts/check-repo.sh` fails on any host name containing "staging".

## Code

These hold for the package and for Photivra Nope Camera alike.

- **Swift and SwiftUI, iOS and iPadOS 26+, watchOS 26+.** Use native frameworks first:
  - AVFoundation for capture and DNG metadata;
  - Core Image for RAW development;
  - ImageIO with the system HEIF encoder;
  - PhotoKit, with add-only access;
  - CryptoKit with the Secure Enclave;
  - LockedCameraCapture, WidgetKit and App Intents for launch;
  - Accelerate for the histogram.
- **The only non-platform dependency is the C2PA library.** Adding a dependency needs the
  maintainer's approval, and it must be GPLv3-compatible.
- **No AI or machine-learning frameworks,** in the package or in the app: the package's rule is
  under "The package's guarantees", and the app's, with what changing it takes, under "Photivra
  Nope Camera's own rules".
- **Battery.**
  - The camera session runs only while the camera screen is in use. Stop it in the background,
    on interruptions and after an idle pause.
  - No background modes, polling, timers that keep running, or work done ahead of need.
  - Cap the preview frame rate. Run the histogram, zebras and focus peaking on reduced frames
    at a reduced rate.
  - Respect Low Power Mode and the thermal state.
  - Release RAW buffers as soon as each photo is saved.
  - Measure energy with Instruments on real devices before each release. No telemetry.

## The package's guarantees

What the package (`Sources/`) does the same way for every app built on it. An app chooses its
configuration (the capture and develop options, its metadata policy, its factory settings, its
brand), but none of these rules is a configuration value: no app can turn one off by what it
passes. One exception (the maintainer's decision of 2026-12-30): what happens to an entry a
policy doesn't name is the app's choice, below. Five of them sit behind a protocol the app passes (`PhotoDeveloping`,
`SigningKeyProvider`, `PhotoLibrary`): they bind the package's own implementation, and an app
that passes its own owns that property. What any adapter writes is still read back against the
app's policy.

- **Capture: one checked single-frame Bayer RAW per photo, never ProRAW.**
  - The only RAW is Bayer RAW. Apple ProRAW is off and never counts as a lens's RAW format.
  - Every photo of a RAW capture is checked to be one unmerged Bayer frame before it is
    accepted; a photo that fails is not saved.
  - A Bayer RAW photo is taken as the platform's Bayer RAW rules require (at `.speed`, at zoom
    1.0); only physical cameras are attached, never a virtual multi-camera device.
  - Deferred photo delivery is off, and no depth data, Live Photo, embedded thumbnail, preview
    image or matte is asked for.
  - A front photo is mirrored through the orientation value only, never in its pixels.
  - The comparison shot's second photo is never saved, signed, written to disk or logged.
  - The limits that follow a measured failure or protect memory (requests in flight, the save
    queue) stay fixed.
  - These points hold for what the package captures itself. A photo format an app adds is
    captured by the app's own capture step and checked by the app's own file check: the package
    holds no code for any such format, never describes its photo as single-frame Bayer RAW, and
    saves none without the app's check.
- **Development.** RAW development to HEIF and JPEG stays in the package for every app. The
  file's own white balance, color matrices, highlight recovery and baseline exposure are kept; a
  copy is rendered upright, at 16 bits, in Display P3.
- **Encoders.** Use the system HEIF/HEVC encoder only; never bundle an encoder. Copies carry no
  embedded thumbnail.
- **Metadata is allowlisted and verified, never blocklisted.**
  - Every saved file carries only metadata on the policy the app passes: the data required to
    open the RAW, plus the items the person's switches turn on. Anything else is dropped by
    default, including tags a future iOS version adds. Photivra Nope Camera's policy is
    `MetadataPolicy.documented`, the allowlist `docs/PRIVACY.md` documents ("Photivra Nope
    Camera's own rules").
  - Build metadata from the allowlist rather than deleting known tags from what the system
    wrote.
  - **An entry the policy doesn't name.** The package's own value refuses the file. An app may
    keep such an entry instead; it then marks the entry and tells the person. An entry the policy
    leaves out is never kept that way. A video that still holds a left-out entry after the copy
    that removes it is saved only when the app asks and the person says yes.
  - **Fail closed:** after writing a file, read it back with the project's own tag reader,
    against the policy the app passes. If any tag, IFD or embedded block isn't on the allowlist,
    remove it. If it can't be removed safely, don't save the photo, and tell the user plainly,
    unless the app keeps entries its policy doesn't name, above.
  - A DNG always holds the tags it needs to open (`CFARepeatPatternDim`, `CFAPattern`,
    `DNGVersion`, `UniqueCameraModel`, `ColorMatrix1`), and its RAW image data equals, byte for
    byte, the data the camera returned.
  - Metadata tests assert the exact tag set of every format for each switch combination; any
    unexpected tag fails the test.
  - Rerun the on-device tag check (`docs/TESTING.md`) on each new iOS and iPadOS beta and major
    release, and before every app release. Update the allowlist only by a reviewed pull
    request.
- **Signing.** Signing is offline: no network host, no timestamp, no OCSP, no remote manifest,
  no thumbnail. The package's key providers make a new key for every file and never store it.
  The signed claim's sentences are the package's, chosen from what the capture actually did; a
  signed file is read back, and the unsigned file is saved if it fails.
- **Photos never linger.** They go from memory to Photos. Any temporary file uses complete file
  protection and is deleted immediately. One exception: the capture staging file that hands a
  JPEG, or a RAW pair's second file, to Photos uses protection until first unlock, so a save that
  finishes while the phone is locked still saves the JPEG and keeps the pair together; it is still
  deleted right after the save.
  Recordings are the other: a video is too large for memory, so it is written to a temporary file,
  checked and signed there, moved into Photos when that ends, and deleted at once on failure and at
  the next launch. The app chooses whether that file can be read while the device is locked: until
  first unlock, so that a save can finish, or complete unless open. The package's own value is the
  stricter one. A photo for an external drive is checked and signed in memory, then written to the
  drive. A recording to an external drive is written, checked and signed only on that drive
  and stays there.
  The files of the newest photos may stay in memory, never on disk, so that they can be shared;
  they are released when the app leaves the foreground. A copy being shared is a temporary file
  with complete file protection, removed when the share ends and at the next launch.
  Logs mark every value private, and never contain photo data or metadata.
- **Add-only Photos access.** The package's Photos adapter asks for add-only access, so it
  cannot read the library, and sets no location or date on the asset. Location is asked for
  "while using the app" only.
- **No network, no AI and no `print` in the package.** The package's modules make no network
  call, import no networking, analytics, crash-reporting or advertising code, and use no
  `print`, `NSLog` or `debugPrint`. They import or link no AI or machine-learning framework and
  hold no model file. Their only non-platform dependency is the C2PA library.
- **Prevention first:**
  - no code loaded at run time;
  - no private APIs;
  - no homemade cryptography;
  - remove metadata through system APIs, never by editing bytes, and fuzz any byte-level code
    that can't be avoided. One exception (the maintainer's decision of 2026-12-24): the creation
    and modification times in a movie's own headers, which iOS always writes, are set to zero in
    place (`MovieHeaderTimes`) unless Date and Time Taken and Time Zone are both on, and the file
    is read back afterwards;
  - strict concurrency, and no `unsafe` code outside tested, isolated spots: every file that
    uses an `Unsafe` pointer API is listed in `security/allowed-unsafe.txt`.

  These hold for Photivra Nope Camera's own code too.
- **A setting's built-in value** is the most private one, and the most private save settings
  are used when stored ones can't be read.

`scripts/check-security.sh --scope package` and `scripts/check-no-ai.sh --scope package` check
the package's guarantees over `Sources/` and `Package.swift` ("Security checks").

## Photivra Nope Camera's own rules

What this app (`App/`) chooses for itself, on top of the package's guarantees. Every value it
passes to the package is set in one folder, `App/NopeUI/Configs/` (decision 212): one Swift file
per configuration, such as `CaptureConfig.swift` for the capture options, with its brand, its
metadata policy and privacy switches' defaults, its factory settings and its develop options.
`AppConfigurationTests` in `App/NopeAppUnitTests/` pins each value, so a change to one fails a
test, and the Honesty wording is then reviewed. Another app built on the package sets its own.

- **The capture and the files.** Photivra Nope Camera captures single-frame Bayer RAW on every
  lens that has it, with the least processing the camera allows on the others, and develops its
  copies with noise reduction, sharpening, lens correction and the tone curve all off (issue
  #353: no Look setting). Each value
  is in `App/NopeUI/Configs/`, and each Honesty statement rests on the value it describes.
- **Metadata.** The app passes `MetadataPolicy.documented`, the allowlist `docs/PRIVACY.md`
  documents, from its configuration folder. The app keeps an entry its lists don't name, marks it
  "Not recognized" and says so once after saving. The list of what is kept and left out is
  published (`docs/file-data.json`, the site and Help), and the entry sweep before each release
  keeps it complete.
- **Native interface elements:** use standard SwiftUI controls and system styling wherever one
  exists:
  - **Controls:** `Toggle`, `Picker`, `Slider`, `Stepper`, `Button`, `Menu`.
  - **Structure:** `Form` and `List` for settings, `NavigationStack`, sheets, alerts and
    confirmation dialogs.
  - **Styling:** SF Symbols, system fonts with Dynamic Type, semantic system colors and
    materials, and standard haptics (`sensoryFeedback`).
  - **Custom drawing** is allowed only where no system element exists (the viewfinder overlays,
    shutter button, histogram and focus peaking). It must still support VoiceOver, Dynamic Type,
    Reduce Motion, Increase Contrast, and light and dark appearance.
  - Brand color is applied only through `tint`. Don't restyle system controls. The Appearance
    themes are the exception: they set the background and the text color of the app's own
    screens through the design tokens. What iOS draws (menus, alerts, the share sheet, the
    keyboard) keeps the system's look.
    The camera body look is a second exception: on the camera screen only, it draws texture,
    metal and inset edges on the app's own backgrounds and button styles.
- **No AI or machine-learning frameworks.** The app adds no AI image processing and bundles no
  machine-learning model. App code doesn't import or link Core ML, Vision, Natural Language,
  Speech, Sound Analysis, Create ML or Foundation Models. Changing this needs the maintainer's
  approval, a change to the Honesty wording and a new Honesty review first.
- **Every setting the device allows (issue #57).** Anything about the file or the exposure that
  the device lets an app control is the person's to control, behind the manual or advanced
  options, with full auto as the default that needs none of it. Every file the app can save must
  open: a setting that produces a file that doesn't open isn't shipped. The list of settings and
  what is offered is in `docs/research/capture-and-file-settings.md`; keep it current.
- **Progressive enhancement.** Detect each capability at run time; show a feature only where
  the device supports it.
- **Prevention first,** besides the package's list ("The package's guarantees"):
  - no web views, custom URL schemes, clipboard access or file import; an `https` link may
    open in the system browser only when the person taps it, and the app itself makes no network
    request;
  - one exception to file import: picture styles (issue #362). The person picks `.cube` files,
    or a style backup's settings file, in Settings > LUTs with the system Files picker,
    or opens a `.cube` file in the app from another app ("Open in" or the share sheet; the
    maintainer's decision of 2026-12-22), and nowhere else. The app declares one document type,
    its `.cube` type, copied in rather than opened in place, and one opened-URL handler, which
    takes only local `.cube` files; no share extension and no other type. Each file is read as
    data, at most the parser's size limit plus one byte, and validated by the package before
    anything is kept; the copy iOS made is deleted; the app bundles no `.cube` file. Its only
    color tables of its own are the two that preview Log video on the viewfinder (Normal Contrast; issue #393, the
    maintainer's decision of 2026-12-24), listed with their checksums in
    `security/allowed-preview-tables.txt`;
  - recording or saving photos to an external drive the person picked (issue #251) is not file import:
    the app writes to the files iOS gives it there, and lists or reads nothing else on the drive;
  - a `mailto:` link to the project's own address may open the mail app, only when the person
    taps it (About, Send Feedback); the app sends nothing itself;
  - no background modes;
  - least-privilege entitlements.
- **Siri and Shortcuts.** Every user action is exposed as an App Intent, with App Shortcuts
  phrases localized in every language that ships. Intents call `NopeCore` like any other interface,
  and hold no business rules of their own. Every Siri and Shortcuts action goes through the
  Assistant Access check (`AssistantAccess`, issue #82); no action reads photos or changes a
  Privacy setting.

`scripts/check-security.sh --scope app` and `scripts/check-no-ai.sh --scope app` check this
app's rules, and the package's guarantees, over `App/`, `Config/`, `Tools/` and the Xcode project
("Security checks"). The sections "Accessibility", "Name and wordmark" and "Localization" below
are this app's own rules too.

### Accessibility

Photivra Nope Camera aims to be fully usable by everyone, including blind, low-vision, deaf, and motor- and
cognitively-impaired photographers. The baseline is Apple's Human Interface Guidelines for
accessibility and WCAG 2.2 AA. The app must qualify for every App Store Accessibility Nutrition
Label that applies to it: VoiceOver, Voice Control, Larger Text, Dark Interface, Differentiate
Without Color Alone, Sufficient Contrast and Reduced Motion.

- **VoiceOver.**
  - Every element has a label, a value and a hint where needed, and controls are grouped
    logically.
  - The viewfinder announces the lens, the format (RAW or the HEIF fallback), and exposure
    warnings.
  - Capture results are announced: "Photo saved" and whether it was signed, or what went
    wrong. So are a recording's start and end, and whether the video was saved and signed.
  - The sound level meter has a label and a value, and says when the sound clipped.
  - Manual controls are adjustable elements (swipe up or down to change them).
  - The Honesty screen and settings read in a sensible order.
- **Taking photos without seeing the screen.**
  - The shutter works with the volume buttons and the Camera Control button.
  - Haptics confirm the shutter and signal a lens or mode change.
  - A self-timer (off, 3 s, 10 s) is available.
  - Spoken framing guidance for selfies ("one face, slightly left") is not built. It would need
    on-device machine learning, which the app doesn't include (see "No AI or machine-learning
    frameworks" under "Code"). Building it first needs the maintainer's approval, a change to the
    Honesty wording and a new Honesty review.
- **Voice Control, Switch Control and Full Keyboard Access.** Every action is reachable. Voice
  Control names match the visible labels ("Take photo", "Settings"). App Intents provide "Take a
  photo with nope." for Siri and Shortcuts.
- **Larger Text.**
  - All text uses Dynamic Type, up to the largest accessibility sizes, with no clipping or
    truncation of essential text.
  - Camera controls reflow, or move into a scrolling panel, at accessibility sizes.
  - The Large Content Viewer covers controls that can't grow.
- **Vision settings.**
  - Text and icons meet WCAG contrast (4.5:1 for text, 3:1 for icons and controls), including
    over the viewfinder, where they get a solid backing.
  - Respect Increase Contrast, Bold Text, Button Shapes, Reduce Transparency, Smart Invert
    (the viewfinder and photos are excluded from inversion) and Differentiate Without Color.
    Every status has text or a symbol, never color alone.
  - Disabled text and symbols keep at least 3:1 contrast against what is behind them, measured,
    in the normal colors and in Night Mode; with Increase Contrast, 4.5:1 outside Night Mode.
  - The app's own themes are measured at 7:1 for text. Custom colors are the person's choice:
    they are drawn exactly as chosen, never replaced by black, white or another color, and are
    not checked for contrast. So is an Overlay Opacity the person chose: its default passes in
    every theme, and below a theme's passing value text and symbols get a thin edge instead of a
    note (the maintainer's decision of 2026-12-30).
- **Motion and timing.** Respect Reduce Motion (crossfades instead of slides, no animated
  badges). Nothing important disappears on a timer; a confirmation stays until it has been
  announced.
- **Touch targets** are 44 × 44 points as the standard. Where a control truly can't be that
  large, it may be smaller, but never under 32 × 32 points (the maintainer's decision of
  2026-12-30); the pull request names the control and says why. WCAG 2.2 AA's own minimum is
  24 × 24 CSS pixels (success criterion 2.5.8). The shutter is larger and reachable one-handed
  in both orientations.
- **Hearing.** No information is conveyed by sound alone. The shutter sound is the system's own.
  Shutter Sound is on unless the person turns it off. The app asks for silence only while it is
  off or for a photo taken in Video, and never where the system requires the sound.
- **Cognitive.** Plain language, a predictable layout, one primary action per screen, and no
  surprise modes. Manual controls stay hidden unless turned on.
- **Testing is part of full coverage.**
  - UI tests run `performAccessibilityAudit()` on every screen and state.
  - Tests cover VoiceOver labels, the largest accessibility text size and right-to-left layout.
  - Before each release, a manual pass with VoiceOver, Voice Control, Switch Control and the
    largest text size is part of the release audit.
  - An accessibility failure is a release blocker.

### Name and wordmark

- **Full name:** "Photivra Nope Camera", with capitals and no period. Use it in the store listing
  and anywhere the full product name is needed.
- **Standalone name:** when the name is used alone, it is always written "nope.", lowercase with
  a period, even at the start of a sentence. That covers the home screen label
  (`CFBundleDisplayName`), permission prompts and interface text, and quotes of them elsewhere.
- **Documentation and About sections use the full name,** "Photivra Nope Camera", not "nope."
  (see "Writing in this repository"). That includes the store listing and the app's About screen;
  Settings, the guide and the Honesty screen use the full name too; the camera screen's branding,
  Siri phrases and permission prompts keep "nope.".
- **Wordmark lockup:** "nope." set large, with "Photivra Nope Camera" beneath it.
- **The tagline is the exception:** in "Processing? Nope. Tracking? Nope. Network? Nope.",
  "Nope" is an answer, not the name, so it keeps its capital.
- Translations keep "nope." unchanged.
- **Fonts: only fonts that are free to use for everything we use them for.**
  - Interface text uses the system font, rendered by iOS, which Apple's terms allow. It isn't
    bundled.
  - Any other font (the wordmark, store artwork, screenshots, docs) must be under a license
    that allows commercial use, embedding and logos without fees, such as the SIL Open Font
    License.
  - The wordmark is Inter (SIL OFL), converted to outlines, matching the Photivra logo.
  - Never use SF or other Apple system fonts in logos, the icon or marketing artwork.
  - **No workarounds.** Never trace, redraw, vectorize or closely imitate the letterforms of a
    font whose license doesn't allow the use, to get around that license. Converting text to
    outlines is allowed only for a font whose license already allows the use, as with Inter.
    Shapes drawn from scratch (like the icon's "n.") must not be copied from a restricted font.
  - Record every font and its license in `THIRD_PARTY.md`, and ship the license text with any
    bundled font.

### Localization

Version 1.0.0 ships in English (`en`, the development language) only (issue #86). Spanish (`es`,
with `es-419` overrides) is in the backlog (#87). The app stays ready for other languages:
- **Every user-facing string** goes in a String Catalog (`Localizable.xcstrings`), with a comment
  that gives translators context. This includes accessibility labels, alerts, permission prompts
  (`InfoPlist.xcstrings`) and the lock-screen and Control Center controls. No hard-coded
  user-facing text. String Catalogs are the only source of strings: no hand-written `.strings`
  or `.lproj` files; Xcode builds those from the catalogs.
- **Use system formatting** for numbers, units, dates and plurals (`FormatStyle`, plural
  variants in the catalog). Never concatenate translated fragments; use whole sentences with
  placeholders.
- **The layout adapts:**
  - no fixed widths for text, and text expands for long languages;
  - right-to-left ready, with leading and trailing rather than left and right, even though no
    right-to-left language ships yet;
  - tested with Apple's double-length and right-to-left pseudo-languages
    (`-NSDoubleLocalizedStrings YES`; `-AppleTextDirection YES
    -NSForceRightToLeftWritingDirection YES`).
- **`scripts/check-localization.sh` lists the languages that ship** and fails on a translation
  into any other language. Adding a language means adding it there, to the project's known
  regions, to every catalog and to the store listings in the same pull request.
- **Translations may start as AI translations.** Mark every AI-translated string "needs review"
  in its catalog, never "translated", until a fluent speaker has checked it.
- **Honesty wording is kept apart.** The Honesty screen, privacy settings, signature and
  processing claims go in their own catalog table, `Honesty.xcstrings`; store listings go in
  `store/metadata/<locale>/`.
  - These texts must not claim more in translation than the English does.
  - Before a release, every string in `Honesty.xcstrings` and every store listing file in every
    language that ships must be reviewed by a fluent speaker.
  - Other interface strings may ship AI-translated and are reviewed when a reviewer is available.
- **A pull request that adds or changes a user-facing string** adds it to the catalog with its
  translator comment and, for each translated language that ships, its translation (AI or
  human) marked "needs review". No string ships untranslated in a language that ships.
- **Store listings** (name, subtitle, description, keywords, screenshots) are localized for
  every app language.

## Third-party licenses

Every third-party license is respected in full: code, packages, fonts, icons, images, sample
files, data, specifications, documentation and tools.
- **Check before use.** Read the actual license before adding anything. Use only what is free to
  use for this project:
  - anything bundled in the app must be compatible with GPL-3.0-only;
  - nothing with fees, field-of-use limits, non-commercial terms or "no modification" terms
    that would apply to us;
  - if a license is unclear, don't use it, and ask the maintainer.
- **Keep every notice.** Preserve copyright and license notices exactly. Ship the required
  license texts in the app's Notices and Trademarks screen, and record each item in
  `THIRD_PARTY.md` (name, version, license, source, use).
- **Follow each license's conditions,** including attribution, notice files, share-alike terms,
  trademark limits and usage terms. Specifically:
  - **Adobe DNG.** The app writes DNG files, so it carries the notice required by Adobe's DNG
    specification patent license: "This product includes DNG technology under license by
    Adobe." It appears in `NOTICE`, the README and the Notices and Trademarks screen.
  - **SF Symbols and system fonts.** They are used only in the app's interface on Apple
    platforms, as Apple's terms allow. Never in the icon, logos, the wordmark or marketing
    artwork.
  - **Apple design resources** (device frames, interface kits). Used only as their license
    allows, for example in store screenshots and mockups.
  - **Specifications** (C2PA, DNG, EXIF, XMP) are implemented from their published text. Quote
    them only within their licenses, with a citation.
- **No copying around a license.**
  - Never copy code, text or images from sources without a compatible license. That includes
    answers from forums or Q&A sites, unless their license is compatible and they're credited.
  - Never strip, alter or hide license or copyright notices.
  - Never trace, redraw or closely imitate restricted works.
  - Write from documentation, not from someone else's code.
- **Test files and samples** are our own captures or freely licensed, with their source and
  license recorded. Never use other people's photos without permission.
- **Reviewed with every dependency change.** A pull request that adds or updates a dependency
  states its license and any license changes, and updates `THIRD_PARTY.md`.

## Security checks

Fast checks run on every pull request inside the required `repo-checks` job. They take seconds
and need no build.
- **Two scopes (decision 211).** `scripts/check-security.sh` and `scripts/check-no-ai.sh` each
  run in two scopes, as two labeled passes:
  - `--scope package`: the package's guarantees ("The package's guarantees") over `Sources/`,
    the package manifests and the root `Package.resolved`;
  - `--scope app`: Photivra Nope Camera's own rules ("Photivra Nope Camera's own rules") over
    everything else: `App/`, `Config/`, `Tools/` and the Xcode project.

  With no option, both run and the check fails if either does, so `repo-checks.yml` and
  `scripts/run-all-tests.sh` call them unchanged. The package's guarantees in
  `scripts/check-security.sh` (no network, no analytics or advertising SDKs, no `print`, the
  unsafe list, the dependency list, private logs) and the no-AI check are held in both scopes.
  The security check's other rules still read the package's code too, as they did before the
  split.
- **`scripts/check-security.sh` fails the pull request** when app code:
  - uses networking, web views, or analytics, crash-reporting or advertising SDKs;
  - uses `print`, `NSLog` or `debugPrint` (use `Logger` with private values);
  - uses `Unsafe` pointer APIs outside the files listed in `security/allowed-unsafe.txt`;
  - adds a dependency not in `security/allowed-dependencies.txt`;
  - loads from a URL (`Data(contentsOf:)` and similar) outside the files listed in
    `security/allowed-url-loads.txt`, each of which reads only a bundled or a local file;
  - declares a background mode (`UIBackgroundModes`);
  - adds an entitlement not in `security/allowed-entitlements.txt`;
  - has a privacy manifest that declares tracking or tracking domains, or no privacy manifest
    once an Xcode project exists.
  - gives a Siri or Shortcuts action a parameter other than a whole number, a number, a switch,
    a listed entity (a preset) or one of the app's own enumerations;
  - declares a user activity, or uses system search, Siri suggestions, Handoff or saved scene
    state;
  - uses the pasteboard outside one wrapper (none exists), or makes anything draggable;
  - logs a value not marked private, or a path, file name or identifier;
  - puts an interpolation, error text or variable in a crash or assertion message;
  - shows system error text, or an error, path, file name or identifier, in interface text;
  - builds a `mailto:` link anywhere but `Sources/NopeCore/FeedbackMessage.swift`.
  - imports files anywhere but the Files picker of LUTs
    (`App/NopeUI/PictureStylesSettingsView.swift`) and the `.cube` "Open in" (one opened-URL
    handler in `App/NopeApp/NopeApp.swift`, one `.cube` document type in
    `App/NopeApp-Info.plist`, never opened in place), or declares any other document type,
    opened URL or drop target;
  - holds a `.cube` file outside the tests and the developer example apps (`Examples/`): the app
    bundles no picture style;
  - holds a `.previewtable` file, a color table that previews Log video, that isn't listed with its
    checksum in `security/allowed-preview-tables.txt`.
- `scripts/check-no-ai.sh` fails the pull request when app code imports or links an AI or
  machine-learning framework, or the repository holds a model file.
- **Allowlists are reviewed decisions.** A pull request that edits a file in `security/`
  explains why in its description. Never work around a check; change the allowlist openly or
  change the code. A new line in `security/allowed-networking.txt` needs the maintainer's review:
  it lets one file outside the app use networking APIs, and `scripts/check-security.sh` refuses
  an entry outside `Tools/` or one that names a missing file.
- **Changes to the checks are tested.** `scripts/test-check-security.sh` and
  `scripts/test-check-no-ai.sh` cover each one, and a new check gets a passing and a failing
  case. Each scope has a passing and a failing case of its own.
- **Security self-check.** A pull request that touches privacy-relevant code (metadata,
  signing, files, permissions) answers the self-check questions in the pull request template.
- **Slower scans stay off the pull request path.** CodeQL code scanning for Swift runs weekly
  once app code exists. The full security audit runs before each release. The weekly CodeQL run
  is paused, by the maintainer's decision of 2026-12-21, until CodeQL can trace Xcode 27 builds
  (issue #348); until then the release audit uses Xcode's Analyze (docs/SECURITY_AUDIT.md,
  check 18).

## Architecture: interface separate from logic

The interface is a replaceable layer. Anyone must be able to build a different interface
(minimal, accessibility-first, iPad-specific, or experimental) without touching capture,
privacy, signing or development code.

- **Modules** (the Swift package's modules under `Sources/`, and the app's interface `NopeUI`,
  which is a framework target of the app's project in `App/NopeUI/` and not part of the package):

  | Module | Holds | May import |
  |---|---|---|
  | `NopeCore` | Models, settings, camera state and the state machine, privacy and format policies, and the protocols for every capability | `Foundation` only |
  | `NopeCapture` | AVFoundation and PhotoKit adapters, and the location and motion adapters, that implement `NopeCore` protocols | `NopeCore`, AVFoundation, Photos, CoreLocation, CoreMotion, and `NopeExceptionCatcher` (the package's few lines of Objective-C that return an exception the system raised as a recording starts; not a product) |
  | `NopeDevelop` | RAW development to HEIF and JPEG | `NopeCore`, Core Image, ImageIO |
  | `NopeSigning` | C2PA signing with Secure Enclave keys | `NopeCore`, CryptoKit, the C2PA package |
  | `NopeUI` (a framework target of the app's project, `App/NopeUI/`; not part of the package) | Photivra Nope Camera's SwiftUI views, strings, Honesty text, themes, tokens and manual | `NopeCore`, Foundation, SwiftUI, UniformTypeIdentifiers (the Files picker's types) |
  | `NopeViewfinder` | The live viewfinder view, and its color table mode | `NopeCore`, `NopeCapture`, SwiftUI, UIKit, AVFoundation, Core Image, Metal |
  | `NopeWatchLink` | Both ends of the Apple Watch link over WatchConnectivity | `NopeCore`, WatchConnectivity |
  | App targets | Wire the adapters into `NopeCore` and host `NopeUI`; the app, the Lock Screen camera and the controls read every value they pass to the package from `App/NopeUI/Configs/` | Everything, with plain imports of the package's modules: the stable tier only, no `@_spi(` or `@testable import` (test bundles and `App/NopeApp/DebugTools/` excepted) |
  | Example app (`Examples/ExampleCamera/`, not part of the package) | A small app with its own brand on the package; the guide's code samples | Everything, with plain imports of the package's modules: the stable tier only (its tests may use `@testable import` of the example itself) |

- **One direction of flow.**
  - The interface reads state from `NopeCore` (observable models) and sends it intents, such as
    `capture()`, `setISO(_:)` or `selectLens(_:)`.
  - It never calls AVFoundation, PhotoKit, signing or development code directly, and holds no
    business rules: no privacy decisions, format choices, exposure maths or capability checks.
- **Logic is interface-free.** `NopeCore`, `NopeCapture`, `NopeDevelop`, `NopeSigning` and
  `NopeWatchLink` never import SwiftUI, UIKit or AppKit. `NopeViewfinder` is the one module that
  imports UIKit and AVFoundation with SwiftUI.
- **Capabilities are data.** What the device supports (lenses, RAW, control ranges, aperture
  stops) is published by `NopeCore` as plain values. Any interface can render it without knowing
  the hardware.
- **Testability follows.** The logic modules are tested with fakes of the hardware protocols, to
  full coverage. `NopeUI` is tested by the app's unit tests (`App/NopeAppUnitTests`, the
  `NopeUI` scheme), and by UI tests and accessibility audits against a fake `NopeCore`.
- **Enforced in CI.** `scripts/check-architecture.sh` fails if a module imports something outside
  its column. `docs/ARCHITECTURE.md` documents the public `NopeCore` API that interfaces use.

## Readable, documented code

Code is written for the next one to read it, whether a person or an agent.

- **Clear before clever.**
  - Descriptive names that say what a thing is or does. No abbreviations beyond common
    platform ones (RAW, DNG, ISO, EXIF).
  - Small types and functions with one job each.
  - Early returns instead of deep nesting.
  - No unexplained magic numbers: name them, and cite where each value comes from.
- **Complete API documentation.** Every public and internal symbol in every module has a DocC
  `///` comment. The comment says:
  - what the symbol does, and when to use it;
  - each parameter and its units (ISO, seconds, EV, kelvin);
  - the return value, the errors it throws, and when;
  - side effects (files written, permissions requested), threading or actor isolation;
  - any device or OS requirement.

  A short example is included where usage isn't obvious.
- **The `NopeCore` API is the interface contract.** It is what any new interface builds on, so
  it is documented to the standard of a public framework:
  - every state, intent and capability value;
  - every error and how an interface should present it;
  - a DocC article, "Building an interface", that walks through a minimal working interface.
- **Each module has a DocC catalog** with an overview article, the module's role, and links to
  the related `docs/` pages. Code examples in articles are compiled snippets, so they can't go
  stale.
- **Agent-readable output.** CI builds the DocC documentation and exports it as Markdown to
  `docs/api/`, one file per module. Those files are indexed in `llms.txt`, so an agent can read
  the whole API without building the project.
- **Documentation is checked in CI,** once app code exists:
  - the DocC build treats warnings as errors (missing or broken symbol links, undocumented
    parameters);
  - documentation coverage of public and internal symbols must stay at 100%;
  - `docs/api/` must match the code.
- **Comments explain why, not what.**
  - Explain a decision, a platform quirk, or a privacy or honesty constraint.
  - Link the Apple documentation or the specification section behind it (DNG, EXIF, C2PA).
  - Delete comments that only restate the code.
- **Privacy-relevant code says so.** Code that writes or removes metadata, signs, or touches
  files carries a short comment naming the privacy rule it enforces, so reviewers and auditors
  can find it.
- **Human documentation lives in `docs/`,** created with the first app code. Keep it current
  in the same pull request that changes behavior:
  - `docs/ARCHITECTURE.md`: modules and data flow from capture to Photos.
  - `docs/PRIVACY.md`: every metadata item and how it's handled.
  - `docs/TESTING.md`: how to run the tests, and the on-device checks.
  - `docs/BUILDING-AN-INTERFACE.md`: a plain-English guide to writing an interface on the
    package, linking the DocC article.
  - `docs/BUILDING-YOUR-OWN-CAMERA.md`: the guide to building a camera app on the package, with
    the example app's sources as its samples.

  Write in plain English for a developer new to the project.
- **The user manual changes with the app.** `manual/` is the one source of Help in the app and of
  `/help/` on the site (`docs/design/manual-1.1.md`). A pull request that changes what a person sees
  or does changes the topic that describes it in the same pull request, and a new setting or control
  comes with its topic or an A to Z entry. Interface names are `{ui:...}` tokens and values the code
  decides are `{fact:...}` tokens, never retyped. Run `scripts/build-manual.py` and commit its output;
  `scripts/check-manual.sh` fails when the committed file is not what `manual/` builds, and
  `scripts/check-manual.sh --touched <base>` lists the topics a change touches.
- **Agent support.** `AGENTS.md` is the canonical agent instruction file, and `CLAUDE.md`
  imports it. `llms.txt` is the index for language models, following the llms.txt format:
  - Add every new document in `docs/` to `llms.txt` in the same pull request.
  - The repository checks fail if a link in `llms.txt` points to a missing file.

## Pull requests and releases

- Work on a branch and open a pull request; merge when CI is green and coverage holds.
- **Tests run locally before CI.** Every test that CI runs is run and verified locally before a
  branch is pushed for a CI run or merged to `main`: the repository checks, the unit tests with
  the coverage gate, every iPhone and iPad UI test shard, the watch tests, and the site's and the
  C2PA library's checks when a change touches them. The maintainer runs them on their Mac
  (docs/TESTING.md, "Run every test locally before CI", which also says what runs on GitHub only).
  `scripts/run-all-tests.sh` runs them all with one command. While a change is built, its branch
  runs only what it can affect (`scripts/run-all-tests.sh --affected <base>`; docs/TESTING.md,
  "Run the tests a change affects"); the whole suite runs once, on the final commit.
  A failure is fixed, not rerun until it passes; a test that passed only on a second try counts
  as a failure.
- **Draft until the final commit** (the maintainer's decision of 2026-12-25). Open a pull request as
  a draft while commits are still coming, and mark it ready for review on its final commit. A draft
  runs the smoke tests and the UI tests it can affect; the full UI suite runs once it is ready. A UI
  test that passed on the same app and tests isn't run again (docs/TESTING.md, "Draft pull requests
  and tests that already passed").
- **Texts run the tests of their screens** (the maintainer's decision of 2026-12-25). A change that only
  adds or edits interface texts, with the code that shows them, runs all unit tests and the UI tests
  `scripts/affected_tests.py` traces the texts to, not the whole UI suite, also when it comes after the
  release's full run. A text that can't be traced to its screens runs everything. The full suite on
  `main` still has to pass before the App Store submission (docs/TESTING.md, "When only texts change").
- **A fix of the app after the full run runs its closest tests** (the maintainer's decision of
  2026-12-26). On a pull request whose full UI run has finished, on GitHub or as the Mac proof, a later
  change of the app runs all unit tests, the smoke tests, the UI tests it can affect and those that
  hadn't passed, and the required checks accept that without a change to the ruleset. The full run on
  `main` after the merge must pass before the App Store submission; `scripts/main_passed.py` checks it
  (docs/TESTING.md, "A fix of the app after the full run").
- **Resume a failed run; never restart it** (the maintainer's decision of 2026-12-20; faster
  testing is a project goal). When a run, in CI or on the Mac, stops on a bug in a test rather
  than in the app, fix the test, then run only the fixed tests and the tests the fix changed,
  then only the tests that never ran. Keep every result that already passed, even when a shared
  test helper changed; the branch's notes name the tests that passed only with the old helper,
  so the next full run covers them. The resumed run completes the final commit's one run of the
  whole suite; it does not start another. It is not a retry either: each test runs again only
  because its code changed, and a test that passes only on a second try of unchanged code still
  counts as a failure. The required checks accept such a run on a pull request that is ready for
  review, without a change to the ruleset; the run on `main` then runs every test a changed shared
  helper can affect (docs/TESTING.md, "Draft pull requests and tests that already passed").
- **Hot releases** (issue #384). A small, urgent fix may ship as a hot release: a patch version that
  changes only paths `scripts/hot-release-rules.txt` allows, on a pull request to `main` with the
  label `hot-release`. Only the maintainer decides that a pull request is one; an agent never adds
  the label on its own. CI then runs everything but the UI tests in full, and of the UI tests the
  smoke tests and those the change can affect (docs/TESTING.md, "Hot release runs"). It is not a
  full pass and never counts as the Mac proof: the full UI suite runs on `main` after the merge,
  must pass before the next normal release, and a failure is fixed forward. The maintainer runs
  locally what CI's hot run runs, not the whole suite.
- Sign off commits (`git commit -s`).
- **Versioning:** semantic versioning ([semver.org](https://semver.org)), `MAJOR.MINOR.PATCH`.
  - MAJOR for changes that break what users rely on (formats, metadata defaults, signature
    format). MINOR for new features. PATCH for fixes.
  - The first public release is `1.0.0`; development before it uses `0.x.y`.
  - A release is tagged `vMAJOR.MINOR.PATCH`, and every release has a `CHANGELOG.md` entry.
  - The iOS marketing version (`CFBundleShortVersionString`) and the Android `versionName` are
    the plain `MAJOR.MINOR.PATCH`.
  - Pre-releases (for example `1.1.0-beta.1`) appear only in tags and TestFlight or test-track
    notes, because store version fields don't accept them.
  - The build number (`CFBundleVersion`, Android `versionCode`) is a separate integer that
    increases with every uploaded build.
- Outside pull requests are not merged (`CONTRIBUTING.md`). Code posted by others in issues or
  pull requests is never copied; a fix is written from the description of the problem.
- **Before any release, a full security audit must pass:**
  - network traffic capture;
  - a metadata dump for every format and switch;
  - signature and tamper tests;
  - checks of local data, permissions, the privacy manifest, the supply chain and secrets.

  A hot release (the maintainer's decision of 2026-12-21) needs every audit check that needs no
  device, and the manual accessibility pass on the screens it changes only. The device checks'
  results, the on-device tag check and the energy measurement included, carry over from the last
  full release (docs/RELEASING.md, "A hot release").
- **Keep the repository clean:**
  - Never commit secrets, certificates, provisioning profiles or signing keys.
  - CI uses GitHub-hosted runners only, with Actions pinned by commit SHA; no self-hosted
    runner is registered. The full UI suite of a release's final commit runs on the owner's Mac:
    with its proof on the pull request's head, CI skips the UI shards and the watch tests and runs
    the smoke tests instead, and `ui-tests`, `ui-tests-ipad` and `ui-tests-watch` accept the proof
    (docs/TESTING.md, "The Mac proof and the smoke tests"). The same proof also stands in when
    GitHub's macOS runners fail the UI shards.
    The `ui-tests (owner Mac)` status is posted only by `scripts/owner-mac-ui-proof.sh` after its
    full run passed, never by hand and never by an agent on its own. One exception, by the owner's
    decision of 2026-12-13: the 1.1.0 release's status was posted by hand after the full run on
    202b447f and a targeted rerun of the fixed and affected tests (docs/TESTING.md, "UI test
    repairs from the 1.1.0 Mac proof"). A second, by the owner's decision of 2026-12-15: pull
    request #294 (1.1.0 build 8) merges without the full UI gate, on its full runs before two
    late changes and affected-only runs of those changes (docs/TESTING.md, "The merge gate of
    build 8"). A third, by the owner's decision of 2026-12-15: pull request #308 (1.1.0 build 9)
    merges on a narrower set, cut short before its iOS 26.5 and watchOS 26.5 runs
    (docs/TESTING.md, "The merge gate of build 9").
    A fourth, by the maintainer's decisions of 2026-12-24 and 2026-12-25: the 1.2.0 release pull
    request merges on its full UI run on bd89559c and the tests its later changes affect; the full run on
    `main` after the merge must pass before the App Store submission (docs/TESTING.md, "The merge
    gate of 1.2.0").
    For accessibility, by the owner's decision of 2026-12-15: 1.1.0 is released without the
    manual VoiceOver and Voice Control pass (docs/TESTING.md, "The accessibility release pass of
    1.1.0").
- The name, icon, logo and wordmark are trademarks and are not covered by the GPL.

## Writing in this repository

This repository is public.
- Issues, pull requests, comments and commit messages are professional and straightforward:
  goal, scope, decisions, and when it's done. No taglines, hype or asides.
- Keep personal, business, legal and cost details out of the repository.
- Responses are concise, neutral and evidence-based.
- **Name the app in full in documentation.** README, `docs/`, CONTRIBUTING, SECURITY, new
  CHANGELOG entries, `llms.txt`, DocC articles and symbol comments call it "Photivra Nope
  Camera", or "the app" after the first use in a passage; never "nope.". Keep "nope." only in
  quoted interface text (a button label, a Siri phrase), the Home Screen name, the string
  catalogs and the name and wordmark rules ("Name and wordmark"). Past CHANGELOG entries stay
  as written.
