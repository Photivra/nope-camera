---
id: picture-style-in-raw
title: A picture style in the RAW file
summary: The RAW file holds the style as settings for RAW editors; its data is never changed, and Photos shows it without the style.
kind: reference
keywords: LUT, style, RAW editor, Adobe settings, develop settings, DNG, RAW only, Photos
index: RAW editors, picture styles in > #editors; Picture style, in the RAW file
since: 1.2.0
claims: C9
related: picture-styles, picture-style-copies, open-raw-files, whats-in-this-photo
tests: DNGLookSettingsTests, DNGLookLayoutTests, DNGLookSaveTests, PictureStyleStoreTests
---

When you take a RAW with a [picture style](topic:picture-styles) in use, the RAW file holds the
style as settings. The RAW data itself is the same as without a style.

## In a RAW editor {#editors}

- RAW editors that read Adobe settings apply the style when they open the file. You can turn it
  off there.
- An editor develops the RAW its own way, so its picture can differ from the app's HEIF or JPEG
  copy.
- The style is named "Picture Style" there, unless
  [Picture Style Name](settings:settings.details.pictureStyleName) is on.

## In Photos {#photos}

Photos doesn't use these settings. {ui:Only RAW is saved. The style is stored in the RAW file for RAW editors that read Adobe settings. Photos shows the RAW without the style.}
To see the style in Photos, also [save a HEIF or JPEG copy](topic:save-copies).

## Good to know {#notes}

- In [What's in This Photo](topic:whats-in-this-photo), under **{ui:Files}**, **{ui:Picture style}**
  says that a RAW file holds a style.
- With [Sign Each Photo](topic:sign-each-photo) on, the signature also says that the RAW file holds
  a style. It names the style only with Picture Style Name on.
- If the style can't be added, the RAW is saved without it.
- A RAW [shared without optional details](topic:share-a-copy) doesn't hold the style.
