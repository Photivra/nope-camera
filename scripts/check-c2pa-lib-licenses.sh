#!/usr/bin/env bash
# License review of every Rust crate compiled into the network-free C2PA library.
# Usage: scripts/check-c2pa-lib-licenses.sh <work-dir> [--write]
#   <work-dir>  the folder scripts/build-c2pa-lib.sh used (it holds the prepared c2pa-rs checkout).
# 1. cargo-deny: every crate's license is in c2pa-lib/deny.toml's allow list (GPL-3.0-only
#    compatible), and no network crate is in the graph.
# 2. c2pa-lib/CRATES.md lists every compiled crate with its version and license, and the Rust
#    standard library; the check fails if it is out of date. Pass --write to update it.
# 3. Sources/NopeUI/Resources/C2PA-LIBRARY-LICENSES.txt holds their license texts (--write too).
# 4. Every object in the built libraries belongs to a listed crate or the standard library.
# Run after scripts/build-c2pa-lib.sh. Needs cargo, rustc (rustup) and cargo-deny on PATH.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
# Absolute, because the steps below run inside the c2pa-rs checkout and pass it on.
work="$(cd "${1:?usage: check-c2pa-lib-licenses.sh <work-dir> [--write]}" && pwd)"
mode="${2:-check}"
src="$(cd "$work/c2pa-rs" && pwd)"
# shellcheck source=../c2pa-lib/versions.env
. "$here/c2pa-lib/versions.env"

cd "$src"
cargo deny --manifest-path c2pa_c_ffi/Cargo.toml --config "$here/c2pa-lib/deny.toml" \
  check licenses bans

# 2-4. scripts/third_party_notices.py: the crates compiled into the library (normal dependencies
# for each Apple target, with the build's features, matched by cargo metadata run with the same
# features; a name it can't match fails), CRATES.md with the Rust standard library as its last
# row, the license texts the app ships (Sources/NopeUI/Resources/C2PA-LIBRARY-LICENSES.txt), and
# every object in each built libc2pa_c.a belonging to a listed crate or the standard library.
sysroot=$(rustc --print sysroot)
write=()
[[ "$mode" == "--write" ]] && write=(--write)
if python3 -I "$here/scripts/third_party_notices.py" "$here" --c2pa-work "$work" --rust-sysroot "$sysroot" ${write[@]+"${write[@]}"}; then
  echo "c2pa-lib: licenses ok; CRATES.md and C2PA-LIBRARY-LICENSES.txt match the build"
else
  echo "c2pa-lib: license files are out of date or incomplete; run scripts/check-c2pa-lib-licenses.sh <work-dir> --write after a build"; exit 1
fi
