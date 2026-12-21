"""Writes or checks the third-party license texts bundled in the app, and c2pa-lib/CRATES.md.

Usage: third_party_notices.py <repo-root> [--c2pa-work <dir> --rust-sysroot <dir>]
                              [--swift-checkouts <dir>] [--write]
       third_party_notices.py <repo-root> --output <folder> --app-name <name>

  --c2pa-work <dir>        the folder scripts/build-c2pa-lib.sh used, after a build: the prepared
                           c2pa-rs checkout and its target/<target>/release/libc2pa_c.a. Writes or
                           checks c2pa-lib/CRATES.md and
                           App/NopeUIResources/C2PA-LIBRARY-LICENSES.txt, and fails if an
                           object in a built library belongs to no listed crate and to no crate
                           of the Rust standard library.
  --rust-sysroot <dir>     the pinned Rust toolchain (`rustc --print sysroot` in the checkout):
                           its share/doc/rust notice and license files, and its standard library.
  --swift-checkouts <dir>  SwiftPM's checkouts folder at the Package.resolved pins. Writes or
                           checks App/NopeUIResources/THIRD-PARTY-NOTICES.txt, and fails if
                           a checkout has C code outside the targets this file covers.
  --write                  update the files instead of checking them.
  --output <folder>        for another app built on the package, such as Examples/ExampleCamera:
                           writes THIRD-PARTY-NOTICES.txt and C2PA-LIBRARY-LICENSES.txt into
                           <folder>, made from the checked copies in App/NopeUIResources/ with
                           --app-name in place of Photivra Nope Camera's name in their opening
                           sentence. Every license text and notice is kept as it is. Reads those
                           two files only; fails if the name isn't where it is expected or if
                           Photivra Nope Camera's name is left anywhere. Used alone.

scripts/check-c2pa-lib-licenses.sh runs the C2PA part; the build workflow's c2pa-lib job runs
the Swift part. Reads only, apart from --write; makes no network requests itself (cargo may,
unless it runs offline). Run with python3 -I.
"""
import argparse
import hashlib
import html
import json
import os
import re
import subprocess
import sys

RULE = "=" * 72
RESOURCES = "App/NopeUIResources"
LICENCE_FILE = re.compile(r"(?i)^(licen[cs]e|copying|unlicense|notice|copyright)")
# Crates of the Rust standard library compiled into libc2pa_c.a beside std, core and alloc
# (`ar t` on the 1.99.1 build). Named without versions: the toolchain's notice doesn't state
# the versions std is built with.
STD_CRATES = ["addr2line", "adler2", "cfg-if", "compiler_builtins", "gimli", "hashbrown", "libc", "memchr",
              "miniz_oxide", "object", "panic_unwind", "rustc-demangle", "rustc-std-workspace-alloc",
              "rustc-std-workspace-core", "std_detect", "unwind"]
# The C targets of the Swift packages, all in swift-crypto: BoringSSL, its shims, and XKCP
# (not linked into the app; THIRD_PARTY.md). Any other C code in a checkout fails the check.
KNOWN_C_TARGETS = {("swift-crypto", "CCryptoBoringSSL"), ("swift-crypto", "CCryptoBoringSSLShims"),
                   ("swift-crypto", "CXKCP"), ("swift-crypto", "CXKCPShims")}
C_SOURCE = (".c", ".cc", ".cpp", ".h", ".inc", ".S", ".s", ".m", ".mm")
# A crate whose package holds no license file and names no license printed here as a standard text
# (the Apache License 2.0): the crate whose license file covers it, and that crate must have the
# same repository in its Cargo.toml. Any other crate without a license file fails the check.
LICENCE_FROM_SIBLING = {"alloc-stdlib": "alloc-no-stdlib"}
# The longest line LegalTextView.paragraphs(of:) keeps as a line of a list (AboutScreen.swift,
# wrappedLineLength); a block whose lines are all this long or longer is joined as prose.
LIST_LINE_LIMIT = 60
# BoringSSL files without the Apache header that are not generated (gen/, fips_known_values.inc) or
# fiat code (third_party/fiat/): each is named in the BoringSSL entry, with the lines that entry
# relies on (the attribution, and the guard that builds it only for 32-bit Arm Linux). Any other
# file without the header fails the check.
BORINGSSL_HEADERLESS = {
    "crypto/poly1305/poly1305_arm_asm.S": ("#if defined(__arm__) && defined(__linux__)",
                                           "taken from the public domain, neon2 version in"),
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


def prose(text, width=96):
    """Lines of at most `width` characters where a word fits, none but the last shorter than
    LIST_LINE_LIMIT, so LegalTextView.paragraphs(of:) joins them as one paragraph."""
    lines = []
    for word in text.split():
        if lines and (len(lines[-1]) + 1 + len(word) <= width or len(lines[-1]) < LIST_LINE_LIMIT):
            lines[-1] += " " + word
        else:
            lines.append(word)
    return lines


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


def versions_env():
    values = {}
    for line in read(os.path.join(ROOT, "c2pa-lib/versions.env")).splitlines():
        match = re.match(r'^([A-Z0-9_]+)="?([^"]*)"?$', line)
        if match:
            values[match.group(1)] = match.group(2)
    return values


def toolchain():
    text = read(os.path.join(ROOT, "c2pa-lib/rust-toolchain.toml"))
    return re.search(r'^channel = "([^"]+)"', text, re.M).group(1)


def compiled_crates(source, versions):
    """The packages compiled into the library: the normal dependencies of c2pa-c-ffi for each
    target with the build's features, matched to cargo metadata run with the same features."""
    wanted = set()
    for target in versions["C2PA_TARGETS"].split():
        tree = run(["cargo", "tree", "--locked", "-p", "c2pa-c-ffi", "--target", target, "--no-default-features",
                    "--features", versions["C2PA_FEATURES"], "-e", "normal", "--prefix", "none", "--format", "{p}"],
                   cwd=source)
        wanted |= {" ".join(line.split()[:2]) for line in tree.splitlines() if line.strip()}
    meta = json.loads(run(["cargo", "metadata", "--locked", "--format-version", "1", "--manifest-path",
                           "c2pa_c_ffi/Cargo.toml", "--no-default-features", "--features", versions["C2PA_FEATURES"]],
                          cwd=source))
    packages = {p["name"] + " v" + p["version"]: p for p in meta["packages"]}
    missing = sorted(wanted - set(packages))
    if missing:
        sys.exit("notices: cargo metadata has no package for: " + ", ".join(missing))
    return sorted((packages[k] for k in wanted), key=lambda p: (p["name"], p["version"]))


def std_crate_names(sysroot, target):
    folder = os.path.join(sysroot, "lib/rustlib", target, "lib")
    rlibs = [f for f in os.listdir(folder) if f.endswith(".rlib")]
    return {re.sub(r"^lib|-[0-9a-f]+\.rlib$", "", f) for f in rlibs}, [os.path.join(folder, f) for f in rlibs]


def check_objects(source, sysroot, versions, crates):
    """Every object in each built libc2pa_c.a is a listed crate's, or the standard library's."""
    lib_names = {t["name"].replace("-", "_") for p in crates for t in p["targets"]}
    listed_std = {"std", "core", "alloc"} | {c.replace("-", "_") for c in STD_CRATES}
    failures = []
    for target in versions["C2PA_TARGETS"].split():
        archive = os.path.join(source, "target", target, "release/libc2pa_c.a")
        if not os.path.isfile(archive):
            failures.append(f"{archive} is missing; build the library first (scripts/build-c2pa-lib.sh)")
            continue
        std_names, rlibs = std_crate_names(sysroot, target)
        std_members = set()
        for rlib in rlibs:
            std_members |= set(run(["ar", "t", rlib]).splitlines())
        for member in run(["ar", "t", archive]).splitlines():
            if member.startswith("__.SYMDEF"):
                continue
            match = re.match(r"([A-Za-z0-9_]+)[-.].*\.rcgu\.o$", member)
            if match:
                name = match.group(1)
                if name in lib_names:
                    continue
                if name not in std_names:
                    failures.append(f"{target}: {member} belongs to no crate in CRATES.md and none of the standard library")
                elif name not in listed_std:
                    failures.append(f"{target}: {member} is of the standard library's {name}, which "
                                    "C2PA-LIBRARY-LICENSES.txt doesn't list (STD_CRATES)")
            elif member not in std_members:
                failures.append(f"{target}: {member} is not a Rust object of a listed crate or a standard library object")
    for failure in failures:
        print("notices: " + failure)
    return 1 if failures else 0


def llvm_entry(rust_doc):
    """The toolchain's notice entry for src/llvm-project (share/doc/rust/COPYRIGHT.html): its license
    and copyright lines. The standard library's compiler_builtins holds compiler-rt objects from it;
    COPYRIGHT-library.html has no entry for them."""
    page = read(os.path.join(rust_doc, "COPYRIGHT.html"))
    match = re.search(r"<code>src/llvm-project</code>(.*?)</div>", page, re.S)
    if not match:
        sys.exit("notices: share/doc/rust/COPYRIGHT.html has no entry for src/llvm-project")
    fields = [(k, html.unescape(re.sub(r"\s+", " ", v)).strip())
              for k, v in re.findall(r"<b>(License|Copyright):</b>(.*?)</p>", match.group(1), re.S)]
    licences = [v for k, v in fields if k == "License"]
    copyrights = [v for k, v in fields if k == "Copyright"]
    if len(licences) != 1 or not copyrights:
        sys.exit("notices: the src/llvm-project entry in share/doc/rust/COPYRIGHT.html has no single "
                 "license or no copyright line")
    return licences[0], copyrights


def crates_md(versions, crates, rust, llvm_licence):
    rows = []
    for p in crates:
        licence = p.get("license") or "(see " + str(p.get("license_file")) + ")"
        rows.append(f"| {p['name']} | {p['version']} | {licence} | {p.get('repository') or ''} |")
    return [
        "# Rust crates in the C2PA library",
        "",
        f"Every Rust crate compiled into `C2PAC.xcframework` (c2pa-rs {versions['C2PA_RS_TAG']}, features",
        f"`{versions['C2PA_FEATURES']}`, targets {versions['C2PA_TARGETS']}), with its license as published on crates.io,",
        "and, last, the Rust standard library compiled in with them.",
        "Generated by `scripts/check-c2pa-lib-licenses.sh`; every license is checked against",
        "`c2pa-lib/deny.toml`. Build scripts and cbindgen aren't linked into the library and aren't",
        "listed; procedural macros run only at build time but are listed with the crates that use them.",
        "The license texts ship in the app",
        "(`App/NopeUIResources/C2PA-LIBRARY-LICENSES.txt`).",
        "",
        "| Crate | Version | License | Source |",
        "|---|---|---|---|",
    ] + rows + [
        f"| Rust standard library (std, core, alloc and the crates they are built with) | {rust} | MIT OR Apache-2.0; "
        "Unicode tables Unicode-3.0 (share/doc/rust/COPYRIGHT-library.html); LLVM compiler-rt parts "
        f"{llvm_licence} (share/doc/rust/COPYRIGHT.html) | https://github.com/rust-lang/rust |"]


def c2pa_library(versions, source, sysroot, crates, rust):
    rust_doc = os.path.join(sysroot, "share/doc/rust")
    llvm_licence, llvm_copyrights = llvm_entry(rust_doc)
    texts, index = Texts(), []
    by_name = {p["name"]: p for p in crates}
    first_number = {}
    for package in crates:
        folder = os.path.dirname(package["manifest_path"])
        label = f"{package['name']} {package['version']}"
        files = sorted(f for f in os.listdir(folder)
                       if LICENCE_FILE.match(f) and os.path.isfile(os.path.join(folder, f)))
        if not files and os.path.realpath(folder).startswith(os.path.realpath(source)):
            folder, files = source, ["LICENSE-APACHE", "LICENSE-MIT"]  # a c2pa-rs member: the repository's files
        numbers = [texts.add(read(os.path.join(folder, f)), f"{label}, {f}") for f in files]
        if numbers:
            first_number[package["name"]] = numbers[0]
        licence = package.get("license") or ""
        line = f"{label}: {licence or 'see its license file'}."
        if numbers:
            line += f" Texts {numbered(numbers)}."
        else:
            authors = "; ".join(package.get("authors") or []) or "not stated"
            line += " The package holds no license file."
            sibling = by_name.get(LICENCE_FROM_SIBLING.get(package["name"], ""))
            if "Apache-2.0" in re.split(r"\s+OR\s+|/", licence):
                apache = texts.add(read(os.path.join(rust_doc, "licenses/Apache-2.0.txt")),
                                   f"Rust {rust}, share/doc/rust/licenses/Apache-2.0.txt")
                line += f" Of the licenses it names, the Apache License 2.0 is text [{apache}]."
            elif sibling and sibling["name"] in first_number and package.get("repository") \
                    and package.get("repository") == sibling.get("repository") \
                    and licence == sibling.get("license"):
                line += (f" It comes from the same repository as {sibling['name']} ({package['repository']}),"
                         f" whose {licence} license is text [{first_number[sibling['name']]}].")
            else:
                sys.exit(f"notices: {label} has no license file and names no license printed here; "
                         "add the text it is under (LICENCE_FROM_SIBLING) after checking its source")
            line += f" Authors, from its Cargo.toml: {authors}."
        index.append(line)
    page = html.unescape(re.sub(r"<[^>]+>", "\n", read(os.path.join(rust_doc, "COPYRIGHT-library.html"))))
    words = [w.strip() for w in page.split("\n") if w.strip()]
    std_rows = []
    for crate in STD_CRATES:
        pattern = r"https://crates\.io/crates/" + "[-_]".join(map(re.escape, re.split("[-_]", crate))) + r"/[^/]+"
        licences = []
        for i, word in enumerate(words):
            if re.fullmatch(pattern, word):
                after = words[i + 1:i + 8]
                if "License:" in after:
                    licence = after[after.index("License:") + 1]
                    if licence not in licences:
                        licences.append(licence)
        if licences:
            std_rows.append(f"{crate}: {' or '.join(licences)} (toolchain's notice)")
        else:
            std_rows.append(f"{crate}: not in the toolchain's notice")
    for row in std_rows:
        if len(row) >= LIST_LINE_LIMIT:
            sys.exit(f"notices: '{row}' is {len(row)} characters; the app joins lines of {LIST_LINE_LIMIT} or more")
    std_numbers = [texts.add(read(os.path.join(rust_doc, "licenses", f)), f"Rust {rust}, share/doc/rust/licenses/{f}")
                   for f in ["Apache-2.0.txt", "MIT.txt", "Unicode-3.0.txt", "LLVM-exception.txt", "NCSA.txt"]]
    return [
        "Licenses of the C2PA library",
        "",
        "Photivra Nope Camera signs photos with the C2PA library: c2pa-rs "
        f"{versions['C2PA_RS_TAG'].removeprefix('c2pa-v')} (https://github.com/contentauth/c2pa-rs), built from source",
        "with its network features off. The Rust crates below and the Rust standard library are",
        "compiled into it. Each line gives a crate, its version, its license as its package states it,",
        "and the numbers of its license files, which follow the list in full. A text that several",
        "crates share is printed once.",
        "",
        "Rust crates", "-----------", ""] + index + [
        "",
        f"The Rust standard library {rust}", "-------------------------------", "",
    ] + prose(
        f"Rust {rust} (https://www.rust-lang.org): its standard library (std, core, alloc and the crates "
        "they are built with) is compiled into the C2PA library. From the toolchain's own notice "
        "(share/doc/rust/COPYRIGHT-library.html): \"Copyrights in the Rust Standard Library are retained by "
        "their contributors.\" \"Except as otherwise noted (below and/or in individual files), the Rust "
        "Standard Library is licensed under the Apache License, Version 2.0 or the MIT license, at your "
        "option.\" Its Unicode tables (library/core/src/unicode) are under Unicode-3.0, Copyright "
        "1991-2024 Unicode, Inc. Its compiler support routines (compiler_builtins) include code from the "
        "LLVM Project's compiler-rt. The toolchain's other notice (share/doc/rust/COPYRIGHT.html) gives the "
        f"LLVM Project (src/llvm-project) under {llvm_licence}, with these copyright lines: "
        + "; ".join("Copyright " + line for line in llvm_copyrights) + ". "
        f"Texts {numbered(std_numbers)}. The NCSA text [{std_numbers[-1]}] is the toolchain's template; for "
        "the LLVM code its copyright lines are those above.") + [
        "",
        "The crates it is built with, beside std, core and alloc, and the license the toolchain's notice",
        "gives each. Where the notice does not list a crate, it gives no separate terms for it, only its",
        "general statement quoted above.",
        ""] + std_rows + ["", "License texts", "-------------", ""] + texts.render()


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
    vendor = os.path.join(ROOT, "Vendor/c2pa-swift")
    lines = [
        "Third-party software in Photivra Nope Camera",
        "",
        "The app contains the software below. Each entry gives its license; the numbered texts follow",
        "in full. The licenses of the C2PA library and of the Rust code compiled into it come after",
        "this list.",
        ""]
    numbers = [texts.add(read(os.path.join(vendor, f)), f"c2pa-swift, {f}") for f in ["LICENSE-APACHE", "LICENSE-MIT"]]
    lines += ["c2pa-swift 0.1.0 (https://github.com/contentauth/c2pa-swift), changed: its networking code is",
              f"removed. MIT or Apache-2.0, at your option. Texts {numbered(numbers)}.", ""]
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
            total += 1
            path = os.path.relpath(os.path.join(folder, name), boring)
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
        "and two more. crypto/poly1305/poly1305_arm_asm.S says it \"was taken from the public domain, neon2 version in",
        "SUPERCOP by D. J. Bernstein and Peter Schwabe\"; it is built only for 32-bit Arm Linux, so it",
        "adds no code to the app. include/CCryptoBoringSSL.h is swift-crypto's own header, covered by the",
        "swift-crypto entry above. BoringSSL's own repository, at that revision, gives the fiat files",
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
    parser.add_argument("--c2pa-work")
    parser.add_argument("--rust-sysroot")
    parser.add_argument("--swift-checkouts")
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--output")
    parser.add_argument("--app-name")
    args = parser.parse_args()
    ROOT = os.path.abspath(args.root)
    if args.output or args.app_name:
        if not (args.output and args.app_name) or args.c2pa_work or args.swift_checkouts or args.write:
            parser.error("--output needs --app-name, and is used alone")
        return output_for_app(os.path.abspath(args.output), args.app_name)
    status = 0
    if args.c2pa_work:
        if not args.rust_sysroot:
            parser.error("--c2pa-work needs --rust-sysroot")
        versions, rust = versions_env(), toolchain()
        source = os.path.abspath(os.path.join(args.c2pa_work, "c2pa-rs"))
        crates = compiled_crates(source, versions)
        print(f"notices: {len(crates)} crates compiled into the C2PA library")
        hint = "run scripts/check-c2pa-lib-licenses.sh <work-dir> --write"
        llvm_licence = llvm_entry(os.path.join(args.rust_sysroot, "share/doc/rust"))[0]
        status |= finish(os.path.join(ROOT, "c2pa-lib/CRATES.md"), crates_md(versions, crates, rust, llvm_licence),
                         args.write, hint)
        status |= finish(os.path.join(ROOT, RESOURCES, "C2PA-LIBRARY-LICENSES.txt"),
                         c2pa_library(versions, source, args.rust_sysroot, crates, rust), args.write, hint)
        status |= check_objects(source, args.rust_sysroot, versions, crates)
    if args.swift_checkouts:
        status |= finish(os.path.join(ROOT, RESOURCES, "THIRD-PARTY-NOTICES.txt"), swift_side(args.swift_checkouts),
                         args.write, "run scripts/third_party_notices.py . --swift-checkouts <checkouts> --write")
    return status


ROOT = "."

if __name__ == "__main__":
    sys.exit(main())
