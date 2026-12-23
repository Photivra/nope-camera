#!/usr/bin/env bash
# Installs rustup, which installs the Rust toolchain pinned in c2pa-lib/rust-toolchain.toml when
# scripts/build-c2pa-lib.sh first runs (issue #407). The installer is a pinned release, checked
# against its SHA-256 before it runs, as Actions are pinned by commit. No toolchain is installed
# here, and no shell profile is changed. macOS only, as the library's build is.
#
# Usage: scripts/install-rustup.sh
# Prints the directory that holds rustup and cargo, for PATH (CI appends it to $GITHUB_PATH).
#
# Pin (update by a reviewed pull request, with the new checksums): rustup-init 1.29.4 from Rust's own
# archive, https://static.rust-lang.org/rustup/archive/<version>/<host>/rustup-init. The checksums are
# the ones published beside it (rustup-init.sha256), read and compared with the files on 2026-12-23.
set -euo pipefail

version=1.29.4
case "$(uname -s) $(uname -m)" in
  "Darwin arm64")
    host=aarch64-apple-darwin
    sha256=217d1f3386b158fa54c14e234bf59b060abfb955d511e2603e94ace0467796f8 ;;
  "Darwin x86_64")
    host=x86_64-apple-darwin
    sha256=f97e49b1b02ec47930267463c8f1167971e1cef8b664ef98eabb891cdd420d40 ;;
  *) echo "install-rustup: no pinned installer for $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
curl --fail --silent --show-error --location --retry 3 --proto '=https' --tlsv1.2 \
  --output "$work/rustup-init" "https://static.rust-lang.org/rustup/archive/$version/$host/rustup-init"
echo "$sha256  $work/rustup-init" | shasum -a 256 --check --status \
  || { echo "install-rustup: rustup-init $version for $host doesn't match its checksum" >&2; exit 1; }
chmod +x "$work/rustup-init"
"$work/rustup-init" -y --profile minimal --default-toolchain none --no-modify-path >&2
echo "${CARGO_HOME:-$HOME/.cargo}/bin"
