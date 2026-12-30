#!/usr/bin/env python3
"""The UI tests for which the simulator did not start the app in time: which they are, and what a second run of them alone settled.

`tools/mac-close-out.sh` calls it after each pass of the UI tests (30 December 2026). XCTest gives a launch one minute; on a busy Mac
that is sometimes not enough, and the test ends with "Timed out while launching application via Xcode" without having seen the app:
two of the 137 tests of the round of 29 December 2026 ended so, and one is enough to make a round of six hours red. Such a test runs
once more, alone, on the same simulator, and what comes out then counts; the round's result names it either way. Never a test that
has found anything else, never a third time, and none at all when they are more than AT_MOST: that is a simulator out of order.

  ui_again.py names LOG           the tests to run again, as LONGROAD_UI_ONLY takes them (Class/test), one a line
  ui_again.py settle LOG AGAIN    LOG as it stands after the second run, whose log is AGAIN: without the failing lines of the tests that
                                  passed then, with those of the tests that did not, and with the verdict in XCTest's words at its end

Standard library only, for the Mac's own python3 (3.9).
"""

import re
import sys

# XCTest's words for it. Only what has been seen on this Mac: an app that crashes or hangs as it starts says something else.
NOT_STARTED = ("Timed out while launching application via Xcode",)
AT_MOST = 12
# xcodebuild's words when the test runner itself ended and was started anew: what it was doing then is told nowhere else.
RUNNER_DIED = "Restarting after unexpected exit"

ERROR = re.compile(r": error: -\[LongroadUITests\.(\w+) (\w+)\] : (.*)$")
ENDED = re.compile(r"Test Case '-\[LongroadUITests\.(\w+) (\w+)\]' (passed|failed|skipped) \(")
EXECUTED = re.compile(r"\bExecuted \d+ tests?, with .*?(\d+) failures? \(")


def read(path):
    with open(path, encoding="utf-8", errors="replace") as log:
        return log.read().split("\n")


def outcome(lines):
    """What each test's failing lines say, and how each test ended (more than once when the runner was started anew)."""
    said, ended = {}, {}
    for line in lines:
        error = ERROR.search(line)
        end = None if error else ENDED.search(line)
        if error:
            said.setdefault((error[1], error[2]), []).append(error[3])
        elif end:
            ended.setdefault((end[1], end[2]), []).append(end[3])
    return said, ended


def never_started(lines):
    """The red tests that say nothing but that the app was not started in time, with the number of their failing lines."""
    said, ended = outcome(lines)
    return {test: len(words) for test, words in said.items()
            if "failed" in ended.get(test, []) and all(any(seen in word for seen in NOT_STARTED) for word in words)}


def names(log):
    tests = sorted("/".join(test) for test in never_started(read(log)))
    if len(tests) > AT_MOST:
        print(f"ui-again: the simulator did not start the app for {len(tests)} tests: it is out of order, so none of them runs again",
              file=sys.stderr)
        return []
    return tests


def settle(log, again):
    lines, second = read(log), read(again)
    first = never_started(lines)
    said, ended = outcome(second)
    passed = {test for test in first if set(ended.get(test, [])) == {"passed"} and test not in said}

    def of(line):
        found = ERROR.search(line) or ENDED.search(line)
        return (found[1], found[2]) if found else None

    kept = [line for line in lines if of(line) not in passed]
    while kept and not kept[-1]:
        kept.pop()
    kept += [line for line in second if of(line) in first and of(line) not in passed]

    # The whole pass is green when nothing else in it was red: no other test by name, and no failure XCTest counted beyond these.
    every_said, every_ended = outcome(lines)
    red = set(every_said) | {test for test, ends in every_ended.items() if "failed" in ends}
    executed = [line for line in lines if EXECUTED.search(line)]
    counted = int(EXECUTED.search(executed[-1])[1]) if executed else None
    whole = counted is not None and not any(RUNNER_DIED in line for line in lines)
    green = bool(passed) and red == passed and whole and counted <= sum(first[test] for test in passed)

    def listed(tests):
        return " ".join(sorted("/".join(test) for test in tests))

    if green:
        verdict = (f"** TEST SUCCEEDED ** (for {len(passed)} of them the simulator had not started the app in time; run again alone, "
                   f"passed: {listed(passed)})")
    else:
        words = [f"passed: {listed(passed)}"] if passed else []
        again_red = {test for test in first if test not in passed and (test in said or "failed" in ended.get(test, []))}
        words += [f"red again: {listed(again_red)}"] if again_red else []
        silent = set(first) - passed - again_red
        words += [f"without a result: {listed(silent)}"] if silent else []
        verdict = f"** TEST FAILED ** (for {len(first)} of them the simulator had not started the app in time; run again alone, " \
                  f"{'; '.join(words)})"
    return kept + executed[-1:] + [verdict]


def main(arguments):
    if len(arguments) == 2 and arguments[0] == "names":
        printed = names(arguments[1])
    elif len(arguments) == 3 and arguments[0] == "settle":
        printed = settle(arguments[1], arguments[2])
    else:
        print(__doc__, file=sys.stderr)
        return 2
    sys.stdout.reconfigure(encoding="utf-8")
    for line in printed:
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
