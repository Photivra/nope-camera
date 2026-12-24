---
id: picture-style-in-raw
title: A picture style in the RAW file
summary: With a switch on, RAW files hold the style as settings for RAW editors; the RAW data is never changed.
kind: reference
keywords: LUT, style, RAW editor, Adobe settings, develop settings, DNG, RAW only, Photos
index: Picture Style in RAW Files = settings.pictureStyles.storeInRAW; RAW editors, picture styles in > #editors; Picture style, in the RAW file
settings: settings.pictureStyles.storeInRAW
since: 1.2.0
claims: C9
related: style-missing-in-editor, picture-styles, picture-style-copies, open-raw-files, whats-in-this-photo
tests: DNGLookSettingsTests, DNGLookLayoutTests, DNGLookSaveTests, PictureStyleStoreTests
---

[Picture Style in RAW Files](settings:settings.pictureStyles.storeInRAW) is off by default.
{ui:Stores the style in the RAW file as settings a RAW editor can apply or turn off. A style only you have can link those RAW files to each other and to your device.}

## In a RAW editor {#editors}

- RAW editors that read Adobe settings apply the style when they open the file.
- An editor develops the RAW its own way, so its picture can differ from the copy.
- The style is named "Picture Style" there, unless
  [Picture Style Name](settings:settings.details.pictureStyleName) is on.
- No style there? See [what to check](topic:style-missing-in-editor).

## In Photos {#photos}

Photos doesn't use these settings. With the switch on and only RAW saved: {ui:Only RAW is saved. The style is stored in the RAW file for RAW editors that read Adobe settings. Photos shows the RAW without the style.}
To see the style in Photos, also [save a HEIF or JPEG copy](topic:save-copies).

With the switch off: {ui:Only RAW is saved, so picture styles aren't used. Add HEIF or JPEG in Formats, or turn on Picture Style in RAW Files.}

## Good to know {#notes}

- In [What's in This Photo](topic:whats-in-this-photo), under **{ui:Files}**, **{ui:Picture style}**
  says that a RAW file holds a style.
- With [Sign Each Photo](topic:sign-each-photo) on, the signature also says that the RAW file holds
  a style. It names the style only with Picture Style Name on.
- If the style can't be added, the RAW is saved without it.
- A RAW [shared without optional details](topic:share-a-copy) doesn't hold the style.
