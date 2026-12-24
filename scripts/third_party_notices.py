"""Writes or checks the third-party license texts bundled in the app.

Usage: third_party_notices.py <repo-root> --swift-checkouts <dir> [--write]
       third_party_notices.py <repo-root> --output <folder> --app-name <name>

  --swift-checkouts <dir>  SwiftPM's checkouts folder at the Package.resolved pins. Writes or
                           checks App/NopeUIResources/THIRD-PARTY-NOTICES.txt and
                           App/NopeUIResources/C2PA-LIBRARY-LICENSES.txt, and fails if a
                           checkout has C code outside the targets this file covers.
                           C2PA-LIBRARY-LICENSES.txt is c2pa-swift-offline's THIRD-PARTY-LICENSES.txt
                           (the crates and Rust standard library compiled into the C2PA library,
                           checked against that build by c2pa-swift-offline's own CI) with this app's
                           opening sentence.
  --write                  update the files instead of checking them.
  --output <folder>        for another app built on the package, such as Examples/ExampleCamera:
                           writes THIRD-PARTY-NOTICES.txt and C2PA-LIBRARY-LICENSES.txt into
                           <folder>, made from the checked copies in App/NopeUIResources/ with
                           --app-name in place of Photivra Nope Camera's name in their opening
                           sentence. Every license text and notice is kept as it is. Reads those
                           two files only; fails if the name isn't where it is expected or if
                           Photivra Nope Camera's name is left anywhere. Used alone.

The build workflow's release-checks job runs it. Reads only, apart from --write; makes no
network requests. Run with python3 -I.
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys

RULE = "=" * 72
RESOURCES = "App/NopeUIResources"
# The C targets of the Swift packages, all in swift-crypto: BoringSSL, its shims, and XKCP
# (not linked into the app; THIRD_PARTY.md). Any other C code in a checkout fails the check.
KNOWN_C_TARGETS = {("swift-crypto", "CCryptoBoringSSL"), ("swift-crypto", "CCryptoBoringSSLShims"),
                   ("swift-crypto", "CXKCP"), ("swift-crypto", "CXKCPShims")}
C_SOURCE = (".c", ".cc", ".cpp", ".h", ".inc", ".S", ".s", ".m", ".mm")
# BoringSSL files without the Apache header that are not generated (gen/, fips_known_values.inc) or
# fiat code (third_party/fiat/): each is named in the BoringSSL entry, with the lines that entry
# relies on (the attribution, and the guard that builds it only for 32-bit Arm Linux; the header
# guard of a file without any notice). Any other file without the header fails the check.
BORINGSSL_HEADERLESS = {
    "crypto/poly1305/poly1305_arm_asm.S": ("#if defined(__arm__) && defined(__linux__)",
                                           "taken from the public domain, neon2 version in"),
    "crypto/armv8_feature_parsing.h": ("#ifndef OPENSSL_CRYPTO_CPU_ARMV8_FEATURE_PARSING_H",),
    "include/CCryptoBoringSSL.h": ("Copyright (c) 2019 Apple Inc. and the SwiftCrypto project authors",),
}


def read(path):
    with open(path, encoding="utf-8", errors="replace") as handle:
        return handle.read().replace("\r\n", "\n")


def run(args, cwd=None):
    return subprocess.run(args, cwd=cwd, check=True, capture_output=True, text=True).stdout


class Texts:
    """License texts, each printed once and referred to by number."""

    def __init__(self):
        self.order, self.by_key = [], {}

    def add(self, text, origin):
        key = hashlib.sha256(" ".join(text.split()).encode()).hexdigest()
        if key not in self.by_key:
            self.by_key[key] = (len(self.order) + 1, text.strip("\n"), origin)
            self.order.append(key)
        return self.by_key[key][0]

    def render(self):
        out = []
        for key in self.order:
            number, text, origin = self.by_key[key]
            out += [RULE, f"[{number}] from {origin}", RULE, "", text, ""]
        return out


def numbered(numbers):
    return ", ".join(f"[{n}]" for n in numbers)


def finish(path, lines, write, hint):
    new = "\n".join(lines).rstrip("\n") + "\n"
    name = os.path.relpath(path, ROOT)
    if write:
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(new)
        print(f"notices: updated {name} ({len(new.encode())} bytes)")
        return 0
    if not os.path.exists(path) or read(path) != new:
        print(f"notices: {name} is out of date; {hint}")
        return 1
    print(f"notices: {name} matches")
    return 0


# c2pa-swift-offline's opening sentence of THIRD-PARTY-LICENSES.txt, and this app's in its place.
C2PA_OFFLINE_OPENING = "C2PAC.xcframework, from c2pa-swift-offline, is c2pa-rs "
C2PA_APP_OPENING = "Photivra Nope Camera signs photos with the C2PA library: c2pa-rs "


def pinned_checkout(checkouts, identity):
    """The checkout of a Package.resolved pin, after checking that it is at the pinned revision."""
    pins = {p["identity"]: p["state"] for p in json.loads(read(os.path.join(ROOT, "Package.resolved")))["pins"]}
    folder = os.path.join(checkouts, identity)
    revision = run(["git", "-C", folder, "rev-parse", "HEAD"]).strip()
    if revision != pins[identity]["revision"]:
        sys.exit(f"notices: {folder} is at {revision}, not the pinned {pins[identity]['revision']}")
    return folder, pins[identity]["version"]


def c2pa_library(checkouts):
    """c2pa-swift-offline's license texts of the C2PA library, with this app's opening sentence."""
    folder, _ = pinned_checkout(checkouts, "c2pa-swift-offline")
    lines = read(os.path.join(folder, "THIRD-PARTY-LICENSES.txt")).splitlines()
    matches = [i for i, line in enumerate(lines) if line.startswith(C2PA_OFFLINE_OPENING)]
    if len(matches) != 1:
        sys.exit("notices: c2pa-swift-offline's THIRD-PARTY-LICENSES.txt doesn't open with the expected sentence")
    lines[matches[0]] = C2PA_APP_OPENING + lines[matches[0]][len(C2PA_OFFLINE_OPENING):]
    return lines


def c_targets(checkouts):
    """(checkout, folder under Sources) for every Sources folder that holds C code."""
    found = set()
    for identity in sorted(os.listdir(checkouts)):
        sources = os.path.join(checkouts, identity, "Sources")
        if not os.path.isdir(sources):
            continue
        for target in sorted(os.listdir(sources)):
            for _, _, names in os.walk(os.path.join(sources, target)):
                if any(name.endswith(C_SOURCE) for name in names):
                    found.add((identity, target))
                    break
    return found


def swift_side(checkouts):
    pins = {p["identity"]: p["state"] for p in json.loads(read(os.path.join(ROOT, "Package.resolved")))["pins"]}
    unknown = sorted(c_targets(checkouts) - KNOWN_C_TARGETS)
    if unknown:
        sys.exit("notices: C code that THIRD-PARTY-NOTICES.txt doesn't cover: "
                 + ", ".join(f"{i}/Sources/{t}" for i, t in unknown))
    texts = Texts()
    c2pa_offline, c2pa_offline_version = pinned_checkout(checkouts, "c2pa-swift-offline")
    vendor = os.path.join(c2pa_offline, "Sources/C2PA")
    lines = [
        "Third-party software in Photivra Nope Camera",
        "",
        "The app contains the software below. Each entry gives its license; the numbered texts follow",
        "in full. The licenses of the C2PA library and of the Rust code compiled into it come after",
        "this list.",
        ""]
    numbers = [texts.add(read(os.path.join(vendor, f)), f"c2pa-swift, {f}") for f in ["LICENSE-APACHE", "LICENSE-MIT"]]
    lines += [f"c2pa-swift-offline {c2pa_offline_version} (https://github.com/Shackelford-Creative/c2pa-swift-offline):",
              "the C2PA library below and c2pa-swift 0.1.0 (https://github.com/contentauth/c2pa-swift),",
              f"changed: its networking code is removed. MIT or Apache-2.0, at your option. Texts {numbered(numbers)}.",
              ""]
    for identity in ["swift-asn1", "swift-certificates", "swift-crypto"]:
        folder = os.path.join(checkouts, identity)
        revision = run(["git", "-C", folder, "rev-parse", "HEAD"]).strip()
        if revision != pins[identity]["revision"]:
            sys.exit(f"notices: {folder} is at {revision}, not the pinned {pins[identity]['revision']}")
        version = pins[identity]["version"]
        licence = texts.add(read(os.path.join(folder, "LICENSE.txt")), f"{identity} {version}, LICENSE.txt")
        notice = texts.add(read(os.path.join(folder, "NOTICE.txt")), f"{identity} {version}, NOTICE.txt")
        lines += [f"{identity} {version} (https://github.com/apple/{identity}). Apache-2.0. "
                  f"License [{licence}], notice [{notice}].", ""]
    boring = os.path.join(checkouts, "swift-crypto/Sources/CCryptoBoringSSL")
    revision = re.search(r"revision ([0-9a-f]{40})", read(os.path.join(boring, "hash.txt"))).group(1)
    holders, apache, total, unexpected = set(), 0, 0, []
    for folder, _, names in os.walk(boring):
        for name in names:
            if not name.endswith((".cc", ".c", ".h", ".inc", ".S")):
                continue
            path = os.path.relpath(os.path.join(folder, name), boring)
            if not read(os.path.join(folder, name)).strip():
                continue  # An empty file, such as crypto/rand/passive.cc, holds nothing to license.
            total += 1
            head = "\n".join(read(os.path.join(folder, name)).splitlines()[:40])
            apache_header = "Licensed under the Apache License, Version 2.0" in head
            if apache_header:
                apache += 1
            elif path in BORINGSSL_HEADERLESS:
                unexpected += [f"{path} no longer says '{text}'" for text in BORINGSSL_HEADERLESS[path] if text not in head]
                continue
            elif not (path.startswith(("gen/", "third_party/fiat/")) or name == "fips_known_values.inc"):
                unexpected.append(f"{path} has no Apache header")
            found = [re.sub(r"\s+", " ", m.group(0)).rstrip(". ").strip()
                     for m in re.finditer(r"Copyright\b[^\n]*", head)]
            if apache_header and not found:
                unexpected.append(f"{path} has the Apache header but no line starting 'Copyright'")
            holders.update(found)
    if unexpected:
        sys.exit("notices: the BoringSSL entry doesn't describe: " + "; ".join(sorted(unexpected)))
    crypto_licence = texts.add(read(os.path.join(checkouts, "swift-crypto/LICENSE.txt")), "swift-crypto, LICENSE.txt")
    lines += [
        "BoringSSL (https://boringssl.googlesource.com/boringssl), revision",
        f"{revision}, as swift-crypto {pins['swift-crypto']['version']} includes it",
        "(Sources/CCryptoBoringSSL; swift-certificates uses it through swift-crypto's CryptoExtras).",
        f"swift-crypto holds no separate license file for it. Of its {total} source files, {apache} carry this",
        "header, with the copyright lines listed below:",
        "",
        "    Licensed under the Apache License, Version 2.0 (the \"License\");",
        "    you may not use this file except in compliance with the License.",
        "",
        f"The Apache License 2.0 is text [{crypto_licence}]. The other files are generated assembly and tables",
        "made from those sources (gen/), known-answer test values (fips_known_values.inc),",
        "third_party/fiat, which is code generated by Fiat Cryptography (https://github.com/mit-plv/fiat-crypto),",
        "and three more. crypto/poly1305/poly1305_arm_asm.S says it \"was taken from the public domain, neon2 version in",
        "SUPERCOP by D. J. Bernstein and Peter Schwabe\"; it is built only for 32-bit Arm Linux, so it",
        "adds no code to the app. include/CCryptoBoringSSL.h is swift-crypto's own header, covered by the",
        "swift-crypto entry above. crypto/armv8_feature_parsing.h carries no notice of its own; BoringSSL's",
        "LICENSE file, at that revision, puts it under the Apache License 2.0. BoringSSL's own repository, at",
        "that revision, gives the fiat files",
        "under: \"Copyright 2015-2020 the fiat-crypto authors (see the AUTHORS file)\", \"Licensed under",
        "the Apache License, Version 2.0\" (third_party/fiat/LICENSE; not part of swift-crypto).",
        "",
        "Copyright lines in the BoringSSL source files:", ""]
    lines += ["    " + holder for holder in sorted(holders)]
    return lines + ["", "License texts", "-------------", ""] + texts.render()


OUTPUT_FILES = ["THIRD-PARTY-NOTICES.txt", "C2PA-LIBRARY-LICENSES.txt"]
APP_NAME = "Photivra Nope Camera"


def output_for_app(folder, app_name):
    """Writes the two notice files into folder for another app, with its name in their opening."""
    if not app_name.strip() or re.search(r"(?i)photivra|nope camera", app_name):
        sys.exit("notices: --app-name must be the other app's own name")
    texts = {}
    for name in OUTPUT_FILES:
        text = read(os.path.join(ROOT, RESOURCES, name))
        opening = "\n".join(text.split("\n")[:3])
        if text.count(APP_NAME) != 1 or APP_NAME not in opening:
            sys.exit(f"notices: {RESOURCES}/{name} doesn't name the app once, in its first three lines")
        texts[name] = text.replace(APP_NAME, app_name)
        if re.search(r"(?i)photivra|nope camera", texts[name]):
            sys.exit(f"notices: {RESOURCES}/{name} still names Photivra Nope Camera after the name is replaced")
    os.makedirs(folder, exist_ok=True)
    for name, text in texts.items():
        with open(os.path.join(folder, name), "w", encoding="utf-8") as handle:
            handle.write(text)
        print(f"notices: wrote {name} for {app_name}")
    return 0


def main():
    global ROOT
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("root")
    parser.add_argument("--swift-checkouts")
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--output")
    parser.add_argument("--app-name")
    args = parser.parse_args()
    ROOT = os.path.abspath(args.root)
    if args.output or args.app_name:
        if not (args.output and args.app_name) or args.swift_checkouts or args.write:
            parser.error("--output needs --app-name, and is used alone")
        return output_for_app(os.path.abspath(args.output), args.app_name)
    status = 0
    if args.swift_checkouts:
        status |= finish(os.path.join(ROOT, RESOURCES, "THIRD-PARTY-NOTICES.txt"), swift_side(args.swift_checkouts),
                         args.write, "run scripts/third_party_notices.py . --swift-checkouts <checkouts> --write")
        status |= finish(os.path.join(ROOT, RESOURCES, "C2PA-LIBRARY-LICENSES.txt"), c2pa_library(args.swift_checkouts),
                         args.write, "run scripts/third_party_notices.py . --swift-checkouts <checkouts> --write")
    return status


ROOT = "."

if __name__ == "__main__":
    sys.exit(main())
