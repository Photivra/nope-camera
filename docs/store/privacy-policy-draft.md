# Photivra Nope Camera privacy policy

Effective date: 2026-11-23. Last updated: 2026-12-24. App version: 1.2.0.

This policy covers the Photivra Nope Camera app for iPhone and iPad, and its Apple Watch app, published by
Shackelford Creative, LLC. It doesn't cover photivra.com or other Photivra products, which have their own policies.

## The short version

The app doesn't collect any data. It has no accounts, no analytics, no ads and no crash reporting,
and it makes no network connections. Your photos, videos and settings stay on your device, or on a
drive you choose, in places you control.

## What we collect

Nothing. The app doesn't send any information to us or to anyone else. We can't see your photos,
your videos, your settings, how you use the app, or that you use it at all. The App Store privacy
label for the app says "Data Not Collected".

The App Store gives the developer totals from Apple's own records, such as how many times the app
was viewed in the store and downloaded. They come from Apple, not from the app. The app itself
sends nothing.

## No network connections

The app contains no networking code and makes no network connections. To check, turn on App
Privacy Report (Settings › Privacy & Security). It lists every domain an app contacts during the
last 7 days, starting from when you turn it on. The app should list none. iOS itself, for example
iCloud Photos, makes its own connections.

The links in the app, on the About screen, leave the app only when you tap them. The source
code and this policy open in your web browser. Rate or Review opens the App Store's page for
rating or reviewing the app. The app doesn't fetch any of them; your browser or the App Store
does, under its own privacy settings. The app never asks you for a rating and doesn't record
whether you tapped a link. Ratings and reviews you write in the App Store are public.

The Apple Watch app sends only your commands, such as the shutter and the delay, to the app on your
iPhone, and gets back only short status, such as "Saved and signed". No photos, videos or photo
details go to the watch. Of a video, it gets only the length and whether it is signed. watchOS and
iOS carry these messages between your paired devices in their own way; neither app opens a network
connection.

## What stays on your device

- **Your photos and videos.** The app saves each photo straight to your photo library. It saves
  each video there when the recording ends, or to a drive if you choose one. It keeps no copy of
  either. While it is open it keeps small previews of your recent photos and videos in memory, to
  show them to you; they are released when the app goes to the background. Saving a RAW together
  with a HEIF or JPEG copy as one photo needs a short-lived file; Photos takes it, and the app
  deletes anything left.
- **Temporary files for videos.** A video is too large to keep in memory, so the app records it to
  a temporary file in its own storage. The file is deleted once the video is saved or can't be
  saved. If the app is closed before that, the file is deleted the next time the app opens. If your
  device locks while a video is saving, the app can still read its temporary file until the video
  is saved, so that it can finish. You can turn this off with Finish Saving While Locked; the video
  may then be lost.
- **Videos on a drive.** If you choose to record to an external drive, the video is saved only
  there, not on your device or in Photos. The app can use only the file it records; it can't list
  or read anything else on the drive. The app doesn't encrypt the video, so anyone who has the
  drive may be able to open it. If the drive is removed, or the app is closed, before the video is
  saved, an unfinished file can stay on the drive. The app hasn't checked that file, so it may hold
  details you turned off, and the app can't delete it. With Clip Names on, the scene name you type
  is in the video's file name on the drive, never inside the file.
- **Details of your last photo or video.** To show you what's in the photo or video you just took,
  the app keeps a list of its details in memory. The list is gone when the app quits.
- **Your settings and presets.** Your choices (formats, privacy switches, signing and other
  options) and any presets you save are stored on your device in the app's own storage. They
  include an identifier of the microphone and of the drive you choose, so that the app can use them
  again. These are never written into a video. The app doesn't sync or send them. Like other app
  data, they are included in your device backups. A preset or scene name you type goes through the
  keyboard you use, as any typing does.
- **Your picture styles.** The .cube files you import in Picture Styles are read only when you
  pick them in the app or open them in it from another app, checked, and kept in the app's own
  storage with their names and switches. The app doesn't sync or send them; like other app data,
  they are included in your device backups. A backup you export is saved where you choose.
- **Temporary files.** Sharing a photo from the app, and exporting a backup of your picture
  styles, use a temporary file. The app deletes it when that ends, or the next time the app opens.
- **Your viewfinder tables.** The .cube files you import in Viewfinder Look are read only when you
  pick them, checked, and kept in the app's own storage with their names. They change only what the
  camera shows; they are never written into a video. The app doesn't sync or send them; like other
  app data, they are included in your device backups.
- **Logs.** The app writes no photos, videos or sound, and none of their details, to the system
  log.

## Permissions

- **Camera:** to take the photos and videos you ask for.
- **Microphone, only for video:** to record sound with your videos. iOS asks your permission when
  you first use Video with Sound on. While the camera is in Video with Sound on, the app also
  listens before you record, to show the sound level; it keeps none of that sound. If you turn on
  Headphone Monitoring, the sound is also played to your headphones. Recorded sound is saved only
  in the video file. With Sound off, or in Photo, the app doesn't use the microphone.
- **Photos, add only:** to save your photos and videos. The app can only add them to your library.
  iOS doesn't let it see your existing photos or videos.
- **Drives, only if you record to one:** to save videos to an external drive. iOS asks your
  permission when you tap Record to a Drive.
- **Location, only if you turn it on:** location is off by default. If you turn it on, iOS asks
  your permission and shows the location arrow while the app uses it, and the location is written
  into the photos and videos you take. A video gets one point, where the recording started, never
  your path. The app never sends it anywhere.

You can change each permission at any time in Settings.

## What's written into your photos and videos

By default the app removes every optional detail and adds no signature. A file keeps only what it
needs to open and to display or play correctly (such as its size, color data and orientation). The
same switches cover photos and videos. You choose which other details to add, one switch at a time,
for example the date and time, the camera and lens model, or your location. The app explains each
one, and `docs/PRIVACY.md` in the public source code lists every item.

The app never writes serial numbers into your photos or videos, and writes no unique image IDs
unless you turn on Maker Notes: Apple's maker notes hold IDs for each photo, which can link your
photos.

## The signature (Content Credentials)

Signing is off by default. When you turn it on, each photo and video is signed so that anyone can
check whether the file has changed since it was signed. The signature names the app and its version
as the maker. It is not proof: anyone could make a file that says the same, and it doesn't show who
took the photo or video. An edit, or sharing in a way that converts the file, removes or breaks the
signature; to keep it, share the original file.

- A new signing key is made for every photo and video inside your device's Secure Enclave, used
  once and then discarded. The key never leaves the Secure Enclave. Because every file has its own
  key, signatures can't link your photos and videos to each other or to your device.
- The signature contains: the app name and version (the same for everyone), a random ID for that
  file, a description of the photo or video as a camera capture (for a video, also its format, what
  the camera did to it, and whether stabilization was on), and a certificate whose details are the
  same for every user (no name, email, device or location). The signature holds no date or time.
- A copy saved with a picture style also says that a style you chose was applied. It names the
  style only if you turn on Picture Style Name.
- With Picture Style in RAW Files on (off by default), a RAW file saved with a picture style
  holds the style's color table as settings for RAW editors, signed or not. A style only you have
  can link those files to each other and to your device, with or without its name. A signed one also says that it holds a style you chose. The
  file and the signature name the style only if you turn on Picture Style Name.
- You can turn signing off in Settings.

## What your device may still do outside the app's control

Once a photo or video is in your library, iOS and the Photos app handle it. The Honesty screen in
the app (Settings, then Honesty) explains each of these and names the setting where there is one:

- **iCloud Photos.** With standard protection, Apple holds the keys to iCloud Photos. With
  Advanced Data Protection, only your devices do. Some photo metadata and Shared Albums stay
  under standard protection.
- **Enhanced Visual Search.** Photos may privately compare landmark regions with Apple's servers.
  You can turn it off in Settings › Apps › Photos.
- **On-device analysis.** Photos uses on-device analysis to recognize people and pets and to
  classify scenes. Names you give people sync through iCloud.
- **Sharing.** When you share from Photos, location is included unless you turn it off under
  Options. Other details, such as the date and device model, may still be sent.
- **Share with App Developers.** If you opt in, Apple may share aggregated, non-identifying crash
  and usage statistics with developers. They never include your photos or videos.
- **Siri.** If you use Siri with the app, Siri may send your spoken requests to Apple.
- **What Photos records.** Photos keeps its own record of when each photo or video was added and
  which app added it. That record isn't in the file, and the app can't change it.
- **Location.** With Location on, iOS works out where you are, and it may exchange data with
  Apple to do that. The app receives only the location iOS reports and never sends it anywhere.
- **Live Activities.** iOS may also show the app's Live Activity on a paired Apple Watch, in
  CarPlay or on a Mac. It shows only counts and status, never a photo or its details.
- **App use.** iOS keeps its own record of when you use any app, for Screen Time and
  suggestions.

## What no app can remove

Every camera sensor leaves a faint, unique noise pattern. With enough of your photos or videos,
forensic tools can match them to the same camera. No app can fully remove it. And anything that can
be seen in a photo or video, or heard in a video, stays in it.

## This website

This policy is published at nope.photivra.com. The site uses no cookies, no analytics and no JavaScript, and loads nothing from other sites. It is hosted on GitHub Pages, which receives your IP address when you load a page ([GitHub's privacy statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement)).

## Children

The app collects no data from anyone, including children.

## Changes to this policy

If this policy changes, the new version is published at this address with a new effective date,
and the change is noted in the app's release notes. Any change that would collect data is
against the project's rules, so we don't expect one.

## Open source

The app is free and open source under the GNU General Public License, version 3. Anyone can read
the code to check these statements: [https://github.com/Photivra/nope-camera](https://github.com/Photivra/nope-camera).

## Contact

Questions about this policy: write to [hello@photivra.com](mailto:hello@photivra.com), or open an issue in the GitHub repository, [github.com/Photivra/nope-camera/issues](https://github.com/Photivra/nope-camera/issues). Issues are public, so please don't include personal information. To report a security problem privately, use the repository's private vulnerability reporting (Security › Report a vulnerability).

The app never sends email, and it collects nothing. If you choose to write to us by email, your message and email address are stored by our email service providers. We use them only to reply to you. We delete messages after 1 year, or sooner if you ask.
