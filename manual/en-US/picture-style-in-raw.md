---
id: picture-style-in-raw
title: A LUT in the RAW file
summary: With a switch on, RAW files hold the LUT as settings for RAW editors; the RAW data is never changed.
kind: reference
keywords: LUT, picture style, RAW editor, Adobe settings, develop settings, DNG, RAW only, Photos
index: LUT in RAW Files = settings.pictureStyles.storeInRAW; RAW editors, LUTs in > #editors; LUT, in the RAW file
settings: settings.pictureStyles.storeInRAW
since: 1.2.0
claims: C9
related: style-missing-in-editor, picture-styles, picture-style-copies, open-raw-files, whats-in-this-photo
tests: DNGLookSettingsTests, DNGLookLayoutTests, DNGLookSaveTests, PictureStyleStoreTests
---

[LUT in RAW Files](settings:settings.pictureStyles.storeInRAW) is off by default.
On, the RAW file holds the LUT as settings. {ui:RAW editors can apply the LUT or turn it off. A LUT only you have can link those RAW files to each other and to your device.}

## In a RAW editor {#editors}

- RAW editors that read Adobe settings apply the LUT when they open the file.
- An editor develops the RAW its own way, so its picture can differ from the copy.
- The LUT is named "LUT" there, unless
  [LUT Name](settings:settings.details.pictureStyleName) is on.
- No LUT there? See [what to check](topic:style-missing-in-editor).

## In Photos {#photos}

Photos doesn't use these settings. With the switch on and only RAW saved: {ui:Only RAW is saved. The LUT is stored in the RAW file for RAW editors that read Adobe settings. Photos shows the RAW without the LUT.}
To see the LUT in Photos, also [save a HEIF or JPEG copy](topic:save-copies).

With the switch off: {ui:Only RAW is saved, so photos don't get the LUT. Add HEIF or JPEG in Formats, or turn on LUT in RAW Files.}

## Good to know {#notes}

- In [What's in This Photo](topic:whats-in-this-photo), under **{ui:Files}**, **{ui:LUT}**
  says that a RAW file holds a LUT.
- With [Sign Each File](topic:sign-each-photo) on, the signature also says that the RAW file holds
  a LUT. It names the LUT only with LUT Name on.
- If the LUT can't be added, the RAW is saved without it.
- A RAW [shared without optional details](topic:share-a-copy) doesn't hold the LUT.
