# The app's brand

Everything that names Photivra Nope Camera to the libraries is in this folder (issue #206, part 2;
`docs/plans/1.2.0-developer-base.md`, section 5.2):

- `Brand.swift`: the `NopeBrand` value the app passes to the libraries: the full and short names,
  the names written into each photo and signature, the web and feedback addresses, and the log
  subsystem.
- `Configuration.swift`: the `NopeConfiguration` value the app passes to its settings and its
  save pipeline: the metadata policy, the factory settings, the factory camera and the items that
  come on when Remove All Optional Details is turned off (issue #206, part 4). Photivra Nope
  Camera's is the package's default.
- `Brand.xcconfig`: the values entitlements and Info.plist need before any Swift runs.
  `Config/Base.xcconfig` includes it.
  - `NOPE_BUNDLE_IDENTIFIER`: the bundle identifier of a development build.
  - `NOPE_APP_GROUP_IDENTIFIER`: the App Group the app and its controls share.
  - `NOPE_DISPLAY_NAME`: the Home Screen name (`CFBundleDisplayName`) of the app and its
    extensions.
  - `NOPE_CONTROL_KIND_PREFIX`: the prefix of the controls' kinds, which the app and the controls
    read from their Info.plists (`NopeControlKindPrefix`). It must not change between releases,
    or a placed control stops working.

Kept where `TRADEMARKS.md` lists them, not here: the app icon and the wordmark.

An app built on the package replaces these files with its own values. `scripts/check-brand.sh`
checks that the libraries in `Sources/` name no app, and, with `--products`, that a built app
holds no Photivra value.
