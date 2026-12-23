---
id: picture-styles
title: Picture styles
summary: Add your own .cube looks, choose one, swipe between them, and back them up.
kind: task
keywords: LUT, cube, .cube, look, filter, color grading, preset, style, swipe, backup, import, export
index: Picture Styles = settings.pictureStyles; LUT (see); Cube files (see); Active Style > #choose = settings.pictureStyles.inUse; Show Style Name > #choose = settings.pictureStyles.showStyleName; Show Swipe Hint > #swipe = settings.pictureStyles.showSwipeHint; Import .cube Files > #import = settings.pictureStyles.import; Export Backup > #backup = settings.pictureStyles.export; Swipe, to change the style > #swipe
settings: settings.pictureStyles, settings.pictureStyles.inUse, settings.pictureStyles.showStyleName, settings.pictureStyles.showSwipeHint, settings.pictureStyles.import, settings.pictureStyles.export
screens: settings.pictureStyles
since: 1.2.0
related: picture-style-copies, picture-style-in-raw, get-cube-files, neutral-copies, siri-and-shortcuts
tests: PictureStyleImportTests, PictureStyleSwipeTests, PictureStyleLibraryTests, PictureStyleBackupTests
---

A picture style is a color look you add yourself, as a .cube file. The app comes with none and
uses none until you choose one.
{ui:Swipe left or right on the camera to change the style. A style changes the HEIF and JPEG copies. The RAW data is never changed; the RAW file holds the style as settings a RAW editor can apply or turn off.}

## Add styles {#import}

1. In [Picture Styles](settings:settings.pictureStyles), tap **{ui:Import .cube Files}**.
2. Pick one or more .cube files in Files ([get them](topic:get-cube-files)).

Each file is checked; the app says how many it left out and why. The library holds up to {fact:pictureStyles.capacity} styles.

## Choose a style {#choose}

- Pick it under **{ui:Active Style}**, or **{ui:None}**.
- The camera names it by the format; **{ui:Show Style Name}** hides that.
- The camera skips a style whose switch is off.
- To rename or delete a style, swipe left on it, or touch and hold it. To change the order, tap
  **Edit** and drag.

## Swipe on the camera {#swipe}

Left is the next style, right the previous one. None is one of the steps. With VoiceOver, use the viewfinder's **{ui:Next Style}**
and **{ui:Previous Style}** actions. With no style on, a swipe shows a hint;
**{ui:Show Swipe Hint}** turns it off.
[Siri and Shortcuts](topic:siri-and-shortcuts) can choose a turned-on style.

## Back up your styles {#backup}

**{ui:Export Backup}** saves one ZIP file with every style and their names, order and switches.
To restore, open the ZIP in Files, then import its .cube files together with its settings file.
