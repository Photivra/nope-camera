#!/usr/bin/env python3
"""Lists the metadata names an iOS SDK declares, and says which are new since the committed list.

A release step (docs/TESTING.md, "Entry sweep"; docs/RELEASING.md): on each iOS beta and before
each release, a name the SDK gained is an entry iOS may start writing into a photo or a video. Each
new name is placed (allowed with a switch, left out, or neither) before the list is written again.

  scripts/sdk_metadata_keys.py            compare the newest installed SDK with the committed list
  scripts/sdk_metadata_keys.py --write    write the committed list from that SDK
  --sdk DIR                               an SDK folder instead of `xcrun --sdk iphoneos --show-sdk-path`
  --list FILE                             the list's file instead of security/sdk-metadata-keys.txt

The names are the constants of ImageIO's image properties (`kCGImageProperty...`) and of
AVFoundation's metadata keys, identifiers and key spaces (`AVMetadata...`), read from the SDK's
public headers. Only names are read: no value and no documentation text.

Exit status: 0 when the SDK declares no name the list lacks, 1 when it does, 2 when the SDK or the
list can't be read. Standard library only.
"""
import argparse
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LIST = "security/sdk-metadata-keys.txt"
# The headers that declare the names, under an SDK's System/Library/Frameworks.
HEADERS = (
    "ImageIO.framework/Headers/CGImageProperties.h",
    "AVFoundation.framework/Headers/AVMetadataFormat.h",
    "AVFoundation.framework/Headers/AVMetadataIdentifiers.h",
)
NAME = re.compile(r"\b(kCGImageProperty\w+|AVMetadata\w+)\b")
# The headers' type names, which are not entries.
TYPES = {"AVMetadataKey", "AVMetadataKeySpace", "AVMetadataIdentifier", "AVMetadataFormat", "AVMetadataExtraAttributeKey",
         "AVMetadataItem", "AVMetadataObject"}


def names_in(text):
    """The metadata names a header's text declares."""
    return set(NAME.findall(text)) - TYPES


def sdk_names(sdk):
    """Every metadata name of an SDK's headers. Raises FileNotFoundError when a header is missing."""
    found = set()
    for header in HEADERS:
        found |= names_in((pathlib.Path(sdk) / "System/Library/Frameworks" / header).read_text(encoding="utf-8", errors="replace"))
    return found


def sdk_version(sdk):
    """The SDK's version from its folder's name, such as 27.3 for iPhoneOS27.3.sdk; empty when it has none."""
    match = re.search(r"(\d+(?:\.\d+)*)\.sdk$", pathlib.Path(sdk).resolve().name)
    return match.group(1) if match else ""


def read_list(path):
    """The committed names: one on each line; a line that starts with # is a comment."""
    return {line.strip() for line in pathlib.Path(path).read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.startswith("#")}


def list_text(names, version):
    """The list's file: a comment naming the SDK, then the names in order."""
    head = ["# The metadata names of the iOS SDK's public headers (ImageIO image properties, AVFoundation",
            "# metadata keys and identifiers), written by scripts/sdk_metadata_keys.py --write. Never edited by",
            "# hand: a new name is placed in the package's lists first (docs/TESTING.md, \"Entry sweep\").",
            f"# SDK: iPhoneOS {version}" if version else "# SDK: unknown version"]
    return "\n".join(head + sorted(names)) + "\n"


def default_sdk():
    """The newest installed iPhoneOS SDK, from xcrun; None where there is no Xcode."""
    try:
        result = subprocess.run(["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], capture_output=True, text=True)
    except OSError:
        return None
    return result.stdout.strip() if result.returncode == 0 and result.stdout.strip() else None


def main(arguments, out=sys.stdout, find_sdk=default_sdk):
    parser = argparse.ArgumentParser(description="The iOS SDK's metadata names against the committed list.")
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--sdk")
    parser.add_argument("--list", default=str(ROOT / LIST))
    options = parser.parse_args(arguments)
    sdk = options.sdk or find_sdk()
    if not sdk:
        print("sdk-metadata-keys: no iPhoneOS SDK found (needs Xcode, or --sdk DIR)", file=out)
        return 2
    try:
        names = sdk_names(sdk)
    except OSError as error:
        print(f"sdk-metadata-keys: {sdk}: a header can't be read ({error.filename})", file=out)
        return 2
    version = sdk_version(sdk)
    if options.write:
        pathlib.Path(options.list).write_text(list_text(names, version), encoding="utf-8")
        print(f"sdk-metadata-keys: wrote {len(names)} names of iPhoneOS {version or 'SDK'}", file=out)
        return 0
    try:
        known = read_list(options.list)
    except OSError:
        print(f"sdk-metadata-keys: {options.list} can't be read: write it with --write", file=out)
        return 2
    added, removed = sorted(names - known), sorted(known - names)
    for name in removed:
        print(f"sdk-metadata-keys: no longer in the SDK: {name}", file=out)
    for name in added:
        print(f"sdk-metadata-keys: new in iPhoneOS {version or 'SDK'}: {name}", file=out)
    if added:
        print(f"sdk-metadata-keys: {len(added)} new name(s). Place each one in the package's lists, then run --write", file=out)
        return 1
    print(f"sdk-metadata-keys: no new names in iPhoneOS {version or 'SDK'} ({len(names)} names)", file=out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
