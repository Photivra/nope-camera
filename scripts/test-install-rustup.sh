#!/usr/bin/env bash
# Tests scripts/install-rustup.sh with stand-ins for uname and curl (issue #407): the installer runs
# only when it matches its checksum, on a host with a pin. Nothing is downloaded or installed.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
mkdir "$work/bin"
printf '#!/usr/bin/env bash\nif [[ $1 == -s ]]; then echo "$FAKE_SYSTEM"; else echo "$FAKE_MACHINE"; fi\n' >"$work/bin/uname"
# The stand-in download: an installer that records its arguments.
cat >"$work/bin/curl" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >"$WORK/curl-args"
[[ -z "${FAKE_CURL_FAILS:-}" ]] || exit 22
while [[ $# -gt 0 ]]; do [[ "$1" == --output ]] && cp "$WORK/installer" "$2"; shift; done
SH
printf '#!/usr/bin/env bash\necho "$*" >"$WORK/installer-args"\necho "installing"\n' >"$work/installer"
chmod +x "$work/bin/"*
installer_sha=$(shasum -a 256 "$work/installer" | cut -d' ' -f1)
# A copy whose pins are the stand-in's checksum, for the cases in which it matches.
sed -E "s/^( *sha256=)[0-9a-f]{64}/\1$installer_sha/" "$here/install-rustup.sh" >"$work/matching.sh"

check() { # check "name" "got" "want"
  if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: got [$2], want [$3]"; failures=$((failures + 1)); fi
}
run() { # run <script> <system> <machine>: sets status and out
  rm -f "$work/installer-args" "$work/curl-args"
  status=0
  out=$(PATH="$work/bin:$PATH" WORK="$work" CARGO_HOME="$work/cargo" FAKE_SYSTEM=$2 FAKE_MACHINE=$3 bash "$1" 2>"$work/err") || status=$?
}
ran() { if [[ -e "$work/installer-args" ]]; then echo ran; else echo "didn't run"; fi; }

for pair in "arm64 aarch64-apple-darwin" "x86_64 x86_64-apple-darwin"; do
  read -r machine host <<<"$pair"
  run "$work/matching.sh" Darwin "$machine"
  check "$machine: a matching installer runs" "$status $(ran)" "0 ran"
  check "$machine: only the folder for PATH is printed" "$out" "$work/cargo/bin"
  check "$machine: no toolchain and no profile change" "$(cat "$work/installer-args")" "-y --profile minimal --default-toolchain none --no-modify-path"
  check "$machine: a pinned release is downloaded" "$(grep -cE "https://static\.rust-lang\.org/rustup/archive/[0-9]+\.[0-9]+\.[0-9]+/$host/rustup-init\$" "$work/curl-args")" 1
  run "$here/install-rustup.sh" Darwin "$machine"
  check "$machine: an installer that doesn't match its checksum doesn't run" "$status $(ran)" "1 didn't run"
done
FAKE_CURL_FAILS=1; export FAKE_CURL_FAILS
run "$work/matching.sh" Darwin arm64
unset FAKE_CURL_FAILS
check "a failed download stops" "$((status != 0)) $(ran)" "1 didn't run"
run "$work/matching.sh" Linux x86_64
check "a host without a pin stops before the download" "$status $([[ -e "$work/curl-args" ]] && echo downloaded || echo none)" "1 none"

if [[ $failures -ne 0 ]]; then echo "$failures install-rustup test(s) failed"; exit 1; fi
echo "install-rustup tests passed"
