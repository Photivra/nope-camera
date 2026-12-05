---
id: share-a-copy
title: Share a copy
summary: Share… in the viewer sends a photo as saved, or a copy without its optional details, as you choose in When Sharing.
kind: task
keywords: share, sharing, send, export, airdrop, messages, remove details, copy without details, strip
index: Share…, in the viewer > #share; When Sharing > #setting; As Saved > #setting; Without Optional Details > #setting; Ask Each Time > #setting; Share Without Optional Details > #copy; Export (see); AirDrop (see)
since: 1.1.0
gate: share-a-copy
claims: C6
related: last-photo, file-names, details-in-each-photo, remove-all-details
tests: ShareCopyTests, ShareCopyUITests, WhenSharingUITests, DetailFreeCopyTests
---

> **Draft.** Written from the design before group G was built. Confirm against the built group, then ship the gate.

**Share…** in the [Last Photo viewer](topic:last-photo) sends the photo shown. What it sends is
set by **When Sharing**.

## Share a photo {#share}

1. Open the photo in the viewer and tap **Share…**.
2. With **Ask Each Time**, choose **Share Without Optional Details** or **As Saved**, then tap
   **Continue**.
3. Choose where to send it.

## When Sharing {#setting}

In Settings, under Privacy:

- **As Saved**, the default: the file as saved, with every detail in it and its signature.
  When it holds its location, the app says so first.
- **Without Optional Details**: a copy with the optional details removed. It has no date and
  no signature, so it suits publishing, not a record.
- **Ask Each Time**: choose each time.

## The copy without optional details {#copy}

- It holds only what Remove All Optional Details keeps, with your Standard File Tags choice.
  The picture is the saved file's, unchanged.
- The app reads the copy back first. If it holds anything else, nothing is shared.
- A summary lists each detail as removed or not in the file, the signature, and the copy's
  file name. Tap **Continue** to share it.

::: gate share-dng
- A RAW file can be shared this way too.
:::

## Good to know {#notes}

- The app or place you send it to keeps its own copy. The photo in Photos isn't changed.
- When Sharing applies to Share… in the app, not to sharing from Photos.
- Share… needs the file the app still holds for a photo taken since it opened. Otherwise,
  share from Photos.
- Every camera sensor leaves a faint noise pattern in the picture. No app can remove it.
- Presets don't hold When Sharing. **{ui:Factory Defaults}** sets As Saved.
