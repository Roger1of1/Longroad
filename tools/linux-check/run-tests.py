#!/usr/bin/env python3
"""Runs a built Swift Testing bundle side by side: a process for each test target, several at once (29 December 2026).

    run-tests.py BUNDLE LOGS [--jobs N]

In one process (`swift test --no-parallel`) the Linux package's 4,031 tests took 22 minutes. tools/linux-check/run.sh starts this
for a whole run. What each target says goes to LOGS/<target>.log, and all of it to standard output, the failed ones last, with a
last line for the whole run in the words of Swift Testing's own. Exit 1 when a process fails, and when a target did not run every
test the bundle lists for it (it crashed); standard error names it. Tests written with XCTest have a process of their own.
"""

import argparse
import collections
import concurrent.futures
import os
import re
import subprocess
import sys
import time
from pathlib import Path

# The longest by far; after them the targets go by how many tests they have.
LONGEST = ("EngineReplayLabTests", "FigureRigTests")
SUMMARY = re.compile(r"^\S+ Test run with (\d+) tests? in (\d+) suites? ", re.MULTILINE)
XCTEST = "XCTest"


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("bundle", type=Path)
    parser.add_argument("logs", type=Path)
    parser.add_argument("--jobs", type=int, default=os.cpu_count(), help="processes at a time (default: the processors)")
    asked = parser.parse_args()
    bundle = str(asked.bundle.resolve())
    swift_testing = [bundle, "--testing-library", "swift-testing"]
    asked.logs.mkdir(exist_ok=True)
    began = time.monotonic()

    names = subprocess.run(swift_testing + ["--list-tests"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True).stdout.decode("utf-8")
    listed = collections.Counter(name.split(".", 1)[0] for name in names.splitlines())
    targets = sorted(listed, key=lambda target: (target not in LONGEST, -listed[target])) + [XCTEST]

    def log(target):
        return asked.logs / (target + ".log")

    def run(target):
        command = [bundle] if target == XCTEST else swift_testing + ["--no-parallel", "--filter", r"^%s\." % target]
        with open(log(target), "wb") as output:
            return subprocess.run(command, stdout=output, stderr=subprocess.STDOUT).returncode

    with concurrent.futures.ThreadPoolExecutor(asked.jobs) as pool:
        status = dict(zip(targets, pool.map(run, targets)))

    said, failed, tests, suites = {}, [], 0, 0
    for target in targets:
        said[target] = log(target).read_text(encoding="utf-8", errors="replace")
        summary = SUMMARY.search(said[target])
        ran = int(summary.group(1)) if summary else 0
        tests += ran
        suites += int(summary.group(2)) if summary else 0
        if status[target] != 0 or ran != listed[target]:
            failed.append(target)
        if ran != listed[target]:
            print("run-tests: %s: %s of its %d tests, status %d (a crash?): %s"
                  % (target, ran if summary else "no word on how many", listed[target], status[target], log(target)), file=sys.stderr)
    for target in [target for target in targets if target not in failed] + failed:
        print(said[target], end="")
    print("%s Test run with %d tests in %d suites %s after %.1f seconds, %d targets at a time."
          % ("✘" if failed else "✔", tests, suites, "failed" if failed else "passed", time.monotonic() - began, asked.jobs))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
