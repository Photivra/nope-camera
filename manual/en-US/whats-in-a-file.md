---
id: whats-in-a-file
title: What a file holds and leaves out
summary: What a file keeps and leaves out, and entries the app doesn't recognize.
kind: reference
keywords: metadata, block list
index: Not recognized > #not-recognized; Note Unrecognized Entries > #not-recognized = settings.details.noteUnrecognizedEntries; Keep This Video? > #keep-video
settings: settings.details.noteUnrecognizedEntries
since: 1.3.0
tests: UnrecognizedEntryTextTests, HeldRecordingTextTests, FileDataDocumentTests, UnrecognizedPhotoEntriesTests, UnrecognizedMovieEntriesTests
---

Every photo and video holds what it needs to open, plus the details you turn on in
[Details in Each File](topic:details-in-each-photo). Entries we know could tie a file to you,
your device or another file are left out. The full list is on the app's site, under
"What's in a file".

We build this list mainly by testing Photivra Nope Camera on our own devices before each
release. The app doesn't collect this information from you.

## Not recognized {#not-recognized}

An entry that isn't on the list is saved as iOS wrote it and marked **{ui:Not recognized}** in
[What's in This Photo](topic:whats-in-this-photo#every-tag) and
[What's in This Video](topic:whats-in-this-video). To send us its name, tap
**{ui:Share Entry Names}** there.

With [Note Unrecognized Entries](settings:settings.details.noteUnrecognizedEntries) on, the app
says so after saving, once for each new entry.

## Keep This Video? {#keep-video}

In the rare case an entry that is left out can't be removed from a video, the app asks you
first. **{ui:Keep Video}** saves the video as it is. **{ui:Delete Video}** deletes it.

If the app closes before you answer, a video on the device is deleted, and a video on a drive
stays there as it was recorded.
