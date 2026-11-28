#!/usr/bin/env python3
"""Writes the file the app bundles from manual/ (docs/design/manual-1.1.md, section 8.4).

    scripts/build-manual.py [--root DIR] [--record-released]

Reads manual/ and the String Catalogs, and writes
Sources/NopeUI/Resources/Manual/en.lproj/manual.json. Commit the file with the change to
manual/ or to a string a topic uses: scripts/check-manual.sh fails while the committed file is not
what the source builds. --record-released, at a release, also adds every topic id and heading
anchor of the output to manual/released-ids.txt. The logic is in scripts/manual_tool.py.
"""
import importlib.util
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("manual_tool", os.path.join(here, "manual_tool.py"))
manual_tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(manual_tool)

if __name__ == "__main__":
    sys.exit(manual_tool.main(["build"] + sys.argv[1:]))
