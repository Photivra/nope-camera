# App Store listing drafts

Status: **draft, needs human review.** Nothing here is approved for submission. The English text
is a draft for the maintainer. Version 1.0.0 is listed in English (U.S.) only, `en-US` (issue
#86). The Spanish listings, `es-ES` and `es-MX` from the app's `es` and `es-419` strings, are in
the backlog with the Spanish strings (issue #87); they stay drafts on branch `spanish-1.1.0`, and
every Spanish file needs a native-speaker review before it ships (AGENTS.md, "Localization").

The listing text itself lives in [`store/metadata/<locale>/`](../../store/metadata/README.md)
(AGENTS.md, "Localization"), one file per App Store Connect field, with its review status in
that folder's README. This folder holds the rules, limits and claim table for that text, and
the other submission answers:

| File | What it holds |
|---|---|
| [`store/metadata/`](../../store/metadata/README.md) | Name, subtitle, promotional text, description and keywords: English (`en-US`) for 1.0.0; Spanish (`es-ES`, `es-MX`) in the backlog (issue #87) |
| [`app-privacy-label.md`](app-privacy-label.md) | App Store Connect App Privacy answers ("Data Not Collected") |
| [`accessibility-label.md`](accessibility-label.md) | Accessibility Nutrition Label answers, and the evidence each one needs |
| [`privacy-policy-draft.md`](privacy-policy-draft.md) | The privacy policy, published at `https://nope.photivra.com/privacy/` |
| [`STORE-PAGE-PLAN.md`](STORE-PAGE-PLAN.md) | The product page plan for 1.0.0 (accepted 2026-11-19, every decision as recommended; layout mockups in [`docs/design/store.html`](../design/store.html)): each App Store page feature, screenshot and preview storyboards, the assets to make, the App Store Connect steps and the maintainer's decisions. Section 12 designs the Rate or Review row for the About screen (decided 2026-11-19, built in 1.0.0): a third About link, which opens the App Store's write-review page; the app shows no rating prompt |

## Field limits (App Store Connect)

| Field | Limit | Notes |
|---|---|---|
| Name | 30 characters | "Photivra Nope Camera" (20) in every language; never translated |
| Subtitle | 30 characters | "Unprocessed RAW. Open source." (the maintainer's choice of 2027-01-01 for 1.3.0, 29; until 1.2.0 "Unprocessed RAW. No tracking."); translations keep the same meaning within 30 |
| Promotional text | 170 characters | Can be changed without a new build |
| Description | 4,000 characters | Plain text, no markup |
| Keywords | 100 characters | Comma separated, no spaces needed; words in the name are already indexed, so "camera", "Photivra" and "nope" are left out; no other apps' names |

Source: [App Store Connect: app information](https://developer.apple.com/help/app-store-connect/reference/app-information/)
and [platform version information](https://developer.apple.com/help/app-store-connect/reference/platform-version-information/).

## Rules the text follows

- Positioning from issue #1: easy, with no setup; as little processing as the phone allows; and
  privacy. No comparisons that name other apps.
- Wording from `docs/research/privacy-claims.md` and issue #1, "Wording rules": "as little
  processing as the camera allows" in the listing (owner decision, 2026-11-18), never "zero processing"; the signature "shows whether the
  file has been changed", never that the photo is real or who took it.
- The listing names the app "Photivra Nope Camera", then "the app". "nope." appears only in
  quoted interface text, lowercase with its period in every language; "Photivra" has no period.
- No "tested" or "verified" claims in the listing or the app. What was tested goes in the
  README, `docs/TESTING.md` and the App Review notes below.
- Translations claim no more than the English.
- **Names of other companies' features:** the text may use "Content Credentials", "App Privacy
  Report", "iOS" and "VoiceOver" as plain, factual names (maintainer's decision, 2026-11-12),
  never with their logos. ProRAW, Voice Control and Settings are used the same way.

## Claims and what they depend on

The description describes the planned 1.0 app. As of 2026-11-18, saving to Photos with the
metadata allowlist and fail-closed read-back, HEIF and JPEG development, and Content
Credentials signing, the settings screens (formats and Privacy), the Honesty screen, the Last
Photo viewer and What's in This Photo are merged and tested in the Simulator, **but the release
build is not yet checked on a device**, and the Honesty and privacy wording still needs a fluent
speaker's review. The last photo's details are on What's in This Photo, not on the Honesty screen.
The "Site" column lists the pages of nope.photivra.com that rely on each claim; every text in the site's content files (`site/content/`) names the claim ids it relies on, or `"none"` for a text that relies on no listing claim (C1 to C12, and the 1.1.0 claims below that are recorded): it either states no fact about the app, or its fact is checked against another source (the README.md phrases, the app's Accessibility screen strings, `store/accessibility-status.json`), and the build fails on a text with no claims list or an empty one (`docs/design/nope-site.md`, section 13). Whether `"none"` is right for a sentence is a human review, like the listing itself. **Every claim below must be shipped and verified, on a device where the table says so, before
the listing is submitted; remove any sentence whose feature isn't in the release.**

| # | Claim in the description | Depends on | Verified by | Site |
|---|---|---|---|---|
| C1 | On a lens that can save RAW, single-frame Bayer RAW (DNG), never ProRAW or merged frames | Capture core and saving to Photos (merged; device check pending) | Tag check on a device; `docs/PRIVACY.md` | `/` (the description, word for word) |
| C2 | A lens without unprocessed RAW is labeled before the shot (unless the person turns the marker off) and after it | The "Processed" marker before the shot, on by default and hidden only if the person turns it off, and its processing note (issue #80); the photo's details and, when signed, its manifest after (to confirm) | UI tests (`ProcessedMarkerUITests.swift`); signature check | `/` (the description, word for word); `/support/` |
| C3 | Optional HEIF or JPEG developed by the app from the same RAW, with no tone curve (issue #353), and with noise reduction, sharpening and local tone mapping turned off | `NopeDevelop` (merged; device check pending) | Development tests; output review | `/` (the description, word for word) |
| C4 | No networking code, no network connections, no analytics, ads or accounts | Merged; the C2PA library is built without network features and CI checks the library and the linked app for networking code (`scripts/check-no-networking.sh`) | `docs/SECURITY_AUDIT.md` checks 3, 7 and 8 | `/` (the description, word for word); `/privacy/`; `/support/` |
| C5 | App Privacy Report lists no domains for the app | C4 | Audit check 8 on a device, over 7 days | `/` (the description, word for word); `/support/` |
| C6 | Optional details removed by default; you choose what each photo keeps | Metadata allowlist and fail-closed read-back (merged; device check pending); the Privacy settings screen where you choose (merged; device check pending) | Audit check 9 | `/` (the description, word for word) |
| C7 | Location off by default; Focus on Faces off by default, so autofocus and auto exposure don't follow faces (the listing doesn't say face detection is off: iOS may still detect faces in the viewfinder, as the Honesty screen says) | Location switch off by default; asks for "while using the app" access when turned on; writes latitude, longitude and altitude only (`LocationTagging`, issue #43; device check pending); Focus on Faces off by default (issue #80) | Audit checks 9 and 16; unit tests (`NopeSettingsTests`) | `/` (the description, word for word) |
| C8 | Add-only Photos access; can't see existing photos | Add-only saving (merged; device check pending) | Audit check 16 | `/` (the description, word for word); `/support/` |
| C9 | Signing off by default; when it's on, every photo is signed with a new key, signatures can't link photos, and a signature names the app and its version as the maker, which is not proof (each file certifies its own key, so anyone could make a file that says the same) | Signing off by default (issue #80); `NopeSigning` with C2PA (merged; device check of Secure Enclave signing pending) | Audit check 10; unit tests (`MetadataSettingsTests`) | `/` (the description, word for word); `/support/` |
| C10 | What's in This Photo lists the last photo's details; the Honesty screen says what the device may still do and what no app can remove | What's in This Photo, opened from the last photo (merged); Honesty screen in Settings (merged: what the app never does, what iOS may still do, what no app can remove) | UI tests; human review of `Honesty.xcstrings` | `/` (the description, word for word) |
| C11 | The volume buttons work as a shutter. The listing names no accessibility feature (VoiceOver, Voice Control, text sizes) until the manual pass on an iPhone is recorded in `store/accessibility-status.json`: the site's build refuses a description that does (owner decision, 2026-11-19) | Volume and Camera Control shutter (merged); for any accessibility sentence, every 1.0 screen passing audits and the manual pass (not done) | `accessibility-label.md`; `store/accessibility-status.json` | `/` (the description, word for word); `/support/`; `/accessibility/` |
| C12 | Free and open source under GPL-3.0 | True today | `LICENSE` | `/` (the description, word for word); every page |
| C19 | The Apple Watch app is a remote shutter for the iPhone: take a photo or start a timer; it takes no photos itself ("or start and stop a burst" is not claimed until #181's device check) | Watch remote shutter (1.0.0) | `docs/TESTING.md`, "Apple Watch on a device" (recorded 2026-11-23 and 2026-11-24); for video see C34 | `/` (the description, word for word; the badge line) |
| C21 | The word "cryptographically"; "Anyone can check a signature" | C9; the signing wording of 1.1.0 (#139) | The first-run, guide and Privacy UI tests; `docs/TESTING.md`, "Checking signatures"; **the Honesty wording review (decision 26) on the TestFlight build, pending** | `/` (the description, word for word; the signing section) |
| C22 | A signature covers the file exactly as saved; an edit, or a share that converts the file, removes or breaks it | C9 | `docs/research/privacy-claims.md`, claim 22 (C2PA 2.2, "Hard bindings"); which share routes convert a file is not claimed | `/` (the description, word for word) |
| C24 | Share a copy without its optional details; the picture data is the same; the photo in the library isn't changed | Share without details (#132) | `ShareCopyTests`, `ShareCopyHonestyTests` and `PhotoSaverShareTests` (the copy's tags and picture data, and the photo in the library unchanged); `ShareCopyUITests.swift`; device check 15 (passed simulated; **by hand on a device pending**) | `/` (the description, word for word) |
| C25 | The app's picture in the app switcher is covered | Privacy cover (#136) | `PrivacyCoverUITests.swift`; device check 17, passed on the iPhone (`docs/TESTING.md`, "Device checks 14, 16 and 17 of the 1.1.0 plan: results") | `/` (the description, word for word) |
| C28 | The pronunciation line "Photivra (foh-TIV-ruh, /foʊˈtɪvɹə/)" | #183 | The site build: the description's second line, `site/content/common.json` and the About screen's literal (`AboutScreen.swift`) are the same string | `/`; `/support/` |
| C31 | No AI image processing: "No AI image processing in your RAW photos." and the Honesty entry "No AI Image Processing" (string 328), always scoped to what the app adds | #216 | `scripts/check-no-ai.sh` (no AI or machine-learning framework in the sources or the build); `scripts/check-archive.sh` (none linked in the archive); the store and site checks refuse "No AI" without its scope | `/` (the description, word for word); `/help/honesty-screen/` (the Honesty entry, shortened) |
| C32 | HEIF and JPEG copies are developed by the app "from the same single frame, with no frames merged" (string 329; copies from the RAW, on a lens that can save RAW only) | `NopeDevelop`; the owner's wording of 2026-11-30 | `CopyDevelopmentTests` (one capture request; the copy is developed from the saved photo's RAW data, for RAW with a copy and for a copy only); `NeutralDevelopmentTests` | `/` (the description, word for word); `/help/honesty-screen/` (the Honesty entry, shortened) |
| C33 | Built with AI: most of the code and documentation was written with Claude (Anthropic), following the maintainer's planning direction and rules; each change is checked by the automated tests before it is merged; the GitHub history shows which changes Claude helped write. A site-only claim (the maintainer's decision of 2026-12-15); the app says it from 1.2.0 | The maintainer's decision of 2026-12-15 | The `Co-authored-by: Claude` trailers on the commits of `main`; `AGENTS.md` and `CLAUDE.md`; the required CI checks | `/support/` |
| C34 | Video, in development for 1.3.0: the formats the device records, from ProRes RAW and Apple Log, where available, to HEVC on every lens; standard video marked Processed; the Honesty screen says what the camera still does to each kind; Stabilization off by default; no frames merged by the app; no effects added to the sound, and Sound can be turned off; videos follow the same detail switches as photos; with signing on, each video is signed with a new key; LUTs also change video in the formats marked Processed (HEVC, and ProRes without Log); the Apple Watch app starts and stops a video | #22; `VideoPlan`, `VideoConfig`, `RecordingSaver`, `MovieAllowlist`; the wording of the Honesty screen's section What Video Formats Still Process | `AppConfigurationTests` and the unit tests of `NopeCore`, `NopeCapture` and `NopeSigning`; **the checks on an iPhone (which formats are recorded, the details iOS writes in the file, signing, the LUT, the Apple Watch) pending: none is done yet, and a sentence whose check fails comes out** | `/` (the description, word for word; the video section; the lead and the page description) |

The description deliberately leaves out features planned for 1.0 that are harder to verify or
not built yet (Siri and Shortcuts, lock-screen launch, self-timer, selfie framing), and manual
controls, which are merged but not yet device-checked. Add a sentence for each only after it ships and is verified.

### Added to 1.0.0 on 2026-11-18: pending, no claim yet

These issues joined milestone 1.0.0 on 2026-11-18; #87 has since moved to the backlog. The others are
built, none is checked on a device yet, so the listing (every language, the promotional text and
the keywords) says nothing about them. A sentence is added only after the feature is merged and
passes the checks in the last column; until then each row stays **pending**.

| Issue | Feature | State | Before any listing sentence |
|---|---|---|---|
| #82 | Siri, Shortcuts and assistant actions through App Intents, with Settings › Privacy › Assistant Access (off by default; Ask First: Every Action by default) | Pending: built, device checks not done | Unit tests of each Ask First level against each intent; the entry-point test; the device checks listed in the issue (locked phone, iPhone Mirroring, camera stops off screen); App Shortcuts phrases in English and Spanish; Honesty screen and `docs/PRIVACY.md` describe the setting. Any wording follows "what the app protects" and "what the system controls" in the issue, and never says assistants can't reach the camera |
| #87 | Spanish (`es`, with `es-419` overrides) in the app and the listing | Moved to the backlog: drafts on branch `spanish-1.1.0`, not in 1.0.0; strings added since need translating | `scripts/check-localization.sh` with English and Spanish; native-speaker review of `Honesty.xcstrings` and the `es-ES` and `es-MX` listings. Until then the listing doesn't mention languages |
| #88 | Settings search drawn in red in Night Mode | Pending: built, device checks not done | The all-red pixel check on Settings with search shown; audits in Night Mode |
| #90 | Focus bracketing, each frame a separate signed RAW, never merged | Pending: built (`docs/design/BRACKETING.md`, sections 5 and 8), device checks not done | Unit and UI tests; the per-lens device checks in the design. A sentence may say "never merged" only after the tag check and signature check on bracket frames |
| #95 | Pinch on the viewfinder to switch lenses, with no digital zoom | Pending: built (`docs/design/pinch-lens.md`), device tuning not done | Device tuning of the thresholds; any sentence says "switch lenses", never "zoom" (C1 and "no digital zoom" stay true) |
| #97 | Keep the screen on while the camera is open, off by default | Pending: built, device checks not done | UI tests; an energy profile with it on (`docs/TESTING.md`); any sentence says it is off by default |
| #207 | Zebras and false color, held as claim C33: the last bullet under ONE FRAME. UNPROCESSED RAW. will read "Zebras and false color show the brightness of the live preview while you frame. They measure the preview on the screen, not the RAW file, and change nothing in a saved photo." The site's raw section takes the same sentence, word for word, from the description, with no new `home.json` text | Pending: built (1.1.0, gate `exposure-aids` in `manual/gates.json`), device check not done | `ExposureBandsTests`, `ExposureAidsUITests` and the device check "Zebras and false color on a device (issue #207)" in `docs/TESTING.md`; the Honesty review of the sentence and of the Night Mode legend line. The sentence goes into `description.txt`, and C33 into the claims table above, in the commit that sets the gate to shipped; `scripts/check-site.sh` then checks C33 |

Claims C1 to C12 don't change with these issues, with two notes: C4 and C5 must be rechecked
on the build that includes #82 (App Intents run on the device; Siri itself is Apple's, as the
Honesty screen and the privacy policy already say). C11 is rechecked in Spanish when #87 ships.

### Video sentences held back (1.3.0)

The description doesn't name ProRes RAW, Apple Log or recording to a drive, and the keywords don't
hold `prores` or `log`, until each has worked on an iPhone and the plain use of Apple's format names
in store text is checked. After that, two bullets may join VIDEO, LABELED FOR WHAT IT IS:

- "On iPhones that record it, ProRes RAW keeps the sensor's data for an editor to develop."
- "On iPhones that allow it, record straight to a USB-C drive."

## App Review notes

The text of the App Review Information notes field in App Store Connect for 1.2.0, approved by the
maintainer on 2026-12-26. Update its first section, and anything else that changed, for each
version. Apple doesn't document the `photos-redirect://` address (`docs/TESTING.md`, "On-device
checks").

```text
Photivra Nope Camera is a camera app. No account, sign-in or purchase is needed. Allow camera access, then press the round button to take a photo; iOS then asks for permission to add it to Photos.

NEW IN 1.2.0
- Picture Styles (Settings > Picture Styles): the person can import their own .cube color tables with the system file picker. The app comes with none, downloads none, and reads each file as data. A style changes the HEIF and JPEG copies. With Picture Style in RAW Files on (off by default), the RAW file also holds the style as settings.
- Light Meter: Manual Tools > Light Meter, or the Light Meter control, Siri or Shortcuts.
- Each file is saved as its own photo, so a shot with RAW and HEIF on adds two photos to Photos.

NO NETWORK
The app contains no networking code and opens no network connection. The links on the About screen leave the app only when tapped: the privacy policy, the source code, the build's source commit and Report a Problem open in the browser, Send Feedback opens the mail app, and Rate or Review opens the App Store. The app never asks for a rating.

PERMISSIONS
- Camera: asked before the camera first opens.
- Photos: add-only. The app can't read the library. The Last Photo button can open the Photos app (photos-redirect://); it only brings Photos to the front.
- Location: off by default, asked only when Location is turned on in Settings > Details in Each Photo.

SIGNING
Off by default. When it is on, each photo is signed with Content Credentials (C2PA), with a new key made on the device.

DEVICES
On a lens that can't save Bayer RAW, the app says so before the photo is taken and saves a HEIF. The Apple Watch app is a remote shutter: it needs the iPhone app open on the camera screen.

SCREENSHOTS
The camera screenshots were made in the Simulator, with a photo taken by the developer in place of the live camera picture. The description says so.
```

For TestFlight's What to Test: TestFlight itself collects crash reports, usage and feedback with
screenshots. The privacy statements in the app and the listing describe the App Store build.

## Other App Store Connect fields (maintainer)

- **Privacy policy URL:** required even with no data collected:
  `https://nope.photivra.com/privacy/`, the page the maintainer publishes from
  `privacy-policy-draft.md`. The app's About screen links to the same address (App Review
  Guideline 5.1.1(i)); it opens in the browser.
- **Support URL:** required: `https://nope.photivra.com/support/`, a page the maintainer publishes
  on the same site as the privacy policy.
- **Description, store only:** App Store Connect's description adds one last line that isn't in `store/metadata/en-US/description.txt`, because the website shows that file word for word and has no screenshots: "The camera screenshots show a photo taken by the developer in place of the live camera picture." The camera screenshots are made in the Simulator with the developer's photo as the viewfinder picture (decided 2026-11-23). It also leaves out the phonetic spelling after "foh-TIV-ruh": App Store Connect refuses those letters as invalid characters (seen 2026-12-26).
- **Copyright:** "2026 Shackelford Creative, LLC" (`store/metadata/en-US/copyright.txt`), the copyright holder named in `NOTICE`. The field holds the years and the holder, without the sign, which the App Store adds: "2026" while the release's year is 2026, then "2026–2027" and so on, with an en dash and no spaces (issue #209; `docs/design/release-1.1.md`, section 43). The last year is the year of the release, the date of its `CHANGELOG.md` entry, so the field changes only with a new version. `scripts/set-copyright-year.sh` writes it with `NOTICE`, the app's bundled notice and `README.md`; `scripts/check-store.sh` checks its form and `scripts/check-repo.sh` that its year matches the others and the release.
- **Category:** Photo & Video.
- **Age rating:** the questionnaire answers are all "None" for an app with no user-generated
  content shown, no web access and no purchases (to confirm in App Store Connect).
- **Export compliance: No** (maintainer's decision, 2026-11-12). The app uses cryptography only
  to sign photos (authentication and integrity), through the operating system's CryptoKit and
  the C2PA library, and encrypts no data, so it is exempt. The app's Info.plist should set
  `ITSAppUsesNonExemptEncryption` to `NO`, so App Store Connect doesn't ask for
  each build.
  Recheck if any release adds encryption of data. See Apple's
  [export compliance overview](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance)
  and [Complying with encryption export regulations](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations).
