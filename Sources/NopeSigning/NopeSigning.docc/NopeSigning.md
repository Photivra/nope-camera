# ``NopeSigning``

C2PA Content Credentials for every saved file, with a new key for each file, fully offline.

## Overview

`NopeSigning` implements `NopeCore`'s `PhotoSigning` protocol with ``ContentCredentialsSigner``.
For each file (DNG, HEIF or JPEG) it:

1. creates a new P-256 key: in the Secure Enclave on a device (``SecureEnclaveKeyProvider``), or
   in software in the Simulator only (``SimulatorSoftwareKeyProvider``, compiled only for the
   Simulator);
2. issues an anonymous certificate to that key, signed by the key itself;
3. embeds a manifest that says only what the app did, under the app's name from its brand
   (`NopeBrand`), and signs it with the key
   (ES256), with no timestamp authority and no network;
4. releases the key, which is never stored or used again.

The signature proves the file hasn't changed since the app signed it. Because the certificate
isn't chained to a trusted certificate authority, validators report the signer as untrusted;
that is expected. Nothing in the signature identifies the person or the device, and no two
files share a key.

```swift
let signer = ContentCredentialsSigner(
    keyProvider: platformKeyProvider(),
    generator: ClaimGenerator(name: brand.signerName, version: "0.1.0"),
    certificateName: brand.certificateName)
let signed = try await signer.sign(PhotoFile(format: .raw, data: dngBytes))
```

The same signer implements `NopeCore`'s `RecordingSigning` for a video recording. A recording doesn't
fit in memory, so it is signed from file to file: the signer writes a copy with the manifest in it,
and no other file.

Related documentation in the repository: `docs/PRIVACY.md` ("Content Credentials": exactly what
a signature contains and what it adds to each format), `docs/ARCHITECTURE.md`,
`docs/TESTING.md` ("Checking signatures") and `docs/research/c2pa-signing.md`.

## Topics

### Signing

- ``ContentCredentialsSigner``
- ``ClaimGenerator``
- ``PhotoSigningError``

### Keys

- ``PerPhotoSigningKey``
- ``SigningKeyProvider``
- ``SecureEnclaveKeyProvider``
- ``SimulatorSoftwareKeyProvider``
- ``platformKeyProvider()``
