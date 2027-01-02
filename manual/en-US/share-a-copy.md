---
id: share-a-copy
title: Share a copy
summary: Share… in the viewer sends a photo as saved, or a copy without its optional details, as you choose in When Sharing.
kind: task
keywords: share, sharing, send, export, airdrop, messages, remove details, copy without details, strip
index: Share…, in the viewer > #share; When Sharing = settings.whenSharing; As Saved > #setting; Without Optional Details > #setting; Ask Each Time > #setting; Share Without Optional Details > #copy; Export (see); AirDrop (see)
settings: settings.whenSharing
screens: settings.whenSharing, sheet.shareFlow, screen.shareStep, screen.shareSummary
since: 1.1.0
claims: C6, C9
related: last-photo, file-names, details-in-each-photo, remove-all-details
tests: ShareCopyTests, ShareCopyUITests, WhenSharingUITests, DetailFreeCopyTests, ShareCopyHonestyTests
---

**{ui:Share…}** in the [Last Photo viewer](topic:last-photo) sends the photo shown, as
**{ui:When Sharing}** says.

## Share a photo {#share}

1. Open the photo in the viewer, tap **{ui:Share…}**.
2. With **{ui:Ask Each Time}**, choose **{ui:Share Without Optional Details}** or
   **{ui:As Saved}**, then tap **{ui:Continue}**.
3. Choose where to send it.

## When Sharing {#setting}

[When Sharing](settings:settings.whenSharing) has three choices:

- **{ui:As Saved}**, the default: {ui:Every detail in the file, and its signature.} When the
  file holds its location, the app asks first: {ui:This file includes its location.}
- **{ui:Without Optional Details}**: {ui:A copy with the optional details removed. It has no date and no signature.}
- **{ui:Ask Each Time}**.

## The copy without optional details {#copy}

- It holds only what Remove All Optional Details keeps, with your Color Space Tags choice.
  The picture is unchanged. RAW, HEIF and JPEG can be shared this way.
- If the app can't confirm the copy holds only those details, it shares nothing.
- A summary lists each detail as **{ui:Removed}** or **{ui:Not in the file}**, any
  [Not recognized](topic:whats-in-a-file#not-recognized) entries, and the file name.

## Good to know {#notes}

- {ui:The app or place you send it to keeps its own copy. The photo in Photos is not changed.}
- Share… works for your newest photos, burst, bracket and Astro frames included, while the app
  stays in front. Otherwise: {ui:Photivra Nope Camera no longer holds this photo's file. Share it from Photos; When Sharing does not apply there.}
- Compare photos can't be shared here, and the Lock Screen camera has no Share….
- Presets don't hold it. **{ui:Factory Defaults}** sets As Saved.
