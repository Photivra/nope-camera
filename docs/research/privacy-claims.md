# Research: privacy claims and their sources

Status: research, 2026-11-11 (iOS/iPadOS 27, Android 17). No code. This is not legal advice. Every privacy statement Photivra Nope Camera makes in the app, the store listings or the privacy policy must use the wording below (or stronger evidence) and cite these sources. **Confirmed** = an authoritative source states it. **Inferred** = consistent with the sources but not stated; verify on a device before shipping the wording.

## Claims, verdicts and wording

| # | Claim | Verdict | Wording to use |
|---|---|---|---|
| 1 | The app never connects to the internet | Confirmed for the app; the check has limits | "nope. contains no networking code and makes no network connections. To check, turn on App Privacy Report (Settings › Privacy & Security). It lists every domain an app contacts during the last 7 days, starting from when you turn it on. Photivra Nope Camera should list none. iOS itself, for example iCloud Photos, makes its own connections." |
| 2 | Android: no `INTERNET` permission means no network access | Confirmed for the app's own process | "nope. doesn't request Android's internet permission, so it can't open network connections. You can see this in its permission list." |
| 3 | App Store label "Data Not Collected" | Correct | Declare "Data Not Collected". Apple's own opt-in analytics are Apple's collection, not the developer's. |
| 4 | Google Play: no data collected or shared | Correct; the Data safety form and a privacy policy are still required | Same |
| 5 | Privacy manifest | Required | `NSPrivacyTracking` false; no tracking domains; no collected data types; required-reason codes below |
| 6 | The app can't read the photo library | Confirmed (add-only access) | "nope. can only add photos to your library. iOS doesn't let it see your existing photos." |
| 7 | Location only when the switch is on | Confirmed for the prompt and indicator; GPS behavior inferred | "Location is off by default. If you turn it on, iOS asks your permission and shows the location arrow while nope. uses it." Altitude only when iOS reports one; no location before iOS has a position or from the Lock Screen camera (`docs/PRIVACY.md`, "Location"). Say "nope. never sends your location anywhere" (claim 23). |
| 8 | Hidden metadata can link photos | Confirmed (tag definitions) | List the specific tags removed (see below) |
| 9 | A sensor noise fingerprint can't be removed | Confirmed (peer-reviewed) | "Every camera sensor leaves a faint, unique noise pattern. With enough of your photos, forensic tools can match them to the same camera. No app can fully remove it." |
| 10 | Enhanced Visual Search | Mechanism confirmed; whether it's on by default is not stated by Apple | "Photos may privately compare landmark regions with Apple's servers (Enhanced Visual Search). You can turn it off in Settings › Apps › Photos." Don't say "on by default" unless it's verified on a device. |
| 11 | iCloud encryption | Confirmed | "With standard protection, Apple holds the keys to iCloud Photos. With Advanced Data Protection, only your devices do. Some photo metadata and Shared Albums stay under standard protection." |
| 12 | Share with App Developers | Confirmed, with nuance | "If you opt in, Apple may share aggregated, non-identifying crash and usage statistics with developers. They never include your photos." |
| 13 | Photos' on-device analysis | Confirmed | Use Apple's wording: Photos uses on-device analysis to recognize people and pets and to classify scenes. Names you give people sync through iCloud. |
| 14 | Sharing from Photos | Confirmed: **location is included by default** | "When you share from Photos, location is included unless you turn it off under Options. Other details, such as the date and device model, may still be sent." |
| 15 | App Store build versus the source | Essentially accurate (inferred from App Store distribution) | "Apple encrypts and re-signs App Store apps, so there's no standard way to confirm a download was built from our public source. On Android, F-Droid verifies reproducible builds." |
| 16 | Face framing stays on the device | Inferred; Apple's Vision documentation doesn't say "on device" | "Face framing uses Apple's Vision framework on your iPhone, and nope. makes no network connections." Never quote Apple as saying "on device". |
| 17 | A privacy policy | Required by both stores, even for apps that collect no data | A privacy policy link in the App Store and Google Play listings, and inside the app |
| 18 | Face detection for autofocus | Mechanism confirmed in `AVCaptureDevice.h`: face-driven autofocus is on by default for apps linked on or after iOS 15.4 when the camera supports autofocus (`isFaceDrivenAutoFocusEnabled`); the app turns it and face-driven auto exposure off unless the person turns Face Detection on (off by default, issue #80); the app never reads face results (it has no metadata output) | "Face Detection is off unless you turn it on in nope.'s settings. With it on, iOS may detect faces in the viewfinder to decide where to focus and how to expose. The app doesn't read or save which faces it found." Don't say faces leave no trace in the file until item 9 below is checked: EXIF `SubjectArea` is kept when the exposure settings switch is on. |
| 19 | The Apple Watch app sends only commands and short status (issue #63) | Confirmed for the app's messages (`NopeCore` `WatchMessageCoding` encodes only the command and status enums; unit tests) and its binary (`scripts/check-no-networking.sh` on the watch app). How watchOS and iOS carry WatchConnectivity messages between the paired devices isn't described in Apple's WatchConnectivity documentation, so the wording doesn't name a transport | "Photivra Nope Camera on Apple Watch sends only your commands, such as the shutter and the delay, to the app on your iPhone, and gets back only short status, such as "Saved and signed". No photos, videos or photo details go to the watch. Of a video, it gets only the length and whether it is signed. watchOS and iOS carry these messages between your paired devices in their own way; the app opens no network connection." Don't say "Bluetooth only" or "never over the internet" for the system's link. |
| 20 | Photos and other apps develop a RAW their own way | Confirmed in kind: a DNG holds sensor data that each viewer develops (the DNG specification's purpose; `CIRAWFilter` is one such development); what Photos applies isn't documented | "Photos and other apps develop a RAW their own way when they show it. The file doesn't change." Don't name the steps Photos applies. |
| 21 | Photos records when a photo was added and which app added it | Inferred; to confirm on a device in Photos' info panel for a photo saved with every detail off | "Photos keeps its own record of when each photo or video was added and which app added it. That record isn't in the file, and Photivra Nope Camera can't change it." |
| 22 | Edits and converting shares break a signature | Confirmed: a C2PA hard binding covers the file's bytes (C2PA 2.2, "Hard bindings"), so any re-encoding changes the hash; `docs/PRIVACY.md`, "Content Credentials" | "A signature covers the file exactly as nope. saved it. An edit, or sharing in a way that converts the file, removes or breaks it. To keep it, share the original file." Which share paths convert the file is a device check (item 6 below). |
| 23 | iOS may use Apple's servers to find the location | Confirmed: Location Services uses GPS, Bluetooth, crowd-sourced Wi-Fi hotspot and cell tower locations, and the device sends anonymous, encrypted geotagged hotspot and tower data to Apple (Apple, "Location Services & Privacy") | "With Location on, iOS works out where you are from GPS, nearby Wi-Fi networks and cell towers, and it may exchange data with Apple to do that. Photivra Nope Camera receives only the location iOS reports." Say "nope. never sends your location anywhere", not "the location is never sent anywhere". |
| 24 | Siri may send requests to Apple | Confirmed with "may": Apple's Siri privacy page says requests are processed on the device where possible and may otherwise be sent to Apple | "When you ask Siri to use Photivra Nope Camera, Siri may send your request to Apple." |
| 25 | iOS may show a Live Activity on other devices | Confirmed in kind: Apple documents Live Activities in the Apple Watch Smart Stack (watchOS 11), in CarPlay and on a Mac; which of them shows this app's activity isn't checked | "iOS may also show Photivra Nope Camera's Live Activity on a paired Apple Watch, in CarPlay or on a Mac. It shows only counts and status, never a photo or its details." Keep "may". |
| 26 | How Apple Watch messages travel | Not documented by Apple for WatchConnectivity (claim 19); Apple Watch can stay connected to its iPhone over Wi-Fi or cellular when Bluetooth isn't in reach (Apple Watch User Guide) | "watchOS and iOS decide how messages travel between your Apple Watch and iPhone. When the two aren't near each other, the system may carry them over Wi-Fi or a cellular network." Don't name a transport for the app's messages. |
| 27 | iOS keeps its own record of app use | Confirmed: Screen Time reports app use, and Siri Suggestions learn from how apps are used (Apple support) | "iOS keeps its own record of when you use any app, for Screen Time and suggestions." |
| 28 | Even a RAW has passed through the camera's electronics | Confirmed in kind: the sensor's readout, analog gain and conversion happen in the camera before any app receives a buffer; which other steps an iPhone applies before handing over RAW isn't documented | "Even a RAW has passed through the camera's own electronics before any app gets it." Never "no processing". |
| 29 | With add-only access, iOS doesn't let the app see or change what is in the library (the Honesty entry Your Photo Library Is Never Read, docs/design/device-feedback-1.0.md, section 1) | The "see" part is claim 6. Whether "change" matches Apple's description of add-only access (`PHAccessLevel.addOnly`) is for the Honesty review to confirm against that page before release; until then the wording is a draft | "nope. asks only for permission to add photos. With that permission, iOS doesn't let the app see or change what is in your library. The small pictures the app shows of the photos you just took are kept in memory only, until the app closes. So each time the app opens, the Last Photo spot starts with a button that opens the Photos app." "In memory only" repeats docs/PRIVACY.md, "Last photo and its details", and changes with it. Don't widen it to "keeps no copy" without checking the files kept for Try Again after a failed save. |
| 30 | The App Store gives the developer totals from Apple's own records (string 176, beside Share with App Developers) | Confirmed: App Analytics reports downloads and product page impressions from App Store records, and usage data only from people who agreed to share it (Apple, "App Analytics", read 2026-12-07) | "The App Store gives the developer totals from Apple's own records, such as how many times the app was viewed in the store and downloaded. The app itself sends nothing." Don't name other figures. |
| 31 | Copies outside the app are out of its reach (string 116) | Confirmed in kind: add-only access (claim 6) lets the app add photos, not read or delete them, and a shared file is held by whoever received it | "A copy you shared, or saved somewhere else, is held by the person, app or service that has it. Photivra Nope Camera can't reach, change or delete it." |
| 32 | Local backups aren't encrypted by default (string 117) | Confirmed: "Your backup isn't encrypted by default", with the option Encrypt local backup (Apple, "About encrypted backups", read 2026-12-07) | "A backup of this iPhone to a Mac or PC is not encrypted unless you select Encrypt local backup." Only this sentence; the draft's second sentence had no source. |
| 33 | An update can do what the app can do (string 118) | Confirmed in kind: an update runs with the same entitlements and the same data container as the version it replaces; App Store review is the only check | "An update to Photivra Nope Camera can read everything the app can read, and could add a network connection this version does not have. The app can't protect against its own updates." |
| 34 | No AI image processing (string 328) | Confirmed for the app's own code: `scripts/check-no-ai.sh` (issue #216) fails on any use of Core ML, Vision, Natural Language, Speech, Sound Analysis, Create ML or Foundation Models; on a lens that can't save RAW the phone's processing comes first and isn't documented | Design string 328, the Honesty entry No AI Image Processing. Never say a photo from a lens that can't save RAW is free of the phone's processing. |
| 35 | Each HEIF or JPEG copy is developed from the one frame captured (string 329) | Confirmed by test: `Tests/NopeCoreTests/CopyDevelopmentTests.swift` (one capture request per photo; every copy starts from its RAW data; Astro frames saved in exactly the chosen formats) | "the app develops each copy from the same single frame, with no frames merged" |
| 36 | Sharing sends the file as saved or a stripped copy (string 119) | Confirmed by the share tests in the simulator (device check 15); by hand on a device not yet | "Share in Photivra Nope Camera sends the file as saved, or a copy without optional details, as you choose in When Sharing. The app you send it to may rename it or add its own details." Verify on TestFlight. |
| 37 | The Lock Screen camera uses a copy of the settings (string 120, design 39.6) | Confirmed in code: the extension reads the settings the app sends it, and Settings shows the not-arrived note when the app knows a send failed | "The Lock Screen camera uses a copy of your settings. Photivra Nope Camera sends it each change, and Settings tells you when it knows one has not arrived." Verify on TestFlight. |
| 38 | What the app leaves on the device (string 121) | Partly confirmed: the container scan after use (device check 16) found only the settings; the scan can't see Spotlight or the clipboard from outside the device | "Photivra Nope Camera keeps your settings. It adds nothing about your photos and videos to system search or the clipboard, and removes its temporary files after each save and share, or the next time it opens if it was closed before that." Verify Spotlight and the clipboard on TestFlight. |
| 39 | The preview inside a RAW file (string 147) | Confirmed in the simulator (device check 19): the DNG's preview is developed from the same RAW data and carries no tags of its own; Finder by hand not yet | "Each RAW file holds a small preview picture, made from the same RAW data, so file browsers can show a thumbnail, unless you turn off Preview in RAW Files under Details in Each File. The preview is processed; the RAW data is not. The preview holds no details of its own, and a signature covers it with the rest of the file." Verify on TestFlight. |
| 40 | What the camera still does to Apple Log and standard video (issue #22) | Partly confirmed: `Sources/NopeCapture/SystemVideo.swift` records with the system's movie output, which writes finished frames to a file; Log in HEVC is written by the app from the frames the camera gives (`VideoSessionConfiguration.writesUnmodifiedFrames`), unchanged but for the encoding. Assumption: AVFoundation documents no switch for the camera's noise reduction in video; check it against the SDK's headers before the release. Not measured on a device | The entries Apple Log, Apple Log 2 and HEVC · Processed on the Honesty screen. Keep "the app can't turn that off"; never say that a video is unprocessed. |
| 41 | Stabilization is asked for only with its switch on, and video HDR is kept off (issue #22) | Confirmed in code: `SystemVideo.swift` turns the automatic choice of video HDR off and then HDR itself, and the stabilization mode follows the plan. A device check (docs/TESTING.md) is open | "Photivra Nope Camera keeps video HDR off and never merges frames itself. The camera's own noise reduction may use more than one frame, and the app can't turn that off." |
| 42 | The sound of a video, and when the microphone is used (issue #22) | Confirmed in code: wind noise removal is turned off where iOS allows it, and the audio session runs only in Video with Sound on (`Sources/NopeCapture/SystemVideo.swift`, `Tests/NopeCoreTests/SoundModelTests.swift`). What iOS itself does to the sound isn't documented, and the text says so | The entries Video Sound and The Microphone Is Used Only in Video. Keep "iOS may still process the sound". |
| 43 | A recording is a temporary file first, and one on a drive stays there (issues #22 and #251) | Confirmed by test: `Tests/NopeCoreTests/RecordingSaverTests.swift` (the temporary file is deleted after a save and after a failure) and `ExternalDriveTests.swift`. Pulling a drive during a recording is a device check that is open | The entries A Video Is a Temporary File First and Videos on a Drive. |
| 44 | A video from the Lock Screen camera (issue #22) | Confirmed by test that its temporary file is asked for as readable while locked (`Tests/NopeCoreTests/VideoModelTests.swift`). What iOS lets the camera finish after it is closed is a device check that is open (docs/TESTING.md, "Video from the Lock Screen camera on a device") | The entry Videos From the Lock Screen. Keep "may be lost". |

## Notes

1. **App Privacy Report** (iOS 15.2+) shows:
   - data and sensor access (camera, photos, location and others);
   - network activity and the domains contacted.

   It covers the last 7 days, and only from when it's turned on. It's stored on the device, encrypted. Apple doesn't say whether system services acting on an app's behalf are attributed to that app (inferred: they aren't). The app will appear for Camera, Photos and, when switched on, Location. That is access, not collection.
2. **Android:** `INTERNET` is a normal permission, granted at install, and users can't toggle it.
   - **Other apps can still go online:** an intent can hand a task to another app that does, for example opening a link in the browser. That's expected.
   - **Audit the merged manifest:** a library can add `INTERNET` to the build.
   - **Without the permission,** web views and the download manager can't fetch content.
3. **"Collect"** (Apple): transmitting data off the device in a way the developer or partners can access beyond real-time servicing. Data processed only on the device isn't collected. "You are not responsible for disclosing data collected by Apple."
4. **Google Play:**
   - "Collection" means transmitting data off the device, and "sharing" means transferring it to a third party.
   - Data handled only on the device is exempt.
   - Every app must complete the Data safety form and link a privacy policy.
5. **Required-reason codes:** these are from third-party copies of Apple's list. Recheck them against Apple's page before submission.
   - `UserDefaults`: CA92.1.
   - File timestamps: C617.1. Use DDA9.1 only if timestamps are shown to the user.
   - Disk space: E174.1, for the check before writing and the out-of-storage message.
   - System boot time: 35F9.1, for elapsed-time measurement.

   The C2PA library ships its own manifest if it uses any of these.
6. **Add-only access** (`PHAccessLevel.addOnly`, iOS 14+): the app can add assets but can't read or fetch the library, inferred to include **its own saved photos**. So:
   - "What's in your last photo" and the thumbnail must come from data kept in memory when the photo was saved, never from the library.
   - After the app quits, that data is gone.
7. **Location:**
   - **The prompt:** Allow Once, Allow While Using App or Don't Allow, plus Precise Location. iOS shows the location arrow during use.
   - **GPS in files:** the capture APIs are believed to write GPS only when the app supplies it. Verify on a device.
8. **Tags that can identify a device or link photos** (from the ExifTool tag tables):
   - **Apple maker notes:** RunTime (uptime since restart), AccelerationVector, BurstUUID, ContentIdentifier (pairs a Live Photo), ImageUniqueID, ImageCaptureRequestID, PhotoIdentifier, plus camera details.
   - **Standard EXIF and DNG:** Make, Model, LensMake, LensModel, Software, HostComputer, OffsetTime\*, ImageUniqueID (0xA420), BodySerialNumber, LensSerialNumber, CameraSerialNumber, RawDataUniqueID, UniqueCameraModel.
   - **XMP:** DocumentID and InstanceID.

   Verify what the app's output actually contains with `exiftool -a -G1 -u`.
9. **The noise fingerprint (PRNU):**
   - Lukáš, Fridrich and Goljan, "Digital Camera Identification from Sensor Pattern Noise", IEEE TIFS 1(2), 2006, doi:10.1109/TIFS.2006.873602.
   - Chen et al., "Determining Image Origin and Integrity Using Sensor Noise", IEEE TIFS 3(1), 2008, doi:10.1109/TIFS.2007.916285.
   - Shullani et al., "VISION" smartphone dataset, EURASIP JIS 2017:15.
   - Inferred: a minimally processed RAW keeps the fingerprint more strongly than a processed photo.
10. **Enhanced Visual Search:**
    - **Apple's description:** an on-device model finds a region that may be a landmark and computes an embedding. The embedding is quantized and homomorphically encrypted, and sent through a third-party relay that hides the IP address, with decoy queries. The server works only on ciphertext.
    - **The default:** Apple's privacy page doesn't state it, so verify on a reset device.
11. **iCloud:** under standard protection, keys are held in Apple data centers. Under Advanced Data Protection, Photos is end-to-end encrypted. Some Photos metadata and Shared Albums aren't.
12. **Share with App Developers:** set in Settings › Privacy & Security › Analytics & Improvements. It's off when iPhone Analytics is off. Developers get aggregated or non-identifying crash and usage data.
14. **Sharing:** sharing from Photos includes metadata such as date, location and device. Location can be turned off under Options. "All Photos Data" (the original file) is a separate switch. What else is stripped isn't documented, so verify on a device.
15. **Reproducible builds:** F-Droid publishes a developer-signed APK only when its own build from source matches. App Store binaries are encrypted and re-signed by Apple.

## Changes this makes to the design

- **The "last photo" details and the thumbnail** come from memory at save time, not from Photos. The empty state means "no photo saved since Photivra Nope Camera opened".
- **Wording:** the Honesty screen's App Privacy Report line says "from when you turn it on, for the last 7 days". The Enhanced Visual Search line says "may", not "on by default". The sharing line says location is included unless turned off under Options.
- **A privacy policy link** is on the About screen (`https://nope.photivra.com/privacy/`, opened in the browser) and in the store listing, as App Review Guideline 5.1.1(i) asks. With the source code, the app has two links.
- **Face framing** is described without attributing "on device" to Apple.

## Must verify on a device

1. App Privacy Report: no domains for the app after a week of use, while camera, photos and location accesses are recorded.
2. ExifTool on DNG, HEIF and JPEG output, before and after stripping, for every switch combination.
3. With location off there's no GPS block in any output. With it on, the prompt and the arrow appear.
4. With add-only access, a library fetch returns nothing, including the app's own photos.
5. Whether Enhanced Visual Search is on by default on a freshly reset device.
6. The share sheet's Options defaults, and what metadata survives AirDrop, Messages and Mail.
7. Android: the merged manifest has no `INTERNET`, and the permission views show none.
8. The Xcode privacy report shows no missing required-reason warnings on upload.
9. With a face in the frame and the exposure settings switch on, what EXIF `SubjectArea` holds in the saved files (a focus area, or a face rectangle).
10. Photos' info panel for a photo saved with every detail off: the date, the file name and any "saved from" line (claim 21).
11. Whether a signature survives AirDrop with Options at their defaults, AirDrop with All Photos Data, Messages and Mail (claim 22).

## Sources

- **Apple support and legal pages:**
  - [App Privacy Report](https://support.apple.com/en-us/102188)
  - [Location Services](https://support.apple.com/en-us/102515)
  - [iCloud data security overview](https://support.apple.com/en-us/102651)
  - [Photos and privacy](https://www.apple.com/legal/privacy/data/en/photos/)
  - [App analytics and privacy](https://www.apple.com/legal/privacy/data/en/app-analytics/)
  - [Sharing photos on iPhone](https://support.apple.com/guide/iphone/share-photos-and-videos-iphf28f17237/ios)
  - [Location metadata in Photos](https://support.apple.com/guide/personal-safety/manage-location-metadata-in-photos-ips0d7a5df82/web)
  - [Ask Siri, Dictation & Privacy](https://www.apple.com/legal/privacy/data/en/ask-siri-dictation/)
  - [Apple Watch User Guide](https://support.apple.com/guide/watch/welcome/watchos)
  - [About encrypted backups](https://support.apple.com/en-us/108353) (claim 32, read 2026-12-07)
- **Specifications:** C2PA 2.2, "Hard bindings"
- **Apple developer pages:**
  - [App privacy details](https://developer.apple.com/app-store/app-privacy-details/)
  - [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (5.1.1)
  - [Required-reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
  - [PHAccessLevel.addOnly](https://developer.apple.com/documentation/photokit/phaccesslevel/addonly)
  - [App Analytics](https://developer.apple.com/app-store/app-analytics/) (claim 30, read 2026-12-07)
  - [Apple ML research: homomorphic encryption](https://machinelearning.apple.com/research/homomorphic-encryption)
- **Android and Google Play:**
  - [Android INTERNET permission](https://developer.android.com/reference/android/Manifest.permission#INTERNET)
  - [Google Play Data safety](https://support.google.com/googleplay/android-developer/answer/10787469)
- **Metadata tags:** [ExifTool Apple tags](https://exiftool.org/TagNames/Apple.html), [ExifTool EXIF tags](https://exiftool.org/TagNames/EXIF.html)
- **Builds:** [F-Droid reproducible builds](https://f-droid.org/docs/Reproducible_Builds/)
- **Papers:** Lukáš et al. 2006; Chen et al. 2008; Shullani et al. 2017 (see note 9)
