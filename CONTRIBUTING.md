# Contributing

Photivra Nope Camera is open source under the GNU General Public License, version 3 only (GPL-3.0-only; see [`LICENSE`](LICENSE)). The project does not merge code from outside contributors. Issues, ideas, bug reports and security reports are welcome.

## How to contribute

- **Bug reports:** open an issue with the bug report template. Give the app version, the device and OS version, the steps that show the problem, what you expected and what happened.
- **Feature requests and ideas:** open an issue with the feature request template. Describe the problem you want solved; a design is not needed.
- **Security problems:** report them privately as described in [`SECURITY.md`](SECURITY.md), not in a public issue.

## Pull requests and patches

- The project does not accept pull requests or patches from outside contributors. A pull request opened by someone without write access to the repository is closed with a short reply that links to this file. Please open an issue instead.
- Code posted in an issue or a pull request is not copied into the project. A fix is written from the description of the problem, so describe the problem and how to reproduce it; a patch is not needed.

## Forks

The GPL lets anyone fork the code, change it and share it under the terms of GPL-3.0-only (see [`LICENSE`](LICENSE)). The Photivra and Nope Camera names, the app icon, the logo and the wordmark are not covered by the license (see [`TRADEMARKS.md`](TRADEMARKS.md)).

## Languages

Photivra Nope Camera is in English only. Every user-facing string is in a String Catalog (`.xcstrings`), so the interface stays ready for translation. Report unclear or wrong English wording in an issue.

## The maintainer's changes

The design is in issue #1, and the rules every change follows are in [`AGENTS.md`](AGENTS.md). In brief:

- **Evidence:** back every change with documentation, a specification, or a test or measurement.
- **Tests:** ship tests with every change. CI enforces full coverage of non-UI code.
- **Privacy:** keep the app free of network calls, analytics and third-party SDKs.
- **Interface:** use native platform interface elements.

Each change is made on a branch and merged through a pull request against `main`, with every commit signed off (`git commit -s`), merge commits included (`git merge --signoff`). A commit already pushed without a sign-off is signed off by a later signed-off commit that names it on a line `Signs-off-commit: <full SHA>`. Every test runs locally before CI: `scripts/run-all-tests.sh` runs what CI runs ([docs/TESTING.md](docs/TESTING.md), "Run every test locally before CI").
