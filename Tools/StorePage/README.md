# StorePage

A command-line tool that compares and publishes the App Store page of Photivra Nope Camera from
the repository: the text in `store/metadata/<locale>/` and the pictures in
`store/screenshots/<locale>/` (issue #161). The maintainer runs it through the `store page`
workflow (`docs/RELEASING.md`, "The store page from CI"). It is not part of the app: it is its
own Swift package, is never linked into the app, and uses Foundation and CryptoKit only. Its one
networking file is a reviewed exception in `security/allowed-networking.txt`.

```sh
swift test --package-path Tools/StorePage        # recorded responses only; no test calls the API
swift run --package-path Tools/StorePage store-page compare --version 1.1.0 --send both
swift run --package-path Tools/StorePage store-page publish --version 1.1.0 --send text
swift run --package-path Tools/StorePage store-page reference
```

The key is read from the environment only: `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` (the
`.p8` file's text). Run it locally only if you must, and never paste the key into a file in the
repository.

## What it does

- **Token.** An ES256 JSON Web Token per request, valid for 15 minutes (Apple, "Generating tokens
  for API requests").
- **Text.** Reads the app (`filter[bundleId]`), the iOS version with that version string, its
  localization, and the app information's localization. Compare prints each field as `same`,
  `differs` (with both values, or the changed lines of a long field) or `skip` (no file). Publish
  sends one `PATCH` per resource with the fields that differ.
- **Screenshots and previews.** Uses the App Asset Library (Apple, "Migrating to the App Asset
  Library"; the older screenshot sets are deprecated). For each folder it lists the placements of
  that group on the version's localization, in display order. Publish first uploads every new
  file (reserve, upload the parts, commit, wait for processing) and checks that App Store Connect
  matched it to a specification the group accepts; only then does it delete the row's old
  placements, create the new ones and set their order. A file the library already holds under
  the same reference name is reused, not uploaded again. Old assets stay in the library.
- **Refusals.** Publish stops, before writing anything, when the version or the app information
  can't be edited, when the version or the localization doesn't exist (the tool never creates
  either), when a field is over its limit, or when a group isn't one App Store Connect accepts.
  It never submits for review and never touches App Privacy, the age rating or pricing.

## Assumptions to confirm on the first run

Not yet compiled: `swift build` and `swift test --package-path Tools/StorePage` haven't run on a
Mac yet. Both must pass before the first workflow run (they are part of
`scripts/run-all-tests.sh`'s `unit-tests` step).

These follow Apple's documentation but haven't been seen against a real account yet (device
check 26 in the 1.1.0 plan):

- the placement group names for the iPad 13-inch and Apple Watch sets (read them with
  `reference`, then add them to `scripts/check-store.sh` with their sizes);
- that an asset's `referenceName` keeps the full `<file> sha256:<hash>` text;
- the editable states used for publishing (`StorePage.editableVersionStates`,
  `editableAppInfoStates`);
- the fixtures in `Tests/StorePageKitTests/Fixtures`, written in the shape of Apple's examples;
  replace them with recordings from the first compare run.
