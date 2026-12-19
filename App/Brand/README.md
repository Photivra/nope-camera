# The app's brand

Everything that names Photivra Nope Camera to the libraries is in this folder (issue #206, part 2;
`docs/plans/1.2.0-developer-base.md`, section 5.2):

- `Brand.swift`: the `NopeBrand` value the app passes to the libraries: the full and short names,
  the names written into each photo and signature, the web and feedback addresses, and the log
  subsystem.
- `Brand.xcconfig`: the bundle identifier and the App Group, which entitlements and Info.plist
  need before any Swift runs. `Config/Base.xcconfig` includes it.

Kept where `TRADEMARKS.md` lists them, not here: the app icon and the wordmark. Not yet moved
here: the Home Screen name (`INFOPLIST_KEY_CFBundleDisplayName` in the Xcode project) and the
controls' kind identifiers (`App/Shared/SharedSettings.swift`).

An app built on the package replaces both files with its own values. `scripts/check-brand.sh`
checks that the libraries in `Sources/` name no app, and, with `--products`, that a built app
holds no Photivra value.
