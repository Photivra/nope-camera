"""Chooses the UI tests a change can affect (docs/TESTING.md, "Run the tests a change affects").

    python3 -I scripts/affected_tests.py select <base> [--root DIR]
    python3 -I scripts/affected_tests.py select --paths FILE [--root DIR]
    python3 -I scripts/affected_tests.py check [--root DIR]

`select` reads the changed paths (`git diff --name-only <base>...HEAD`, plus uncommitted and
untracked files, or one path per line from FILE), gives each the first rule in
scripts/affected-tests-rules.txt that matches it, and prints, one per line:

    mode=full|some|none     full: the whole UI suite; some: the tests below; none: no UI tests
    watch=true|false        whether the watch UI tests run (always true with mode=full)
    count=<n>               the number of iPhone and iPad UI tests chosen (mode=some)
    ids=<Target/Class/test,...>   the chosen tests, for scripts/run-ui-test-shard.sh --only
    why <path>: <reason>    one line per changed path

A String Catalog that only gained, lost or changed texts is traced (a `texts` rule): each such text
is looked up in the Swift sources, and counts as a change to every file that holds it, by that file's
own rule. The UI tests that name the text, themselves or through a helper,
are chosen too. A text that isn't found, or that a file
without a view of its own holds, runs everything, because its screens aren't known; so does a catalog
whose earlier version isn't known (`--paths`).

Anything unexpected is a full run: a path no rule names, a rule that can't be read, a failing git
call. `check` validates the rules: every line has a known kind, and every UI test file pattern
matches at least one file in App/NopeAppUITests.
"""

import fnmatch
import json
import os
import re
import subprocess
import sys

TARGET = "NopeAppUITests"
RULES = "scripts/affected-tests-rules.txt"
KINDS = ("full", "none", "tests", "texts")
# Where the app's texts are used, besides the tests.
SOURCES = ("App", "Sources")
# A placeholder in a catalog's key, such as %@, %lld or %1$@.
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:@|(?:\.\d+)?l{0,2}[dufi])")
# What stands for a placeholder in a key and for an interpolation in a Swift string.
GAP = "\0"
# A part of a text at least this long that a UI test names counts as naming the text; a shorter one,
# such as "On", counts only when it is the whole text.
NAMED_LENGTH = 8
# A file that draws something itself: its rule names the tests of the screens it draws.
VIEW = re.compile(r"\bsome (?:View|Scene|WidgetConfiguration)\b")


def read_rules(root):
    """Returns the rules as (kind, pattern, [file patterns]), or raises ValueError."""
    rules = []
    with open(os.path.join(root, RULES), encoding="utf-8") as handle:
        for number, line in enumerate(handle, 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            words = line.split()
            if words[0] not in KINDS:
                raise ValueError(f"{RULES} line {number}: unknown kind '{words[0]}'")
            if len(words) < 2:
                raise ValueError(f"{RULES} line {number}: no path pattern")
            if words[0] == "tests" and len(words) < 3:
                raise ValueError(f"{RULES} line {number}: a tests rule names no test files")
            if words[0] != "tests" and len(words) > 2:
                raise ValueError(f"{RULES} line {number}: only a tests rule takes test files")
            rules.append((words[0], words[1], words[2:]))
    if not rules:
        raise ValueError(f"{RULES} has no rules")
    return rules


def ui_tests(root):
    """Returns {file name: [Class/test, ...]} for App/NopeAppUITests, as scripts/ui-test-shards.sh
    finds them: each `func test…(` belongs to the last class or extension declared above it."""
    folder = os.path.join(root, "App", TARGET)
    found = {}
    before = r"(?:(?:@[\w.]+(?:\([^)]*\))?|public|open|package|internal|final|override|nonisolated)\s+)*"
    declaration = re.compile("^" + before + r"(?:class|extension)\s+([A-Za-z_][A-Za-z0-9_]*)")
    test = re.compile(r"^\s+" + before + r"func\s+(test[A-Za-z0-9_]*)\s*\(")
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".swift"):
            continue
        current, tests = "", []
        with open(os.path.join(folder, name), encoding="utf-8") as handle:
            for line in handle:
                if line.lstrip().startswith("//"):
                    continue
                match = declaration.match(line)
                if match:
                    current = match.group(1)
                    continue
                match = test.match(line)
                if match and current:
                    tests.append(f"{current}/{match.group(1)}")
        found[name] = tests
    return found


def shared_helpers(root, name):
    """Returns the helpers defined in the UI test file `name` that another UI test file uses: a
    function or type other than a test or the setup and teardown methods. A change to such a file can break the tests of
    every file that calls it, so it runs everything."""
    folder = os.path.join(root, "App", TARGET)
    path = os.path.join(folder, name)
    if not os.path.isfile(path):
        return []
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    # Functions and types that another file can reach: a private or fileprivate one can't be
    # called from another file, and a property or local constant is too common a word to match on.
    # Only declarations at the top of the file or one level in (members of a type or extension):
    # a function nested inside a test is that test's own.
    declaration = re.compile(r"^(?P<mods>(?:(?: {4})?@\w+[^\n]*\n)?(?: {4})?(?:(?:public|internal|private|fileprivate|static|final|override|nonisolated|@MainActor|mutating)\s+)*)(?P<kind>func|class|struct|enum)\s+(?P<name>[A-Za-z_][A-Za-z0-9_]*)", re.M)
    # A function counts as used where it is called; a type, where it is named.
    defined = {m.group("name"): m.group("kind") == "func" for m in declaration.finditer(text)
               if not re.search(r"\b(?:private|fileprivate)\b", m.group("mods"))}
    defined = {d: called for d, called in defined.items()
               if not d.startswith("test") and d not in ("setUp", "tearDown", "setUpWithError", "tearDownWithError")}
    if not defined:
        return []
    used = set()
    for other in os.listdir(folder):
        if other == name or not other.endswith(".swift"):
            continue
        with open(os.path.join(folder, other), encoding="utf-8") as handle:
            other_text = handle.read()
        used |= {d for d, called in defined.items()
                 if re.search(rf"\b{re.escape(d)}\s*\(" if called else rf"\b{re.escape(d)}\b", other_text)}
    return sorted(used)


def changed_paths(root, base):
    """The paths changed since <base>, committed or not. Raises on a git failure."""
    paths = set(git(root, "diff", "--name-only", "-z", "--no-renames", f"{base}...HEAD").split("\0"))
    paths |= set(git(root, "diff", "--name-only", "-z", "--no-renames", "HEAD").split("\0"))
    paths |= set(git(root, "ls-files", "-z", "--others", "--exclude-standard").split("\0"))
    return sorted(p for p in paths if p)


def swift_strings(text):
    """The string literals of Swift source, comments left out, with GAP for each interpolation. The
    literals inside an interpolation are listed too."""
    found, end = [], len(text)

    def literal(start):
        """Reads the literal whose first quote is at start; returns the index after it."""
        quote = '"""' if text.startswith('"""', start) else '"'
        index, out = start + len(quote), []
        while index < end and not text.startswith(quote, index):
            char = text[index]
            if char == "\n" and quote == '"':
                break
            if char != "\\":
                out.append(char)
                index += 1
            elif text.startswith("\\(", index):
                depth, index = 1, index + 2
                while index < end and depth:
                    if text[index] == '"':
                        index = literal(index)
                        continue
                    depth += {"(": 1, ")": -1}.get(text[index], 0)
                    index += 1
                out.append(GAP)
            elif match := re.compile(r"\\u\{([0-9a-fA-F]+)\}").match(text, index):
                out.append(chr(int(match.group(1), 16)))
                index = match.end()
            elif text.startswith("\\\n", index):
                # A line of a multi-line literal that goes on without a line break.
                index = re.compile(r"[ \t]*").match(text, index + 2).end()
            else:
                out.append({"n": "\n", "t": "\t"}.get(text[index + 1:index + 2], text[index + 1:index + 2]))
                index += 2
        value = "".join(out)
        if quote == '"""':
            lines = value.split("\n")
            value = "\n".join(line.removeprefix(lines[-1]) for line in lines[1:-1])
        found.append(value)
        return index + len(quote)

    index = 0
    while index < end:
        if text.startswith("//", index):
            index = text.find("\n", index) % (end + 1)
        elif text.startswith("/*", index):
            close = text.find("*/", index)
            index = close + 2 if close >= 0 else end
        elif text[index] == '"':
            index = literal(index)
        else:
            index += 1
    return found


def plain(text):
    """A catalog's text as swift_strings gives it."""
    return PLACEHOLDER.sub(GAP, text).replace("%%", "%")


def entry_texts(key, entry):
    """The key and every translation or variation of a catalog's entry."""
    found, left = {plain(key)}, [entry]
    while left:
        each = left.pop()
        if isinstance(each, dict):
            left += each.values()
            if isinstance(each.get("value"), str):
                found.add(plain(each["value"]))
    return found


def names_text(literal, texts):
    """Whether a UI test's string literal names one of the texts, or a part of one."""
    # A predicate holds the text in quotes: "label BEGINSWITH 'Records sound'".
    for piece in {literal, *literal.split("'")}:
        if piece in texts:
            return True
        for part in (part.strip() for part in piece.split(GAP)):
            for each in (each.strip() for text in texts for each in text.split(GAP)):
                if min(len(part), len(each)) >= NAMED_LENGTH and (part in each or each in part):
                    return True
    return False


# A declaration at the top of a UI test file or one level in: a member of its class or extension.
DECLARATION = re.compile(
    r"^(?P<indent>(?: {4})?)(?:(?:@[\w.]+(?:\([^)]*\))?|public|open|package|internal|private|fileprivate|static|final|override|"
    r"nonisolated|mutating|lazy|indirect|convenience|required)\s+)*"
    r"(?P<kind>class|struct|enum|actor|protocol|extension|typealias|func|var|let|init)\b\s*(?P<name>\w*)", re.M)


def declarations(text):
    """[(name, type it is in, source)] of a UI test file's declarations; an initializer has its type's
    name. Comments on lines of their own are left out."""
    text = "\n".join(line for line in text.split("\n") if not line.lstrip().startswith("//"))
    starts, found, holder = list(DECLARATION.finditer(text)), [], ""
    for match, following in zip(starts, [each.start() for each in starts[1:]] + [len(text)]):
        name = match.group("name")
        if not match.group("indent"):
            holder = name
        found.append((holder if match.group("kind") == "init" else name, holder, text[match.start():following]))
    return found


def swift_files(root, folders, commit=None, tests=False):
    """{path: source} of the Swift files in the folders, now or at a commit, without the tests unless
    `tests` is true."""
    if commit is None:
        paths = [os.path.relpath(os.path.join(folder, name), root).replace(os.sep, "/")
                 for top in folders for folder, _, names in os.walk(os.path.join(root, top)) for name in names]
        paths = [path for path in paths if path.endswith(".swift") and (tests or "Tests/" not in path)]
        sources = {}
        for path in sorted(paths):
            with open(os.path.join(root, path), encoding="utf-8") as handle:
                sources[path] = handle.read()
        return sources
    listed = git(root, "ls-tree", "-r", "-z", "--name-only", commit, "--", *folders).split("\0")
    paths = [path for path in listed if path.endswith(".swift") and "Tests/" not in path]
    request = "".join(f"{commit}:{path}\n" for path in paths).encode()
    answer = subprocess.run(["git", "-C", root, "cat-file", "--batch"], input=request, check=True, capture_output=True).stdout
    sources, index = {}, 0
    for path in paths:
        start = answer.index(b"\n", index) + 1
        size = int(answer[index:start].split()[-1])
        sources[path] = answer[start:start + size].decode()
        index = start + size + 1
    return sources


def git(root, *args):
    """What a git command prints. Raises on a failure."""
    return subprocess.run(["git", "-C", root, *args], check=True, capture_output=True, text=True).stdout


def changed_texts(root, path, base):
    """[(key, texts, in the earlier catalog, in the catalog now)] of a catalog's texts that changed
    since base; a comment for translators isn't a text. Raises ValueError when more than texts did."""
    earlier = json.loads(git(root, "show", f"{base}:{path}"))
    with open(os.path.join(root, path), encoding="utf-8") as handle:
        now = json.load(handle)
    before, after = earlier.pop("strings"), now.pop("strings")
    if earlier != now:
        raise ValueError("more than its texts changed")
    def shown(entry):
        return None if entry is None else {name: value for name, value in entry.items() if name != "comment"}
    return [(key, entry_texts(key, before.get(key, {})) | entry_texts(key, after.get(key, {})), key in before, key in after)
            for key in sorted(set(before) | set(after)) if shown(before.get(key)) != shown(after.get(key))]


class TextSources:
    """The Swift files that hold a text, and the UI test files that name one."""

    def __init__(self, root, base):
        self.root, self.base, self.held, self.tests = root, base, {}, None

    def files(self, key, commit):
        """{path: whether it draws a view} of the files that hold the key, at a commit or now."""
        if commit not in self.held:
            self.held[commit] = [(path, set(swift_strings(source)), bool(VIEW.search(source)))
                                 for path, source in swift_files(self.root, SOURCES, commit).items()]
        return {path: draws for path, strings, draws in self.held[commit] if {key, plain(key)} & strings}

    def naming_tests(self, texts):
        """(the UI tests that name one of the texts, whether a watch UI test file does). A test names a
        text in its own body or through any helper it uses, by the helper's name, however far down.
        Raises ValueError when what every test runs names one."""
        if self.tests is None:
            self.tests, self.watch = [], set()
            for path, source in swift_files(self.root, [f"App/{TARGET}", "App/NopeWatchUITests"], tests=True).items():
                if path.startswith(f"App/{TARGET}/"):
                    self.tests += [(name, holder, set(swift_strings(body)), set(re.findall(r"\w+", body)))
                                   for name, holder, body in declarations(source)]
                else:
                    self.watch |= set(swift_strings(source))
        reached = {index for index, each in enumerate(self.tests) if any(names_text(literal, texts) for literal in each[2])}
        names = {self.tests[index][0] for index in reached}
        while True:
            more = {index for index, each in enumerate(self.tests) if index not in reached and each[3] & names}
            if not more:
                break
            reached |= more
            # A test is called by no other; its name in a comment or a string isn't a use.
            names = {self.tests[index][0] for index in more if not self.tests[index][0].startswith("test")}
        found = {self.tests[index][:2] for index in reached}
        for name, holder in sorted(found):
            if name in ("setUp", "tearDown", "setUpWithError", "tearDownWithError"):
                raise ValueError(f"{holder}'s {name} names one of them")
        return ({f"{holder}/{name}" for name, holder in found if name.startswith("test")},
                any(names_text(literal, texts) for literal in self.watch))


def text_paths(sources, path):
    """({path: the text that leads to it}, the UI tests that name a text, whether a watch UI test
    does) for a changed catalog. Raises ValueError with the reason when its texts can't be traced to
    their screens."""
    if sources.base is None:
        raise ValueError("its earlier texts aren't known")
    try:
        found, tests, watch = {}, set(), False
        for key, texts, was, is_now in changed_texts(sources.root, path, sources.base):
            named = json.dumps(key if len(key) <= 50 else key[:49] + "…", ensure_ascii=False)
            for commit in [sources.base] * was + [None] * is_now:
                held = sources.files(key, commit)
                if not held:
                    raise ValueError(f"the text {named} isn't in the code as it is, so its screens aren't known")
                for each, draws in held.items():
                    if not draws:
                        raise ValueError(f"the text {named} is in {each}, which draws no screen itself")
                    found.setdefault(each, named)
            naming, on_watch = sources.naming_tests(texts)
            tests |= naming
            watch |= on_watch
        return found, tests, watch
    except (OSError, KeyError, AttributeError, TypeError, subprocess.CalledProcessError) as error:
        raise ValueError(f"its texts couldn't be compared ({error})") from error


def select(root, paths, base=None):
    """Returns (mode, watch, ids, reasons) for the changed paths. `base` is the commit the paths
    changed since, or None when it isn't known; then a changed String Catalog runs everything."""
    shared, watch, ids, reasons = trace(root, paths, base)
    if shared:
        return "full", True, [], reasons
    if not ids and not watch:
        return "none", False, [], reasons
    return "some", watch, ids, reasons


def trace(root, paths, base=None):
    """Returns (shared, watch, ids, reasons) for the changed paths: `shared` lists those that run
    everything, and `ids` the tests the others lead to. A shared source file that a changed text led to
    is listed itself; a text that can't be traced lists its catalog."""
    reasons = []
    try:
        rules = read_rules(root)
        tests_by_file = ui_tests(root)
    except (OSError, ValueError) as error:
        return ["*"], True, [], [f"* : {error}"]
    files, naming, watch, shared = set(), set(), False, []
    sources = TextSources(root, base)
    # Each changed path, and after a catalog the files its changed texts lead to, with the text.
    left = [(path, None) for path in paths]
    while left:
        path, text = left.pop(0)
        shown = f"{path} (for the text {text})" if text else path
        rule = next((r for r in rules if fnmatch.fnmatchcase(path, r[1])), None)
        if rule is None:
            shared.append(path)
            reasons.append(f"{shown}: no rule names it, so everything runs")
            continue
        kind, pattern, targets = rule
        if kind == "full":
            shared.append(path)
            reasons.append(f"{shown}: shared ({pattern}), so everything runs")
        elif kind == "none":
            reasons.append(f"{shown}: no UI tests ({pattern})")
        elif kind == "texts":
            try:
                found, tests, on_watch = text_paths(sources, path)
            except ValueError as error:
                shared.append(path)
                reasons.append(f"{path}: {error}, so everything runs")
                continue
            left = sorted(found.items()) + left
            naming |= tests
            watch = watch or on_watch
            reasons.append(f"{path}: files that hold its changed texts: {len(found)}; UI tests that name them: {len(tests)}"
                           f"{' and the watch tests' if on_watch else ''}")
        else:
            chosen = set()
            for target in targets:
                if target == "@watch":
                    watch = True
                elif target == "@self":
                    if path.startswith(f"App/{TARGET}/"):
                        helpers = shared_helpers(root, os.path.basename(path))
                        if helpers:
                            shared.append(path)
                            reasons.append(f"{shown}: other UI test files use its {', '.join(helpers[:3])}"
                                           f"{' and more' if len(helpers) > 3 else ''}, so everything runs")
                            break
                        chosen.add(os.path.basename(path))
                else:
                    chosen |= {name for name in tests_by_file if fnmatch.fnmatchcase(name, target)}
            if shared and not chosen and "@self" in targets:
                continue
            files |= chosen
            listed = ", ".join(sorted(chosen)) or "none"
            reasons.append(f"{shown}: {pattern} -> {listed}{' and the watch tests' if '@watch' in targets else ''}")
    listed = {t for name in files for t in tests_by_file.get(name, [])}
    listed |= naming & {t for tests in tests_by_file.values() for t in tests}
    return shared, watch, sorted(f"{TARGET}/{t}" for t in listed), reasons


def check(root):
    """Returns a list of problems with the rules."""
    try:
        rules = read_rules(root)
    except (OSError, ValueError) as error:
        return [str(error)]
    names = ui_tests(root).keys()
    problems = []
    for kind, pattern, targets in rules:
        for target in targets:
            if target in ("@self", "@watch"):
                continue
            if not any(fnmatch.fnmatchcase(name, target) for name in names):
                problems.append(f"{RULES}: '{target}' (for {pattern}) matches no file in App/{TARGET}")
    if rules[-1][:2] != ("full", "*"):
        problems.append(f"{RULES}: the last rule must be 'full *'")
    return problems


def main(argv):
    args = list(argv)
    root = "."
    if "--root" in args:
        index = args.index("--root")
        root = args[index + 1]
        del args[index:index + 2]
    if args[:1] == ["check"] and len(args) == 1:
        problems = check(root)
        for problem in problems:
            print(f"error: {problem}", file=sys.stderr)
        if not problems:
            print(f"Affected-tests rules checked: {len(read_rules(root))} rules")
        return 1 if problems else 0
    if args[:1] == ["select"] and len(args) in (2, 3):
        if args[1] == "--paths" and len(args) == 3:
            base = None
            with open(args[2], encoding="utf-8") as handle:
                paths = [line.strip() for line in handle if line.strip()]
        elif len(args) == 2:
            try:
                paths = changed_paths(root, args[1])
                # Where the change starts, as `git diff <base>...HEAD` compares.
                base = git(root, "merge-base", args[1], "HEAD").strip()
            except (OSError, subprocess.CalledProcessError) as error:
                print("mode=full\nwatch=true\ncount=0\nids=")
                print(f"why * : the changed paths couldn't be read ({error}), so everything runs")
                return 0
        else:
            print(__doc__, file=sys.stderr)
            return 2
        mode, watch, ids, reasons = select(root, paths, base)
        print(f"mode={mode}")
        print(f"watch={'true' if watch else 'false'}")
        print(f"count={len(ids)}")
        print(f"ids={','.join(ids)}")
        for reason in reasons:
            print(f"why {reason}")
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
