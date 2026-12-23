# LI: Light Meter, work out the ISO (issue #256)

## Tests on this branch

Only the affected UI tests run on this branch, not the whole UI suite. The string catalog
change (two new VoiceOver strings for the worked-out ISO, and two translator comments) and the
two new lines in `scripts/package-api-baseline.txt` are on the shared list of
`scripts/affected-tests-rules.txt`, so `scripts/run-all-tests.sh --affected origin/int-1.2.0`
chooses every shard. Both touch the Light Meter only, so the choice was made from the other
changed paths (`python3 -I scripts/affected_tests.py select --paths`): 93 UI tests (Light
Meter, Quick Menu, Manual Controls, and the Help and manual tests), on the iPhone and the iPad
Simulator.

Every other step ran in full: the repository checks (with `scripts/check-package-api.sh`), the
unit tests with the coverage gate, file-compat, the UI build and the docs check.

The full suite runs once at the 1.2.0 integration, on the final commit.
