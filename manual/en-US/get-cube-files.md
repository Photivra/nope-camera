---
id: get-cube-files
title: Get .cube files for picture styles
summary: Where .cube color looks come from, and how to put them in Files so that Picture Styles can import them.
kind: task
keywords: LUT, cube, look, download, AirDrop, iCloud Drive, Files, export, grade
index: Cube files, getting > #get; LUT, getting > #get; Log looks, on photos > #get; AirDrop, cube files > #move; Share sheet, cube files > #move
since: 1.2.0
related: picture-styles, picture-style-copies, cube-file-not-imported
tests: PictureStyleImportTests
---

A picture style is a .cube file: a color look table, often called a LUT. The app comes with
none, so you bring your own.

## Where .cube files come from {#get}

- Many photo and video editing apps can export a look or a color grade as a .cube file.
- Camera makers, colorists and photographers offer .cube files, some of them free. Use only
  files you're allowed to use.
- Looks made for log video expect flat footage, so on a photo they can look far too strong.
  Choose looks made for photos, or for standard (Rec. 709) video.
- To make your own, see Help and support on the app's website.

The file must be a text .cube file. 3D tables work, and so do 1D tables, which the app turns into
3D ones.

## Put them in Files {#move}

1. Get the .cube files onto your iPhone or iPad: AirDrop them from a Mac, save them to iCloud
   Drive, or download them in Safari.
2. Check that they are in the Files app, in any folder. If they came as a ZIP, tap it in Files to
   open it.
3. In [Picture Styles](settings:settings.pictureStyles), tap **{ui:Import .cube Files}** and pick
   them.

Or share the file to this app: in Files, touch and hold it, tap **Share**, and pick this app.
Picture Styles opens and imports it. A browser such as Chrome may not offer this app: save the
file to Files there first.

If a style looks flat, see [Tone Curve with Styles](topic:picture-style-copies#tone-curve).
