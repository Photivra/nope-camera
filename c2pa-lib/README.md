# The network-free C2PA library

Photivra Nope Camera signs photos with the C2PA library (c2pa-rs, through its C interface) and links
no networking code at all (AGENTS.md, "No network, no analytics"). The library's prebuilt Apple
release contains an HTTP client (reqwest, hyper, rustls, h2, tokio networking) and socket code, so
the project builds its own copy from source with every network feature off, and publishes it here.

## What is built

- **Source:** c2pa-rs at the tag and commit in `versions.env` (`c2pa-v0.92.0`, the version
  c2pa-swift v0.1.0 is written for). The tag must resolve to the pinned commit, or the build
  stops.
- **Features:** `c2pa-c-ffi` with `--no-default-features --features rust_native_crypto,file_io`.
  Off: `http` (reqwest, rustls, webpki-roots), `add_thumbnails` and OpenSSL. `c2pa_c_ffi.patch`
  also removes `c2pa/fetch_remote_manifests`, which `c2pa-c-ffi` otherwise always turns on.
- **Lockfile:** `Cargo.lock` (c2pa-rs doesn't publish one), used with `cargo build --locked`.
- **Toolchain:** Rust 1.99.1, pinned in `rust-toolchain.toml`, installed with the official
  rustup installer (`https://sh.rustup.rs`).
- **Targets:** `aarch64-apple-ios` (devices), `aarch64-apple-ios-sim` and `x86_64-apple-ios`
  (Simulator), as one `C2PAC.xcframework`, with c2pa-swift's header patch and module map.
- **Minimum OS:** the app's, `IPHONEOS_DEPLOYMENT_TARGET` 26.0, which is also the framework's
  `MinimumOSVersion`. App Store Connect refuses an export when an embedded framework's value
  differs from the app's (issue #165); the build stops if `versions.env` and
  `Config/Base.xcconfig` disagree.
- **Reproducibility:** paths are remapped out of the binary, the xcframework's `Info.plist` is
  sorted, and the zip has fixed timestamps and sorted entries. Builds on a Mac and on a GitHub
  runner give the same checksum; CI rebuilds it on every pull request and fails if the checksum
  differs from the pin in `Package.swift`.

The Swift wrapper is vendored separately, without its networking code
(`Vendor/c2pa-swift/README.md`).

## Build it

```sh
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none
scripts/build-c2pa-lib.sh build/c2pa-lib-work            # prints the SwiftPM checksum last
mkdir -p build/c2pa-lib && (cd build/c2pa-lib && unzip -q ../c2pa-lib-work/C2PAC.xcframework.zip)
NOPE_C2PA_LIB_FROM_SOURCE=1 xcodebuild test -scheme NopeKit-Package ...   # use the local build
```

Without `NOPE_C2PA_LIB_FROM_SOURCE=1`, SwiftPM downloads the published asset and checks it
against the pinned checksum.

## Proving there is no networking code

`scripts/check-no-networking.sh` lists every symbol with `xcrun nm --no-llvm-bc -A` (plain `nm`
can't read the bitcode Rust embeds) and fails on any symbol from reqwest, hyper, hyper-util,
rustls, h2, mio, socket2, ureq, native-tls or tokio's net module; any imported socket function
(`socket`, `connect`, `getaddrinfo`, `send`, `recv` and relatives); any reference to
`NSURLSession`, `NSURLConnection`, CFNetwork or Network.framework; or a linked CFNetwork or
Network framework. The `c2pa-lib` CI job runs it on:

1. **the library**, with `--allow-rust-std`: Rust's prebuilt standard library is one object file
   that always contains `std::net`, so its socket imports are ignored there, and only there;
2. **an iOS executable that links `NopeSigning`** (`Tools/NopeSigningLinkCheck`, Release, dead-code
   stripping on, symbols kept): it calls the signer, so everything signing can reach is linked;
   no exceptions;
3. **the app** (Release, device): no exceptions.

Results on 2026-11-12 (Mac, Xcode 27.2, Rust 1.99.1):

| Binary | reqwest / hyper / rustls / h2 / mio / socket2 symbols | Socket imports |
|---|---|---|
| Upstream prebuilt `C2PAC` (c2pa-swift 0.0.16, device slice) | 4,647 / 1,739 / 4,338 / 2,407 / 462 / 245 | `socket`, `connect`, `getaddrinfo`, `send*`, `recv*`, `bind`, `listen`, `accept` |
| This build, `C2PAC` (device slice) | 0 / 0 / 0 / 0 / 0 / 0 | Only in Rust's `std` object (`std::net`) |
| `NopeSigningLinkCheck` (Release, device, 103,893 symbols, 13,118 from c2pa) | 0 | None; no `std::net` symbol is linked |

## Licenses

`scripts/check-c2pa-lib-licenses.sh` runs cargo-deny 0.20.2 with `deny.toml`: every crate
compiled into the library must have a license compatible with GPL-3.0-only, and the network
crates above are banned from the graph. `CRATES.md` lists every compiled crate with its version
and license, with the Rust standard library as its last row, and CI fails if it is out of date or
names a crate it can't match, or if an object in the built library belongs to no listed crate.
The license texts ship in the app, after the notice on Notices and Trademarks: the script writes
them to `Sources/NopeUI/Resources/C2PA-LIBRARY-LICENSES.txt` with `scripts/third_party_notices.py`
(`--write` updates both files).

## Advisories

The release audit checks every crate in `Cargo.lock` against [OSV](https://osv.dev)
(docs/SECURITY_AUDIT.md, check 1). An advisory is fixed by updating `Cargo.lock` within the
version ranges c2pa-rs 0.92.0 requires (`cargo update -p <crate> --precise <version>`), or, when
no fixed version is in range, recorded below as a reviewed exception: why the crate can't be
updated, and why the affected code can't run in Photivra Nope Camera. This list is where the audit
looks for exceptions; an advisory not fixed and not listed here fails check 1.

Fixed for the 1.1.0 audit (issue #310), by updating `Cargo.lock`: ecdsa 0.17.0 → 0.17.1
(RUSTSEC-2026-0675), p521 0.14.0 → 0.14.1 (RUSTSEC-2026-0662), serde_json 1.0.154 → 1.0.157
(RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659), url 2.5.8 → 2.5.9 (RUSTSEC-2026-0592,
with form_urlencoded 1.2.2 → 1.2.3, which url 2.5.9 requires) and curve25519-dalek 5.0.0 → 5.1.0
(RUSTSEC-2026-0620). Licenses are unchanged.

### How the app calls the library

The call paths below were read in this repository and in c2pa-rs 0.92.0's source:

- `Sources/NopeSigning/ContentCredentialsSigner.swift`, `embed(_:as:manifest:key:)`, makes the only
  signer: `Signer(algorithm: .es256, certificateChainPEM:tsa:)` with a callback, which the vendored
  wrapper passes to `c2pa_signer_create` (`Vendor/c2pa-swift/Sources/C2PA/Signer.swift`). The
  callback signs with the photo's P-256 key through CryptoKit (`key.signatureDER(for:)`); the
  library never receives a private key. In c2pa-rs, `c2pa_signer_create` wraps the callback in a
  `CallbackSigner` (`c2pa_c_ffi/src/c_api.rs`).
- The paths that give the library a private key are `c2pa_signer_from_info` (the wrapper's
  `Signer(info:)`), a signer in the settings JSON, and `c2pa_ed25519_sign`. Project code calls
  none of them (`grep -rn "Signer(info\|SignerInfo\|ed25519" Sources App Tools` finds no Swift
  file), `OfflineC2PAContext.settings` holds no signer, and the wrapper doesn't call
  `c2pa_ed25519_sign`. Only these paths reach
  `c2pa_raw_crypto::rust_native::signers::signer_from_private_key`, which selects the RSA, ECDSA
  or Ed25519 signer.
- The app reads no manifest: project code outside the tests makes no C2PA `Reader`, and signing
  runs with `verify.verify_after_sign` and `verify.verify_trust` off
  (`OfflineC2PAContext.settings`). The library parses only the manifest JSON the app builds and
  the photo the app captured.

### Reviewed exceptions

Each was accepted by the maintainer on 2026-12-15 and is tracked for 1.2.0 in issue #315.

| Advisory | Crate and version | Why it can't be updated | Why it can't reach the app |
|---|---|---|---|
| RUSTSEC-2023-0071 (GHSA-c38w-74pg-36hr, CVE-2023-49092): Marvin timing side channel in RSA private-key operations | rsa 0.9.10 | Fixed only in 0.10.0. c2pa_raw_crypto 0.3.0, the newest release c2pa-rs 0.92.0 allows (`^0.3.0`), requires rsa `^0.9`; `cargo update -p rsa --precise 0.10.0` fails. | The attack needs RSA operations with a private key. The library's only RSA private key is the one `RsaSigner::from_private_key` parses for PS256, PS384 or PS512, reached only through the private-key paths above, which the app doesn't call. The app signs ES256 through its callback. RSA signature verification uses public keys only, and the app verifies nothing. |
| RUSTSEC-2026-0620: scalar multiplication error in the AVX-512 backend | curve25519-dalek 4.1.3 | Fixed only in 5.1.0. ed25519-dalek 2.2.0, which c2pa-rs 0.92.0 requires (`^2.2.0`), requires curve25519-dalek `^4`; `cargo update -p curve25519-dalek@4.1.3 --precise 5.1.0` fails. (Its 5.0.0 copy is updated to 5.1.0.) | The AVX-512 code is compiled only for x86_64 with a nightly compiler (`#[cfg(all(curve25519_dalek_backend = "simd", nightly))]` in `src/backend/mod.rs`). The library is built with stable Rust 1.99.1 (`rust-toolchain.toml`), and devices are arm64, where the serial backend is used. The x86_64 slice is for the Simulator on Intel Macs only. In the build of 2026-12-15 (`xcrun nm --no-llvm-bc -A`), the device slice has no `curve25519_dalek` vector-backend symbol, and the Simulator slice has the AVX2 backend but no `avx512ifma` symbol. The crate's callers in c2pa-rs (`CallbackSigner::ed25519_sign` and identity-assertion verification) are also not called by the app. |
| RUSTSEC-2026-0543: chrono is unmaintained (informational, no vulnerability) | chrono 0.4.45 | No fixed version: the advisory covers every release. c2pa-rs 0.92.0 requires chrono `^0.4.44`. | No vulnerability is reported. c2pa-rs uses it for dates in manifests, validation results and time-stamp structures; the app signs with automatic time stamps off and no time-stamp authority. To review again with the next c2pa-rs update. |
| RUSTSEC-2024-0370: proc-macro-error is unmaintained (informational, no vulnerability) | proc-macro-error 1.0.4 (and proc-macro-error-attr 1.0.4) | No fixed version. It is required by static-regular-grammar 2.0.2, a procedural macro of iref, which c2pa-rs 0.92.0 requires. | It is a procedural macro: it runs on the build machine while the library compiles, and none of its code is in the built library: no symbol in either slice names `proc_macro_error`. |

## Publishing

Current: [`c2pa-lib-v0.92.0-3`](https://github.com/Photivra/nope-camera/releases/tag/c2pa-lib-v0.92.0-3),
the third build of c2pa-rs 0.92.0, with the dependency updates in "Advisories" (issue #310). Asset
`C2PAC.xcframework.zip` built on 2026-12-15 with `scripts/build-c2pa-lib.sh` on a Mac (Rust
1.99.1), SHA-256 `f983c6edc5078ed31c6014b383510015415e8f94b3dab6ecf0cd20c32d94fb6d`, the checksum
`Package.swift` pins. From the local path, the networking and license checks passed and the
`NopeSigningTests` unit tests passed against it. The `c2pa-lib` CI job's checksum check is the proof
that a runner's build from source gives the same file. The `c2pa-lib` CI job also builds
`NopeSigning` without `NOPE_C2PA_LIB_FROM_SOURCE`, so SwiftPM downloads that asset and verifies the
checksum; that step fails until the asset is published.

Earlier: [`c2pa-lib-v0.92.0-2`](https://github.com/Photivra/nope-camera/releases/tag/c2pa-lib-v0.92.0-2),
the second build of c2pa-rs 0.92.0, for a 26.0 minimum (issue #165). Asset `C2PAC.xcframework.zip`
built on 2026-12-05 with `scripts/build-c2pa-lib.sh` on a Mac (Xcode 27.2, Rust 1.99.1) from head
`ece8f1a`, SHA-256 `f8e283d14cc3e93083865a3f38d0b3d8d7595813776cb7acd4f5df8823e6f800`.

Earlier: [`c2pa-lib-v0.92.0`](https://github.com/Photivra/nope-camera/releases/tag/c2pa-lib-v0.92.0)
(minimum 15.0), from CI run 43290394956 (head `394e6a6`), SHA-256
`9e2ddfe541ac320f0108c217d9850bad83c217e7004d789ce1ac5985cef60bb9`.

To publish a new version:

The library is published as a release asset of this repository, under its own tag namespace
(`c2pa-lib-v<c2pa-rs version>`, not the app's `v*` tags; a rebuild of the same c2pa-rs version adds
`-2`, `-3` and so on, and `C2PA_LIB_TAG` in `versions.env` names the current tag):

1. CI's `c2pa-lib` job builds it, checks it (networking, licenses, checksum) and uploads it as the
   `C2PAC.xcframework` artifact.
2. A maintainer downloads that artifact from the run and creates the release with it:

   ```sh
   gh run download <run-id> -n C2PAC.xcframework
   swift package compute-checksum C2PAC.xcframework.zip   # must equal Package.swift's checksum
   gh release create c2pa-lib-v0.92.0 C2PAC.xcframework.zip --target <commit> \
     --title "C2PA library 0.92.0 (network-free)" --notes-file <notes>
   ```

## Updating

Change `versions.env` (tag and commit), regenerate `Cargo.lock` (`cargo generate-lockfile` in the
patched checkout), check that `c2pa_c_ffi.patch` still applies, update the vendored wrapper to
the matching c2pa-swift release, run both scripts (`--write` for `CRATES.md`), and update the
checksum and tag in `Package.swift`. Review the c2pa-rs and c2pa-swift changelogs, and record the
review in the pull request.
