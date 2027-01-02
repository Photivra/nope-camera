#!/usr/bin/env python3
"""Measured test times and shard balance for scripts/ui-test-shards.txt (issue #335).

    shard_times.py measure <ui-test-shards.txt> <results.jsonl>...
        Writes each test's measured time on the GitHub runner into the list, on the device it was
        measured on, without the "e" that marks an estimate. The results are the
        `<result>-results.jsonl` files that scripts/run-ui-test-shard.sh writes (one per shard),
        all from one GitHub run: files from two runs are refused, so the list names one run.
        Only a test that passed in a single run counts (mode "once", result "passed"); a failed,
        flaky, skipped or repeated test keeps the time it had. A time is rounded up to whole
        seconds, and is at least 1.
    shard_times.py balance <ui-test-shards.txt> [<iPhone shards> <iPad shards>]
        Puts the tests into shards again by the rule in docs/TESTING.md ("UI test shards"): on
        each device, the longest test first, each into the shard with the least time so far (the
        lowest-numbered shard on a tie). The times are not changed. Without the two numbers each
        device keeps its number of shards; with them the tests go into that many shards, each a
        whole number of at least 1 (build.yml's shard jobs have to name the same numbers).

A test that runs on iPhone only has "-" for its iPad shard and time (issue #332): it gets no iPad
time and stays out of the iPad balance.

Both rewrite the list in place and keep its comments, blank lines and the order of its tests,
and print a summary. A device is the iPad when its name contains "iPad", as in
scripts/run-ui-test-shard.sh. Exit status: 0 done, 1 an input that can't be used, 2 usage.
"""

import json
import math
import sys

USAGE = (
    "usage: shard_times.py measure <ui-test-shards.txt> <results.jsonl>... | "
    "balance <ui-test-shards.txt> [<iPhone shards> <iPad shards>]"
)


class InputError(Exception):
    """An input file that can't be used; the message says which and why."""


def read_list(path):
    """The list's lines: a dict per test line, and the text of every other line.

    Returns a list whose items are either a str (a comment or blank line, kept as written) or a
    dict with the keys iphone, ipad (shard numbers), name, and seconds (a dict of device to
    [seconds, estimated]).
    """
    try:
        with open(path, encoding="utf-8") as handle:
            text = handle.read().splitlines()
    except OSError:
        raise InputError(f"{path} can't be read")
    lines = []
    for number, line in enumerate(text, 1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            lines.append(line)
            continue
        fields = stripped.split()
        iphone_only = len(fields) == 5 and fields[1] == "-" and fields[4] == "-"
        if len(fields) != 5 or not fields[0].isdigit() or not (fields[1].isdigit() or iphone_only):
            raise InputError(f"{path}:{number} isn't a test line")
        seconds = {}
        if iphone_only:
            fields = fields[:4]
        for device, field in zip(("iphone", "ipad"), fields[3:]):
            estimated = field.endswith("e")
            value = field[:-1] if estimated else field
            if not value.isdigit():
                raise InputError(f"{path}:{number} has a time that isn't whole seconds: {field}")
            seconds[device] = [int(value), estimated]
        ipad = None if iphone_only else int(fields[1])
        lines.append({"iphone": int(fields[0]), "ipad": ipad, "name": fields[2], "seconds": seconds})
    tests = [line for line in lines if isinstance(line, dict)]
    if not tests:
        raise InputError(f"{path} lists no tests")
    return lines


def write_list(path, lines):
    """Writes the lines back in the list's format."""

    def time(entry):
        if entry is None:
            return "-"
        return f"{entry[0]}{'e' if entry[1] else ''}"

    out = []
    for line in lines:
        if isinstance(line, str):
            out.append(line)
        else:
            out.append(
                f"{line['iphone']} {'-' if line['ipad'] is None else line['ipad']} {line['name']} "
                f"{time(line['seconds']['iphone'])} {time(line['seconds'].get('ipad'))}")
    with open(path, "w", encoding="utf-8") as handle:
        handle.write("\n".join(out) + "\n")


def read_results(paths):
    """The rows of the results files, and the one run they come from.

    Raises InputError for a file that can't be read, a line that isn't a result, no rows at all,
    or rows from more than one run.
    """
    rows = []
    for path in paths:
        try:
            with open(path, encoding="utf-8") as handle:
                text = handle.read().splitlines()
        except OSError:
            raise InputError(f"{path} can't be read")
        for number, line in enumerate(text, 1):
            if not line.strip():
                continue
            try:
                row = json.loads(line)
            except ValueError:
                raise InputError(f"{path}:{number} isn't JSON")
            if not isinstance(row, dict) or not all(key in row for key in ("test", "result", "seconds", "device")):
                raise InputError(f"{path}:{number} isn't a result")
            rows.append(row)
    if not rows:
        raise InputError("the results files have no results")
    runs = sorted({f"{row.get('run_id', '')}/{row.get('run_attempt', '')}" for row in rows})
    if len(runs) > 1:
        raise InputError("the results come from more than one run: " + ", ".join(runs))
    return rows, runs[0]


def device_of(row):
    """The list's column for a result's device: "ipad" when its name contains iPad."""
    return "ipad" if "iPad" in str(row["device"]) else "iphone"


def measure(list_path, result_paths):
    """Writes the measured times into the list; returns the summary lines."""
    lines = read_list(list_path)
    rows, run = read_results(result_paths)
    tests = {line["name"]: line for line in lines if isinstance(line, dict)}
    measured = {"iphone": 0, "ipad": 0}
    kept, unknown = 0, set()
    for row in rows:
        name = str(row["test"]).removesuffix("()")
        line = tests.get(name)
        if line is None:
            unknown.add(name)
            continue
        if row["result"] != "passed" or row.get("mode", "once") != "once":
            kept += 1
            continue
        device = device_of(row)
        if line[device] is None:
            # A test on iPhone only (issue #332) run on iPad, as an on-demand run may: no iPad time.
            kept += 1
            continue
        line["seconds"][device] = [max(1, math.ceil(float(row["seconds"]))), False]
        measured[device] += 1
    write_list(list_path, lines)
    summary = [
        f"run {run}: {measured['iphone']} iPhone and {measured['ipad']} iPad times measured",
        f"{kept} results kept their listed time (not a single passing run)",
    ]
    if unknown:
        summary.append(f"{len(unknown)} tests in the results aren't in the list: " + ", ".join(sorted(unknown)))
    return summary


def shard_counts(texts):
    """The iPhone and iPad shard counts given on the command line, as a dict of device to count."""
    if not all(text.isdigit() and int(text) >= 1 for text in texts):
        raise InputError("the shard counts are two whole numbers of at least 1, iPhone first")
    return {"iphone": int(texts[0]), "ipad": int(texts[1])}


def balance(list_path, counts=None):
    """Puts the tests into shards again; returns each shard's total time.

    `counts` is a dict of device ("iphone", "ipad") to the number of shards to fill; without it
    each device keeps the number of shards the list has.
    """
    lines = read_list(list_path)
    summary = []
    for device, label in (("iphone", "iPhone"), ("ipad", "iPad")):
        # A test on iPhone only (issue #332) has no iPad shard and stays out of the iPad balance.
        tests = [line for line in lines if isinstance(line, dict) and line[device] is not None]
        if not tests:
            raise InputError(f"{list_path} has no {label} tests")
        count = counts[device] if counts else max(line[device] for line in tests)
        totals = [0] * count
        # Longest first; the list's order settles a tie, so the result doesn't depend on Python's sort.
        order = sorted(range(len(tests)), key=lambda index: (-tests[index]["seconds"][device][0], index))
        for index in order:
            shard = min(range(count), key=lambda candidate: (totals[candidate], candidate))
            tests[index][device] = shard + 1
            totals[shard] += tests[index]["seconds"][device][0]
        for shard, total in enumerate(totals, 1):
            summary.append(f"{label} shard {shard}: {total} s ({total / 60:.0f} min)")
        if min(totals) == 0:
            summary.append(f"{label}: a shard has no time, so there is no spread to give")
        else:
            summary.append(f"{label}: the longest shard is {max(totals) / min(totals):.2f} × the shortest")
    write_list(list_path, lines)
    return summary


def main(argv):
    """Runs a command; returns the exit status."""
    if len(argv) >= 3 and argv[0] == "measure":
        command = lambda: measure(argv[1], argv[2:])
    elif len(argv) == 2 and argv[0] == "balance":
        command = lambda: balance(argv[1])
    elif len(argv) == 4 and argv[0] == "balance":
        command = lambda: balance(argv[1], shard_counts(argv[2:]))
    else:
        print(USAGE, file=sys.stderr)
        return 2
    try:
        summary = command()
    except InputError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    print("\n".join(summary))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
