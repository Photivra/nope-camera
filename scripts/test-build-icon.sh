#!/usr/bin/env bash
# Tests for scripts/build-icon.sh (issue 218). First the repository itself: every committed icon
# file must be what docs/design/icon.html builds. Then each case copies the source and the
# committed files into a small tree, changes one thing, and checks that --check passes or fails.
# Last, scripts/check-icon-balance.sh measures the drawn touch icon: on the repository, and on
# trees where the source moves the frame or the period and the files are rebuilt.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
build="$here/scripts/build-icon.sh"
failures=0

files=(
  docs/design/icon.html
  App/NopeApp/AppIcon.icon/Assets/frame.svg App/NopeApp/AppIcon.icon/Assets/n.svg
  App/NopeApp/AppIcon.icon/Assets/period.svg
  App/NopeWatch/AppIcon.icon/Assets/frame.svg App/NopeWatch/AppIcon.icon/Assets/n.svg
  App/NopeWatch/AppIcon.icon/Assets/period.svg
  site/assets/icon.svg site/assets/apple-touch-icon.png site/assets/favicon.ico
)

balance="$here/scripts/check-icon-balance.sh"

if "$build" --check; then
  echo "ok   the repository's icon files are what icon.html builds"
else
  echo "FAIL the repository's icon files are not what icon.html builds"
  failures=$((failures + 1))
fi

if "$balance"; then
  echo "ok   the repository's touch icon is centered with room after the period"
else
  echo "FAIL the repository's touch icon is not centered or the period is too close to the bracket"
  failures=$((failures + 1))
fi

make_tree() {
  local d f
  d=$(mktemp -d)
  for f in "${files[@]}"; do
    mkdir -p "$d/$(dirname "$f")"
    cp "$here/$f" "$d/$f"
  done
  echo "$d"
}

# Rewrites a PNG (or the PNG inside an ICO) after a Python edit of its pixel rows `raw`, with a
# chosen zlib level, so a case can change pixels or only the compression.
repack() { # repack <file> <zlib level> <python statements editing the bytearray raw>
  python3 -I - "$1" "$2" "$3" <<'PY'
import struct, sys, zlib
path, level, edit = sys.argv[1], int(sys.argv[2]), sys.argv[3]
data = open(path, "rb").read()
prefix = b""
if path.endswith(".ico"):
    prefix, data = data[:22], data[22:]
chunks, position = [], 8
while position < len(data):
    length, kind = struct.unpack(">I4s", data[position:position + 8])
    chunks.append((kind, data[position + 8:position + 8 + length]))
    position += 12 + length
raw = bytearray(zlib.decompress(b"".join(body for kind, body in chunks if kind == b"IDAT")))
exec(edit)
def chunk(kind, body):
    return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
out = b"\x89PNG\r\n\x1a\n"
for kind, body in chunks:
    if kind == b"IDAT":
        continue
    if kind == b"IEND":
        out += chunk(b"IDAT", zlib.compress(bytes(raw), level))
    out += chunk(kind, body)
if prefix:
    prefix = prefix[:14] + struct.pack("<I", len(out)) + prefix[18:]
open(path, "wb").write(prefix + out)
PY
}

# case_edit "want" "name" "shell statements run in the tree"
case_edit() {
  local want=$1 name=$2 edit=$3 d got
  d=$(make_tree)
  (cd "$d" && eval "$edit")
  if "$build" --root "$d" --check >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}

# case_balance "want" "name" "shell statements run in the tree": edits the source, rebuilds the
# files in the tree, and runs the balance check on them.
case_balance() {
  local want=$1 name=$2 edit=$3 d got
  d=$(make_tree)
  (cd "$d" && eval "$edit" && "$build" --root . >/dev/null)
  if "$balance" --root "$d" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}

n=App/NopeApp/AppIcon.icon/Assets/n.svg
watch_period=App/NopeWatch/AppIcon.icon/Assets/period.svg
html=docs/design/icon.html

case_edit pass "an unchanged copy" ":"
case_edit pass "files written by the script into the copy" "'$build' --root . >/dev/null"
case_edit pass "a PNG compressed at another zlib level" "repack site/assets/apple-touch-icon.png 1 'pass'"
case_edit pass "the favicon's PNG compressed at another zlib level" "repack site/assets/favicon.ico 0 'pass'"
case_edit fail "the \"n\" back where it was before the mark was centered" \
  "sed -i.bak 's/M352 368H416V388.6224/M352 304H416V340.0608/' $n"
case_edit fail "a missing layer" "rm $n"
case_edit fail "the watch's period not moved" "sed -i.bak 's/ 616/ 592/g' $watch_period"
case_edit fail "a layer's comment edited by hand" "sed -i.bak 's/No font/No typeface/' $n"
case_edit fail "the site's icon with another ground" "sed -i.bak 's/#111214/#000000/' site/assets/icon.svg"
case_edit fail "one pixel of the touch icon changed" "repack site/assets/apple-touch-icon.png 9 'raw[1 + 90 * 3] ^= 0xFF'"
case_edit fail "one pixel of the favicon changed" "repack site/assets/favicon.ico 9 'raw[1 + 16 * 4] ^= 0xFF'"
case_edit fail "the favicon's directory entry naming another size" \
  "python3 -I -c 'import sys; p=sys.argv[1]; b=bytearray(open(p,\"rb\").read()); b[6]=16; open(p,\"wb\").write(b)' site/assets/favicon.ico"
case_edit fail "a touch icon that is not a PNG" "printf 'not a png' > site/assets/apple-touch-icon.png"
case_edit fail "the source moved without the files rebuilt" "sed -i.bak 's/cy=\"77\"/cy=\"78\"/' $html"
case_edit fail "a stroke color changed in the source only" "sed -i.bak 's/stroke=\"#EDEDEE\" stroke-width=\"8\" stroke-linecap=\"square\"><use/stroke=\"#FFFFFF\" stroke-width=\"8\" stroke-linecap=\"square\"><use/' $html"
case_edit fail "an \"n\" the script doesn't know (a curve)" \
  "sed -i.bak 's/<path id=\"n\" d=\"M48 78V50 /<path id=\"n\" d=\"M48 78C48 60 48 55 48 50 /' $html"
case_edit fail "a second #period" "sed -i.bak 's|</defs>|<circle id=\"period\" cx=\"1\" cy=\"1\" r=\"1\"/></defs>|' $html"
case_edit fail "three corners" "sed -i.bak 's/ M92 96H112V76\"/\"/' $html"
case_edit fail "round caps" "sed -i.bak 's/stroke-width=\"8\" stroke-linecap=\"square\"><use/stroke-width=\"8\" stroke-linecap=\"round\"><use/' $html"
case_edit fail "no source" "rm $html"

case_balance pass "the source rebuilt unchanged" ":"
case_balance fail "the frame back 4 units high, as before the mark was centered" \
  "sed -i.bak 's/d=\"M36 32H16V52 M92 32H112V52 M16 76V96H36 M92 96H112V76\"/d=\"M36 28H16V48 M92 28H112V48 M16 72V92H36 M92 92H112V72\"/' $html"
case_balance fail "the period 10 units nearer the right bracket" "sed -i.bak 's/cx=\"87\"/cx=\"97\"/' $html"

if [[ $failures -gt 0 ]]; then
  echo "$failures case(s) failed"
  exit 1
fi
echo "all cases passed"
