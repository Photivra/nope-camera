"""Checks that translator comments are the same in the Swift code and in the String Catalogs.

The catalogs are what a translator reads. Xcode copies the code's comment into an entry it
manages, over what the catalog says, and leaves an entry marked "manual" as it is, so the two
drift apart either way (issue #290). This check reads the code itself, so it runs without Xcode.
It covers every string the code gives a `comment:`; a string without one has only the catalog's
comment, which localization_check.py requires.

A string used in several places with different comments has all of them in the catalog, one per
line, as Xcode writes them. The order of those lines is not checked.

Usage: catalog_comments.py [root]
"""
import json
import os
import re
import sys

# Where Swift code is. A string with a comment in a folder CATALOG_FOLDERS doesn't name fails, so
# a new target is added there.
SOURCE_FOLDERS = ("App", "Examples", "Sources")
BUILD_FOLDERS = {".build", "DerivedData"}
# The folder that holds the catalogs of each folder's code (docs/ARCHITECTURE.md, "Repository
# layout").
CATALOG_FOLDERS = {
    "App/NopeUI": "App/NopeUIResources",
    "App/NopeApp": "App/Shared",
    "App/NopeControls": "App/Shared",
    "App/NopeCaptureExtension": "App/Shared",
    "App/Shared": "App/Shared",
    "App/NopeWatch": "App/NopeWatch",
    "Examples/ExampleCamera/ExampleCamera": "Examples/ExampleCamera/ExampleCamera",
}
DEFAULT_TABLE = "Localizable"
# Stands for a value in a string: an interpolation in the code, a format specifier in a key.
VALUE = "\0"
SPECIFIER = re.compile(r"%(?:%|(?:\d+\$)?[-+0#]*\d*(?:\.\d+)?(?:hh|h|ll|l|q|z|t|j|L)?[@dDiuUxXoOfFeEgGaAcCsSp])")
ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "0": "\0", '"': '"', "'": "'", "\\": "\\"}
OPENING = {"(": ")", "[": "]", "{": "}"}
STRING_START = re.compile(r'(#*)("""|")')
WORD = re.compile(r"\w+")


class SourceError(Exception):
    """Swift source this reader can't follow."""


class Reader:
    """Reads Swift source into nested groups of tokens.

    A token is (kind, value, line): "word" and "mark" hold their text, "string" the text with
    VALUE for each interpolation, and "group" (its opening bracket, its tokens). The code inside
    an interpolation is read too, into `interpolations`.
    """

    def __init__(self, source):
        self.source = source
        self.position = 0
        self.interpolations = []

    def line(self):
        """The current line number, from 1."""
        return self.source.count("\n", 0, self.position) + 1

    def tokens(self, closing=None):
        """The tokens up to a closing bracket, or to the end of the source."""
        found = []
        source = self.source
        while self.position < len(source):
            character = source[self.position]
            start = self.position
            string = STRING_START.match(source, self.position)
            word = WORD.match(source, self.position)
            if character.isspace():
                self.position += 1
            elif source.startswith("//", start):
                end = source.find("\n", start)
                self.position = len(source) if end < 0 else end
            elif source.startswith("/*", start):
                self.skip_block_comment()
            elif string:
                line = self.line()
                found.append(("string", self.string(string), line))
            elif word:
                self.position = word.end()
                found.append(("word", word.group(), None))
            elif character in OPENING:
                line = self.line()
                self.position += 1
                found.append(("group", (character, self.tokens(OPENING[character])), line))
            elif character == closing:
                self.position += 1
                return found
            else:
                self.position += 1
                found.append(("mark", character, None))
        if closing:
            raise SourceError(f"no closing {closing}")
        return found

    def skip_block_comment(self):
        """Moves past a block comment; Swift's nest."""
        depth = 0
        for mark in re.compile(r"/\*|\*/").finditer(self.source, self.position):
            depth += 1 if mark.group() == "/*" else -1
            if depth == 0:
                self.position = mark.end()
                return
        raise SourceError("a block comment does not end")

    def string(self, start):
        """The text of the string literal that starts here."""
        hashes, quotes = start.groups()
        end, escape = quotes + hashes, "\\" + hashes
        source, text = self.source, []
        self.position = start.end()
        while not source.startswith(end, self.position):
            if self.position >= len(source):
                raise SourceError("a string does not end")
            if not source.startswith(escape, self.position):
                text.append(source[self.position])
                self.position += 1
                continue
            self.position += len(escape)
            character = source[self.position:self.position + 1]
            self.position += 1
            if character == "(":
                self.interpolations.append(self.tokens(")"))
                text.append(VALUE)
            elif character == "u":
                digits = re.compile(r"\{([0-9A-Fa-f]+)\}").match(source, self.position)
                if not digits:
                    raise SourceError("a \\u escape has no digits")
                text.append(chr(int(digits.group(1), 16)))
                self.position = digits.end()
            elif character == "\n":  # A line that ends in a backslash continues on the next one.
                text.append("\\\n")
            elif character in ESCAPES:
                text.append(ESCAPES[character])
            else:
                raise SourceError(f"unknown escape \\{character}")
        self.position += len(end)
        return unindented("".join(text)) if quotes == '"""' else "".join(text)


def unindented(text):
    """A multi-line literal's text without its first line break, last line and indentation."""
    lines = text.split("\n")[1:]
    indentation = lines.pop() if lines else ""
    return "\n".join(line.removeprefix(indentation) for line in lines).replace("\\\n", "")


def arguments(tokens):
    """A call's arguments, as (label or None, tokens)."""
    parts, part = [], []
    for token in tokens:
        if token[:2] == ("mark", ","):
            parts.append(part)
            part = []
        else:
            part.append(token)
    parts.append(part)
    return [(part[0][1], part[2:]) if len(part) > 1 and part[0][0] == "word" and part[1][:2] == ("mark", ":")
            else (None, part) for part in parts]


def strings_in(tokens):
    """The string literals directly in an argument: one, or the choices of a `? :`."""
    return [value for kind, value, _ in tokens if kind == "string"]


def commented_strings(source):
    """Every string the source gives a comment, as (line, table, key, comment)."""
    reader = Reader(source)
    pending = [reader.tokens()]
    pending += reader.interpolations
    found = []
    while pending:
        for kind, value, line in pending.pop():
            if kind != "group":
                continue
            bracket, inner = value
            pending.append(inner)
            call = arguments(inner) if bracket == "(" else []
            labels = dict(reversed(call))
            comment = strings_in(labels.get("comment", []))
            if len(comment) != 1:
                continue
            table = strings_in(labels.get("tableName", labels.get("table", [])))
            keys = strings_in(call[0][1])
            found += [(line, table[0] if table else DEFAULT_TABLE, key, comment[0]) for key in keys]
    return sorted(found)


def pattern(key, in_code):
    """A key with VALUE for each value, the same for the code's text and the catalog's key.

    The catalog holds a literal % as %% only where the string has values, so both read as %.
    """
    def replacement(match):
        return "%" if match.group() == "%%" else VALUE
    return key.replace("%%", "%") if in_code and VALUE in key else SPECIFIER.sub(replacement, key)


def swift_files(root):
    """The paths of the Swift files under the root's source folders, relative to it, sorted."""
    found = []
    for folder in SOURCE_FOLDERS:
        for parent, folders, names in os.walk(os.path.join(root, folder)):
            folders[:] = [name for name in folders if name not in BUILD_FOLDERS]
            found += [os.path.relpath(os.path.join(parent, name), root) for name in names if name.endswith(".swift")]
    return sorted(found)


def catalog_folder(name):
    """The folder of a source file's catalogs, or None."""
    return next((catalogs for folder, catalogs in CATALOG_FOLDERS.items() if name.startswith(folder + "/")), None)


def catalog_entries(path):
    """A catalog's (key, comment) pairs by pattern; none where there is no such catalog."""
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as handle:
        strings = json.load(handle)["strings"]
    entries = {}
    for key, entry in strings.items():
        entries.setdefault(pattern(key, in_code=False), []).append((key, entry.get("comment", "")))
    return entries


def collected(root):
    """The code's comments for each string, as {(catalog, pattern): {comment: place}}, and failures."""
    uses, failures = {}, []
    for name in swift_files(root):
        with open(os.path.join(root, name), encoding="utf-8") as handle:
            source = handle.read()
        try:
            strings = commented_strings(source)
        except SourceError as error:
            failures.append(f"{name}: can't read the source: {error}")
            continue
        folder = catalog_folder(name)
        if strings and not folder:
            failures.append(f"{name}: has strings, but CATALOG_FOLDERS names no catalogs for its folder")
            continue
        for line, table, key, comment in strings:
            places = uses.setdefault((f"{folder}/{table}.xcstrings", pattern(key, in_code=True)), {})
            places.setdefault(comment, f"{name}:{line}")
    return uses, failures


def failures_in(root):
    """Every string whose comment in the catalog is not the code's."""
    uses, failures = collected(root)
    catalogs = {catalog: catalog_entries(os.path.join(root, catalog)) for catalog, _ in uses}
    for (catalog, text), places in uses.items():
        entries = catalogs[catalog].get(text, [])
        place = ", ".join(places.values())
        shown = text.replace(VALUE, "%@")
        if not entries:
            failures.append(f"{place}: '{shown}' is not in {catalog}")
        wanted = {line for comment in places for line in comment.split("\n")}
        for key, comment in entries:
            if set(comment.split("\n")) != wanted:
                failures.append(f"{place}: the comment on '{key}' is not the one in {catalog}\n"
                                f"  code:    {' | '.join(places)}\n  catalog: {comment}")
    return failures


def main(root):
    """Prints the failures and returns the exit status."""
    failures = failures_in(root)
    for failure in failures:
        print(f"catalog comments: {failure}")
    if failures:
        print(f"{len(failures)} failure{'s' if len(failures) > 1 else ''}. Give the code and the catalog the same comment.")
        return 1
    print("catalog comment checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "."))
