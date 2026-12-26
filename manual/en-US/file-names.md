---
id: file-names
title: File names
summary: A name the app gives a file holds the date and time only when the file holds them, and Neutral File Names makes every name random.
kind: reference
keywords: file name, filename, name, rename, random name, date in name, timestamp
index: File names; Neutral File Names = settings.details.neutralFileNames; Random file names > #rule; Filename (see)
settings: settings.details.neutralFileNames
since: 1.1.0
claims: C6
related: share-a-copy, details-in-each-photo, where-photos-go
tests: ExportFileNameTests, ShareCopyTests, PhotoKitMappingTests, ShareCopyUITests/testNeutralFileNamesGivesTheSavedFilesARandomName, WhenSharingUITests/testNeutralFileNamesIsOffAndStaysWithRemoveAllOptionalDetails
---

## The rule {#rule}

{ui:The name holds the date and time only when the file itself holds them.} Otherwise the
name is random letters and digits, new each time, so two copies of one photo can't be
matched by their names. The files of one shot share one name.

With the default details, a file holds no date, so no name the app gives holds one. A copy
without optional details never does.

## Where you see it {#where}

In the share step and its summary, under **{ui:File name}**. See
[Share a copy](topic:share-a-copy).

The app also gives each photo it saves to Photos a name by the same rule. Photos may show or
keep a name of its own.

## Neutral File Names {#neutral}

**{ui:Neutral File Names}** is on [Details in Each File](settings:settings.details), under
**{ui:Date and Time}**.
{ui:A copy's name includes the date and time only when the file itself holds them. With this on, every shared copy gets a random name, and the app gives each photo and video it saves to Photos a random name too. Photos may show or keep a name of its own.}

- It is off until you turn it on.
- Remove All Optional Details leaves it as it is: a name isn't a detail in the file.
- Presets don't hold it, and **{ui:Factory Defaults}** leaves it as it is.
