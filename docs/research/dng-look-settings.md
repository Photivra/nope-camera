# Research: a picture style as develop settings in the DNG

Status: built for 1.2.0 (issue #362), 2026-12-23. Facts are marked **measured** (with the software it was measured on), **specification** or **not checked yet**. The measurements used DNGs from an iPhone's Bayer RAW capture and one `.cube` style, on macOS 27.3.

## What is written

When a style is in use and a RAW is saved, the DNG gets one more tag in IFD0: `XMLPacket`, 700 (XMP specification part 3, "TIFF"), type `BYTE`. Its value is an XMP packet with Camera Raw settings (`crs:`, `http://ns.adobe.com/camera-raw-settings/1.0/`) that say: develop with the editor's defaults, then apply one look. The look has its own RGB table, which holds the style.

- The RAW image data is the camera's, byte for byte. The settings are instructions; a RAW editor that reads them can apply them, change them or turn them off.
- The packet is about 247 KB with a 32-point table.
- A photo without a style gets no tag 700: its DNG is the same as before, byte for byte (`DNGLookSaveTests`).

`DNGLookSettings` (`NopeCore`) makes the packet, `DNGLookLayout` (`NopeDevelop`) places it, and `PhotoSaver` reads the file back.

## What editors do with it

- **Measured** (Camera Raw 19.1 and Lightroom): both apply the look when the file is opened, with no action by the person. The look shows under its own name in its group.
- **Measured** (Camera Raw 19.1): the style as DNG's own tags has no effect. `RGBTables` is ignored, and a look table in a DNG profile was dropped by the system when a photo was saved (spike S6 of the 1.2.0 plan).
- **Measured** (macOS 27.3, Image I/O and Core Image): Apple's developer ignores the settings, so Photos, Preview and the app's own copies show the RAW without the style. Image I/O reports no additional property for the file.
- **Measured** (macOS 27.3): profile tags such as `ProfileName` and `ProfileToneCurve` change Apple's own rendering of the RAW, so the app writes none.
- **Measured** (iOS 27.2 Simulator): Photos kept a DNG with the tag byte for byte.

## The table's format

The layout is the one Adobe's DNG SDK reads and writes for a table kept in XMP (`dng_big_table.cpp`). It was written from the format, and checked against rendered pictures.

| Part | Content |
|---|---|
| Block | 32-bit words 1, 1, 3 and the points per axis (at most 32); three 16-bit samples for each point, red outermost, each the difference from the identity table modulo 65,536; 32-bit words 0 (sRGB primaries), 1 (sRGB curve), 0 (clip to the gamut); 64-bit floats 0 and 2 (the smallest and largest amount) |
| Compression | The block's length as a 32-bit word, then a zlib stream (RFC 1950) |
| Text | The SDK's base 85 alphabet, in `crs:Table_` and 32 hexadecimal digits; the look's `crs:RGBTable` holds the same digits |

- **Measured** (Camera Raw 19.1): a zlib stream of stored blocks (RFC 1951, section 3.2.4) is accepted, so the package needs no compressor.
- **Measured** (Camera Raw 19.1): the digits in the table's name needn't be the MD5 of the block, which is what the SDK uses. The app computes them from the block with a plain hash, so one style always gives the same packet.
- **Measured** (Camera Raw 19.1): the table's text must not hold `&apos;`. The alphabet includes the apostrophe, and XML lets a writer escape it, but Camera Raw then shows the look's name and renders the photo without the table. The same table with plain apostrophes renders as it should. The size of the packet makes no difference (tried up to 267 KB).

## Where the tag goes

- **Measured** (macOS 27.3): IFD0 has to stay where it is. When it is moved to the end of the file, Image I/O reports `public.tiff` with no image (the same finding as for Content Credentials, `docs/TESTING.md`, "Signed DNG and ImageIO").
- So the 12-byte entry is inserted at its place in IFD0, in ascending order of tags (TIFF 6.0, section 2), every later byte moves by 12, every offset to a moved byte is corrected, and the packet is added at the end of the file.
- **Measured** (macOS 27.3): Image I/O reports `com.adobe.raw-image` with one image for a DNG made this way.
- The app refuses a file that already has the tag, or that is already signed. The settings go in before the preview and the signature, so a signature covers them.

## The base curve

The app develops its copies with no tone curve, and a RAW editor's default rendering has one. A style's table alone would therefore look different in the editor. With Tone Curve with Styles off, the app puts one curve in front of the style in the table, the same for the three channels, which takes the editor's default to the app's development. With Tone Curve with Styles on, the table holds the style alone.

- The curve has 33 points and is in `App/NopeUI/Configs/PictureStylesConfig.swift`. It was fitted on five photos against Camera Raw 19.1's default rendering.
- **Measured** on the same five photos: with the curve, the styled RAW in Camera Raw was a mean 1.0 to 4.3 CIEDE2000 from the app's styled copy. The editor's default without a style correction was 7.8 to 15.8 from it.
- These are the photos the curve was fitted on, from one phone, with one style. Other scenes, lenses and editors can differ more. The app's wording doesn't say that the two match.
- With the curve the table always has 32 points per axis, because a style with few points couldn't follow it.

## Checked on the package's own output

**Measured**, 2026-12-23: the package's encoder and inserter, with the app's values, on a DNG from an iPhone. Camera Raw 19.1 rendered it like the reference file of the experiment: mean CIEDE2000 0.009, largest 0.12. In an optimized build on a Mac, making the packet took 6 ms and placing it 2 ms.

## Not checked yet

- A styled DNG saved by the app on a device: the read-back passes, the tags are the allowlist's, and Photos keeps the file unchanged.
- Lightroom on an iPhone reading that file from Photos.
- What the packet costs in a burst on a device.
- Other RAW editors.

The steps are in `docs/TESTING.md`, "A picture style inside a RAW file on a device".
