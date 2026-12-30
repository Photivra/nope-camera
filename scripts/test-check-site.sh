#!/usr/bin/env bash
# Tests the site's build rules and checks (scripts/build-site.py, scripts/site_checks.py): each
# rule gets a passing and a failing case; the browser checks' WCAG rules (site/checks/page-rules.mjs)
# and choice of pages (site/checks/api-sample.mjs), and the code samples' colors
# (site/tools/code-colors.mjs), at 100% line and branch coverage; the API
# reference's builder (scripts/site_api.py) and the picture styles' identity chart
# (scripts/site_style_chart.py), by their unit tests; and the local preview, scripts/preview-site.sh
# (it builds, serves the build's files on 127.0.0.1 only, and leaves nothing listening after
# Ctrl-C). Needs site/node_modules for the Tailwind CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
node --test --experimental-test-coverage --test-coverage-include=site/checks/page-rules.mjs \
  --test-coverage-include=site/checks/api-sample.mjs --test-coverage-include=site/tools/code-colors.mjs \
  --test-coverage-lines=100 --test-coverage-branches=100 --test-coverage-functions=100 \
  site/checks/page-rules.test.mjs site/checks/api-sample.test.mjs site/tools/code-colors.test.mjs
python3 scripts/test_site_api.py
python3 scripts/test_site_style_chart.py
python3 scripts/test_site_file_data.py
python3 scripts/test_check_site.py
