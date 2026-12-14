#!/usr/bin/env bash
# The user manual's checks (docs/design/manual-1.1.md, 8.6; docs/TESTING.md, "The manual"). Seconds,
# no build. Fails when the committed app file is not what manual/ builds, when a topic breaks a
# rule of the format, when a token, link, anchor, picture or test doesn't resolve, or when the
# structure is broken (groups, screens, A to Z entries, released identifiers, gates, sizes).
#
#   scripts/check-manual.sh [--root DIR] [--release] [--site DIR] [--touched BASE]
#
#   --release       also fails while a gate is pending, a topic of manual.json has no file, a
#                   picture is not captured for this version, or the app's file is missing.
#   --site DIR      also compares a built site's help pages with the app's file (their text hash).
#   --touched BASE  also lists the topics a diff since BASE touches; never fails for that.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
exec python3 -I "$here/manual_tool.py" check "$@"
