---
id: whats-in-this-photo
title: What's in This Photo
summary: See what the files of a photo you just took hold: exposure, lens, files, details kept and left out, signature and every tag.
kind: reference
keywords: photo details, exif, metadata, tags, info, file info, exposure, read back, inspect
index: What's in This Photo; Photo Details; Every Tag > #every-tag; Show Hidden Values > #every-tag; Timing, of a photo > #sections
screens: sheet.photoDetails, screen.everyTag
since: 1.0.0
claims: C6, C9, C10
related: last-photo, details-in-each-photo, sign-each-photo, not-signed, compare
tests: PhotoDetailsTests, PhotoDetailsTextTests, PhotoDetailsValuesTests, PhotoSaverDetailsTests, PhotoDetailsUITests
---

What's in This Photo lists what the app read back from each file of a photo before it was
added to Photos. {ui:Only for photos taken since Photivra Nope Camera opened: the app can't read your photo library, and these details aren't stored.}

## Where it is {#where}

- In the [Last Photo viewer](topic:last-photo): tap **{ui:Photo Details}**.

::: gate accessibility-pass
- With VoiceOver, **{ui:Photo Details}** is also an action of the photo in the viewer.
:::

## What it shows {#sections}

- **{ui:Photo details: Exposure}**, and **{ui:Lens and Camera}**.
- **{ui:RAW Sensor Data}**, for a RAW file.
- **{ui:Files}** and **{ui:Processing}**: each file saved, and what was done to its picture.
  Under a RAW file, **{ui:Preview for file browsers}**; see
  [A preview inside RAW files](topic:raw-preview). **{ui:Picture style}**: see
  [A picture style in the RAW file](topic:picture-style-in-raw).
- **{ui:Details in This Photo}**: which optional details the files hold, which were left
  out, and what is always saved. To see the hidden location, tap **{ui:Show Value}**.
- **{ui:Content Credentials}**: whether the files are signed. See
  [Sign Each Photo](topic:sign-each-photo).
- **{ui:Timing}**: how long each step took.

For a photo of an exposure bracket, choose the frame in **{ui:Photo}**.

## Every Tag {#every-tag}

{ui:Every tag, block and property Photivra Nope Camera read back from each file before saving it, with its value.}
Values that could identify the device or link photos are hidden until you tap **{ui:Show Hidden Values}** in that group.

## Good to know {#notes}

- {ui:To change what the next photos hold, open Details in Each Photo in Settings. The files of this photo stay as they are.}
  See [Choose the details in each photo](topic:details-in-each-photo).
