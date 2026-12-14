#!/usr/bin/env bash
# Tests the site's build rules and checks (scripts/build-site.py, scripts/site_checks.py): each
# rule gets a passing and a failing case; and the local preview, scripts/preview-site.sh (it builds,
# serves the build's files on 127.0.0.1 only, and leaves nothing listening after Ctrl-C). Needs
# site/node_modules for the Tailwind CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/test_check_site.py
