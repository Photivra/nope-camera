# Marketing for 1.1.0: the App Store page and nope.photivra.com

Written 2026-11-28 on branch `plan-1.1.0`. A design for the maintainer to approve: copy, layout and mockups. The maintainer answered its first fifteen questions on 2026-11-28 (section 10); section 11, the two custom product pages, was added the same day by decision 15. No app code, no site code and no store file was changed for it. Nothing here is submitted or published.

Figures: [marketing-1.1/index.html](marketing-1.1/index.html) (entry page), [marketing-1.1/custom-pages.html](marketing-1.1/custom-pages.html) (the two custom product pages), [marketing-1.1/site-home.html](marketing-1.1/site-home.html) (the home page, one responsive page for phone and desktop width) and [marketing-1.1/screenshots.html](marketing-1.1/screenshots.html) (the screenshot set as captioned frames). They are self-contained HTML: inline CSS, no scripts, no fonts or other requests. Every app screen in them is a schematic placeholder drawn in HTML, labeled as one; none is a capture.

Contents: 1. What is fixed · 2. Message hierarchy · 3. Wording rules · 4. App Store text · 5. Screenshots · 6. The site's home page · 7. Search, accessibility, performance and agents · 8. Claim table · 9. Where this is built · 10. Decisions (1 to 15, decided 2026-11-28) · 11. Two custom product pages · 12. New questions (16 to 19)

How this was made, and its limits:

- Read: AGENTS.md, `docs/PRIVACY.md`, `docs/research/privacy-claims.md`, the Honesty strings, `docs/store/` (the claim table C1 to C12 and the store page plan), `store/metadata/en-US/`, `site/` and `docs/design/nope-site.md`, `docs/plans/1.1.0.md`, `docs/design/release-1.1.md`, and group Y's `store/screenshots/README.md` on branch `n110-Y`.
- Apple's screenshot specifications page was read on 2026-11-28 (section 5.5). Limits change; confirm each in App Store Connect when uploading.
- **Nothing was built, run on a device or measured.** Character and byte counts were counted by script. The mockups were opened in a browser at 390 and 1280 px wide.
- This design describes 1.1.0 as planned. **Every sentence that rests on a 1.1 item, a research gate or an open device check is marked, and is dropped if that item does not ship or its check is not recorded** (section 8). The rule of `docs/store/README.md` stands: nothing is claimed that is not shipped and verified at release.

## 1. What is fixed

Decided by the maintainer on 2026-11-28, and taken as fixed here:

1. **Audience:** mainly RAW photographers. Privacy and signing each get their own strong section; neither is buried.
2. **Lead promise:** unprocessed RAW. One frame, Bayer DNG, never ProRAW or merged frames, and the app says when a lens can't save unprocessed RAW.
3. **Surfaces:** the App Store text, the App Store screenshots, and nope.photivra.com.
4. **Ships with 1.1.0,** with every gated claim marked and dropped if its item doesn't ship.
5. **Voice:** plain and factual, with short confident headlines. US English.
6. **No names:** no other app or company's product is named in a comparison. The difference is described without names.
7. **Screenshots:** a short caption above each app screen on a plain brand background; five or six screens, one feature each, RAW first.

Kept from 1.0.0 and not reopened: the rules of [`docs/store/STORE-PAGE-PLAN.md`](../store/STORE-PAGE-PLAN.md), section 1 (no "tested" or "verified" on the page, no quality claims, pictures are what they appear to be, Inter for captions, black ground, teal only for the wordmark's period) and the rules of [`nope-site.md`](nope-site.md), section 2 (no tracking, no external requests, no JavaScript).

## 2. Message hierarchy

One promise, then two reasons to trust it, then what the photographer controls.

| Order | Message | Headline | The one sentence under it | Rests on |
| --- | --- | --- | --- | --- |
| 1 | **Unprocessed RAW** | Unprocessed RAW. One frame. | By default, each photo is one frame of sensor data, saved as Bayer RAW (DNG): never ProRAW, never merged frames. | C1 |
| 1a | The app says when it can't | No RAW on this lens? It says so. | If a lens can't save unprocessed RAW, the app tells you before you shoot and labels the photo. | C2 |
| 2 | **Private** | No network. No analytics. No accounts. | The app makes no network connections, and each file keeps only what you choose. | C4, C5, C6, C7, C8 |
| 3 | **Signed** | Signed. Checkable. Your choice. | A cryptographic signature (Content Credentials, C2PA) shows whether a file has changed since it was signed. It is not proof of who took a photo. | C9, M9, M10 |
| 4 | **Control** | Manual when you want it. | Open it and shoot, or set focus, shutter, ISO and white balance yourself. | M2, M3 |
| 5 | **Honest about the limits** | Honest about the limits. | The app says what it can't do, in the app. | C10 |
| 6 | Free and open source | (no headline; the closing line) | Anyone can read the code to check these statements. | C12 |

How the order shows on each surface:

- **Search result** (icon, name, subtitle, the first three screenshots): message 1, 1a and 2.
- **The store page above "more":** the description's first paragraph carries 1, 2 and 3 in three sentences.
- **The site:** hero (1), then one section each for 1, 2, 3, 4 and 5, in that order.
- **What is new in 1.1.0** is never a headline. New features sit as sentences under the message they belong to (a preview in RAW files under 1; sharing a copy and the app-switcher cover under 2; the Light Meter and themes under 4), and in the What's New field.

The difference from phone cameras is said without names: "never ProRAW, never merged frames", "noise reduction, sharpening and local tone mapping turned off", "no digital zoom". Each is a statement about this app.

## 3. Wording rules

These add to `docs/store/README.md`, "Rules the text follows", and to `docs/research/privacy-claims.md`. They are what a reviewer checks the copy against.

| Say | Never say | Why |
| --- | --- | --- |
| "Unprocessed RAW" as the name of the file kind, with "one frame" or "single-frame Bayer RAW (DNG)" in the same view | "Zero processing", "no processing", "truly unprocessed", "straight from the sensor", "untouched" | AGENTS.md, rule 3; claim 28: even a RAW has passed through the camera's own electronics. Decision 1 |
| "With as little processing as the camera allows", once in the description's RAW section and once on the site | | The scoped sentence that always accompanies the headline |
| "Wherever the lens allows it", "on a lens that can save RAW" | "Every photo is RAW" | C2: some lenses can't save RAW |
| "Never ProRAW", "never merged frames" | Any other app's or maker's name; "unlike", "better than" | Maintainer's decision 6. ProRAW is used as a plain, factual name of a file kind (maintainer's decision, 2026-11-12) |
| "Cryptographically signed", "Content Credentials (C2PA)", "anyone can check a signature", "shows whether the file has changed since it was signed" | "Proof", "proves", "authentic", "real", "verified", "tamper-proof", "since it was taken" | C9; release-1.1.md, section 16. "It is not proof" stays next to every signing claim. Decision 2 |
| "No network connections", "no networking code", "no analytics, no ads, no accounts" | "Can't be tracked", "anonymous", "untraceable", "safe", "secure", "guarantee" | Claims 1 and 9: the sensor's noise pattern stays in every picture |
| "Optional details are removed by default", "you choose what each file keeps" | "No metadata", "metadata-free", "clean" | The files keep what a RAW needs to open (`docs/PRIVACY.md`) |
| "Switch lenses" | "Zoom" | C1 and M1 |
| What the app does | How good a photo looks: "sharper", "true to life", "pro", "best", "faster" without a recorded measurement | Store page plan, rule 3 |

Names: "Photivra Nope Camera" in all text, then "the app". "nope." only as the wordmark and in quoted interface text. The tagline "Processing? Nope. Tracking? Nope. Network? Nope." is used whole, and each part is followed at once by its scoped sentence (section 6.2).

## 4. App Store text

Files are in `store/metadata/en-US/`. Counts are characters, except keywords, which App Store Connect limits in bytes. Tags such as ⟨M11⟩ in the listings below are not part of the text: each points to a row of the claim table (section 8). A sentence with a tag is removed, or replaced as its row says, if its gate is open at submission. Untagged sentences rest on claims C1 to C12, already in the listing.

### 4.1 Name

`Photivra Nope Camera` (20 of 30). No change.

### 4.2 Subtitle

> Unprocessed RAW. No tracking.

29 of 30. Rests on C1 and C4. Today: "RAW photos. No tracking." (24). Alternatives that fit: “Single-frame RAW. No tracking.” (30); “One-frame RAW. No tracking.” (27). Decision 3.

### 4.3 Promotional text

> Unprocessed RAW wherever the lens allows: one frame per photo, never ProRAW, never merged. No network connections, no analytics. Cryptographically signed if you choose.

168 of 170. Rests on C1, C2, C4, C9; "Cryptographically" rests on M9. If M9's review is open, the last sentence is "Signing if you want it." (152 of 170 with that ending). This field can change without a new version, so it is the one place a gated sentence can be added after release when its check is recorded.

### 4.4 Description

3,891 of 4,000 characters without the tags (4,001 with the store-only last line of section 4.5), after the changes the maintainer decided on 2026-11-29 (section 8.4), before the RAW group gained strings 327 and 329 (2026-12-07). Today's description is 1,985.

```text
Photivra Nope Camera saves unprocessed RAW by default, wherever the lens allows it: one frame of sensor data per photo, never ProRAW and never merged frames. It makes no network connections, and it can cryptographically sign each photo. Open it and shoot: there's nothing to set up. ⟨M9⟩
Photivra (foh-TIV-ruh, /foʊˈtɪvɹə/) ⟨M16⟩

ONE FRAME. UNPROCESSED RAW.
• With RAW on, as it is from the start, each photo from a lens that can save RAW is a single-frame Bayer RAW (DNG), with as little processing as the camera allows. These photos are never ProRAW or merged frames.
• No AI image processing in your RAW photos.
• If a lens can't save unprocessed RAW, the app tells you before you shoot, unless you turn that marker off, and labels the photo.
• You can also save HEIF or JPEG, or save them in place of the RAW: the app develops each copy from the same single frame, with no frames merged, and with noise reduction, sharpening and local tone mapping turned off.
• There is no digital zoom. Pinch to switch lenses: the picture is never enlarged or cropped. ⟨M1⟩
• Each RAW file holds a small preview, so file browsers can show a thumbnail. What's in This Photo lists it. ⟨M11⟩

NO NETWORK. NO TRACKING.
• The app contains no networking code and makes no network connections. No analytics, no ads, no accounts.
• Check it yourself with App Privacy Report in Settings: the app should list no domains.
• Optional details, such as the time zone, iOS version and maker notes, are removed by default. You choose what each photo keeps.
• Location is off by default. So is Focus on Faces: autofocus and auto exposure don't follow faces unless you turn it on.
• The app can only add photos to your library. iOS doesn't let it see your existing photos.
• Share a copy without its optional details. The picture data is the same, and the photo in your library isn't changed. ⟨M12⟩
• When you leave the app, its picture in the app switcher is covered. ⟨M13⟩

CRYPTOGRAPHICALLY SIGNED, IF YOU CHOOSE ⟨M9⟩
• Turn on signing and each photo carries Content Credentials (C2PA), signed with a new key each time, so signatures can't link your photos together. Signing is off by default.
• Anyone can check a signature. It shows whether the file has changed since it was signed, and names Photivra Nope Camera and its version as the maker. ⟨M9⟩
• It is not proof: anyone could make a file that says the same, and it doesn't show who took the photo.
• A signature covers the file exactly as saved. An edit, or a share that converts the file, removes or breaks it. To keep it, share the original file. ⟨M10⟩
• After each save, the app says whether the photo was signed. ⟨M17⟩

MANUAL WHEN YOU WANT IT
• Manual Controls: set focus, shutter, ISO and white balance yourself, or leave any of them on auto. ⟨M2⟩
• Timer, Burst, Interval, Astro and Bracket. Every frame is saved as its own photo. The app never merges frames. ⟨M3⟩
• Light Meter: a reflected-light reading from the camera's own meter, with suggested settings. The app states its limits. ⟨M14⟩
• Night Mode turns the app's own screens red on black. ⟨M4⟩
• Appearance: nine color themes, or your own two colors. ⟨M15⟩

HONEST ABOUT THE LIMITS
• What's in This Photo lists the details in the files of your last photo. The Honesty screen says what your device may still do outside the app's control, and what no app can remove, such as the sensor's faint noise pattern.

ON IPHONE, IPAD AND APPLE WATCH
• Open the camera from the Lock Screen, Control Center or the Action button. ⟨M5⟩
• On iPad, the app works in both orientations and in a window beside other apps. ⟨M6⟩
• The Apple Watch app is a remote shutter for the iPhone: take a photo, start a timer, or start and stop a burst. It takes no photos itself. ⟨M7⟩
• Siri and Shortcuts can use the app only if you turn on Assistant Access. It is off by default. ⟨M8⟩

FOR EVERYONE
• The volume buttons work as a shutter.
• Help, a manual inside the app, explains each feature and setting, with search. It works without a connection. ⟨M18⟩

Free and open source under the GNU GPL, version 3.
```

What changed from 1.0.0, and why:

- **The first paragraph** leads with RAW, then the network, then signing: the three messages in the order of section 2. "Wherever the lens allows it" keeps the first sentence true on a lens without RAW.
- **The second line** is the pronunciation (release-1.1.md, section 35; ⟨M16⟩).
- **Seven groups in place of five.** The three lead groups have new headings that match the site's sections; "MANUAL WHEN YOU WANT IT" and "ON IPHONE, IPAD AND APPLE WATCH" are the two paragraphs the 1.0.0 store page plan drafted (section 2.2) and held back for their device checks. They are still held back by the same checks (⟨M2⟩ to ⟨M8⟩).
- **Each bullet is one sentence or two that can be removed alone.** A group with no bullets left is removed with its heading; the site drops the section in the same build.
- **The RAW group** (brought in step with release-1.1.md, 2026-12-07): its second bullet is string 327, the scoped No AI headline (proof: `scripts/check-no-ai.sh` and `scripts/check-archive.sh`), and its fourth is string 329, word for word.
- **The signing group** says what a signature is before what it isn't, and keeps "It is not proof" as its own bullet. The last bullet (an edit breaks a signature) is claim 22 of `docs/research/privacy-claims.md`.

### 4.5 The store-only last line

Kept from 1.0.0 (decided 2026-11-23): App Store Connect's description ends with one more line that is not in `description.txt`, because the site shows that file word for word:

> The camera screenshots show the app with a photo taken by the developer in place of the live camera picture.

It is needed while the camera screenshots are Simulator captures with the developer's photo as the viewfinder picture (section 5.3).

### 4.6 Keywords

```text
raw,dng,bayer,unprocessed,manual,privacy,metadata,exif,c2pa,content credentials,offline,astro,burst
```

99 of 100 bytes. A keyword is a claim. `manual` rests on M2; `astro` and `burst` on M3. If those gates are open at submission:

```text
raw,dng,bayer,unprocessed,privacy,private,metadata,exif,c2pa,content credentials,offline,open source
```

100 of 100 bytes. 1.1.0 submits this second list until M2 and M3 are recorded (2026-12-07). Left out on purpose: words in the name ("camera", "nope", "photivra"); "proraw" (a keyword can't say "not"); "signed" alone and "authentic" (they invite the reading that a photo is proven; "c2pa" and "content credentials" name the standard); "pro", "best", "ai"; any other app's or company's name. Decision 10.

### 4.7 What's New in 1.1.0

1,642 of 4,000 characters without the tags. Plain sentences from the user-facing lines of the CHANGELOG, with Shutter Sound first as the plan orders (plan, 5.6). Every line is a 1.1 item: **a line is included only if its item shipped and its check is recorded.**

```text
• Shutter Sound is now a setting, off by default. Where iOS requires a shutter sound, it still plays. ⟨#128, R2⟩
• Help: a manual inside the app, with search and an A to Z of every feature and setting. It works without a connection. ⟨M18: #190 to #193⟩
• Share a copy without its optional details from the Last Photo viewer. Choose how in Settings › Privacy › When Sharing. ⟨#132, R9⟩
• RAW files hold a small preview, so file browsers can show a thumbnail. ⟨#131, R11⟩
• A new photo shows at once as saving, and is marked saved only when the save is confirmed. ⟨#129 steps 1 and 2⟩
• You can take the next photo while the last one is still saving. ⟨#129 step 3, R3⟩
• Light Meter, in Pro Tools: a reflected-light reading from the camera's own meter, with suggested settings. ⟨#184, R16⟩
• Appearance: nine color themes, or your own two colors, from the last tile in Q. ⟨#138⟩
• Apple Watch: start and stop a burst from the watch, and one clear status at a time. ⟨#181, #171⟩
• When you leave the app, its picture in the app switcher is covered. ⟨#136, R10⟩
• A name the app gives a shared copy has no date unless the file holds one. ⟨#133, #132, R9⟩
• Shooting Modes: choose which modes show in the camera's row. The setting that capped a burst is gone (#180); Start Burst stays. ⟨#172, #180⟩
• Half-press: a light press on the Camera Control can lock focus, or focus and exposure. Off by default. ⟨#130, R6⟩
• Level: a two-axis level when the camera points straight up. ⟨#152⟩
• Clean view hides the status bar and the Home indicator. Night Mode shows the app's own red time and battery. ⟨#175, #176⟩
• The Honesty screen lists four more limits: deleting is not erasing, copies outside the app, backups to a computer, and updates to the app. ⟨#137⟩
• Send Feedback and Report a Problem on the About screen. They open Mail or the browser only when you tap them. ⟨#144⟩
```

- No "bug fixes and improvements" line. Fixes that a person would notice are named in the CHANGELOG's own words when the list is final.
- The line about taking the next photo during a save is included only if step 3 of #129 is built (R3 decides). No line says "faster" or "quicker": a speed sentence needs R3's or R15's recorded numbers, and then states what was measured.
- A line with two sentences or two halves loses only the part whose item is open. The watch line is "Apple Watch: start and stop a burst from the watch." with #181 alone and "Apple Watch: one clear status at a time." with #171 alone; the clean view and Night Mode sentences (#175, #176) and the Shooting Modes and burst-cap sentences (#172, #180) each stand alone. The file-name line needs Share… (#132), because a shared copy is the only file the app names; names in Photos (R7) are not claimed.
- The Help line is the release's manual (plan 3.62). It is included only if Help is in the build with its entry points (#190, #192) and device check 38 is recorded.
- The capture speed and battery work (#179, #104) has no line drafted. If any part ships, its line is written from `docs/design/BURST.md`'s recorded numbers.

### 4.8 Fields that don't change

Support URL, privacy policy URL, marketing URL (`https://nope.photivra.com/`), copyright, categories, age rating and price: as in the store page plan, section 2. App Privacy stays "Data Not Collected"; it is rechecked on the 1.1.0 build because Share… (#132) and Send Feedback (#144) hand data to the system only when the person acts.

## 5. Screenshots

Figure: [marketing-1.1/screenshots.html](marketing-1.1/screenshots.html).

### 5.1 Layout

The 1.0.0 layout, kept (store page plan, section 4): black ground; one caption line in Inter Semi Bold, white, sentence case, with a period; an optional second line in Inter Regular at 70% white; then the captured screen, unedited, with the device's own corner radius and no device frame. The first image carries the wordmark lockup. No hands, bezels, badges, stars or "new".

Changed for 1.1.0: six iPhone images in place of the planned eight to ten, one feature each, and RAW first and second. Captions are shorter and each ends in a period.

As shipped (measured from the 1.1.0 pictures in 1.2.0, #286): the caption band's type is 4.2% of the picture's height on iPhone and 3% on iPad, and the screen is scaled to fill the height between the captions and the bottom margin, centered. The values are in `store/screenshots/tools/compose.py`.

### 5.2 iPhone: six images

| # | File | Caption | Second line | App screen and state | Gate | The same fact in the description |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `01-camera.png` | Unprocessed RAW. One frame. | Never many frames stacked into one. | Camera, wide lens, default state: the teal seal and “RAW” in the status line. Wordmark lockup in the band | C1, C4 | Lead; RAW group, bullet 1 |
| 2 | `02-no-raw-lens.png` | No RAW on this lens? It says so. | (none) | Camera on a lens without RAW: the amber “Processed” marker | C2 | RAW group, bullet 2 |
| 3 | `03-honesty.png` | No network. No analytics. | Check it in App Privacy Report. | Settings › Honesty, top of the page: No Network, No Data Collected, Check It Yourself | C4; C5 for the second line | Privacy group, bullets 1 and 2 |
| 4 | `04-details-in-each-photo.png` | You choose what each file keeps. | Optional details are removed by default. | Settings › Privacy › Details in Each Photo, defaults: Remove All Optional Details on, Location off | C6, C7 | Privacy group, bullets 3 and 4 |
| 5 | `05-signed-photo.png` | Cryptographically signed, if you choose. | Shows if the file has changed since it was saved. | What’s in This Photo for a signed RAW (Sign Each Photo on): the summary and the Content Credentials rows | C9, C10; M9 for “Cryptographically” | Signing group, bullets 1 to 3 |
| 6 | `06-manual-controls.png` | Manual when you want it. | Focus, shutter, ISO, white balance. | Camera with Manual Controls on: the readout row, one dial open, and the Light Meter scale if #184 ships | M2; M14 for the Light Meter scale | Control group, bullet 1 |

- **The first three** carry messages 1, 1a and 2 for someone who sees only the search result.
- **Image 5 is new:** the 1.0.0 set showed the Sign Each Photo switch, off. This one shows a signed photo's details, which is what a signature looks like in the app. Its second line keeps "Off by default" and "not proof" on the image itself.
- **Image 6** shows the Light Meter scale only if #184 ships with the scale: R16 must show that the offset keeps updating with a manual shutter and ISO (plan 4.3). If R16 passes only for auto exposure, the sheet is built without the scale and image 6 is captured without it.
- **Image 6** is left out if M2's device check is open; the set then has five images, which the maintainer's decision allows.
- **Not shown, as in 1.0.0:** Compare, any "before and after", a gallery of photos, and any picture presented as a result.

### 5.3 What fills the viewfinder

As in 1.0.0 (store page plan, section 5.2, option B): the camera screens are captured in the Simulator with one photo the developer took with the app as the viewfinder picture, shown by the Debug-only `-NopeSimulatedViewfinderImage` argument, and the store-only line of section 4.5 says so. Screens without a viewfinder are plain Simulator captures. If the maintainer captures the iPhone camera screens on a device instead, the store-only line is reworded to match. Decision 11.

### 5.4 The reserve image

| File | Caption | Second line | App screen and state | Gate |
| --- | --- | --- | --- | --- |
| `07-share-copy.png` | Share a copy without the details. | The photo in your library isn't changed. | The summary of a copy without optional details, before the share sheet (release-1.1.md, section 7.4) | M12: #132 shipped; R9; device check 15 |

It is not part of the six. It stays in reserve for the main page (decision 6) and is image 4 of the privacy-first custom product page (section 11). It is the only image of a screen that does not exist yet, besides the Light Meter scale in image 6.

### 5.5 Sizes to upload

From Apple's [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/), read 2026-11-28. One to ten screenshots per size; JPEG or PNG; no transparency.

| Set | Size (portrait) | Images | What the page says | Capture source |
| --- | --- | --- | --- | --- |
| iPhone with Dynamic Island, large display | 1320 × 2868 | 6 | Smaller iPhone sizes are scaled from it | iPhone Pro Max Simulator of that size |
| iPhone with Dynamic Island, medium display | 1206 × 2622 | 6 | Listed as required: "At least one screenshot for iPhone with Dynamic Island (medium display)" | iPhone Pro Simulator of that size |
| iPhone Duo, outer display | 1398 × 2034 | 6 | "Starting in April 2027, screenshots will be required for any app using the iOS 27.1 SDK or later"; a set earns the "made for iPhone Duo" badge | iPhone Duo Simulator, closed |
| iPhone Duo, inner display | 2007 × 2853 | 6 | The same | iPhone Duo Simulator, open |
| iPad, 13-inch display | 2064 × 2752 | 5 | "Required if app runs on iPad" | iPad Pro 13-inch Simulator |
| Apple Watch, Series 10 to 12 | 416 × 496 | 4 | "Required for Apple Watch apps"; one size for every language | Apple Watch Series 12 (46mm) Simulator |

- The 1.0.0 plan uploaded the large iPhone set only. Apple's page now names the medium display as required, so a native medium set is planned instead of relying on scaling (decision 8).
- The iPhone Duo sets are planned only if the 1.1.0 build uses the iOS 27.1 SDK or later, or the maintainer wants the badge now; the Duo layout must pass its device check first (`docs/TESTING.md`, "iPhone Duo (foldable) on a device"). Decision 7.
- Folder names are the App Store Connect API's names for each group, as group Y's `store/screenshots/README.md` sets out; `scripts/check-store.sh` checks each file's pixel size. The group names for the medium, Duo, iPad and watch sets are read from the tool's reference mode when the folders are made.
- Every image uses the clean status bar of the store page plan, section 3 (9:41, no carrier name).

### 5.6 iPad: five images

The same captions as iPhone images 1, 3, 4, 5 and 6, on the iPad layout: the camera in portrait for image 1, and Settings pages in the popover over the camera. No iPad image shows the "Processed" marker unless the capture device's lens set has a lens without RAW; the iPhone set carries that message. The 1.0.0 plan's Split View image is left out: it is not one of the five messages.

### 5.7 Apple Watch: four images, no caption

Bare screens, as in 1.0.0: at 416 × 496 a caption band would not be readable, and Apple's size leaves no room for one (decision 9). The order tells the story.

| # | Screen | What it shows | Gate |
| --- | --- | --- | --- |
| 1 | Ready: Take Photo | The remote shutter | M7 (recorded for 1.0.0 on an Apple Watch Series 10) |
| 2 | Burst: Start Burst | In Burst, the watch's button starts and stops a burst | #181 shipped and device-checked. If not: the 1.0.0 countdown screen |
| 3 | Result: "Saved, not signed" | What the watch reports in the default setup | M7 |
| 4 | Camera not available | The watch is a remote, not a camera | M7 |

All four are redrawn by #171 (one status at a time; decision 56, layout A), so they are recaptured for 1.1.0 whatever else ships.

### 5.8 How they are made

Captured after integration from the release commit, by the same scripted launch arguments as 1.0.0, then composed with the caption band by `store/screenshots/tools/compose.py` (committed in 1.2.0, #286), so that each caption comes from one strings file (`store/screenshots/captions/en-US.json`, the file `nope-site.md` section 4.4 already names). That file lists each picture's id, caption, optional second line and the sets it belongs to; `scripts/check-store.sh` checks it and the picture names. The steps are in `store/screenshots/README.md`. The site reads the same file, so a caption can't differ between the store and the site. The files go in `store/screenshots/en-US/<placement group>/` and are compared and published with group Y's store-page tool (plan, 3.36). An image whose gate is open is not in the folder, so it is neither uploaded nor on the site.

## 6. The site's home page

Figure: [marketing-1.1/site-home.html](marketing-1.1/site-home.html). Only `/` changes. `/privacy/`, `/support/` and `/accessibility/` keep their design; their text changes belong to the issues that change them (#183, #168, #172 and others).

**Since 2026-12-28** the page shows fewer statements and fewer sentences of its own than this section describes; `nope-site.md`, section 4, says what changed.

### 6.1 Sections, in order

| # | Section | Headline | Content | Source of the words |
| --- | --- | --- | --- | --- |
| 1 | Header | | The mark, "Photivra Nope Camera", and four links: Privacy, Support, Accessibility, Source code. A fifth, Help, is added by group MS with the manual's pages (`manual-1.1.md`, sections 6.2 and 20.6), before Source code | Unchanged by this design |
| 2 | Hero, on black in both themes | The wordmark lockup (the page's one `h1`), then **Unprocessed RAW. One frame per photo.** | The pronunciation line; the lead paragraph; the App Store badge with "For iPhone, iPad and Apple Watch. Free and open source."; image 1 | Lockup: AGENTS.md. Pronunciation: string 177 ⟨M16⟩. Lead: the first paragraph of `description.txt`. Promise and badge line: `home.json` |
| 3 | The tagline, as three links | Processing? Nope. · Tracking? Nope. · Network? Nope. | Each part with its scoped sentence, linking to the section that backs it | `home.json` |
| 4 | RAW | **One frame. Bayer DNG. Nothing merged.** | One sentence, the group's statements, image 2 | Statements: `description.txt`, group 1, word for word |
| 5 | Privacy | **No network. No analytics. No accounts.** | One sentence, the group's statements, the "check it yourself" statement set apart, image 4 | Group 2, word for word |
| 6 | Signing | **Signed. Checkable. Your choice.** | One sentence, the group's statements, "It is not proof…" set apart under "What a signature doesn't show", image 5 | Group 3, word for word |
| 7 | Control | **Manual when you want it.** | One sentence, the group's statements, image 6 | Group 4, word for word |
| 8 | Limits | **Honest about the limits.** | One sentence, the group's statement, image 3, and the line "The statements in the sections above are the same as the App Store description, word for word." | Group 5, word for word |
| 9 | Devices | **On iPhone, iPad and Apple Watch.** | The group's statements; "For everyone" beside it with a link to the accessibility page; one line saying where the screens were captured | Groups 6 and 7, word for word |
| 10 | The site's own rules | This site keeps the same rules | Unchanged | Unchanged |
| 11 | What you need, and open source | What you need | Devices in short with the link to the full list; the link "How to use the app" to `/help/`, on a line of its own after the devices (added by group MS, and shown only when the build has the manual's pages); the license line; the closing call to action | README; the last line of `description.txt`; `helpLink` in `home.json` |
| 12 | Footer | | Unchanged, with "Apple Watch" kept in Apple's credit line | Unchanged |

What keeps the site true is unchanged: **every statement about the app in sections 4 to 9 is a sentence of `description.txt`, placed by the build, not typed into the site.** Today the build shows the description's groups in one grid under "What it does, and what it doesn't". This design gives each group its own section with a headline, one sentence and one picture; the statements themselves are still the listing's. A group that leaves the listing leaves the site in the same build, with its headline and picture.

### 6.2 Site-only copy

These sentences live in `site/content/home.json`, each with the claim ids it relies on, as today.

| Key | Text | Claims |
| --- | --- | --- |
| `title` | Photivra Nope Camera: unprocessed RAW, no tracking | C1, C4 |
| `description` (meta) | Photivra Nope Camera saves single-frame Bayer RAW (DNG), never ProRAW or merged frames. No network connections. Optional signing. Free and open source. | C1, C4, C9, C12 |
| `promise` | Unprocessed RAW. One frame per photo. | C1 |
| `badgeLine` | For iPhone, iPad and Apple Watch. Free and open source. | C12, M7 |
| `nope1` | **Processing? Nope.** One frame of sensor data, with as little processing as the camera allows. | C1 |
| `nope2` | **Tracking? Nope.** No analytics, no ads, no accounts. Optional details are removed by default. | C4, C6 |
| `nope3` | **Network? Nope.** No networking code. No network connections. | C4 |
| `rawHeadline` / `rawLede` | One frame. Bayer DNG. Nothing merged. / One exposure, saved as a RAW file for you to develop your way. | C1 |
| `privacyHeadline` / `privacyLede` | No network. No analytics. No accounts. / The app makes no network connections, and each file keeps only what you choose. | C4, C6 |
| `privacyNote` | Don't take our word for it | none (a label over the C5 statement) |
| `signedHeadline` / `signedLede` | Signed. Checkable. Your choice. / A cryptographic signature that shows whether a file has changed since it was signed. | C9, M9 |
| `signedNote` | What a signature doesn't show | none (a label over the C9 statement) |
| `manualHeadline` / `manualLede` | Manual when you want it. / Open it and shoot, or set the exposure yourself. | M2 |
| `limitsHeadline` / `limitsLede` | Honest about the limits. / The app says what it can't do, in the app, before you rely on it. | C10 |
| `whereHeadline` | On iPhone, iPad and Apple Watch. | M5, M6, M7 |
| `sameWords` | The statements in the sections above are the same as the App Store description, word for word. | none |
| `captured` | Screens of Photivra Nope Camera 1.1.0, unedited. The camera screens show a photo taken by the developer in place of the live camera picture. They were captured in Apple's Simulator, which has no camera. | none (checked against how the set was made) |
| `closing` | Download on the App Store | none |
| `helpLink` | How to use the app | none (a link to `/help/`; it states no fact about the app) |

- A headline or sentence is shown only while every claim it names is recorded. `manualHeadline` goes with its group; `signedLede` falls back to "A signature that shows whether a file has changed since it was signed." if M9 is open.
- The tagline's three parts are never shown without their sentences, which is the rule the 1.0.0 site set for the tagline.
- "Bayer DNG" in the RAW headline is the listing's "single-frame Bayer RAW (DNG)" shortened; the statement under it gives the full form.

### 6.3 Calls to action

- **One App Store badge,** in the hero, under the lead paragraph: Apple's black U.S. English badge, unchanged, at least 40 px high, linking to the app's App Store page. The rules of `nope-site.md`, section 4.3, are kept: Apple's own artwork, self-hosted, shown only when `site/site.json` holds the id and `available: true`. The mockup draws a dashed placeholder because Apple's artwork is not drawn here.
- **A closing text link,** "Download on the App Store", at the end of the page beside the repository link. It is a plain link, not a second badge, so the page keeps one badge (decision 5).
- **Secondary:** the repository link ("github.com/Photivra/nope-camera") and the header's Source code link; and, once the manual's pages exist, the link to Help of section 6.1, row 11. No newsletter, no form, no other call to action.
- The three tagline links are in-page links to sections 4 and 5; they are navigation, not calls to action.

### 6.4 Pictures on the page

Five of the store's images, without their caption bands: the captured screen alone, with the store's caption as real text in a `figcaption`. Image 1 in the hero, 2 in RAW, 4 in Privacy, 5 in Signing, 6 in Control, 3 in Limits. Each has alternative text that states the caption's fact and names the screen, and never more (`nope-site.md`, section 4.4). An image whose gate is open is not in the store set, so its section is shown without a picture. The site never shows a photo as a result.

### 6.5 Changes to the build

For group K (section 9). No new page, no script, no new request.

- `site/templates/home.html`: the sections of 6.1 in place of the single statements grid.
- `site/content/home.json`: the keys of 6.2. The `groups` map, which today gives each description heading a sentence-case name, gives each heading its section instead: an id, a headline key, a lede key, a figure number, and which statement (if any) is set apart.
- `scripts/build-site.py`: reads the map; places each group's bullets; writes the figures from `store/screenshots/` with the caption strings.
- `site/site.json`: nothing new.

## 7. Search, accessibility, performance and agents

Owner requirement (2026-11-28): like the whole site, the changed home page follows best practice for search, accessibility, performance and use by agents. The home page is the only page this design changes, and it adds no page. Each part below says what the existing build and `scripts/site_checks.py` already enforce (`nope-site.md`, sections 9 to 14.3) and which checks are added.

### 7.1 Search and sharing

| Item | For the home page | Already enforced | Added check |
| --- | --- | --- | --- |
| Title | "Photivra Nope Camera: unprocessed RAW, no tracking" (50 characters), unique on the site | A unique title on each page | The title is at most 60 characters |
| Meta description | The text of 6.2 (151 characters), unique | A description on each page | Between 70 and 160 characters; unique across pages |
| Canonical | `https://nope.photivra.com/` | `https`, trailing slash | None |
| Headings | One `h1`: the wordmark lockup, whose accessible name is "Photivra Nope Camera". Each section of 6.1 is an `h2`; "For everyone", "Devices" and "Open source" are `h3` under their `h2`. The promise line is a paragraph styled large, not a heading, so the `h1` stays the app's name | Exactly one `h1` | No heading level is skipped; every `section` has an `aria-labelledby` that resolves to its heading |
| Structured data (JSON-LD, the one data block the page allows) | `WebSite` and `MobileApplication`, as today: `name`, `operatingSystem`, `applicationCategory`, `softwareVersion` from the build, `description` (the listing's first sentence), `url`, `license`, `isAccessibleForFree`, `inLanguage`, and `publisher` as an `Organization` with the name from `NOTICE` and its `url`. Only when the app is available: `downloadUrl` and `offers` at price 0. New: `screenshot`, one `ImageObject` for each picture that is on the page, with its caption | It parses; no rating, no review; no offer while the app isn't available | Every `screenshot` entry is a picture on the page with the same caption; no `featureList`, award or rating field; `softwareVersion` equals the app's version |
| Breadcrumbs | None on the home page: it is the root, and a one-item list says nothing. `BreadcrumbList` fits `/privacy/`, `/support/` and `/accessibility/` (Home, then the page). Decided (decision 12): it is added to those three pages, with its check | | If added: the list's names and addresses equal the header's links |
| Open Graph and the large-image card | `og:type`, `og:site_name`, `og:title`, `og:description`, `og:url`, `og:image` with width, height and alternative text, `og:locale`, `twitter:card`. Title and description are the page's own | Present on each page | `og:title` and `og:description` equal the page's title and description |
| The social image | One self-hosted PNG, 1200 × 630: the wordmark lockup on black with "Unprocessed RAW. One frame per photo." and, under it, "With as little processing as the camera allows." in Inter. No screenshot, badge or Apple artwork. Alternative text: "nope. Photivra Nope Camera" | At most 120 KB | The image's pixel size is 1200 × 630 |
| Sitemap and robots | Unchanged: generated from the page list | The sitemap lists exactly the public pages | None |

### 7.2 Accessibility

The baseline stays WCAG 2.2 AA (`nope-site.md`, section 9). For the new sections:

- **Semantic HTML and landmarks:** `header`, `nav` (labeled "Site"), `main`, `footer`, as today. Each section of 6.1 is a `section` named by its `h2`. Statements are list items in a `ul`. Each picture is a `figure` with a `figcaption`. The two set-apart statements are a paragraph with a label in bold, not a heading and not an `aside` that would break the reading order.
- **The tagline links** are a list of three links; each link's text is the tagline part and its sentence, so it says where it goes. They are in-page links with no smooth scrolling.
- **Alternative text** on every picture, tied to its caption's fact. The mark in the header stays decorative. The badge's alternative text is "Download on the App Store".
- **The pronunciation line:** the respelling is text; the IPA is marked `lang="en-fonipa"` (release-1.1.md, section 35).
- **Contrast:** only the existing tokens are used, so the measured pairs of `nope-site.md`, section 9, hold (the lowest is `muted` on `surface` in light, 5.7:1). The hero stays black in both themes, so the teal period never sits on white. Text inside a picture is the app's own screen and is repeated by the caption and the statements.
- **Reduced motion:** there is no motion: no transition, animation, smooth scroll or animated image.
- **Zoom and reflow:** sizes in `rem`; no fixed heights on text; one breakpoint at 48rem, where each section's two columns become one and the picture follows its text; no sideways scrolling at 320 px or at 200% and 400% zoom; pictures scale with `max-width: 100%`.
- **Targets:** every link in the header, the tagline list and the footer is at least 44 px high.
- **Forced colors** and both themes are honored as today.

Already enforced: axe-core at WCAG 2.2 A and AA on every page, in both themes and at 320 px; Lighthouse accessibility 100; one `h1`; `lang`. Added checks: every `img` has non-empty alternative text (the decorative mark is inline SVG with `aria-hidden`); every `figure` has a `figcaption` whose text equals a caption string; the heading-order and `aria-labelledby` checks of 7.1. The manual pass of `nope-site.md`, section 9 (VoiceOver on iPhone and Mac, keyboard only, zoom, 320 px, both themes, print preview) is repeated for the new home page, because its layout changed, and recorded in `docs/TESTING.md`.

### 7.3 Performance

- **Static HTML, no JavaScript,** one hashed CSS file with only the classes the pages use, two Inter font files. No new font weight and no new CSS file. The Content-Security-Policy is unchanged.
- **Pictures:** each as WebP with a PNG fallback in a `picture` element (no AVIF, as the maintainer decided for the manual's pictures), in two or three widths with `srcset` and `sizes` (the column is about 15rem wide on a desktop and at most the window's width on a phone); `width` and `height` always set, so nothing shifts; the hero picture loads eagerly with `fetchpriority="high"`; every other picture has `loading="lazy"` and `decoding="async"`. Files are written by the build from the store's captures and carry no metadata.
- **No external requests.** The badge, the pictures, the fonts and the icons are served from the site.
- **Budgets are not raised** (`nope-site.md`, section 11): HTML 12 KB as served, CSS 10 KB, fonts 45 KB, the hero picture 45 KB, each picture below the fold 60 KB, the first view 150 KB, the whole landing page 400 KB, JavaScript 0, requests to other hosts 0. With six pictures on the page the whole-page budget is the tight one: the first view (150 KB) plus five pictures must stay under 400 KB, so each picture below the fold is targeted at 45 KB, under its own 60 KB limit. Settings pages on black compress well; the two camera pictures are the ones to watch. If the set can't fit, a picture is left off the page or the question goes to the maintainer; a budget is never raised without the maintainer.
- **Targets** are unchanged: Largest Contentful Paint under 2.5 s, Cumulative Layout Shift under 0.1, on the slow 4G profile; Lighthouse performance at least 95.

Already enforced: every size budget; no script; no request to another host in a real page load; Lighthouse floors; lazy loading of pictures below the first. Added checks: every `img` has `width` and `height`; every picture has WebP and PNG sources and a `sizes` attribute; exactly one picture on the page is eager and has `fetchpriority="high"`; at most one App Store badge on a page.

### 7.4 Use by agents

- **Everything is in the HTML.** No content is added by a script, hidden behind an interaction or shown only in a picture: every caption's fact is also a statement in text, and each picture has alternative text.
- **Semantic structure** (7.2) is what an agent reads: one `h1`, one `h2` for each message, lists of statements, labeled landmarks.
- **Structured data** (7.1) gives the app's name, version, platform, license and price in a form a program can read, with only true fields.
- **`llms.txt`:** the repository's `llms.txt` gains this document. The site also serves `/llms.txt`, written by the build from the page list: the app's name and one-sentence description (the listing's first sentence), then one line for each public page with its title and description, then links to the listing text and the source repository. `nope-site.md`, section 10, decided the site did not need one for four pages; decision 13 changes that. It is a small text file (budget 2 KB) and is not counted in a page's budget.
- **`robots.txt`** stays `Allow: /` for every agent.
- **Stable addresses and anchors:** the section ids (`raw`, `privacy`, `signed`, `manual`, `limits`) are kept across releases, so a link to one message keeps working.

Added checks: `/llms.txt` lists exactly the sitemap's pages, with each page's own title and description; the repository's `llms.txt` holds the site's address; a section id named above exists while its group is in the listing.

### 7.5 The added checks, in one list

For `scripts/site_checks.py`, each with a passing and a failing page in `scripts/test_check_site.py`, as the existing rules have:

1. Title at most 60 characters on every page outside `/help/` (the manual's pages carry a topic's title and a suffix, and have their own limit: `manual-1.1.md`, section 20.6); meta description 70 to 160 characters and unique, on every page.
2. No skipped heading level; every `section` named by a heading that exists.
3. `og:title` and `og:description` equal the page's; the social image is 1200 × 630.
4. JSON-LD: every `screenshot` is a picture on the page with its caption; no `featureList`, award or rating; `softwareVersion` equals the app's version.
5. Every `img`: non-empty alternative text, `width` and `height`; every `picture`: WebP and PNG sources and `sizes`; exactly one eager picture with `fetchpriority="high"`.
6. Every `figcaption` equals a caption string of `store/screenshots/captions/en-US.json`, and its picture is a file of the store set.
7. Every statement in sections 4 to 9 is a bullet of `description.txt`; every description heading has a section entry in `home.json` (today's rule for the `groups` map, extended).
8. Each tagline part is followed by a sentence with claim ids.
9. At most one App Store badge on a page.
10. `/llms.txt` lists every page of the sitemap with its own title and description, and no other page; the section ids exist. When the manual's pages are built, the file may also list, under a "Help" heading, `/help/index.json`, `/llms-full.txt` and one Markdown address for each topic (`manual-1.1.md`, section 20.6).
11. The three sources of the pronunciation line agree (already planned, plan 3.57).

## 8. Claim table

**Changed by the maintainer on 2026-11-29: there is no research phase.** Where a row below names R2 to R16 as what a sentence waits for, it now waits for the device check that took that step's place (the plan, section 4.5), made at the end: the feature is built and on, and its sentence is written only once that check is recorded, as before. A sentence may say no more than the build's own wording: nothing about what Photos keeps of a name (string 292), "approximate" for the Light Meter unless device check 33 gave a number, and nothing about zero shutter lag beyond Honesty string 290. No sentence is drafted for capture speed until device check 28 shows a gain.

C1 to C12 are the claims of `docs/store/README.md` and keep their checks there. M1 to M17 are new to the listing; group K adds them to that table, with their own numbers there, as each is recorded. "1.1 item" names what the claim waits for in 1.1.0; "none" means the feature shipped in 1.0.0 and only its check is open. In `docs/store/README.md` the new claims take the numbers after C12 in this order: M1 to M17 are C13 to C29, and M18 is C30. A claim joins that table, and `CLAIM_IDS` in `scripts/build-site.py`, only when its proof is recorded, so the site build fails on a sentence in `site/content/` that names a claim whose check is not recorded; that is how "recorded" is enforced, and group K writes a sentence into a store file only when its row is in the table. **A row whose gate is open at submission is handled as its last column says. No softened version of a sentence is used in its place.**

### 8.1 Claims already in the listing

| # | Used here in | Proof | 1.1 item | If it can't be claimed |
| --- | --- | --- | --- | --- |
| C1 | Subtitle; promotional text; lead; RAW group, bullet 1; captions 1; site hero and RAW section; keywords `raw`, `dng`, `bayer`, `unprocessed` | Capture core; the tag check on a device; `docs/PRIVACY.md` | None. Rechecked on the 1.1.0 build because #131 adds a preview to the DNG and #179 touches the capture path: the RAW image data must be byte for byte the same (plan 3.15 and 3.56 tests) | The release does not ship |
| C2 | Promotional text ("wherever the lens allows"); RAW group, bullet 2; caption 2 | `ProcessedMarkerUITests.swift`; the signature check | None | Caption 2 and the bullet are removed; the lead keeps "wherever the lens allows it" |
| C3 | RAW group, bullet 3 | `NopeDevelop` tests; output review | None | The bullet is removed |
| C4 | Subtitle; promotional text; lead; privacy group, bullet 1; caption 3; site | `scripts/check-no-networking.sh`; `docs/SECURITY_AUDIT.md`, checks 3, 7 and 8 | None. Rechecked on the 1.1.0 build: the store-page tool (#161) and Send Feedback (#144) must add no networking code to the app | The release does not ship |
| C5 | Privacy group, bullet 2; caption 3, second line | Audit check 8 on a device, over 7 days | None | The bullet and the second line are removed (the 1.0.0 alternate of image 3) |
| C6 | Privacy group, bullet 3; caption 4 and its second line | Audit check 9; the metadata tests | None. Rechecked with #131 (the allowlist gains the preview's directory) | The release does not ship |
| C7 | Privacy group, bullet 4 | Audit checks 9 and 16; `NopeSettingsTests` | None | The bullet is removed |
| C8 | Privacy group, bullet 5 | Audit check 16 | None | The bullet is removed |
| C9 | Promotional text; lead; signing group, bullets 1 to 3; caption 5; site | Audit check 10; `MetadataSettingsTests`; `docs/TESTING.md`, "Checking signatures" | None | The signing group, caption 5 and the site section are removed; the lead and promotional text lose their signing sentence |
| C10 | Limits group; captions 3 and 5 (the screens) | UI tests; the review of `Honesty.xcstrings` | #137 adds entries but the sentence doesn't name them | The group is removed |
| C11 | "For everyone" | `store/accessibility-status.json` | None | The group keeps only what the status file allows |
| C12 | Last line; site | `LICENSE` | None | |

### 8.2 Claims new to the listing: shipped in 1.0.0, waiting only for a recorded check

| # | Claim | Used here in | Proof to record | 1.1 item | If the gate is open |
| --- | --- | --- | --- | --- | --- |
| M1 | No digital zoom; pinch switches lenses | RAW group, bullet 4 | `docs/design/pinch-lens.md`; `docs/TESTING.md`, "Pinch to switch lenses on a device" | None | The bullet is removed |
| M2 | Manual Controls: focus, shutter, ISO and white balance | Control group, bullet 1; caption 6; keyword `manual`; site section | `docs/TESTING.md`, "Manual controls on a device"; the list must match the readout row of the release build | None | The bullet, caption 6 and the keyword are removed. If M3 is also open, the whole group and its site section go |
| M3 | Timer, Burst, Interval, Astro, Bracket; every frame its own photo; never merged | Control group, bullet 2; keywords `astro`, `burst` | The tag check on series frames; `docs/TESTING.md`, "Bracketing on a device" and "Astro helper on a device" | #172 (Shooting Modes) lets a mode be hidden; the sentence stays true. #180 removes the burst cap setting; the sentence doesn't name it | The bullet and both keywords are removed |
| M4 | Night Mode: the app's own screens red on black | Control group, bullet 4 | The all-red pixel check | #176 changes what the status bar shows in Night Mode; the all-red check is rerun on the 1.1.0 build either way | The bullet is removed |
| M5 | Opens from the Lock Screen, Control Center or the Action button | Devices group, bullet 1 | `docs/TESTING.md`, "Lock Screen, Control Center, Siri and Shortcuts on a device" | None (#134 changes the settings copy, not the claim) | The bullet is removed |
| M6 | iPad: both orientations, and in a window beside other apps | Devices group, bullet 2 | The iPad pass on the test iPad | None | The bullet is removed |
| M7 | The Apple Watch app is a remote shutter and takes no photos itself; take a photo, start a timer | Devices group, bullet 3; the badge line; watch images 1, 3, 4 | `docs/TESTING.md`, "Apple Watch on a device" (recorded 2026-11-23 and 2026-11-24 on an Apple Watch Series 10) | **"or start and stop a burst" waits for #181** and its device check | Without #181: "The Apple Watch app is a remote shutter for the iPhone: take a photo or start a timer. It takes no photos itself." Watch image 2 is the countdown screen |
| M8 | Siri and Shortcuts only with Assistant Access; off by default | Devices group, bullet 4 | `docs/TESTING.md`, "Assistant Access on a device"; device check 35 (#126) | None | The bullet is removed |
| M17 | After each save, the app says whether the photo was signed | Signing group, bullet 5; custom page image S3 (section 11) | The capture result's status and announcement ("Saved and signed.", or what went wrong: AGENTS.md, rule 3 and "VoiceOver"); its UI tests; the device check of Secure Enclave signing | None (#129 adds a Saving state before it; the sentence stays true) | The bullet and image S3 are removed |
| M10 | A signature covers the file as saved; an edit or a converting share removes or breaks it | Signing group, bullet 4 | `docs/research/privacy-claims.md`, claim 22 (C2PA 2.2, "Hard bindings") | None. Which share routes convert a file is still to be checked on a device (`docs/research/privacy-claims.md`, “Must verify on a device”, item 11) and is not claimed | The bullet is removed |

### 8.3 Claims that depend on a 1.1.0 item

| # | Claim | Used here in | 1.1 item and gate | Proof to record | If the item is dropped or its gate fails |
| --- | --- | --- | --- | --- | --- |
| M9 | The word "cryptographically" | Lead; signing heading; promotional text; caption 5; site signing section | **#139** (group M; the Honesty wording review, decision 26) | The first-run, guide and Privacy UI tests of plan 3.17 | "Cryptographically" is removed everywhere: the heading is "SIGNED, IF YOU CHOOSE", the lead says "it can sign each photo", the promotional text ends "Signing if you want it.", caption 5 is "Sign each photo, if you choose." (the 1.0.0 caption) |
| M9 | "Anyone can check a signature" | Signing group, bullet 2 | **#139**, string 130's wording, in the same review | The same; `docs/TESTING.md`, "Checking signatures" | The bullet returns to 1.0.0's: "The signature shows whether the file has changed since it was signed, and names Photivra Nope Camera and its version as the maker." |
| M11 | Each RAW file holds a small preview; What's in This Photo lists it | RAW group, bullet 5; What's New | **#131** (group L); **R11** (where a preview can sit; its cost); **decision 52** | The metadata tests of plan 3.15; `docs/research/dng-preview.md`; the file-compatibility checks | The bullet and the What's New line are removed. Nothing replaces them |
| M12 | Share a copy without its optional details; the picture data is the same; the photo in the library isn't changed | Privacy group, bullet 6; What's New; the reserve image | **#132** (group G); **R9** (the rewrite leaves image data unchanged); **device check 15**; decisions 36 to 39 | `docs/research/share-copy-checks.md`; the share tests | Dropped: the bullet, the line and the reserve image are removed. If R9 passes for HEIF and JPEG but not DNG: "Share a copy of a HEIF or JPEG photo without its optional details. …" |
| M13 | The app's picture in the app switcher is covered | Privacy group, bullet 7; What's New | **#136** (group I); **R10** (the cover is in the snapshot from every screen) | `PrivacyCoverUITests.swift`; R10's table in `docs/TESTING.md` | The bullet and the line are removed. If R10 finds no signal early enough, the limit is stated on the Honesty screen and no claim is made (plan 4.1) |
| M14 | Light Meter: a reflected-light reading from the camera's own meter, with suggested settings; the app states its limits | Control group, bullet 3; What's New; the scale in image 6 | **#184** (group LM); **R16** go or no-go; **decision 59** | R16's table in `docs/TESTING.md`; `LightMeterTests`, `LightMeterUITests` | The bullet and the line are removed; image 6 is captured without the scale. If R16 passes only for auto exposure: "with suggested settings" is removed |
| M15 | Appearance: nine color themes, or your own two colors | Control group, bullet 5; What's New | **#138** (groups T1, T2); decisions 49, 50, 54; the gate of plan 4.2 on the Sufficient Contrast and Dark Interface statements | `AppearanceThemeUITests.swift` (each provided theme at 7:1) | The bullet and the line are removed. If only T1 ships (no custom colors): "Appearance: nine color themes." The number is counted from the release build |
| M16 | The pronunciation line | Description, second line; site hero | **#183** (group K) | The site check that compares the three sources | The line is removed from both |
| M18 | Help: a manual inside the app, with search and an A to Z; it works without a connection | What's New; the description's last bullet of "FOR EVERYONE" (8.4); the home page's `helpLink` and the site's `/help/` pages name no claim | **The manual** (plan 3.62: #190, #191, #192; pictures #193 are not claimed) | `ManualUITests`, `HelpLinksUITests`; `scripts/check-no-networking.sh` (C4); **device check 38** (Help opens and searches in Airplane Mode; App Privacy Report lists no domain) | The line is removed. If Help ships without its pictures, the line stands: it names none |
| W | Each What's New line | Section 4.7 | The issue and gate named in its tag: **#128/R2**, **#129** (steps 1 and 2; **step 3 by R3 and decision 8**), **#130/R6**, **#133** (with **#132 and R9**, since a shared copy is the only file the app names; **R7** for names in Photos, not claimed here), **#137** (decisions 26, 47), **#144**, **#152**, **#171** (decision 56), **#172**, **#175**, **#176**, **#180**, **#181** | The acceptance checks of plan section 6 and the device checks of section 7 | The line is removed |
| (none) | Capture speed and battery | Nowhere: no sentence is drafted | **#179** parts 1 to 6 and **#104** by **R15**; **decision 58** (zero shutter lag) | `docs/design/BURST.md` and `docs/POWER.md`, the numbers before and after | Nothing to remove. A sentence is written only from recorded numbers |

Read with the plan's gates: every "if it fails" outcome of plan sections 4.1 to 4.3 maps to one row above, and the copy for both outcomes is written here, so no wording has to be invented at release.

### 8.4 Found in the gap audit of 2026-11-29, and decided by the maintainer the same day

Issue 197 found that the Astro sentence in the app said "RAW frames" where the chosen formats decide what is saved. The store text, the site copy and the manual were read for the same kind of statement, and four questions went to the maintainer. All four were answered on 2026-11-29 (the plan, decisions 77 to 79), and the sections above now hold the decided wording; group K writes it into the store files and the site in wave 4, by the gates of this section's table as before.

1. **"Each photo is a RAW" when RAW can be turned off: the store and the site say that RAW is the default** (decision 77). RAW is on from the start, but Formats lets a person turn it off and save only HEIF or JPEG. The RAW group's first bullet now begins "With RAW on, as it is from the start, each photo from a lens that can save RAW is…" and keeps "with as little processing as the camera allows"; the lead says "saves unprocessed RAW by default, wherever the lens allows it"; the third bullet says "You can also save HEIF or JPEG, or save them in place of the RAW: the app develops them from the same single frame…"; and message 1 of section 2 begins "By default, each photo is…". Headlines, the subtitle, the captions, the promotional texts and the meta description are unchanged: they name the kind of file and what a frame is ("one frame per photo, never ProRAW, never merged", which holds with RAW off too), and do not say that each photo is saved as RAW. The manual's topic `unprocessed` follows (`manual-1.1.md`, section 20.11). What stays true with RAW off: each photo is still one frame, never merged, and the copy is developed by the app from that frame's RAW data (C3).
2. **Night Mode: "the app's own screens"** (decision 78). The bullet is "Night Mode turns the app's own screens red on black." The system's keyboard, menus, alerts and share sheet are drawn by iOS and are not red (`night-search-field.md`, section 1); the all-red pixel check samples the app's views, and the sentence now claims what the check shows.
3. **The signing-first page's promotional text says "since signing"** (decision 79). It is the 170-character sentence of section 11, with the shorter form if M9 is open.
4. **Help has a bullet in the description** (decision 79): the last bullet of "FOR EVERYONE", "Help, a manual inside the app, explains each feature and setting, with search. It works without a connection." It rests on M18 and on C4, is absent if the manual does not ship complete, and "It works without a connection" is recorded by device check 38.

## 9. Where this is built

The plan's section 5.4d (added with this document) places the work:

| What | Group and wave | Files |
| --- | --- | --- |
| Store text | **K**, wave 4 (it already has `store/metadata/en-US/description.txt` and writes only what the checks have shown) | `store/metadata/en-US/subtitle.txt`, `promotional_text.txt`, `description.txt`, `keywords.txt`; the What's New text, in a new `store/metadata/en-US/release_notes.txt` if group Y's tool publishes that field, otherwise in `docs/RELEASING.md`'s steps; `docs/store/README.md` (claims M1 to M17 join the table); `docs/store/STORE-PAGE-PLAN.md` (sections 2 to 6 brought in step) |
| The two custom product pages | **K** writes the files in wave 4; the **maintainer** creates and submits the pages in App Store Connect by hand (section 11.7) | `store/custom-pages/<page>/en-US/promotional_text.txt` and `keywords.txt`, `store/custom-pages/<page>/screenshots/en-US/<placement group>/`; `scripts/check-store.sh` and its test (the same limits for these folders); `docs/RELEASING.md` (the by-hand steps); `docs/store/STORE-PAGE-PLAN.md`, section 8 |
| AGENTS.md | **K**, wave 4 (it already edits AGENTS.md there) | The sentence of decision 1 (section 10), in rule 3 |
| The site's home page | **K**, wave 4 (it already has `site/content/` and `scripts/site_checks.py`) | `site/content/home.json`, `site/templates/home.html`, `scripts/build-site.py`, `site/styles/site.css` (only if a class is missing), `site/tools/render-images.mjs` (the social image), `scripts/site_checks.py` and `scripts/test_check_site.py` (the checks of 7.5), `llms.txt`, `docs/design/nope-site.md` (sections 4, 10 and 13 brought in step) |
| Screenshots | After integration (plan 5.6), from the release commit, by the maintainer or an agent on the Mac when it is free | `store/screenshots/en-US/<placement group>/`, `store/screenshots/captions/en-US.json`; published with **group Y**'s store-page tool (plan 3.36), which the maintainer runs |
| One sentence in wave 1 | **M** changes the description's first sentence for #139 (plan 3.17) | K's rewrite in wave 4 starts from M's sentence; the lead in 4.4 already holds it |

Nothing reaches users without the maintainer: publishing the store text and pictures, and deploying the site, are the maintainer's steps in `docs/RELEASING.md` (AGENTS.md, rule 5).

## 10. Decisions

**Decided by the maintainer on 2026-11-28: all fifteen.** 1 to 14 as recommended; 15 changed from the recommendation. The questions as they were asked, with the options not chosen, are kept below the table for the record.

| # | Subject | Decided |
| --- | --- | --- |
| 1 | "Unprocessed RAW" as the headline | Allowed as scoped: with "one frame" or the scoped sentence in view; never "truly", "zero" or "no processing". AGENTS.md gains the sentence below |
| 2 | The signing section's words | No "proof", "authentic" or "verified"; "Signed. Checkable. Your choice."; the not-proof line beside every signing claim |
| 3 | Subtitle | "Unprocessed RAW. No tracking." |
| 4 | The tagline | Three links under the hero |
| 5 | Badges on the home page | One badge and a text link |
| 6 | The six iPhone images | Kept; the share-copy image stays in reserve |
| 7 | iPhone Duo sets | Only if the release is built with the iOS 27.1 SDK or later and the Duo check is recorded |
| 8 | The medium iPhone set | A native set at 1206 × 2622 |
| 9 | Apple Watch images | Bare screens |
| 10 | Keywords | As proposed; `manual`, `astro` and `burst` only once their checks are recorded |
| 11 | The viewfinder's content | As in 1.0.0 |
| 12 | Breadcrumb data | `BreadcrumbList` on `/privacy/`, `/support/` and `/accessibility/`, with a check |
| 13 | `/llms.txt` on the site | Yes: generated by the build, matching the sitemap |
| 14 | A "New in 1.1.0" block on the home page | None |
| 15 | Custom product pages | **Two for 1.1.0: one privacy first, one signing first** (section 11). The recommendation was none in 1.1.0 |

**The sentence for AGENTS.md (decision 1), approved by the maintainer.** Group K adds it to "Rules that always apply", rule 3 ("Honesty"), at the end of the bullet that begins "User-facing wording never claims more than is true", exactly as written:

> "Unprocessed RAW" may name the single-frame Bayer RAW file in a headline, a subtitle or a caption, but only with "one frame" or "as little processing as the camera allows" in the same view, and never with "truly", "zero" or "no processing".

The questions as they were asked:


1. **"Unprocessed RAW" as the headline.** AGENTS.md, rule 3, says the wording is "as little processing as the camera allows", never "zero processing". (a) **Recommended:** use "Unprocessed RAW" as the name of the file kind in headlines, the subtitle and captions, always with "one frame" or the scoped sentence in the same view, and never "truly", "zero" or "no processing"; AGENTS.md gains one sentence that allows it. (b) Headlines say "Single-frame RAW" and "unprocessed" stays only where the listing has it today ("a lens that can't save unprocessed RAW"). (c) Headlines say "Truly unprocessed RAW". *Reason: the listing already uses "unprocessed RAW" for the file; (a) gives the lead promise its plain words while the scoped sentence keeps it true; (c) claims more than claim 28 supports.*
2. **The word "proof" for the signing section.** (a) **Recommended:** the section is headed "Signed. Checkable. Your choice." and "Cryptographically signed, if you choose"; "proof", "authentic" and "verified" are not used, and "It is not proof" stays beside every signing claim. (b) Use "authenticity" in a headline, with the limits under it. *Reason: a signature shows that a file is unchanged since it was signed, by a key made for that photo; it does not show who took a photo or that a scene was real, and the Honesty strings' own test forbids "proof" outside "It is not proof".*
3. **The subtitle.** (a) **Recommended:** "Unprocessed RAW. No tracking." (29). (b) Keep "RAW photos. No tracking." (24). (c) "Single-frame RAW. No tracking." (30), if question 1 is answered (b). *Reason: (a) puts the lead promise in the one line every search result shows.*
4. **The tagline's place.** (a) **Recommended:** the hero's headline is the RAW promise, and the tagline becomes the three links under the hero, each with its scoped sentence. (b) The tagline stays the hero's headline, as in 1.0.0, and the RAW promise is the first section's headline. *Reason: the maintainer's lead promise is RAW; the tagline gives equal weight to three things and its first part needs a scoped sentence wherever it stands.*
5. **A second App Store badge at the end of the home page.** (a) **Recommended:** one badge in the hero and a plain text link at the end. (b) A second badge at the end. *Reason: the site's design keeps one badge on the page; a text link gives the long page a closing action without a second copy of Apple's artwork.*
6. **A 1.1 feature among the six iPhone images.** (a) **Recommended:** keep the six of section 5.2; the reserve image (sharing a copy) is not uploaded. (b) The reserve image replaces image 4 if #132 ships. (c) Upload seven. *Reason: the six each carry one of the five messages; the What's New field and the description carry what is new.*
7. **iPhone Duo screenshots.** (a) **Recommended:** make both Duo sets for 1.1.0 if the release is built with the iOS 27.1 SDK or later and the Duo device check is recorded; otherwise make them with the first release built with that SDK. (b) Make them now whatever the SDK, for the badge. (c) Wait until Apple requires them. *Reason: Apple requires them from April 2027 for builds with that SDK; a set claims the app is made for iPhone Duo, which needs the check.*
8. **The medium iPhone set.** (a) **Recommended:** upload a native 1206 × 2622 set. (b) Upload the large set only and let App Store Connect scale it, as in 1.0.0. *Reason: Apple's page lists a medium-display screenshot as required; a native set costs one more scripted capture run.*
9. **Captions on Apple Watch images.** (a) **Recommended:** bare screens, as in 1.0.0. (b) A caption band, with the screen drawn smaller. *Reason: Apple's watch size is 416 × 496; a band would make both the caption and the screen too small to read.*
10. **Keywords.** (a) **Recommended:** the list of section 4.6, with `manual`, `astro` and `burst` only when M2 and M3 are recorded. (b) Add `signed` in place of `offline`. *Reason: "signed" alone invites the reading that a photo is proven; "c2pa" and "content credentials" are what a person who wants signing searches for.*
11. **What fills the viewfinder in the camera images.** (a) **Recommended:** as in 1.0.0, the developer's own photo in the Simulator, with the store-only line. One still is enough; a second, dimmer still for image 6 is optional. (b) Capture the iPhone camera images on the test iPhone and reword the line. *Reason: (a) is repeatable by script for every size of section 5.5, including sizes no test device has.*
12. **Breadcrumb data on the other three pages.** (a) **Recommended:** add `BreadcrumbList` (Home, then the page) to `/privacy/`, `/support/` and `/accessibility/` with its check, in the same change. (b) Leave structured data on the home page only, as `nope-site.md` decided. *Reason: it is true, small and static; the home page itself needs none.*
13. **`/llms.txt` on the site.** (a) **Recommended:** the build writes one from the page list, with its check. (b) Keep the earlier decision: only the repository has one. *Reason: the maintainer's requirement names agent use; the file is generated, so it can't drift from the pages.*
14. **A "New in 1.1.0" block on the home page.** (a) **Recommended:** none; new features sit under their message, and the App Store's What's New field lists them. (b) A short list under the hero for the weeks after release. *Reason: a block of news goes stale and would need a second set of gated sentences on the site.*
15. **Custom product pages** for people who search for privacy or for signing first. (a) **Recommended:** not in 1.1.0; decide in a later release. **Decided otherwise: two pages in 1.1.0, section 11.** (b) Two pages now, each with the same six images in a different order. *Reason: each page is reviewed and needs its own first three images; the default page already leads with RAW and gives privacy the third image.*

## 11. Two custom product pages

Added 2026-11-28 by decision 15. Figure: [marketing-1.1/custom-pages.html](marketing-1.1/custom-pages.html).

### 11.1 What a custom product page can change

From Apple's [custom product pages](https://developer.apple.com/app-store/custom-product-pages/) page, read 2026-11-28. Confirm each point in App Store Connect when the pages are made.

- Up to 70 pages beside the default page, for iPhone and iPad.
- A page can have its own **screenshots, app previews and promotional text**. Apple's page names no other element, so the name, subtitle, description, icon and What's New are taken to be the default page's (to confirm in App Store Connect).
- **Keywords** can be assigned to a page, so that it is shown in search results for them in place of the default page. Each keyword combination belongs to one page only. Apple's page does not say whether they must come from the app's keyword field; every keyword assigned below is in that field.
- Each page has its own address: the default page's address with a product page ID added, as App Store Connect shows it.
- A page can have a deep link (iOS and iPadOS 18 or later). Neither page uses one (11.6).
- A page is submitted for review on its own, without an app update.
- App Store Connect shows the developer totals for each page, as it does for the default page. The privacy policy's sentence about the App Store's totals (release-1.1.md, section 34) already covers them; group K rereads it with these pages in mind.
- The App Store Connect API can upload and submit custom pages. Group Y's store-page tool does not (11.7).

Because the description is the default page's, **both pages rest on the same description and the same claim table.** The rule that every caption's fact is also a sentence of the description holds for every image below. Neither page says anything the default page doesn't; each changes the order.

### 11.2 Privacy first

**Purpose:** for people who search for a camera that doesn't track them, the first three images answer that question before RAW is mentioned. RAW and signing follow.

**Searches it serves:** the keywords `privacy,metadata,exif,offline`, assigned to this page. All four rest on C4 to C8.

**Promotional text** (169 of 170):

> No network connections. No analytics, no ads, no accounts. Optional details are removed from each photo by default. Unprocessed RAW, one frame, wherever the lens allows.

Rests on C4, C6 and C1 ("wherever the lens allows": C2). No sentence in it waits for a 1.1 item.

| # | Caption | Second line | Frame | Gate | The same fact in the description |
| --- | --- | --- | --- | --- | --- |
| 1 | No network. No analytics. | Check it in App Privacy Report. | Main 3, with the wordmark lockup | C4; C5 for the second line | Privacy group, bullets 1 and 2 |
| 2 | You choose what each file keeps. | Optional details are removed by default. | Main 4 | C6, C7 | Privacy group, bullets 3 and 4 |
| 3 | See what is in each file. | (none) | New P3 | C10, C6 | Limits group |
| 4 | Share a copy without the details. | The photo in your library isn't changed. | The reserve image | M12 | Privacy group, bullet 6 |
| 5 | Unprocessed RAW. One frame. | Never many frames stacked into one. | Main 1, without the lockup | C1 | Lead; RAW group, bullet 1 |
| 6 | Cryptographically signed, if you choose. | Shows if the file has changed since it was saved. | Main 5 | C9, C10; M9 | Signing group, bullets 1 to 3 |

- If M12 is open (sharing a copy did not ship, or its checks are not recorded), image 4 is left out and the page has five images.
- If C5 is open, image 1 loses its second line, as on the default page.

### 11.3 Signing first

**Purpose:** for photographers who want each file to carry a signature that anyone can check. Signing leads; RAW and privacy follow.

**What this page is not.** The 1.0.0 store page plan (section 8) ruled out a page aimed at people who need proof of who took a photo or that a scene was real, because a signature made with a new key for each photo gives neither. That reason stands. This page is for photographers, it describes only what the signature does, and it states the limit three times: in the promotional text, on image 1 and as the whole of image 4. It never uses "proof" except in "not proof", and never "authentic", "verified", "real" or "tamper-proof" (decision 2). Group K rewrites that row of the store page plan to say so.

**Searches it serves:** the keywords `c2pa,content credentials`, assigned to this page. Both rest on C9.

**Promotional text** (170 of 170; reworded by the maintainer's decision of 2026-11-29 so that it says "since signing", section 8.4):

> Cryptographically sign photos with Content Credentials (C2PA), a new key for each. A signature shows if a file changed since signing. It is not proof of who took a photo.

Rests on C9. "Cryptographically" rests on M9 (#139 and its wording review, decision 26 of the plan). If M9 is open, the same sentence without the first word is used (152 of 170):

> Sign photos with Content Credentials (C2PA), a new key for each. A signature shows if a file changed since signing. It is not proof of who took a photo.

| # | Caption | Second line | Frame | Gate | The same fact in the description |
| --- | --- | --- | --- | --- | --- |
| 1 | Cryptographically signed, if you choose. | Shows if the file has changed since it was saved. | Main 5, with the wordmark lockup | C9, C10; M9 | Signing group, bullets 1 to 3 |
| 2 | One switch signs each photo. | A new key each time, so signatures can't link your photos. | New S2 | C9 | Signing group, bullet 1 |
| 3 | Signed or not, it says so. | (none) | New S3 | M17 | Signing group, bullet 5 |
| 4 | What a signature doesn't show. | It is not proof: anyone could make a file that says the same. | New S4 | C9, C10 | Signing group, bullet 3 |
| 5 | Unprocessed RAW. One frame. | Never many frames stacked into one. | Main 1, without the lockup | C1 | Lead; RAW group, bullet 1 |
| 6 | No network. No analytics. | Check it in App Privacy Report. | Main 3 | C4; C5 for the second line | Privacy group, bullets 1 and 2 |

- If M9 is open, image 1's caption is "Sign each photo, if you choose." (the 1.0.0 caption), with the same second line.
- If M17 is open, image 3 is left out and the page has five images.
- "Signing is off by default" is on image 1 of this page, so nobody who sees only the first image takes signing for the default.

### 11.4 Frames

Twelve images in all, from eight captures. Seven are captures the default set already has.

| Frame | Screen and state | Exists today? | Used in |
| --- | --- | --- | --- |
| Main 1 | Camera, default state | Yes (1.0) | Privacy 5, Signing 5, composed without the wordmark lockup |
| Main 3 | Honesty, top of the page | Yes (1.0; reworded in 1.1) | Privacy 1 (with the lockup), Signing 6 |
| Main 4 | Details in Each Photo, defaults | Yes (1.0) | Privacy 2 |
| Main 5 | What's in This Photo for a signed RAW | Yes (1.0), in a state the 1.0.0 set did not show | Privacy 6, Signing 1 (with the lockup) |
| Reserve | The summary of a copy without optional details | **No: a 1.1 screen (#132)** | Privacy 4 |
| **P3** (new) | What's in This Photo for a RAW saved with the default details and signing off: "RAW: one frame of sensor data", "Not signed", "No optional details in the files", "No location in the files" | Yes (1.0); it was image 3 of the 1.0.0 set | Privacy 3 |
| **S2** (new) | Settings, the Privacy group, with Sign Each Photo on and its explanation showing | Yes (1.0), with the switch on; the When Sharing row appears only if #132 ships | Signing 2 |
| **S3** (new) | The camera just after a save with signing on: the status reads "Saved and signed." and the Last Photo spot shows the seal | Yes (1.0). With #129 the Saving state comes first; the capture is made after the save is confirmed | Signing 3 |
| **S4** (new) | Settings › Honesty, scrolled so that Signing Is Your Choice is at the top | Yes (1.0; reworded by #139) | Signing 4 |

- The compose script places the wordmark lockup on whichever image is first on a page, so "main 3 with the lockup" and "main 1 without it" are the same captures as the default set's, composed again. No capture is edited.
- Camera frames show the developer's photo in the viewfinder, as on the default page (decision 11). The store-only last line of the description (section 4.5) is on every page, because the description is shared.
- **Sizes:** the same iPhone sizes as section 5.5 (the large set, the native medium set, and the Duo sets only by decision 7). **iPad:** the same order from the iPad captures, at 2064 × 2752. **Apple Watch:** none; custom pages are for iPhone and iPad.
- No app preview on either page.

### 11.5 Claims and gates

No new claim is made except M17, which joins the description (section 8.2). Every row of section 8 applies as written. What each page loses if a gate is open:

| Gate open | Privacy first | Signing first |
| --- | --- | --- |
| C4, C6 | The page is not published | Image 6 is removed |
| C5 | Image 1 loses its second line | Image 6 loses its second line |
| C9 | Image 6 is removed | The page is not published |
| C10 | Image 3 is removed | Image 4 is removed; image 1 uses frame S2 |
| M9 (#139, decision 26) | Image 6's caption is the 1.0.0 caption | The promotional text and image 1's caption use the 1.0.0 wording (11.3) |
| M12 (#132, R9, device check 15) | Image 4 is removed | No change |
| M17 | No change | Image 3 is removed |
| M14 (#184), M11 (#131), M13 (#136), M15 (#138), M16 (#183) | No change: neither page shows or names them | No change |

A page is published only with at least three images and with its first image's gate closed.

### 11.6 Deep link and address

- **No deep link.** The app registers no address that opens a screen, and AGENTS.md ("Prevention first") rules out custom URL schemes. A deep link would be a new feature and a new way into the app; it is not added for a store page. The field is left empty on both pages.
- **Address.** Each page's address is the default page's address with the page's ID added, shown in App Store Connect once the page exists. The two IDs are recorded in `store/custom-pages/README.md` when the maintainer creates the pages, so the addresses can be rebuilt from the repository.
- **How people reach the pages:** through the assigned keywords in App Store search. The site keeps linking to the default page (open question 16): its one badge and its text link stay the plain App Store address in `site/site.json`.
- The addresses carry nothing about the person who follows them. They tell the App Store which page to show.

### 11.7 Who does what to publish

Group Y's store-page tool (plan, 3.36) compares and publishes the default page's text and pictures only. It has no command for custom product pages. For 1.1.0 **the maintainer creates and submits both pages by hand in App Store Connect**; the repository holds what they must contain, and a check keeps it within the store's limits. Whether the tool is extended later is open question 17.

| Step | Who | What |
| --- | --- | --- |
| 1 | **K**, wave 4 | Writes `store/custom-pages/privacy-first/en-US/promotional_text.txt` and `keywords.txt`, and the same for `signing-first`, from sections 11.2 and 11.3, each sentence only if its gate is closed; adds the caption strings to `store/screenshots/captions/en-US.json`; adds the by-hand steps below to `docs/RELEASING.md`; brings `docs/store/STORE-PAGE-PLAN.md`, section 8, in step |
| 2 | **K**, wave 4 (the script is group Y's in wave 0 and free by then) | `scripts/check-store.sh` and its test: every `store/custom-pages/<page>/` folder is checked like the default page's (promotional text at most 170 characters; each picture a size its placement group accepts; at most 10 for each group), and each assigned keyword must be in `store/metadata/en-US/keywords.txt` and assigned to one page only |
| 3 | After integration, with the default set (section 5.8) | Captures frames P3, S2, S3 and S4 with the same scripted launch arguments, and composes both pages' images into `store/custom-pages/<page>/screenshots/en-US/<placement group>/` |
| 4 | **Owner**, in App Store Connect, after 1.1.0 is released | Creates each page from the default page, names it ("Privacy first", "Signing first"), replaces the screenshot sets for each size, pastes the promotional text, assigns the keywords, leaves the deep link empty, and submits the page for review. The frames show 1.1.0 screens, so the pages are submitted once 1.1.0 is the version on the store |
| 5 | **Owner** | Records each page's ID in `store/custom-pages/README.md` |

Each submission reaches users, so each needs the maintainer's approval when it is reached (AGENTS.md, rule 5); an agent does not create or submit a page. The steps are written in `docs/RELEASING.md` so that the maintainer can do them without an agent.

## 12. New questions (decided by the maintainer, 2026-11-28, each as recommended)

- **The AGENTS.md sentence of decision 1** is approved word for word as written in section 10.
- **16.** No links from the site to the custom pages; the badge and the text link stay on the default address.
- **17.** The maintainer creates and submits both pages by hand in App Store Connect for 1.1.0; support in the store-page tool is filed for a later release.
- **18.** Keywords as proposed: `privacy,metadata,exif,offline` for privacy first, `c2pa,content credentials` for signing first.
- **19.** Both pages are submitted after 1.1.0 is released, privacy first, then signing first.

The questions as they were asked:


New with section 11. Each has a recommended option, which the design draws.

16. **Links from the site to the custom pages.** (a) **Recommended:** none. The site's badge and text link stay the default page's address, and the custom pages are reached through their keywords in search. (b) The home page's Privacy section links to the privacy-first page and its Signing section to the signing-first page, as text links. *Reason: decision 5 keeps one badge and one text link on the page; (b) adds two more ways out and two more addresses for the site's link check to allow.*
17. **Custom pages in the store-page tool.** (a) **Recommended:** by hand for 1.1.0, as section 11.7 sets out, with the files and their check in the repository; extending the tool is filed as an issue for a later release. (b) Extend group Y's tool in 1.1.0 to compare and publish custom pages. *Reason: two pages are made once; the tool's work would be new API calls, fixtures and tests for something done twice, and group Y's work is already merged in wave 0.*
18. **The keywords each page answers.** (a) **Recommended:** `privacy,metadata,exif,offline` for the privacy-first page and `c2pa,content credentials` for the signing-first page; every other keyword stays with the default page. (b) Also give `private` or `open source` to the privacy-first page when they are in the keyword field. *Reason: a keyword belongs to one page only, so each one moved is taken from the default page, which leads with RAW; these six are the ones whose searcher is asking for that page's first image.*
19. **When the pages are submitted.** (a) **Recommended:** after 1.1.0 is released, in one sitting, privacy first and then signing first. (b) With the 1.1.0 submission. *Reason: the images show 1.1.0 screens; a page reviewed before the version is on the store would show screens people can't yet get.*
