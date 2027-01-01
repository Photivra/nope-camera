# Photivra Nope Camera privacy policy

Effective date: 2027-01-01. Last updated: 2027-01-01. App version: 1.2.0.

This policy covers the Photivra Nope Camera app for iPhone and iPad, and its Apple Watch app, published by
Shackelford Creative, LLC. It doesn't cover photivra.com or other Photivra products, which have their own policies.

## What we collect

Nothing. The app has no accounts, analytics, ads or crash reporting, and makes no network connections.
It sends nothing to us or to anyone else. We can't see your photos, your videos, your settings, how
you use the app, or that you use it at all. Its App Store privacy label says "Data Not Collected".

The App Store gives the developer totals from Apple's own records, such as how many times the app
was viewed in the store and downloaded. The app itself sends nothing.

## No network connections

The app contains no networking code. To check, turn on App Privacy Report (Settings › Privacy &
Security). It lists every domain an app contacts during the last 7 days, starting from when you
turn it on. The app should list none. iOS itself, for example iCloud Photos, makes its own
connections.

- **Links.** The About screen's links open only when you tap them, in your browser or the App Store,
  under their own privacy settings. The app never asks for a rating and doesn't record whether you
  tapped a link. App Store ratings and reviews are public.
- **Apple Watch.** The watch app sends only your commands, such as the shutter and the delay, to your
  iPhone, and gets back only short status, such as "Saved and signed", never photos, videos or photo
  details. Of a video, it gets only the length, whether it is signed and whether frames are missing.
  watchOS and iOS carry these messages between your paired devices in their own way;
  neither app opens a network connection.

## What stays on your device

The app doesn't sync or send any of this:

- **Your photos and videos.** Each photo goes straight to your photo library, and each video goes
  there when the recording ends, or to a drive if you choose one. The app stores no copy of either. It
  keeps small previews of recent photos and videos in memory until it goes to the background.
- **Files on a drive.** A photo or video you save to an external drive is only there, not in Photos;
  while the drive isn't connected, it goes to Photos. The app sees the
  drive's name and free space, and checks whether a file name is taken. It doesn't open or list your
  other files. It doesn't encrypt the files it saves, so anyone who has the drive
  may be able to open them. If the drive is removed, or the app is closed, before a video is saved, an
  unfinished file can stay on the drive. The app hasn't checked that file, so it may hold details you
  turned off, and the app can't delete it. With Clip Names on, the camera letter, reel, scene and take
  you set, and the mark of a good take, are in the video's file name on the drive, never inside the
  file.
- **Details of your last photo or video.** The app keeps them in memory, to show you, until it quits.
- **Your settings and presets.** They are in the app's own storage and your device backups. They
  include an identifier of the microphone and of the drive you choose, so that the app can use them
  again; these are never written into a file. What you type, such as a preset or scene name or your
  Copyright Line, goes through the keyboard you use, as any typing does.
- **Your LUTs.** The app reads a .cube file only when you pick it or open it in the app. It
  checks the file and keeps it, with its name and switches, in its own storage and your device
  backups. A backup you export is saved where you choose.
- **Temporary files.** Saving some photos (such as a RAW with a HEIF or JPEG copy as one photo),
  sharing a photo and exporting a backup of your LUTs use a temporary file. So does each video, which
  is too large to keep in memory. The app deletes the file when that ends, or the next time the app
  opens. If your device locks while a video is saving, the app can still read the video's temporary
  file, so that it can finish. You can turn this off with Finish Saving While Locked; the video may
  then be lost.
- **Logs.** The app writes no photos, videos or sound, and none of their details, to the system log.

## Permissions

- **Camera:** to take the photos and videos you ask for.
- **Microphone, only for video:** to record sound with your videos. iOS asks your permission when you
  first use Video with Sound on. While the camera is in Video with Sound on, the app also listens
  before you record, to show the sound level; it keeps none of that sound. If you turn on Headphone
  Monitoring, the sound is also played to your headphones. Recorded sound is saved only in the video
  file. With Sound off, or in Photo, the app doesn't use the microphone.
- **Photos, add only:** to save your photos and videos. iOS doesn't let the app see your existing ones.
- **Drives, only if you save to one:** to save photos or videos to an external drive.
- **Location, only if you turn it on:** off by default. If you turn it on, iOS asks your permission
  and shows the location arrow while the app uses it. The app writes the location into the photos
  and videos you take, and never sends it anywhere. A video gets one point, where the recording
  started, never your path.

You can change each permission at any time in Settings.

## What's written into your photos and videos

By default the app removes the optional details it knows, such as the date and time, the camera and
lens model and your location, and adds no signature. A file keeps what it needs to open and to display
or play correctly, such as its size, color data and orientation. A RAW file also keeps a small preview
picture, unless you turn that off. The same switches cover photos and videos, and you turn on other
details one switch at a time.

If iOS writes an entry the app doesn't recognize, the app keeps it in the file and marks it "Not
recognized" in What's in This Photo or What's in This Video. Such an entry could hold something that
links your files to each other or to your device. Unless you turn the note off, the app tells you once
for each new entry. If an entry you turned off can't be removed from a video, the app asks whether to
keep the video.

The app explains each switch, and `docs/PRIVACY.md` in the public source code lists every item.

The app never writes serial numbers into your photos or videos. It writes no unique image IDs unless you turn
on Maker Notes: Apple's maker notes hold IDs for each photo, which can link your photos.

## The signature (Content Credentials)

Signing is off by default; you turn it on or off in Settings. A signature lets anyone check whether
the file has changed since it was signed. It names the app and its version as the maker. It is not
proof: anyone could make a file that says the same, and it doesn't show who took the photo or video. An edit,
or sharing in a way that converts the file, removes or breaks it; to keep it, share the original
file.

- **The key.** Each photo and video gets a new signing key, made inside your device's Secure Enclave. The key
  never leaves it and is discarded after one use, so signatures can't link your photos and videos
  to each other or to your device.
- **What it contains.** The app name and version (the same for everyone), a random ID for that file, a
  description of the photo or video as a camera capture (for a video, also its format, what the camera
  did to it, and whether stabilization was on), and a certificate whose details are the same for every
  user (no name, email, device or location). It holds no date or time.
- **LUTs.** If you used a LUT, the signature of a copy or a video says that a LUT you chose was
  applied.
- **LUTs in RAW files.** With LUT in RAW Files on (off by default), a RAW file holds the LUT's color
  table as settings for RAW editors, signed or not, and its signature says that it holds a LUT you
  chose. A LUT only you have can link those files to each other and to your device, with or without
  its name.
- **LUT names.** The file and the signature name the LUT only if you turn on LUT Name.

## What your device may still do outside the app's control

iOS and the Photos app handle a photo or video once it is in your library. In Settings, then Honesty, the app
explains each of these and names the setting where there is one:

- **iCloud Photos.** With standard protection, Apple holds the keys. With Advanced Data Protection,
  only your devices do. Some photo metadata and Shared Albums stay under standard protection.
- **Enhanced Visual Search.** Photos may privately compare landmark regions with Apple's servers. You
  can turn it off in Settings › Apps › Photos.
- **On-device analysis.** Photos recognizes people and pets and classifies scenes on your device.
  Names you give people sync through iCloud.
- **Sharing.** Photos includes the location unless you turn it off under Options. Other details, such
  as the date and device model, may still be sent.
- **Share with App Developers.** If you opt in, Apple may share aggregated, non-identifying crash and
  usage statistics with developers, never your photos or videos.
- **Siri.** If you use Siri with the app, Siri may send your spoken requests to Apple.
- **What Photos records.** Photos keeps its own record of when each photo or video was added and by which app.
  It isn't in the file, and the app can't change it.
- **Location.** With Location on, iOS may exchange data with Apple to work out where you are. The app
  receives only the location iOS reports.
- **Live Activities.** iOS may show the app's Live Activity on a paired Apple Watch, in CarPlay or on
  a Mac. It shows only counts and status, never a photo or its details.
- **App use.** iOS records when you use any app, for Screen Time and suggestions.

## What no app can remove

Every camera sensor leaves a faint, unique noise pattern. With enough of your photos or videos,
forensic tools can match them to the same camera, and no app can fully remove it. Anything that can be
seen in a photo or video, or heard in a video, stays in it.

## This website

nope.photivra.com uses no cookies, analytics or JavaScript, and loads nothing from other sites. It is hosted on GitHub Pages, which receives your IP address when you load a page ([GitHub's privacy statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement)).

## Children

The app collects no data from anyone, including children.

## Changes to this policy

A new version is published at this address with a new effective date, and the change is noted in the
app's release notes. Collecting data would be against the project's rules, so we don't expect a
change that does.

## Open source

The app is free and open source under the GNU General Public License, version 3. Anyone can read
the code to check these statements: [github.com/Photivra/nope-camera](https://github.com/Photivra/nope-camera).

## Contact

- **Email:** [hello@photivra.com](mailto:hello@photivra.com). The app never sends email. If you write to us, our email service providers store your message and email address. We use them only to reply to you, and delete messages after 1 year, or sooner if you ask.
- **GitHub:** [open an issue](https://github.com/Photivra/nope-camera/issues). Issues are public, so please don't include personal information.
- **Security problems:** report them privately with the repository's private vulnerability reporting (Security › Report a vulnerability).
