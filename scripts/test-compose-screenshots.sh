#!/usr/bin/env bash
# Tests store/screenshots/tools/compose.py, the App Store screenshot composer (#286), and holds it
# at 100% line and branch coverage. A maintainer tool, run where the screenshots are made; not in
# CI, which has neither Pillow nor coverage.py installed. Needs both:
#   python3 -m pip install pillow coverage
set -euo pipefail
cd "$(dirname "$0")/.."
python3 -c 'import PIL, coverage' 2>/dev/null || {
  echo "test-compose-screenshots: needs Pillow and coverage.py (python3 -m pip install pillow coverage)" >&2; exit 1; }
export PYTHONDONTWRITEBYTECODE=1
data=$(mktemp); trap 'rm -f "$data"' EXIT
COVERAGE_FILE="$data" python3 -m coverage run --branch --include=store/screenshots/tools/compose.py \
  store/screenshots/tools/test_compose.py
COVERAGE_FILE="$data" python3 -m coverage report -m --fail-under=100
