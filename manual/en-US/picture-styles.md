---
id: picture-styles
title: LUTs
summary: Add your own .cube looks, choose one, swipe between them, and back them up.
kind: task
keywords: LUT, picture style, lookup table, video, cube, .cube, look, filter, color grading, preset, style, swipe, backup, import, export
index: LUTs = settings.pictureStyles; Picture styles, now LUTs; Cube files (see); Active LUT > #choose = settings.pictureStyles.inUse; Show LUT Name > #choose = settings.pictureStyles.showStyleName; Show Swipe Hint > #swipe = settings.pictureStyles.showSwipeHint; Import .cube Files > #import = settings.pictureStyles.import; Export Backup > #backup = settings.pictureStyles.export; Swipe, to change the LUT > #swipe
settings: settings.pictureStyles, settings.pictureStyles.inUse, settings.pictureStyles.showStyleName, settings.pictureStyles.showSwipeHint, settings.pictureStyles.import, settings.pictureStyles.export
screens: settings.pictureStyles
since: 1.2.0
related: luts-photos-video, picture-style-copies, picture-style-in-raw, get-cube-files, neutral-copies, siri-and-shortcuts
tests: PictureStyleImportTests, PictureStyleSwipeTests, PictureStyleLibraryTests, PictureStyleBackupTests
---

A LUT (lookup table) is a color look in a .cube file. The app uses none until you choose one.
For video: [LUTs for photos and video](topic:luts-photos-video).
{ui:Swipe left or right on the camera to change the LUT. A LUT changes the HEIF and JPEG copies. The RAW data is never changed. With LUT in RAW Files on, the RAW file holds the LUT as settings a RAW editor can apply or turn off.}

## Add LUTs {#import}

1. In [LUTs](settings:settings.pictureStyles), tap **{ui:Import .cube Files}**.
2. Pick one or more .cube files in Files ([get them](topic:get-cube-files)).

The app says which files it left out and why. The library holds up to {fact:pictureStyles.capacity} LUTs.

## Choose a LUT {#choose}

- Pick it under **{ui:Active LUT}**, or **{ui:None}**.
- The camera names it by the format; **{ui:Show LUT Name}** hides that.
- The camera skips a LUT whose switch is off.
- To rename or delete it, swipe left on it or touch and hold. To change the order, tap
  **Edit** and drag.

## Swipe on the camera {#swipe}

Left is the next LUT, right the previous one. None is one of the steps. With VoiceOver, use the viewfinder's **{ui:Next LUT}**
and **{ui:Previous LUT}** actions. With no LUT on, a swipe shows a hint;
**{ui:Show Swipe Hint}** turns it off.
[Siri and Shortcuts](topic:siri-and-shortcuts) can choose a turned-on LUT.

## Back up your LUTs {#backup}

**{ui:Export Backup}** saves one ZIP file with every LUT and their names, order and switches.
To restore, open the ZIP in Files, then import its .cube files together with its settings file.
