---
id: sign-each-photo
title: Sign Each File
summary: Content Credentials: what a signature on a photo or video shows, and what it doesn't.
kind: concept
keywords: content credentials, c2pa, signature, signed, sign, manifest, authenticity, tamper, verify, check
index: Sign Each File = settings.signEachPhoto; Content Credentials; C2PA (see); Signature, checking > #check; Manifest SHA-256 > #check
settings: settings.signEachPhoto
screens: settings.signEachPhoto
since: 1.0.0
claims: C9
related: not-signed, whats-in-this-photo
tests: ContentCredentialsSignerTests, ReadBackTests, KeyAndManifestTests, MetadataSettingsTests/firstLaunchRemovesEverythingAndDoesntSign, PhotoDetailsUITests/testDetailsSignatureStates
---

**{ui:Sign Each File}** adds a Content Credentials signature to every file of each photo, and to each video.
It is {fact:signing.default} until you turn it on in
[Settings](settings:settings.signEachPhoto).

{ui:Adds a cryptographic signature to each photo and video. It lets anyone check that the file hasn't changed since it was signed. The signature names Photivra Nope Camera and its version as the maker. It is not proof: anyone could make a file that says the same.}

{ui:The signature lets anyone check that a file hasn't changed since Photivra Nope Camera saved it. It doesn't show who took the photo or on which device.}

For videos, see [Photo and Video](topic:photo-and-video#record).

## Check a signature {#check}

{ui:To check a file, open it in a Content Credentials checker. Each photo is signed with its own one-time key, so a checker should report the file as unchanged and the signer as unknown or untrusted. Checkers word this differently.}

In the app, open the last photo and tap **{ui:Photo Details}**. Under
**{ui:Content Credentials}**, each signed file has its **{ui:Manifest SHA-256}**.

## Editing and sharing {#sharing}

{ui:A signature covers the file exactly as Photivra Nope Camera saved it. An edit, or sharing in a way that converts the file, removes or breaks it. To keep it, share the original file.}

After each photo, the camera says whether it was signed. If a photo wasn't, see
[A photo was saved but not signed](topic:not-signed).
