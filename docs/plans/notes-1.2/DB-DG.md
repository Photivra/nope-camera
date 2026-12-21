# Group DG of release 1.2.0: the guide (#206, part 5)

Plan: `docs/plans/1.2.0-developer-base.md` on `plan-1.2.0`, section 5.6 with its notes of
2026-12-19 (decisions 209, 212 and 213), DG's row in 6.6, and 5.3, 5.4, 7 and decisions 185 to
189, 209, 212 and 213. Built on branch `db-DG`, from `int-1.2.0` at `7bae997b`. Documentation
only: no code, test or script changed. This note is removed before the release pull request.

## What was written

| File | What |
| --- | --- |
| `docs/BUILDING-YOUR-OWN-CAMERA.md` (new) | The guide, in the plan's order: what you get; adding the package (path form compiled by `Tools/PackageConsumer/`, the address form for after the 1.2.0 tag, the `C2PAC` release asset); the brand and the configuration; **customizing Photivra Nope Camera's configuration, `App/NopeUI/Configs/` file by file** (decision 212), with the three things to know (the pinning tests, the targets that compile the folder, what is not in it); wiring the camera; writing the interface; the extension points of 5.3 that are not retired, each with a sample or a pointer to the app's file; an app's own statements and the repository's checks (5.4); the parts only an app can have; **Photivra Nope Camera's interface as a reference** (decision 213: the static `NopeUI` framework, `NopeUIResources.bundle`, `App/NopeUI/Configs/`, `NopeAppUnitTests` with no host app, the entry files); **the tests, with both commands** (decision 209, question 3 (b)) and the atomic coverage flag as `docs/TESTING.md` gives them, plus the example's build and test commands; versions and what "stable" means. The three example screens are its figures |
| `Sources/NopeCore/NopeCore.docc/BuildingYourOwnCamera.md` (new) | The DocC article beside the guide: the same steps in short, with symbol links. Listed first under Essentials in `NopeCore.md` |
| `Sources/NopeCore/NopeCore.docc/BuildingAnInterface.md` | No longer "for Photivra Nope Camera"; lens controls follow ``CameraModel/lensChangeBlocker``; a section "Read a full interface" names and lists Photivra Nope Camera's set-up as a reference (decision 213). Its compiled example and `BuildingAnInterfaceExampleTests` are unchanged |
| `Sources/NopeCore/NopeCore.docc/NopeCore.md` | The related-documents list names both guides; "replacing `NopeUI`" is gone |
| `App/NopeUI/NopeUI.docc/NopeUI.md` | The overview says `NopeUI` is a static framework of the app, not part of the package, readable as a reference, in place of "it can be replaced" |
| `docs/BUILDING-AN-INTERFACE.md` | Drops replacing `NopeUI` in the package and the sentence that another app can't add to the builder lists but can change its copy; says the package has no interface; `canChangeLens` → `lensChangeBlocker`; steps use plain imports and `Viewfinder(source:background:)`; "The standard camera layout" becomes "Photivra Nope Camera's interface" (a reference, decision 213; how the app hosts it); "Rules that still apply" separates the package's guarantees and the app's own statements from Photivra Nope Camera's own rules |
| `docs/ARCHITECTURE.md` | The layout table gains `App/NopeUI/Configs/`, `Examples/ExampleCamera/` and `Tools/PackageConsumer/`; the configuration section links the guide's walk-through and the example's configuration file |
| `AGENTS.md`, module table only | "App targets" says where they read the configuration and that they use the stable tier with plain imports; a row for the example app |
| `README.md` | A new section, "The package", before "Website" |
| `docs/PACKAGE.md` | Its link to "the guide" points to the new guide (one sentence; not the license paragraph) |
| `docs/design/README.md` | `example-` joins the sets left out of the screen counts (EX's hand-over). Measured: without it `scripts/count-design-screens.py` gives 356 screens and 15.3 MB; with it 353 and 15.2 MB, the README's numbers |
| `llms.txt` | Lines for the guide and this note; the interface guide's line no longer says "replace" |

### The code samples

Every `swift` block in the guide and in the new DocC article is a verbatim run of lines from
`Examples/ExampleCamera/` or `Tools/PackageConsumer/`, both built with plain imports (the example
by its CI job, the consumer by `package-consumer`). Checked with a throwaway script that looks for
each block's lines, in order, in those files: 16 blocks in the guide and 2 in the article, 0
missing. No snippet file was added. The address form of the dependency
(`.package(url: …, from: "1.2.0")`) is written inline, not as a sample, because it can't resolve
before the tag. **Not automated:** nothing in CI fails when a sample drifts from its file. A
check like the script above (a `scripts/` change) is left for whoever owns the repository checks.

## Waiting for decision 186

No license, permission, reuse, GPL-terms or trademark wording was written or changed. Each place
where the plan puts such a statement holds exactly this line:

> License and permissions: to be written; awaiting legal review (decision 186).

| File | Where | What belongs there (from the plan) |
| --- | --- | --- |
| `docs/BUILDING-YOUR-OWN-CAMERA.md` | End of "What you get" | The license terms for an app built on the package, the trademark part (decision 187 (a)), and the note on reusing the Honesty and Help wording (decision 189 (b)) |
| `docs/BUILDING-YOUR-OWN-CAMERA.md` | End of "Photivra Nope Camera's interface as a reference" | Decision 213's "may use how the interface is set up … under the GPL" |
| `docs/BUILDING-AN-INTERFACE.md` | "Photivra Nope Camera's interface", after the reference paragraph | The same, for decision 213 |
| `Sources/NopeCore/NopeCore.docc/BuildingAnInterface.md` | End of "Read a full interface" | The same, for decision 213 |
| `Sources/NopeCore/NopeCore.docc/BuildingYourOwnCamera.md` | End of "Overview" | The license terms, as in the guide |
| `README.md` | End of "The package" | The license paragraph of the README's package section (6.6) |

`docs/PACKAGE.md`'s "License" section already held the same line (group PK) and was not touched.
What was written in their place is only technical fact: the interface's folders are a reference
to read, and they are not part of the stable tier.

## The stable tier: nothing missing

The guide needed nothing outside the stable tier. The one mismatch EX reported is fixed in the
documents: `CameraModel.canChangeLens` is `@_spi(NopeInternals)`, and the guides now use
`CameraModel.lensChangeBlocker` (stable), which is `nil` exactly when `canChangeLens` is true
(`Sources/NopeCore/CameraModel+Lens.swift`). Every other package name in
`docs/BUILDING-AN-INTERFACE.md` was checked against `scripts/package-api-baseline.txt`; the
names not in it are `NopeUI`'s own, in the section about Photivra Nope Camera's interface.

For PK, not changed here (source comments are outside DG): `lensChangeBlocker`'s doc comment links
``canChangeLens``, and `canChangeLens`'s says "An interface disables its lens controls while it is
false"; a reader of the stable API is pointed at a member that isn't promised.

## Left for integration

- `AGENTS.md`, "Human documentation lives in `docs/`", still calls `docs/BUILDING-AN-INTERFACE.md`
  "a plain-English guide to replacing `NopeUI`", and does not list the new guide. DG owns only
  the module table.
- The `example-app` job's brand step fails on `C2PAC.framework`'s bundle identifier (DB-EX.md);
  the guide states it as a known gap.
- The site's developer page and the release notes (group MN).

## Checks run

On this branch's final commit, with no Simulator booted:

| Check | Result |
| --- | --- |
| `scripts/check-repo.sh` (the `llms.txt` links among them) | passed |
| `scripts/check-architecture.sh` | passed |
| `scripts/check-brand.sh` | passed (no name or address in `Sources/` or `Examples/`; the `.docc` catalogs are skipped by design) |
| `scripts/check-package-api.sh` | passed: the stable tier matches the baseline (5,386 items) |
| `scripts/check-manual.sh` | passed: 82 topics |
| `scripts/check-docs.sh <scratch>/dd --write`, then `scripts/check-docs.sh <scratch>/dd` | both passed: no documentation warning in the package or in `App/NopeUI`, 100% coverage, `docs/api/` matches the code (the write changed nothing in it). The new article is in the built `NopeCore.doccarchive` |
| `xcodebuild build -project Examples/ExampleCamera/ExampleCamera.xcodeproj -scheme ExampleCamera -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO` | **BUILD SUCCEEDED** |
| `scripts/count-design-screens.py` with the README's leave-outs | 353 screens, 15.2 MB, as the README says |
| The samples' lines found in the example's and the consumer's files | 18 of 18 |

The derived data used for these was deleted afterwards.
