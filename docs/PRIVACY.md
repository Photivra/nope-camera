# Privacy

How Photivra Nope Camera handles every metadata item it writes or removes. Status: in development.
The app saves photos to Photos with metadata built from the allowlist below and checked by reading
each file back, and signs them only when the person turns signing on. The list follows issue #1, "Privacy"; the saved files are
**still to be confirmed by the device tag check** (issue #1, step 2; "Device checks" below). Wording
for any user-facing claim comes from
[`docs/research/privacy-claims.md`](research/privacy-claims.md).

## What the app does today

- **Network:** none. The app contains no networking code; `scripts/check-security.sh` fails a
  pull request that adds any.
- **Data collected:** none. `PrivacyInfo.xcprivacy` declares no tracking, no tracking domains and
  no collected data types. It declares four required-reason API categories: `UserDefaults`
  (`CA92.1` and `1C8F.1`), for the settings below; system boot time (`35F9.1`), because
  `ProcessInfo.systemUptime` throttles the exposure readings; disk space (`E174.1` and
  `85F4.1`), for the low storage warning and the number of photos that fit (issue #44), and for the room
  the two files of a video with a LUT need while they are saved; and file
  timestamps (`C617.1`, files inside the app's container), because the C2PA library's Rust
  standard library imports `stat` and `fstat`; the only files the library can reach in the app
  are its own temporary files (issue #314). The Lock Screen camera's manifest declares `UserDefaults` with `CA92.1`,
  system boot time, file timestamps, and disk space with `E174.1` alone: a time-lapse stops before the
  storage is full (issue #22), and the two files of a video need room while they are saved; the controls
  extension's declares `UserDefaults` with `1C8F.1`, and the watch app's `UserDefaults` with
  `CA92.1` (`docs/SECURITY_AUDIT.md`, check 6). `scripts/check-archive.sh` fails a release
  archive whose binaries use a category their manifest doesn't declare, or the reverse.
- **Permissions:** the usage strings for the camera (`NSCameraUsageDescription`) and add-only
  Photos access (`NSPhotoLibraryAddUsageDescription`) are present and localized. The app asks
  for camera access when the person presses "Allow Camera Access", and for add-only Photos access
  the first time it saves a photo (`PHPhotoLibrary.requestAuthorization(for: .addOnly)`). Add-only
  access can't read the library. Location ("while using the app" only,
  `NSLocationWhenInUseUsageDescription`) is asked for only when the person turns on the Location
  switch, and never in the background (see "Location").
  Microphone access (`NSMicrophoneUsageDescription`) is asked for only when the camera first
  changes to Video with Sound on, never in Photo and never with Sound off; without it, videos are
  recorded without sound (issue #22). The microphone is used while the camera runs in Video with
  Sound on, also before a recording starts, so the level meter can show the sound; that sound is
  measured, played to headphones if Headphone Monitoring is on, and never kept. The names of
  microphones are shown in Settings only. The chosen microphone's identifier and
  direction are stored with the app's settings, and in a preset; no name, identifier or direction is written into a video or a log.
  iOS processes the sound before the app receives it. The app asks for the least of that
  (`AVAudioSession.Mode.measurement`) unless the person turns on Settings › Video › iOS Sound
  Processing, off by default (the maintainer's decision of 2026-12-29), which asks for iOS's
  processing for video recording; the app can ask, and can't check what iOS then does.
- **External drives (1.3.0, in development; issue #251):** with Settings › Video › Save To set to a
  drive, a recording is written to that drive and nowhere else: not to the device, and not to Photos.
  iOS asks for access to drives only after a tap on Record to a Drive… there. iOS chooses the file's
  place in the drive's `DCIM` folder and gives the app access to that file alone; the app can't list
  or read anything else on the drive. The same check, copy and signing as for every video happen on
  the drive, and a file that fails its check is deleted from it. **What the app can't do:** when the
  drive is removed during a recording or its save, the unfinished file, or a copy being made, stays on
  the drive. It wasn't checked, so it may hold details that are switched off, and the app can't reach
  it again. The same holds when iOS closes the app during a recording. The camera says that the drive
  was removed and that the video wasn't checked. A drive's file system can keep times of its own for
  each file, whatever Date and Time Taken says, as for photos below; Help says so for both. While
  the chosen drive isn't connected, a recording is written and saved as with no drive chosen: to the
  temporary file and then Photos, and the camera and Settings say so. The
  drive's identifier is stored with the app's settings, and in a preset; neither it nor the drive's
  name is written into a video or a log.
- **Photos on an external drive (1.3.0, in development; issue #251):** with Settings › Save To
  set to a drive, a photo's files are written to that drive and not to Photos. Each file is finished,
  read back and signed in memory first, as for Photos, so nothing unchecked is written, and the drive
  gets no temporary copy. iOS chooses the files' place and gives the app access to those files alone, as
  for videos. When the drive isn't connected, isn't allowed or doesn't take every file of the photo, the
  app deletes what it wrote, saves the photo to Photos and says so on the camera. **What the app can't
  do:** when the drive is removed while a photo is being written, part of a checked file can stay on it.
  A drive's file system can keep times of its own for each file, whatever Date and Time Taken says; what
  each one shows isn't checked yet (docs/TESTING.md, "Photos on an external drive"). The drive's
  identifier is stored with the app's settings, and in a preset, but not in the Lock Screen camera's
  copy: that camera always saves to Photos.
- **Videos (1.3.0, in development; issue #22):** a recording is written to a file in the app's own
  temporary folder, because a video doesn't fit in memory. Settings › Video › Finish Saving While
  Locked decides the file's protection. On, the default (the maintainer's decision of 2026-12-23), it
  is in `tmp/NopeRecordingWhileLocked` and is encrypted until the device is first unlocked after it
  starts (`completeUntilFirstUserAuthentication`), as the second file of a RAW pair is: if the device
  locks while the video is still being saved, the app can read the file and go on, for as long as iOS
  lets it run. Off, it is in `tmp/NopeRecording` and can't be opened by anything once it is closed and
  the device is locked (`completeUnlessOpen`), so a video still being saved then may be lost.
  **Assumption:** this is Apple's description of the protection classes; it isn't checked on a device
  yet (VS4). The same protection covers the copies below. When the
  recording ends, every box and metadata item of the file, and the names its handlers and encoder
  carry, is read back against the video
  allowlist (`MovieAllowlist`; see "Videos" under "Metadata plan"). If it holds an entry the app
  leaves out, or needs its timecode, the system's movie writer copies the same picture and sound
  into a new file without it, and the copy is read back in the same way. If the entry is still
  there, the app names it and asks whether to keep the video. If the app closes before the
  person answers, a video on the device is deleted, and a video on a drive stays there as it was
  recorded. With a LUT in use, a recording of standard video (HEVC or ProRes 422) is
  written through the LUT by the app itself, into the same folder and under the same check; with Also Save
  Unmodified on, a second file without it is recorded beside it, and both are checked. If neither passes, nothing is saved and
  the camera says so. With Sign Each File on, a signed copy is then written to the same folder and
  read back; it may add the Content Credentials box and nothing else, or the unsigned video is saved
  and the camera says so (see "Content Credentials"). The file to save is moved into Photos with
  add-only access, and any other is deleted. Whatever happens, no file is kept, and the folder is
  emptied when the app is next opened. A ProRes recording that uses Pro Video Storage, the space
  set aside in iOS Settings, is asked for at the same file address in the same folder, and is
  checked, signed, moved and removed in the same way. **Assumption:** that iOS then keeps the
  file's protection and frees the space when the file is removed, also after the app was ended
  during a recording; Apple's documentation doesn't say, and it isn't checked on a device yet
  (docs/TESTING.md, "Pro Video Storage on a device").
- **Photos:** each photo's files are built in memory with metadata from the allowlist (below),
  read back and checked, and added to Photos with add-only access. Each file is its own Photos
  asset, unless the person pairs a copy with the RAW in Settings › Format › Paired with RAW (None by
  default, `SaveSettings.rawPairing`, issues #50 and #362). Then the RAW and the chosen HEIF or JPEG
  are one asset: the processed file is the photo and the DNG its alternate
  (`PhotoKitMapping.resources(for:)`), so that Photos shows the copy, with its LUT. Pairing
  changes nothing in any file. The package's built-in
  format is RAW only (`SaveSettings`, issue #80). From 1.2, Photivra Nope Camera's factory settings
  add a HEIF copy (`FactorySettingsConfig`, the maintainer's decision of 2026-12-23); a person
  updating from an earlier version who never chose formats keeps RAW only
  (`SharedSettingsStore.keepEarlierFormats`), and settings a person saved before keep their
  formats. Format are changed in Settings › Format. A lens without RAW saves its labeled
  processed fallback (see "Processing"). If a
  file fails the check, nothing is saved and the screen says "Not saved: Photivra Nope Camera
  couldn't confirm that the photo holds only the details you chose." Files aren't written to disk,
  with two exceptions: a JPEG, and a RAW paired with a processed copy (which PhotoKit accepts only
  from a file). Each is added to Photos from a file, written under a random name in the app's temporary directory, moved into Photos, and
  deleted as soon as the save ends if anything is left (`docs/TESTING.md`, "RAW pairs not saved
  (PhotoKit error 3300)"). That file is protected until the device is first unlocked after it
  starts (`completeFileProtectionUntilFirstUserAuthentication`), not with complete protection:
  a file with complete protection can't be written while the device is locked, so a pair taken
  with the Lock Screen camera, or still saving after the screen locked, would be split into two
  photos, and a JPEG couldn't be saved. It exists only for the moment the save takes.
- **The camera's own HEIF or JPEG:** on a lens without RAW the system writes the file. If the
  read-back finds an entry in it that the switches leave out, its metadata is written again from
  the allowlist around the unchanged picture, and that copy is read back. It is saved only when it
  passes and its picture is the camera's, byte for byte; otherwise the photo isn't saved
  (`PhotoSaver.cleaned`). With Location on the copy keeps the location; where no copy with one
  passes, the photo is saved without it, and its details say so. The copy lacks the two version numbers `ExifVersion` and `FlashpixVersion`, which the system's copy
  leaves out.
- **Signing:** every file is signed with Content Credentials when the signature switch is on
  (off by default, issue #80), and the screen says "Saved and signed." With it off, the screen
  says "Saved. Not signed: signing is off in Settings." If signing fails, the photo is saved
  unsigned and the screen says "Saved. Not signed: the signature couldn't be created." Signing
  runs before the read-back, so a signed file is checked like any other (see "Content
  Credentials").
- **Last photo and its details:** after each save, the last-photo thumbnail beside the shutter
  is made from the saved HEIF or JPEG (or the DNG when only RAW is saved) with ImageIO, in memory
  (`ImageIOThumbnailer`, no cache). "What's in This Photo" (issue #53, opened from Photo
  Details in the Last Photo viewer or the thumbnail's VoiceOver action) lists what the read-back found in each
  saved file (pixel size, bit depth, file size, the DNG's color filter pattern, black and white
  levels and whether it stores lens correction instructions; the share of clipped highlights and
  shadows counted from the RAW sensor buffer at capture time (counts only, `RAWClipping`; the
  samples are read once and never copied, stored or logged); the exposure tags as written; every
  tag, block and property by name), which optional details were written or left out and why, the
  signature (the manifest's claim generator and description, and the SHA-256 hash of the
  manifest store the C2PA library returned), and how long each step took. Both are kept in
  memory for this session only: never written to disk, logged or copied, and gone when the app
  quits. The details also keep, with the photo, the shutter speed and ISO the camera reported
  and the lens it was taken with (`PhotoDetails.CaptureReport`, from `CapturedPhoto`), so What's
  in This Photo can show them marked "Not in the files" when Exposure Settings or Lens and
  Camera names are off; like the rest of the details they stay in memory until the app quits
  and are never written to a file, logged or copied. Identifying values (the location, maker
  notes, unique IDs) read "Hidden" until the person taps Show Value, what was shown is forgotten
  when the sheet closes, and the sheet's contents are covered while the app isn't active, so the
  app switcher's snapshot holds none of them.
  A bracket's frame also carries its place in the bracket (the frame's number, its planned
  exposure, the bracket's offsets and order; for a focus bracket, the planned lens position, the
  position the lens reported, every frame's planned position and the order; `SavedPhoto.bracket`),
  held in memory with the photo until the app quits and written to no file, so the metadata
  allowlist is unchanged. The app can't
  reopen older photos (add-only access). So before the first photo since the app opened, the
  Last Photo spot holds Open Photos, which opens the Photos app (its `photos-redirect:` URL,
  where the person left it), and only when the person taps; nothing is read from the library
  and no picture is kept between launches (`docs/design/device-feedback-1.0.md`, section 1; the
  Honesty entry Your Photo Library Is Never Read). The Lock Screen camera can't open Photos,
  so its spot stays empty.
- **Last video and its details** (issue #22): after a recording is checked, the app reads the first
  frame of the file it saves (the one with the LUT, when there are two) with AVFoundation (`SystemMovieFrameReader`), before the file is signed and
  moved. The thumbnail and the viewer's preview are made from that frame, in memory, under the
  rules of a photo's. "What's in This Video" lists what the read-back found (`VideoDetails`): the
  sound's format, channels and sample rate, the optional details written or left out and why, and the
  metadata, tracks and boxes by name. It also shows what the file doesn't hold: the kind and gain
  of the microphone, never its name, when the recording started and stopped, and whether it was paused
  and resumed. All of it is kept
  in memory until the app quits, and never stored or logged. The location reads "Hidden" until the
  person taps Show Value. The app keeps no copy of the video, so it neither plays nor shares it.
- **Last Photo viewer previews:** for the viewer that shows this session's photos inside the
  app (`docs/design/BUILD-SPEC.md`, 3.14; `PhotoViewer.swift`), each save also makes a screen-size preview from the
  same file as the thumbnail, in memory (`ImageIOPreviewer`, no cache): decoded upright at most
  3072 pixels on its longest side, drawn into a new 8-bit sRGB image, and compressed as a JPEG
  with the system encoder. The preview carries nothing from the photo's metadata (no location,
  date, device or Content Credentials); the encoder writes only the picture's size, the sRGB
  profile and EXIF `ColorSpace` and pixel dimensions. `CameraModel.sessionPhotos`
  (`SessionPhotos`) keeps it with the photo's saved record, the lens and the time the shutter
  took it, under these rules (the sizes and counts below are Photivra Nope Camera's
  configuration, `FilesConfig.viewer` in `App/NopeUI/Configs`; the package takes them from the
  app, decision 211):
  - never written to disk, logged or copied, and never read from Photos (add-only access);
  - only the newest 20 photos keep a preview; when a 21st is saved, the oldest of them loses its
    preview, and only its thumbnail remains;
  - at most 100 photo records are kept; a 101st drops the oldest record;
  - every preview is released when the app goes to the background (and
    `CameraModel.isViewerOpen` becomes false) and when the system reports low memory; a photo whose save finishes while the app is in the
    background gets none;
  - pixels are decoded from a preview only on request (`SessionPhotos.picture(of:maximumPixelSize:)`),
    and `SessionPhotos` keeps no decoded pixels;
  - the records (formats, signature, thumbnail, details, lens and time) of photos whose preview
    and files the app no longer holds are dropped when the app goes to the background and when
    the person taps Clear in the viewer (`CameraIntent.clearReleasedPhotos`; issue #327, decision
    214), so Last Photo is empty until the next photo; a photo of a series or press still being
    taken or saved keeps its record until then. Before 1.2 the records stayed until the app quit.
    A record still held is in memory only, as above, and gone when the app quits.
  The viewer decodes pictures only for the page shown and its two neighbors, and lets them go
  when the page changes or a preview is released. Its contents are hidden while the app isn't
  the active app, so the app switcher's snapshot shows no photo, and it closes when the app goes
  to the background. It writes nothing to disk and logs nothing.
  The Lock Screen camera (the capture extension) makes no previews, so its viewer shows each
  photo's thumbnail with "No Preview" and says that it doesn't make previews on the Lock Screen.
  Tapping the thumbnail opens Photos or the viewer, as Settings › Screen › Last Photo Opens
  chooses (touch and hold opens the viewer with Photos chosen; the Lock Screen camera always
  opens the viewer); the viewer's
  Open in Photos opens the Photos app with its `photos-redirect://` URL, only when the person
  taps (not in the Lock Screen camera); it reads nothing from Photos and makes no network
  request.
- **Settings:** the person's choices (formats, the RAW pairing, metadata switches, signing, the
  HEIF and JPEG look and file options, front camera mirroring, manual controls) are stored in
  `UserDefaults` on the device. They are never synced or sent. The copyright line is
  the person's own text (`CopyrightLine`: one line, at most 150 bytes, without the control characters a
  tag can't hold; otherwise as typed); no preset holds a copy, and Factory Defaults removes it. Under the
  empty field an example line is selectable text, copied only with the system's own text selection; the
  app never puts it in the field or in a file. The artist name of
  `SaveSettings` stays empty: Settings has no field for it. The privacy manifest
  declares the `UserDefaults` required-reason API with reasons `CA92.1` (the app's own data) and
  `1C8F.1` (data shared with the app's own extensions through its App Group). See "Settings
  shared with the extensions" below.
- **Location:** off by default; see "Location" below. The location is never stored by the app
  outside the photo itself, never logged and never sent. The privacy manifest declares no
  collected data: Apple's "collected" means data transmitted off the device, and the location
  goes only into the person's own photos on the device.
- **Viewfinder overlays:** the level reads the motion sensors (Core Motion device motion, which
  needs no permission) only while it is shown; focus peaking and the histogram sample a few
  reduced preview frames a second in memory only while they are shown; the live camera readout
  reads values the camera reports. None of this is written to a photo, stored, logged or copied.
- **Comparison shot (issue #55):** off unless the person turns Compare on (a tile in Q, the quick menu;
  not remembered). Each single or self-timer photo is then followed by a second photo with the
  phone's processing at `.quality` prioritization, which keeps the system's own metadata, so the
  compare view can show what it carries. That photo is never saved, signed, written to a file,
  shared, copied or logged: it is decoded into a picture and read by the app's tag reader in
  memory, and everything is dropped when the person closes the view. The app's own photo is saved
  exactly as without Compare. Identifying values (maker notes, location, unique IDs and serial
  numbers) are hidden until the person taps Show Value. The view's contents are hidden while
  the app isn't the active app. No network request is involved.
- **Live Activity (issue #64):** off by default (Settings › Photos › All Photo Settings › Live Activity). While it is
  on, an interval series, astro run, burst or self-timer shows a Live Activity on the Lock Screen
  and in the Dynamic Island: counts and status only ("Paused: 42 of 120 photos taken", "Saving: 4
  of 7 photos saved", whether the saved photos are signed), never image data, a thumbnail,
  location or metadata. It is updated by the app on the device only (ActivityKit local updates):
  the app never asks for a push token and sends nothing anywhere. Its content lives with the
  system's Live Activity until it ends; the app ends it when the run ends (at once in the
  foreground, two minutes later otherwise) and ends any left from an earlier launch. Whether the
  switch is on or off, when the app leaves the foreground while photos are still being taken or
  saved, it asks iOS for a little time to finish saving them
  (`UIApplication.beginBackgroundTask`), which is not a background mode.
- **Apple Watch app (issue #63):** the watch app sends the iPhone app only commands (the
  status, take a photo or start a recording after none, 3 or 10 seconds, stop the recording, cancel
  the timer) and gets back only short status: whether the camera is ready, the seconds left, how
  long a recording runs, whether a photo or video was saved and signed or why not, and which tap to
  play. No image data, sound, preview, thumbnail or metadata goes to the watch. The messages go
  through WatchConnectivity (`WCSession.sendMessageData`), which watchOS and iOS carry on their own
  connection between the paired devices; neither app opens a network connection, and
  `scripts/check-no-networking.sh` checks the watch app's binary too. The watch app stores nothing
  (the delay is kept only while it runs), logs nothing and has no entitlements. Its privacy
  manifest declares no tracking, no tracking domains and no collected data; it declares
  `UserDefaults` (`CA92.1`) because the shared `NopeCore` code linked into it contains the
  iPhone app's settings code, which the watch app never runs.
- **Links:** on the About screen, three since 1.0.0: the privacy policy (`https://nope.photivra.com/privacy/`)
  and the source code, which open in the browser, and Rate or Review, which opens the App Store's
  write-review page for the app (`https://apps.apple.com/app/id<App Store ID>?action=write-review`).
  1.0.0 ships with all three: Rate or Review is shown when `AboutScreen.appStoreID` is set, and
  `scripts/check-app-store-id.sh`, which fails while it is `nil`, must pass before the release
  build. Each hands its `https` address to the system when tapped; the
  app has no web view, fetches nothing, never asks for a rating and stores nothing about whether a
  link was tapped. What happens in the browser or the App Store is under their own privacy terms,
  and ratings and reviews written in the App Store are public.
- **Send Feedback and Report a Problem on GitHub (issue #144):** two more rows on the About
  screen. Send Feedback hands the system one `mailto:` link to the project's address
  (`hello@photivra.com`, `FeedbackMessage`) when the person taps it: the mail app opens a draft
  with a subject and two lines, the app's version and build and the system's version, which the
  person can edit or delete. The draft holds no device model, identifier, setting, log, photo or
  attachment. The app sends nothing itself and links no mail framework; whether anything is sent
  is the person's choice in the mail app. If the link doesn't open (no mail app set up), the
  address shows under the row as selectable text, copied only with the system's own text
  selection. Report a Problem on GitHub is a plain `https` link to the project's issues, opened
  in the browser when tapped; issues are public, as its footer says. `scripts/check-security.sh`
  fails on a `mailto:` link anywhere else in app code.
- **The app switcher's picture (issue #136):** iOS keeps a picture of the app's last screen for
  the app switcher. Every screen that can show a photo, the live picture or a photo's details
  (the camera, the Last Photo viewer, What's in This Photo, the comparison view, the share step
  and the Light Meter sheet) is covered while the app isn't the active app
  (`PrivacyCoverRule`, `PrivacyCover`): the cover is the app's black with the launch screen's
  mark, so the picture shows no photo or detail. Settings, the camera's sheets that show no photo
  (Q, Manual Tools, Appearance, Help) and the camera access pages aren't covered; the camera behind
  them is. The Lock Screen camera is not covered: it has no picture in the app switcher, and it
  is suspended when dismissed, so it counts as active while it runs (`SceneActivitySource`).
  A share ends when the app goes to the background, at whatever step it is (the choice,
  the location question, "Making the copy…", the summary or the system share sheet): the sheet
  closes, its staged files are removed and the bytes it held in memory are released, so the
  snapshot shows the cover and not the sheet (issue #236). A brief inactive moment (Control
  Center, a system alert, a share extension's own prompt) leaves the share open. Capture is
  not affected: the camera keeps running under the cover.
- **Entitlements:** the app and the controls extension each have one, the App Group
  (`com.apple.security.application-groups`, `group.<bundle identifier>`;
  `App/NopeApp.entitlements`, `App/NopeControls.entitlements`), which lets them share the
  settings and presets on the device (see "Settings shared with the extensions"). The Lock Screen
  camera and the watch app have none. `security/allowed-entitlements.txt` also allows
  `com.apple.developer.locked-camera-capture`, which no target requests today.
- **Files and logs:** Release builds write no files of photos except the staged RAW above and a JPEG
  on its way to Photos, protected the same way, which Photos moves into the library (photos otherwise
  go from memory to Photos). A JPEG added from memory would be rewritten by Photos, without its
  signature and with tags the app didn't write. A video's temporary file is described above. They
  log only fixed
  error messages (for example that the camera couldn't be configured or a pair was saved as two
  photos) and, for a failed save to Photos or a settings hand-off, the error's domain and code
  and the resource types, marked private; never photo data or metadata. Debug builds include the
  tag check (below), which writes test captures to the app's container only when launched with
  `-NopeTagCheckRun`; it isn't compiled into Release builds. The `-NopeCameraProbe` diagnostic
  also saves one live video frame as a JPEG, to check exposure (see [`TESTING.md`](TESTING.md),
  "Black frames").
- **What the app leaves (Honesty, What the App Leaves on This iPhone; claim 38 in
  [`research/privacy-claims.md`](research/privacy-claims.md)):** the settings. The app adds
  nothing about photos to system search (no Core Spotlight item, no indexed entity) or to the
  clipboard, and removes its temporary files after each save and share. The container scan
  (`SECURITY_AUDIT.md`, check 11) confirms the files; system search and the clipboard are checked
  by hand on a device.
- **Sharing (Honesty, Sharing from the App; claim 36):** Share sends the file as saved, or a copy
  without optional details, as chosen in When Sharing. The receiving app may rename the file or
  add its own details.
- **File names (issue #133):** each photo saved to Photos is given a file name
  (`PHAssetResourceCreationOptions.originalFilename`, set in `PhotoKitLibrary`), and so is each
  shared file or copy. The name is the date and time the file holds, as `YYYY-MM-DD HH.MM.SS`
  (from its `DateTimeOriginal`, or `DateTime` without one), only when the Date and Time detail is
  in the file and Neutral File Names is off. Otherwise it is a random name of eight characters
  (`NeutralFileName`: digits 2 to 9 and capital letters without I, L and O, from the system's
  secure random number generator), new for every photo and every share, with no counter and
  nothing that names the app. The files of one shot share one name with their own
  extensions. The name is decided from the file as read back (`ExportFileName`), never from the
  settings, so a name adds nothing the file doesn't hold. Without a name, Photos would give the
  file one of its own.
- **The Lock Screen camera's settings (Honesty; claim 37):** the extension uses a copy of the
  settings that the app sends after each change (see "Settings shared with the extensions"), and
  Settings says so when the app knows a copy has not arrived.
- **No AI image processing (Honesty, No AI Image Processing; claim 34):** the app links no
  machine-learning framework and holds no model; `scripts/check-no-ai.sh` fails a pull request
  that adds one. A HEIF or JPEG copy is developed from the same single frame as its RAW
  (claim 35, `Tests/NopeCoreTests/CopyDevelopmentTests.swift`). On a lens without Bayer RAW the
  phone processes the photo first (see "Processing").
- **Video (Honesty, What Video Formats Still Process; claims 40 to 43):** a device that records
  video has a section on what the camera still does to each format it records, on stabilization, HDR,
  the sound, the microphone, the temporary file and recordings on a drive
  (`HonestyVideoRow.rows(capabilities:offersDrives:)` chooses the entries).
- **The preview inside a RAW file (Honesty, A Preview Inside RAW Files; claim 39):** each DNG
  holds a small preview made from the same RAW data, so file browsers can show a thumbnail. The
  preview is processed, carries no metadata of its own, and a signature covers it with the rest
  of the file.

## Settings shared with the extensions

Since 0.3.0 the settings are kept in the `UserDefaults` of the app's App Group
(`group.<bundle identifier>`, for example `group.com.photivra.nope.dev` in development builds),
so the app and its Control Center and Lock Screen controls read the same values (issue #42).

- **What is shared:** only the settings listed above, under keys that start with
  `NopeSettings.`: Booleans, the names of choices (formats, flash mode, look) and numbers (torch
  brightness). No photo, thumbnail, metadata value, location, file name, date of use or
  identifier is stored or shared. Four markers and one count sit beside the settings under other keys:
  `NopeAstro.isNightModeFromAstro` (whether the astro helper turned night mode on),
  `NopeSharedSettings.migratedFromAppDefaults` and `NopeSharedSettings.keptEarlierFormats`
  (whether a one-time move of older settings has run), all three yes or no, and the assistant
  tip's counter `NopeAssistant.confirmedCount`, a number that stops at six ("Siri, Shortcuts
  and assistants"). The count is `NopeRecordRun.end`, where the next video's timecode starts with
  Record Run ("Timecode" under "Videos"): a frame number and its frame rate, zero until Record Run
  is used and after Reset Record Run or Factory Defaults, with no date or time of day.
- **Who can read it:** the app and its own extensions signed by the same team: today the
  controls extension (`NopeControls`), which reads and writes night mode. Another app can't read
  an App Group it doesn't belong to.
- **It stays on the device.** The App Group container is local: it isn't synced through iCloud,
  and nothing in it is sent anywhere. Device backups include it as they include the app's own
  preferences.
- **Moving the old settings:** on the first launch of 0.3.0 the app copies its settings from its
  own `UserDefaults` into the App Group's once (`SharedSettingsStore.migrate`); the old copy is
  left in place and no longer read.
- **Change signal:** when a setting changes, the process that changed it posts a Darwin
  notification named `<App Group>.settings-changed`. It carries no data; the app and the controls
  read the store again when they hear it.
- **The Lock Screen camera** (`NopeCaptureExtension`) can't open the App Group: Apple's
  LockedCameraCapture documentation says a capture extension "can't read from or write to the App
  Group's shared container". So the app (and the night mode control) hand it a copy of the same
  settings, with the copyright line, which that camera writes too, and only the video settings that
  camera uses (no clip name and no drive), through the `appContext` of the "Open nope." intent (`NopeSettingsSnapshot`, at most
  4 KB, kept by the system on the device). The Lock Screen camera reads it when it opens; changes
  made there last until it closes, because the system erases the extension's own container. Its
  restrictions are unchanged: it has no location reader and no storage or battery reader, so a
  photo or video taken there never carries a location even if the Location switch is on.
- **Video on the Lock Screen (issue #22):** the Lock Screen camera records video as the app does, with
  the same allowlist, read-back and signing, and never to a drive. It never asks for the microphone:
  without access given in the app before, the video has no sound. Its temporary file is in the
  extension's own container and is readable while the device is locked, also with Finish Saving While
  Locked off, because it couldn't be checked or saved otherwise. A video cut short because the system
  ended the extension is deleted when the Lock Screen camera next opens; the system also erases the
  container.

## Settings presets

Presets (issue #72) are named copies of the settings above plus the camera's lens, exposure,
drive and astro values, saved when the person taps Save Current Settings.

- **What is stored:** the preset's name as typed, a random identifier, an encoding version, the
  same settings values as above and the camera values (lens identifier, kind and magnification,
  ISO, shutter, aperture, focus position, white balance, exposure compensation, metering, Close-Up,
  drive mode, bracket (frames, step and order), interval and astro choices), and the random
  identifiers of the LUTs turned on, never their tables or names. No photo, location, date, counter or
  device identifier. The lens identifier is the app's own name for the lens on this device and is
  never written to a photo.
- **Where:** in the same on-device store as the settings (the App Group's `UserDefaults`, key
  `NopePresets.saved`). Presets are not part of the copy handed to the Lock Screen camera, and
  the app never syncs or sends them; device backups (iCloud Backup or a computer) include them as
  they include the settings. The app's wording: "The app doesn't sync or send presets.
  Device backups include them."
- **Typing a name.** The preset's name is typed with the system keyboard. A third-party keyboard
  or dictation the person uses handles that text under its own rules; the app can't change that.
- **Permissions are never bypassed.** Applying a preset that has Location on asks for location
  access through the normal prompt; if access isn't allowed, Location stays off and the person
  is told. A preset can't grant camera or Photos access either: those prompts are unchanged.
- **Deleting** a preset removes it from the store; Factory Defaults resets every setting but
  keeps the saved presets.

## Siri, Shortcuts and assistants

Assistant Access (issue #82; `docs/design/assistant-access.md`) decides whether Siri, the
Shortcuts app and other assistants that run App Intents may use the app's actions.

- **The setting.** Settings › Privacy › Assistant Access: a switch, off by default for new
  installs and updates, and Ask First (Every Action by default, Only Before a Photo, Never).
  Both are stored with the other settings (`NopeSettings.assistantAccess`, `assistantAsk`) and
  are in the Lock Screen camera's snapshot, where the row is read only. No preset stores or
  applies them; Factory Defaults applied in the app returns them to their defaults. No action,
  control or preset changes them.
- **The check.** Every gated action asks `AssistantAccess` inside `perform()`, through one
  helper (`AssistantGate`); with access off it answers that access is off and changes nothing.
  Every gated action requires an unlocked device. The entry points are listed in
  `security/assistant-entry-points.txt`, enforced by `scripts/check-security.sh`.
- **What an answer contains.** One sentence about what happened ("Photo saved. It isn't
  signed."), and for Take Photo, Take Bracket and Start Interval Shooting a number: the photos
  this request saved. Never a photo, a thumbnail, a file, a location, a photo's details, the
  camera's state or the Privacy settings' values.
- **Preset names.** Apply Preset offers the names of saved presets, the person's own text, only
  while access is on; Factory Defaults is always offered. Through an assistant a preset applies
  everything except the Privacy settings (Details in Each File, Location, Sign Each File) and
  Assistant Access, and the answer says so.
- **Nothing indexed or donated.** No Core Spotlight or indexed entity, no
  `IntentDonationManager`, no `NSUserActivity`, no URL scheme and no on-screen content described
  to the system. No assistant schema is adopted.
- **The session record.** The page's This Session list (up to 20 lines: an action's name and
  what happened) and the camera's refusal count are kept in memory only, and cleared when the
  process ends. The one stored value is the tip's counter (`NopeAssistant.confirmedCount`), a
  number that stops at six, outside the settings snapshot and presets.
- **Outside the app's control:** photos saved to Photos, what a person lets an assistant see on
  the screen, and opening the app are the system's.

## LUTs (issue #362)

LUTs, named picture styles in 1.2.0 and still in the code (plan `docs/plans/1.2.0-picture-styles.md`, decisions PS1 to PS25) are `.cube`
color tables the person imports. They change the HEIF and JPEG copies, and standard video, whose formats are marked
Processed (HEVC · Processed and the four ProRes 422 formats that end in Processed). The RAW data is never
changed. Only with LUT in RAW Files on (off by default) does the RAW file of a photo
taken with a LUT hold the LUT as settings ("What a RAW file holds with a LUT" below).

- **File import, the one exception.** For LUTs, the app reads a `.cube` file only when the person picks it
  in Settings › LUTs › Import, through the system Files picker (`.fileImporter` in
  `App/NopeUI/PictureStylesSettingsView.swift`), or opens it in the app from another app ("Open
  in" or the share sheet; the maintainer's decision of 2026-12-22). For that, the app declares
  one document type, its `.cube` type (`com.photivra.nope.cube`), not opened in place: iOS copies
  the file into the app's `Documents/Inbox` folder, the app reads it as a picked file is read, and
  then deletes the whole folder. There is no share extension, no other document type and no drop
  target; `scripts/check-security.sh` enforces this. The app gets access to the picked files
  only, for as long as it reads them.
- **Every file is validated before anything is kept.** Each file is read as data, at most the
  `.cube` reader's size limit plus one byte, and checked by the package's reader (issue #357):
  size caps, an exact table size, a strict number grammar with no NaN, infinity or hexadecimal,
  and values in range. A file that fails is refused, and the import summary counts it; no text from
  a file is shown except a cleaned LUT name. A LUT's name is cleaned of control, bidirectional and
  zero-width characters, and capped in length and in combining marks.
- **What is stored.** In the app's own container (Application Support › Picture Styles), with
  complete file protection: each LUT's table, re-written by the app from the checked values (so
  no imported byte is kept), and an index (`styles.json`) of each LUT's random identifier,
  name and switch. At most 25 LUTs. The index and every table are size-checked before they
  are read, and a table is read, through the same value checks, only when its LUT is first
  used. A damaged index never leads to deleting the tables: their LUTs come back, turned off,
  as "LUT 1", "LUT 2" and so on. A backup is made and written one file at a time. No
  photo, location, date or device identifier. Device backups include the folder as they include
  the app's other data; the app never syncs or sends it. The app bundles no LUT for photos or video files; its two tables for previewing Log video are described below.
- **The Lock Screen camera** never reads the folder and applies no LUT.
- **Export Backup** writes one ZIP of the stored tables and a settings file (names, order,
  switches) to a temporary file with complete file protection, which the system Files mover
  saves where the person chooses; the temporary file is deleted afterwards and at the next
  launch.
- **What a copy with a LUT carries.** The same metadata as any copy: the LUT adds no EXIF, XMP or
  other tag. With Sign Each File on, the Content Credentials add a `c2pa.color_adjustments`
  action after `c2pa.created` (wording approved by the maintainer, 2026-12-21): "A
  LUT the person chose was applied to this copy." With
  Settings › Privacy › Details in Each File › LUT Name on (off by default), the
  action also carries the LUT's name, in its own `name` parameter; the sentence stays the
  same, so text from an imported file never becomes part of a signed sentence. The name is the
  person's own text, so it is off by default. The RAW and an unmodified
  copy (Also Save Unmodified) carry no LUT action. A signed RAW that holds the LUT as settings
  says so in its description, and with LUT Name on its `c2pa.created` action carries the
  name in the same `name` parameter ("Content Credentials (signing)" below).
- **What a video with a LUT carries.** Nothing more in its metadata: the video allowlist has no item
  for a LUT, and the file is read back like any other. With Sign Each File on, its Content Credentials
  hold a `c2pa.color_adjustments` action too, "A LUT the person chose was applied to the video while it was
  recorded.", with the LUT's name only with LUT
  Name on. The unmodified video of Settings › Video › Also Save Unmodified holds no such action.
- **What a RAW file holds with a LUT.** With Settings › LUTs › LUT in RAW
  Files off (the default; the maintainer's decision of 2026-12-23), nothing: the file is an unstyled
  photo's, byte for byte, and the signature and What's in This Photo say nothing of a LUT in it.
  With RAW as the only format the camera then uses no LUT. **Why it is off:** a LUT that only one
  person has, stored in RAW files, can link those files to each other and to that person's device,
  with or without its name, because the same LUT gives the same table in every file. With the
  switch on, one more tag in IFD0, `XMLPacket` (700): an XMP packet
  with develop settings that a RAW editor can apply or turn off
  (`docs/research/dng-look-settings.md`). It holds the LUT's color table (with a fixed curve of
  the app's in front of it, unless Tone Curve with LUTs is on), a group name, "LUTs",
  and a name: "LUT", or the LUT's own name with LUT Name on. In files of 1.2.0 the two
  names are "Picture Styles" and "Picture Style". Its two
  identifiers are computed from the table and the name. Nothing in it is random, a date, or read from
  the device or the photo; what it can link is said above. The RAW image data stays the camera's,
  byte for byte. Without a LUT there is no such tag, and the file is the same as before. If the
  settings can't be added, or the file with them fails the read-back, the RAW is saved without
  them. A copy shared without optional details never holds them.
- **Siri and Shortcuts.** Choose LUT offers the names of turned-on LUTs only while
  Assistant Access is on, like preset names, and is a gated action.
- **Colors.** The table is applied in sRGB; colors outside sRGB are clipped in the copy or video with the LUT
  only (decision PS25).

## Normal Contrast LUT for Log video (issue #393)

Normal Contrast LUT, a switch in All Video Settings, shows Log video with the contrast of ordinary
video. It changes the viewfinder only: no recording, photo or metadata carries it.

- **The app's own tables.** It uses two tables that come with the app, made from ACES 2.0 by the
  project's library luts-from-aces. Nothing is downloaded, and the person can't import a table here.
- **Said in Settings.** The line under the switch says that the recording isn't changed.
- **Test builds.** Builds of 1.3.0 up to 26 could import tables. The app deletes them when it opens.

## Clean Picture on Monitor

Clean Picture on Monitor, a switch in All Video Settings, off by default, shows the camera's picture
alone on a monitor connected to the device while the camera is in Video.

- **Only a screen.** The live frames are drawn on the monitor's screen as they are on the device's
  own: none is stored, copied or logged, and no photo, video or metadata changes.
- **No network use by the app.** The app draws into a window that iOS places on the connected
  display. A display the person connects over AirPlay is served by iOS, as its screen mirroring
  is with the switch off; the app opens no connection and links no networking code.
- **What others can see.** With the switch off, a connected monitor shows the whole screen, with
  the Last Photo spot and Settings. With it on, in Video it shows the camera's picture only.

## The Quick Start guide (issues #117, #237)

Whether the guide's invitation card on the camera was answered (Open, Dismiss, or the guide
opened from Settings or About) is one Boolean, `NopeGuide.invitationAnswered`, in the app's
settings store on the device. It is not a count, a date or a record of which pages were read,
and it is never sent. It is outside the settings snapshot and presets, so the Lock Screen camera
doesn't receive it and Factory Defaults doesn't change it. Nothing about the guide's use is
stored otherwise.

## Content Credentials (signing)

The app signs each saved file (DNG, HEIF, JPEG, and a recording's MOV) with C2PA Content Credentials
(`ContentCredentialsSigner` in `NopeSigning`, called by `PhotoSaver` before the read-back).
Signing has its own switch (Settings › Privacy › Sign Each File, `MetadataSettings.signsPhotos`),
outside the "Remove all optional details" master switch. It is **off by default** (owner
decision, issue #80): a signed file shows that it was made by Photivra Nope Camera and which
version (the claim generator, below), so signing is the person's choice, and the switch's
explanation says so. A value the person already saved is kept; a fresh install and Factory
Defaults start with it off. If signing fails, the photo is saved unsigned and the screen says
so. The camera then shows a "Not Signed" warning after a photo that could not be signed, until
the next photo is signed or signing is turned off. The warning follows only the last press that
saved photos (one photo, or a bracket's or burst's frames): it shows while signing is on and any
of that press's photos isn't signed, so turning signing on again before the next photo brings it
back, and a press that saves nothing leaves it as it is. Signing that is off is not a warning:
the message after each photo says the photo isn't signed.

**What it proves.** The signature proves the file hasn't changed since the app signed it. It
doesn't prove who took the photo or on which device. Each file is signed with a new key and a
certificate the key issues to itself, not one chained to a trusted certificate authority, so
validators report the signer as untrusted (`signingCredential.untrusted`, C2PA 2.2, §15.7) and
the file as valid. That is expected.

**How each file is signed.**

1. A new P-256 key is created for that file. On a device it is created in the Secure Enclave
   (CryptoKit `SecureEnclave.P256.Signing.PrivateKey`), with no keychain entry, and is released
   after the file is signed; it is never stored or used again. The Simulator has no Secure
   Enclave, so Simulator builds use a software key; that code is compiled only for the Simulator
   (`#if targetEnvironment(simulator)`) and isn't in any device build. A device whose Secure
   Enclave can't create a key gets no signature and a "not signed" message, never a software key.
2. The key signs a certificate for itself (below).
3. The C2PA library embeds a manifest and the key signs it (ES256). There is no timestamp
   authority, no certificate status check (OCSP), no remote manifest and no trust list. The
   library the app links is built from source with every network feature off, and contains no
   networking code at all; CI checks the library and a linked iOS binary for networking symbols
   on every pull request (c2pa-swift-offline's `docs/NETWORK-FREE.md`). Its settings also turn every fetch off and allow
   no network host. No App Attest.

**What the signature contains.** Nothing in it identifies the person or the device, and nothing
links two files: every field is either the same for everyone running that version of the app, or
random and made for that file alone.

| Item | Value | Same for everyone, or per file |
|---|---|---|
| Claim generator | "Photivra Nope Camera" and the app version (for example `0.1.0`); the C2PA library adds its own name and version (`org.contentauth.c2pa_rs`) | Same for everyone on that version |
| Action | One `c2pa.created` action, an IPTC digital source type (below), and a fixed description (below) | Same for every file of that kind |
| Instance ID | `xmp:iid:` and a random UUID | Random, per file |
| Hash binding | A SHA-256 hash of the file's bytes, excluding the manifest itself (`c2pa.hash.data` for DNG and JPEG, `c2pa.hash.bmff.v3` for HEIF and MOV) | Depends only on the file |
| Signature | ES256 by the file's own key | Per file |
| Certificate subject and issuer | Common name "Photivra Nope Camera anonymous signer" only: no organization, email, location or device | Same for everyone |
| Certificate validity | 2000-01-01 to 2099-12-31 | Same for everyone, so it doesn't reveal the capture time |
| Certificate serial number | 20 random bytes | Random, per file |
| Certificate public key and key identifiers | The file's one-use public key and its SHA-1 hash | Per file |

Not written: no time (`when`) on the action, no timestamp, no title, no thumbnail, no ingredient,
no creator, no location, no device model, no operating system, no device ID, no stable key.

Descriptions (written into the file in English; owner-approved wording pending):

- DNG: "Captured by Photivra Nope Camera as a single frame of RAW sensor data, with as little processing as the
  device allows."
- A DNG that holds a LUT as develop settings (`XMLPacket`) adds (wording approved by the
  maintainer, 2026-12-24): "The file also holds a LUT the person chose, as settings a RAW
  editor can apply. The RAW data is unchanged." It is added only when the read-back found the
  settings in the file; a RAW without a LUT, or saved without its settings, has the first
  sentence alone. The LUT's name is never in the sentence. With LUT Name on it is the
  action's `name` parameter, as in the claim of a copy with a LUT (the maintainer's decision of 2026-12-23).
- HEIF or JPEG developed from the RAW: "Developed by Photivra Nope Camera on the device from a single frame of
  RAW sensor data."
- HEIF or JPEG from a lens without Bayer RAW: "Captured by Photivra Nope Camera and processed by the device's
  camera, because this lens can't save RAW."

- A recording (1.3.0, in development; wording approved by the maintainer, 2026-12-23): what was recorded and what the camera did to
  it, for example "Recorded by Photivra Nope Camera in Apple Log, ProRes 422 HQ. The device's camera reduced
  noise and developed each frame." The codec is under Apple's name for it (ProRes RAW HQ, ProRes RAW,
  ProRes 422 HQ, ProRes 422, ProRes 422 LT) or HEVC; the codec names in these
  sentences were approved by the maintainer on 2026-12-28. The app doesn't offer ProRes 422 Proxy. With stabilization on, it ends with the level, for
  example "Stabilization was on (Cinematic): the camera cropped and warped each frame.", as the camera
  reported it when the recording started. A recording that was paused and resumed ends with "The recording was
  paused and resumed, so it is not one unbroken take." (approved by the maintainer, 2026-12-28); how often and
  how long is not in the file. The format is named because it says how much was processed;
  the size, frame rate, length and sound are not.

The digital source type (`DigitalSourceType` in `NopeSigning`, decision 211, question 9) comes
from what the capture asked for, carried with the file as `PhotoFile.mayMergeFrames`, and is one of
two values of the IPTC Digital Source Type vocabulary:

- `http://cv.iptc.org/newscodes/digitalsourcetype/digitalCapture` for every single-frame capture:
  every DNG, the HEIF and JPEG copies developed from it, and a processed photo taken at `.speed`
  quality prioritization. Photivra Nope Camera takes every photo at `.speed`
  (`CaptureConfig`), so all its files carry this value.
- `http://cv.iptc.org/newscodes/digitalsourcetype/computationalCapture` ("Multi-frame
  computational capture sampled from real life", IPTC) for a processed photo an app built on the
  package asks for at `.balanced` or `.quality`, where the photo output may apply "a variety of
  multi-image fusion techniques" (`AVCapturePhotoOutput.h`). No public API reports whether a
  given photo was merged, so this follows the request. Whether a `.speed` processed photo can
  itself be merged from several frames isn't stated in the header, and isn't checked on a device.

A recording in ProRes RAW HQ or ProRes RAW carries `digitalCapture`, and one in any other format
`computationalCapture`. **Assumption:** the camera's video noise reduction uses neighbouring frames; the
1.3.0 plan's device check VS1 settles it.

The value only replaces the value of the existing field: no other part of the manifest changes,
and nothing about the Distortion Correction setting is written into the manifest.

They say "device", not "phone", because an iPad writes the same text, and a description written
into a signed file can't be corrected later. The signature names the app and its version as the
maker, but each file certifies its own key, so anyone could make a file whose manifest says the
same: the signature shows whether the file changed after signing, not that the app made it.

**What signing adds to each file.** Exactly one item, checked by the tests on synthetic files
and with c2patool 0.28.6; the metadata read-back allowlist permits it for signed files only
(`MetadataPlan.allowlist(for:signed:developSettings:)`), and `ReadBackTests` checks that a signed file passes the
read-back exactly as its unsigned original does:

| Format | Added | Notes |
|---|---|---|
| DNG | TIFF tag 52545 (`0xCD41`), type `UNDEFINED`, in IFD0, and the store at the end of the file | The app inserts the entry into IFD0 where it is, at its tag-number position, and moves every later byte (and every offset that points to it) 12 bytes on (`DNGManifestSlot`); no tag is removed or rewritten. The C2PA library then signs with its data-hash workflow, and the hash excludes only the store. (The library's own DNG writer moves IFD0 to the end of the file, and iOS can't open that file as a DNG: issue #66, `docs/TESTING.md`, "Signed DNG and ImageIO") |
| HEIF | One top-level `uuid` box, UUID `D8FEC3D6-1B0E-483C-9297-5828877EC481`, after `ftyp` | No other box changes type or order. The hash excludes `/uuid`, `/ftyp`, `/mfra`, `/free` and `/skip`, the C2PA default exclusions for this format |
| MOV (a recording) | The same `uuid` box, after `ftyp` | The media offsets (`stco`, `co64`) move by the box's length (`MovieManifestSlot`); no other byte changes. The hash has the same exclusions as HEIF |
| JPEG | APP11 (`0xFFEB`) segments with JUMBF (common identifier `JP`), after APP0 | No other segment changes. The hash excludes only the APP11 segments |

ImageIO reports no new property for the signed HEIF and JPEG (only the file size changes).
Every signed file must open in ImageIO as its own type with exactly one image, like every other
file. **A signed file that fails the read-back is never saved:** its unsigned file, which already
passed, is saved instead, and the status says "Saved. Not signed: the signed file didn't pass the
check." (`SignatureStatus.UnsignedReason.signedFileFailedCheck`).

**Signing must be the last change.** Any later change to the bytes (an edit in Photos, export,
re-encoding by a sharing app) breaks the signature or removes it.

## Processing

The app asks the camera for as little processing as the device allows
(`ProcessingSwitches.processed(_:)` and `ProcessingSwitches.bayerRAWPhoto(_:)` in `NopeCapture`,
with the app's `CaptureOptions`): `.speed` quality prioritization; Apple
ProRAW, fast capture prioritization, deferred delivery, constant color and content-aware
distortion correction off where the photo output offers them; the camera's geometric distortion
correction off where the camera allows it, unless the person turns Distortion Correction on (below);
and zoom 1.0.

- **Center Stage** is off for photos and videos. It crops the picture and moves the crop with the
  people in it. iOS lets the person turn it on in Control Center unless the app takes control, so the
  app does, and turns it off, before the camera starts (`AVCaptureDevice.turnCenterStageOff()`). Not yet
  checked on a device (docs/TESTING.md, "Center Stage on a device").
- **Zero shutter lag and responsive capture (issue #179):** on a lens with Bayer RAW the app
  turns these two on where the photo output reports them supported
  (`ProcessingSwitches.bayerRAWSession(_:)`, `CapturePolicy.zeroShutterLag`). With zero shutter lag
  the photo output keeps its most recent frames in memory, and a photo can be a frame exposed
  just before the press was registered; Apple's header says "The timestamp of the AVCapturePhoto
  may be slightly earlier than when -capturePhotoWithSettings:delegate: was called". Responsive
  capture lets the next request start while the previous photo is delivered. Each photo's own
  request is unchanged: one Bayer RAW frame at `.speed`. Before a RAW photo is accepted the app
  checks what the camera reports for it (`CapturePolicy.isSingleUnprocessedFrame`): a RAW photo
  with a Bayer buffer, no processed image, no deferred proxy, no fusion, and exactly the photos
  asked for. A photo that fails is not saved, and both switches are off for that camera until
  the app is closed. They are off on a lens without Bayer RAW and for the comparison photo
  (issue #55), where the phone processes the photo. Apple's header says zero shutter lag "isn't
  available when using manual exposure or bracketed capture". Whether iOS offers zero shutter
  lag for a Bayer RAW request, and that each file is the same single frame, is not yet checked
  on a device (docs/TESTING.md, "Capture timing", device check 39).

- **A lens with Bayer RAW:** the DNG holds the sensor data. Apple's documentation says "RAW photo
  captures never have GDC applied, regardless of the value of
  AVCaptureDevice.geometricDistortionCorrectionEnabled" (`AVCaptureDevice.h`). HEIF and JPEG
  copies are developed by the app from the RAW with no tone curve (issue #353), and with noise
  reduction, sharpening, local tone mapping and lens correction turned off. A new install saves RAW and a HEIF copy (from 1.2; RAW only before,
  issue #80).
- **A lens without Bayer RAW (the processed fallback):** the phone's camera makes the HEIF (or
  JPEG, on a lens without HEVC, or when the person chose JPEG without HEIF). AVFoundation offers apps no switch for how it turns the sensor
  data into that image (its colors, tone and any noise reduction and sharpening). The app saves
  the file without changing its pixels and writes only the allowlisted metadata. It asks the
  camera to compress the file at maximum quality (`AVVideoQualityKey` 1.0, Photivra Nope
  Camera's `CaptureConfig`; maintainer's decision of 2026-12-19), which changes only the file's
  compression and adds no metadata; `AVVideoSettings.h` documents 1.0 as lossless for HEIC.
- **The "Processed" marker (issue #80):** before a photo is taken with such a lens, the camera
  shows "Processed" with an amber triangle in its format status, also in clean view (VoiceOver:
  "Processed: no RAW on this lens"). Tapping it opens the lens's processing note: what the phone
  does, the lens's distortion correction, and what the app does to the files it saves; on that
  lens the format list is read-only, naming the one file it saves. Settings › Screen › Show
  Processed Marker hides the marker (on by default; offered only on a device with such a lens,
  `NopeSettings.showsProcessedMarker`). Hiding it changes nothing else: the format status names
  the file, VoiceOver still names the format in the status and the viewfinder's description, "What's in This Photo" says "Processed by the phone's
  camera", and a signed file's manifest says the phone processed it.
- **Distortion correction per lens (issue #80):** `Lens.distortionCorrection` is what the camera
  reports, not a measurement. `turnedOff`: the camera offers the switch
  (`isGeometricDistortionCorrectionSupported`) and the app turns it off. `leftOn`: the camera
  offers the switch and the app leaves it on, because Distortion Correction is on (below).
  `notSwitchable`: the camera offers no switch and doesn't report whether the processed photo is
  corrected, so the note says its photos may be corrected. The processing note and "What's in
  This Photo" (for a processed fallback) show it, with the setting applied
  (`CameraModel.selectedLensDistortionCorrection`).
- **Distortion Correction (decision 211, item A7):** Settings › Camera › Distortion Correction,
  off by default (`FactorySettingsConfig`, `NopeSettings.correctsDistortion`); offered only on a
  device with a lens without Bayer RAW that has the switch. On, the app leaves the camera's
  geometric distortion correction on for a processed photo on such a lens
  (`CapturePolicy.correctsDistortion(for:)`). It changes nothing else: a Bayer RAW session and
  request are the same with it on or off, as RAW captures never have the correction
  (`AVCaptureDevice.h`); a DNG keeps its lens correction instructions (`OpcodeList1` to `3`)
  only by the Lens Correction Instructions switch; and no file records the setting: a processed
  HEIF or JPEG is written with the same metadata plan and the same tags with it on or off
  (`DistortionCorrectionSettingTests`). Presets store it, and Factory Defaults turns it off.
  The setting is per device, not per photo type (`geometricDistortionCorrectionEnabled` is an
  `AVCaptureDevice` property), and today describes processed photos only. Which lenses correct their processed photos anyway is a device
  check (`TESTING.md`, "Processing disclosure on a device").
- **Calibration (issue #391):** Settings › Light Meter › Calibration, Off by default
  (`FactorySettingsConfig`, `NopeSettings.meterMatch`): a whole number of thirds of a stop, from
  −6 to +6, stored with the other settings on the device only (key `NopeSettings.meterMatch`).
  It is added to the Light Meter's exposure value and to the settings it works out for another
  camera, and to nothing else: not the camera's exposure, the meter scale, For This Photo, a
  photo or any file, so no photo or manifest records it (`MeterMatch`, `MeterMatchTests`).
  Presets don't store it, and Factory Defaults turns it off.
- **Focus on Faces (issue #80; Face Detection before 1.0.0):** Settings › Camera › Focus on
  Faces, off by default. Off sets
  `automaticallyAdjustsFaceDrivenAutoFocusEnabled` and `isFaceDrivenAutoFocusEnabled` (and the
  auto exposure pair) to false where the camera supports continuous autofocus or auto exposure;
  on hands them back to the system. The app never reads which faces the camera found: it has no
  metadata output. A value the person already saved is kept.

## Tag check

The metadata plan below is confirmed by dumping every tag from real files captured on a device.

- **Capture:** a debug-only mode (`-NopeTagCheckRun`, Debug builds only) captures, with each
  physical camera, a Bayer RAW DNG and a processed HEIF through the app's own capture backend,
  so the files carry exactly what the app's captures carry: `.speed` prioritization, no ProRAW,
  zoom 1.0, no deferred delivery, constant color or distortion correction, and no location
  supplied. The first runs also wrote the same RAW through the system removal path
  (`AVCapturePhotoFileDataRepresentationCustomizer.replacementMetadata`, removing
  `{MakerApple}`, `{GPS}` and every serial number and unique ID key); that needed a separate
  capture session and was removed with it (`TESTING.md`, "Black frames"). The removal path
  will be checked again when it is built into the backend.
- **Dump:** `scripts/dump-tags.swift` lists every ImageIO property, every XMP tag and, for DNG,
  every TIFF tag ID in every IFD, including the EXIF and GPS IFDs and SubIFDs.
- **Comparison:** in the first runs, the plain and stripped DNGs showed which tags the system
  removal path removes; the HEIF shows what a processed photo carries.

How to run it is in [`TESTING.md`](TESTING.md), "Tag check". Captured files and reports are
never committed: they contain serial numbers.

**Results (device runs on 2026-11-11 and 2026-11-12, an iPhone 16 Pro Max on iOS 27.2.1):** the
metadata results below are consistent across three runs. In the first two runs every image was
blank: a Mac was viewing and controlling the phone's screen, which blanks the camera picture for
apps other than Apple's own (see [`TESTING.md`](TESTING.md), "Black frames"). The third run,
with that session stopped, produced real images on every lens (RAW and HEIF), and confirmed the
exposure tags.

- **Bayer RAW on every physical camera,** including the front camera. The wide and front
  cameras give `bgg4`, and the ultra wide and telephoto give `rgg4`. RAW is 12 MP
  (4032 × 3024 within a 4224-wide active area) and 12-bit (black level 528, white level
  4095), as lossless JPEG (TIFF compression 7) in DNG 1.3, with lens corrections stored in
  `OpcodeList3`, not applied to the pixels.
- **Already absent from every file:** GPS, body, lens and camera serial numbers,
  `ImageUniqueID` and `RawDataUniqueID`. The system adds none of them unless the app
  supplies them.
- **Present in the system's RAW DNG, and able to identify or link photos:**
  - **Apple maker note (`0x927C`, `{MakerApple}`):**
    - key 3 is the time since the device last restarted, which links photos taken in one
      session;
    - keys 32 and 43 are per-photo UUIDs.
  - **Software version:** `Software` (`0x0131`) and XMP `CreatorTool` (for example,
    "27.2.1").
  - **Time zone:** `OffsetTime`, `OffsetTimeOriginal` and `OffsetTimeDigitized`.
  - **Sub-second timestamps:** `SubSecTimeOriginal` and `SubSecTimeDigitized`.
  - **Exact model:** `Make`, `Model`, `UniqueCameraModel` (with the model identifier),
    `LensMake` and `LensModel`.
  - **XMP dates:** `CreateDate`, `ModifyDate` and `photoshop:DateCreated`.
- **The system's HEIF adds:** `HostComputer` (the model), and a `LensModel` that includes
  the focal length and aperture.
- **The system removal path removed the maker note** when asked, but kept everything else.
  This confirms the rule in `AGENTS.md`: build each file's metadata from the allowlist, never
  by deleting known tags.

## Metadata plan

**Rule:** every item that can be removed without breaking the photo is a switch the user
controls. Items a file can't be opened or displayed correctly without are locked, and the app
explains each one in plain words.

The settings model is `MetadataSettings` in `NopeCore`; `MetadataPlan` turns it into each file's
allowlist and metadata.

The allowlist on this page is `MetadataPolicy.documented` (`MetadataField.catalog`), the policy
Photivra Nope Camera names in its configuration (`NopeConfiguration.app`). The package has no
default policy and no default switch settings (decision 209): every app names its policy and the
details that come on when the master is turned off, and Photivra Nope Camera's values are pinned
against 1.1.0's by its unit tests (`AppConfigurationTests`). Another app built on these packages
may pass its own `MetadataPolicy` (issue #206); that policy is then that app's allowlist, and that
app's statement to document. A statement on this page is true of a file only when the app passed
`MetadataPolicy.documented`. The method stays the same: metadata is built from the policy, and
every file is read back against it before it is saved.

**Master switch: "Remove all optional details", on by default.**
- **When on,** every switch below is off, so files carry only the locked items, plus what the
  switches outside the master add: the Content Credentials signature (off by default), Standard
  File Tags (on), Preview in RAW Files (on; a switch from 1.3), and the details Photivra Nope
  Camera keeps outside the master (`NopeConfiguration.app.itemsOutsideRemoveAll`): Lens Correction
  Instructions (off, from 1.2; the maintainer's decisions of 2026-12-21 and 2026-12-25) and Noise
  Data (off, a switch from 1.3; the decisions of 2026-12-24 and 2026-12-29). The Settings row then shows "Fewest
  Details".
- **Turning on any single item** turns the master off, and the screen shows "Custom".
- **Turning the master back on** turns every item off again.
- **With the master off,** the user sets each item one by one.

The "Default" column below is each item's setting when the user turns the master off: Photivra
Nope Camera's choice, `NopeConfiguration.app.itemsOnWhenCustomizing`, which is empty from 1.2
(the maintainer's decision of 2026-12-21: the least metadata by default, and the person turns on
each item they want; 1.1 turned on seven). Because turning the master on clears every item,
turning it off always starts from these defaults.

### Switches (removing these never breaks the photo)

| Item | Default | What turning it off costs (shown in the app) | Device tag check |
|---|---|---|---|
| Location (latitude, longitude, altitude) | Off | Nothing. Location is only added if you turn it on | Not written by the system; written by the app from the device's location (see "Location") |
| Date and time taken | Off | Photos sorts by the date you saved it instead | Present (`DateTime*`, XMP dates) |
| Sub-second time | Off | Nothing visible | Present (`SubSecTime*`) |
| Time zone | Off | The photo's local time can't be converted to other zones | Present (`OffsetTime*`) |
| Camera make and model | Off | Apps can't show which phone took it | Present (`Make`, `Model`, HEIF `HostComputer`) |
| Lens make and model | Off | Apps can't show which lens took it | Present (`LensMake`, `LensModel`) |
| Exact camera model for RAW editors (`UniqueCameraModel`) | Off | Some RAW editors can't choose their camera-specific color profile and use the file's own color data instead. The DNG standard requires this tag, so when it's off, the app writes a generic value rather than none | Present |
| Lens correction instructions (DNG opcodes) | Off, with a switch of its own outside the master (from 1.2); settings and presets saved by 1.1.0 read it as off until the switch is set. The values might help link RAW files from one device | Editors can't use them to correct this lens's vignetting (darker corners). The pixels are never corrected either way | Present (`OpcodeList3`) |
| Noise data (`NoiseProfile`, `NoiseReductionApplied`) | Off, with a switch of its own outside the master (from 1.3; before, every DNG held it; the maintainer's decision of 2026-12-29); settings saved earlier read it as off until the switch is set. The figures change with the ISO; whether they differ between two devices of one model isn't checked | RAW editors can't use iOS's figures to set their noise reduction. The pixels are the same either way | Present (`NoiseProfile`). With the switch off, `NoiseProfile` is left out. iOS still writes `NoiseReductionApplied` into every DNG, as 0/0, which the DNG specification defines as "unknown" (measured on an iPhone 16 Pro Max, iOS 27.3.1); the read-back lets exactly that value through and refuses any other |
| Exposure settings (shutter, ISO, aperture, focal length) | Off | You can't see later how the photo was taken | Present (`ExposureTime`, `ISOSpeedRatings`, `FNumber`, `FocalLength` and related EXIF tags, in RAW and HEIF) |
| iOS version | Off | Nothing visible | Present (`Software`, XMP `CreatorTool`) |
| Maker notes (Apple) | Off | Nothing visible; they hold time since restart and per-photo IDs | Present (`0x927C`) |
| Copyright line (your name and copyright) | Off | Nothing; only written if you enter it. The text can link files to the person | Not written by the system; written by the app |
| App name and version ("Photivra Nope Camera" and its version) | Off | Apps can't show what made the file | Written by the app |
| Room light (videos; from 1.3) | Off | Nothing known. iOS's one fixed value in standard ProRes stays either way; any other value is kept only with the switch on, or when the person says so | Present in standard ProRes (`amve`), with the fixed value in every recording read so far |
| Preview in RAW Files (outside the master switch) | On (switch from 1.3) | Some apps may show no thumbnail for a RAW file. The RAW data is the same either way (see "The DNG's preview for file browsers") | Written by the app |
| Content Credentials signature (outside the master switch) | Off (issue #80) | The photo can't be checked for changes. The signature never has a timestamp (see "Content Credentials") | Written by the app |

Serial numbers, unique image IDs and raw data IDs are never written, by the system or by the app,
so they have no switch.

**In the app:** Settings › Privacy shows the master switch, a switch for each item above with its
"what turning it off costs" text, the signing switch, and the locked items, each with its
reason (`NopeCore.MetadataSettings`, `NopeUI.PrivacySettingsView`). Copyright Line shows a text
field under its switch while it is on. Location asks for location access when it is turned on (see
"Location"). The app passes the settings to the save pipeline, which applies them to
the next photo.

### Location

The Location switch (issue #43) is off by default and outside nothing: "Remove all optional
details" turns it off like every other item.

- **Asking:** turning the switch on asks for "while using the app" location access first
  (`LocationTagging.turnOn(in:)`); if access is declined or restricted, the switch stays off and
  Details in Each File says how to allow it in Settings. The app never asks for "always" access and has no
  background mode.
- **When it runs:** location updates run only while the switch is on, access is allowed and the
  camera is running (`LocationTagging.update(isOn:cameraIsRunning:)`); they stop on any
  interruption, in the background and when the camera stops, and the last location is then
  forgotten, so a photo never gets a location from an earlier session. A photo taken before the
  first location arrives has none. A reading that Core Location made more than 60 seconds before
  it delivered it is skipped (`CoreLocationProvider.maximumFixAge`, from the reading's
  `timestamp`), so a place the device was at earlier isn't written either. The last location is also
  forgotten when Core Location reports that it has none, and when the updates end by themselves;
  ended updates start again after a pause, a limited number of times. A location already delivered
  has no age limit while updates go on: Core Location pauses them while the device is still
  ([WWDC23, session 10180](https://developer.apple.com/videos/play/wwdc2023/10180)), so it is still
  where the device is. Core Location's `CLLocationUpdate.liveUpdates()` delivers
  updates only while it is iterated.
- **What is written:** exactly the GPS tags `GPSLatitudeRef`, `GPSLatitude`, `GPSLongitudeRef`,
  `GPSLongitude` and, when the system reports a valid altitude, `GPSAltitudeRef` and
  `GPSAltitude` (EXIF 3.0, 4.6.6), with the system's own values (`PhotoLocation`,
  `MetadataField.gpsFields`), and `GPSVersionID`, the fixed value 2.3.0.0, because EXIF requires
  it in a GPS directory; ImageIO on the iOS 27.2 Simulator doesn't add it to HEIF or JPEG itself,
  so the app writes it with every location (maintainer's decision of 2026-12-28). **Not written:** direction, speed, accuracy, satellites, GPS date or time, area or
  destination. The read-back rejects any other GPS tag (the GPS directory is no longer allowed
  as a whole).
- **How:** the DNG and the processed fallback get the location in AVFoundation's replacement
  metadata, like every other tag; a developed HEIF or JPEG copies the same allowlisted GPS fields
  from its DNG. The location is never supplied to the camera itself.
- **On the camera:** while the switch is on, an amber "Location On" chip says so, also in clean
  view.

### Front camera mirroring

Settings › Camera › Mirror Front Camera (issue #45), off by default (owner decision): photos are
saved as others see you. When on, a front camera photo is saved as the viewfinder shows it,
through the Orientation tag only: the mirrored value of the system's orientation (1↔2, 3↔4,
5↔6, 7↔8; TIFF 6.0 `Orientation`), so the Bayer RAW sensor data is unchanged
(`MetadataPlan.mirroredOrientation(_:)`). The photo output's own mirroring is turned off
(`AVCaptureConnection.videoMirrored = false`), so every photo starts unmirrored. The viewfinder
stays mirrored either way. A developed HEIF or JPEG is rendered from the DNG with its
orientation applied, so it shows the same direction with Orientation 1, like every developed
copy. Orientation is a locked item and the read-back accepts all eight values.

### Developed file options

Settings › Photos › HEIF and JPEG Copies (issue #57; File Options before 1.0.0): the color
space (Display P3 or sRGB) and the copy size (full, half or a quarter
of the RAW's width and height). They change only how the developed copies are encoded, never the
RAW; the only metadata they touch is EXIF `PixelXDimension` and `PixelYDimension` of a smaller
copy, set to its size. The defaults are the earlier encoding. The copies are always compressed at
maximum quality, 1.0 (`FilesConfig.copyQuality`; maintainer's decision of 2026-12-19); there is
no compression setting, and a lower quality saved before is ignored. A HEIF copy is always 10-bit
(`FilesConfig.heifBitDepth`; maintainer's decision of 2026-12-22) and a JPEG 8-bit; an 8-bit HEIF
choice saved before is ignored. Every combination is encoded and read back in the unit tests. The full list of what an
app can control, and what the app offers, is in
[`research/capture-and-file-settings.md`](research/capture-and-file-settings.md).

### Fixed tags and Color Space Tags

The Exif standard asks for a few tags that are fixed values and say nothing about the photo, the
device or the person. Until 1.3 one switch, Standard File Tags, covered them all. Since 1.3 (the
maintainer's decisions of 2026-12-28) each belongs to its own subject, and that switch is gone:

| Tag | Value | Files | When it is written |
|---|---|---|---|
| EXIF `ExifVersion` (`0x9000`) | `0232`, where the system's metadata has none | HEIF and JPEG | Always ("Locked") |
| EXIF `FlashpixVersion` (`0xA000`) | `0100` | HEIF and JPEG | Always ("Locked") |
| EXIF `ComponentsConfiguration` (`0x9101`) | Y, Cb, Cr (`1 2 3 0`) | HEIF and JPEG | Color Space Tags |
| EXIF `ColorSpace` (`0xA001`) | 1 (sRGB) for an sRGB copy, `0xFFFF` (Uncalibrated) for Display P3 | HEIF and JPEG; ImageIO drops it from a Display P3 JPEG | Color Space Tags |
| GPS `GPSVersionID` (`0x0000`) | 2.3.0.0 | Every file with a location | With every location ("Location") |
| IFD0 `DateTime` (`0x0132`) | The standard's blank date | DNG | Whenever Date and Time is off (below, "Four TIFF fields every DNG carries") |

Settings › Privacy › Details in Each File › Color Space Tags (`MetadataSettings.writesColorSpaceTags`)
is **on by default** and outside "Remove all optional details", like signing. Settings that had
Standard File Tags off have Color Space Tags off. The Exif standard asks for both of its tags in a
JPEG, so with it off the app's copies leave out two tags the standard requires.

ImageIO writes `ExifVersion` itself into the copies it develops, but a processed fallback encoded
from metadata without one had none. Each value comes from the allowlist
(the locked image structure fields); a value the system's own metadata already has is kept.
**Off** adds neither of the switch's tags. A DNG gets none either way, so the switch changes nothing
in it. The color profile isn't part of Color Space Tags: every file keeps its own ("Locked").

ImageIO can't write `YCbCrPositioning` (IFD0 `0x0213`), which exiftool also expects in a JPEG:
`CGImageProperties.h` has no key for it, and neither a `{TIFF}` value nor an XMP
`tiff:YCbCrPositioning` tag puts it in the EXIF block (macOS 27.2, 2026-11-16). Writing it, or
`ColorSpace` in a Display P3 JPEG, would need the app to edit the file's bytes, which AGENTS.md
allows only where no system API exists, with fuzzing; that is an open owner decision.

### Locked (always saved)

| Item | Why it can't be removed (shown in the app) |
|---|---|
| Image size, bit depth, compression and data layout | Without them the file can't be read at all |
| Color filter pattern | Tells editors which pixels are red, green and blue; without it the RAW has no color |
| Black and white levels | Without them shadows and highlights come out wrong |
| Color matrices and as-shot white balance | Without them colors are wrong |
| DNG version | Required by the DNG standard; editors refuse the file without it |
| Orientation | Without it the photo shows sideways or upside down |
| Color profile (HEIF and JPEG) | Without it colors look washed out or oversaturated |
| Version numbers (HEIF and JPEG): `ExifVersion` and `FlashpixVersion` | The photo file standard asks for them; the photo opens without them |

The locked items describe the file and the camera's sensor and color, not the person. Whether any of them
(the color matrices, the as-shot white balance, the black and white levels) differs between two
devices of the same model hasn't been checked, so the app doesn't say they can't identify a
device or link photos (`docs/TESTING.md`, "What was tested on real hardware").

### Videos

In development for 1.3.0 (issue #22). One set of switches, Settings › Privacy › Details in Each
File, covers photos and videos, with the same defaults: Remove All Optional Details is on, so a
video holds only what it needs to play.

The allowlist is `MovieMetadataPolicy.documented` (`MovieMetadataField.catalog`). Its items are
QuickTime metadata keys, in the movie or in one of its tracks. A name in the table starts with
`com.apple.quicktime.`, except those written with `org.smpte.` or `com.apple.proresraw.`.

**Assumption:** which of these iOS writes into a recording is not yet known from a recording checked
on an iPhone (device check VS1). The names are those of AVFoundation's constants. A wrong name removes an item; it can't let one through.

| Item | In a video | Written by |
|---|---|---|
| Location | `location.ISO6709`: one point, where the recording started; never a path or a compass direction | The app |
| Date and time taken | `creationdate`, to the second, when the recording started | The app |
| Time zone | The offset from UTC after that date, and the times in the movie's own headers, which are in UTC | The app; iOS |
| Camera make and model | `make`, `model` | iOS |
| Lens make and model | `camera.lens_model` | iOS |
| Exposure settings | `camera.focal_length.35mm_equivalent`, `camera.lens_irisfnumber`, `camera.framereadouttimeinmicroseconds`, `org.smpte.rdd18.camera.isosensitivity`, `org.smpte.rdd18.camera.shutterspeed_time`, `org.smpte.rdd18.camera.shutterspeed_angle`, `org.smpte.rdd18.camera.whitebalance` | iOS |
| iOS version / app name and version | `software`, as a photo's `Software` tag | The app |
| Copyright line | `copyright`, only when entered (`author` for a name, which Settings has no field for) | The app |
| Lens correction instructions | ProRes RAW only: whether the file keeps the lens's correction data (**assumption**, VS1). The picture is never corrected either way | iOS |
| How a video above 60 frames a second is meant to play, always written | `com.apple.quicktime.full-frame-rate-playback-intent`: 1 for the rate recorded, 0 for slow motion | The app |
| Needed to develop ProRes RAW, always kept | `com.apple.proresraw.whitebalance.bycct.colormatrices`, `com.apple.proresraw.whitebalance.bycct.whitebalancefactors` | iOS |

Sub-second time, the exact model for RAW editors and maker notes have no counterpart in a video.

- **The codec and its name.** A video's picture is in the one codec it was recorded in, and the
  read-back refuses any other: HEVC (`hvc1`, `hev1`), ProRes 422 HQ (`apch`), ProRes 422 (`apcn`),
  ProRes 422 LT (`apcs`), ProRes 422 Proxy (`apco`), ProRes RAW HQ (`aprh`) or ProRes RAW (`aprn`). The
  encoder may write its name into the file; only "HEVC", "Apple ProRes 422 HQ", "Apple ProRes 422",
  "Apple ProRes 422 LT", "Apple ProRes 422 Proxy", "Apple ProRes RAW" and "Apple ProRes RAW HQ" pass
  (`MovieAllowlist.compressorNames`). **Assumption:** these are the names Core Media writes; none is
  read from a recording of an iPhone yet (device check VS1). A file with another name isn't saved.
- **The log curve.** The system marks a Log video's picture with the curve's name, in a box named `logs`:
  `com.apple.rec2020.apple-log` for Apple Log and `com.apple.apple-wide-gamut.apple-log` for Apple Log 2
  (`MovieAllowlist.logCurveName`). Only the name of the curve recorded passes, and only in a Log video.
- **The nominal viewing room.** iOS marks standard ProRes video with the light of the room it is meant to be
  seen in, in a box named `amve` (ITU-T H.274, "Ambient viewing environment"): 314 lux with the white point
  D65. It is a fixed reference, the same in every recording read so far (an iPhone 16 Pro Max with iOS
  27.3.1, 2026-12-30), not a measurement. Only exactly this value passes, and only in ProRes 422
  (`MovieAllowlist.nominalViewingEnvironment`). Any other value, in any format, follows the Room Light
  switch of Details in Each File (`MetadataItem.viewingEnvironment`, off by default): off, it is an entry
  the app leaves out, and the app asks before it keeps such a video; on, the box is saved as iOS wrote it.
- **The sample groups.** From 60 frames a second, iOS lists which frames of an HEVC video belong together in
  a box named `csgm`, the compact form of `sbgp` (mp4ra.org). It holds numbers of frames and nothing about
  the person, the place or the device.
- **An item iOS writes is kept or removed, never made up.** An item the app writes is compared
  with the app's own text when the file is read back.
- **Never saved, whatever is on:** content identifiers, the camera's identifier, tracks that
  record detected faces, bodies or animals, any other timed metadata, and iXML.
- **The headers' times.** A QuickTime movie, its tracks and their media each hold a creation and a
  modification time, in whole seconds, in UTC. iOS always writes them: `AVAssetWriter`,
  `AVAssetExportSession` and `AVMutableMovie` offer no way to leave them out (measured on iOS 27.2 in
  the Simulator, 2026-12-24; a recording straight from an iPhone's camera is checked in VS1). Unless
  Date and Time Taken and Time Zone are both on, the app sets these fields to zero in the finished
  file (`MovieHeaderTimes`), then reads the whole file back; a file that still holds a time isn't
  saved. This is the one place where the app removes metadata by writing bytes, not through a system
  API. An app that shows a creation time may then show January 1, 1904, or none.
- **Timecode.** Each video has a timecode track with one value, its first frame's hours, minutes,
  seconds and frames. With Settings › Video › Timecode on Time of Day, that is the time the
  recording started, so it is written only while Date and Time Taken is on; otherwise the timecode
  starts at zero. Record Run, which the person chooses, starts each video where the last one ended.
  It holds no date or time of day, but it shows how much was recorded since it was last reset, and
  lets someone put a person's videos in order. It goes on whether Date and Time Taken is on or off
  (the maintainer's decision of 2026-12-28). The read-back checks the value. A video whose timecode
  can't be added, for example because there is no room for the copy, is saved without one, and the
  camera says so.
- **File names.** A video saved to Photos is named like a photo: by its date only when the file
  holds it and Neutral File Names is off, otherwise at random. Clip Names, for recordings on an
  external drive, puts the camera's letter, the reel, the scene and the take the person set in the
  file's name, never inside the file. Mark Good Take, on the camera after such a video was saved, adds
  `_G` to that name on the drive and changes nothing in the file (`ExternalStorage.append`). iOS gives a new file on a drive a name of its own (`IMG_0001.MOV`); the app renames it once
  the file has passed its check. If iOS refuses, the camera says that the file has another name.

## How each file's metadata is built and checked

**Built from the allowlist, never by deleting.** `MetadataPlan.properties(for:from:)` starts
from an empty dictionary and copies in only the values of the tags below that the switches
allow, from the system's metadata. A tag the system adds that isn't listed here is never copied.

- **DNG:** written by AVFoundation with that dictionary as the replacement metadata
  (`AVCapturePhotoFileDataRepresentationCustomizer.replacementMetadata(for:)`;
  `AVCapturePhotoOutput.h`: "To replace metadata, pass a replacement dictionary"). ImageIO can't
  write DNG, and AVFoundation writes the RAW image data itself, so the sensor data is never
  re-encoded by the app (`docs/ARCHITECTURE.md`, "From capture to Photos").
- **HEIF and JPEG developed from the RAW:** encoded by ImageIO from a rendered image that has no
  metadata, with the dictionary built from the DNG's (already allowlisted) metadata, orientation
  "up", no embedded thumbnail, maximum quality, a 10-bit HEIF, and the person's file options (color
  space and size; see "Developed file options"). The development demosaics the sensor data and
  applies the file's white balance and color matrices, with noise reduction, sharpening, local
  contrast, local tone mapping and lens correction turned off, and with no tone curve (issue
  #353; `DevelopmentOptions.toneCurveAmount` 0 in `App/NopeUI/Configs/DevelopmentConfig.swift`):
  the image stays linear to the scene, and only the output color space's standard transfer
  function is applied when it is encoded. It looks flat and low in contrast, for editing
  afterwards. Until 1.2.0 a Look setting also offered Standard, one global tone curve (Core
  Image's default for the camera); a stored or preset Standard is now read as no curve. A
  LUT can add that curve before the LUT, with Tone Curve with LUTs.

  The development never changes the RAW. (`CoreImageRAWRenderer`; on-screen appearance is a
  device check.)
- **Processed fallback (a lens without RAW):** written by AVFoundation with the replacement
  dictionary, like the DNG.

**Read back before saving (fail closed).** Every finished file is read back before signing and,
when signed, again after signing, by
the project's own reader (`MetadataFileReader`): every tag in every TIFF directory (IFD0, EXIF,
GPS, interoperability, SubIFDs, and any chained IFD such as a thumbnail), every JPEG segment,
every HEIF box, item, item property and reference, and every XMP property. ImageIO then opens the
file as Photos would: it must be exactly one image of its format, and every key it reports must
be allowed. `MetadataVerifier` rejects the whole photo, and nothing is saved, if:

- a tag, block, XMP property or ImageIO key is one the app leaves out: an optional detail whose
  switch is off, or an entry on the left-out list (`docs/file-data.json`);
- an allowed text has a value the app didn't write (for example the exact camera model when the
  generic one was asked for, or a date with a time zone when the time zone is off);
- a tag a DNG can't be opened without is missing (`DNGVersion`, `UniqueCameraModel`,
  `ColorMatrix1`, `CFARepeatPatternDim`, `CFAPattern`);
- the DNG's RAW image data (IFD0's tiles or strips) isn't byte-for-byte the data of the system's
  own DNG for the same capture;
- anything can't be read.

**An entry the lists don't name (from 1.3.0).** Such an entry is kept as iOS wrote it, marked
"Not recognized" on Every Tag, and the camera says so once after saving unless Note Unrecognized
Entries is off. Before 1.3.0 it stopped the file from being saved, so an entry a new iOS version
adds would have stopped every photo. An entry the app doesn't recognize could hold something that
ties a file to a device; the entry sweep before each release (`docs/TESTING.md`) keeps the lists
complete.

The fuzz and property tests (`MetadataFailClosedFuzzTests`) inject random tags, a simulated
future system tag (`0xC7FF`) in every format and directory, unexpected segments and items
(XMP, multi-picture, thumbnails, gain maps), and random byte damage, and check that every such
file is rejected and no input crashes the reader.

### Lens correction instructions

The system leaves the camera's lens correction instructions (`OpcodeList3`) out of the DNG it makes
with the app's own metadata, so the app adds them (`PhotoSaver`, `DNGLensCorrectionLayout`). While the
Lens Correction Instructions switch is on (it is off by default), it copies the list from the system's own DNG of the same
photo, byte for byte, into the saved DNG. It does so only when:

- the list holds nothing but known corrections of vignetting (darker corners), `FixVignetteRadial`
  and `GainMap` (DNG 1.7, chapter 7), each exactly as long as its kind says, and a
  `GainMap` with one map for one color plane or three for three, as the system gives a black picture
  of a RAW with fewer maps than planes. A list with anything else is refused whole
  (`DNGLensCorrections.isAllowed(_:)`);
- the DNG with the list still opens, passes the read-back, holds the same RAW image data, and holds
  the same bytes as the camera's list.

Otherwise the DNG is saved without the list, and What's in This Photo says it isn't stored. The pixels
aren't changed either way, and a signature covers the list. With the switch off, the app writes no
list. HEIF and JPEG copies never hold one. A copy shared without optional details has none.

The switch is off by default (the maintainer's decision of 2026-12-25). In RAW photos taken with one
iPhone, the `FixVignetteRadial` list of a camera was the same, byte for byte, in every photo compared.
Whether another iPhone of the same model has the same values isn't known, so the list is treated as
data that might help link the RAW files of one device.

### Exact tags by format

Written by the system or by the app only when listed here. `MetadataPlanTests` asserts these sets
for all 16,384 switch combinations in every format.

| Group | DNG | HEIF and JPEG |
|---|---|---|
| Locked: image structure | IFD0 `NewSubfileType`, `ImageWidth`, `ImageLength`, `BitsPerSample`, `Compression`, `PhotometricInterpretation`, `StripOffsets`, `SamplesPerPixel`, `RowsPerStrip`, `StripByteCounts`, `PlanarConfiguration`, `TileWidth`, `TileLength`, `TileOffsets`, `TileByteCounts`, `DefaultCropOrigin`, `DefaultCropSize`, `ActiveArea`; EXIF `ExifVersion`, `PixelXDimension`, `PixelYDimension` | IFD0 `XResolution`, `YResolution`, `ResolutionUnit`, `YCbCrPositioning` (HEIF also `TileWidth`, `TileLength`); EXIF `ExifVersion`, `ComponentsConfiguration`, `FlashpixVersion`, `PixelXDimension`, `PixelYDimension` |
| Locked: color filter pattern | `CFARepeatPatternDim`, `CFAPattern`, `CFAPlaneColor`, `CFALayout` | — |
| Locked: levels | `BlackLevelRepeatDim`, `BlackLevel`, `WhiteLevel`, `BaselineExposure` | — |
| Locked: color calibration | `ColorMatrix1`, `ColorMatrix2`, `AsShotNeutral`, `CalibrationIlluminant1`, `CalibrationIlluminant2` | — |
| Locked: DNG version | `DNGVersion`, `DNGBackwardVersion` | — |
| Locked: orientation | `Orientation` | `Orientation` |
| Locked: color profile | — | EXIF `ColorSpace`; the ICC profile (JPEG `APP2`, HEIF `colr`) |
| Exact camera model for RAW editors | `UniqueCameraModel`, always present; "Generic camera" when off (Photivra Nope Camera's configuration, `MetadataConfig.text`) | — |
| Location | the GPS directory pointer and, in it, only `GPSVersionID`, `GPSLatitudeRef`, `GPSLatitude`, `GPSLongitudeRef`, `GPSLongitude`, `GPSAltitudeRef`, `GPSAltitude` (see "Location") | same |
| Date and time taken | `DateTime`, `DateTimeOriginal`, `DateTimeDigitized` | same, plus HEIF XMP `photoshop:DateCreated`, `xmp:CreateDate`, `xmp:ModifyDate` (the system writes these. A fraction or a zone is accepted only while its switch is on, and may be missing even then: HEIF photos checked on an iPhone on 2026-12-25 had no zone in them with Time Zone on. The EXIF tags hold it) |
| Sub-second time | `SubSecTime`, `SubSecTimeOriginal`, `SubSecTimeDigitized` | same |
| Time zone | `OffsetTime`, `OffsetTimeOriginal`, `OffsetTimeDigitized` | same |
| Camera make and model | `Make`, `Model`, `HostComputer` | same |
| Always in a DNG, empty when their switch is off | `DateTime`, `Make`, `Model`, `Software`: the value above when the switch is on, an empty text when it is off (see below) | — (left out when off) |
| Lens make and model | EXIF `LensMake`, `LensModel`, `LensSpecification`; DNG `LensInfo` | EXIF `LensMake`, `LensModel`, `LensSpecification` (never ImageIO's `{ExifAux}` copies, which it would write as XMP `aux:` properties) |
| Lens correction instructions | `OpcodeList1`, `OpcodeList2`, `OpcodeList3` | — |
| Noise data | `NoiseProfile`, `NoiseReductionApplied` | — |
| Exposure settings | EXIF `ExposureTime`, `FNumber`, `ExposureProgram`, `PhotographicSensitivity`, `SensitivityType`, `ShutterSpeedValue`, `ApertureValue`, `BrightnessValue`, `ExposureBiasValue`, `MaxApertureValue`, `MeteringMode`, `Flash`, `FocalLength`, `SubjectArea`, `SensingMethod`, `SceneType`, `ExposureMode`, `WhiteBalance`, `FocalLengthIn35mmFilm`, `SceneCaptureType`, `LightSource`, `FlashEnergy` | same |
| iOS version / app name and version | `Software`: "Photivra Nope Camera 0.x.y" (app), the system's version (iOS), or "Photivra Nope Camera 0.x.y (27.2.1)" (both) | same, plus HEIF XMP `xmp:CreatorTool` with the same value. A HEIF or JPEG developed from the DNG takes the system's version back out of the DNG's value, so it never nests the app's name (`MetadataPlan.systemVersion(fromSoftware:)`) |
| Maker notes | EXIF `MakerNote` | same |
| Copyright line | `Copyright`, only when entered (`Artist` for a name, which Settings has no field for) | same, plus HEIF XMP `dc:rights` (`dc:creator` for a name) with the same value |
| A LUT as develop settings (only for a photo with a LUT in use and LUT in RAW Files on, issue #362) | IFD0 `XMLPacket` (`0x02BC`, 700), only with exactly the bytes the app made for this photo | — |
| Content Credentials (signed files only) | IFD0 tag `0xCD41` | JPEG `APP11`; HEIF top-level `uuid` box with the manifest's identifier `D8FEC3D6-1B0E-483C-9297-5828877EC481` (C2PA 2.1, appendix A); a `uuid` box of any other kind is refused |
| The preview for file browsers (issue #131), unless Preview in RAW Files is off | IFD0 `SubIFDs`, pointing to one preview directory that holds only `NewSubfileType` (1, a preview), `ImageWidth`, `ImageLength` (longest side at most 1024), `BitsPerSample` (8, 8, 8), `Compression` (7, JPEG), `PhotometricInterpretation` (6, YCbCr), `StripOffsets`, `SamplesPerPixel` (3), `RowsPerStrip`, `StripByteCounts` and `PlanarConfiguration` (1). A DNG without a preview is allowed too (see below) | — |

**Four TIFF fields every DNG carries (issue #65).** On an iPhone 16 Pro Max with iOS 27.2.1,
`AVCapturePhoto.fileDataRepresentation(with:)` returns no file at all for a Bayer RAW photo unless
the replacement metadata's `{TIFF}` dictionary has `DateTime`, `Make`, `Model` and `Software`
(measured with debug runs on the device; Apple doesn't document it). Leaving out any one fails;
`HostComputer` and the resolution keys aren't needed; an empty text for each of the four works,
and `NSNull` doesn't. So every DNG's dictionary has all four (`MetadataPlan.requiredRAWTIFFFields`):
the real value when the item's switch is on, and an empty text, never a made-up value, when it is
off. An empty field says nothing about the date, camera or software. `DateTime` is instead the Exif
standard's unknown form, 19 characters of blanks and colons (`MetadataPlan.unknownDateTime`), which `exiftool -validate` accepts where it reports the empty
text as an invalid date; it holds no date either. The read-back accepts each of the four when its
switch is off only if it is that value (empty: one NUL, a count of 0, only NULs, or the tag left
out; and for `DateTime`, any blank date: at most 19 characters, each a
blank or a colon, with or without NUL padding): which encoding AVFoundation writes is a device
check below; a digit or any other text fails. HEIF
and JPEG don't need them, so they leave them out when the switch is off. `UniqueCameraModel`
keeps its "Generic camera" value. That text is Photivra Nope Camera's configuration
(`MetadataConfig.text`): the package writes, and the read-back asks for exactly, the printable
ASCII text the app gives it.

**Containers.** A JPEG may hold only `APP0` (JFIF), `APP1` (EXIF), `APP2` (ICC profile), the
empty IPTC record ImageIO always writes in `APP13` (no fields; checked byte for byte), and the
image's structure segments; no XMP segment, comments, other `APPn` segments or data after the
end of the image. A HEIF may hold only the image (`hvc1` items, or a `grid` of them), its `Exif`
item, the XMP item when an XMP property above is on, and the image's layout properties; no
thumbnails (`thmb`) or auxiliary images (`auxl`, such as depth or gain maps).

**The DNG's preview for file browsers (issue #131).** Every DNG the app saves holds one small
JPEG picture when one can be made, unless Preview in RAW Files is off (from 1.3), so Finder, Files and other browsers can show a thumbnail. The app makes it from the
same RAW data (`DNGPreviewWriter`, `NopeDevelop`) and adds it before the file is read back and
signed, so a signature covers it. It is extra data: the RAW image data in IFD0 is the camera's,
byte for byte, which the read-back checks with and without the preview. The preview holds no
details of its own. Its directory holds only the tags above, with those values
(`DNGPreviewRules`), and its JPEG may hold only `APP0` (JFIF), `APP1` (EXIF) with just the EXIF
pointer and the picture's own `ColorSpace`, `PixelXDimension` and `PixelYDimension`, `APP2` (ICC
profile), the empty IPTC record in `APP13`, and the image's structure segments: no date, device,
exposure, location or XMP. It is at most 1024 pixels on its longest side (768 when 1024 doesn't fit) and 1,048,576 bytes (300,000 before 1.2.0),
at JPEG quality 1.0 where that fits, otherwise 0.8, 0.6 or 0.4. These sizes and qualities are
Photivra Nope Camera's configuration (`FilesConfig.dngPreview`); the writer and
the read-back both take them from the app, and an app that turns the preview off saves every DNG
as the camera wrote it, where a preview then fails the read-back. A HEIF
or JPEG with a preview, a DNG with a second embedded picture, or a preview that breaks any of these
rules fails the read-back. The preview is optional data, not an optional detail, so its switch is outside "Remove all
optional details" (`MetadataSettings.writesRAWPreview`). With the switch off no preview is made
and one in the file fails the read-back; a copy made with When Sharing keeps the preview its saved
file has. When it can't be
made, or the file with it fails the read-back, the DNG is saved as the camera wrote it, without a
preview, and the photo is saved; when signing fails only with the preview, the DNG is saved signed
without it.

**A LUT in the DNG (issue #362).** The read-back records the bytes of tag 700 in a
DNG's IFD0 and accepts them only when a LUT is in use, LUT in RAW Files is on and they equal, byte for byte, the packet
the app made for this photo (`DNGLookSettings`). Any other packet, a second one, the tag in
another directory or in another format, or the tag in a photo without a LUT fails the read-back.
The settings go in before the preview and the signature, so both checks and the signature cover
them. The copy without optional details is made without them: that copy is checked against the
allowlist alone, with no LUT's packet to compare with, and a LUT's name is an optional detail.
ImageIO reports no additional key for the tag (macOS 27.3, 2026-12-22).

**ImageIO's own keys.** When the read-back opens a file with ImageIO, it also accepts the keys
ImageIO derives from the image rather than from a tag in the file
(`MetadataPlan.derivedImageIOKeys`: `ColorModel`, `Depth`, `PixelWidth`, `PixelHeight`,
`ProfileName`, `DPIWidth`, `DPIHeight`, `PrimaryImage`, `HasAlpha`, `IsFloat`, `IsIndexed`),
a JPEG's `{JFIF}` dictionary and, in a HEIF only, the `ContentLightLevelInfo` dictionary and
the top-level `Headroom` key (`MetadataPlan.heifDerivedImageIOKeys`). The iOS 26.5 Simulator's
reader reports `Headroom` on every HEIF the app writes, where iOS 27.2 reports
`ContentLightLevelInfo`; on both, the HEIF block check finds no box, item or property beyond the
allowed ones. Any other ImageIO key fails the read-back.

### Device checks

The checks above run on every saved file. These still need a real device, because the
Simulator has no camera and no real DNG can be made in a unit test:

- the saved DNG passes the read-back for the default settings, all switches on, and a few
  combinations in between, on each lens (AVFoundation adds nothing beyond the replacement
  metadata, and keeps the required DNG tags);
- the reference RAW image data matches the saved DNG's (the two flattenings give identical
  sensor data);
- AVFoundation writes the noise tags only when they are in the replacement dictionary: with Noise
  Data off a RAW is still saved, holds neither tag, and opens in Photos and a RAW editor. Checked
  off a device on 2026-12-30: three of the app's own DNGs with both tags taken out of the first
  directory open in LibRaw 0.22, dcraw 9.28 and darktable 4.6.1 with the same sensor data and the
  same developed picture as with them, and pass `exiftool -validate`. Not checked: Apple's RAW
  decoder, Lightroom, Camera Raw and Capture One, and a file the app itself saved with the switch
  off;
- with Lens Correction Instructions on, the saved DNG's `OpcodeList3` equals the one in the system's
  own DNG byte for byte, and with it off the saved DNG has none ("Lens correction instructions"
  above);
- AVFoundation writes the maker note only when it is in the replacement dictionary;
- the developed HEIF (10-bit) and JPEG look right and pass the read-back;
- the processed fallback HEIF passes the read-back;
- the add-only prompt appears once, and a RAW plus HEIF shows as two photos in Photos, or as one,
  which shows the HEIF, with HEIF chosen in Paired with RAW;
- an exiftool dump of each saved file matches the tables above;
- with "Remove all optional details" on (the default) and with every switch on, a RAW is saved
  (issue #65), and the saved DNG's `Make`, `Model` and `Software` are empty with the
  switches off: note which encoding AVFoundation uses (one NUL, a count of 0, or the tag left
  out), and that the read-back accepts it; with Date and Time off, a RAW is saved, its `DateTime` is the 19-character blank date, byte for byte (exiftool
  `-IFD0:ModifyDate -b`), and `exiftool -validate` reports no date warning;
- on a lens without Bayer RAW, the processed fallback HEIF (and JPEG) is saved with "Remove all
  optional details" on: it is written through the same `fileDataRepresentation(with:)` call
  without the four TIFF fields, and whether AVFoundation needs them for a processed photo too
  wasn't measured (issue #65 measured RAW only). If it fails ("The photo wasn't taken. Try
  again."), the fallback needs the same empty fields;
- with Location on and access allowed, the saved DNG, HEIF and JPEG carry exactly the GPS tags
  in "Location" (note whether AVFoundation adds `GPSVersionID` to the DNG), the location is
  right in Photos, and with Location off no file has a GPS directory;
- a mirrored front camera photo (Mirror Front Camera on) shows mirrored, and an unmirrored one
  (the default) shows as others see you, in Photos and a RAW editor, for the DNG, HEIF, JPEG and
  the processed fallback, in portrait, both landscapes and upside down; and whether the system
  mirrored front camera photos before the app turned the photo output's mirroring off;
- a signed DNG, HEIF and JPEG are saved and open in Photos and a RAW editor, and validate with
  c2patool (issue #66); with maker notes on, an exiftool dump of the signed DNG's maker note
  matches the unsigned one's (the maker note moves 12 bytes, and its offsets are assumed to be
  relative to its own start).
