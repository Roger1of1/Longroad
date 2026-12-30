"""tools/mac-close-out.sh, tools/testflight-upload.sh and tools/widget-sim-check.sh with tools/mac-report.sh (19 December 2026).

Standard library only, so it runs on the Mac's own python3 too. Each script runs from a copy in a temporary checkout whose
remote is a bare repository, with stand-ins for the Mac's tools and for the other Longroad tools it calls (the build lock, the
build volume, the disk room, the project's generation, the release harness). So these tests show what reaches the branch by
itself: a round that stops before its result is pushed (an argument it does not know, the lock, the Swift version, a checkout
that is not clean, the disk's room, a push that is refused) leaves a report and a round that pushes its result leaves none;
an archive leaves its outcome whether it stops early, fails or ends with the Organizer open, with its row and without the
team's ID; the simulator check leaves its verdict's line. And that no report changes a script's exit status, its checkout or
what it prints before.

    python3 -I tools/mac-report/tests/test_callers.py
"""

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_mac_report import BRANCH, REAL_GIT, ROOT, Fixture  # noqa: E402

sys.path.insert(0, str(ROOT / "tools" / "widget-sim-check" / "tests"))
import test_script  # noqa: E402

TEAM = "T3AM1D2345"

# The other Longroad tools the round and the archive call: stand-ins in the checkout, committed with it.
TOOLS = {
    "mac-stay-awake.sh": '#!/bin/sh\necho "awake $1" >> "$FAKE_CALLS"\n',
    "mac-build-lock.sh": ('#!/bin/sh\necho "lock $1" >> "$FAKE_CALLS"\nif [ -n "${FAKE_LOCK_HELD:-}" ]; then\n'
                          '  echo "$1: another Longroad build is running (a stand-in)" >&2\n  exit 1\nfi\n'
                          'echo "== $1: holds the build lock (a stand-in)"\n'),
    "mac-build-volume.sh": ('#!/bin/sh\necho "volume $1" >> "$FAKE_CALLS"\n'
                            'echo "$1: the build cache volume cannot be used (a stand-in)" >&2\nexit 1\n'),
    "mac-disk-room.sh": ('#!/bin/sh\necho "room $1" >> "$FAKE_CALLS"\nif [ -n "${FAKE_NO_ROOM:-}" ]; then\n'
                         '  echo "$1: too little room (a stand-in)" >&2\n  exit 1\nfi\necho "== $1: room enough (a stand-in)"\n'),
    "generate-project.sh": '#!/bin/sh\necho "generate" >> "$FAKE_CALLS"\n',
    "check-release-harness.sh": ('#!/bin/sh\necho "harness $1 $3" >> "$FAKE_CALLS"\nif [ -n "${FAKE_HARNESS_FINDS:-}" ]; then\n'
                                 '  echo "FAIL Beta: Longroad.app holds MotionTestWidget"\n'
                                 '  echo "Release harness: 1 finding(s) (Beta)"\n  exit 1\nfi\n'
                                 'echo "   Beta: clean (32 needles absent)"\necho "Release harness: clean (Beta)"\n'),
}

# The Mac's tools these scripts call beyond those of test_mac_report.py.
PATH_STAND_INS = {
    "swift": ('#!/bin/sh\necho "swift $*" >> "$FAKE_CALLS"\n'
              'if [ "$1" = build ]; then echo "bundles: $(ls -d "$FAKE_BUNDLES"/*.bundle 2>/dev/null | wc -l | tr -d " ")" >> "$FAKE_CALLS"; fi\n'
              'if [ "$1" = build ] && [ -n "${FAKE_COMPILE_ERROR:-}" ]; then\n'
              '  echo "$PWD/Sources/A.b/X.swift:9:3: error: cannot find \'y\' in scope"\n'
              '  echo "error: cannot open $HOME/Library/Caches/x: No such file"\n  exit 1\nfi\n'
              'if [ "$1" = test ] || [ "$1" = run ]; then sh "$FAKE_LONG" "$@"; exit $?; fi\n'
              'echo "Swift version ${FAKE_SWIFT:-6.2} (a stand-in)"\n'),
    "sysctl": '#!/bin/sh\necho 10\n',
    "xcodegen": '#!/bin/sh\nexit 0\n',
    "open": '#!/bin/sh\necho "open $(basename "$1")" >> "$FAKE_CALLS"\n',
    # The round's link in /tmp to its newest log folder: said, not made (it would repoint a real round's link).
    "ln": '#!/bin/sh\necho "ln $*" >> "$FAKE_LN"\n',
    "xcodebuild": r'''#!/bin/sh
case "$1" in
  -version) printf "Xcode 26.3\nBuild version 17C529\n" ;;
  build)
    config="" prev=""
    for a in "$@"; do [ "$prev" != -configuration ] || config=$a; prev=$a; done
    echo "xcodebuild build $config" >> "$FAKE_CALLS"
    crashes=""
    case " ${FAKE_CRASHES:-} " in
      *" $config "*) crashes=1 ;;
      *" $config:once "*) [ "$(grep -c "^xcodebuild build $config\$" "$FAKE_CALLS")" -gt 1 ] || crashes=1 ;;
    esac
    if [ -n "$crashes" ]; then
      echo "note: Planning build"
      echo "Stack dump:"
      printf "0.\tProgram arguments: /Applications/Xcode.app/swift-frontend -c %s\n" "$PWD/Widget/X.swift"
      printf "1.\tWhile running pass 7 on SILFunction for body at %s:9:3\n" "$PWD/Widget/X.swift"
      echo "Command SwiftCompile failed with a nonzero exit code"
      echo "** BUILD FAILED **"
      echo
      echo "The following build commands failed:"
      printf "\tSwiftCompile normal x86_64 %s (in target 'LongroadWidget' from project 'Longroad')\n" "$PWD/Widget/X.swift"
      echo "(1 failure)"
      exit 65
    fi
    echo "** BUILD SUCCEEDED **"
    ;;
  test)
    only="" prev="" pass=""
    for a in "$@"; do
      case "$a" in -only-testing:*) only="$only ${a#*:}" ;; esac
      [ "$prev" != -resultBundlePath ] || pass=$(basename "$a" .xcresult)
      prev=$a
    done
    echo "xcodebuild test$only${TEST_RUNNER_DV_FIT_WIDTHS:+ widths=$TEST_RUNNER_DV_FIT_WIDTHS}" >> "$FAKE_CALLS"
    # A pass of its own (`ui-tests-again`, `ui-tests-wide`, `ui-tests-wide-again`) may have its own log beside the first one's.
    log="$(dirname "$FAKE_UI_LOG")/$pass.log"
    [ -f "$log" ] || log=$FAKE_UI_LOG
    cat "$log"
    ;;
  -project) printf "    MARKETING_VERSION = 1.0.0\n    CURRENT_PROJECT_VERSION = 2343.2\n" ;;
  archive)
    echo "xcodebuild archive" >> "$FAKE_CALLS"
    path="" prev="" team=""
    for a in "$@"; do
      [ "$prev" != -archivePath ] || path=$a
      case "$a" in DEVELOPMENT_TEAM=*) team=${a#*=} ;; esac
      prev=$a
    done
    if [ -n "${FAKE_ARCHIVE_FAILS:-}" ]; then
      echo "/Users/somebody/Longroad/Widget/X.swift:9:3: error: cannot find 'y' in scope"
      echo "error: No profiles for 'com.longroad.app' were found for team ID \"$team\""
      echo "error: the profile belongs to $team"
      echo "** ARCHIVE FAILED **"
      exit 65
    fi
    mkdir -p "$path/Products/Applications/Longroad.app"
    echo "Signing Identity: \"Apple Distribution: Somebody Example ($team)\""
    echo "** ARCHIVE SUCCEEDED **"
    ;;
esac
''',
}


class Callers(Fixture):

    script_names = ("mac-report.sh", "mac-close-out.sh", "testflight-upload.sh")

    def prepare_checkout(self):
        for name, body in TOOLS.items():
            path = self.repo / "tools" / name
            path.write_text(body, encoding="utf-8")
            path.chmod(0o755)
        (self.repo / "tools" / "ui-again").mkdir()
        shutil.copy(ROOT / "tools" / "ui-again" / "ui_again.py", self.repo / "tools" / "ui-again")

    def setUp(self):
        super().setUp()
        for name, body in PATH_STAND_INS.items():
            self.stand_in(name, body)
        self.env.update(FAKE_LN=str(self.tmp / "ln.log"), FAKE_BUNDLES=str(self.tmp / "none"))
        self.head = self.remote_head()

    def run_tool(self, script, *args, **variables):
        env = dict(self.env, **variables)
        return subprocess.run(["bash", str(self.repo / "tools" / script), *args], cwd=self.repo, env=env, capture_output=True,
                              text=True, timeout=180)

    def new_commits(self):
        """The subjects of what reached the remote branch since the fixture's head, oldest first."""
        return self.git("log", "--reverse", "--format=%s", f"{self.head}..{self.remote_head()}", cwd=self.origin).splitlines()

    def the_report(self, step, status):
        """The one commit that reached the branch: a report of `step` with `status`; its message."""
        short = self.git("rev-parse", "--short", "HEAD")
        self.assertEqual(self.new_commits(), [f"docs(progress): Mac step report: {step}, exit status {status} ({BRANCH} at {short})"])
        self.assertEqual(self.git("rev-parse", f"{self.remote_head()}^", cwd=self.origin), self.head)
        return self.remote_message()

    def assert_no_word_of_a_report(self, done):
        for words in ("mac-report:", "自动报到分支上"):
            self.assertNotIn(words, done.stdout + done.stderr)

    def assert_checkout_untouched(self):
        self.assertEqual(self.git("rev-parse", "HEAD"), self.head)
        self.assertEqual(self.git("status", "--porcelain"), "")

    # ---- the round ----

    def test_a_round_given_an_argument_it_does_not_know(self):
        # 18 December 2026: a round's command lacked --with-app. A flag that is misspelled stops the round at once, and with
        # `&&` the archive after it: the branch says so by itself.
        done = self.run_tool("mac-close-out.sh", "--with-apps", "--skip-tests", "--skip-replay")
        self.assertEqual(done.returncode, 2, done.stdout + done.stderr)
        self.assertIn("不认识的参数（unknown argument）：--with-apps", done.stderr)
        message = self.the_report("mac-close-out", 2)
        self.assertIn("mac-close-out on Roger's Mac ended with exit status 2: the round stopped before its result was pushed, "
                      "at its start: an argument it does not know (--with-apps)", message)
        self.assertEqual(self.calls(), [], "nothing was started")
        self.assert_checkout_untouched()

    def test_a_round_stopped_by_the_build_lock(self):
        done = self.run_tool("mac-close-out.sh", "--skip-replay", FAKE_LOCK_HELD="1")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        message = self.the_report("mac-close-out", 1)
        self.assertIn("the round stopped before its result was pushed, at the build lock: another round, widget check or "
                      "archive is running on this Mac", message)
        self.assertEqual(self.calls(), ["awake mac-close-out", "lock mac-close-out"])

    def test_a_round_stopped_by_the_swift_version(self):
        done = self.run_tool("mac-close-out.sh", "--skip-replay", FAKE_SWIFT="5.10")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("要 Swift 6.2 以上", done.stderr)
        self.assertIn("the round stopped before its result was pushed, at the Swift version check",
                      self.the_report("mac-close-out", 1))
        # What the round printed is what it printed before, and the report's two lines come last.
        self.assertEqual(done.stdout.splitlines()[-2], "== 这一步的结果已自动报到分支上，不用贴终端。回云端会话说一声就行。")

    def test_a_round_stopped_by_a_checkout_that_is_not_clean(self):
        (self.repo / "file.txt").write_text("changed on the Mac\n")
        (self.repo / "left-behind.txt").write_text("x\n")
        done = self.run_tool("mac-close-out.sh", "--skip-replay")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("工作区有未提交的改动", done.stderr)
        message = self.the_report("mac-close-out", 1)
        self.assertIn("at the clean-checkout check: the checkout has uncommitted changes", message)
        self.assertIn("  2 uncommitted path(s): one this head holds is named (at most 12), a new one is counted by its folder "
                      "and kind:\n     M file.txt\n    ?? in the checkout's root: .txt (1)\n", message)
        self.assertNotIn("left-behind", message)
        self.assertEqual(self.git("status", "--porcelain"), "M file.txt\n?? left-behind.txt", "as it was (the helper strips)")

    def test_a_round_stopped_by_the_disks_room_names_its_log_folder(self):
        done = self.run_tool("mac-close-out.sh", "--skip-tests", "--skip-replay", FAKE_NO_ROOM="1")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        message = self.the_report("mac-close-out", 1)
        self.assertIn("at the room check: too little room on the Mac's own disk", message)
        folders = list(self.logs.glob("20*"))
        self.assertEqual(len(folders), 1)
        self.assertIn(f"This step's folder, {folders[0]}:\n    files: \n", message)
        self.assertEqual(self.calls()[-1], "room mac-close-out")

    def test_a_round_that_pushes_its_result_leaves_no_report(self):
        done = self.run_tool("mac-close-out.sh", "--skip-tests", "--skip-replay")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        short = self.git("rev-parse", "--short", self.head)
        self.assertEqual(self.new_commits(), [f"docs(progress): Mac validation results ({BRANCH} at {short})"])
        self.assertEqual(done.stdout.strip().splitlines()[-1], "完成。回到云端会话说一声「Mac 跑完了」即可。")
        self.assert_no_word_of_a_report(done)
        self.assertEqual(self.git("rev-parse", "HEAD"), self.remote_head())
        self.assertIn("Shipping builds: Release, Internal and Beta NOT built", self.remote_message())

    def ui_round(self, log, passes=(), **variables):
        """A round with the UI tests, whose log on the simulator is `log`; the message of its result. `passes`: the logs of its other
        passes by their names; with one on the widest iPhone, the Mac has that one too."""
        passes = dict(passes)
        widest = 'echo "    iPhone 17 Pro Max (5678) (Shutdown)"\n' if any("wide" in name for name in passes) else ""
        self.stand_in("xcrun", '#!/bin/sh\necho "== Devices =="\necho "    iPhone 17 Pro (1234) (Shutdown)"\n' + widest)
        (self.tmp / "ui.log").write_text(log, encoding="utf-8")
        for name, body in passes.items():
            (self.tmp / f"{name}.log").write_text(body, encoding="utf-8")
        done = self.run_tool("mac-close-out.sh", "--skip-tests", "--skip-replay", "--ui-tests", FAKE_UI_LOG=str(self.tmp / "ui.log"),
                             **variables)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(len(self.new_commits()), 1, done.stdout + done.stderr)
        return self.remote_message()

    RED_UI = ("Test Case '-[LongroadUITests.HomeTests testOpens]' passed (4.1 seconds).\n"
              "/x/UITests/FocusTests.swift:9: error: -[LongroadUITests.FocusTests testB] : failed - no 'it' failed (at all)\n"
              "Test Case '-[LongroadUITests.FocusTests testB]' failed (25.268 seconds).\n"
              "Test Case '-[LongroadUITests.FocusTests testB]' failed (24.1 seconds).\n"
              "Test Case '-[LongroadUITests.AccessibilityAuditTests testNotebookDark]' failed (21.627 seconds).\n"
              "\t Executed 119 tests, with 20 tests skipped and 3 failures (0 unexpected) in 9.0 (9.1) seconds\n** TEST FAILED **\n")

    def test_a_whole_round_names_its_red_ui_tests_as_they_are_asked_for(self):
        message = self.ui_round(self.RED_UI)
        self.assertIn("\nRed UI tests: AccessibilityAuditTests/testNotebookDark FocusTests/testB\n", message)
        self.assertRegex(message, r"\nUI tests: \s*Executed 119 tests, .*\*\* TEST FAILED \*\*")
        self.assertIn("xcodebuild test LongroadUITests", self.calls())
        self.assertEqual([line for line in self.calls() if line.startswith("xcodebuild build")],
                         [f"xcodebuild build {name}" for name in ("Debug", "Release", "Internal", "Beta")])

    SLOW_START = ("/x/UITests/Support/AppLaunch.swift:14: error: -[LongroadUITests.{0} {1}] : Failed to launch <XCUIApplicationImpl: 0x6 "
                  "com.longroad.app at /V/Longroad.app> via Xcode: Timed out while launching application via Xcode.\n"
                  "Test Case '-[LongroadUITests.{0} {1}]' failed (60.109 seconds).\n")
    PASSED = "Test Case '-[LongroadUITests.{0} {1}]' passed (31.0 seconds).\n"

    @staticmethod
    def the_end(tests, failures):
        return (f"\t Executed {tests} tests, with {failures} failures (0 unexpected) in 9.0 (9.1) seconds\n"
                f"** TEST {'FAILED' if failures else 'SUCCEEDED'} **\n")

    def ui_calls(self):
        return [line for line in self.calls() if line.startswith("xcodebuild test")]

    def test_a_test_whose_app_the_simulator_did_not_start_runs_once_more_alone(self):
        # 29 December 2026: two of 137 ended so. They alone would have made a round of six hours red.
        slow = self.SLOW_START.format("NotebookFitTests", "testTabs") + self.SLOW_START.format("HomeTests", "testOpens")
        message = self.ui_round(self.PASSED.format("FocusTests", "testB") + slow + self.the_end(137, 2),
                                {"ui-tests-again": self.PASSED.format("HomeTests", "testOpens") + self.PASSED.format("NotebookFitTests", "testTabs")
                                 + self.the_end(2, 0)})
        self.assertEqual(self.ui_calls(), ["xcodebuild test LongroadUITests",
                                           "xcodebuild test LongroadUITests/HomeTests/testOpens LongroadUITests/NotebookFitTests/testTabs"])
        self.assertRegex(message, r"\nUI tests: \s*Executed 137 tests, with 2 failures .* seconds \*\* TEST SUCCEEDED \*\* \(for 2 of them the "
                                  r"simulator had not started the app in time; run again alone, passed: HomeTests/testOpens "
                                  r"NotebookFitTests/testTabs\) ; no iPhone 17 Pro Max")
        for words in ("TEST FAILED", "Red UI tests:", "UI test failing lines", "Timed out while launching"):
            self.assertNotIn(words, message)

    def test_beside_a_real_fault_it_is_not_among_the_red_ones(self):
        message = self.ui_round(self.RED_UI.split("\t Executed")[0] + self.SLOW_START.format("HomeTests", "testCloses") + self.the_end(119, 4),
                                {"ui-tests-again": self.PASSED.format("HomeTests", "testCloses") + self.the_end(1, 0)})
        self.assertEqual(self.ui_calls()[1:], ["xcodebuild test LongroadUITests/HomeTests/testCloses"])
        self.assertIn("\nRed UI tests: AccessibilityAuditTests/testNotebookDark FocusTests/testB\n", message)
        self.assertRegex(message, r"\nUI tests: .*\*\* TEST FAILED \*\* \(for 1 of them .* passed: HomeTests/testCloses\)")
        self.assertIn("\n/x/UITests/FocusTests.swift:9: error: -[LongroadUITests.FocusTests testB] : failed - no 'it' failed (at all)\n", message)
        self.assertNotIn("Timed out while launching", message)

    def test_red_again_it_is_red_and_there_is_no_third_run(self):
        slow = self.SLOW_START.format("HomeTests", "testOpens")
        message = self.ui_round(slow + self.the_end(119, 1), {"ui-tests-again": slow + self.the_end(1, 1)})
        self.assertEqual(len(self.ui_calls()), 2)
        self.assertIn("\nRed UI tests: HomeTests/testOpens\n", message)
        self.assertRegex(message, r"\nUI tests: .*\*\* TEST FAILED \*\* \(for 1 of them .* red again: HomeTests/testOpens\)")
        self.assertIn("Timed out while launching", message)

    def test_on_the_widest_iphone_it_runs_again_as_that_pass_does(self):
        slow = self.SLOW_START.format("NotebookFitTests", "testTabs")
        message = self.ui_round(self.PASSED.format("HomeTests", "testOpens") + self.the_end(119, 0),
                                {"ui-tests-wide": slow + self.the_end(8, 1),
                                 "ui-tests-wide-again": self.PASSED.format("NotebookFitTests", "testTabs") + self.the_end(1, 0)})
        self.assertEqual(self.ui_calls(), ["xcodebuild test LongroadUITests", "xcodebuild test LongroadUITests/NotebookFitTests widths=native",
                                           "xcodebuild test LongroadUITests/NotebookFitTests/testTabs widths=native"])
        self.assertRegex(message, r"\nUI tests: \s*Executed 119 tests, with 0 failures .* \*\* TEST SUCCEEDED \*\* ; on the iPhone 17 Pro Max, "
                                  r"NotebookFitTests: \s*Executed 8 tests, .* \*\* TEST SUCCEEDED \*\* \(for 1 of them .* passed: "
                                  r"NotebookFitTests/testTabs\)")
        self.assertNotIn("TEST FAILED", message)
        self.assertNotIn("Red UI tests:", message)

    def test_a_few_ui_tests_alone_build_debug_alone(self):
        green = "\t Executed 2 tests, with 0 failures (0 unexpected) in 9.0 (9.1) seconds\n** TEST SUCCEEDED **\n"
        message = self.ui_round(green, LONGROAD_UI_ONLY="FocusTests/testB HomeTests/testOpens")
        self.assertRegex(message, r"\nUI tests: only FocusTests/testB HomeTests/testOpens: \s*Executed 2 tests, .*\*\* TEST SUCCEEDED \*\*")
        self.assertNotIn("Red UI tests:", message)
        self.assertIn("Shipping builds: Release, Internal and Beta NOT built", message)
        self.assertNotIn("Release harness:", message)
        self.assertIn("xcodebuild test LongroadUITests/FocusTests/testB LongroadUITests/HomeTests/testOpens", self.calls())
        self.assertEqual([line for line in self.calls() if line.startswith("xcodebuild build")], ["xcodebuild build Debug"])

    BUILDS = ["xcodebuild build Debug", "xcodebuild build Release", "xcodebuild build Internal", "xcodebuild build Beta"]

    def builds(self):
        return [line for line in self.calls() if line.startswith("xcodebuild build")]

    def shipping_round(self, **variables):
        done = self.run_tool("mac-close-out.sh", "--skip-tests", "--skip-replay", "--with-app", **variables)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(len(self.new_commits()), 1, done.stdout + done.stderr)
        return self.remote_message()

    def test_a_build_that_fails_without_an_error_line_is_made_again_and_says_why(self):
        # 29 December 2026: "Internal: ** BUILD FAILED **" and nothing else, in a result nobody but the Mac could explain.
        message = self.shipping_round(FAKE_CRASHES="Internal")
        self.assertEqual(self.builds(), self.BUILDS[:3] + self.BUILDS[2:])
        self.assertIn("Internal: ** BUILD FAILED ** (0 warnings); Beta: ** BUILD SUCCEEDED ** (0 warnings)\n", message)
        self.assertIn("(the result above is the second's; the first one's own words):\nInternal:\nStack dump:\n1.\tWhile running pass 7 on "
                      "SILFunction for body at Widget/X.swift:9:3\nCommand SwiftCompile failed with a nonzero exit code\n"
                      "The following build commands failed:\n\tSwiftCompile normal x86_64 Widget/X.swift (in target 'LongroadWidget' from "
                      "project 'Longroad')\n(1 failure)\nThe end of its log:\n", message)
        self.assertNotIn("Program arguments: /Applications/Xcode.app/swift-frontend -c Widget", message.split("The end of its log:")[0])
        self.assertNotIn(str(self.repo), message)

    def test_a_build_that_passes_the_second_time_is_green_and_the_first_is_not_hidden(self):
        message = self.shipping_round(FAKE_CRASHES="Internal:once")
        self.assertEqual(self.builds(), self.BUILDS[:3] + self.BUILDS[2:])
        self.assertIn("Internal: ** BUILD SUCCEEDED ** (0 warnings); Beta: ** BUILD SUCCEEDED ** (0 warnings)\n", message)
        self.assertIn("Built twice, because the first try failed without a line that says error", message)
        self.assertIn("While running pass 7", message)

    def test_builds_that_pass_are_made_once(self):
        message = self.shipping_round()
        self.assertEqual(self.builds(), self.BUILDS)
        self.assertNotIn("Built twice", message)

    # The package's test run that writes its tables where it is told, and the replay that writes the version's line anew.
    LONG = r'''#!/bin/sh
what=$1 prev="" into=""
for a in "$@"; do
  case "$prev" in --attachments-path | --output) into=$a ;; esac
  prev=$a
done
if [ "$what" = test ]; then
  [ "$DV_SLOW_TESTS$DV_EXPERIMENT_MC_FULL" = 11 ] || exit 9
  echo "walk: 4.1%" >"$into/attrition-null-armStopping-h0.005-1000.txt"
  printf "walk: 88.7%%\nreading: 87.4%%\n" >"$into/equivalence-reachability-1000.txt"
  echo "not of the full size" >"$into/attrition-null-armStopping-h0.01-12.txt"
  [ -z "$FAKE_RED" ] || echo "x  Test full recorded an issue at A.swift:9:3: 0.09 > 0.071"
  echo "x  Test run with 6 tests in 1 suite passed after 700.1 seconds."
  [ -z "$FAKE_RED" ] || exit 1
else
  sed "s/3\.4\.0/3.8.0/; ${FAKE_MOVED:+s/ 83.0 / 83.1 /}" "$into" >"$into.new" && mv "$into.new" "$into"
fi
'''

    def long_runs(self, **variables):
        """The long runs alone, over a record of the replays; the message of their result, and what the record is afterwards."""
        record = self.repo / "docs" / "replay-results.md"
        record.parent.mkdir(exist_ok=True)
        record.write_text("- `AgeEngine` 3.4.0; the command\n| 0 nights | 83.0 |\n", encoding="utf-8")
        self.git("add", "-A")
        self.git("commit", "-qm", "fixture: a record")
        self.git("push", "-q", "origin", BRANCH)
        self.head = self.remote_head()
        (self.tmp / "long.sh").write_text(self.LONG, encoding="utf-8")
        done = self.run_tool("mac-close-out.sh", "--skip-tests", "--skip-replay", "--long-runs", FAKE_LONG=str(self.tmp / "long.sh"), **variables)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(len(self.new_commits()), 1, done.stdout + done.stderr)
        self.assertIn("3.4.0", record.read_text(encoding="utf-8"), "the record stays as it is")
        return self.remote_message()

    def test_the_long_runs_bring_their_tables_and_leave_the_record_alone(self):
        message = self.long_runs(FAKE_RED="", FAKE_MOVED="")
        self.assertIn("\nLong runs: the experiment's simulations, 1,000 sequences: x  Test run with 6 tests in 1 suite passed after 700.1 seconds. "
                      "(exit status 0); the sleep-regularity replays: as recorded, apart from the version's line\n", message)
        self.assertIn("\nwalk: 4.1%\n\nwalk: 88.7%\nreading: 87.4%\n", message)
        self.assertNotIn("not of the full size", message)
        for command in ("swift run", "swift test"):
            self.assertTrue(any(call.startswith(command) for call in self.calls()), command)

    def test_long_runs_that_come_out_otherwise_say_what(self):
        message = self.long_runs(FAKE_RED="1", FAKE_MOVED="1")
        self.assertIn("(exit status 1); the sleep-regularity replays: 2 line(s) are NOT as recorded\n", message)
        self.assertIn("recorded an issue at A.swift:9:3: 0.09 > 0.071", message)
        self.assertIn("\n< | 0 nights | 83.0 |\n> | 0 nights | 83.1 |\n", message)

    def test_a_compile_error_s_path_is_the_repository_s_and_names_no_folder_of_the_mac(self):
        # 28 December 2026: the first two results of the evening showed the whole path of the checkout, in a public message.
        done = self.run_tool("mac-close-out.sh", "--skip-replay", FAKE_COMPILE_ERROR="1")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        short = self.git("rev-parse", "--short", self.head)
        self.assertEqual(self.new_commits(), [f"docs(progress): Mac validation results ({BRANCH} at {short})"])
        message = self.remote_message()
        self.assertIn("Stopped after the compile step", message)
        self.assertIn("\nSources/A.b/X.swift:9:3: error: cannot find 'y' in scope\n", message)
        self.assertIn("\nerror: cannot open ~/Library/Caches/x: No such file\n", message)
        self.assertNotIn(str(self.repo), message)
        self.assertNotIn(str(self.home), message)

    def test_the_built_resource_bundles_are_taken_away_before_the_package_is_built(self):
        # SwiftPM leaves a deleted resource in the bundle it once copied it to (28 December 2026: the sun's old night picture).
        products = self.tmp / "swiftpm" / "arm64-apple-macosx" / "debug"
        package = re.search(r'let package = Package\(\s*name: "(\w+)"', (ROOT / "Package.swift").read_text())[1]
        for name in (f"{package}_SceneRendering.bundle/watercolor-sun-dark.png", f"{package}_AgeEngine.bundle/a.json", "SceneEngine.swiftmodule/a"):
            (products / name).parent.mkdir(parents=True)
            (products / name).write_text("x")
        self.run_tool("mac-close-out.sh", "--skip-replay", FAKE_COMPILE_ERROR="1", FAKE_BUNDLES=str(products),
                      LONGROAD_SWIFT_SCRATCH=str(self.tmp / "swiftpm"))
        self.assertIn("bundles: 0", self.calls(), "when swift build starts")
        self.assertEqual(sorted(path.name for path in products.iterdir()), ["SceneEngine.swiftmodule"])

    def test_a_round_whose_result_is_refused_says_that_it_stays_on_the_mac(self):
        # The remote refuses the round's result (and nothing else): its push fails, the rebase finds nothing new, the second
        # push fails. The result commit stays on the Mac, and the branch says so.
        hook = self.origin / "hooks" / "pre-receive"
        hook.write_text('#!/bin/sh\nwhile read -r old new ref; do\n'
                        '  case "$(git log -1 --format=%s "$new")" in *"Mac validation results"*) exit 1 ;; esac\ndone\n')
        hook.chmod(0o755)
        done = self.run_tool("mac-close-out.sh", "--skip-tests", "--skip-replay")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("还是没推上去。结果提交留在这台 Mac 上", done.stderr)
        short = self.git("rev-parse", "--short", "HEAD")
        self.assertEqual(self.new_commits(), [f"docs(progress): Mac step report: mac-close-out, exit status 1 ({BRANCH} at {short})"])
        message = self.remote_message()
        self.assertIn("the round stopped before its result was pushed, at the push of its result commit, which stays on this "
                      "Mac (the next round pushes it first)", message)
        self.assertIn(f"(commit count 2): docs(progress): Mac validation results ({BRANCH} at ", message)
        self.assertIn("this checkout is 1 ahead and 0 behind", message)
        # The next round's pull replays the result over the report and pushes it, as the script says.
        hook.unlink()
        again = self.run_tool("mac-close-out.sh", "--skip-tests", "--skip-replay")
        self.assertEqual(again.returncode, 0, again.stdout + again.stderr)
        self.assertIn("== 推上一轮没推上去的结果", again.stdout)
        subjects = self.new_commits()
        self.assertEqual(len(subjects), 3)
        self.assertIn("Mac step report: mac-close-out, exit status 1", subjects[0])
        self.assertIn("Mac validation results", subjects[1])
        self.assertIn("Mac validation results", subjects[2])

    def test_a_round_on_main_or_with_no_report_wanted_pushes_nothing(self):
        done = self.run_tool("mac-close-out.sh", "--skip-replay", FAKE_SWIFT="5.10", LONGROAD_NO_REPORT="1")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("== mac-report: no report (LONGROAD_NO_REPORT=1)", done.stdout)
        self.assertEqual(self.new_commits(), [])
        self.git("checkout", "-q", "-b", "main")
        done = self.run_tool("mac-close-out.sh", "--skip-replay")
        self.assertEqual(done.returncode, 2, done.stdout + done.stderr)
        self.assertIn("Name the work branch to validate", done.stderr)
        self.assertIn("报告只推到工作分支，不推 main", done.stderr)
        self.assertEqual(self.new_commits(), [])

    def test_exec_does_not_run_the_exit_trap(self):
        # The round runs the branch's copy of itself after a pull that changed it (`exec bash`): the copy reports, not the
        # shell that became it.
        done = subprocess.run(["bash", "-c", 'trap "echo the trap ran" EXIT; exec true'], capture_output=True, text=True, timeout=30)
        self.assertEqual((done.returncode, done.stdout), (0, ""))

    def test_a_script_without_the_report_tool_runs_as_before(self):
        # A checkout of before 19 December 2026 run by a newer script, or the copies other tests make: no tools/mac-report.sh.
        self.git("rm", "-q", "tools/mac-report.sh")
        self.git("commit", "-q", "-m", "fixture: no report tool")
        self.git("push", "-q", "origin", BRANCH)
        self.head = self.remote_head()
        done = self.run_tool("mac-close-out.sh", "--skip-replay", FAKE_SWIFT="5.10")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        archive = self.run_tool("testflight-upload.sh", FAKE_NO_ROOM="1")
        self.assertEqual(archive.returncode, 1, archive.stdout + archive.stderr)
        self.assertEqual(self.new_commits(), [])
        self.assert_no_word_of_a_report(done)
        self.assert_no_word_of_a_report(archive)

    # ---- the archive ----

    def test_an_archive_stopped_before_it_builds(self):
        for variables, stage in (
                ({"FAKE_LOCK_HELD": "1"}, "nothing built: this Mac's build lock is held (another round, widget check or archive is running)"),
                ({"FAKE_NO_ROOM": "1"}, "nothing built: too little room on the Mac's own disk"),
                ({"DEVELOPMENT_TEAM": ""}, "nothing built: no signing team (DEVELOPMENT_TEAM, or LONGROAD_TEAM_ID in ~/.config/longroad/asc.env)")):
            with self.subTest(stage=stage):
                self.head = self.remote_head()
                self.git("pull", "-q", "--rebase", "origin", BRANCH)
                done = self.run_tool("testflight-upload.sh", **dict({"DEVELOPMENT_TEAM": TEAM}, **variables))
                self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
                message = self.the_report("testflight-upload", 1)
                self.assertIn(f"testflight-upload on Roger's Mac ended with exit status 1: {stage}\n", message)
                self.assertNotIn("xcodebuild archive", self.calls())
                self.assertNotIn(TEAM, message)

    def test_an_archive_given_an_argument_it_does_not_know(self):
        done = self.run_tool("testflight-upload.sh", "--scheme", "Longroad Bet", DEVELOPMENT_TEAM=TEAM)
        self.assertEqual(done.returncode, 2, done.stdout + done.stderr)
        self.assertIn("stopped at its start: an argument or the scheme was refused (the line is on the terminal)",
                      self.the_report("testflight-upload", 2))

    def test_an_archive_that_fails_says_so_with_its_errors_and_without_the_team(self):
        done = self.run_tool("testflight-upload.sh", DEVELOPMENT_TEAM=TEAM, FAKE_ARCHIVE_FAILS="1")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("testflight-upload: the archive failed (exit status 65;", done.stderr)
        message = self.the_report("testflight-upload", 1)
        short = self.git("rev-parse", "--short", "HEAD")
        self.assertIn(f"ended with exit status 1: the archive of Beta 1.0.0 (2343.2) from {short} failed (xcodebuild archive); "
                      "nothing uploaded\n", message)
        self.assertIn("    archive.log: ** ARCHIVE FAILED **\n"
                      "      ~/Longroad/Widget/X.swift:9:3: error: cannot find 'y' in scope\n"
                      "      error: No profiles for 'com.longroad.app' were found for team ID \"<team>\"\n"
                      "      error: the profile belongs to <removed>\n", message)
        for text in (message, done.stdout.split("== 这一步的结果")[1]):
            self.assertNotIn(TEAM, text)
        self.assertNotIn("/Users/somebody", message)
        self.assert_checkout_untouched()

    def test_an_archive_that_the_harness_refuses(self):
        done = self.run_tool("testflight-upload.sh", DEVELOPMENT_TEAM=TEAM, FAKE_HARNESS_FINDS="1")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        message = self.the_report("testflight-upload", 1)
        self.assertIn("was archived from", message)
        self.assertIn("but the archived app failed the release harness check; nothing uploaded\n", message)
        self.assertIn("    FAIL Beta: Longroad.app holds MotionTestWidget\n    Release harness: 1 finding(s) (Beta)\n", message)
        self.assertNotIn("open", " ".join(self.calls()), "the Organizer is not opened at an archive the harness refused")

    def test_an_archive_that_ends_with_the_organizer_open_leaves_its_row(self):
        done = self.run_tool("testflight-upload.sh", DEVELOPMENT_TEAM=TEAM)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        short = self.git("rev-parse", "--short", "HEAD")
        name = f"Longroad Beta 1.0.0 (2343.2) {short}.xcarchive"
        self.assertEqual(self.calls(), ["awake testflight-upload", "lock testflight-upload", "volume testflight-upload",
                                        "room testflight-upload", "generate", "xcodebuild archive", "harness --app Beta",
                                        f"open {name}"])
        message = self.the_report("testflight-upload", 0)
        self.assertIn(f"testflight-upload on Roger's Mac ended with exit status 0: Beta 1.0.0 (2343.2) archived from {short}, the "
                      "release harness clean; the Organizer was opened at it; the upload is by hand from the Organizer "
                      "(TestFlight Internal Only), and this report cannot see it\n", message)
        day = [line for line in message.splitlines() if line.startswith("  The archive: ")][0].split(": ")[1].split("/")[0]
        self.assertIn(f"From the step:\n  The archive: {day}/{name}\n  Release harness: clean (Beta)\n"
                      "  The row for docs/release/builds.md, to add once the build shows in App Store Connect:\n"
                      f"  | 2343.2 | Beta (`Longroad Beta`) | `{short}` (`{BRANCH}`) | ", message)
        self.assertIn("| Uploaded from the Organizer (TestFlight Internal Only) |\n", message)
        self.assertIn(f"Longroad archives on the Mac, newest first (at most 4):\n  {day}/{name}: holds Longroad.app; ", message)
        self.assertIn("    archive.log: ** ARCHIVE SUCCEEDED **\n    Release harness: clean (Beta)\n", message)
        self.assertNotIn(TEAM, message)
        # The terminal: the row as before, then the report's two lines.
        lines = done.stdout.strip().splitlines()
        self.assertTrue(lines[-3].startswith("| 2343.2 | Beta (`Longroad Beta`) |"), lines[-3:])
        self.assertEqual(lines[-2], "== 这一步的结果已自动报到分支上，不用贴终端。回云端会话说一声就行。")
        self.assert_checkout_untouched()
        # A second archive of the same commit is refused, and says which exists.
        self.head = self.remote_head()
        again = self.run_tool("testflight-upload.sh", DEVELOPMENT_TEAM=TEAM)
        self.assertEqual(again.returncode, 1, again.stdout + again.stderr)
        self.assertIn(f"nothing built: an archive of Beta 1.0.0 (2343.2) from {short} exists already\n",
                      self.the_report("testflight-upload", 1))


class SimulatorCheck(Fixture):
    """tools/widget-sim-check.sh end to end, as tools/widget-sim-check/tests/test_script.py runs it, in a checkout with a remote."""

    def setUp(self):
        super().setUp()
        # That test's scene (its stand-ins film a synthetic Home Screen), without its tests: none is named, so that none can be renamed under it.
        self.scene = test_script.Script()
        self.scene.setUp()
        self.addCleanup(self.scene.doCleanups)
        repo = self.scene.tmp / "repo"
        shutil.copy(ROOT / "tools" / "mac-report.sh", repo / "tools")
        # As the repository's own .gitignore has it: the check's Python tools leave their cache beside them.
        (repo / ".gitignore").write_text("__pycache__/\n")
        self.repo = repo
        self.origin = self.scene.tmp / "origin.git"
        self.git("init", "-q", "--bare", str(self.origin), cwd=self.scene.tmp)
        for args in (["init", "-q"], ["config", "user.name", "Longroad test"], ["config", "user.email", "test@example.invalid"],
                     ["config", "commit.gpgsign", "false"], ["checkout", "-q", "-b", BRANCH], ["add", "-A"],
                     ["commit", "-q", "-m", "fixture: the head the check runs on"], ["remote", "add", "origin", str(self.origin)],
                     ["push", "-q", "-u", "origin", BRANCH]):
            self.git(*args)
        self.head = self.remote_head()
        # The report's own tools beside that scene's: its xcodebuild is the UI test, so `-version` is answered before it.
        scene_bin = self.scene.tmp / "bin"
        (scene_bin / "xcodebuild").rename(scene_bin / "xcodebuild-ui-test")
        for name, body in (("sw_vers", '#!/bin/sh\necho 15.7.7\n'),
                           ("xcodebuild", '#!/bin/sh\nif [ "$1" = -version ]; then echo "Xcode 26.3"; exit 0; fi\n'
                                          'exec "$(dirname "$0")/xcodebuild-ui-test" "$@"\n')):
            (scene_bin / name).write_text(body)
            (scene_bin / name).chmod(0o755)
        for key in [key for key in self.scene.env if key.startswith(("GIT_", "ASC_")) or key == "DEVELOPMENT_TEAM"]:
            del self.scene.env[key]
        self.scene.env.update(HOME=str(self.home), LONGROAD_LOG_ROOT=str(self.logs), LONGROAD_BUILD_LOCK=str(self.lock),
                              LONGROAD_PLISTBUDDY=str(self.bin / "PlistBuddy"))

    def the_report(self, status):
        short = self.git("rev-parse", "--short", "HEAD")
        subjects = self.git("log", "--format=%s", f"{self.head}..{self.remote_head()}", cwd=self.origin).splitlines()
        self.assertEqual(subjects, [f"docs(progress): Mac step report: widget-sim-check, exit status {status} ({BRANCH} at {short})"])
        return self.remote_message()

    def test_a_check_that_passes_leaves_its_verdict(self):
        self.scene.frames(test_script.FILM)
        done, out = self.scene.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        lines = done.stdout.strip().splitlines()
        self.assertIn("widget-sim-check: CHECK PASSED", lines[-3])
        self.assertEqual(lines[-2], "== 这一步的结果已自动报到分支上，不用贴终端。回云端会话说一声就行。")
        message = self.the_report(0)
        self.assertIn("widget-sim-check on Roger's Mac ended with exit status 0: CHECK PASSED: touch-test, prototype: each moves and "
                      "shows the figure in every screenshot\n", message)
        self.assertIn(f"This step's folder, {out}:\n    widget-sim-check: VERDICT ", message)
        self.assertIn("\n    widget-sim-check: CHECK PASSED: touch-test, prototype: each moves", message)
        self.assertEqual((out / "mac-report.txt").read_text().strip(), message)
        self.scene.assert_cleaned_up(out)
        self.assertEqual(self.git("status", "--porcelain"), "")

    def test_a_check_that_fails_leaves_its_verdict_and_keeps_its_exit_status(self):
        prototype = list(test_script.FILM)
        prototype[25] = (0, 0)
        self.scene.frames(test_script.FILM, prototype)
        done, _ = self.scene.run_script()
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("ended with exit status 3: CHECK FAILED: prototype: 1 blank screenshot(s), at [25]", self.the_report(3))

    def test_a_step_that_fails_is_named(self):
        self.scene.frames(test_script.FILM)
        (self.scene.state / "xcodebuild-status").write_text("65\n")
        done, out = self.scene.run_script()
        self.assertEqual(done.returncode, 1, done.stdout[-3000:] + done.stderr[-2000:])
        message = self.the_report(1)
        self.assertIn("widget-sim-check on Roger's Mac ended with exit status 1: FAILED: ", message)
        self.assertIn(f"This step's folder, {out}:\n", message)
        self.assertIn("\n    widget-sim-check: FAILED: ", message)

    def test_a_check_stopped_by_the_build_lock_or_an_argument(self):
        (self.scene.state / "lock-held").write_text("")
        done, _ = self.scene.run_script()
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        message = self.the_report(1)
        self.assertIn("ended with exit status 1: FAILED: another Longroad build is running on this Mac; nothing was started\n",
                      message)
        self.assertNotIn("This step's folder", message)
        (self.scene.state / "lock-held").unlink()
        self.head = self.remote_head()
        self.git("pull", "-q", "--rebase", "origin", BRANCH)
        done, _ = self.scene.run_script("--shot", "5")
        self.assertEqual(done.returncode, 2, done.stdout + done.stderr)
        self.assertIn("ended with exit status 2: stopped at its start: an argument or a variable was refused", self.the_report(2))


if __name__ == "__main__":
    import unittest
    unittest.main(verbosity=1)
