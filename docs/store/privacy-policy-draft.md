# Photivra Nope Camera privacy policy

Effective date: 2026-12-29. Last updated: 2026-12-29. App version: 1.2.0.

This policy covers the Photivra Nope Camera app for iPhone and iPad, and its Apple Watch app, published by
Shackelford Creative, LLC. It doesn't cover photivra.com or other Photivra products, which have their own policies.

## What we collect

Nothing. The app has no accounts, analytics, ads or crash reporting, and makes no network connections.
It sends nothing to us or to anyone else. We can't see your photos, your settings, how you use the
app, or that you use it at all. Its App Store privacy label says "Data Not Collected".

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
  iPhone, and gets back only short status, such as "Saved and signed", never photos or their
  details. watchOS and iOS carry these messages between your paired devices in their own way;
  neither app opens a network connection.

## What stays on your device

The app doesn't sync or send any of this:

- **Your photos.** Each photo goes straight to your photo library, and the app stores no copy. It
  keeps small previews of recent photos in memory until it goes to the background.
- **Details of your last photo.** The app keeps them in memory, to show you, until it quits.
- **Your settings and presets.** They are in the app's own storage and your device backups. A preset
  name you type goes through the keyboard you use, as any typing does.
- **Your picture styles.** The app reads a .cube file only when you pick it or open it in the app. It
  checks the file and keeps it, with its name and switches, in its own storage and your device
  backups. A backup you export is saved where you choose.
- **Temporary files.** Saving some photos (such as a RAW with a HEIF or JPEG copy as one photo),
  sharing a photo and exporting a backup of your picture styles use a temporary file. The app
  deletes it when that ends, or the next time the app opens.
- **Logs.** The app writes no photo data or photo details to the system log.

## Permissions

- **Camera:** to take the photos you ask for.
- **Photos, add only:** to save your photos. iOS doesn't let the app see your existing photos.
- **Location, only if you turn it on:** off by default. If you turn it on, iOS asks your permission
  and shows the location arrow while the app uses it. The app writes the location into the photos
  you take, and never sends it anywhere.

You can change each permission at any time in Settings.

## What's written into your photos

By default the app removes every optional detail and adds no signature. A file keeps only what it
needs to open and display correctly, such as its size, color data and orientation. You turn on other
details one switch at a time, such as the date and time, the camera and lens model, or your location.
The app explains each one, and `docs/PRIVACY.md` in the public source code lists every item.

The app never writes serial numbers into your photos. It writes no unique image IDs unless you turn
on Maker Notes: Apple's maker notes hold IDs for each photo, which can link your photos.

## The signature (Content Credentials)

Signing is off by default; you turn it on or off in Settings. A signature lets anyone check whether
the file has changed since it was signed. It names the app and its version as the maker. It is not
proof: anyone could make a file that says the same, and it doesn't show who took the photo. An edit,
or sharing in a way that converts the file, removes or breaks it; to keep it, share the original
file.

- **The key.** Each photo gets a new signing key, made inside your device's Secure Enclave. The key
  never leaves it and is discarded after one use, so signatures can't link your photos to each other
  or to your device.
- **What it contains.** The app name and version (the same for everyone), a random ID for that file, a
  description of the photo as a camera capture, and a certificate whose details are the same for every
  user (no name, email, device or location). It holds no date or time.
- **Picture styles.** If you used a picture style, the signature of a copy says that a style you chose
  was applied.
- **Picture styles in RAW files.** With Picture Style in RAW Files on (off by default), a RAW file
  holds the style's color table as settings for RAW editors, signed or not, and its signature says that
  it holds a style you chose. A style only you have can link those files to each other and to your
  device, with or without its name.
- **Style names.** The file and the signature name the style only if you turn on Picture Style Name.

## What your device may still do outside the app's control

iOS and the Photos app handle a photo once it is in your library. In Settings, then Honesty, the app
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
  usage statistics with developers, never your photos.
- **Siri.** If you use Siri with the app, Siri may send your spoken requests to Apple.
- **What Photos records.** Photos keeps its own record of when each photo was added and by which app.
  It isn't in the file, and the app can't change it.
- **Location.** With Location on, iOS may exchange data with Apple to work out where you are. The app
  receives only the location iOS reports.
- **Live Activities.** iOS may show the app's Live Activity on a paired Apple Watch, in CarPlay or on
  a Mac. It shows only counts and status, never a photo or its details.
- **App use.** iOS records when you use any app, for Screen Time and suggestions.

## What no app can remove

Every camera sensor leaves a faint, unique noise pattern. With enough of your photos, forensic tools
can match them to the same camera, and no app can fully remove it. Anything visible in a photo stays
in it.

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
