#!/usr/bin/env python3
"""The user manual's one source, its build and its checks (docs/design/manual-1.1.md, section 8).

Python standard library only. `manual/` holds the source; this module reads it with the app's
String Catalogs, and writes the file the app bundles. The site's pages are built from the same
parse (`load_manual`), so the app and the site can't say different things.

    scripts/manual_tool.py build [--root DIR] [--record-released]
    scripts/manual_tool.py check [--root DIR] [--release] [--site DIR] [--touched BASE]

`scripts/build-manual.py` and `scripts/check-manual.sh` are the commands people run; they call
this module. docs/TESTING.md, "The manual", describes the rules.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import unicodedata

# Where the app's copy goes (design, 8.4). The committed file is compared byte for byte; a missing
# one fails.
APP_DIR = "App/NopeUIResources/Manual"
APP_IMAGES = APP_DIR + "/images"

# Source folders and the catalog language each resolves {ui:...} from. Only English (U.S.) is
# built in 1.1.0 (design, 8.4); another folder is refused until the translation check exists.
LANGUAGES = {"en-US": "en"}

# The String Catalogs a {ui:Key} token is looked up in. "watch:" in front of the key looks in
# the watch app's catalog instead, and "shortcuts:" in the App Shortcuts catalog. A key found in a Honesty table is a reviewed sentence (8.3).
CATALOGS = {
    "": [
        "App/NopeUIResources/Localizable.xcstrings",
        "App/NopeUIResources/Honesty.xcstrings",
        "App/Shared/Localizable.xcstrings",
        "App/Shared/Honesty.xcstrings",
    ],
    "watch": ["App/NopeWatch/Localizable.xcstrings"],
    "shortcuts": ["App/NopeApp/AppShortcuts.xcstrings"],
}

SETTINGS_SOURCE = "App/NopeUI/SettingsSearch.swift"
CLAIMS_SOURCE = "docs/store/README.md"
VERSION_SOURCE = "Config/Base.xcconfig"
TEST_FOLDERS = ("Tests", "App")

# Header keys (design, 8.2): True when required.
HEADER_KEYS = {
    "id": True, "title": True, "summary": True, "kind": True, "keywords": False, "index": True,
    "settings": False, "controls": False, "screens": False, "platforms": False, "needs": False,
    "since": True, "gate": False, "claims": False, "tests": True, "related": False,
}
LIST_KEYS = {"keywords", "settings", "controls", "screens", "platforms", "claims", "tests", "related"}
KINDS = ("task", "reference", "concept", "problem")
PLATFORMS = ("iphone", "ipad", "watch")
GATE_STATES = ("pending", "shipped", "dropped")

# Limits (design, 3.3, 10.3 and 13). KB and MB are 1024 and 1024 × 1024 bytes.
SUMMARY_MIN, SUMMARY_MAX = 70, 150
TOPIC_WORDS_MAX = 250
TASK_STEPS_MAX = 9
ALT_MIN, ALT_MAX = 20, 250
# The text limit is raised as the app gains features (250 KB in 1.1.0, now 400 KB). Text and pictures
# together stay far below the 2.25 MB the design allows Help in the app.
TEXT_BYTES_MAX = 400 * 1024
PICTURE_BYTES_MAX = 60 * 1024
PICTURES_BYTES_MAX = 2 * 1024 * 1024
PICTURES_MAX = 50
# The picture tests (design, 11.2 and 20.5): one test for each entry of shots.json, named
# testManualShot plus the picture's name in camel case, in the file for its device.
SHOT_TESTS = {"watch": "App/NopeWatchUITests/ManualShotsWatchUITests.swift"}
SHOT_TESTS_DEFAULT = "App/NopeAppUITests/ManualShotsUITests.swift"

# Words that mark a statement about processing, tracking, the network, signing or what a file
# holds (design, 8.3). Each is matched at the start of a word, also after "un", so "signed",
# "unprocessed" and "connection" are found. The list finds candidates; the review decides.
CLAIM_WORD = re.compile(r"\b(?:un)?(process|track|network|connect|sign|metadata|location|anonym|priva)", re.I)

# The app's name in the manual's own words (AGENTS.md, "Name and wordmark"; design, section 35):
# "Photivra Nope Camera" or "the app", never "nope." alone. A {ui:...} token quotes the app's
# own text, and a phrase in quotation marks (a Siri phrase such as “Take a photo with nope.”)
# quotes what a person says, so both may hold it; the site's address doesn't count. Two names of
# the app's own items keep "nope." and may be named in plain words: the control, Open nope., and
# the guide's former name, How to Use nope., which check_former_names allows only as a keyword or
# an A to Z (see) entry pointing to Quick Start (docs/design/release-1.1-final.md, section 15).
NAME_ALONE = re.compile(r"(?<![\w.])nope\.(?![\w/])")
QUOTED = re.compile(r"“[^”]*”|\"[^\"]*\"|How to Use nope\.|Open nope\.")

ID_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
DOTTED_RE = re.compile(r"^[a-z][A-Za-z0-9]*(?:\.[A-Za-z0-9]+)+$")
VERSION_RE = re.compile(r"^\d+\.\d+\.\d+$")
CHECK_SCRIPT_RE = re.compile(r"^scripts/check-[a-z0-9]+(?:-[a-z0-9]+)*\.sh$")
TEST_RE = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*)(?:/([A-Za-z_][A-Za-z0-9_]*))?$")
HEADING_RE = re.compile(r"^## (.+?) \{#([^}]*)\}$")
STEP_RE = re.compile(r"^(\d+)\. (.*)$")
FIGURE_RE = re.compile(r"^!\[([^\]]*)\]\(shot:([a-z0-9-]+)\)$")
GATE_OPEN_RE = re.compile(r"^::: gate ([a-z0-9-]+)$")
TOKEN_RE = re.compile(r"\{(ui|fact|code):([^{}]*)\}|\[([^\[\]]*)\]\(([^()]*)\)")

# Interface names the code draws as fixed text, with no String Catalog key (design, section 19):
# `{code:Name}` writes the name and checks that the code still draws it, so a renamed one fails
# the build as a renamed {ui:...} string does. Each name: the file and the text that draws it.
CODE_NAMES = {
    "Q": ("App/NopeUI/LensRow.swift", 'Text(verbatim: "Q")'),
    "AE/AF": ("App/NopeUI/FocusAids.swift", 'Text(verbatim: "AE/AF")'),
}
STRONG_RE = re.compile(r"\*\*(.+?)\*\*")
FENCE_INSIDE = "a ::: gate fence goes on a line of its own, outside steps, bullets and notes"
LAZY = "a line that goes on a bullet is indented by two spaces, one that goes on a step by three, and a note's starts with >; otherwise leave a blank line"
OTHER_MARKUP_RE = re.compile(r"^(?:[+*] |\d+\) |(?:-{3,}|\*{3,}|_{3,})\s*$)")
SENTENCE_BREAK_RE = re.compile(r"[.!?]\s+[A-Z“\"]")


class Report:
    """Errors fail the check; notes are printed and don't."""

    def __init__(self):
        self.errors = []
        self.notes = []

    def error(self, where, message):
        self.errors.append(f"{where}: {message}")

    def note(self, where, message):
        self.notes.append(f"{where}: {message}")


# ---------------------------------------------------------------------------------------------
# Inputs from the rest of the repository


def read_json(root, path, report, default=None):
    full = os.path.join(root, path)
    if not os.path.exists(full):
        if default is None:
            report.error(path, "missing")
        return default
    try:
        with open(full, encoding="utf-8") as handle:
            return json.load(handle)
    except (OSError, ValueError) as problem:
        report.error(path, f"not valid JSON ({problem})")
        return default


def read_object(root, path, report, required=True):
    """A JSON file that holds an object, or {} after an error."""
    data = read_json(root, path, report, default=None if required else {})
    if data is None:
        return {}
    if not isinstance(data, dict):
        report.error(path, "must hold a JSON object")
        return {}
    return data


def add_catalog(table, data, language):
    """Adds one catalog's keys to a table of {key: English value}."""
    for key, entry in data.get("strings", {}).items():
        unit = entry.get("localizations", {}).get(language, {})
        if "variations" in unit or "stringSet" in unit:
            value = None  # plural, device or phrase variants: not one sentence
        else:
            value = unit.get("stringUnit", {}).get("value", key)
        table[key] = "\0ambiguous" if key in table and table[key] != value else value


def load_catalogs(root, language, report, read=None):
    """{prefix: {key: English value}} from the String Catalogs; None for a key with variants.

    `read(path)`, when given, returns a catalog's data (or None) instead of the working tree's file,
    as --touched does for the base of a diff."""
    tables = {}
    for prefix, paths in CATALOGS.items():
        table = {}
        for path in paths:
            if read is not None:
                data = read(path)
            elif not os.path.exists(os.path.join(root, path)):
                report.error(path, "a String Catalog the manual reads is missing; if it moved, update CATALOGS in scripts/manual_tool.py")
                continue
            else:
                data = read_json(root, path, report, default={})
            if data:
                add_catalog(table, data, language)
        tables[prefix] = table
    return tables


def ui_key(token):
    """(prefix, key) of a {ui:...} token, as resolve_ui reads it."""
    prefix, sep, name = token.partition(":")
    return (prefix, name) if sep and prefix in CATALOGS else ("", token)


def code_needle(identifier):
    """What an identifier looks like in its code, for --touched."""
    namespace, _, name = identifier.partition(".")
    if namespace == "settings":
        return f'"{identifier}"'
    if namespace == "q":
        return f'"{name}"'
    if namespace == "watch":
        return f'"Watch{name[:1].upper()}{name[1:]}"'
    if namespace == "sheet":
        return f"{name[:1].upper()}{name[1:]}Sheet"
    if namespace == "intent":
        return f"{name[:1].upper()}{name[1:]}Intent"
    if namespace == "camera":
        return f'id: "{name}"'
    if namespace == "drive":
        return f"case {name}"
    if namespace == "warning":
        return f"func {name}("
    return f'"{identifier}"'


def read_text(root, path):
    try:
        with open(os.path.join(root, path), encoding="utf-8") as handle:
            return handle.read()
    except OSError:
        return ""


# The namespaces of the identifiers in `settings:`, `controls:`, `screens:` and A to Z entries,
# and the code each is read from; the coverage tests (group MA) read the same sources. A new
# namespace is added here and in docs/TESTING.md, "The manual".
NOPEUI_FOLDER = "App/NopeUI"
WATCH_FOLDER = "App/NopeWatch"
APP_FOLDER = "App"
DRIVE_SOURCE = "App/NopeUI/DriveStrip.swift"
WARNINGS_SOURCE = "App/NopeUI/CameraWarnings.swift"
SCREENS_SOURCE = "App/NopeUI/Logic/HelpScreen.swift"
MANUAL_TOOLS_SOURCE = "App/NopeUI/ManualToolsSheet.swift"
COVERAGE_TESTS = "App/NopeAppUnitTests/ManualCoverageTests.swift"
NAMESPACES = {
    "settings": f"a SettingsID raw value ({SETTINGS_SOURCE})",
    "q": f"q.<id>, the id of a QuickControlItem(id: ...) made in {NOPEUI_FOLDER}",
    "sheet": f"sheet.<name>, a view named <Name>Sheet, or an id passed to .sheetHelpButton(...), in {NOPEUI_FOLDER}",
    "watch": f"watch.<name>, a watch accessibility identifier Watch<Name> in {WATCH_FOLDER}",
    "camera": f"camera.<id>, the id of a CameraPointer, a camera control Settings search points to ({SETTINGS_SOURCE})",
    "drive": f"drive.<case>, a case of DriveWord, the drive strip's modes ({DRIVE_SOURCE})",
    "intent": f"intent.<name>, a Siri and Shortcuts action: a struct <Name>Intent that is an AppIntent in {APP_FOLDER}",
    "warning": f"warning.<builder>, a warning chip's builder in CameraWarnings.builders ({WARNINGS_SOURCE})",
    "screen": f"a HelpScreen raw value, such as screen.comparison ({SCREENS_SOURCE})",
    "manualTools": f"manualTools.<row>, a Manual Tools row's accessibility identifier \"manualTools.<row>\" ({MANUAL_TOOLS_SOURCE})",
}


def lower_camel(name):
    return name[:1].lower() + name[1:]


def swift_sources(root, folder):
    for directory, _, names in os.walk(os.path.join(root, folder)):
        for name in sorted(names):
            if name.endswith(".swift"):
                yield read_text("", os.path.join(directory, name))


def load_identifiers(root, settings_ids):
    """Every identifier of every namespace, as written in the manual (`q.fastShutter`)."""
    ids = set(settings_ids)
    for source in swift_sources(root, NOPEUI_FOLDER):
        # Only an id passed to QuickControlItem(id: ...) is a Q tile: the tiles are made in
        # QuickControls.swift and in the files of the features they belong to.
        ids.update("q." + name for name in re.findall(r'QuickControlItem\(\s*id:\s*"([A-Za-z0-9]+)"', source))
        ids.update("sheet." + lower_camel(name) for name in re.findall(r"\bstruct ([A-Z][A-Za-z0-9]*)Sheet\b", source))
        # A sheet that shows another feature's "?", such as the Interval sheet in Astro mode
        # (`.sheetHelpButton(model.astro.isOn ? "sheet.astro" : "sheet.interval")`).
        for call in re.findall(r"\.sheetHelpButton\(([^\n]*)\)", source):
            ids.update(re.findall(r'"(sheet\.[A-Za-z0-9]+)"', call))
    for source in swift_sources(root, WATCH_FOLDER):
        ids.update("watch." + lower_camel(name)
                   for name in re.findall(r'(?:accessibilityIdentifier\(|identifier: )"Watch([A-Z][A-Za-z0-9]*)"', source))
    # Only the actions people run from Siri and Shortcuts: structs that are an AppIntent, not the
    # controls' and Live Activity's intents.
    for source in swift_sources(root, APP_FOLDER):
        ids.update("intent." + lower_camel(name)
                   for name in re.findall(r"\bstruct ([A-Z][A-Za-z0-9]*)Intent\s*:\s*AppIntent\b", source))
    settings = read_text(root, SETTINGS_SOURCE)
    pointers = re.search(r"static let all: \[CameraPointer\]", settings)
    if pointers:
        ids.update("camera." + name for name in re.findall(r'CameraPointer\(\s*id: "([A-Za-z0-9]+)"', settings[pointers.end():]))
    drive = re.search(r"\benum DriveWord\b[^{]*\{(.*?)\n\}", read_text(root, DRIVE_SOURCE), re.S)
    if drive:
        ids.update("drive." + name for name in re.findall(r"^    case (\w+)$", drive.group(1), re.M))
    builders = re.search(r"static let builders\b[^=]*= \[(.*?)\]", read_text(root, WARNINGS_SOURCE), re.S)
    if builders:
        ids.update("warning." + name for name in re.findall(r"\b(\w+),", builders.group(1)))
    ids.update(re.findall(r'^\s*case \w+ = "(screen\.[A-Za-z0-9]+)"', read_text(root, SCREENS_SOURCE), re.M))
    ids.update(re.findall(r'accessibilityIdentifier\("(manualTools\.[A-Za-z0-9]+)"\)', read_text(root, MANUAL_TOOLS_SOURCE)))
    return ids


def check_identifier(value, where, ctx):
    """An identifier names a namespace of NAMESPACES and something that exists in its code."""
    namespace = value.partition(".")[0]
    if namespace not in NAMESPACES:
        ctx.report.error(where, f"{value!r} is in no namespace ({', '.join(sorted(NAMESPACES))}); add one in "
                                "scripts/manual_tool.py and docs/TESTING.md")
    elif value not in ctx.identifiers:
        ctx.report.error(where, f"unknown identifier {value!r}: it is {NAMESPACES[namespace]}")


def load_settings_ids(root):
    """The raw values of `SettingsID` and the property names of `SettingsSearch.Availability`."""
    source = read_text(root, SETTINGS_SOURCE)
    ids = set(re.findall(r'^\s*case \w+ = "(settings\.[^"]+)"', source, re.M))
    availability = set()
    match = re.search(r"struct Availability\b[^{]*\{(.*?)\n    \}", source, re.S)
    if match:
        availability = set(re.findall(r"^\s*var (\w+)\s*=", match.group(1), re.M))
    return ids, availability


def load_claim_ids(root):
    return set(re.findall(r"^\| (C\d+) \|", read_text(root, CLAIMS_SOURCE), re.M))


def load_test_files(root):
    """{file name without .swift: [paths]} for every Swift file in a test folder: a folder under
    Tests/ or App/ whose name ends in "Tests", such as Tests/NopeCoreTests or App/NopeAppUITests."""
    files = {}
    for folder in TEST_FOLDERS:
        for directory, _, names in os.walk(os.path.join(root, folder)):
            relative = os.path.relpath(directory, root).split(os.sep)
            if not any(part.endswith("Tests") for part in relative[1:]):
                continue
            for name in names:
                if name.endswith(".swift"):
                    files.setdefault(name[:-6], []).append(os.path.join(directory, name))
    return files


def marketing_version(root):
    match = re.search(r"^MARKETING_VERSION = (\S+)$", read_text(root, VERSION_SOURCE), re.M)
    return match.group(1) if match else None


# ---------------------------------------------------------------------------------------------
# Parsing a topic file


def parse_header(lines, where, report):
    if not lines or lines[0] != "---":
        report.error(where, "a topic starts with a header between two --- lines")
        return None, []
    try:
        end = lines.index("---", 1)
    except ValueError:
        report.error(where, "the header has no closing --- line")
        return None, []
    header = {}
    for number, line in enumerate(lines[1:end], start=2):
        key, sep, value = line.partition(":")
        key, value = key.strip(), value.strip()
        if not sep or key not in HEADER_KEYS:
            report.error(f"{where}:{number}", f"unknown header line {line!r}")
            continue
        if key in header:
            report.error(f"{where}:{number}", f"{key} is given twice")
            continue
        if not value:
            report.error(f"{where}:{number}", f"{key} is empty")
            continue
        if key in LIST_KEYS or key == "index":
            items = [item.strip() for item in value.split(";" if key == "index" else ",")]
            if any(not item for item in items):
                report.error(f"{where}:{number}", f"{key} has an empty item")
            header[key] = [item for item in items if item]
        else:
            header[key] = value
    for key, required in HEADER_KEYS.items():
        if required and key not in header:
            report.error(where, f"the header has no {key}")
    return header, lines[end + 1:]


def parse_body(lines, where, report, first_line):
    """The body as raw blocks: (kind, data, gate, line number). Inline text is parsed later."""
    blocks = []
    gate = None
    paragraph = []
    expected_step = 1
    i = 0

    def flush():
        if paragraph:
            blocks.append(("paragraph", " ".join(text for text, _ in paragraph), gate, paragraph[0][1]))
            paragraph.clear()

    def indented(line, width):
        return line.startswith(" " * width) and line.strip() != ""

    def lazy_continuation(index):
        """Whether the line after a bullet, step or note goes on without its indent or a blank line."""
        if index + 1 >= len(lines):
            return False
        nxt = lines[index + 1]
        return bool(nxt.strip()) and not nxt.startswith(" ") and not starts_block_line(nxt)

    while i < len(lines):
        line = lines[i]
        number = first_line + i
        here = f"{where}:{number}"
        stripped = line.strip()
        if not stripped:
            flush()
            i += 1
            continue
        starts_block = starts_block_line(line)
        if paragraph and not starts_block and not line.startswith(" "):
            paragraph.append((stripped, number))
            i += 1
            continue
        flush()
        if line.startswith(" "):
            report.error(here, "an indented line outside a step or a bullet (nested lists are not in the subset)")
            i += 1
            continue
        if OTHER_MARKUP_RE.match(line):
            report.error(here, "not in the subset: bullets start with \"- \", steps with \"1. \", and there are no rules")
            i += 1
            continue
        gate_open = GATE_OPEN_RE.match(line)
        if gate_open:
            if gate:
                report.error(here, f"gate {gate_open.group(1)} opens inside gate {gate}")
            gate = gate_open.group(1)
            blocks.append(("gate-open", gate, gate, number))
        elif line == ":::":
            if not gate:
                report.error(here, "::: closes no gate")
            gate = None
        elif line.startswith(":::"):
            report.error(here, f"unknown fence {line!r}; a marked part opens with ::: gate name")
        elif line.startswith("#"):
            heading = HEADING_RE.match(line)
            if not heading:
                report.error(here, "a heading is ## Title {#anchor}; no other heading level is in the subset")
            else:
                blocks.append(("heading", (heading.group(1).strip(), heading.group(2)), gate, number))
            expected_step = 1
        elif line.startswith("|"):
            report.error(here, "tables are not in the subset")
        elif line.startswith("> "):
            text = [line[2:].strip()]
            while i + 1 < len(lines) and lines[i + 1].startswith("> "):
                i += 1
                text.append(lines[i][2:].strip())
            if any(part.startswith(":::") for part in text):
                report.error(here, FENCE_INSIDE)
            if lazy_continuation(i):
                report.error(f"{where}:{first_line + i + 1}", LAZY)
            joined = " ".join(text)
            if not joined.startswith("**"):
                report.error(here, "a note starts with its label in bold, such as **Good to know.**")
            blocks.append(("note", joined, gate, number))
            expected_step = 1
        elif line.startswith("- "):
            text = [line[2:].strip()]
            while i + 1 < len(lines) and indented(lines[i + 1], 2) and not lines[i + 1].startswith("   "):
                i += 1
                text.append(lines[i].strip())
            if any(part.startswith(":::") for part in text):
                report.error(here, FENCE_INSIDE)
            if lazy_continuation(i):
                report.error(f"{where}:{first_line + i + 1}", LAZY)
            if i + 1 < len(lines) and lines[i + 1].startswith("   ") and lines[i + 1].strip():
                report.error(f"{where}:{first_line + i + 1}", "nested lists and indented blocks in bullets are not in the subset")
            blocks.append(("bullet", " ".join(text), gate, number))
            expected_step = 1
        elif STEP_RE.match(line):
            step = STEP_RE.match(line)
            if int(step.group(1)) != expected_step:
                report.error(here, f"step {step.group(1)} should be numbered {expected_step}")
            expected_step = int(step.group(1)) + 1
            # The step's own lines: indented by three spaces, with blank lines between parts.
            item = [(step.group(2).strip(), number)]
            while i + 1 < len(lines):
                nxt = lines[i + 1]
                if indented(nxt, 3):
                    item.append((nxt[3:], first_line + i + 1))
                    i += 1
                elif not nxt.strip():
                    following = next((l for l in lines[i + 2:] if l.strip()), "")
                    if indented(following, 3):
                        item.append(("", first_line + i + 1))
                        i += 1
                    else:
                        break
                else:
                    break
            if lazy_continuation(i):
                report.error(f"{where}:{first_line + i + 1}", LAZY)
            blocks.append(("step", parse_step(item, where, report), gate, number))
            i += 1
            continue
        elif line.startswith("!["):
            figure = FIGURE_RE.match(line)
            caption = lines[i + 1].strip() if i + 1 < len(lines) else ""
            if not figure:
                report.error(here, "a picture is ![alternative text](shot:name); no other images are in the subset")
            elif not caption or starts_block_line(caption):
                report.error(here, "a picture needs its caption on the next line")
            else:
                blocks.append(("figure", (figure.group(1), figure.group(2), caption), gate, number))
                i += 1
            expected_step = 1
        else:
            paragraph.append((stripped, number))
            expected_step = 1
            i += 1
            continue
        i += 1
    flush()
    if gate:
        report.error(where, f"gate {gate} is not closed with :::")
    return blocks


def starts_block_line(text):
    return bool(text.startswith(("#", "- ", "> ", "![", "|", ":::")) or STEP_RE.match(text)
                or OTHER_MARKUP_RE.match(text))


def parse_step(item, where, report):
    """A step's parts: its paragraphs and pictures, in order."""
    parts = []
    chunk = []

    def flush():
        if chunk:
            parts.append(("paragraph", " ".join(text.strip() for text, _ in chunk), chunk[0][1]))
            chunk.clear()

    j = 0
    while j < len(item):
        text, number = item[j]
        if not text.strip():
            flush()
        elif text.strip().startswith(":::"):
            report.error(f"{where}:{number}", FENCE_INSIDE)
        elif text.startswith(" ") or text.startswith(("- ", "|")) or STEP_RE.match(text):
            report.error(f"{where}:{number}", "nested lists and deeper indents are not in the subset")
        elif text.startswith("!["):
            flush()
            figure = FIGURE_RE.match(text)
            caption = item[j + 1][0].strip() if j + 1 < len(item) else ""
            if not figure:
                report.error(f"{where}:{number}", "a picture is ![alternative text](shot:name)")
            elif not caption:
                report.error(f"{where}:{number}", "a picture needs its caption on the next line")
            else:
                parts.append(("figure", (figure.group(1), figure.group(2), caption), number))
                j += 1
        else:
            chunk.append((text, number))
        j += 1
    flush()
    return parts


# ---------------------------------------------------------------------------------------------
# Resolving inline text


class Context:
    """Everything a topic is resolved against."""

    def __init__(self, root, language, report):
        self.root = root
        self.report = report
        self.catalogs = load_catalogs(root, language, report)
        self.settings_ids, self.availability = load_settings_ids(root)
        self.identifiers = load_identifiers(root, self.settings_ids)
        self.claim_ids = load_claim_ids(root)
        self.test_files = load_test_files(root)
        self.facts = read_object(root, "manual/facts.json", report)
        self.gates = read_object(root, "manual/gates.json", report)
        self.shots = read_object(root, "manual/shots.json", report)
        self.manifest = read_object(root, "manual/shots/manifest.json", report, required=False)
        for name in ("shots", "devices"):
            if not isinstance(self.shots.get(name, {}), dict):
                report.error("manual/shots.json", f"\"{name}\" must be an object")
                self.shots[name] = {}
        self.used_facts = set()
        # The English title and place of each setting a topic names (manual/settings.json), for
        # the site's words of a settings: link. A NopeUI unit test of group MA compares each
        # entry with SettingsText.title(of:) and SettingsSearch.place(of:).
        self.settings_places = read_object(root, "manual/settings.json", report)
        self.named_settings = set()     # settings named anywhere
        self.required_settings = set()  # settings named in text that is in the output
        self.topic_files = {}  # id -> parsed topic
        self.planned = set()   # ids listed in manual.json
        self.release = False
        self.removed = {}       # a removed topic -> its replacement (manual.json, "removed")

    def gate_state(self, gate):
        """The state of a gate, or None when it is unknown or malformed (check_gates says which)."""
        entry = self.gates.get(gate)
        return entry.get("state") if isinstance(entry, dict) else None

    def gate_included(self, gate):
        return gate is None or self.gate_state(gate) == "shipped"

    def captured(self, shot):
        shots = self.manifest.get("shots")
        entry = shots.get(shot) if isinstance(shots, dict) else None
        return bool(entry) and os.path.exists(os.path.join(self.root, "manual/shots", f"{shot}.png"))


def parse_inline(text, where, ctx, strict, problems):
    """Spans of a piece of text, and whether it holds a reviewed (Honesty) sentence.

    `strict` is False inside a part whose gate is pending: its interface names and settings may
    not exist yet, so they are not looked up, and it is in no output.
    """
    spans = []
    literal = []
    position = 0
    for strong in list(STRONG_RE.finditer(text)) + [None]:
        start = strong.start() if strong else len(text)
        segments = [(text[position:start], False)]
        if strong:
            segments.append((strong.group(1), True))
            position = strong.end()
        for segment, is_strong in segments:
            if not segment:
                continue
            literal.append(parse_tokens(segment, is_strong, where, ctx, strict, problems, spans))
    merged = []
    for span in spans:
        if merged and set(span) == set(merged[-1]) and all(span[k] == merged[-1][k] for k in span if k != "text"):
            merged[-1]["text"] += span["text"]
        else:
            merged.append(dict(span))
    return merged, " ".join(literal)


def parse_tokens(segment, is_strong, where, ctx, strict, problems, spans):
    """Adds the spans of one segment and returns its typed text, without the quoted strings."""
    literal = []
    position = 0

    def plain(value):
        if not value:
            return
        if ":::" in value:
            problems.append(f"{FENCE_INSIDE}: {value!r}")
        for bad, name in (("*", "a lone *"), ("{", "{"), ("}", "}"), ("[", "["), ("]", "]"), ("`", "code")):
            if bad in value:
                problems.append(f"{name} is not in the subset: {value!r}")
                break
        if re.search(r"<[A-Za-z/!]", value):
            problems.append(f"raw HTML is not in the subset: {value!r}")
        if re.search(r"&(?:[A-Za-z]+|#\d+|#x[0-9A-Fa-f]+);", value):
            problems.append(f"HTML entities are not in the subset; type the character: {value!r}")
        if re.search(r"(?<![\w])_[^_\s][^_]*_(?![\w])", value):
            problems.append(f"_emphasis_ is not in the subset; use **bold** for interface names: {value!r}")
        if re.search(r"\b(?:https?://|www\.)", value, re.I):
            problems.append(f"web addresses are not in the subset; name the page in words: {value!r}")
        span = {"text": value}
        if is_strong:
            span["strong"] = True
        spans.append(span)

    for match in TOKEN_RE.finditer(segment):
        before = segment[position:match.start()]
        plain(before)
        literal.append(before)
        position = match.end()
        kind, key, link_text, target = match.groups()
        if kind == "ui":
            value = resolve_ui(key, ctx, strict, problems)
            plain_value = value if value is not None else key
            span = {"text": plain_value}
            if is_strong:
                span["strong"] = True
            spans.append(span)
        elif kind == "code":
            drawn = CODE_NAMES.get(key)
            if drawn is None:
                problems.append(f"{{code:{key}}} is not a name of CODE_NAMES in scripts/manual_tool.py")
            elif strict and drawn[1] not in read_text(ctx.root, drawn[0]):
                problems.append(f"{{code:{key}}}: {drawn[0]} no longer draws {drawn[1]}")
            span = {"text": key}
            if is_strong:
                span["strong"] = True
            spans.append(span)
        elif kind == "fact":
            fact = ctx.facts.get(key)
            ctx.used_facts.add(key)
            if not isinstance(fact, dict) or not fact.get("text"):
                problems.append(f"unknown fact {key!r} (manual/facts.json)")
                fact = {"text": key}
            elif strict and fact.get("gate") and not ctx.gate_included(fact["gate"]):
                problems.append(f"fact {key!r} waits for gate {fact['gate']}, and this text is in the output")
            span = {"text": fact["text"]}
            if is_strong:
                span["strong"] = True
            spans.append(span)
        else:
            if is_strong:
                problems.append("a link inside bold text is not in the subset")
            if not link_text or TOKEN_RE.search(link_text) or "{" in link_text:
                problems.append(f"a link's text is plain words: [{link_text}]")
            literal.append(link_text)
            scheme, _, rest = target.partition(":")
            if scheme == "topic":
                topic_id, _, anchor = rest.partition("#")
                spans.append(link_span(link_text, topic_id, anchor or None, ctx, strict, problems))
            elif scheme == "settings":
                ctx.named_settings.add(rest)
                if strict and rest not in ctx.settings_ids:
                    problems.append(f"unknown setting {rest!r} (no SettingsID has that raw value)")
                elif strict:
                    ctx.required_settings.add(rest)
                spans.append({"text": link_text, "setting": rest})
            else:
                problems.append(f"links go to a topic: or a settings: address, never to another site ({target!r})")
                spans.append({"text": link_text})
    rest = segment[position:]
    plain(rest)
    literal.append(rest)
    return " ".join(literal)


def resolve_ui(key, ctx, strict, problems):
    prefix, name = ui_key(key)
    value = ctx.catalogs.get(prefix, {}).get(name)
    if value is None:
        if strict:
            problems.append(f"{{ui:{key}}} is not a key of the String Catalogs, or has plural, device or phrase variants")
        return None
    if value == "\0ambiguous":
        problems.append(f"{{ui:{key}}} has different English values in two catalogs")
        return None
    if re.search(r"%(\d+\$)?[@dlfs]|%lld|\$\{", value):
        problems.append(f"{{ui:{key}}} has a placeholder; use a whole sentence without one")
    return value


def link_span(text, topic_id, anchor, ctx, strict, problems):
    """A link to another topic, or plain text while the target is in no output."""
    if anchor is not None and not ID_RE.match(anchor):
        problems.append(f"bad anchor #{anchor}")
    target = ctx.topic_files.get(topic_id)
    if target is None:
        if topic_id not in ctx.planned:
            problems.append(f"link to an unknown topic {topic_id!r}")
        elif ctx.release:
            problems.append(f"link to {topic_id!r}, which has no topic file")
        return {"text": text, "pending-link": topic_id}
    if anchor is not None and anchor not in target["anchors"]:
        problems.append(f"link to {topic_id}#{anchor}, which has no such heading")
    if not target["included"]:
        if ctx.release:
            problems.append(f"link to {topic_id!r}, which is in no output")
        return {"text": text, "pending-link": topic_id}
    if anchor is not None and anchor in target["anchors"] and not included_anchor(target, anchor, ctx):
        if ctx.release:
            problems.append(f"link to {topic_id}#{anchor}, a heading in a part that is in no output")
        return {"text": text, "pending-link": topic_id}
    span = {"text": text, "topic": topic_id}
    if anchor:
        span["anchor"] = anchor
    return span


def spans_text(spans):
    return "".join(span["text"] for span in spans)


# ---------------------------------------------------------------------------------------------
# A topic


def read_topic(root, language, topic_id, report):
    """The header and raw blocks of one topic file."""
    path = f"manual/{language}/{topic_id}.md"
    text = read_text(root, path)
    if "\r" in text or "\t" in text:
        report.error(path, "use Unix line ends and spaces, no tabs")
    lines = text.split("\n")
    header, body = parse_header(lines, path, report)
    if header is None:
        return None
    first_line = len(lines) - len(body) + 1
    blocks = parse_body(body, path, report, first_line)
    anchors = [data[1] for kind, data, _, _ in blocks if kind == "heading"]
    return {"path": path, "header": header, "raw": blocks, "anchors": anchors}


def topic_hash(topic):
    """The text hash the site's pages carry (design, 8.6, step 5)."""
    body = {key: value for key, value in topic.items() if key != "hash"}
    canonical = json.dumps(body, sort_keys=True, ensure_ascii=False, separators=(",", ":"))
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


def resolve_topic(topic, group, ctx):
    """The topic as the app's file holds it, with every rule of design 8.2, 8.3 and 3.3 checked."""
    report = ctx.report
    header, path = topic["header"], topic["path"]
    topic_id = header.get("id")
    included = topic["included"]
    strict = included

    if header.get("kind") and header["kind"] not in KINDS:
        report.error(path, f"kind is one of {', '.join(KINDS)}")
    if header.get("since") and not VERSION_RE.match(header["since"]):
        report.error(path, "since is a version such as 1.1.0")
    for platform in header.get("platforms", []):
        if platform not in PLATFORMS:
            report.error(path, f"unknown platform {platform!r}; one of {', '.join(PLATFORMS)}")
    for claim in header.get("claims", []):
        if claim not in ctx.claim_ids:
            report.error(path, f"unknown claim {claim!r} (the claim table of {CLAIMS_SOURCE})")
    ctx.named_settings.update(header.get("settings", []))
    for key in ("settings", "controls", "screens"):
        for value in header.get(key, []):
            if not DOTTED_RE.match(value):
                report.error(path, f"{key}: {value!r} is not a dotted identifier such as settings.fastShutter")
            elif key == "settings" and strict and value not in ctx.settings_ids:
                report.error(path, f"unknown setting {value!r} (no SettingsID has that raw value)")
            elif key == "settings" and strict:
                ctx.required_settings.add(value)
            elif key != "settings" and strict:
                check_identifier(value, path, ctx)
    if "needs" in header and strict and header["needs"] not in ctx.availability:
        report.error(path, f"needs: {header['needs']!r} is not a property of SettingsSearch.Availability")
    if strict:
        for entry in header.get("tests", []):
            check_test_entry(entry, path, ctx)
    summary = header.get("summary", "")
    if summary and not SUMMARY_MIN <= len(summary) <= SUMMARY_MAX:
        report.error(path, f"the summary has {len(summary)} characters; it has {SUMMARY_MIN} to {SUMMARY_MAX}, "
                           "as the site's description does")
    if summary and (not summary.endswith(".") or SENTENCE_BREAK_RE.search(summary)):
        report.error(path, "the summary is one sentence, ending with a period")
    for field in ("title", "summary"):
        if re.search(r"[{}\[\]*<`]", header.get(field, "")):
            report.error(path, f"the {field} is plain text, with no tokens or marks")

    blocks = []
    figures = []
    words = 0
    steps = 0
    literal_by_block = []
    open_gates = set()
    for kind, data, gate, number in topic["raw"]:
        here = f"{path}:{number}"
        if gate is not None and gate not in ctx.gates:
            if gate not in open_gates:
                report.error(here, f"unknown gate {gate!r} (manual/gates.json)")
                open_gates.add(gate)
            continue
        part_included = included and ctx.gate_included(gate)
        if gate is not None and ctx.gate_state(gate) == "dropped":
            report.error(here, f"gate {gate} was dropped: delete the part")
        problems = []
        block = None
        if kind == "gate-open":
            continue
        if kind == "heading":
            title, anchor = data
            if not ID_RE.match(anchor):
                report.error(here, f"the anchor #{anchor} is lowercase words with hyphens")
            if not title:
                report.error(here, "an empty heading")
            block = {"type": "heading", "text": title, "anchor": anchor}
            literal = title
        elif kind in ("paragraph", "note", "bullet"):
            spans, literal = parse_inline(data, here, ctx, strict and part_included, problems)
            block = {"type": kind, "spans": spans}
        elif kind == "figure":
            block, literal = figure_block(data, here, ctx, part_included)
            if block is not None:
                figures.append(data[1])
        elif kind == "step":
            parts = []
            literal_parts = []
            for part_kind, part_data, part_number in data:
                if part_kind == "figure":
                    figure, figure_literal = figure_block(part_data, f"{path}:{part_number}", ctx, part_included)
                    if figure is not None:
                        parts.append(figure)
                        figures.append(part_data[1])
                    literal_parts.append(figure_literal)
                else:
                    spans, literal_part = parse_inline(part_data, here, ctx, strict and part_included, problems)
                    parts.append({"type": "paragraph", "spans": spans})
                    literal_parts.append(literal_part)
            if not parts or parts[0]["type"] != "paragraph":
                problems.append("a step starts with its text")
            block = {"type": "step", "blocks": parts}
            literal = " ".join(literal_parts)
        for problem in problems:
            report.error(here, problem)
        literal_by_block.append((here, literal))
        if block is None or not part_included:
            continue
        if block["type"] == "step":
            steps += 1
        words += len(block_text(block).split())
        blocks.append(block)

    # Statements that need a source (8.3). Text typed in the topic (its title, its summary, its
    # A to Z entries and everything outside a {ui:...} token) that uses a marked word needs a claim of the claim
    # table. A quoted string is the app's own reviewed text and covers only itself.
    if not header.get("claims"):
        # A to Z entries are read as the topic's own words too, without their identifier.
        entries = [(path, entry.rpartition(" = ")[0] if " = " in entry else entry) for entry in header.get("index", [])]
        typed = [(path, header.get("title", "")), (path, header.get("summary", ""))] + entries + literal_by_block
        for here, literal in typed:
            word = CLAIM_WORD.search(literal or "")
            if word:
                report.error(here, f"{word.group(0)!r} marks a statement about processing, privacy or signing: "
                                   "name its claim in claims:, or quote the reviewed sentence whole as {ui:...}")

    entries = [(path, entry.rpartition(" = ")[0] if " = " in entry else entry) for entry in header.get("index", [])]
    for here, literal in [(path, header.get("title", "")), (path, header.get("summary", ""))] + entries + literal_by_block:
        if NAME_ALONE.search(QUOTED.sub("", literal or "")):
            report.error(here, 'the app is "Photivra Nope Camera" or "the app" in the manual\'s own words, '
                               'not "nope." (quote the app\'s text as {ui:...})')

    if not included:
        return None
    if words > TOPIC_WORDS_MAX:
        report.error(path, f"{words} words; a topic has at most {TOPIC_WORDS_MAX}, or is two topics")
    if header.get("kind") == "task" and steps == 0:
        report.error(path, "a task topic has numbered steps")
    if steps > TASK_STEPS_MAX:
        report.error(path, f"{steps} steps; at most {TASK_STEPS_MAX}")

    blocks = group_lists(blocks)
    related = []
    for span in iter_spans(blocks):
        if span.get("topic") and span["topic"] != topic_id and span["topic"] not in related:
            related.append(span["topic"])
    # Related: the topics the body links to, then those the header's related: adds (the site
    # shows at least two on each topic page, design 10.2).
    for other in header.get("related", []):
        if other == topic_id:
            report.error(path, "related: names the topic itself")
        elif other not in ctx.topic_files and other not in ctx.planned:
            report.error(path, f"related: unknown topic {other!r}")
        elif other not in ctx.topic_files or not ctx.topic_files[other]["included"]:
            if ctx.release:
                report.error(path, f"related: {other!r} is in no output")
        elif other not in related:
            related.append(other)
    for span in iter_spans(blocks):
        span.pop("pending-link", None)
    out = {
        "id": topic_id,
        "title": header.get("title", ""),
        "summary": summary,
        "kind": header.get("kind", ""),
        "group": group,
        "keywords": header.get("keywords", []),
        "settings": header.get("settings", []),
        "controls": header.get("controls", []),
        "screens": header.get("screens", []),
        "platforms": header.get("platforms", list(PLATFORMS)),
        "needs": header.get("needs"),
        "since": header.get("since", ""),
        "related": related,
        "blocks": blocks,
    }
    out["hash"] = topic_hash(out)
    topic["figures"] = figures
    return out


def check_test_entry(entry, where, ctx):
    """A test file in a test folder, File/testName, or a repository check, scripts/check-*.sh."""
    if CHECK_SCRIPT_RE.match(entry):
        if not os.path.isfile(os.path.join(ctx.root, entry)):
            ctx.report.error(where, f"tests: there is no {entry}")
        return
    match = TEST_RE.match(entry)
    if not match:
        ctx.report.error(where, f"tests: {entry!r} is a test file name, File/testName or scripts/check-*.sh")
        return
    name, method = match.groups()
    paths = ctx.test_files.get(name)
    if not paths:
        ctx.report.error(where, f"tests: no file {name}.swift in a test folder (a folder ending in Tests, under {' or '.join(TEST_FOLDERS)})")
        return
    if method and not any(re.search(rf"\bfunc {re.escape(method)}\s*\(", read_text("", p)) for p in paths):
        ctx.report.error(where, f"tests: {name}.swift has no func {method}()")


def figure_block(data, here, ctx, included):
    alt, shot, caption = data
    report = ctx.report
    if shot not in ctx.shots.get("shots", {}):
        report.error(here, f"shot:{shot} is not in manual/shots.json")
    if not ALT_MIN <= len(alt) <= ALT_MAX:
        report.error(here, f"alternative text has {len(alt)} characters; {ALT_MIN} to {ALT_MAX}")
    if re.search(r"\bscreenshot\b", alt, re.I):
        report.error(here, "alternative text says what the picture shows, never \"screenshot\"")
    if alt.strip().rstrip(".") == caption.strip().rstrip("."):
        report.error(here, "alternative text and caption are the same; the caption is not read twice")
    if TOKEN_RE.search(alt + caption) or re.search(r"[{}*<]", alt + caption):
        report.error(here, "alternative text and captions are plain text")
    literal = f"{alt} {caption}"
    if not included:
        return {"type": "figure"}, literal
    if not ctx.captured(shot):
        report.note(here, f"shot:{shot} is not captured yet, so it is left out (group MP captures it)")
        if ctx.release:
            report.error(here, f"shot:{shot} is not captured")
        return None, literal
    return {"type": "figure", "shot": shot, "image": f"{shot}.heic", "alt": alt, "caption": caption}, literal


def group_lists(blocks):
    """Adjacent steps become one list of steps, and adjacent bullets one list of bullets."""
    out = []
    for block in blocks:
        kind = block["type"]
        if kind in ("step", "bullet"):
            list_type = "steps" if kind == "step" else "bullets"
            item = {"blocks": block["blocks"]} if kind == "step" else {"spans": block["spans"]}
            if out and out[-1]["type"] == list_type:
                out[-1]["items"].append(item)
            else:
                out.append({"type": list_type, "items": [item]})
        else:
            out.append(block)
    return out


def iter_spans(blocks):
    for block in blocks:
        for span in block.get("spans", []):
            yield span
        for item in block.get("items", []):
            for span in item.get("spans", []):
                yield span
            yield from iter_spans(item.get("blocks", []))
        yield from iter_spans(block.get("blocks", []))


def block_text(block):
    kind = block["type"]
    if kind == "heading":
        return block["text"]
    if kind == "figure":
        return block.get("caption", "")
    if kind in ("steps", "bullets"):
        return "\n".join(block_text({"type": "item", **item}) for item in block["items"])
    if "blocks" in block:
        return "\n".join(block_text(part) for part in block["blocks"])
    return spans_text(block.get("spans", []))


# ---------------------------------------------------------------------------------------------
# The whole manual


def fold(text):
    decomposed = unicodedata.normalize("NFKD", text)
    return "".join(c for c in decomposed if not unicodedata.combining(c)).casefold()


def load_manual(root, release=False, report=None):
    """Parses manual/ and returns (documents, report, contexts), each keyed by source language.

    `documents[language]` is the app's document. What the site needs beyond it is on the context:
    `contexts[language].removed` maps each removed topic to its replacement (for the site's stub
    pages), and `contexts[language].settings_places` is manual/settings.json (the words of a
    settings: link). The site builds from this call, so it and the app read one parse.
    """
    report = report or Report()
    documents = {}
    contexts = {}
    if not os.path.isdir(os.path.join(root, "manual")):
        report.error("manual", "missing")
        return documents, report, contexts
    for folder in sorted(os.listdir(os.path.join(root, "manual"))):
        full = os.path.join(root, "manual", folder)
        if os.path.isdir(full) and folder != "shots" and folder not in LANGUAGES:
            report.error(f"manual/{folder}", "only en-US is built in 1.1.0; a translation needs its structure check first")
    for language, catalog_language in LANGUAGES.items():
        ctx = Context(root, catalog_language, report)
        ctx.release = release
        documents[language] = build_document(root, language, ctx)
        contexts[language] = ctx
    return documents, report, contexts


def build_document(root, language, ctx):
    report = ctx.report
    source = read_object(root, "manual/manual.json", report)
    check_gates(ctx)
    groups = source.get("groups", [])
    if not isinstance(groups, list) or not all(isinstance(g, dict) and isinstance(g.get("topics", []), list) for g in groups):
        report.error("manual/manual.json", "\"groups\" is a list of objects, each with a list of topics")
        groups = []
    removed = source.get("removed", {})
    topic_group = {}
    group_ids = set()
    for group in groups:
        gid = group.get("id", "")
        if not ID_RE.match(gid) or gid in group_ids:
            report.error("manual/manual.json", f"group id {gid!r} is missing, malformed or given twice")
        group_ids.add(gid)
        if not group.get("title"):
            report.error("manual/manual.json", f"group {gid!r} has no title")
        for topic_id in group.get("topics", []):
            if topic_id in topic_group:
                report.error("manual/manual.json", f"topic {topic_id!r} is in two groups")
            topic_group[topic_id] = gid
    ctx.planned = set(topic_group)

    folder = os.path.join(root, "manual", language)
    files = sorted(name[:-3] for name in os.listdir(folder) if name.endswith(".md")) if os.path.isdir(folder) else []
    if not files:
        report.error(f"manual/{language}", "no topics")
    for name in files:
        topic = read_topic(root, language, name, report)
        if topic is None:
            continue
        header = topic["header"]
        if header.get("id") != name:
            report.error(topic["path"], f"id {header.get('id')!r} is not the file's name {name!r}")
        if not ID_RE.match(name):
            report.error(topic["path"], "a topic's id is lowercase words with hyphens")
        if name not in topic_group:
            report.error(topic["path"], "the topic is in no group of manual/manual.json")
        gate = header.get("gate")
        if gate and gate not in ctx.gates:
            report.error(topic["path"], f"unknown gate {gate!r} (manual/gates.json)")
        elif gate and ctx.gate_state(gate) == "dropped":
            report.error(topic["path"], f"gate {gate} was dropped: delete the topic")
        topic["included"] = name in topic_group and ctx.gate_included(gate)
        if gate and not topic["included"]:
            report.note(topic["path"], f"left out while gate {gate} is {ctx.gate_state(gate)}")
        if len(set(topic["anchors"])) != len(topic["anchors"]):
            report.error(topic["path"], "two headings have the same anchor")
        ctx.topic_files[name] = topic

    planned_only = sorted(set(topic_group) - set(ctx.topic_files))
    if planned_only:
        message = f"{len(planned_only)} topics of manual/manual.json have no file yet"
        (report.error if ctx.release else report.note)("manual/manual.json", message)

    topics = []
    help_map = {}
    index = []
    entries_seen = {}
    for group in groups:
        for topic_id in group.get("topics", []):
            topic = ctx.topic_files.get(topic_id)
            if topic is None:
                continue
            resolved = resolve_topic(topic, group.get("id"), ctx)
            if resolved is None:
                continue
            topics.append(resolved)
            for screen in resolved["screens"]:
                if screen in help_map:
                    report.error(topic["path"], f"screen {screen} is claimed by {help_map[screen]} too")
                help_map[screen] = topic_id
            for entry in topic["header"].get("index", []):
                item = index_entry(entry, topic, ctx)
                if item is None:
                    continue
                key = fold(item["entry"])
                if key in entries_seen:
                    report.error(topic["path"], f"A to Z entry {item['entry']!r} is also in {entries_seen[key]}")
                entries_seen[key] = topic_id
                index.append(item)
    index.sort(key=lambda item: (fold(item["entry"]), item["entry"]))

    check_settings_places(ctx)
    unused = sorted(set(ctx.facts) - ctx.used_facts)
    for fact in unused:
        report.error("manual/facts.json", f"fact {fact!r} is used by no topic")
    for fact, value in ctx.facts.items():
        if not isinstance(value, dict) or not value.get("text") or not value.get("compare"):
            report.error("manual/facts.json", f"fact {fact!r} needs its text and what ManualFactsTests compares it with (compare)")
        elif value.get("gate") and value["gate"] not in ctx.gates:
            report.error("manual/facts.json", f"fact {fact!r} names an unknown gate")
    check_shots(ctx)
    check_released(root, ctx, removed)
    check_removed(removed, ctx)
    ctx.removed = dict(removed) if isinstance(removed, dict) else {}

    return {
        "format": APP_FORMAT,
        "language": LANGUAGES[language],
        "groups": [group for group in (
            {"id": g.get("id"), "title": g.get("title"), "subtitle": g.get("subtitle", ""),
             "topics": [t for t in g.get("topics", []) if any(x["id"] == t for x in topics)]}
            for g in groups) if group["topics"]],
        "topics": topics,
        "index": index,
        "helpMap": dict(sorted(help_map.items())),
    }


def index_entry(entry, topic, ctx):
    """One A to Z entry: `Entry[ > #anchor][ (see)][ = identifier]`."""
    text, equals, identifier = entry.rpartition(" = ")
    if not equals:
        text, identifier = entry, None
    see = text.endswith(" (see)")
    text = text[:-6].strip() if see else text
    name, sep, anchor = text.partition(" > #")
    item = {"entry": name.strip(), "topic": topic["header"]["id"]}
    if not item["entry"] or re.search(r"[{}\[\]*<>#=]", item["entry"]):
        ctx.report.error(topic["path"], f"A to Z entry {entry!r} is Entry, with > #anchor, (see) or = identifier after it")
        return None
    if identifier is not None and not DOTTED_RE.match(identifier):
        ctx.report.error(topic["path"], f"A to Z entry {entry!r}: {identifier!r} is not a dotted identifier")
        return None
    if sep:
        if see:
            ctx.report.error(topic["path"], f"A to Z entry {entry!r} is a (see) entry or points to a heading, not both")
        if anchor not in topic["anchors"]:
            ctx.report.error(topic["path"], f"A to Z entry {entry!r} points to a heading that isn't there")
            return None
        if not included_anchor(topic, anchor, ctx):
            return None
        item["anchor"] = anchor
    # Looked up only once the entry is in the output: an entry into a pending part may name
    # something the code doesn't have yet.
    if identifier is not None:
        check_identifier(identifier, topic["path"], ctx)
        item["id"] = identifier
    if see:
        item["see"] = True
    return item


def included_anchor(topic, anchor, ctx):
    for kind, data, gate, _ in topic["raw"]:
        if kind == "heading" and data[1] == anchor:
            return ctx.gate_included(gate) if gate in ctx.gates or gate is None else False
    return False


def check_settings_places(ctx):
    where = "manual/settings.json"
    for setting in sorted(ctx.required_settings - set(ctx.settings_places)):
        ctx.report.error(where, f"no entry for {setting}: its English title and place, as Settings search shows them")
    for setting, entry in sorted(ctx.settings_places.items()):
        if setting not in ctx.settings_ids:
            ctx.report.error(where, f"{setting} is no SettingsID raw value")
        if not isinstance(entry, dict) or not isinstance(entry.get("title"), str) or not entry.get("title") \
                or not isinstance(entry.get("place"), str) or not entry["place"].strip():
            ctx.report.error(where, f"{setting} needs its title and its place, as SettingsSearch.place(of:) gives it")
        if setting not in ctx.named_settings:
            ctx.report.error(where, f"{setting} is named by no topic")


def check_gates(ctx):
    if not isinstance(ctx.gates, dict):
        ctx.report.error("manual/gates.json", "is an object of gates")
        ctx.gates = {}
        return
    for name, gate in ctx.gates.items():
        if not ID_RE.match(name):
            ctx.report.error("manual/gates.json", f"gate name {name!r} is lowercase words with hyphens")
        if not isinstance(gate, dict) or gate.get("state") not in GATE_STATES or not gate.get("decides"):
            ctx.report.error("manual/gates.json", f"gate {name!r} needs a state ({', '.join(GATE_STATES)}) and what decides it")
        elif ctx.release and gate["state"] == "pending":
            ctx.report.error("manual/gates.json", f"gate {name!r} is still pending ({gate['decides']})")


def check_shots(ctx):
    report = ctx.report
    shots = ctx.shots.get("shots", {}) if isinstance(ctx.shots, dict) else {}
    devices = ctx.shots.get("devices", {}) if isinstance(ctx.shots, dict) else {}
    if len(shots) > PICTURES_MAX:
        report.error("manual/shots.json", f"{len(shots)} pictures; at most {PICTURES_MAX}")
    used = {}
    for topic in ctx.topic_files.values():
        for kind, data, _, _ in topic["raw"]:
            names = [data[1]] if kind == "figure" else [d[1] for k, d, _ in data if k == "figure"] if kind == "step" else []
            for name in names:
                if name in used:
                    report.error(topic["path"], f"shot:{name} is also used in {used[name]}; each picture is in one place")
                used[name] = topic["path"]
    test_sources = {}
    for name, shot in shots.items():
        if not ID_RE.match(name):
            report.error("manual/shots.json", f"picture name {name!r} is lowercase words with hyphens")
        if not isinstance(shot, dict) or shot.get("device") not in devices or not shot.get("state") or not shot.get("crop"):
            report.error("manual/shots.json", f"picture {name!r} needs a device of \"devices\", its state and its crop")
            continue
        # The rules of design 20.5: what the step names is in the picture (`shows`), and a crop
        # taller than 45% of the screen says why (`whole`).
        shows = shot.get("shows")
        if not (isinstance(shows, list) and shows and all(isinstance(s, str) and s.strip() for s in shows)):
            report.error("manual/shots.json", f"picture {name!r} needs \"shows\": the identifiers of the controls its step names")
        if "whole" in shot and not (isinstance(shot["whole"], str) and shot["whole"].strip()):
            report.error("manual/shots.json", f"picture {name!r}: \"whole\" is the reason in words that the crop is the screen or most of it")
        unknown = sorted(set(shot) - {"device", "state", "crop", "topic", "shows", "whole"})
        if unknown:
            report.error("manual/shots.json", f"picture {name!r} has unknown key(s) {', '.join(unknown)}")
        source = SHOT_TESTS.get(shot["device"], SHOT_TESTS_DEFAULT)
        if source not in test_sources:
            test_sources[source] = read_text(ctx.root, source) if os.path.exists(os.path.join(ctx.root, source)) else ""
        test = "testManualShot" + "".join(part.capitalize() for part in name.split("-"))
        if not re.search(r"\bfunc\s+" + re.escape(test) + r"\s*\(", test_sources[source]):
            report.error("manual/shots.json", f"picture {name!r} has no test {test} in {source}")
        if name not in used:
            # MW writes a picture's step after MP lists it (design, 20.5); only a release needs each one used.
            if ctx.release:
                report.error("manual/shots.json", f"picture {name!r} is used by no topic")
            else:
                report.note("manual/shots.json", f"picture {name!r} is used by no topic yet")
    # The captured files (design, 11.3).
    manifest_shots = ctx.manifest.get("shots", {})
    if not isinstance(manifest_shots, dict) or not all(isinstance(e, dict) for e in manifest_shots.values()):
        report.error("manual/shots/manifest.json", "\"shots\" maps each picture to an object")
        manifest_shots = {}
    folder = os.path.join(ctx.root, "manual/shots")
    if os.path.isdir(folder):
        for file_name in sorted(os.listdir(folder)):
            if file_name.endswith(".png") and file_name[:-4] not in shots:
                report.error(f"manual/shots/{file_name}", "is in no entry of manual/shots.json")
    version = marketing_version(ctx.root)
    if manifest_shots and ctx.release and ctx.manifest.get("appVersion") != version:
        report.error("manual/shots/manifest.json", f"captured for {ctx.manifest.get('appVersion')}, not {version}")
    images = os.path.join(ctx.root, APP_IMAGES)
    total = 0
    for name, entry in sorted(manifest_shots.items()):
        crop = entry.get("crop")
        if not (isinstance(crop, dict) and set(crop) == {"x", "y", "width", "height"}
                and all(isinstance(v, int) and not isinstance(v, bool) and v >= 0 for v in crop.values())
                and crop["width"] > 0 and crop["height"] > 0):
            report.error("manual/shots/manifest.json", f"{name} needs its crop: x, y, width and height in pixels "
                                                       "of the capture, whole numbers")
        for kind, path in (("png", f"manual/shots/{name}.png"), ("heic", f"{APP_IMAGES}/{name}.heic")):
            full = os.path.join(ctx.root, path)
            if not os.path.exists(full):
                report.error(path, "missing; the manifest lists it")
                continue
            with open(full, "rb") as handle:
                data = handle.read()
            if hashlib.sha256(data).hexdigest() != entry.get(kind):
                report.error(path, "its SHA-256 is not the manifest's; capture again with scripts/capture-manual-shots.sh")
            if kind == "heic":
                total += len(data)
                if len(data) > PICTURE_BYTES_MAX:
                    report.error(path, f"{len(data)} bytes; a picture is at most {PICTURE_BYTES_MAX}")
    if os.path.isdir(images):
        for file_name in sorted(os.listdir(images)):
            if file_name.endswith(".heic") and file_name[:-5] not in manifest_shots:
                report.error(f"{APP_IMAGES}/{file_name}", "is not in manual/shots/manifest.json")
    if total > PICTURES_BYTES_MAX:
        report.error(APP_IMAGES, f"{total} bytes of pictures; at most {PICTURES_BYTES_MAX}")


def read_released(root):
    lines = read_text(root, "manual/released-ids.txt").split("\n")
    return [line.strip() for line in lines if line.strip() and not line.startswith("#")]


def check_released(root, ctx, removed):
    """An identifier that shipped never changes (8.6, step 3)."""
    if not os.path.exists(os.path.join(root, "manual/released-ids.txt")):
        ctx.report.error("manual/released-ids.txt", "missing")
        return
    for line in read_released(root):
        topic_id, _, anchor = line.partition("#")
        topic = ctx.topic_files.get(topic_id)
        if topic is None:
            if topic_id not in removed:
                ctx.report.error("manual/released-ids.txt", f"{topic_id} shipped and has no topic; keep it, or list it "
                                                            "under \"removed\" in manual/manual.json with its replacement")
            continue
        if anchor and anchor not in topic["anchors"]:
            ctx.report.error("manual/released-ids.txt", f"{line} shipped, and {topic_id} has no heading #{anchor} now")


def check_removed(removed, ctx):
    if not isinstance(removed, dict):
        ctx.report.error("manual/manual.json", "\"removed\" maps a removed topic to its replacement")
        return
    for old, new in removed.items():
        if old in ctx.topic_files:
            ctx.report.error("manual/manual.json", f"{old} is listed as removed but still has a file")
        if new not in ctx.topic_files:
            ctx.report.error("manual/manual.json", f"the replacement of {old}, {new!r}, is not a topic")


def compact(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


# The app's file format (manual/FORMAT.md, "The app's file"). Format 2 leaves out what the reader
# never reads, to stay within the text budget (design, 13): each topic's hash, kind, platforms
# and since (the site's pages, built from the same parse, keep them), empty lists and a null
# need; a span that is only words is a plain string, and a paragraph of one such span is its
# `text`.
APP_FORMAT = 2
APP_OMITTED_KEYS = ("hash", "kind", "platforms", "since")


def app_span(span):
    return span["text"] if set(span) == {"text"} else span


def app_block(block):
    if block["type"] == "paragraph" and len(block["spans"]) == 1 and set(block["spans"][0]) == {"text"}:
        return {"type": "paragraph", "text": block["spans"][0]["text"]}
    out = dict(block)
    if "spans" in out:
        out["spans"] = [app_span(span) for span in out["spans"]]
    if "items" in out:
        out["items"] = [
            {**item, **({"spans": [app_span(s) for s in item["spans"]]} if "spans" in item else {}),
             **({"blocks": [app_block(b) for b in item["blocks"]]} if "blocks" in item else {})}
            for item in out["items"]]
    return out


def app_topic(topic):
    """A topic as the app's file writes it: the reader's fields only (APP_OMITTED_KEYS)."""
    out = {}
    for key, value in topic.items():
        if key in APP_OMITTED_KEYS or value is None or value == []:
            continue
        out[key] = [app_block(block) for block in value] if key == "blocks" else value
    return out


def serialize(document):
    """The app's file: compact JSON, with each topic on a line of its own so a diff shows which
    topics changed (manual/FORMAT.md, "The app's file"), each topic as `app_topic` writes it."""
    head = [f"{compact(key)}:{compact(value)}" for key, value in document.items() if key != "topics"]
    topics = ",\n".join(compact(app_topic(topic)) for topic in document["topics"])
    return "{" + ",\n".join(head) + ',\n"topics":[\n' + topics + "\n]}\n"


def app_file(language):
    return f"{APP_DIR}/{LANGUAGES[language]}.lproj/manual.json"


# ---------------------------------------------------------------------------------------------
# Commands


def command_build(args):
    documents, report, contexts = load_manual(args.root)
    print_report(report)
    if report.errors:
        return 1
    for language, document in documents.items():
        text = serialize(document)
        path = os.path.join(args.root, app_file(language))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as handle:
            handle.write(text.encode("utf-8"))
        print(f"wrote {app_file(language)}: {len(document['topics'])} topics, {len(text.encode('utf-8'))} bytes")
    if args.record_released:
        # Only a manual that passes the release check is recorded as released.
        print("the release check, before recording what is released:")
        if command_check(argparse.Namespace(root=args.root, release=True, site=None, touched=None)) != 0:
            print("not recorded: the release check failed; manual/released-ids.txt is unchanged")
            return 1
        listed = set(read_released(args.root))
        new = []
        for document in documents.values():
            for topic in document["topics"]:
                for item in [topic["id"]] + [f"{topic['id']}#{b['anchor']}" for b in topic["blocks"] if b["type"] == "heading"]:
                    if item not in listed:
                        new.append(item)
                        listed.add(item)
        with open(os.path.join(args.root, "manual/released-ids.txt"), "a", encoding="utf-8") as handle:
            for item in new:
                handle.write(item + "\n")
        print(f"added {len(new)} identifiers to manual/released-ids.txt")
    return 0


def check_awaiting(root, report):
    """A release has no topic still awaited: the coverage test's awaiting lists are empty
    (docs/TESTING.md, "Help in the app"). Group MW empties them as it names each identifier."""
    source = read_text(root, COVERAGE_TESTS)
    for name in ("awaitingTopics", "awaitingScreens"):
        match = re.search(r"static let " + name + r"\b[^=]*=\s*\[(.*?)\]", source, re.S)
        waiting = re.findall(r'"([^"]+)"', re.sub(r"//[^\n]*", "", match.group(1))) if match else []
        if waiting:
            report.error(COVERAGE_TESTS, f"{name} still lists {len(waiting)} identifier(s) no topic covers: "
                                         f"{', '.join(waiting[:5])}{'…' if len(waiting) > 5 else ''}")


# Names the app no longer shows (docs/design/release-1.1-final.md, sections 15 and 16). Each may
# stay as a topic's search keyword, as an A to Z entry marked (see), and as a Voice Control input
# label on the line after a "manual-check: former name" comment; anywhere else a person would read
# it.
FORMER_NAMES = {"Pro Tools": "Manual Tools", "How to Use nope.": "Quick Start"}
FORMER_NAME_MARK = "manual-check: former name"
# A string the code shows: the key of Text(...), String(localized:), LocalizedStringKey(...) or
# LocalizedStringResource(...), Text(verbatim:), or a defaultValue. A translator's comment is not
# shown and may name the former name.
SHOWN_STRING_RE = re.compile(
    r'(?:\b(?:Text|String|LocalizedStringKey|LocalizedStringResource)\(\s*(?:localized:\s*|verbatim:\s*)?|defaultValue:\s*)"((?:[^"\\]|\\.)*)"')
# Code that ships: the app's and the modules' sources, not their tests.
SHOWN_CODE_FOLDERS = ("Sources", "App")


def check_former_names(root, report):
    """Fails on a former name a person would read: in a topic, or in a string the code shows."""
    for language in LANGUAGES:
        folder = os.path.join(root, "manual", language)
        if not os.path.isdir(folder):
            continue
        for name in sorted(os.listdir(folder)):
            if name.endswith(".md"):
                check_topic_former_names(os.path.join("manual", language, name), read_text(root, os.path.join("manual", language, name)), report)
    for top in SHOWN_CODE_FOLDERS:
        for directory, folders, names in os.walk(os.path.join(root, top)):
            folders[:] = sorted(f for f in folders if not f.endswith("Tests"))
            for name in sorted(names):
                if name.endswith(".swift"):
                    full = os.path.join(directory, name)
                    check_code_former_names(os.path.relpath(full, root), read_text("", full), report)


def check_topic_former_names(where, text, report):
    lines = text.split("\n")
    in_header = bool(lines) and lines[0].strip() == "---"
    for number, line in enumerate(lines, 1):
        if in_header and number > 1 and line.strip() == "---":
            in_header = False
            continue
        for old, new in FORMER_NAMES.items():
            if old.lower() not in line.lower():
                continue
            if in_header and line.startswith("keywords:"):
                continue
            if in_header and line.startswith("index:"):
                entries = [e for e in line[len("index:"):].split(";") if old.lower() in e.lower()]
                if all(re.search(r"\(see\)", e) for e in entries):
                    continue
                report.error(f"{where}:{number}", f"the A to Z names '{old}' only as a (see) entry pointing to {new}")
                continue
            report.error(f"{where}:{number}", f"'{old}' is now '{new}'; it may stay only as a keyword or a (see) entry")


def check_code_former_names(where, text, report):
    lines = text.split("\n")
    for number, line in enumerate(lines, 1):
        if number > 1 and FORMER_NAME_MARK in lines[number - 2]:
            continue
        for value in SHOWN_STRING_RE.findall(line):
            for old, new in FORMER_NAMES.items():
                if old in value:
                    report.error(f"{where}:{number}", f"shows '{old}', which is now '{new}' (or mark a Voice Control input label with // {FORMER_NAME_MARK})")


def command_check(args):
    documents, report, contexts = load_manual(args.root, release=args.release)
    check_former_names(args.root, report)
    if args.release:
        check_awaiting(args.root, report)
    app_dir = os.path.join(args.root, APP_DIR)
    for language, document in documents.items():
        text = serialize(document)
        size = len(text.encode("utf-8"))
        if size > TEXT_BYTES_MAX:
            report.error(app_file(language), f"{size} bytes; the text is at most {TEXT_BYTES_MAX} for each language")
        path = os.path.join(args.root, app_file(language))
        # Bytes, not text: a file with other line ends is not the file the build writes.
        committed = None
        if os.path.exists(path):
            with open(path, "rb") as handle:
                committed = handle.read()
        if committed is None:
            report.error(app_file(language), "missing: run scripts/build-manual.py")
        elif committed != text.encode("utf-8"):
            report.error(app_file(language), "is not what manual/ builds: run scripts/build-manual.py")
        if args.site:
            check_site(args.site, document, report)
    built = {f"{LANGUAGES[language]}.lproj" for language in documents}
    if os.path.isdir(app_dir):
        for folder in sorted(os.listdir(app_dir)):
            stale = os.path.join(app_dir, folder, "manual.json")
            if folder.endswith(".lproj") and folder not in built and os.path.exists(stale):
                report.error(f"{APP_DIR}/{folder}/manual.json", "no folder of manual/ builds it any more: delete it")
    if args.touched:
        print_touched(args.root, args.touched, contexts)
    print_report(report)
    if report.errors:
        print(f"manual check failed: {len(report.errors)} problem(s)")
        return 1
    topics = sum(len(d["topics"]) for d in documents.values())
    print(f"manual checks passed: {topics} topic(s) in the output" + (" (release)" if args.release else ""))
    return 0


def check_site(site, document, report):
    """Every topic of the app's file has a page on the site with the same text hash, and the reverse."""
    help_dir = os.path.join(site, "help")
    expected = {topic["id"]: topic["hash"] for topic in document["topics"]}
    found = {}
    if os.path.isdir(help_dir):
        for name in sorted(os.listdir(help_dir)):
            page = os.path.join(help_dir, name, "index.html")
            if not os.path.exists(page):
                continue
            match = re.search(r'<meta name="manual-hash" content="([0-9a-f]{64})"', read_text("", page))
            if match:
                found[name] = match.group(1)
    for topic_id, digest in expected.items():
        if topic_id not in found:
            report.error(f"site help/{topic_id}/", "no page with a manual-hash for this topic")
        elif found[topic_id] != digest:
            report.error(f"site help/{topic_id}/", "its text hash is not the app's: the site was built from other source")
    for topic_id in sorted(set(found) - set(expected)):
        report.error(f"site help/{topic_id}/", "a topic page the app's file doesn't have")


def print_touched(root, base, contexts):
    """The topics a diff touches (design, 14.2). Never fails."""
    try:
        diff = subprocess.run(["git", "-C", root, "diff", "-U0", f"{base}...HEAD"], capture_output=True,
                              text=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError) as problem:
        print(f"--touched: git diff {base}...HEAD failed ({problem}); nothing listed")
        return
    files = set(re.findall(r"^\+\+\+ b/(.+)$|^--- a/(.+)$", diff, re.M))
    files = {a or b for a, b in files}
    # Changed lines, outside the app's built file, which holds every topic's text.
    changed_lines = []
    current = None
    for line in diff.split("\n"):
        if line.startswith("diff --git "):
            current = line.rsplit(" b/", 1)[-1]
        elif line[:1] in "+-" and not line.startswith(("+++", "---")) and not (current or "").startswith(APP_DIR + "/"):
            changed_lines.append(line)
    changed = "\n".join(changed_lines)
    def base_catalog(path):
        shown = subprocess.run(["git", "-C", root, "show", f"{base}:{path}"], capture_output=True, text=True)
        try:
            return json.loads(shown.stdout) if shown.returncode == 0 else None
        except ValueError:
            return None

    touched = []
    for language, ctx in contexts.items():
        before = load_catalogs(root, LANGUAGES[language], Report(), read=base_catalog)
        for topic_id, topic in sorted(ctx.topic_files.items()):
            header = topic["header"]
            reasons = []
            if topic["path"] in files:
                reasons.append("its file")
            for entry in header.get("tests", []):
                name = entry.split("/")[0]
                if any(os.path.basename(f) == f"{name}.swift" for f in files):
                    reasons.append(f"test {name}")
            for key in ("settings", "controls", "screens"):
                for identifier in header.get(key, []):
                    if code_needle(identifier) in changed:
                        reasons.append(f"{key[:-1] if key != 'settings' else 'setting'} {identifier}")
            keys = set()
            for _, data, _, _ in topic["raw"]:
                texts = [data] if isinstance(data, str) else [d for _, d, _ in data if isinstance(d, str)] if isinstance(data, list) else []
                for text in texts:
                    keys.update(ui_key(key) for kind, key, _, _ in TOKEN_RE.findall(text) if kind == "ui")
            for prefix, key in sorted(keys):
                if before.get(prefix, {}).get(key) != ctx.catalogs.get(prefix, {}).get(key):
                    reasons.append(f"string {key!r} (its English value changed)")
                elif json.dumps(key, ensure_ascii=False) in changed:
                    reasons.append(f"string {key!r}")
            if reasons:
                touched.append(f"{topic_id}: {', '.join(reasons)}")
    print(f"topics touched since {base}: {len(touched)}")
    for line in touched:
        print(f"  {line}")


def print_report(report):
    for note in report.notes:
        print(f"note: {note}")
    for error in report.errors:
        print(f"error: {error}")


def main(argv=None):
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    build = sub.add_parser("build", help="write the app's file from manual/")
    build.add_argument("--root", default=here)
    build.add_argument("--record-released", action="store_true",
                       help="also add every topic and heading in the output to manual/released-ids.txt (at a release)")
    check = sub.add_parser("check", help="check manual/ and the committed file")
    check.add_argument("--root", default=here)
    check.add_argument("--release", action="store_true", help="also fail on pending gates, missing topics and pictures")
    check.add_argument("--site", help="a built site to compare with the app's file")
    check.add_argument("--touched", metavar="BASE", help="list the topics a diff since BASE touches")
    args = parser.parse_args(argv)
    args.root = os.path.abspath(args.root)
    return command_build(args) if args.command == "build" else command_check(args)


if __name__ == "__main__":
    sys.exit(main())
