#!/usr/bin/env bash
# Tests the site's build rules and checks (scripts/build-site.py, scripts/site_checks.py): each
# rule gets a passing and a failing case; the browser checks' WCAG rules (site/checks/page-rules.mjs),
# at 100% line and branch coverage; and the local preview, scripts/preview-site.sh (it builds,
# serves the build's files on 127.0.0.1 only, and leaves nothing listening after Ctrl-C). Needs
# site/node_modules for the Tailwind CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
node --test --experimental-test-coverage --test-coverage-include=site/checks/page-rules.mjs \
  --test-coverage-lines=100 --test-coverage-branches=100 --test-coverage-functions=100 \
  site/checks/page-rules.test.mjs
python3 scripts/test_check_site.py
