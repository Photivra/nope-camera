---
id: not-signed
title: A photo was saved but not signed
summary: Why a photo can be saved without a signature while Sign Each Photo is on, and where the app says so.
kind: problem
keywords: not signed, unsigned, signature failed, content credentials, warning
index: Not Signed, warning; Not signed, in Photo Details > #where; Saved, not signed (see)
since: 1.0.0
claims: C9
related: sign-each-photo, warnings
tests: KeyAndManifestTests, PhotoSaverTests, NopeUITests, PhotoDetailsUITests/testDetailsSignatureStates
---

With **{ui:Sign Each Photo}** on, a photo that can't be signed is still saved, and the app
says so.

## What you see {#see}

After the photo, the camera shows one of these:

- **{ui:Saved. Not signed: the signature couldn't be created.}**
- **{ui:Saved. Not signed: the signed file didn't pass the check.}**
- **{ui:Saved. Not signed: this version of the app can't sign photos.}**

## Why {#why}

- {ui:Signing was on, but Photivra Nope Camera couldn't create the signature for this photo. The files were saved without one. The camera shows Not Signed after a photo that could not be signed, until the next photo is signed or signing is turned off.}
- {ui:Signing was on, but the signed file didn't pass Photivra Nope Camera's check, so the file that passed was saved without a signature. The camera shows Not Signed after a photo that could not be signed, until the next photo is signed or signing is turned off.}
- {ui:Signing was on, but this version of the app can't sign photos. The files were saved without a signature.}

## Where the app says so {#where}

- On the camera, **{ui:Not Signed}**. Tap it to read why.
- In [What's in This Photo](topic:whats-in-this-photo), the row **{ui:Summary row: Not signed}**
  with the reason under it.
- On Apple Watch, **{ui:watch:Saved, not signed}**.

## What to do {#do}

The photo is in Photos, unsigned. Keep shooting: the warning goes once a photo is signed.

> **Good to know.** With Sign Each Photo off, the camera says **{ui:Saved. Not signed: signing is off in Settings.}** This is not a warning.
