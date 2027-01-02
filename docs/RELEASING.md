# Releasing

What the maintainer does to release Photivra Nope Camera. Every action that reaches users is the
maintainer's (AGENTS.md, rule 5): an App Store submission, a release tag, a change to signing, and
each publication of the website. None of these steps needs a coding agent.

## Before a release

- The release requirements in AGENTS.md, "Pull requests and releases": the full security audit
  (`docs/SECURITY_AUDIT.md`), the on-device checks (`docs/TESTING.md`), a `CHANGELOG.md` entry, and
  `MARKETING_VERSION` in `Config/Base.xcconfig` equal to that entry (`scripts/check-repo.sh`).
- The privacy policy (`docs/store/privacy-policy-draft.md`) is final: no `[bracketed]` item and no
  "draft" in any case, with its effective date, "Last updated" date and app version filled in. The
  site's build refuses to publish it otherwise.
- Every release changes the policy's "App version" to the new `MARKETING_VERSION`, and so its
  "Last updated" date too, in the release pull request.
- Before tagging, run the publishing build on the release commit, without `--preview`:
  `(cd site && npm ci --ignore-scripts) && scripts/check-site.sh`. The tag's run is the same
  build, so a failure here would otherwise first show after the tag exists.
- The user manual is ready: `scripts/check-manual.sh --release` passes on the release branch
  (seconds, no build). Besides the checks every pull request runs, it fails while a gate in
  `manual/gates.json` is still pending, a topic listed in `manual/manual.json` has no file, a
  picture isn't captured for this version, or the app's manual file
  (`App/NopeUIResources/Manual/`) is missing. Fix each item it lists, in a pull request,
  before the release pull request's last push.
- The entry sweep has passed (`docs/TESTING.md`, "Entry sweep"): `scripts/sdk_metadata_keys.py`
  finds no new name in the newest installed SDK, and every entry the devices' files hold is placed.
- The tag is `vMAJOR.MINOR.PATCH`. Pushing it also republishes the website.
- The App Store screenshots are captured from the release commit, after it is final and before
  the version is submitted for review, so they show the screens that ship: on the Simulator, as
  `docs/store/STORE-PAGE-PLAN.md` (sections 3 to 7) describes, into `store/screenshots/en-US/`
  (its README), checked by `scripts/check-store.sh`. From 1.2.0 on, every release has iPhone Duo
  pictures as well as iPhone, iPad and Apple Watch ones. Screenshots taken from an earlier commit
  aren't used for the release.
- Steps 1 to 3 of "The app build" below (the bundle identifier, the App Store record and its ID,
  the build number) are done before the release pull request's last push, since steps 2 and 3
  change files that need a pull request.

- In the release pull request's last push before merging, set the dates that must be the merge
  day: `CHANGELOG.md`'s release heading (`## [X.Y.Z] - YYYY-MM-DD`), and the "Last updated" dates
  of `site/content/support.json` and `site/content/accessibility.json` (and the policy's), in UTC
  (see "What can stop a publication" below). For 1.0.0 these were left at their earlier dates on
  the integration branch on purpose, for this step.
- In the same last push, after setting the release heading's date, set the copyright year:
  `scripts/set-copyright-year.sh`. It takes the year from that date and writes it to `NOTICE`, the
  app's bundled copy `App/NopeUIResources/NOTICE.txt`, `store/metadata/en-US/copyright.txt`
  and `README.md`: "2026" while the release's year is 2026, then "2026-2027" in the notices and
  "2026–2027" in the others (issue #209). Commit the four files with the push.
  `scripts/check-repo.sh` fails while any of them ends in another year than the release's.
- In the same last push, record the manual's released identifiers: run
  `scripts/build-manual.py --record-released`. It runs the release check first and changes
  nothing if that fails ("not recorded: the release check failed"); if it passes, it adds every
  topic id and heading anchor of the manual to `manual/released-ids.txt` and prints how many.
  Commit that file with the push. From then on `scripts/check-manual.sh` fails if a released
  heading disappears, or a released topic disappears without being listed under `"removed"` in
  `manual/manual.json` with its replacement.

- Before that push, the maintainer has read every string that waits for the Honesty review
  (`scripts/check-honesty-review.sh --list`), and each comment records the approval and its date
  ("Approved by the maintainer, 2026-12-21."). `NOPE_RELEASE_CHECK=1 scripts/check-honesty-review.sh`
  must pass: the release's pull request fails while a string in `Honesty.xcstrings` still waits.

## The release's test runs

Each test runs once on the release's final commit (docs/TESTING.md, "Run every test locally before
CI" and "The Mac proof and the smoke tests"):

1. While the release is built, each branch runs only what it can affect:
   `scripts/run-all-tests.sh --affected <integration branch>`.
2. When everything is merged into the integration branch, install a test build of its last commit on
   an iPhone and finish the release's on-device checks (docs/TESTING.md) before the full run starts
   (the maintainer's decision of 2026-12-25, from 1.3.0 on). A check that fails is fixed on a
   branch, with the tests the fix affects, merged, and done again on a new test build. The security
   audit's checks that need the release's own archive (`docs/SECURITY_AUDIT.md`) stay after the
   full run. A hot release follows its own steps, below.
3. When the on-device checks have passed and the last commit is pushed, run the
   full UI suite on your Mac, with the proof, in a clean checkout of that commit:

   ```sh
   gh auth status                            # signed in as a login in .github/owner-mac-proof-allowed.txt
   scripts/owner-mac-ui-proof.sh --dry-run
   scripts/owner-mac-ui-proof.sh             # several hours; posts "ui-tests (owner Mac)" only when all passed
   ```

   Also run `scripts/run-all-tests.sh --only repo-checks`, `--only unit-tests` and `--only docs`
   (and `--site` when the site changed) on the same commit. A failure is fixed on a branch, merged,
   and the proof is made again on the new commit.
4. Run the release's iOS 26 check on the same commit (issue #287): the unit tests and the
   first iPhone shard on an iOS 26 Simulator, and the watch tests on watchOS 26:

   ```sh
   scripts/run-all-tests.sh --only unit-tests-ios26
   scripts/run-all-tests.sh --only ui-tests-ios26
   scripts/run-all-tests.sh --only ui-tests-watch-watchos26
   ```

   Record the date, commit, Simulators and results in docs/TESTING.md, under a heading named for
   the release (as "The iOS 26.5 run of 1.1.0"), and file an issue in the release's milestone for
   each failure. The fallbacks this run reaches are listed in docs/TESTING.md, "The iOS 27 APIs
   and their iOS 26 fallbacks".
5. Open the release pull request from that commit. Its CI run skips the UI shards and the watch
   tests, runs the smoke tests and everything else, and the squash merge's run on `main` reuses the
   same proof. A later push that changes only documents or workflows keeps it. After a push that
   changes the app or its tests, GitHub runs the closest tests (docs/TESTING.md, "A fix of the app
   after the full run"), and `main`'s run after the merge runs every UI test.

## Before submitting

A release can merge on fewer UI tests than the whole suite, so the run on `main` after the merge has to
pass before the version is submitted for review, whatever the way it is uploaded:

```sh
git fetch origin main
python3 -I scripts/main_passed.py v1.3.0    # the release's tag or commit
```

It names the run that passed, or says "Don't submit this version" and why. A failure is fixed in a new
pull request, with a new build.

A hot release is the exception: it may be submitted before that run ends, and the run must pass before
the next normal release ("A hot release", below).

## A hot release

A small, urgent fix can ship with a reduced CI run and a shorter audit (issue #384). It is your
choice for one pull request, never the default.

**What qualifies.** `scripts/hot_release.py` decides, and refuses anything else:

- a later patch version of the version on `main` (1.2.0 to 1.2.1), with nothing else changed in
  `Config/Base.xcconfig` but the build number;
- only paths that `scripts/hot-release-rules.txt` allows: most of the interface, the watch app's
  views, tests, the manual, documents, the site and store text. Capture, development, signing,
  metadata, file writing, permissions, entitlements, privacy and format settings, Honesty wording,
  dependencies, `security/`, workflows and scripts are not allowed;
- a change that can't affect every screen. A shared view, or any interface text in a String
  Catalog, runs the whole suite (`scripts/affected-tests-rules.txt`), so it takes the full path.

**Steps.**

1. Branch from `main`, make the fix with its tests, and set the version, the build number and the
   `CHANGELOG.md` entry ("Before a release", above). See what would run:

   ```sh
   python3 -I scripts/hot_release.py decide origin/main HEAD
   ```

   `hot=false` comes with the reason in `why=`.
2. Open the pull request to `main` and add the label `hot-release`. Adding a label doesn't start a
   run: push a commit, or re-run all jobs of the `build` workflow, which reads the labels again. The
   scope job's summary says whether the run is hot and what it skips. Removing the label and
   re-running gives the full run.
3. Do the audit's checks that need no device, on the archive (`docs/SECURITY_AUDIT.md`, "How to use
   this page"), and the manual accessibility pass on the screens the fix changes. The device
   checks' results carry over from the last full release.
4. Merge, then archive, upload and submit as for any release. Each step that reaches users is
   yours.
5. The push to `main` runs the full UI suite on the merged commit, less the tests that already passed
   on the same app and tests (docs/TESTING.md, "Draft pull requests and tests that already passed"). Run the iOS 26 check ("The
   release's test runs", step 4) on it too. Both must pass before the next normal release; fix a
   failure forward, in a new pull request.

## When the GitHub UI runners are failing: a proof from the owner's Mac

If GitHub's macOS runners keep failing the UI shards for reasons outside the tests, a passing run
of the same UI suite on your Mac can stand in for the `ui-tests`, `ui-tests-ipad` and
`ui-tests-watch` checks of the release pull request, after the shards ran. The ruleset doesn't
change, and `repo-checks`, `unit-tests` and `docs` still have to
pass on GitHub. In a clean checkout of the pull request's head commit, pushed, with Xcode 27.2:

```sh
gh auth status                            # signed in as a login in .github/owner-mac-proof-allowed.txt
scripts/owner-mac-ui-proof.sh --dry-run
scripts/owner-mac-ui-proof.sh             # several hours; posts "ui-tests (owner Mac)" only when all passed
```

Then re-run each failed UI check's job with "Re-run job". The proof counts only for the commit it
was posted on and only while that commit's UI test inputs match; any push of a new commit needs
the GitHub shards or a new proof. Details, and how to withdraw a proof, are in `docs/TESTING.md`,
"When the GitHub UI runners are failing: a proof from the owner's Mac".

## The app build

The App Store build is made from the release commit: by the `testflight` workflow ("TestFlight
from CI" below), or on your Mac with Xcode as described here, the fallback. No step needs a coding
agent.

**1.1.0 is built and uploaded from your Mac, with steps 4 to 6 below.** The `testflight` and
`store page` workflows are added in 1.1.0 and aren't on `main` yet (`main` has `build.yml`,
`pages.yml` and `repo-checks.yml`). GitHub runs a workflow by hand ("Run workflow") only when it
is on the default branch, so neither can run before the 1.1.0 release pull request merges, and
neither has had its first run (one-time setup, step 3, below). The workflows are first used after
1.1.0.

**Do steps 1 to 3 before the release pull request's last push.** Step 2 sets
`AboutScreen.appStoreID` and step 3 can raise `CURRENT_PROJECT_VERSION`; each is a change to a
file, so each needs a pull request. Done after the release pull request merges, the release
either ships without the Rate and Review row or needs another pull request and CI run. Make the
App Store record (step 2) as soon as the release is planned; it needs no build. The `testflight`
workflow sets the build number by itself, so with it step 3 is only a check that
`MARKETING_VERSION` is right.

1. **Bundle identifier.** The App Store app is `com.photivra.nope`. It can't be changed after the
   first upload. `App/NopeUI/Configs/Brand.xcconfig` (included by `Config/Base.xcconfig`) keeps
   `com.photivra.nope.dev` for development builds, so a development build and the App Store app
   are separate apps with separate settings on a device.
   For the release build, add this line to your untracked `Config/Local.xcconfig`, beside
   `DEVELOPMENT_TEAM`:

   ```
   NOPE_BUNDLE_IDENTIFIER = com.photivra.nope
   ```

   The extensions, the Apple Watch app and the App Group follow it
   (`com.photivra.nope.capture`, `.controls`, `.watchkitapp` and `group.com.photivra.nope`), and
   Xcode's automatic signing registers them the first time. Never commit `Local.xcconfig`. Remove
   the line again for development builds.
2. **App Store record and App Store ID.** In App Store Connect, create the app with the bundle
   identifier `com.photivra.nope` (Apps, "+", New App). Its Apple ID (App Information, a number)
   is the App Store ID. Set `AboutScreen.appStoreID` in `App/NopeUI/AboutScreen.swift` to that
   number, in quotes, in a pull request, and run `scripts/check-app-store-id.sh`: it must print
   "app store id set". Without it the About screen has no Rate or Review row.
3. **Version and build number.** `MARKETING_VERSION` in `Config/Base.xcconfig` is the release
   version and matches the `CHANGELOG.md` entry (`scripts/check-repo.sh` checks this).
   `CURRENT_PROJECT_VERSION` is the build number: raise it by one, in a pull request, before every
   upload after the first one, since App Store Connect refuses a build number it already has for
   that version.
4. **Archive.** In Terminal, from a tree with no uncommitted changes (`git status` lists
   nothing), so the archive records the commit it was built from (issue #203):

   ```sh
   scripts/source-commit.sh
   xcodebuild archive -project App/NopeCamera.xcodeproj -scheme NopeApp -configuration Release \
     -destination 'generic/platform=iOS' -archivePath build/nope.xcarchive -allowProvisioningUpdates \
     -xcconfig Config/BuildPaths.xcconfig $(scripts/source-commit.sh)
   ```

   The first line prints the two settings the second passes: `NOPE_SOURCE_COMMIT`, the commit,
   and `NOPE_SOURCE_MODIFIED`, which must say `NO`. They go into the Info.plist of the app, the
   Lock Screen camera, the controls and the watch app, and About shows the commit. Product ›
   Archive in Xcode records no commit (no build phase runs `git`), so its archive fails the
   check in step 5 and isn't used for a release.

   `-xcconfig Config/BuildPaths.xcconfig` keeps the Mac's folder paths out of the binaries
   (issue #311): without it, the app and the Lock Screen camera hold the path of swift-crypto's
   sources in your home folder, user name included, and step 5 fails. Settings in
   `Config/Base.xcconfig` don't reach the SwiftPM packages; settings given on the command line,
   an `-xcconfig` file included, do.

5. **Check the archive.** The bundle identifier and versions, the launch screen, the App Store
   ID, the source commit in every bundle (issue #203), every embedded framework (issue #165) and
   the frameworks every binary links (issue #216):

   ```sh
   plutil -p build/nope.xcarchive/Products/Applications/nope.app/Info.plist \
     | grep -E 'CFBundleIdentifier|CFBundleShortVersionString|CFBundleVersion'
   scripts/check-launch-screen.sh build/nope.xcarchive/Products/Applications/nope.app
   scripts/check-app-store-id.sh
   xcrun dsymutil build/nope.xcarchive/Products/Applications/nope.app/Frameworks/C2PAC.framework/C2PAC \
     -o build/nope.xcarchive/dSYMs/C2PAC.framework.dSYM
   scripts/check-archive.sh build/nope.xcarchive --commit "$(git rev-parse HEAD)"
   ```

   The first command shows `com.photivra.nope`, the release version and the build number.
   `scripts/check-archive.sh` fails unless every bundle (the app, both extensions and the watch
   app) records the same commit, 40 lowercase hexadecimal characters, from a tree with no
   uncommitted changes, and that commit is the one given with `--commit`: for a release, the
   commit the release tag points to. It also fails unless every embedded framework's
   `MinimumOSVersion` equals the one of the bundle that embeds it, and each has a dSYM with
   matching UUIDs, and when any binary in the archive (each bundle's executable, each embedded
   framework and dylib) links Core ML, Vision, Natural Language, Speech, Sound Analysis, Create
   ML or Foundation Models (`otool -L`), so AGENTS.md's rule against AI and machine-learning
   frameworks is checked on what ships, not only on the source (`scripts/check-no-ai.sh`). It
   fails when any of those binaries holds a path in `/Users/` or in your home folder (issue
   #311), and when a bundle's or framework's `PrivacyInfo.xcprivacy` misses a required-reason
   API category its binary uses, declares one it doesn't use, or gives a reason that isn't on
   Apple's list for the category (issue #314; `docs/SECURITY_AUDIT.md`, check 6). It also fails
   when a resource bundle names an executable, which App Store Connect refuses (error 90535). App Store
   Connect refuses an export when a framework's `MinimumOSVersion` differs from the app's: the
   1.0.0 archive's `C2PAC.framework` said 15.0 and the app 26.0, and the value was set by hand
   in that archive. Never edit an archive by hand to pass this check; rebuild the library
   instead (c2pa-swift-offline's `docs/BUILDING.md` and `docs/RELEASING.md`).

   **The C2PA framework's dSYM.** The `C2PAC.framework` Xcode embeds holds no code: the C2PA
   library is a static library linked into the app, and the embedded framework's binary is an
   empty dynamic library with no symbols and no debug information (checked on the 1.0.0 archive
   with `nm` and `dwarfdump`; the app's own dSYM has the library's symbols). The upload still
   warns when no dSYM has its UUID, so the `dsymutil` line above makes one with the matching UUID
   (it warns "no debug symbols", which is expected). `scripts/archive-app.sh` does the same in
   CI. Then run the security audit's checks on this archive (`docs/SECURITY_AUDIT.md`).
6. **Upload.** In Xcode's Organizer (Window › Organizer), select the archive, then Distribute App,
   App Store Connect, Upload. The build appears in App Store Connect, under TestFlight, after
   processing. Submitting it for review is a separate step, and yours (AGENTS.md, rule 5).

## TestFlight from CI

The `testflight` workflow (`.github/workflows/testflight.yml`, issue #160) archives any branch or
tag and uploads it to App Store Connect for TestFlight, so a release build or a pre-release build
needs no Mac. Xcode's Organizer (steps 4 to 6 above) stays the fallback. It reaches `main` with
1.1.0, and 1.1.0 itself is uploaded from the Mac ("The app build", above).

**How it runs.** Actions, `testflight`, "Run workflow", from `main`, with the branch or tag to
build (for example `v1.1.0`, `main` or `int-1.1.0`). Two jobs:

1. `archive`, with no secrets: checks out that ref, builds the C2PA library from source as
   `build.yml` does, archives `NopeApp` in Release with `NOPE_BUNDLE_IDENTIFIER = com.photivra.nope`
   and signing off (`scripts/archive-app.sh`, which refuses a tree with uncommitted changes and
   records the commit), and runs the checks of step 5 on the archive. The
   run's summary shows the ref, the commit, the build number and the archive's SHA-256.
2. `upload`, in the `app-store` environment: waits for your approval. **Approve it only if the
   summary's ref and commit are the ones you meant to build.** It checks out `main` only, checks
   the archive's SHA-256, writes the key to a private file in the runner's temporary folder, signs
   and exports with cloud-managed signing, uploads (`scripts/export-and-upload.sh`), and removes
   the key file whether the upload passed or failed.

The build then appears in App Store Connect, under TestFlight, after processing. Adding testers,
the release notes, submitting for review and releasing stay yours (AGENTS.md, rule 5). A run of
an integration branch gives an internal TestFlight build, in place of installing a build on a
phone with `devicectl`. Debug builds for research steps still need the Mac.

**Build numbers.** The workflow sets `CFBundleVersion` to the run number plus
`BUILD_NUMBER_OFFSET` (100, in the workflow). The last build uploaded by hand was 6 (1.0.0), so
every CI build is above it and each run's number is new. `CURRENT_PROJECT_VERSION` in
`Config/Base.xcconfig` is then only the number for builds made by hand: before a build by hand,
set it above the newest uploaded build, which App Store Connect lists under TestFlight.

**One-time setup (yours; nothing here can be done by an agent):**

1. **The API key.** In App Store Connect, Users and Access, Integrations, Team Keys, "Generate
   API Key" (Account Holder or Admin only; a team key's access can't be changed afterward).
   Name it for this workflow. Its role: Apple's role table gives full access to uploading builds
   and creating cloud-managed distribution certificates to Account Holder and Admin, and gives
   them to App Manager only as separately granted permissions
   (https://developer.apple.com/help/account/access/roles/). Choose App Manager if the key form
   offers both permissions for a team key; otherwise Admin. The store page (below) needs App
   Manager or higher. Download the `.p8` file (it can be downloaded only once), and note the key
   ID and the issuer ID shown on the same page. Keep the file outside the repository, for example
   in `~/.appstoreconnect/private_keys/`.
2. **The environment.** Create it, with its reviewers and branch rule, before either workflow
   runs for the first time: GitHub creates an environment that a job names and that doesn't
   exist yet, with no protection rules, so a first run before this step would not wait for your
   approval. Repository settings, Environments, "New environment", `app-store`:
   - Required reviewers: yourself. Turn on "Prevent self-review" only if another maintainer can
     approve.
   - Deployment branches and tags: "Selected branches and tags", with the one rule `main`.
   - Environment secrets (not repository secrets, so no other workflow or job can read them):
     `ASC_KEY_ID` (the key ID), `ASC_ISSUER_ID` (the issuer ID), `ASC_KEY_P8` (the whole text of
     the `.p8` file, including its BEGIN and END lines) and `ASC_TEAM_ID` (your team ID, from the
     developer account's Membership page). Nothing in the repository holds any of these.
3. **The first run (R13 in the 1.1.0 plan; device check 26).** Not before issue #165 has landed:
   until the C2PA library is rebuilt with a 26.0 minimum, published as a new C2PA library release
   and pinned in `Package.swift`, the archive's `C2PAC.framework` says 15.0, so
   `scripts/check-archive.sh` fails the archive job and nothing reaches the upload. The
   check stays as it is; the library is what changes. In order: steps 1 and 2 above, #165 merged
   to `main`, then this run. Once the workflow is on `main` and #165 is in,
   run it with a branch that changes no app code, approve the upload, and record in this section:
   whether the unsigned archive was signed and exported for the app, both extensions and the
   watch app; the role the key needed; and any warning. If an unsigned archive can't be exported,
   the archive job must sign too: then it also runs in the `app-store` environment, and the
   environment's branch rule is widened to `main`, `int-*` and `release-*` (plan, section 3.35).

**If a run fails.** The archive job's logs show the build and the checks; nothing was uploaded.
"archive: the tree has uncommitted changes" means a step before the archive left a file in the
checkout that git doesn't ignore; the lines after the message name it. The fix is a line
in `.gitignore` (as for `build/`), in a pull request, never a weaker check. The upload job
checks the archive again with the `scripts/check-archive.sh` of `main`: once `main` has issue
#203, an archive of a branch or tag from before it (one whose bundles record no commit) is
refused there, so an older version is built from a branch that has the change.
In the upload job, an SHA-256 mismatch means the artifact isn't the archive the first job made:
don't retry, run the workflow again. A signing or upload error is reported by `xcodebuild`; the
Organizer route above still works with the same archive (download the `nope-xcarchive` artifact
from the run).

## The store page from CI

The `store page` workflow (`.github/workflows/store-page.yml`, issue #161) compares and publishes
the store text in `store/metadata/en-US/` and the pictures in `store/screenshots/en-US/` with the
same key, in the same `app-store` environment, so every run waits for your approval. It reads
`main` only. The tool is `Tools/StorePage` (its README has the details). It reaches `main` with
1.1.0, so for 1.1.0 the text of `store/metadata/en-US/` and the pictures of
`store/screenshots/en-US/` are entered in App Store Connect by hand.

- **Compare** (the default) prints, field by field, how the repository's text differs from the
  version in App Store Connect, and for each row of screenshots or previews which files differ
  (by name and SHA-256). It changes nothing. Run it before every publish.
- **Publish** writes the name, subtitle, promotional text, description, keywords, URLs and
  copyright that differ, and replaces each screenshot or preview row that differs. It refuses a
  version that can't be edited, uploads and checks every new picture before it removes any, and
  leaves alone a row the repository has no folder for.
- **The description's last line, by hand.** App Store Connect's description ends with one line
  that isn't in `store/metadata/en-US/description.txt`, because the website shows that file word
  for word and has no screenshots (`docs/store/README.md`, "Description, store only"). A publish,
  or a paste of the file by hand, leaves it out, so after either, add it as the description's
  last line and check it is there before submitting:

  ```text
  The camera screenshots show the app with a photo taken by the developer in place of the live camera picture.
  ```

  A compare then shows the description as different by that one line, which is expected.
- **Reference** prints App Store Connect's placement groups and the pixel sizes each accepts.

**Not yet proven.** No run has reached App Store Connect yet: compare, publish and reference are
built against Apple's documentation and tested only with fixtures written from it. Treat publish
as unproven until the first real runs (reference, then compare, then publish of a version being
prepared; device check 26) have worked and are recorded here.

The version must already exist in App Store Connect (App Store, "+" next to iOS App); the tool
never creates one. **What stays by hand, in App Store Connect:** creating the version, App
Privacy, the age rating, pricing and availability, the build selected for the version, the App
Review notes, submitting for review, and releasing. A field without a file in
`store/metadata/en-US/` (today the three URL files) is left as App Store Connect has it.
`scripts/check-store.sh` checks the text's limits and the pictures' sizes on every pull request.

### What's New, by hand

The tool doesn't publish the version's What's New text, so paste it into App Store Connect
(the version's "What's New in This Version") before submitting.

**For 1.3.0 (approved by the maintainer on 2027-01-01, its line on Camera Body Look on 2027-01-02).**
Written from the change log, for someone coming from 1.2.0. Use it as written. Before pasting, check
each line against the release build, and take out any line whose check fails.

```text
• Video: record in ProRes RAW, Apple Log, ProRes or HEVC, where your device and lens allow it. The format line names what you record, and HEVC and standard ProRes are marked Processed.
• Camera Body Look: brushed metal, a textured body and metal buttons on the camera screen, in your theme's colors. If you updated, it is off. To turn it on, tap Q, then Appearance, then Camera Body Look.
• Time-lapse, slow motion, pause and resume, a self-timer, timecode and a sound level meter for video.
• Save videos and photos to an external drive, where your device supports it.
• With Sign Each File on, videos are signed too. Details in Each File decides what photos and videos hold.
• Picture Styles are now called LUTs. They also work on video in the formats marked Processed. Your styles, presets and shortcuts are kept.
• Manual Controls are easier to read: larger values in one row, and a control you set by hand is filled and bold. Choose which controls show.
• Overlay Opacity: choose how solid the backgrounds over the picture are. They start at 90%, darker than before in some themes.
• Hiding the controls now hides the grid, the level, focus peaking, zebras and false color too. To keep them, turn on Keep Guides and Exposure Aids in All Photo Settings.
• New tools on the picture: a waveform, a vectorscope, frame guides, and colors for focus peaking.
• Set the white balance from a gray card, and the aperture on a lens that can change it.
• Optical Stabilization for photos, off by default, where the lens has it.
• Copyright Line: one line of your own text in each file, off by default.
• HEIF and JPEG copies always have the RAW's size. Copy Size is gone.
• Settings are grouped anew, and every screen is dark unless you choose a theme with dark text.
• Video from the Apple Watch, Siri, Shortcuts and the Lock Screen camera.
• Fixed: on a lens without RAW, JPEG without HEIF now saves a JPEG.
• Fixed: Whole Frame metering holds after a tap on the picture.
• Fixed: on a sideways iPhone, Settings, menus and explanations open the way you hold it.
```

**For 1.2.0 (approved by the maintainer on 2026-12-23).** Written from the change log, for someone
coming from 1.1.0. Use it as written. Before pasting, check each line against the release build, and
take out any line whose check fails. Five lines rest on a check on an iPhone: a HEIF copy from the
camera is 10-bit, a RAW editor opens a RAW file with its picture style, each file is its own photo in
Photos, a dragged histogram stays where it is left, and the Light Meter opens from Siri and from its
control.

```text
• Picture Styles: import your own .cube color looks and swipe on the camera to change them. They apply to the HEIF and JPEG copies, and the RAW data is never changed. The app comes with none.
• Picture Style in RAW Files, off by default: the RAW file also holds the style as settings that RAW editors that read Adobe settings can use or turn off.
• HEIF and JPEG copies now have no tone curve, so they look flatter and are ready for editing. The Look setting is gone.
• HEIF and JPEG copies are always saved at maximum quality, and HEIF copies are always 10-bit, so files can be larger than before.
• New installs save RAW and a HEIF copy. If you are updating, your formats stay as they were.
• Each file is now its own photo in Photos: with RAW and HEIF on, every shot adds two. To keep a copy and the RAW as one photo, choose HEIF or JPEG under Paired with RAW in Formats.
• Lens Correction Instructions has its own switch, off by default. Turn it on in Details in Each Photo if you want RAW editors to correct darker corners.
• Turning off Remove All Optional Details no longer turns details on by itself.
• Light Meter: a new layout fits on one iPhone screen. Calibration matches the reading to a meter you trust, and Calculate can work out the ISO for another camera.
• Open the Light Meter with Siri, Shortcuts, Control Center, the Lock Screen or the Action button. Siri and Shortcuts can also open Help and Quick Start.
• Move the histogram, the false-color legend and the camera readout by dragging them. The histogram also shows in full auto.
• Seven very dark themes, shorter theme names, and one row for each color in Appearance.
• Interval starts from the series you used last.
• Dim After can be up to 1 hour, and the camera stays live until the screen dims.
• Distortion Correction, off by default, for lenses that can't save RAW, where the device allows it.
• The hint to hold the camera steady can be closed, and a switch hides "No RAW" on lens buttons.
• On an iPad with two front camera views, the camera uses the wider one.
• Last Photo is empty after you leave the app. Your photos stay in Photos.
• Fixed: a photo taken right after the camera opens no longer gets a location reading older than 60 seconds.
• Fixed: Spot metering can be chosen in the Light Meter, the camera readout shows on iPhones where it was missing, and deleting a preset waits for your answer.
```

Held back, with the check that lets each one in:

- "Red Viewfinder shows lights of every color": device check 8, which also sets the red table's values.
- A line for Whole Frame metering (#307): its fix, after device check D5.

**For 1.1.0:**

It is the list below
(`docs/design/marketing-1.1.md`, 4.7, and `docs/plans/1.1.0-final.md`, section 12): each line is
there because its item shipped and automated tests cover what the line states. The list is written
for someone coming from 1.0.0, so it describes what 1.1.0 has, not the steps between its builds.
Before pasting, run the "Verify on TestFlight" lists in `docs/plans/notes-1.1/K.md` and
`docs/plans/notes-1.1/MN.md` on the TestFlight build, and take out any line whose check fails there.
The lines held back, and the check or the group that would let each one in, are in the same notes;
add a held line only when its check is recorded in `docs/TESTING.md` or its group is merged and
tested. No line says "faster", and there is no "bug fixes and improvements" line.

```text
• Share a copy without its optional details from the Last Photo viewer. Choose how in Settings › Privacy › When Sharing.
• A new photo shows at once as saving, and is marked saved only when the save is confirmed.
• You can take the next photo while the last one is still saving.
• Last Photo: a clearer layout on iPhone and iPad, with the photo's facts in one place and its actions together.
• Shooting modes: Timer and Burst show a card like the other modes, where you choose the delay and the speed. Every running card has the same layout and the same Stop button.
• Settings: every choice row shows its value in the same place.
• Quality and size menus list the highest first.
• Shutter Sound, in Settings › Camera, is on unless you turn it off. Turned off, the app asks iOS to take each photo silently.
• Manual Tools, formerly Pro Tools: the exposure mode, metering, locks and live aids, one tap from the Manual row, with Set All Controls to Auto.
• Manual Controls always start with every control on Auto.
• Manual: the readout tiles keep their widths while the values change with the light.
• Quick Start, the short guide, ends with a page that opens Help.
• Appearance: nine color themes, or your own two colors, from the last tile in Q.
• Apple Watch: update the iPhone app and the watch app together. The remote shutter works only when both are on 1.1.0, because the way they talk to each other changed.
• Apple Watch: one clear status at a time, and tidier rows on the remote.
• Apple Watch: when only some photos of a bracket were saved, the watch says how many.
• Siri and Shortcuts name the app in full.
• When you leave the app, its picture in the app switcher is covered.
• A name the app gives a shared copy has no date unless the file holds one.
• Shooting Modes: choose which modes show in the camera's row.
• Astro moved into Interval: tap Interval in the row above the shutter, tap it again, and turn on Astro where the device offers it. The mode button says Astro while it's on.
• Slide a finger along the lens buttons or the shooting modes to choose one.
• Level: a two-axis level when the camera points straight up.
• Clean view hides the status bar. Night Mode shows the app's own red time and battery.
• The Honesty screen lists three more limits: copies outside the app, backups to a computer, and updates to the app.
• Send Feedback and Report a Problem on the About screen. They open Mail or the browser only when you tap them.
• The app icon's letter is centered.
```

### Custom product pages, by hand

Two custom product pages, "Privacy first" and "Signing first", hold their promotional text and
assigned keywords in `store/custom-pages/` (its README; `docs/design/marketing-1.1.md`, section
11). The `store page` workflow doesn't publish them; you create and submit them in App Store
Connect, after the release:

1. Wait until 1.1.0 is the version on the App Store: the pages' pictures show 1.1.0 screens.
2. Compose each page's pictures from the default set's captures (frames P3, S2, S3 and S4 are
   captured with the default set; `docs/store/STORE-PAGE-PLAN.md`, section 8) into
   `store/custom-pages/<page>/screenshots/en-US/<placement group>/`, in a pull request;
   `scripts/check-store.sh` checks their sizes. A page is published only with at least three
   pictures and with its first picture's claim recorded.
3. In App Store Connect, App Store › Custom Product Pages, create "Privacy first" from the default
   page: replace the screenshots for each size with the folder's pictures, in their order; paste
   `privacy-first/en-US/promotional_text.txt`; assign the keywords of
   `privacy-first/en-US/keywords.txt`; leave the deep link empty. Submit it for review.
4. Do the same for "Signing first", from `signing-first/`.
5. Record each page's product page ID in `store/custom-pages/README.md`, in a pull request.

Each submission is yours to approve (AGENTS.md, rule 5); an agent doesn't create or submit a page.

## The website, nope.photivra.com

The site is built from `site/` by `scripts/build-site.py` and published to GitHub Pages by the
`site` workflow (`.github/workflows/pages.yml`). The design is `docs/design/nope-site.md`. The App
Store's privacy policy and support addresses point at it, so it must be live before the app is
submitted for review.

### One-time setup

In this order (`docs/design/nope-site.md`, section 15):

1. **Verify the domain for the organization:** organization settings, Pages, "Add a domain" for
   `photivra.com`, then the TXT record GitHub names. This stops another account from claiming the
   name.
2. **DNS, at your DNS provider:** a `CNAME` record, name `nope`, target `photivra.github.io`, set to
   **DNS only** (not proxied). No wildcard record. If the domain has CAA records, they must allow
   Let's Encrypt.
3. **Repository settings, Pages:** source "GitHub Actions"; custom domain `nope.photivra.com`;
   wait for the DNS check and the certificate (up to 24 hours); then turn on **Enforce HTTPS**.
4. **Repository settings, Environments, `github-pages`, deployment branches and tags:** "Selected
   branches and tags", with the rules `v*` (tag), `main`, `release-*` and `release/*` (branches).
   The workflow allows the same refs: a run by hand from any other branch fails before it builds,
   and the deploy job runs only for a release tag, a run by hand from one of those branches, or
   the January 1 run from `main`.
   A release tag publishes only when its commit is on `main` or on its release branch
   (`release-X.Y.Z` or `release/X.Y.Z` for the tag `vX.Y.Z`). Also add a repository ruleset
   (Rules, Rulesets, branch ruleset for `release-*` and `release/*`, "Restrict creations") so only
   the maintainer can create release branches, since anyone with write access could otherwise
   create one and run the workflow from it.
5. **Repository settings, Code security:** the dependency graph and Dependabot alerts on, so the
   `site dependency review` job and the monthly grouped updates for `site/` work.
6. **The redirect domains, `nopecamera.com` and `nopecamera.org`, at your DNS provider.** Each
   sends every address to the site with a permanent (301) redirect that keeps the path:
   `https://nopecamera.com/privacy/` goes to `https://nope.photivra.com/privacy/`.
   `nope.photivra.com` stays the site's one address: it is the custom domain in GitHub Pages, the
   canonical address in every page (`site/site.json`, `domain`) and the address in App Store
   Connect, and its `CNAME` record of step 2 stays **DNS only**. Neither redirect domain is added
   to GitHub Pages. For each of the two domains:
   1. **Placeholder records, proxied:** an `A` record for the domain itself (name `@`) with the
      address `192.0.2.1`, and the same for `www`, both set to **proxied**. The address is a
      documentation address (RFC 5737) that is never reached: with the record proxied, your DNS
      provider answers the request and sends the redirect. No other records are needed for the
      redirect.
   2. **A redirect rule** for requests to the domain and to its `www` name: status 301, target
      `https://nope.photivra.com` followed by the request's path, so the path is kept. Let it match
      `http` and `https` requests alike; the target is always `https`.
   3. **Check it:** `curl -sI https://nopecamera.com/privacy/` answers `301` with
      `location: https://nope.photivra.com/privacy/`. Check `http://` and the `www` name too, and
      the same for `nopecamera.org`. `curl -sI https://nope.photivra.com/` still answers from
      GitHub Pages (`server: GitHub.com`), not through the provider's proxy.

### Publishing

- **First publication, before the app is submitted:** first, the claim table's device checks and
  the human review of `store/metadata/en-US/description.txt` (`docs/store/README.md`, "Claims and
  what they depend on") are done; any sentence whose check isn't done is removed from
  `description.txt` before publishing, since the landing page prints it word for word. Then fill
  the policy (above), and run Actions, the `site` workflow, "Run workflow" on the release branch
  (`release-X.Y.Z`; a run by hand publishes only from `main`, `release-*` or `release/*`). The landing page shows "Not on the App
  Store yet". Then open `https://nope.photivra.com/`, `/privacy/`, `/support/` and
  `/accessibility/`; check in the browser's network inspector that every request goes to
  `nope.photivra.com`; read a page with VoiceOver; print the privacy page.
- **In App Store Connect:** privacy policy URL `https://nope.photivra.com/privacy/`, support URL
  `https://nope.photivra.com/support/`, and, if wanted, marketing URL `https://nope.photivra.com/`.
  The accessibility URL `https://nope.photivra.com/accessibility/` only once Accessibility
  Nutrition Labels are declared.
- **Each release:** pushing the tag `vX.Y.Z` rebuilds and republishes the site. Pre-release tags
  don't publish.
- **The developer reference, `/developers/api/`** (from release 1.2.0), is built from the committed
  `docs/api/` files and the two guides, so it is that release's. While a guide's license paragraph is
  still its placeholder (decision 186), the build leaves the paragraph out and says so in its output.
- **Each January 1:** the footer's copyright notice runs from 2026 to the year the site was built
  (UTC): "© 2026" in 2026, "© 2026–2027" from 2027. The holder comes from
  `store/metadata/en-US/copyright.txt`; that file's own last year, like the app's, is the
  release's and is set by `scripts/set-copyright-year.sh` (above), not by this run. A scheduled run of the `site` workflow builds
  `main` at 00:17 UTC on January 1 and publishes it, exactly as a run by hand from `main` does; no
  code change, version bump or approval is needed. It publishes only the live site with new
  years: `scripts/site_release_guard.py` finds the live site's commit (the newest successful
  deployment to `github-pages`, read from the GitHub API), builds it and `main` with the same
  build date, and compares the two builds. If they differ in anything but the copyright years and
  the commit each was built from, the run fails before publishing and lists the pages and files
  that differ. The copyright years must also be right: exactly the build year's in `main`'s
  build, and the same or an earlier form in the live site's. It also fails, saying why, if no
  successful deployment is found, the live commit doesn't build, or the site's tools
  (`site/package.json`, `site/package-lock.json`, `site/.nvmrc`) changed since the live site. Then check that `main` is ready to publish and run the workflow by hand
  from `main` ("Run workflow"), which skips this guard. So after merging a change that alters
  the pages, either publish it by hand or expect January 1 to stop. To try the guard locally:
  `scripts/site_release_guard.py --commit <live commit> --date 2027-01-01`.
  On January 1, check that the run in Actions passed and that the footer shows the new year.
  GitHub may start a scheduled run late on a busy day, and turns off a public repository's
  scheduled workflows after 60 days with no activity in it; if the run didn't happen or failed,
  fix the cause and run the workflow by hand from `main`.
- **Once the app can be downloaded:** download Apple's black U.S. English "Download on the App
  Store" badge (SVG) from Apple's marketing resources, add it unchanged as
  `site/assets/app-store-badge.svg`, list it in `THIRD_PARTY.md` and `TRADEMARKS.md` as Apple's
  artwork, set `appStoreId` and `"available": true` in `site/site.json`, and run the workflow by
  hand. The badge and the App Store link then appear.
- **On photivra.com:** link to the site, and add `Sitemap: https://nope.photivra.com/sitemap.xml`
  to its `robots.txt`.

If the deploy job stops with "The Pages address is …", the custom domain or Enforce HTTPS isn't
set yet (setup step 3). If it stops with "… is not allowed to deploy to github-pages due to
environment protection rules", the ref isn't in the environment's list (setup step 4). If the build
job stops with "A run by hand publishes only from main or a release branch", run it from one.

### What can stop a publication

The build and the checks run before every deploy (`scripts/check-site.sh`, the same on your
computer): an unfinished policy, a "Last updated" date older than the text it dates, a listing
that names an accessibility feature (VoiceOver, Voice Control, text sizes, screen readers and the like) before an iPhone manual pass is recorded in
`store/accessibility-status.json`, a page that
loads anything from another site, a broken link, an accessibility violation, a budget exceeded,
a help page that doesn't match its topic in `manual/` (or a captured manual picture without its
site images: run `node tools/render-images.mjs --manual` in `site/` and commit
`site/assets/help/`), a manual that isn't complete (a publishing run calls
`scripts/check-manual.sh --release --site _site`, which fails while a gate is pending, a planned
topic has no file, a picture isn't captured for this version or the app's file is missing; the
site isn't published until the manual is), a page of `/developers/api/` that doesn't match its file
in `docs/api/` or its guide, or a comment there with Markdown the site's builder doesn't know, or a Lighthouse score under its floor. Each says what to fix. To see the pages locally, before the
policy is final too, run `scripts/preview-site.sh` ("Look at the site before publishing", below).

`--preview` is for looking only: the publishing workflow never uses it. It skips only the policy's
draft markers, and its version and date rules while those markers remain; every other rule runs,
so a pull request shows what the publishing build would refuse.

"Last updated" dates (the policy, `site/content/support.json`, `site/content/accessibility.json`)
are UTC days. The build compares each with the newest change to its text in git, read in UTC; on
`main` that is the UTC day the pull request was merged. A date one day earlier than that is
accepted, so a pull request merged on the UTC day after its date was written still publishes; one
merged later needs its date changed first. So the dates in `site/content/support.json` and
`site/content/accessibility.json` (and the policy's) must be the merge day, UTC, or one day before
it: if not, the publishing build on `main` fails, and so does every later site pull request,
until a pull request rewrites the date. Set them to the merge day in the last push before merging.
A change to the date alone isn't a change of the text, so a pull request that only moves a date
doesn't make it stale; but a pull request that changes a dated text, a release pull request
included, still needs that date set to its merge day (UTC) or the day before.
A date after today (UTC) is refused. The error names
the date to write.

### Look at the site before publishing

One command builds the site and serves it on this Mac:

```sh
scripts/preview-site.sh
```

- It installs the pinned site tools (`npm ci --ignore-scripts` in `site/`) when
  `site/node_modules` is missing or older than `site/package-lock.json`, builds with
  `scripts/build-site.py --preview` into `_site/`, serves that folder on `127.0.0.1` only (port
  8043, or the next free one up to 8052) and opens the browser at the address it prints.
- Press Return to rebuild after an edit, then reload the page. A rebuild that fails says so and
  keeps the last good pages. Ctrl-C stops the server.
- `--release` builds as a publishing run does, without `--preview`, so an unfinished policy stops
  it exactly as it would stop a tag's build. `--no-open` doesn't open the browser; `--port N`
  serves on port N only.
- Nothing is added to the pages: they are the files the build writes. The terminal's first line
  says that this is a local preview and which kind, and the address is `127.0.0.1`. The script
  can't publish: it has no deploy step, runs no `gh` or `git` command that writes, and its server
  listens on the loopback address only.

It runs none of the checks; before a pull request, run `scripts/check-site.sh --preview` ("What can
stop a publication", above).
