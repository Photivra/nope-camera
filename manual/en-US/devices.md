---
id: devices
title: Devices and what each supports
summary: The iPhone, iPad and Apple Watch models the app runs on, and the features that depend on the device.
kind: reference
keywords: requirements, compatible, supported, which iphone, ipad, apple watch, ios version, system requirements
index: Requirements (see); Supported devices; Device features > #features
since: 1.0.0
claims: C1, C2
related: ipad, iphone-duo, about-and-licenses, mirror-front-camera, watch-remote
tests: SettingsSearchTests, LensCatalogTests, CaptureSettingsUITests/testNoPhotoSizeRowWhenEveryLensHasRAW
---

Photivra Nope Camera supports the two latest versions of each operating system: iOS and
iPadOS 26 and 27, and watchOS 26 and 27 for the Apple Watch app.

## Devices {#devices}

- **iPhone:** iPhone 11 and later and iPhone SE (2nd generation) and later, including
  iPhone Duo.
- **iPad:** iPad Pro 12.9-inch (3rd generation) and later, iPad Pro 11-inch (1st
  generation) and later, iPad Air (3rd generation) and later, iPad (8th generation) and
  later, and iPad mini (5th generation) and later.
- **Apple Watch:** Apple Watch Series 6 and later, Apple Watch SE (2nd generation) and
  later, and Apple Watch Ultra and later, paired with an iPhone running the app. The watch
  app is a remote shutter; it takes no photos itself.

## Features that depend on the device {#features}

The app checks what each camera can do when it runs, and shows only what this device
supports. Settings search lists only those settings too. For example:

- On a device whose cameras can't save RAW, Formats says
  {ui:This device's cameras don't provide unprocessed RAW.}
- A lens that can't save RAW shows **{ui:Processed}**. See
  [When a lens says Processed](topic:processed-marker).
- [Photo Size](topic:photo-size) shows only with a lens that offers more than one size.
- With one rear lens, there are no lens buttons: there is nothing to choose.
- **{ui:Pinch}** shows only with two or more rear lenses. See
  [Switch lenses and cameras](topic:lenses).
- **{ui:Mirror Front Camera}** shows only on a device with a front camera.
