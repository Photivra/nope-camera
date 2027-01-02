---
id: details-in-each-photo
title: Choose the details in each file
summary: Choose which optional details, such as the date or the camera model, are saved in each photo and video.
kind: task
keywords: metadata, exif, date, time, camera model, lens, maker notes, strip, remove, details, tags
index: Details in Each File = settings.details; EXIF (see); Metadata (see); Date and Time > #details; Other Details > #details; Date and Time Taken = settings.details.dateAndTime; Sub-Second Time = settings.details.subSecondTime; Time Zone = settings.details.timeZone; Camera Make and Model = settings.details.cameraMakeAndModel; Lens Make and Model = settings.details.lensMakeAndModel; Exact Model for RAW Editors = settings.details.exactCameraModel; Lens Correction Instructions = settings.details.lensCorrections; Noise Data = settings.details.noiseData; Exposure Settings = settings.details.exposureSettings; iOS Version = settings.details.systemVersion; Maker Notes = settings.details.makerNotes; Room Light = settings.details.viewingEnvironment; App Name and Version = settings.details.appNameAndVersion; Always Saved > #always = settings.details.alwaysSaved
settings: settings.details, settings.details.dateAndTime, settings.details.subSecondTime, settings.details.timeZone, settings.details.cameraMakeAndModel, settings.details.lensMakeAndModel, settings.details.exactCameraModel, settings.details.lensCorrections, settings.details.noiseData, settings.details.exposureSettings, settings.details.systemVersion, settings.details.makerNotes, settings.details.appNameAndVersion, settings.details.viewingEnvironment, settings.details.alwaysSaved
screens: settings.details
since: 1.0.0
claims: C6
related: copyright-line, color-space-tags, file-names
tests: MetadataSettingsTests, MetadataPlanTests, MovieMetadataPlanTests, MetadataVerifierTests, SettingsUITests/testDetailsInEachPhotoPage
---

Each photo and video holds only the optional details you choose. A few details are
always saved.

## Choose the details {#choose}

1. Open [Details in Each File](settings:settings.details).
2. Turn off **{ui:Remove All Optional Details}**. No detail turns on by itself.
3. Under **{ui:Date and Time}** and **{ui:Other Details}**, turn on what you want. Each
   says what turning it off changes.
4. To also save where it was taken, turn on **{ui:Location}**. See
   [Location](topic:location).

## The details you can choose {#details}

{ui:Date and Time}:

- {ui:Date and Time Taken}
- {ui:Sub-Second Time}
- {ui:Time Zone}

{ui:Other Details}:

- {ui:Camera Make and Model}
- {ui:Lens Make and Model}
- {ui:Exact Model for RAW Editors}
- {ui:Exposure Settings}
- {ui:iOS Version}
- {ui:Maker Notes}
- [Copyright Line](topic:copyright-line)
- {ui:App Name and Version}
- {ui:Room Light}, for videos

Remove All Optional Details doesn't change the switches below the lists:
[Lens Correction Instructions](topic:open-raw-files#editors) (off by default),
{ui:Noise Data} and [Preview in RAW Files](topic:raw-preview).

## Always saved {#always}

The page lists them under **{ui:Always Saved}**, each with a lock.
{ui:Except for the version numbers, a photo can't be opened or shown correctly without these. They describe the file and the camera's sensor and color, not you.}

## Good to know {#notes}

- Turning on any of these details turns off Remove All Optional Details. Turning it back on turns
  every detail off. See [Remove All Optional Details](topic:remove-all-details).
- To see what a saved photo holds, see [What's in This Photo](topic:whats-in-this-photo).
- {ui:Photos keeps its own record of when each photo or video was added and which app added it. That record isn't in the file, and Photivra Nope Camera can't change it.}
