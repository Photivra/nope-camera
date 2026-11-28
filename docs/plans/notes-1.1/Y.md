# Group Y notes: release from CI (#160, #161, #155, #165)

**Integration (n110-wave0):** merged with the other wave 0 groups. Remove the three notes files
(`docs/plans/notes-1.1/A.md`, `U.md`, `Y.md`) before the pull request to `main`:
`scripts/check-repo.sh` fails while they are in the tree and not in `llms.txt`.

Branch `n110-Y`, from `int-1.1.0` (c520b52). Plan: `docs/plans/1.1.0.md` on `plan-1.1.0`,
sections 3.31, 3.35, 3.36, 3.39, R13, 5.2 and 5.4c. The C2PA library rebuild for #165 is on a
second branch, `n110-Y-c2pa` (below), because it can't pass CI until the library is rebuilt and
published.

## What changed

**#160, TestFlight from CI.**
- `.github/workflows/testflight.yml`: `workflow_dispatch` only, from `main`, one input (the ref).
  Job `archive` has no secrets: checks out the ref without credentials, builds the C2PA library as
  `build.yml` does (with its checksum check against `Package.swift`), archives unsigned
  (`scripts/archive-app.sh`), uploads the archive and prints the ref, commit, build number and
  SHA-256 in the summary. Job `upload` runs in the `app-store` environment, checks out `main`
  only, uses only `actions/checkout` and `actions/download-artifact` (pinned), and runs
  `scripts/export-and-upload.sh`, plus a last `if: always()` step that removes any key folder.
- `scripts/archive-app.sh`: Release archive with `NOPE_BUNDLE_IDENTIFIER=com.photivra.nope`, the
  build number given, `CODE_SIGNING_ALLOWED=NO`; makes a dSYM for each embedded framework without
  one; checks the Info.plist (identifier, version, build), `check-launch-screen.sh`,
  `check-app-store-id.sh` and `check-archive.sh`.
- `scripts/export-and-upload.sh`: checks the archive tarball's SHA-256, writes the key to a 600
  file in a 700 folder under the runner's temporary folder, writes `ExportOptions.plist` at run
  time (`app-store-connect`, `upload`, automatic signing, the team ID from the environment,
  `manageAppVersionAndBuildNumber` NO, `uploadSymbols` YES), runs `check-archive.sh`, exports
  with `-allowProvisioningUpdates` and the key, and removes the folder in an EXIT trap. Secrets
  only from environment variables; no tracing.
- Build numbers: run number + `BUILD_NUMBER_OFFSET` (100). The last hand upload was build 6.
- `scripts/test-workflows.sh` (in `repo-checks`): the rules for every workflow (actions pinned to
  a SHA; `secrets.` only in `app-store` jobs) and for release workflows (`workflow_dispatch` only,
  `contents: read`, no `${{ }}` in `run:`, no tracing, `app-store` jobs check out `main` only
  without credentials and use only GitHub's checkout and download-artifact), with 21 passing and
  failing workflow cases; then both scripts against a fake `xcodebuild`.

**#161, the store page from the repository.**
- `Tools/StorePage/`: its own Swift package (Foundation, CryptoKit), not part of NopeKit.
  `store-page compare|publish|reference`. Text through `appInfoLocalizations`,
  `appStoreVersionLocalizations` and `appStoreVersions`. **Pictures use the App Asset Library**:
  Apple's documentation now marks `appScreenshotSets`, `appScreenshots`, `appPreviewSets` and
  `appPreviews` deprecated ("Migrating to the App Asset Library"), and the new resources have no
  checksum, so each uploaded asset's reference name is `<file> sha256:<hash>` and compares read
  it back. Publish uploads and checks every new file (processing state, `specId` against the
  group's accepted specs from the reference data) before it deletes any placement.
- `.github/workflows/store-page.yml`: `workflow_dispatch` only, from `main`, in `app-store`;
  inputs mode (compare, publish, reference), version, send (both, text, screenshots). Runs
  `check-store.sh` and the tool's tests before the tool.
- `scripts/check-store.sh` and `scripts/test-check-store.sh` (17 cases, then the repository's own
  `store/`): text limits, and picture sizes per placement group from Apple's screenshot page.
  Only `IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE` is listed: no Apple page names the iPad 13-inch or
  Apple Watch group, so those are added after the first `reference` run.
- `security/allowed-networking.txt` (the one reviewed line: the tool's
  `URLSessionTransport.swift`), read by `scripts/check-security.sh`, which now lets a listed file
  use `URLSession` and nothing else banned; four new cases in `scripts/test-check-security.sh`.
- `store/screenshots/README.md` (layout, naming, how files are compared) and
  `store/metadata/README.md` (a section mapping each file to its App Store Connect field).

**#155.** `docs/RELEASING.md`: "Before a release" points to steps 1 to 3 of "The app build",
which now says to do them before the release pull request's last push, and why.

**#165.**
- `scripts/check-archive.sh` and `scripts/test-check-archive.sh` (9 cases): every embedded
  framework's `MinimumOSVersion` equals that of the bundle embedding it, and each framework binary
  has a dSYM with matching UUIDs. RELEASING.md "Check the archive" runs it; so do
  `archive-app.sh` and `export-and-upload.sh`.
- The dSYM: on the 1.0.0 archive (`nope-6.xcarchive`, read only), `C2PAC.framework/C2PAC` is a
  51 KB dynamic library with no exported symbols and no debug information; the C2PA code is
  linked into the app (22,091 c2pa symbols in `nope.app.dSYM`). `dsymutil` on a copy made a dSYM
  with the matching UUID (warning "no debug symbols"). `archive-app.sh` and RELEASING.md make it.
  Recorded in RELEASING.md "Check the archive". Whether App Store Connect then stops warning is
  not yet seen.
- Branch `n110-Y-c2pa` (one commit on top of `n110-Y`): `c2pa-lib/versions.env`
  `IPHONEOS_DEPLOYMENT_TARGET` 15.0 → 26.0; `scripts/build-c2pa-lib.sh` stops unless that value
  equals `Config/Base.xcconfig`'s; `c2pa-lib/README.md`. `Package.swift` is unchanged: its URL
  and checksum need the real rebuild and a published release.

**Scope note.** `scripts/check-security.sh` and `scripts/test-check-security.sh` are outside the
group's file list. Plan 3.36 says the tool's exception is a reviewed line in `security/`, which
the check must read for it to work; the change is the smallest that does that (one allowlist read,
`URLSession` only, every other banned API still applies). Accept it or move it at integration.

## Tests and results (Mac, 2026-11-28, no build)

| Test | Result |
|---|---|
| `scripts/test-workflows.sh` (rules, repository workflows, both scripts with a fake xcodebuild) | all passed |
| `scripts/test-check-store.sh` | 17 of 17 passed |
| `scripts/test-check-archive.sh` | 9 of 9 passed |
| `scripts/check-archive.sh` on the real 1.0.0 archive (hand-edited to 26.0) | MinimumOSVersion passes; fails on the missing C2PAC dSYM, as expected |
| `scripts/test-check-security.sh`, `check-security.sh`, `check-architecture.sh`, `check-repo.sh` | passed (check-repo before this notes file; see integration) |
| The four release test scripts and `check-security.sh` in a local Ubuntu 24.04 container (no network) | all passed |
| `swift build` / `swift test` of `Tools/StorePage` | **not run**: the Mac was running the owner's UI proof and other xcodebuild runs for the whole session |

## Owner steps (none can be done by an agent)

1. **API key.** App Store Connect, Users and Access, Integrations, Team Keys, Generate API Key.
   Role: App Manager if the form offers the "Certificates, Identifiers & Profiles" and cloud-managed
   distribution certificate permissions for a team key, otherwise Admin (Apple's role table gives
   full access to both only to Account Holder and Admin; the asset library needs App Manager or
   higher). Keep the `.p8` in `~/.appstoreconnect/private_keys/`.
2. **Environment `app-store`**, created with its protection before either workflow first runs
   (a job naming a missing environment creates it unprotected). Required reviewer: you. Deployment branches: `main` only.
   Environment secrets `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (the whole file text),
   `ASC_TEAM_ID`. Details in RELEASING.md, "TestFlight from CI".
3. **Merge to `main`** (decision 55 (a), with A and U) after the integration's local test run.
4. **R13 run**, only after #165 has landed (the `n110-Y-c2pa` rebuild at 26.0, the published
   `c2pa-lib` release and the new `Package.swift` pin): until then the archive's `C2PAC.framework`
   says 15.0 and `check-archive.sh` fails the archive job; the check is not weakened.
   `testflight` from `main` with a ref that changes no app code (for example `main`
   itself); approve the upload; record in RELEASING.md whether the unsigned archive exported for
   the app, both extensions and the watch app, and the key's role. If it can't export unsigned,
   the archive job moves into `app-store` and the branch rule widens to `main`, `int-*`,
   `release-*` (plan 3.35) — a change to `testflight.yml` and `test-workflows.sh`.
5. **First store page runs.** `store page` with mode `reference`, then `compare` for the version
   being prepared; send the output so the iPad and watch groups can be added to
   `check-store.sh`, and the fixtures replaced with recordings.
6. **C2PA library** (`n110-Y-c2pa`): approve publishing a new `c2pa-lib` release when reached
   (plan 3.39).

## Integration items

- `llms.txt`: add `docs/plans/notes-1.1/Y.md` (check-repo fails until it is listed), and
  optionally `Tools/StorePage/README.md` and `store/screenshots/README.md`.
- `CHANGELOG.md` (1.1.0, maintainer-facing): TestFlight and store page workflows; the archive
  check; the C2PA framework's MinimumOSVersion (#165).
- `.github/workflows/repo-checks.yml`: Y's one step is added (`test-workflows.sh`,
  `test-check-store.sh`, `test-check-archive.sh`); A's and U's steps go beside it.
- `scripts/run-all-tests.sh` (group U): add the three release test scripts and
  `swift test --package-path Tools/StorePage` (macOS only).
- `build.yml` (group A): nothing required. If the store page tool's tests should run on pull
  requests, a macOS step `swift test --package-path Tools/StorePage` (and a scope rule for
  `Tools/StorePage/**`) is A's to add.
- `docs/store/STORE-PAGE-PLAN.md` section 3 says the large iPhone set is enough. Apple's screenshot
  page, read 2026-11-28, lists "iPhone with Dynamic Island (medium display)" as required, and iPhone
  Duo screenshots as required from April 2027 for apps built with the iOS 27.1 SDK. Not Y's file;
  for whoever owns the store plan (K or the maintainer).
- Optional new files `store/metadata/en-US/support_url.txt`, `marketing_url.txt`,
  `privacy_url.txt` (`https://nope.photivra.com/support/`, `/`, `/privacy/`) if the URLs should
  be published from the repository; until then the tool leaves those fields alone.

## Open items

- **Before merge:** `swift build && swift test --package-path Tools/StorePage` on the Mac (the
  tool has never been compiled).
- The store page publish path is unproven until its first real runs (device check 26);
  RELEASING.md says so.

## Review fixes (2026-11-28)

- `repo-checks.yml`: the three release tests are three steps.
- `export-and-upload.sh`: the archive is unpacked into `$work/archive`, refused on an absolute
  or `..` member or a symbolic link out of it, checked with `check-archive.sh`, and only then is
  the key written; tests in `test-workflows.sh`.
- `test-workflows.sh`: the word `secrets` (`secrets[...]`, `toJSON(secrets)`, `secrets: inherit`)
  outside an `app-store` job fails; tests. `store-page.yml` builds the tool in a step before the
  one with the key.
- RELEASING.md: the environment comes before the first run; the R13 run waits for #165; the
  store page publish path is marked unproven.

## Heavy runs still needed (when the Mac is free, or in CI)

1. `taskpolicy -b nice -n 19 swift build -j 2 --package-path Tools/StorePage` and
   `swift test --package-path Tools/StorePage`; fix any compile error (the code was written
   without a compiler).
2. The C2PA library rebuilt from source with `IPHONEOS_DEPLOYMENT_TARGET=26.0`
   (`scripts/build-c2pa-lib.sh`, on `n110-Y-c2pa`), its checksum compared with a second build or
   with CI's `c2pa-lib` job, the release published by the maintainer, then `Package.swift`'s URL
   and checksum updated on that branch. Unknown until built: whether Rust 1.99.1's
   `x86_64-apple-ios` target links at a 26.0 minimum.
3. An archive of the release commit exported and uploaded with no hand edits (device check 37),
   ideally through the `testflight` workflow (device check 26).
