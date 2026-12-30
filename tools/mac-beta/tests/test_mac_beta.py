"""tools/mac-beta.sh: one line on Roger's Mac from the checks to the upload window (28 December 2026).

Standard library only, so it runs on the Mac's own python3 too. The Mac's checkout is a clone of a bare repository; the round,
the widget's check and the archive are stand-ins that do what the real ones do for the branch (a result commit in the round's own
words, a report through the real tools/mac-report.sh), with the outcome each test plans. `sleep` is a stand-in too: every look at
the branch is one step of a plan, in which the cloud pushes a fix, a paper, or nothing. So these tests show which step runs, in
which order and how often: nothing is archived before the checks are green, a step that is not green waits for something that can
change it, what was green is not run again, and the same line pasted again goes on where it stopped.

    python3 -I tools/mac-beta/tests/test_mac_beta.py
"""

import os
import pty
import re
import select
import shutil
import signal
import subprocess
import sys
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "mac-report" / "tests"))
from test_mac_report import BRANCH, Fixture  # noqa: E402

BASH = os.environ.get("LONGROAD_TEST_BASH", "bash")

# One outcome off the plan `$1` (a file with a line each), or "green" when the plan is over.
NEXT = r'''
next() {
  plan="$FAKE_PLANS/$1"
  if [ -s "$plan" ]; then head -1 "$plan"; tail -n +2 "$plan" >"$plan.rest"; mv "$plan.rest" "$plan"; else echo green; fi
}
'''

ROUND = r'''#!/bin/bash
echo "round $*${LONGROAD_UI_ONLY:+ only $LONGROAD_UI_ONLY}" >>"$FAKE_CALLS"
''' + NEXT + r'''
outcome=$(next rounds)
[ "$outcome" != no-start ] || { echo "too little room (a stand-in)" >&2; exit 1; }
[ "$outcome" != stopped ] || exit 130
branch=$(git symbolic-ref --short HEAD)
git pull -q --rebase origin "$branch" || exit 1
sha=$(git rev-parse --short HEAD)
suite="fast suite" tests=1 app=0 ui=0 long=0
for a in "$@"; do
  case "$a" in
    --slow) suite="full suite (DV_SLOW_TESTS=1)" ;;
    --skip-tests) tests=0 ;;
    --with-app) app=1 ;;
    --ui-tests) app=1 ui=1 ;;
    --long-runs) long=1 ;;
  esac
done
[ -z "${LONGROAD_UI_ONLY:-}" ] || app=0
{
  echo "docs(progress): Mac validation results ($branch at $sha)"
  echo
  if [ "$outcome" = compile ]; then
    echo "Stopped after the compile step: nothing was tested, built for release, run on a simulator or replayed."
    echo
    echo "Compile step: package with tests (swift build --build-tests): FAILED (exit status 1, 2 distinct compile errors)"
  else
    if [ "$tests" = 0 ]; then
      echo "swift test: not run (--skip-tests)"
    else
      case "$outcome" in
        *tests*) echo "swift test: $suite: x  Test run with 5552 tests in 848 suites failed after 9.0 seconds with 3 issues. (swift test exit status 1)" ;;
        *) echo "swift test: $suite: x  Test run with 5552 tests in 848 suites passed after 9.0 seconds with 2 known issues. (swift test exit status 0)" ;;
      esac
    fi
    line="App and widget: Debug: ** BUILD SUCCEEDED ** (0 warnings)"
    warnings=0
    case "$outcome" in *warnings*) warnings=3 ;; esac
    if [ "$app" = 1 ]; then
      line="$line; Release: ** BUILD SUCCEEDED ** ($warnings warnings); Internal: ** BUILD SUCCEEDED ** (0 warnings)"
      case "$outcome" in
        *beta-build*) line="$line; Beta: ** BUILD FAILED ** (0 warnings)" ;;
        *) line="$line; Beta: ** BUILD SUCCEEDED ** (0 warnings)" ;;
      esac
    fi
    echo "$line"
    if [ "$app" = 0 ]; then
      echo "Shipping builds: Release, Internal and Beta NOT built and the release harness check NOT run (a stand-in)"
    else
      case "$outcome" in
        *harness*) echo "Release harness: 2 finding(s) (Release, Internal, Beta) (exit status 1)" ;;
        *beta-build*) echo "Release harness: clean (Release, Internal) (exit status 0); Beta not checked (its build failed)" ;;
        *) echo "Release harness: clean (Release, Internal, Beta) (exit status 0)" ;;
      esac
    fi
    if [ "$ui" = 1 ]; then
      only="${LONGROAD_UI_ONLY:+only $LONGROAD_UI_ONLY: }"
      case "$outcome" in
        *slow-start*) echo "UI tests: ${only}Executed 119 tests, with 20 tests skipped and 2 failures (0 unexpected) in 9 (9) seconds ** TEST SUCCEEDED ** (for 2 of them the simulator had not started the app in time; run again alone, passed: HomeTests/testA HomeTests/testB) ; the status bar pinned at 9:41" ;;
        *ui*) echo "UI tests: ${only}Executed 119 tests, with 20 tests skipped and 2 failures (0 unexpected) in 9 (9) seconds ** TEST FAILED ** ; the status bar pinned at 9:41" ;;
        *) echo "UI tests: ${only}Executed 119 tests, with 20 tests skipped and 0 failures (0 unexpected) in 9 (9) seconds ** TEST SUCCEEDED ** ; the status bar pinned at 9:41" ;;
      esac
      case "$outcome" in *ui:*) echo "Red UI tests: ${outcome#*ui:}" ;; esac
    fi
    [ "$long" = 0 ] || echo "Long runs: the experiment's simulations, 1,000 sequences: x (exit status 0); the sleep-regularity replays: as recorded (a stand-in)"
  fi
} >"$FAKE_PLANS/message"
git commit -q --allow-empty -F "$FAKE_PLANS/message"
git push -q origin "$branch" 2>/dev/null || { git pull -q --rebase origin "$branch" && git push -q origin "$branch"; }
[ "$outcome" != compile ] || exit 1
exit 0
'''

CHECK = r'''#!/bin/bash
echo "check $*" >>"$FAKE_CALLS"
''' + NEXT + r'''
case "$(next checks)" in
  green) status=0 ;;
  judged) status=3 ;;
  *) status=1 ;;
esac
bash tools/mac-report.sh widget-sim-check "$status" "a stand-in"
exit "$status"
'''

ARCHIVE = r'''#!/bin/bash
echo "archive $*" >>"$FAKE_CALLS"
''' + NEXT + r'''
case "$(next archives)" in
  green) status=0; mkdir -p "$HOME/Library/Developer/Xcode/Archives/2026-12-28/Longroad Beta 1.0.0 (2860.2) abc.xcarchive" ;;
  *) status=1 ;;
esac
bash tools/mac-report.sh testflight-upload "$status" "a stand-in"
exit "$status"
'''

# One look at the branch: the next line of the plan "looks" says what the cloud does meanwhile.
SLEEP = r'''#!/bin/bash
case "$*" in "$LONGROAD_BETA_POLL") ;; *) exit 0 ;; esac
''' + NEXT + r'''
echo "look" >>"$FAKE_LOOKS"
[ "$(grep -c . "$FAKE_LOOKS")" -le 60 ] || { echo "a test's plan ran out" >&2; kill "$PPID"; exit 1; }
what=$(next looks)
[ "$what" != green ] && [ "$what" != nothing ] || exit 0
cd "$FAKE_CLOUD" && git pull -q --rebase origin "$FAKE_BRANCH" || exit 1
case "$what" in
  again) git commit -q --allow-empty -m "docs: nothing to mend" -m "Mac: run again" ;;
  package) echo "# mended" >>App/a.swift; git add -A; git commit -q -m "fix: a fault on the phone" -m "Mac: new package" ;;
  *) mkdir -p "$(dirname "$what")"; echo "# mended" >>"$what"; git add -A; git commit -q -m "fix: $what" ;;
esac
git push -q origin "$FAKE_BRANCH"
'''


class Beta(Fixture):

    script_names = ("mac-report.sh", "mac-beta.sh")

    def prepare_checkout(self):
        for name, body in {"mac-close-out.sh": ROUND, "widget-sim-check.sh": CHECK, "testflight-upload.sh": ARCHIVE,
                           "mac-stay-awake.sh": "#!/bin/sh\nexit 0\n"}.items():
            path = self.repo / "tools" / name
            path.write_text(body, encoding="utf-8")
            path.chmod(0o755)
        for name in ("Sources/a.swift", "Tests/a.swift", "App/a.swift", "Widget/a.swift", "UITests/a.swift", "docs/a.md",
                     "Widget/PROVENANCE.md"):
            path = self.repo / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("one\n")

    def setUp(self):
        super().setUp()
        self.plans = self.tmp / "plans"
        self.plans.mkdir()
        self.stand_in("sleep", SLEEP)
        self.stand_in("open", '#!/bin/sh\necho "open $(basename "$1")" >>"$FAKE_CALLS"\n')
        self.env.update(FAKE_PLANS=str(self.plans), FAKE_LOOKS=str(self.tmp / "looks.log"), FAKE_BRANCH=BRANCH,
                        FAKE_CLOUD=str(self.another_clone()), LONGROAD_BETA_POLL="7")

    def plan(self, **plans):
        for name, lines in plans.items():
            (self.plans / name).write_text("".join(f"{line}\n" for line in lines))

    def beta(self, *args, **variables):
        env = dict(self.env, **variables)
        return subprocess.run([BASH, str(self.repo / "tools" / "mac-beta.sh"), *args], cwd=self.repo, env=env,
                              stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=120)

    def steps(self):
        if not self.calls_file.exists():
            return []
        return [line for line in self.calls_file.read_text().splitlines() if line.split()[0] in ("round", "check", "archive", "open")]

    def looks(self):
        path = Path(self.env["FAKE_LOOKS"])
        return len(path.read_text().splitlines()) if path.exists() else 0

    FIRST = "round --skip-replay --with-app"
    CHECKED = "check "
    ARCHIVED = "archive --archive-only"

    # ---- to the archive ----

    def test_everything_green_at_once(self):
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED])
        self.assertEqual(self.looks(), 0)
        self.assertIn("TestFlight Internal Only", done.stdout)
        # No terminal to press Return in: it ends at the upload window, and says how the full round is started.
        self.assertIn("tools/mac-beta.sh --full", done.stdout)

    def test_a_compile_error_waits_for_the_fix_and_papers_do_not_count(self):
        self.plan(rounds=["compile"], looks=["nothing", "docs/a.md", "Widget/PROVENANCE.md", "nothing", "App/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.FIRST, self.CHECKED, self.ARCHIVED])
        self.assertEqual(self.looks(), 5)
        self.assertIn("还没编译过", done.stdout)

    def test_red_tests_let_the_check_run_and_only_the_tests_come_back(self):
        self.plan(rounds=["tests"], looks=["nothing", "Tests/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, "round --skip-replay", self.ARCHIVED])
        self.assertIn("有测试没过", done.stdout)

    def test_a_guard_test_can_be_mended_in_the_app(self):
        # The package's guard tests read App/, Widget/ and project.yml: a fix there brings the tests back, and the builds with them.
        self.plan(rounds=["tests"], looks=["Widget/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.FIRST, self.CHECKED, self.ARCHIVED])

    def test_a_harness_finding_holds_the_check_and_the_tests_are_not_run_again(self):
        self.plan(rounds=["harness"], looks=["App/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, "round --skip-replay --with-app --skip-tests", self.CHECKED, self.ARCHIVED])
        self.assertIn("安装包的内容检查没过", done.stdout)

    def test_a_shipping_build_that_fails(self):
        self.plan(rounds=["beta-build"], looks=["tools/check-release-harness.sh"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, "round --skip-replay --with-app --skip-tests", self.CHECKED, self.ARCHIVED])
        self.assertIn("Beta 没编译过", done.stdout)

    def test_warnings_do_not_hold_the_beta(self):
        self.plan(rounds=["warnings"])
        done = self.beta()
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED], done.stdout)

    def test_the_check_comes_back_for_its_own_script_alone(self):
        self.plan(checks=["judged"], looks=["Tests/b.txt", "tools/widget-sim-check/analyze.py"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        # A change to Tests/ does not end the wait. Once the check's own fix is there, the head holds both: the check runs again
        # for the one, the package's tests for the other, and no build.
        self.assertEqual(self.looks(), 2)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.CHECKED, "round --skip-replay", self.ARCHIVED])

    def test_a_fix_for_red_tests_that_is_there_already_waits_for_the_check(self):
        # 28 December 2026: a red round whose fix came while it ran. The check needs only the builds, and nothing on Linux can say
        # how it ends; the tests come after it, once, with whatever it asked for.
        (self.repo / "tools" / "mac-close-out.sh").write_text(ROUND.replace(
            "git commit -q --allow-empty", '[ "$outcome" = green ] || (sleep "$LONGROAD_BETA_POLL")\ngit commit -q --allow-empty'))
        self.git("commit", "-qam", "fixture: a round during which the cloud pushes")
        self.git("push", "-q", "origin", BRANCH)
        self.plan(rounds=["tests"], looks=["Tests/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, "round --skip-replay", self.ARCHIVED])
        self.assertEqual(self.looks(), 1)

    def test_an_archive_that_fails_is_made_again_when_the_cloud_asks(self):
        self.plan(archives=["signing"], looks=["nothing", "docs/a.md", "again"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED, self.ARCHIVED])

    def test_a_round_that_cannot_start(self):
        self.plan(rounds=["no-start"], looks=["nothing", "again"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.FIRST, self.CHECKED, self.ARCHIVED])
        self.assertIn("没能开始", done.stdout)

    def test_a_fix_pushed_while_the_step_was_still_running(self):
        # The check fails on a head that a push has already left behind: no wait, the new head is taken at once.
        (self.repo / "tools" / "widget-sim-check.sh").write_text(CHECK.replace(
            "bash tools/mac-report.sh", '[ "$status" = 0 ] || (sleep "$LONGROAD_BETA_POLL")\nbash tools/mac-report.sh'))
        self.git("commit", "-qam", "fixture: a check during which the cloud pushes")
        self.git("push", "-q", "origin", BRANCH)
        self.plan(checks=["judged"], looks=["Widget/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.CHECKED, "round --skip-replay --with-app --skip-tests",
                                        self.ARCHIVED])
        self.assertEqual(self.looks(), 1)

    def test_a_check_that_was_red_comes_before_the_round_as_often_as_it_takes(self):
        # 28 December 2026: the check builds the Internal app itself and takes 12 minutes, the round the better part of an hour. So the
        # shipping builds wait until the widget is right, and are made once.
        self.plan(checks=["judged", "judged"], looks=["Widget/a.swift", "docs/a.md", "Widget/b.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.CHECKED, self.CHECKED,
                                        "round --skip-replay --with-app --skip-tests", self.ARCHIVED])

    def test_the_tests_run_while_the_checks_fix_is_on_its_way(self):
        # 28 December 2026, the check's third run: red again, and the Mac would have waited idle for the fix, with 35 minutes of tests still
        # owed to the head. They hold nothing of the widget's; the shipping builds do, and wait.
        self.plan(checks=["judged", "judged"], looks=["Sources/a.swift", "nothing", "Widget/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.CHECKED, "round --skip-replay", self.CHECKED,
                                        "round --skip-replay --with-app --skip-tests", self.ARCHIVED])

    def test_red_tests_and_a_red_check_each_wait_for_their_own_fix(self):
        self.plan(rounds=["green", "tests"], checks=["judged", "judged"], looks=["Sources/a.swift", "Tests/a.swift", "Widget/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.CHECKED, "round --skip-replay", "round --skip-replay", self.CHECKED,
                                        "round --skip-replay --with-app --skip-tests", self.ARCHIVED])

    def test_it_gives_up_after_a_while_and_says_so_on_the_branch(self):
        self.plan(rounds=["compile"])
        done = self.beta(LONGROAD_BETA_MAX_POLLS="3")
        self.assertEqual(done.returncode, 4, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST])
        self.assertIn("Mac step report: mac-beta, exit status 4", self.remote_message().splitlines()[0])

    # ---- the same line again ----

    def test_the_same_line_goes_on_where_it_stopped(self):
        self.plan(rounds=["compile"])
        self.assertEqual(self.beta(LONGROAD_BETA_MAX_POLLS="1").returncode, 4)
        # Nothing has changed: the round is not run again for the same result.
        self.assertEqual(self.beta(LONGROAD_BETA_MAX_POLLS="1").returncode, 4)
        self.assertEqual(self.steps(), [self.FIRST])
        self.plan(looks=["Sources/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.FIRST, self.CHECKED, self.ARCHIVED])
        # And once the archive is there, only the upload is left: the Organizer opens at it again.
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps()[4:], ["open Longroad Beta 1.0.0 (2860.2) abc.xcarchive"])

    def cloud(self, path, message=None):
        """The cloud changes `path` and pushes, between two starts of the line."""
        cloud = Path(self.env["FAKE_CLOUD"])
        self.git("pull", "-q", "--rebase", "origin", BRANCH, cwd=cloud)
        with (cloud / path).open("a") as file:
            file.write("# later\n")
        self.git("commit", "-qam", message or f"fix: {path}", cwd=cloud)
        self.git("push", "-q", "origin", BRANCH, cwd=cloud)

    OPENED = "open Longroad Beta 1.0.0 (2860.2) abc.xcarchive"

    def test_an_archive_that_waits_is_opened_again_whatever_came_since(self):
        # 29 December 2026: the first screen's fix waited on the branch for the full round while the archive waited for Roger. The same line,
        # pasted again, would have run the check, the builds and another archive first.
        self.assertEqual(self.beta().returncode, 0)
        for path in ("App/a.swift", "Widget/a.swift", "Sources/a.swift", "Tests/a.swift"):
            self.cloud(path)
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED, self.OPENED])
        self.assertIn("TestFlight Internal Only", done.stdout)

    def test_a_new_package_is_made_when_the_cloud_asks_for_one(self):
        self.assertEqual(self.beta().returncode, 0)
        self.cloud("App/a.swift", "fix: a fault on the first screen\n\nWhat it was.\n\nMac: new package\n")
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps()[3:], ["round --skip-replay --with-app --skip-tests", self.CHECKED, self.ARCHIVED])
        # Asked for with nothing to build: it is made all the same, on the checks that stand.
        self.cloud("docs/a.md", "docs: the archive could not be uploaded\n\nMac: new package\n")
        self.assertEqual(self.beta().returncode, 0)
        self.assertEqual(self.steps()[6:], [self.ARCHIVED])
        # And the ask is answered: from here on that archive waits.
        self.assertEqual(self.beta().returncode, 0)
        self.assertEqual(self.steps()[7:], [self.OPENED])

    def while_it_runs(self, name, body, after, only="true"):
        """The cloud's next line of the plan "looks" comes while the stand-in `name` runs: after its line `after`, where the shell's `only` holds."""
        (self.repo / "tools" / name).write_text(body.replace(f"{after}\n", f'{after}\nif {only}; then (sleep "$LONGROAD_BETA_POLL"); fi\n', 1))
        self.git("commit", "-qam", f"fixture: the cloud pushes while {name} runs")
        self.git("push", "-q", "origin", BRANCH)

    BEGUN = "sha=$(git rev-parse --short HEAD)"
    ANEW = "round --skip-replay --with-app --skip-tests"
    RETURN = "回到这个窗口按一下回车"

    def test_a_package_asked_for_while_the_full_round_runs_comes_right_after_it(self):
        # 29 December 2026: the widget stood still on Roger's phone while the full round ran.
        self.while_it_runs("mac-close-out.sh", ROUND, self.BEGUN, only='grep -q -- "--slow" <<<"$*"')
        self.plan(looks=["package"])
        status, said = self.terminal(presses=[self.RETURN, "先做它", self.RETURN])
        self.assertEqual(status, 0, said)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED, self.WHOLE, self.ANEW, self.CHECKED, self.ARCHIVED,
                                        self.ALL_UI, self.LONG])
        # The same line once more: everything it asks has been done.
        self.assertEqual(self.beta().returncode, 0)
        self.assertEqual(len(self.steps()), 9)

    def test_a_package_asked_for_during_the_last_steps_is_made_too(self):
        self.while_it_runs("mac-close-out.sh", ROUND, self.BEGUN, only='grep -q -- "--long-runs" <<<"$*"')
        self.plan(looks=["package"])
        status, said = self.terminal(presses=[self.RETURN, "先做它", self.RETURN])
        self.assertEqual(status, 0, said)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED, self.WHOLE, self.LONG, self.ANEW, self.CHECKED, self.ARCHIVED,
                                        self.ALL_UI])

    def test_a_package_asked_for_while_the_archive_waits_comes_after_its_upload(self):
        self.while_it_runs("testflight-upload.sh", ARCHIVE, 'bash tools/mac-report.sh testflight-upload "$status" "a stand-in"')
        self.plan(looks=["package"])
        status, said = self.terminal(presses=[self.RETURN, "先做它", self.RETURN])
        self.assertEqual(status, 0, said)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED, self.ANEW, self.CHECKED, self.ARCHIVED, self.WHOLE, self.LONG])

    def test_a_package_asked_for_while_a_red_full_round_waits(self):
        status, said = self.terminal(presses=[self.RETURN])
        self.assertEqual(status, 0, said)
        self.cloud("App/a.swift")
        self.plan(rounds=["ui"], looks=["nothing", "package"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps()[5:], [self.ALL_UI, self.ANEW, self.CHECKED, self.ARCHIVED])

    # ---- a package that comes before the tests (30 December 2026: "先出新包") ----

    AT_ONCE = "fix: he walks from the first moment\n\nWhat it was.\n\nMac: new package\nMac: tests later\n"

    def test_a_package_that_comes_before_the_tests(self):
        self.cloud("App/a.swift", self.AT_ONCE)
        status, said = self.terminal(presses=[self.RETURN])
        self.assertEqual(status, 0, said)
        # The full round after its upload has the tests, the builds and the harness.
        self.assertEqual(self.steps(), [self.CHECKED, self.ARCHIVED, self.WHOLE, self.LONG])
        self.assertIn("这个包先出", said)

    def test_a_red_check_holds_it_and_nothing_else_runs_meanwhile(self):
        self.cloud("App/a.swift", self.AT_ONCE)
        self.plan(checks=["judged"], looks=["nothing", "Tests/a.swift", "Widget/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.CHECKED, self.CHECKED, self.ARCHIVED])
        self.assertEqual(self.looks(), 3)

    def test_an_archive_of_it_that_fails_waits_for_its_fix(self):
        self.cloud("App/a.swift", self.AT_ONCE)
        self.plan(archives=["red"], looks=["App/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.CHECKED, self.ARCHIVED, self.CHECKED, self.ARCHIVED])

    def test_the_next_package_has_its_tests_first_again(self):
        self.cloud("App/a.swift", self.AT_ONCE)
        self.assertEqual(self.beta().returncode, 0)
        self.cloud("App/a.swift", "fix: a fault on the first screen\n\nMac: new package\n")
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps()[2:], [self.FIRST, self.CHECKED, self.ARCHIVED])

    # ---- what a round that was stopped had found ----

    STOPPED = "20261229-174815-8cfc43b20"

    def a_stopped_round(self, *lines, wide=()):
        folder = self.tmp / "rounds" / self.STOPPED
        folder.mkdir(parents=True)
        (folder / "ui-tests.log").write_text("".join(f"{line}\n" for line in lines))
        (folder / "ui-tests-wide.log").write_text("".join(f"{line}\n" for line in wide))
        self.env["LONGROAD_LOG_ROOT"] = str(self.tmp / "rounds")

    def told(self):
        return self.git("log", "--format=%B", self.remote_head(), cwd=self.origin)

    def test_what_a_stopped_round_had_found_red_is_told_once(self):
        self.a_stopped_round(
            "Test Case '-[LongroadUITests.HomeTests testTheHill]' started.",
            "/Users/someone/Longroad/UITests/HomeTests.swift:12: error: -[LongroadUITests.HomeTests testTheHill] : XCTAssertTrue failed - no hill",
            "Test Case '-[LongroadUITests.HomeTests testTheHill]' failed (8.1 seconds).",
            "Test Case '-[LongroadUITests.HomeTests testTheRoad]' passed (3.0 seconds).",
            wide=["Test Case '-[LongroadUITests.WideTests testTheSky]' failed (2.0 seconds)."])
        self.assertEqual(self.beta().returncode, 0)
        self.assertIn(f"The UI tests of the stopped round {self.STOPPED}: 1 passed, 1 failed", self.told())
        self.assertIn("HomeTests/testTheHill WideTests/testTheSky", self.told())
        said = self.git("show", f"{self.remote_head()}:docs/ui-screenshots/stopped-{self.STOPPED}/red-ui-tests.txt", cwd=self.origin)
        self.assertIn("UITests/HomeTests.swift:12: error: -[LongroadUITests.HomeTests testTheHill] : XCTAssertTrue failed - no hill", said)
        self.assertNotIn("someone", said)
        slow = self.git("show", f"{self.remote_head()}:docs/ui-screenshots/stopped-{self.STOPPED}/slowest-ui-tests.txt", cwd=self.origin)
        self.assertIn("8.1 HomeTests/testTheHill failed\n3.0 HomeTests/testTheRoad passed\n2 tests, 0 minutes in all", slow)
        # The next start knows it from the branch.
        self.cloud("App/a.swift", self.AT_ONCE)
        self.assertEqual(self.beta().returncode, 0)
        self.assertEqual(self.told().count("The UI tests of the stopped round"), 1)

    def test_a_round_whose_result_is_on_the_branch_has_said_it_itself(self):
        self.a_stopped_round("Test Case '-[LongroadUITests.HomeTests testTheHill]' failed (8.1 seconds).")
        self.git("commit", "-q", "--allow-empty", "-m", f"docs(progress): Mac validation results ({BRANCH} at 8cfc43b20)")
        self.git("push", "-q", "origin", BRANCH)
        self.assertEqual(self.beta().returncode, 0)
        self.assertNotIn("stopped round", self.told())

    def test_the_full_round_alone_makes_no_package(self):
        self.plan(rounds=["ui"], looks=["package"])
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.WHOLE, self.ALL_UI, self.LONG])

    def test_after_the_upload_the_full_round_is_next_whatever_came_since(self):
        status, said = self.terminal(presses=["回到这个窗口按一下回车"])
        self.assertEqual(status, 0, said)
        self.assertEqual(self.steps()[3:], [self.WHOLE, self.LONG])
        self.cloud("App/a.swift")
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        # Last of all the widget's check, since the app has changed: what the next package will ask.
        self.assertEqual(self.steps()[5:], [self.ALL_UI, self.CHECKED])
        self.assertIn("已经传过了", done.stdout)
        self.assertNotIn("TestFlight Internal Only", done.stdout)
        self.assertIn("要不要合进 main", done.stdout)

    def test_a_red_check_after_the_full_round_is_said_and_holds_nothing(self):
        status, said = self.terminal(presses=["回到这个窗口按一下回车"])
        self.assertEqual(status, 0, said)
        self.cloud("Widget/a.swift")
        self.plan(checks=["judged"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps()[5:], [self.ALL_UI, self.CHECKED])
        self.assertIn("云端会接着修", done.stdout)
        self.assertNotIn("要不要合进 main", done.stdout)
        # Red, and nothing has come since: not run again for the same result.
        self.assertEqual(self.beta().returncode, 0)
        self.assertEqual(self.steps()[7:], [])

    def test_fixes_and_a_new_version_that_came_while_the_archive_waited(self):
        # After Return it pulls, goes on as the new copy of itself, and that one goes to the full round, not back to an archive.
        (self.repo / "tools" / "testflight-upload.sh").write_text(ARCHIVE.replace(
            'exit "$status"\n', '(sleep "$LONGROAD_BETA_POLL"; sleep "$LONGROAD_BETA_POLL")\nexit "$status"\n'))
        self.git("commit", "-qam", "fixture: an archive after which the cloud pushes")
        self.git("push", "-q", "origin", BRANCH)
        self.plan(looks=["tools/mac-beta.sh", "App/a.swift"])
        status, said = self.terminal(presses=["回到这个窗口按一下回车"])
        self.assertEqual(status, 0, said)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED, self.WHOLE, self.LONG, self.CHECKED])
        self.assertIn("换成新版接着跑", said)

    def test_results_of_another_branch_do_not_count(self):
        sha = self.git("rev-parse", "--short", "HEAD")
        self.git("commit", "-q", "--allow-empty", "-m", f"docs(progress): Mac validation results (claude/another at {sha})", "-m",
                 "swift test: fast suite: passed (swift test exit status 0)\n"
                 "App and widget: Debug: ** BUILD SUCCEEDED ** (0 warnings); Release: ** BUILD SUCCEEDED ** (0 warnings); "
                 "Internal: ** BUILD SUCCEEDED ** (0 warnings); Beta: ** BUILD SUCCEEDED ** (0 warnings)\n"
                 "Release harness: clean (Release, Internal, Beta) (exit status 0)")
        self.git("push", "-q", "origin", BRANCH)
        self.beta()
        self.assertEqual(self.steps()[0], self.FIRST)

    def test_the_rounds_own_words_of_december(self):
        # The result of the round on 90bf4a71 (tests green, no shipping build) and of the one on b27a6b32 (the builds alone), as
        # the Mac wrote them: together they are a green step 1.
        sha = self.git("rev-parse", "--short", "HEAD")
        title = f"docs(progress): Mac validation results ({BRANCH} at {sha})"
        self.git("commit", "-q", "--allow-empty", "-m", title, "-m", (
            "Mac: macOS 15.7.7 / Xcode 26.3 / 10 cores\n"
            "Compile step: package with tests (swift build --build-tests): built; app and widget for the iOS Simulator (Debug): built\n"
            "swift test: fast suite: \U00100883  Test run with 5554 tests in 848 suites passed after 1116.105 seconds with 2 known "
            "issues. (swift test exit status 0)\n"
            "Python tools' tests: the simulator check (tools/widget-sim-check/tests): Ran 82 tests in 88.233s (skipped=1) (exit status 0)\n"
            "App and widget: Debug: ** BUILD SUCCEEDED ** (0 warnings)\n"
            "Logs on the Mac: /Volumes/Longroad Build/close-out-logs/20261218-144438-90bf4a71"))
        self.git("commit", "-q", "--allow-empty", "-m", title, "-m", (
            "Mac: macOS 15.7.7 / Xcode 26.3 / 10 cores\n"
            "Compile step: app and widget for the iOS Simulator (Debug): built\n"
            "swift test: not run (--skip-tests)\n"
            "App and widget: Debug: ** BUILD SUCCEEDED ** (0 warnings); Release: ** BUILD SUCCEEDED ** (0 warnings); Internal: ** "
            "BUILD SUCCEEDED ** (0 warnings); Beta: ** BUILD SUCCEEDED ** (0 warnings)\n"
            "Release harness: clean (Release, Internal, Beta) (exit status 0)\n"
            "Logs on the Mac: /Volumes/Longroad Build/close-out-logs/20261218-230926-b27a6b32"))
        self.git("push", "-q", "origin", BRANCH)
        self.beta()
        self.assertEqual(self.steps(), [self.CHECKED, self.ARCHIVED])

    def test_a_new_version_of_this_script_is_taken_over_while_it_waits(self):
        self.plan(rounds=["tests"], looks=["tools/mac-beta.sh", "nothing", "Tests/a.swift"])
        done = self.beta()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        # The new copy reads the branch: the red tests wait for their fix, the green check is not run again.
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, "round --skip-replay", self.ARCHIVED])
        self.assertIn("换成新版接着跑", done.stdout)

    # ---- the full round ----

    LONG = "round --skip-tests --skip-replay --long-runs"

    def test_the_full_round_alone(self):
        self.plan(rounds=["ui"], looks=["docs/a.md", "UITests/a.swift"])
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.WHOLE, self.ALL_UI, self.LONG])
        self.assertIn("有界面测试没过", done.stdout)
        self.assertIn("整轮检查全绿", done.stdout)

    WHOLE = "round --skip-replay --ui-tests --slow"
    ALL_UI = "round --skip-replay --ui-tests --skip-tests"  # the slow tests passed, and nothing they build has changed
    FEW = ALL_UI + " only "

    def test_red_ui_tests_run_again_alone_before_the_whole_suite(self):
        # 28 December 2026: the whole suite takes an hour and a half, and what a fix has to show is in a few of its tests.
        self.plan(rounds=["ui:HomeTests/testA NotebookFitTests/testB", "ui:NotebookFitTests/testB"],
                  looks=["docs/a.md", "UITests/a.swift", "nothing", "App/a.swift"])
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.WHOLE, self.FEW + "HomeTests/testA NotebookFitTests/testB",
                                        self.FEW + "NotebookFitTests/testB", self.ALL_UI, self.LONG])
        self.assertEqual(self.looks(), 4)
        self.assertIn("这次都过了", done.stdout)
        self.assertIn("整轮检查全绿", done.stdout)

    def test_tests_the_simulator_had_not_started_in_time_do_not_hold_the_round(self):
        # Their second run is the round's own (tools/ui-again): its words for it are green ones here.
        self.plan(rounds=["slow-start"])
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.WHOLE, self.LONG])
        self.assertIn("整轮检查全绿", done.stdout)

    def test_a_few_green_ui_tests_never_stand_for_the_whole_suite(self):
        # Stopped after the red ones passed: the same line again starts the whole suite, not nothing.
        self.plan(rounds=["ui:HomeTests/testA", "green", "stopped"], looks=["UITests/a.swift"])
        self.assertEqual(self.beta("--full").returncode, 130)
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.WHOLE, self.FEW + "HomeTests/testA", self.ALL_UI, self.ALL_UI, self.LONG])

    def test_the_red_ui_tests_are_remembered_by_the_branch(self):
        self.plan(rounds=["ui:HomeTests/testA"])
        self.assertEqual(self.beta("--full", LONGROAD_BETA_MAX_POLLS="1").returncode, 4)
        self.plan(looks=["UITests/a.swift"])
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.WHOLE, self.FEW + "HomeTests/testA", self.ALL_UI, self.LONG])

    def test_too_many_red_ui_tests_run_with_all(self):
        self.plan(rounds=["ui:" + " ".join(f"HomeTests/test{n}" for n in range(41))], looks=["UITests/a.swift"])
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.WHOLE, self.ALL_UI, self.LONG])

    def test_a_warning_holds_the_full_round(self):
        self.plan(rounds=["warnings"], looks=["App/a.swift"])
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.WHOLE, self.ALL_UI, self.LONG])
        self.assertIn("编译有警告", done.stdout)

    def test_the_long_runs_come_once_for_what_they_compute(self):
        path = self.repo / "Sources" / "Experiment" / "a.swift"
        path.parent.mkdir()
        path.write_text("one\n")
        self.git("add", "-A")
        self.git("commit", "-qm", "fixture: an experiment")
        self.git("push", "-q", "origin", BRANCH)
        self.plan(rounds=["green", "no-start"])
        done = self.beta("--full")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("长计算没跑成", done.stdout, "said, and it holds nothing")
        # The same line again: they had no result, so they run; then never again, until the experiment itself changes.
        self.assertEqual(self.beta("--full").returncode, 0)
        self.assertEqual(self.beta("--full").returncode, 0)
        self.assertEqual(self.steps(), [self.WHOLE, self.LONG, self.LONG])
        for name in ("App/a.swift", "Sources/Experiment/a.swift"):
            (self.repo / name).write_text("two\n")
            self.git("commit", "-qam", f"fix: {name}")
            self.git("push", "-q", "origin", BRANCH)
            self.assertEqual(self.beta("--full").returncode, 0)
        self.assertEqual(self.steps()[3:], [self.ALL_UI, self.WHOLE, self.LONG])

    # ---- with a terminal ----

    def terminal(self, *args, presses=(), until=None, send=None):
        """Runs it with a terminal for its input: presses Return at each of the words in `presses`, in order. `until` and `send`:
        a signal once those words are there."""
        mine, theirs = pty.openpty()
        env = dict(self.env, LONGROAD_BETA_POLL="1")
        done = subprocess.Popen([BASH, str(self.repo / "tools" / "mac-beta.sh"), *args], cwd=self.repo, env=env, stdin=theirs,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
        os.close(theirs)
        said, waiting, deadline, watched = b"", list(presses), time.monotonic() + 90, [done.stdout, mine]
        try:
            while time.monotonic() < deadline:
                if waiting and waiting[0].encode() in said:
                    waiting.pop(0)
                    time.sleep(2.2)  # past the second in which what was typed earlier is thrown away
                    os.write(mine, b"\n")
                if until and until.encode() in said:
                    os.killpg(done.pid, send)
                    until = None
                ready = select.select(watched, [], [], 0.2)[0]
                if mine in ready:
                    # The terminal's echo of each Return, read as a terminal's window does: a Mac can hold an ending process in its
                    # last close of the terminal while that is unread (bugs.ruby-lang.org/issues/20682). This suite was red there
                    # twice on 28 December 2026 and never here; nothing else in it depends on the system.
                    try:
                        os.read(mine, 65536)
                    except OSError:
                        watched.remove(mine)
                if done.stdout in ready:
                    piece = os.read(done.stdout.fileno(), 65536)
                    if not piece:
                        break
                    said += piece
            self.assertLess(time.monotonic(), deadline, said.decode())
            return done.wait(timeout=20), said.decode()
        finally:
            if done.poll() is None:
                os.killpg(done.pid, signal.SIGKILL)
                done.wait()
            done.stdout.close()
            os.close(mine)

    def test_return_after_the_upload_starts_the_full_round(self):
        status, said = self.terminal(presses=["回到这个窗口按一下回车"])
        self.assertEqual(status, 0, said)
        self.assertEqual(self.steps(), [self.FIRST, self.CHECKED, self.ARCHIVED, self.WHOLE, self.LONG])
        subjects = self.git("log", "--format=%s", self.remote_head(), cwd=self.origin)
        self.assertIn("Mac step report: upload, exit status 0", subjects)
        self.assertIn("整轮检查全绿", said)
        # The same line once more: there is nothing left to do.
        self.assertEqual(self.beta().returncode, 0)
        self.assertEqual(len(self.steps()), 5)

    def test_return_while_it_waits_tries_again_at_once(self):
        self.plan(rounds=["no-start"])
        status, said = self.terminal("--full", presses=["想马上再试一次按回车"])
        self.assertEqual(status, 0, said)
        self.assertEqual(self.steps(), [self.WHOLE, self.WHOLE, self.LONG])

    def test_control_c_stops_it(self):
        self.plan(rounds=["compile"])
        status, said = self.terminal(until="窗口留着就行", send=signal.SIGINT)
        self.assertEqual(status, 130, said)
        self.assertIn("停了", said)

    # ---- where it does not run ----

    def test_a_step_stopped_by_hand_stops_it_too(self):
        self.plan(rounds=["stopped"])
        done = self.beta()
        self.assertEqual(done.returncode, 130, done.stdout + done.stderr)
        self.assertEqual(self.steps(), [self.FIRST])

    def test_a_second_window(self):
        other = subprocess.Popen([shutil.which("bash"), "-c", "exec -a mac-beta.sh sleep 60"],
                                 env={"PATH": os.environ["PATH"]})
        self.addCleanup(other.wait)
        self.addCleanup(other.kill)
        (self.repo / ".git" / "longroad-mac-beta.pid").write_text(f"{other.pid}\n")
        time.sleep(0.3)
        done = self.beta()
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("已经在跑了", done.stderr)
        self.assertEqual(self.steps(), [])

    def test_a_word_it_does_not_know_and_main(self):
        self.assertEqual(self.beta("--ful").returncode, 2)
        self.git("checkout", "-q", "-b", "main")
        self.assertEqual(self.beta().returncode, 2)
        self.assertEqual(self.steps(), [])

    # ---- the words it reads ----

    def test_the_words_it_reads_are_the_scripts_own(self):
        """The gate reads the round's result commit and the reports' titles: their words, in the scripts that write them."""
        close_out = (ROOT / "tools" / "mac-close-out.sh").read_text(encoding="utf-8")
        for words in ('echo "docs(progress): Mac validation results (${BRANCH} at ${HEAD_SHA})"',
                      'STOPPED="Stopped after the compile step', '(swift test exit status ${TEST_STATUS})',
                      'TEST_SCOPE="full suite (DV_SLOW_TESTS=1)"', 'TEST_SUMMARY="not run (--skip-tests)"', 'echo "swift test: ${TEST_SUMMARY}"',
                      'echo "App and widget: ${APP_SUMMARY}"', '${CONFIG}: ${BUILD_RESULT} (${BUILD_WARNINGS} warnings)',
                      "grep -E '^Release harness:'", '(exit status ${HARNESS_STATUS})', "not checked (its build failed)",
                      'HARNESS_SUMMARY="Shipping builds:', 'echo "UI tests: ${UI_SUMMARY}"', "no TEST result line",
                      'UI_SUMMARY="only ${LONGROAD_UI_ONLY}: ${UI_SUMMARY}"', 'echo "Red UI tests: ${UI_RED_TESTS}"',
                      'echo "Long runs: ${LONG_SUMMARY}"', "--long-runs)",
                      "--with-app)", "--ui-tests)", "--slow)", "--skip-tests)", "--skip-replay)"):
            self.assertIn(words, close_out)
        report = (ROOT / "tools" / "mac-report.sh").read_text(encoding="utf-8")
        self.assertTrue(re.search(r"docs\(progress\): Mac step report: ", report))
        for script, step in (("widget-sim-check.sh", "widget-sim-check"), ("testflight-upload.sh", "testflight-upload")):
            text = (ROOT / "tools" / script).read_text(encoding="utf-8")
            self.assertRegex(text, rf"mac-report\.sh {step} ")
        self.assertIn("--archive-only)", (ROOT / "tools" / "testflight-upload.sh").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
