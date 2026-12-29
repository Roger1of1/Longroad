"""tools/mac-report.sh: what a step on Roger's Mac leaves on the work branch by itself (19 December 2026).

Standard library only, so it runs on the Mac's own python3 too. The remote is a bare repository in a temporary folder, the
Mac's checkout a clone of it, and the Mac's tools are stand-ins (uname says Darwin; sw_vers, xcodebuild, df, security, openssl,
PlistBuddy and sleep answer from this file). The home folder, the log root, the build volume and the build lock are folders
of the test. So these tests show what the report holds, that it is one empty commit on the remote branch's head, that the
Mac's checkout, index and branch are left as they were, what is taken out of every line, and that a report that cannot be
made or pushed fails nothing, says why in words Roger can act on, and is printed on the terminal instead.

    python3 -I tools/mac-report/tests/test_mac_report.py
"""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
BRANCH = "claude/fixture"
REAL_GIT = shutil.which("git")

STAND_INS = {
    "uname": '#!/bin/sh\necho Darwin\n',
    "sw_vers": '#!/bin/sh\n[ "$1" = -productVersion ] && echo 15.7.7\n',
    "xcodebuild": '#!/bin/sh\n[ "$1" = -version ] && printf "Xcode 26.3\\nBuild version 17C529\\n"\n',
    # df -Pk <path>: the build volume has room, the Mac's own disk little.
    "df": ('#!/bin/sh\necho "Filesystem 1024-blocks Used Available Capacity Mounted on"\ncase "$2" in\n'
           '  *"Volumes/Longroad Build"*) echo "/dev/disk9s2 488245288 271003136 217242152 56% /Volumes/Longroad Build" ;;\n'
           '  *) echo "/dev/disk3s5 239362496 221102080 12582912 95% /System/Volumes/Data" ;;\nesac\n'),
    # The pause between two attempts to push: said, not waited.
    "sleep": '#!/bin/sh\necho "sleep $*" >> "$FAKE_CALLS"\n',
    # The signing certificate in the keychain, when FAKE_CERT_TEAM names its team.
    "security": '#!/bin/sh\n[ -n "${FAKE_CERT_TEAM:-}" ] || exit 1\necho "-----BEGIN CERTIFICATE-----"\n',
    "openssl": ('#!/bin/sh\ncat >/dev/null\n[ -n "${FAKE_CERT_TEAM:-}" ] || exit 1\n'
                'echo "subject=UID = ABCDEF, CN = Apple Development: Somebody Example (X1Y2Z3A4B5), '
                'OU = $FAKE_CERT_TEAM, O = Somebody Example, C = US"\n'),
    # PlistBuddy -c <command> <Info.plist>: what the test wrote beside the plist.
    "PlistBuddy": ('#!/bin/sh\n[ "$1" = -c ] || exit 2\ncase "$2" in\n'
                   '  Print) cat "$3.print" 2>/dev/null || exit 1 ;;\n'
                   '  "Print :Distributions") cat "$3.distributions" 2>/dev/null || '
                   '{ echo "Print: Entry, \\":Distributions\\", Does Not Exist" >&2; exit 1; } ;;\n'
                   '  *) exit 2 ;;\nesac\n'),
}

PLIST_KEYS = """Dict {
    ArchiveVersion = 2
    ApplicationProperties = Dict {
        ApplicationPath = Applications/Longroad.app
        SigningIdentity = Apple Distribution: Somebody Example (M5N6P7Q8R9)
        Team = M5N6P7Q8R9
    }
    CreationDate = Sat Dec 19 07:46:02 UTC 2026
    Name = Longroad Beta
    SchemeName = Longroad Beta
%s}
"""

DISTRIBUTIONS = """Array {
    Dict {
        destination = upload
        identifier = 6C1E2A7B-0000-4000-8000-000000000001
        teamName = Somebody Example
        accountName = somebody@example.com
        uploadDestination = App Store Connect
        uploadEvent = Dict {
            shortTitle = Uploaded
            state = success
            title = Uploaded to Apple
        }
    }
}
"""


def clean_environment(**variables):
    """This machine's environment without what a Mac round or a git hook sets, and with `variables`."""
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("LONGROAD_", "GIT_", "ASC_", "FAKE_")) and key != "DEVELOPMENT_TEAM"}
    env.update(variables)
    return env


class Fixture(unittest.TestCase):
    """A bare remote, the Mac's checkout of it on the work branch, a home folder, a log root and stand-ins for the Mac's tools."""

    script_names = ("mac-report.sh",)

    def setUp(self):
        # Resolved: on a Mac the temporary folder is reached through a link (/var), and git names a checkout by its real path.
        self.tmp = Path(tempfile.mkdtemp(prefix="mac-report-")).resolve()
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.home = self.tmp / "home"
        self.home.mkdir()
        self.logs = self.tmp / "logs"
        self.volume = self.tmp / "Volumes" / "Longroad Build"
        self.lock = self.tmp / "lock"
        self.calls_file = self.tmp / "calls.log"
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        for name, body in STAND_INS.items():
            self.stand_in(name, body)
        self.env = clean_environment(
            PATH=f"{self.bin}{os.pathsep}{os.environ['PATH']}", HOME=str(self.home), FAKE_CALLS=str(self.calls_file),
            REAL_GIT=REAL_GIT, LONGROAD_LOG_ROOT=str(self.logs), LONGROAD_BUILD_VOLUME=str(self.volume),
            LONGROAD_BUILD_LOCK=str(self.lock), LONGROAD_PLISTBUDDY=str(self.bin / "PlistBuddy"))

        self.origin = self.tmp / "origin.git"
        self.git("init", "-q", "--bare", str(self.origin), cwd=self.tmp)
        self.repo = self.tmp / "repo"
        (self.repo / "tools").mkdir(parents=True)
        for name in self.script_names:
            shutil.copy(ROOT / "tools" / name, self.repo / "tools" / name)
        (self.repo / "file.txt").write_text("one\n")
        self.prepare_checkout()
        self.git("init", "-q")
        self.git("config", "user.name", "Longroad test")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        self.git("checkout", "-q", "-b", BRANCH)
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "fixture: the head the Mac holds")
        self.git("remote", "add", "origin", str(self.origin))
        self.git("push", "-q", "-u", "origin", BRANCH)
        self.script = self.repo / "tools" / "mac-report.sh"

    # ---- the scene ----

    def prepare_checkout(self):
        """What a subclass puts into the checkout before its first commit."""

    def stand_in(self, name, body):
        (self.bin / name).write_text(body, encoding="utf-8")
        (self.bin / name).chmod(0o755)

    def git(self, *args, cwd=None, check=True):
        done = subprocess.run([REAL_GIT, *args], cwd=cwd or self.repo, env=self.env, capture_output=True, text=True, timeout=60)
        if check and done.returncode != 0:
            self.fail(f"git {' '.join(args)}: {done.stderr}")
        return done.stdout.strip()

    def another_clone(self):
        """The cloud's checkout: another clone of the remote, on the work branch."""
        other = self.tmp / "other"
        if not other.exists():
            self.git("clone", "-q", "--branch", BRANCH, str(self.origin), str(other), cwd=self.tmp)
            for key, value in (("user.name", "Cloud"), ("user.email", "cloud@example.invalid"), ("commit.gpgsign", "false")):
                self.git("config", key, value, cwd=other)
        return other

    def cloud_pushes(self, subject="docs: a push from the cloud"):
        other = self.another_clone()
        self.git("pull", "-q", "--rebase", "origin", BRANCH, cwd=other)
        self.git("commit", "-q", "--allow-empty", "-m", subject, cwd=other)
        self.git("push", "-q", "origin", BRANCH, cwd=other)
        return self.git("rev-parse", "HEAD", cwd=other)

    def archive(self, day, name, app=True, distributions=None, age=0, root=None):
        """An archive as the Organizer keeps it; `age` seconds older than now, so the newest comes first."""
        root = root or self.home / "Library" / "Developer" / "Xcode" / "Archives"
        folder = root / day / f"{name}.xcarchive"
        folder.mkdir(parents=True)
        if app:
            (folder / "Products" / "Applications" / "Longroad.app").mkdir(parents=True)
        (folder / "Info.plist").write_text("<plist/>\n")
        extra = "    Distributions = Array {\n    }\n" if distributions else ""
        (folder / "Info.plist.print").write_text(PLIST_KEYS % extra)
        if distributions:
            (folder / "Info.plist.distributions").write_text(distributions)
        self.aged(folder, age)
        return folder

    def log_folder(self, name, files, age=0):
        folder = self.logs / name
        folder.mkdir(parents=True)
        for file_name, text in files.items():
            (folder / file_name).write_text(text, encoding="utf-8")
        self.aged(folder, age)
        return folder

    @staticmethod
    def aged(path, age):
        stamp = path.stat().st_mtime - age
        os.utime(path, (stamp, stamp))

    # ---- running ----

    def report(self, *args, cwd=None, **variables):
        env = dict(self.env, **variables)
        return subprocess.run(["bash", str(self.script), *args], cwd=cwd or self.repo, env=env, capture_output=True,
                              text=True, timeout=120)

    def remote_head(self, branch=BRANCH):
        return self.git("rev-parse", f"refs/heads/{branch}", cwd=self.origin)

    def remote_message(self, commit=None):
        return self.git("log", "-1", "--format=%B", commit or self.remote_head(), cwd=self.origin)

    def calls(self):
        return self.calls_file.read_text().splitlines() if self.calls_file.exists() else []

    def assert_reported(self, done):
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("== 这一步的结果已自动报到分支上，不用贴终端。", done.stdout)
        self.assertEqual(done.stderr, "")

    def assert_not_reported(self, done, why, head, printed=False):
        """Nothing was pushed and the terminal says why; `printed`: the report itself is on the terminal, between two rules."""
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(done.stdout, "")
        self.assertIn("== 这一步的结果没能自动报到分支上：", done.stderr)
        self.assertIn(why, done.stderr)
        if printed:
            self.assertIn("   报告就在上面两条横线之间：请把那一段贴到云端会话。\n"
                          "   (mac-report: nothing was pushed. Please paste the lines between the two rules above to the cloud "
                          "session.)\n", done.stderr)
            self.assertTrue(self.printed_report(done))
        else:
            self.assertIn("   请把终端最后一屏贴到云端会话。\n"
                          "   (mac-report: nothing was pushed. Please paste the terminal's last screen to the cloud session.)\n",
                          done.stderr)
            self.assertNotIn("----------", done.stderr, "no report on the terminal")
        self.assertEqual(self.remote_head(), head, "nothing was pushed")

    def printed_report(self, done):
        """The report a step printed because it could not push it: the lines between the two rules, as the push would hold them."""
        start = "---------- mac-report: the report that could not be pushed ----------\n"
        end = "---------- mac-report: end of the report ----------\n"
        self.assertEqual((done.stderr.count(start), done.stderr.count(end)), (1, 1), done.stderr)
        self.assertTrue(done.stderr.startswith(start), "the rules and the report come first, the reason last")
        body = done.stderr.split(start, 1)[1].split(end, 1)[0]
        lines = body.splitlines()
        for line in lines:
            self.assertTrue(line.startswith("  | "), line)
        return "\n".join(line[4:] for line in lines)

    def git_that_fails(self, what, words, times=99):
        """A stand-in git whose `what` (fetch, push, commit-tree) fails its first `times` times, saying `words`. The variables."""
        self.stand_in("git", '#!/bin/sh\nfor a in "$@"; do\n  if [ "$a" = "${FAKE_GIT_FAILS:-}" ]; then\n'
                             '    n=$(cat "$FAKE_GIT_COUNT")\n    if [ "$n" -lt "$FAKE_GIT_TIMES" ]; then\n'
                             '      echo $((n + 1)) > "$FAKE_GIT_COUNT"\n      cat "$FAKE_GIT_WORDS" >&2\n      exit 128\n'
                             '    fi\n  fi\ndone\nexec "$REAL_GIT" "$@"\n')
        words_file, count = self.tmp / "git-words.txt", self.tmp / "git-count.txt"
        words_file.write_text(words, encoding="utf-8")
        count.write_text("0\n")
        if self.calls_file.exists():
            self.calls_file.unlink()
        return {"FAKE_GIT_FAILS": what, "FAKE_GIT_WORDS": str(words_file), "FAKE_GIT_COUNT": str(count),
                "FAKE_GIT_TIMES": str(times)}


class Report(Fixture):

    def test_a_step_report_is_one_empty_commit_on_the_remote_head_and_leaves_the_checkout_alone(self):
        before = self.remote_head()
        # A checkout that is not clean: a change that is staged, one that is not, a file git does not know.
        (self.repo / "file.txt").write_text("one\ntwo\n")
        (self.repo / "staged.txt").write_text("staged\n")
        self.git("add", "staged.txt")
        (self.repo / "untracked.txt").write_text("untracked\n")
        status = self.git("status", "--porcelain")
        index = self.git("ls-files", "--stage")
        refs = self.git("for-each-ref", "refs/heads", "refs/tags")
        step = self.log_folder("upload-20261218-233551-cb9597f3", {
            "archive.log": "note: building\n** ARCHIVE SUCCEEDED **\n",
            "release-harness.log": "   Beta: clean (32 needles absent)\nRelease harness: clean (Beta)\n",
            "report-notes.txt": "The archive: 2026-12-18/Longroad Beta 1.0.0 (2343.2) cb9597f3.xcarchive\n"
                                "| 2343.2 | Beta (`Longroad Beta`) | `cb9597f3` (`claude/fixture`) | 18 December 2026 | Uploaded "
                                "from the Organizer (TestFlight Internal Only) |\n"})

        done = self.report("testflight-upload", "0", "Beta 1.0.0 (2343.2) archived from cb9597f3, the release harness clean",
                           str(step))

        self.assert_reported(done)
        after = self.remote_head()
        self.assertNotEqual(after, before)
        self.assertEqual(self.git("rev-parse", f"{after}^", cwd=self.origin), before, "its parent is the remote's old head")
        self.assertEqual(self.git("rev-parse", f"{after}^{{tree}}", cwd=self.origin),
                         self.git("rev-parse", f"{before}^{{tree}}", cwd=self.origin), "an empty commit: no staged change in it")
        self.assertEqual(self.git("rev-list", "--count", f"{before}..{after}", cwd=self.origin), "1")
        # The Mac's checkout, index and branches: as they were.
        self.assertEqual(self.git("rev-parse", "HEAD"), before)
        self.assertEqual(self.git("status", "--porcelain"), status)
        self.assertEqual(self.git("ls-files", "--stage"), index)
        self.assertEqual(self.git("for-each-ref", "refs/heads", "refs/tags"), refs)

        message = self.remote_message()
        short = self.git("rev-parse", "--short", "HEAD")
        lines = message.splitlines()
        self.assertEqual(lines[0], f"docs(progress): Mac step report: testflight-upload, exit status 0 ({BRANCH} at {short})")
        self.assertIn("testflight-upload on Roger's Mac ended with exit status 0: Beta 1.0.0 (2343.2) archived from cb9597f3, "
                      "the release harness clean", message)
        self.assertRegex(message, r"Reported at \d\d:\d\d:\d\d \S+ on \d+ [A-Z][a-z]+ \d{4} \(\d{4}-\d\d-\d\d \d\d:\d\d UTC\)\.")
        self.assertIn("From the step:\n  The archive: 2026-12-18/Longroad Beta 1.0.0 (2343.2) cb9597f3.xcarchive\n"
                      "  | 2343.2 | Beta (`Longroad Beta`) |", message)
        self.assertIn(f"The checkout: {BRANCH} at {short} (commit count 1): fixture: the head the Mac holds", message)
        self.assertIn(f"  origin/{BRANCH} is at {short}: this checkout is 0 ahead and 0 behind", message)
        self.assertIn("  3 uncommitted path(s): one this head holds is named (at most 12), a new one is counted by its folder "
                      "and kind:\n     M file.txt\n    A  in the checkout's root: .txt (1)\n    ?? in the checkout's root: .txt (1)\n",
                      message)
        for name in ("staged.txt", "untracked.txt"):
            self.assertNotIn(name, message, "a name the head does not hold is not published")
        self.assertIn("A Longroad build running now: none (no build lock)", message)
        self.assertIn("macOS 15.7.7, Xcode 26.3", message)
        self.assertIn("  the Mac's own disk: 12.0 GB free of 228.3 GB", message)
        self.assertIn(f"  the T7's build volume: not mounted ({self.volume})", message)
        self.assertIn("  none (no Longroad archive in ~/Library/Developer/Xcode/Archives)", message)
        self.assertIn(f"This step's folder, {step}:\n    files: archive.log release-harness.log report-notes.txt \n"
                      "    archive.log: ** ARCHIVE SUCCEEDED **\n    Release harness: clean (Beta)", message)
        self.assertIn("  The newest archive attempt is this step's folder (above).", message)
        self.assertIn("the Mac's checkout was not touched", lines[-2])
        # A copy beside the step's own logs.
        self.assertEqual((step / "mac-report.txt").read_text().strip(), message)
        self.assertIn(f"(mac-report: testflight-upload reported to {BRANCH} as "
                      f"{self.git('rev-parse', '--short', after, cwd=self.origin)})", done.stdout)

    def test_what_a_step_leaves_to_be_looked_at_goes_with_the_report(self):
        before = self.remote_head()
        step = self.log_folder("widget-sim-20261228-211425-f03a6b242", {"run.log": "widget-sim-check: VERDICT x\n"})
        evidence = step / "evidence"
        evidence.mkdir()
        (evidence / "first-prototype.jpg").write_bytes(b"\xff\xd8 a picture")
        (evidence / "memory-regions.txt").write_text("read in /Users/roger/Library, for roger@example.com\n")
        (evidence / "a name with spaces.png").write_bytes(b"x")
        (evidence / "notes.log").write_text("another kind of file\n")
        status = self.git("status", "--porcelain")

        done = self.report("widget-sim-check", "3", "CHECK FAILED", str(step))

        self.assert_reported(done)
        after = self.remote_head()
        self.assertEqual(self.git("rev-parse", f"{after}^", cwd=self.origin), before)
        folder = "docs/ui-screenshots/widget-sim-20261228-211425-f03a6b242"
        self.assertEqual(self.git("diff", "--name-status", before, after, cwd=self.origin).splitlines(),
                         [f"A\t{folder}/first-prototype.jpg", f"A\t{folder}/memory-regions.txt"], "the two, and nothing else is changed")
        self.assertEqual(self.git("show", f"{after}:{folder}/memory-regions.txt", cwd=self.origin), "read in ~/Library, for <e-mail>")
        self.assertIn(f"To look at: {folder}/ in this commit (2 file(s) the step left).", self.remote_message())
        self.assertNotIn("empty commit", self.remote_message())
        self.assertEqual(self.git("status", "--porcelain"), status, "the checkout is as it was")

    def test_only_so_much_goes_with_a_report(self):
        before = self.remote_head()
        step = self.log_folder("widget-sim-20261228-211425-f03a6b242", {"run.log": "x\n"})
        (step / "evidence").mkdir()
        for number in range(30):
            (step / "evidence" / f"p{number:02d}.png").write_bytes(b"x" * (3_900_000 if number == 1 else 10_000))
        self.assert_reported(self.report("widget-sim-check", "3", "CHECK FAILED", str(step)))
        names = self.git("diff", "--name-only", before, self.remote_head(), cwd=self.origin).splitlines()
        self.assertEqual(len(names), 11, "as many as four megabytes hold, the large one among them")
        self.assertTrue(names[0].endswith("p00.png") and names[1].endswith("p01.png"), names[:2])

    def test_the_status_report_by_hand(self):
        done = self.report()
        self.assert_reported(done)
        message = self.remote_message()
        short = self.git("rev-parse", "--short", "HEAD")
        self.assertEqual(message.splitlines()[0], f"docs(progress): Mac status report ({BRANCH} at {short})")
        self.assertIn("The Mac's state, asked for by hand (tools/mac-report.sh).", message)
        self.assertIn("  no uncommitted change", message)
        self.assertIn(f"The log root, {self.logs}, newest first (at most 10):\n  no such folder", message)
        self.assertNotIn("This step's folder", message)
        self.assertNotIn("complained", message, "no tool complained: the report has no such part")
        self.assertIn("(mac-report: status reported to", done.stdout)

    def test_a_checkout_ahead_and_behind_reports_on_the_remotes_head_and_pushes_no_local_commit(self):
        # A round's result commit whose push was refused stays on the Mac; the cloud pushed since.
        self.git("commit", "-q", "--allow-empty", "-m", "docs(progress): Mac validation results (stuck on the Mac)")
        local = self.git("rev-parse", "HEAD")
        cloud = self.cloud_pushes()

        done = self.report("mac-close-out", "1", "the round stopped before its result was pushed, at the push of its result commit")

        self.assert_reported(done)
        after = self.remote_head()
        self.assertEqual(self.git("rev-parse", f"{after}^", cwd=self.origin), cloud, "on the remote's head, not the Mac's")
        self.assertEqual(self.git("cat-file", "-t", local, cwd=self.origin, check=False), "", "the local commit was not pushed")
        self.assertEqual(self.git("rev-parse", "HEAD"), local)
        message = self.remote_message()
        self.assertIn("(commit count 2): docs(progress): Mac validation results (stuck on the Mac)", message)
        self.assertIn(f"is at {cloud[:7]}", message)
        self.assertIn("this checkout is 1 ahead and 1 behind", message)
        # The next pull on the Mac replays the local commit over the report, as it does over a push from the cloud.
        self.git("pull", "-q", "--rebase", "origin", BRANCH)
        self.assertEqual(self.git("rev-parse", "HEAD^"), after)
        self.assertEqual(self.git("log", "-1", "--format=%s"), "docs(progress): Mac validation results (stuck on the Mac)")

    def test_the_remote_branch_s_copy_read_from_a_pipe_reports_from_a_checkout_that_is_behind_and_not_clean(self):
        # The line for Roger when the Mac's checkout cannot be pulled: nothing is pulled, the checkout is not touched.
        self.cloud_pushes("tools: a newer script on the remote")
        (self.repo / "file.txt").write_text("changed on the Mac\n")
        (self.repo / "tools" / "mac-report.sh").write_text("#!/bin/sh\necho 'the old copy ran' >&2\nexit 9\n")
        status = self.git("status", "--porcelain")
        head = self.git("rev-parse", "HEAD")
        line = f"git fetch -q origin && git show origin/{BRANCH}:tools/mac-report.sh | bash"
        done = subprocess.run(line, shell=True, cwd=self.repo, env=self.env, capture_output=True, text=True, timeout=120)
        self.assert_reported(done)
        message = self.remote_message()
        self.assertIn("docs(progress): Mac status report", message.splitlines()[0])
        self.assertIn("this checkout is 0 ahead and 1 behind", message)
        self.assertIn("  2 uncommitted path(s): one this head holds is named", message)
        self.assertIn("     M file.txt\n     M tools/mac-report.sh\n", message)
        self.assertIn("macOS 15.7.7, Xcode 26.3", message, "the lines after the first command that could read the pipe")
        self.assertEqual(message.splitlines()[-1], "It shows what the Mac held when it was made. An upload is on record only "
                                                   "where a line above shows one.")
        self.assertEqual((self.git("status", "--porcelain"), self.git("rev-parse", "HEAD")), (status, head))
        # With arguments.
        done = subprocess.run(line + " -s -- --print widget-sim-check 0 'CHECK PASSED'", shell=True, cwd=self.repo, env=self.env,
                              capture_output=True, text=True, timeout=120)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("widget-sim-check on Roger's Mac ended with exit status 0: CHECK PASSED", done.stdout)

    def test_every_tool_runs_in_the_c_locale_whatever_the_mac_s_language_is(self):
        # In a UTF-8 locale macOS's cut, sed and tr stop at a line that is not UTF-8, and git may not speak English, whose
        # words the script reads for the kind of a failure. Linux's tools do neither, so the test asks the tools what they see.
        seen = self.tmp / "locale.log"
        self.stand_in("sw_vers", '#!/bin/sh\necho "sw_vers: ${LC_ALL:-unset}" >> "$FAKE_LOCALE_SEEN"\necho 15.7.7\n')
        self.stand_in("git", '#!/bin/sh\nfor a in "$@"; do\n  case "$a" in fetch | push | commit-tree | status) '
                             'echo "git $a: ${LC_ALL:-unset}" >> "$FAKE_LOCALE_SEEN" ;; esac\ndone\nexec "$REAL_GIT" "$@"\n')
        # A locale this machine may not have: bash itself warns of one it cannot set (LC_ALL), which is not the script's word.
        for variables in ({"LANG": "zh_CN.UTF-8"}, {"LC_ALL": "en_US.UTF-8", "LANGUAGE": "zh_CN:zh"}):
            with self.subTest(variables=variables):
                seen.write_text("")
                done = self.report(FAKE_LOCALE_SEEN=str(seen), **variables)
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assertIn("== 这一步的结果已自动报到分支上，不用贴终端。", done.stdout)
                self.assertEqual([line for line in done.stderr.splitlines() if "setlocale" not in line], [])
                self.assertEqual(sorted(set(seen.read_text().splitlines())),
                                 ["git commit-tree: C", "git fetch: C", "git push: C", "git status: C", "sw_vers: C"])

    def test_no_command_of_the_script_reads_its_input(self):
        # A command that read the input would take the rest of a script read from a pipe, or wait at the terminal.
        done = subprocess.run(["bash", str(self.script)], cwd=self.repo, env=self.env, input="a line nobody reads\n",
                              capture_output=True, text=True, timeout=120)
        self.assert_reported(done)

    def test_a_remote_over_ssh_is_never_waited_for_at_the_terminal(self):
        # ssh asks for a passphrase at the terminal, past git's own switch: the report's fetch and push run it in batch mode,
        # unless the Mac names an ssh command of its own.
        seen = self.tmp / "ssh-command.log"
        self.stand_in("git", '#!/bin/sh\nfor a in "$@"; do\n  case "$a" in fetch | push) '
                             'echo "$a: ${GIT_SSH_COMMAND:-unset}" >> "$FAKE_SSH_SEEN" ;; esac\ndone\nexec "$REAL_GIT" "$@"\n')

        def commands(**variables):
            seen.write_text("")
            self.assert_reported(self.report(FAKE_SSH_SEEN=str(seen), **variables))
            return sorted(set(seen.read_text().splitlines()))

        batch = "ssh -o BatchMode=yes -o ConnectTimeout=20"
        self.assertEqual(commands(), [f"fetch: {batch}", f"push: {batch}"])
        self.assertEqual(commands(GIT_SSH_COMMAND="ssh -i ~/.ssh/other"), ["fetch: ssh -i ~/.ssh/other", "push: ssh -i ~/.ssh/other"])
        self.assertEqual(commands(GIT_SSH="/usr/bin/ssh"), ["fetch: unset", "push: unset"])
        self.git("config", "core.sshCommand", "ssh -i ~/.ssh/third")
        self.assertEqual(commands(), ["fetch: unset", "push: unset"], "git's own setting is left to git")

    def test_the_terminal_s_error_stream_kept_for_the_way_out_is_not_handed_to_the_fetch_or_the_push(self):
        # While the report is written the terminal's error stream is kept under number 3. A helper that git or ssh leaves
        # running (a credential cache, a shared connection) would hold it open, and a step whose output is read through a
        # pipe would then never end: the fetch and the push run without it.
        seen = self.tmp / "streams.log"
        self.stand_in("git", '#!/bin/sh\nfor a in "$@"; do\n  case "$a" in fetch | push)\n'
                             '    if (: >&3) 2>/dev/null; then echo "$a: 3 is open" >> "$FAKE_STREAMS_SEEN"; '
                             'else echo "$a: 3 is closed" >> "$FAKE_STREAMS_SEEN"; fi ;;\n  esac\ndone\nexec "$REAL_GIT" "$@"\n')
        self.assert_reported(self.report(FAKE_STREAMS_SEEN=str(seen)))
        self.assertEqual(seen.read_text().splitlines(), ["fetch: 3 is closed", "push: 3 is closed"])

    def test_two_reports_in_a_row_from_a_checkout_that_did_not_pull(self):
        first = self.report("widget-sim-check", "0", "CHECK PASSED")
        self.assert_reported(first)
        one = self.remote_head()
        second = self.report("testflight-upload", "1", "nothing built")
        self.assert_reported(second)
        two = self.remote_head()
        self.assertEqual(self.git("rev-parse", f"{two}^", cwd=self.origin), one)
        self.assertIn("this checkout is 0 ahead and 1 behind", self.remote_message())

    def test_a_push_that_loses_a_race_is_made_again_on_the_new_head_and_never_forced(self):
        # The cloud pushes between this report's fetch and its push: a stand-in git runs the cloud's push before the first push.
        other = self.another_clone()
        race = self.tmp / "race.sh"
        race.write_text(f'cd "{other}" && "$REAL_GIT" commit -q --allow-empty -m "docs: pushed in between" && '
                        f'"$REAL_GIT" push -q origin {BRANCH}\n')
        self.stand_in("git", '#!/bin/sh\nif [ -n "${FAKE_RACE:-}" ] && [ ! -e "${FAKE_RACE}.done" ]; then\n'
                             '  for a in "$@"; do\n    if [ "$a" = push ]; then\n      : > "${FAKE_RACE}.done"\n'
                             '      sh "${FAKE_RACE}" >/dev/null 2>&1\n      break\n    fi\n  done\nfi\nexec "$REAL_GIT" "$@"\n')

        done = self.report("widget-sim-check", "0", "CHECK PASSED", FAKE_RACE=str(race))

        self.assert_reported(done)
        self.assertTrue(Path(f"{race}.done").exists(), "the race was run")
        between = self.git("rev-parse", "HEAD", cwd=other)
        after = self.remote_head()
        self.assertEqual(self.git("rev-parse", f"{after}^", cwd=self.origin), between, "made again on the head pushed in between")
        self.assertEqual(self.git("log", "--format=%s", "-3", after, cwd=self.origin).splitlines()[1], "docs: pushed in between")
        self.assertEqual(self.calls(), ["sleep 3"], "one pause, then the second attempt")

    def test_the_archives_and_what_xcode_wrote_about_their_distribution(self):
        self.archive("2026-12-18", "Longroad Beta 1.0.0 (2343.2) cb9597f3", distributions=DISTRIBUTIONS, age=0)
        self.archive("2026-12-07", "Longroad Beta 1.0.0 (2316.2) 9d384bfa", age=100)
        self.archive("2026-12-03", "Longroad Beta 1.0.0 (2290.2) 0db3657b", app=False, age=200)
        self.archive("2026-12-02", "Longroad Beta 1.0.0 (2258.2) 49332d05", age=300)
        self.archive("2026-12-01", "Longroad Beta 1.0.0 (2240.2) aaaaaaaa", age=400)
        self.archive("2026-12-01", "Another App 1.0 (1) bbbbbbbb", age=50)
        self.volume.mkdir(parents=True)
        kept = self.volume / "Xcode Archives (from the Mac)"
        self.archive("2026-11-28", "Longroad Beta 1.0.0 (2200.2) cccccccc", age=500, root=kept)
        self.archive("2026-11-25", "Longroad Beta 1.0.0 (2150.2) dddddddd", age=600, root=kept)

        done = self.report()

        self.assert_reported(done)
        message = self.remote_message()
        keys = "Info.plist keys: ArchiveVersion ApplicationProperties CreationDate Name SchemeName"
        self.assertIn("Longroad archives on the Mac, newest first (at most 4):\n"
                      "  2026-12-18/Longroad Beta 1.0.0 (2343.2) cb9597f3.xcarchive: holds Longroad.app; "
                      f"{keys} Distributions; distribution record: destination = upload; "
                      "identifier = <not shown>; teamName = <not shown>; accountName = <not shown>; "
                      "uploadDestination = App Store Connect; shortTitle = Uploaded; state = success; "
                      "title = Uploaded to Apple\n"
                      "  2026-12-07/Longroad Beta 1.0.0 (2316.2) 9d384bfa.xcarchive: holds Longroad.app; "
                      f"{keys}; no distribution record\n"
                      "  2026-12-03/Longroad Beta 1.0.0 (2290.2) 0db3657b.xcarchive: NO Longroad.app in it (an archive that "
                      f"failed, or one being made); {keys}; no distribution record\n"
                      "  2026-12-02/Longroad Beta 1.0.0 (2258.2) 49332d05.xcarchive: holds Longroad.app; "
                      f"{keys}; no distribution record\n"
                      "  moved to the T7: 2 older archive(s), the newest Longroad Beta 1.0.0 (2200.2) cccccccc.xcarchive\n",
                      message)
        self.assertNotIn("2240.2", message, "four at most")
        self.assertNotIn("Another App", message)
        # The plist's own lines hold a signing identity and a team: only its keys' names are read.
        for secret in ("M5N6P7Q8R9", "Somebody Example", "somebody@example.com"):
            self.assertNotIn(secret, message)
        self.assertIn("  the T7's build volume: 207.2 GB free of 465.6 GB", message)

    def test_an_archive_without_a_plist_or_without_plistbuddy(self):
        folder = self.archive("2026-12-18", "Longroad Beta 1.0.0 (2343.2) cb9597f3")
        (folder / "Info.plist").unlink()
        self.assertIn("holds Longroad.app; no Info.plist in it", self.report("--print").stdout)
        (folder / "Info.plist").write_text("<plist/>\n")
        printed = self.report("--print", LONGROAD_PLISTBUDDY=str(self.tmp / "no-such-tool")).stdout
        self.assertIn("holds Longroad.app; its Info.plist was not read (no PlistBuddy here)", printed)

    def test_the_log_root_with_the_newest_check_and_the_newest_archive_attempt(self):
        self.log_folder("widget-sim-20261218-151702-c806f1c8", {"run.log": (
            "widget-sim-check: step 01: home\n"
            "widget-sim-check: VERDICT prototype: 46 distinct pictures, 47 changes, 4 changes of action\n"
            "widget-sim-check: VERDICT FIRST FRAMES CLEAN\n"
            "widget-sim-check: VERDICT MEMORY OK: the widget extension's peak 54.9 MB, steady 46.1 MB (budget 58 MB)\n"
            "widget-sim-check: CHECK PASSED: motion-test, prototype: each moves, changes action and shows the figure\n")}, age=10)
        self.log_folder("widget-sim-20261217-125942-4f3792f8", {"run.log": "widget-sim-check: CHECK PASSED: the older one\n"},
                        age=500)
        self.log_folder("upload-20261218-233551-cb9597f3", {
            "archive.log": ("/Users/somebody/Longroad/App/Home.swift:3:1: error: cannot find 'x' in scope\n"
                            "/Users/somebody/Longroad/App/Home.swift:3:1: error: cannot find 'x' in scope\n"
                            "** ARCHIVE FAILED **\n")}, age=20)
        self.log_folder("upload-20261207-072516-9d384bfa", {"archive.log": "** ARCHIVE SUCCEEDED **\n"}, age=600)
        self.log_folder("20261218-230926-b27a6b32", {"build.log": "** BUILD SUCCEEDED **\n"}, age=30)

        done = self.report()

        self.assert_reported(done)
        message = self.remote_message()
        self.assertIn(f"The log root, {self.logs}, newest first (at most 10):\n"
                      "  widget-sim-20261218-151702-c806f1c8\n  upload-20261218-233551-cb9597f3\n  20261218-230926-b27a6b32\n"
                      "  widget-sim-20261217-125942-4f3792f8\n  upload-20261207-072516-9d384bfa\n"
                      "  The newest simulator check, widget-sim-20261218-151702-c806f1c8:\n"
                      "    widget-sim-check: VERDICT prototype: 46 distinct pictures, 47 changes, 4 changes of action\n"
                      "    widget-sim-check: VERDICT FIRST FRAMES CLEAN\n"
                      "    widget-sim-check: VERDICT MEMORY OK: the widget extension's peak 54.9 MB, steady 46.1 MB (budget 58 MB)\n"
                      "    widget-sim-check: CHECK PASSED: motion-test, prototype: each moves, changes action and shows the figure\n"
                      "  The newest archive attempt, upload-20261218-233551-cb9597f3:\n"
                      "    files: archive.log \n"
                      "    archive.log: ** ARCHIVE FAILED **\n"
                      "      ~/Longroad/App/Home.swift:3:1: error: cannot find 'x' in scope\n", message)
        self.assertNotIn("the older one", message)
        self.assertNotIn("step 01", message)

    def test_a_check_that_was_stopped_shows_its_last_lines_and_a_round_its_newest_file(self):
        check = self.log_folder("widget-sim-20261219-080000-cb9597f3", {"run.log": (
            "widget-sim-check: step 01: home\nwidget-sim-check: step 02: the gallery\nwidget-sim-check: step 03: Add Widget\n"
            "widget-sim-check: step 04: filming\n")})
        message = self.report("--print", "widget-sim-check", "130", "stopped with ^C", str(check)).stdout
        self.assertIn(f"This step's folder, {check}:\n"
                      "    no verdict line in its run.log (a check that is running, or one that was stopped); its last lines:\n"
                      "    widget-sim-check: step 02: the gallery\n    widget-sim-check: step 03: Add Widget\n"
                      "    widget-sim-check: step 04: filming\n", message)
        self.assertIn("  The newest simulator check is this step's folder (above).", message)
        self.assertIn("  No archive attempt's folder there.", message)

        round_folder = self.log_folder("20261219-090000-cb9597f3", {
            "compile-package.log": "Compiling\n", "build.log": "one\ntwo\nthree\nfour\nfive\nsix\n** BUILD FAILED **\n"})
        self.aged(round_folder / "compile-package.log", 60)
        message = self.report("--print", "mac-close-out", "130", "the round stopped, in the compile step", str(round_folder)).stdout
        self.assertIn(f"This step's folder, {round_folder}:\n    files: build.log compile-package.log \n"
                      "    the newest, build.log, ends:\n      three\n      four\n      five\n      six\n      ** BUILD FAILED **\n",
                      message)

    def test_a_log_whose_tail_is_not_text_does_not_stop_the_report(self):
        # A NUL (git refuses one in a message), a colour code, a carriage return, a byte that is not UTF-8: a build's log can
        # hold each. The control bytes are dropped, the lines stay, and the report is pushed.
        folder = self.log_folder("20261219-090000-cb9597f3", {})
        (folder / "build.log").write_bytes(
            b"plain line\nwith a NUL \x00 in it\n\x1b[31mred\x1b[0m: a colour code\nprogress 1/2\rprogress 2/2\n"
            b"not UTF-8: \xff\xfe here\n" + "中文也在：编译失败\n".encode("utf-8"))
        before = self.remote_head()
        done = self.report("mac-close-out", "1", "the round stopped, in the compile step", str(folder))
        self.assert_reported(done)
        self.assertEqual(self.git("rev-parse", f"{self.remote_head()}^", cwd=self.origin), before)
        raw = subprocess.run([REAL_GIT, "cat-file", "commit", self.remote_head()], cwd=self.origin, env=self.env,
                             capture_output=True, timeout=60).stdout
        for byte in (b"\x00", b"\x1b", b"\r"):
            self.assertNotIn(byte, raw)
        message = raw.decode("utf-8")  # git stores the two bytes that are not UTF-8 as the Latin-1 letters they would be
        for line in ("      with a NUL  in it\n", "      [31mred[0m: a colour code\n", "      progress 1/2progress 2/2\n",
                     "      not UTF-8: \u00ff\u00fe here\n", "      中文也在：编译失败\n"):
            self.assertIn(line, message)
        self.assertIn(b"      not UTF-8: \xff\xfe here\n", (folder / "mac-report.txt").read_bytes())

    def test_a_log_with_a_byte_that_is_not_text_is_still_searched_for_its_lines(self):
        # grep calls a file with a NUL in it binary and says "binary file matches" in place of the lines: the logs are read
        # as text whatever they hold.
        check = self.logs / "widget-sim-20261219-080000-cb9597f3"
        check.mkdir(parents=True)
        (check / "run.log").write_bytes(b"widget-sim-check: step 01\nxcodebuild said \x00\xff this\n"
                                        b"widget-sim-check: VERDICT FIRST FRAMES CLEAN\n"
                                        b"widget-sim-check: CHECK PASSED: prototype: it moves\n")
        attempt = self.logs / "upload-20261219-090000-cb9597f3"
        attempt.mkdir()
        (attempt / "archive.log").write_bytes(b"a NUL \x00 early\n/x/Home.swift:3:1: error: cannot find 'x' in scope\n"
                                              b"** ARCHIVE FAILED **\n")
        (attempt / "release-harness.log").write_bytes(b"\x00\nFAIL Beta: a needle is present\nRelease harness: FAILED\n")
        (attempt / "export.log").write_bytes(b"\x00\n** EXPORT FAILED **\n")
        message = self.report("--print").stdout
        self.assertIn("    widget-sim-check: VERDICT FIRST FRAMES CLEAN\n"
                      "    widget-sim-check: CHECK PASSED: prototype: it moves\n", message)
        self.assertIn("    archive.log: ** ARCHIVE FAILED **\n      /x/Home.swift:3:1: error: cannot find 'x' in scope\n"
                      "    FAIL Beta: a needle is present\n    Release harness: FAILED\n"
                      "    export.log: ** EXPORT FAILED **\n", message)
        self.assertNotIn("inary file", message)

    def test_what_a_tool_complains_of_is_part_of_the_report(self):
        # A tool of the Mac that does not take an option this script gives it: the line that tool would have filled is empty,
        # and the report says why by itself. (Written and tested on Linux; the first report from the Mac is the test of this.)
        self.archive("2026-12-18", "Longroad Beta 1.0.0 (2343.2) cb9597f3", distributions=DISTRIBUTIONS)
        self.stand_in("paste", '#!/bin/sh\ncat >/dev/null\n'
                               'echo "paste: illegal option -- s (in /Users/somebody/bin, for A1B2C3D4E5)" >&2\nexit 1\n')
        done = self.report(LONGROAD_REPORT_REDACT="A1B2C3D4E5")
        self.assert_reported(done)
        message = self.remote_message()
        self.assertIn("Info.plist keys: none read; distribution record: present, with no value read\n", message)
        self.assertIn("\n\nWhat the Mac's tools complained of while this was gathered (at most 8 lines; usually there is none):\n"
                      "  paste: illegal option -- s (in ~/bin, for <removed>)\n"
                      "  paste: illegal option -- s (in ~/bin, for <removed>)\n\n"
                      "Generated by tools/mac-report.sh:", message)
        self.assertEqual(message.splitlines()[-1], "It shows what the Mac held when it was made. An upload is on record only "
                                                   "where a line above shows one.")
        # Eight lines at most.
        self.stand_in("awk", '#!/bin/sh\ncat >/dev/null\nfor n in 1 2 3 4 5 6 7 8 9 10 11 12; do echo "awk: complaint $n" >&2; done\n')
        printed = self.report("--print").stdout
        self.assertIn("  the Mac's own disk: not known (df gave nothing)\n", printed)
        part = printed.split("usually there is none):\n", 1)[1].split("\n\n", 1)[0]
        self.assertEqual(part.splitlines(), [f"  awk: complaint {n}" for n in range(1, 9)])

    def test_nothing_secret_goes_out(self):
        team, key, issuer = "A1B2C3D4E5", "KEY1234567", "69a6de70-03db-47e3-e053-5b8c7c11a4d1"
        log = ("error: No profiles for 'com.longroad.app' were found for team ID \"Z9Y8X7W6V5\"\n"
               "error: DEVELOPMENT_TEAM=K1K2K3K4K5 is not a member\n"
               "error: Signing with Apple Distribution: Somebody Example (M5N6P7Q8R9) failed\n"
               "error: the account somebody@example.com has no access\n"
               "error: /Users/somebody/Longroad/project.yml: no such team\n"
               f"error: profile belongs to {team}, key {key}, issuer {issuer}, word1234 and other-5678\n"
               "** ARCHIVE FAILED **\n")
        secrets = ("Z9Y8X7W6V5", "K1K2K3K4K5", "M5N6P7Q8R9", "Somebody Example", "somebody@example.com", "/Users/somebody",
                   team, key, issuer, "word1234", "other-5678")
        config = self.home / ".config" / "longroad"
        config.mkdir(parents=True)

        made = []

        def run_with(**variables):
            head = self.remote_head()
            made.append(None)
            step = self.log_folder(f"upload-20261219-00000{len(made)}-aaaaaaaa", {
                "archive.log": log, "report-notes.txt": f"The team is {team}, the key {key}.\n"})
            done = self.report("testflight-upload", "1", f"the archive failed for team {team}", str(step), **variables)
            self.assert_reported(done)
            message = self.remote_message()
            self.assertEqual(self.git("rev-parse", f"{self.remote_head()}^", cwd=self.origin), head)
            for text in (message, (step / "mac-report.txt").read_text(), done.stdout, done.stderr):
                for secret in secrets:
                    self.assertNotIn(secret, text)
            self.assertIn('for team ID "<team>"', message)
            self.assertIn("error: DEVELOPMENT_TEAM=<team> is not a member", message)
            self.assertIn("error: Signing with <signing identity> failed", message)
            self.assertIn("error: the account <e-mail> has no access", message)
            self.assertIn("error: ~/Longroad/project.yml: no such team", message)
            self.assertIn("ended with exit status 1: the archive failed for team <team>", message)
            self.assertIn("  The team is <removed>, the key <removed>.", message)
            self.assertNotIn(str(self.origin), message, "no remote address either")
            return message

        with self.subTest("the environment, as tools/testflight-upload.sh passes them"):
            run_with(LONGROAD_REPORT_REDACT=f"{team} {key} {issuer} word1234 other-5678")
        with self.subTest("the environment's own names"):
            run_with(DEVELOPMENT_TEAM=team, ASC_KEY_ID=key, ASC_ISSUER_ID=issuer, LONGROAD_REPORT_REDACT="word1234 other-5678")
        with self.subTest("~/.config/longroad/asc.env"):
            (config / "asc.env").write_text(f'# IDs, not secrets\nLONGROAD_TEAM_ID={team}\nASC_KEY_ID="{key}"\n'
                                            f"ASC_ISSUER_ID = {issuer}\n")
            run_with(LONGROAD_REPORT_REDACT="word1234 other-5678")
            (config / "asc.env").unlink()
        with self.subTest("the team of the signing certificate"):
            run_with(FAKE_CERT_TEAM=team, LONGROAD_REPORT_REDACT=f"{key} {issuer} word1234 other-5678")

    def test_the_ids_in_a_log_s_lines_are_taken_out_whoever_names_them(self):
        # No variable and no file names these: a device's identifier, a profile's or an issuer's UUID, a key file's name.
        device, old_device = "00008110-001A2B3C4D5E6F78", "00008030-000123456789ABCD"
        uuid, lower = "6C1E2A7B-1234-4ABC-8DEF-0123456789AB", "69a6de70-03db-47e3-e053-5b8c7c11a4d1"
        log = (f"error: Device \"iPhone\" ({device}) is not registered in the profile {uuid}\n"
               f"error: Unable to find a destination matching id:{old_device}\n"
               f"error: AuthKey_KEY7654321.p8 was not found for the issuer {lower}\n"
               "error: a commit, 9d384bfa1c2e4f60718293a4b5c6d7e8f9012345, and a count, 12345678-1234, stay as they are\n"
               "** ARCHIVE FAILED **\n")
        step = self.log_folder("upload-20261219-000001-aaaaaaaa", {"archive.log": log})
        done = self.report("testflight-upload", "1", "the archive failed", str(step))
        self.assert_reported(done)
        message = self.remote_message()
        for secret in (device, old_device, uuid, lower, "KEY7654321"):
            for text in (message, (step / "mac-report.txt").read_text(), done.stdout, done.stderr):
                self.assertNotIn(secret, text)
        self.assertIn('error: Device "iPhone" (<device id>) is not registered in the profile <uuid>', message)
        self.assertIn("error: Unable to find a destination matching id:<device id>", message)
        self.assertIn("error: AuthKey_<removed>.p8 was not found for the issuer <uuid>", message)
        self.assertIn("error: a commit, 9d384bfa1c2e4f60718293a4b5c6d7e8f9012345, and a count, 12345678-1234, stay as they are",
                      message)

    def test_a_word_too_short_or_with_a_pattern_in_it_is_not_a_word_to_take_out(self):
        done = self.report("widget-sim-check", "0", "the build and a.*b went well", "",
                           LONGROAD_REPORT_REDACT="build a.*b [x] * went")
        self.assert_reported(done)
        self.assertIn("ended with exit status 0: the build and a.*b went well", self.remote_message())

    def test_the_build_lock_s_owner(self):
        def lock(who, pid):
            shutil.rmtree(self.lock, True)
            self.lock.mkdir()
            (self.lock / "pid").write_text(f"{pid}\n")
            (self.lock / "who").write_text(f"{who}\n")
            (self.lock / "since").write_text("23:09:26 on 18 December 2026\n")

        def running(name):
            script = self.tmp / f"{name}.sh"
            script.write_text("read line\n")
            child = subprocess.Popen(["bash", str(script)], stdin=subprocess.PIPE)
            self.addCleanup(child.wait)
            self.addCleanup(child.stdin.close)
            return child.pid

        line = "A Longroad build running now: "
        lock("widget-sim-check", running("widget-sim-check"))
        pid = (self.lock / "pid").read_text().strip()
        self.assertIn(f"{line}widget-sim-check, since 23:09:26 on 18 December 2026 (PID {pid}, still running)\n",
                      self.report("--print", "testflight-upload", "1", "the build lock is held").stdout)
        lock("testflight-upload", running("testflight-upload"))
        self.assertIn(f"{line}this step itself (testflight-upload, since 23:09:26 on 18 December 2026)\n",
                      self.report("--print", "testflight-upload", "0", "archived").stdout)
        ended = subprocess.Popen(["true"])
        ended.wait()
        lock("mac-close-out", ended.pid)
        self.assertIn(f"{line}none (the lock's last owner, mac-close-out since 23:09:26 on 18 December 2026, has ended)\n",
                      self.report("--print").stdout)
        # A PID that lives but runs none of the three scripts (the number was used again).
        lock("mac-close-out", os.getpid())
        self.assertIn(f"{line}none (the lock's last owner, mac-close-out", self.report("--print").stdout)

    def test_the_uncommitted_paths_the_head_holds_are_named_and_limited(self):
        for number in range(15):
            (self.repo / f"tracked-{number:02d}.txt").write_text("a\n")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "fixture: fifteen files")
        self.git("push", "-q", "origin", BRANCH)
        for number in range(15):
            (self.repo / f"tracked-{number:02d}.txt").write_text("b\n")
        for number in range(9):
            (self.repo / f"private-note-{number}.txt").write_text("x\n")
        message = self.report("--print").stdout
        self.assertIn("  24 uncommitted path(s): one this head holds is named (at most 12), a new one is counted", message)
        self.assertEqual(message.count(" M tracked-"), 12)
        self.assertIn("    ?? in the checkout's root: .txt (9)\n", message)
        self.assertNotIn("private-note", message)
        self.assertNotIn("more group(s)", message)
        # New paths of more than twelve kinds: twelve groups, and how many are left out.
        for number in range(14):
            (self.repo / f"private-note.k{number:02d}").write_text("x\n")
        message = self.report("--print").stdout
        self.assertEqual(message.count("    ?? in the checkout's root: "), 12)
        self.assertIn("    ?? in the checkout's root: .txt (9)\n", message, "the largest group first")
        self.assertIn("    and 3 more group(s) of new paths\n", message)

    def test_a_new_path_is_counted_by_its_folder_and_kind_and_never_named(self):
        # The repository is public. What the head holds is a name its readers know; anything else on the Mac is Roger's own.
        for name in ("docs/shots/home.png", "docs/guide.md", "tools/keep.sh", "old name.txt", "to-go.txt"):
            (self.repo / name).parent.mkdir(parents=True, exist_ok=True)
            (self.repo / name).write_text("a\n")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "fixture: a few folders")
        self.git("push", "-q", "origin", BRANCH)
        secret_names = ("passport-scan", "tax return 2026", "Roger private", "diary", "salary", "renamed-to-secret", "résumé-草稿",
                        "id_rsa", "deep", "hidden-notes", "new-secret-folder", "inner", "taxes")
        (self.repo / "docs" / "guide.md").write_text("changed\n")                       # a change to a name the head holds
        (self.repo / "to-go.txt").unlink()                                              # and a deletion of one
        (self.repo / "docs" / "shots" / "passport-scan.png").write_text("x\n")          # new, in a folder the head holds
        (self.repo / "docs" / "shots" / "salary.png").write_text("x\n")
        (self.repo / "docs" / "shots" / "deep" / "er").mkdir(parents=True)              # a new folder under it
        (self.repo / "docs" / "shots" / "deep" / "er" / "diary.txt").write_text("x\n")
        (self.repo / "tax return 2026.pdf").write_text("x\n")                           # a space in the name: git quotes it
        (self.repo / "Roger private").mkdir()                                           # a folder git does not know
        (self.repo / "Roger private" / "diary.md").write_text("x\n")
        (self.repo / "id_rsa").write_text("x\n")                                        # no extension
        (self.repo / "résumé-草稿.docx").write_text("x\n")                               # not ASCII
        (self.repo / "tools" / "salary.unreasonablylongextension").write_text("x\n")    # an extension that could be a word
        (self.repo / "tools" / "passport-scan.jpeg").write_text("x\n")
        self.git("add", "tools/passport-scan.jpeg")                                     # new in the index
        for name in ("tools/hidden-notes/a.md", "new-secret-folder/inner/taxes.pdf"):   # new in the index, in new folders:
            (self.repo / name).parent.mkdir(parents=True)                               # git names each file, so the folder
            (self.repo / name).write_text("x\n")                                        # given is the nearest the head holds
            self.git("add", name)
        self.git("mv", "old name.txt", "renamed-to-secret.txt")                         # a rename: the old name is known
        status = self.git("status", "--porcelain")

        done = self.report("status")

        self.assert_reported(done)
        message = self.remote_message()
        self.assertIn("  14 uncommitted path(s): one this head holds is named (at most 12), a new one is counted by its folder and "
                      "kind:\n", message)
        block = message.split("a new one is counted by its folder and kind:\n", 1)[1].split("A Longroad build running now", 1)[0]
        self.assertEqual(sorted(block.splitlines()), sorted([
            "     M docs/guide.md",
            "     D to-go.txt",
            "    R  old name.txt -> a new path in the checkout's root: .txt",
            "    ?? in docs/shots/: .png (2)",
            "    ?? in docs/shots/: a folder (1)",
            "    ?? in the checkout's root: .pdf (1)",
            "    ?? in the checkout's root: a folder (1)",
            "    ?? in the checkout's root: a file with no extension (1)",
            "    ?? in the checkout's root: .docx (1)",
            "    ?? in tools/: a file (1)",
            "    A  in tools/: .jpeg (1)",
            "    A  in tools/: .md (1)",
            "    A  in the checkout's root: .pdf (1)",
        ]))
        for name in secret_names:
            self.assertNotIn(name, message)
            self.assertNotIn(name, done.stdout + done.stderr)
        self.assertEqual(self.git("status", "--porcelain"), status, "the checkout is as it was")


class NoReport(Fixture):
    """A report that cannot be made or pushed: exit status 0, nothing pushed, the checkout as it was, and the terminal says why.
    When the report itself was written, it is on the terminal too, between two rules."""

    def test_main_and_a_detached_head_are_refused(self):
        head = self.remote_head()
        self.git("checkout", "-q", "-b", "main")
        self.git("push", "-q", "origin", "main")
        main = self.remote_head("main")
        done = self.report("mac-close-out", "2", "at its start")
        self.assert_not_reported(done, "这台 Mac 在 'main' 上；报告只推到工作分支，不推 main", head)
        self.assertEqual(self.remote_head("main"), main)
        self.git("checkout", "-q", "--detach", "HEAD")
        done = self.report()
        self.assert_not_reported(done, "这台 Mac 在 'a detached head' 上", head)
        # LONGROAD_BRANCH names the branch, as it does for a round.
        done = self.report(LONGROAD_BRANCH="main")
        self.assert_not_reported(done, "不推 main", head)
        self.assertEqual(self.remote_head("main"), main)

    def test_longroad_branch_names_the_branch_reported_to(self):
        self.git("push", "-q", "origin", f"{BRANCH}:refs/heads/claude/another")
        head = self.remote_head()
        done = self.report("widget-sim-check", "0", "CHECK PASSED", LONGROAD_BRANCH="claude/another")
        self.assert_reported(done)
        self.assertEqual(self.remote_head(), head)
        self.assertIn("(claude/another at ", self.remote_message(self.remote_head("claude/another")).splitlines()[0])

    def test_no_remote_or_a_remote_that_cannot_be_reached(self):
        head = self.remote_head()
        self.git("remote", "set-url", "origin", str(self.tmp / "gone.git"))
        done = self.report("widget-sim-check", "0", "CHECK PASSED")
        self.assert_not_reported(done, f"连不上 origin 的 {BRANCH}：origin 的地址不对，或这个账号看不到仓库 (git: no such repository)",
                                 head, printed=True)
        self.assertNotIn("gone.git", done.stdout + done.stderr, "git's own words, which can hold the remote's address, are not shown")
        # The report was written all the same: one paste of the terminal hands it over.
        report = self.printed_report(done)
        short = self.git("rev-parse", "--short", "HEAD")
        self.assertEqual(report.splitlines()[0], f"docs(progress): Mac step report: widget-sim-check, exit status 0 ({BRANCH} at {short})")
        self.assertIn("widget-sim-check on Roger's Mac ended with exit status 0: CHECK PASSED", report)
        self.assertIn(f"  origin/{BRANCH} could not be asked (the fetch failed): how this checkout stands to it is not known", report)
        self.assertEqual(self.calls(), [], "a failure that is not the network's is not tried again")
        self.git("remote", "remove", "origin")
        done = self.report()
        self.assert_not_reported(done, "没有 origin 远端", head)

    def test_a_branch_the_remote_does_not_have(self):
        head = self.remote_head()
        self.git("checkout", "-q", "-b", "claude/never-pushed")
        done = self.report()
        self.assert_not_reported(done, "连不上 origin 的 claude/never-pushed：远端没有这个分支 (git: no such branch on the remote)",
                                 head, printed=True)
        self.assertEqual(self.calls(), [])

    def test_a_push_the_remote_refuses_is_tried_once_and_the_report_is_printed(self):
        head = self.remote_head()
        hook = self.origin / "hooks" / "pre-receive"
        hook.write_text("#!/bin/sh\necho 'refused by the test' >&2\nexit 1\n")
        hook.chmod(0o755)
        (self.repo / "file.txt").write_text("changed\n")
        status = self.git("status", "--porcelain")
        refs = self.git("for-each-ref")

        done = self.report("testflight-upload", "0", "archived")

        self.assert_not_reported(done, "没推上去，试了 1 次：远端拒收了这次推送：分支保护、仓库规则或钩子 (git: the remote refused the push)",
                                 head, printed=True)
        self.assertNotIn("refused by the test", done.stdout + done.stderr)
        self.assertEqual(self.calls(), [], "a second try cannot change it: no pause, no second push")
        self.assertEqual(self.git("status", "--porcelain"), status)
        self.assertEqual(self.git("for-each-ref"), refs, "no ref left behind")
        self.assertEqual(self.git("rev-parse", "HEAD"), head)
        report = self.printed_report(done)
        short = self.git("rev-parse", "--short", "HEAD")
        self.assertEqual(report.splitlines()[0], f"docs(progress): Mac step report: testflight-upload, exit status 0 ({BRANCH} at {short})")
        self.assertIn(f"  origin/{BRANCH} is at {short}: this checkout is 0 ahead and 0 behind", report)
        self.assertIn("     M file.txt\n", report)
        self.assertEqual(report.splitlines()[-1], "It shows what the Mac held when it was made. An upload is on record only where a "
                                                  "line above shows one.")

    def test_the_report_printed_in_place_of_a_push_holds_what_the_push_would_and_nothing_secret(self):
        team, key = "A1B2C3D4E5", "KEY1234567"
        hook = self.origin / "hooks" / "pre-receive"
        hook.write_text("#!/bin/sh\nexit 1\n")
        hook.chmod(0o755)
        step = self.log_folder("upload-20261219-000001-aaaaaaaa", {
            "archive.log": ("error: Signing with Apple Distribution: Somebody Example (M5N6P7Q8R9) failed\n"
                            "error: the account somebody@example.com has no access\n"
                            f"error: /Users/somebody/Longroad/project.yml: no such team as {team}, key {key}\n"
                            "error: Device (00008110-001A2B3C4D5E6F78) is not in profile 6C1E2A7B-1234-4ABC-8DEF-0123456789AB\n"
                            "** ARCHIVE FAILED **\n"),
            "report-notes.txt": f"The team is {team}.\n"})
        (self.repo / "passport-scan.png").write_text("x\n")
        head = self.remote_head()
        done = self.report("testflight-upload", "1", f"the archive failed for team {team}", str(step),
                           LONGROAD_REPORT_REDACT=f"{team} {key}")
        self.assert_not_reported(done, "没推上去，试了 1 次", head, printed=True)
        for secret in (team, key, "M5N6P7Q8R9", "Somebody Example", "somebody@example.com", "/Users/somebody",
                       "00008110-001A2B3C4D5E6F78", "6C1E2A7B-1234-4ABC-8DEF-0123456789AB", "passport-scan"):
            self.assertNotIn(secret, done.stdout + done.stderr)
        report = self.printed_report(done)
        self.assertEqual(report, (step / "mac-report.txt").read_text().rstrip("\n"), "the copy in the step's folder is the same")
        for line in ("ended with exit status 1: the archive failed for team <team>", "  The team is <removed>.",
                     "      error: Signing with <signing identity> failed", "      error: the account <e-mail> has no access",
                     "      error: ~/Longroad/project.yml: no such team as <removed>, key <removed>",
                     "      error: Device (<device id>) is not in profile <uuid>", "    ?? in the checkout's root: .png (1)"):
            self.assertIn(line + "\n", report + "\n")

    def test_the_kind_of_a_failure_is_named_from_git_s_words_which_are_not_shown(self):
        # What git and GitHub say in each case (the address, the other account and the token are made up), what Roger reads, and
        # how many times the push was tried: a failure a second try cannot change is tried once.
        address = "https://someone-else:ghp_MadeUpToken0123456789@github.com/Roger1of1/Longroad.git/"
        login = ("这台 Mac 上 git 现在登录的 GitHub 账号推不了这个仓库。多半是 gh 切到了别的账号，修法：gh auth switch --user Roger1of1 "
                 "(git: a login failure)")
        network = "连不上 GitHub，像是网络的问题 (git: a network failure)"
        cases = (
            ("push", "remote: Permission to Roger1of1/Longroad.git denied to someone-else.\n"
                     f"fatal: unable to access '{address}': The requested URL returned error: 403\n", login, 1),
            ("push", "fatal: could not read Username for 'https://github.com': terminal prompts disabled\n", login, 1),
            ("push", "remote: Invalid username or token. Password authentication is not supported for Git operations.\n"
                     f"fatal: Authentication failed for '{address}'\n", login, 1),
            ("push", "git@github.com: Permission denied (publickey).\nfatal: Could not read from remote repository.\n", login, 1),
            ("push", f"fatal: unable to access '{address}': Could not resolve host: github.com\n", network, 3),
            ("push", "error: RPC failed; curl 56 Recv failure: Connection reset by peer\n"
                     "fatal: the remote end hung up unexpectedly\n", network, 3),
            ("push", f"fatal: unable to access '{address}': The requested URL returned error: 503\n", network, 3),
            ("push", "ssh: connect to host github.com port 22: Operation timed out\n"
                     "fatal: Could not read from remote repository.\n", network, 3),
            ("push", f"To {address}\n ! [rejected]        0a1b2c3 -> {BRANCH} (fetch first)\n"
                     f"error: failed to push some refs to '{address}'\n",
             "这几秒里分支连着被别人推过，每次都没抢上 (git: the branch moved each time)", 3),
            ("push", f"remote: error: GH006: Protected branch update failed for refs/heads/{BRANCH}.\n"
                     f" ! [remote rejected] 0a1b2c3 -> {BRANCH} (protected branch hook declined)\n",
             "远端拒收了这次推送：分支保护、仓库规则或钩子 (git: the remote refused the push)", 1),
            ("push", f"remote: Repository not found.\nfatal: repository '{address}' not found\n",
             "origin 的地址不对，或这个账号看不到仓库 (git: no such repository)", 1),
            ("commit-tree", "\n*** Please tell me who you are.\n\nfatal: unable to auto-detect email address "
                            "(got 'someone-else@Mac-mini.(none)')\n",
             "git 的 user.name / user.email 没设 (git: no committer identity)", 1),
        )
        for what, words, reads, tries in cases:
            with self.subTest(words=words.splitlines()[0][:60]):
                head = self.remote_head()
                done = self.report("widget-sim-check", "0", "CHECK PASSED", **self.git_that_fails(what, words))
                self.assert_not_reported(done, f"没推上去，试了 {tries} 次：{reads}\n", head, printed=True)
                self.assertEqual(self.calls(), ["sleep 3"] * (tries - 1))
                for shown in ("ghp_MadeUpToken0123456789", "someone-else", "github.com/Roger1of1", "0a1b2c3", "publickey"):
                    self.assertNotIn(shown, done.stdout + done.stderr)

    def test_a_failure_of_no_known_kind_shows_git_s_first_words_without_any_address(self):
        words = ("fatal: something nobody has seen, at https://someone-else:ghp_MadeUpToken0123456789@github.com/x/y.git "
                 "and for git@github.com:x/y.git, see ssh://internal.example/secret-path\n"
                 f"hint: look in {self.home}/notes, team A1B2C3D4E5\nhint: a third line that is not shown\n")
        head = self.remote_head()
        done = self.report(LONGROAD_REPORT_REDACT="A1B2C3D4E5", **self.git_that_fails("push", words))
        self.assert_not_reported(done, "没推上去，试了 3 次：git 没说出这个脚本认得的原因 (git: a failure of a kind this script does not "
                                       "know; its first words, with every address taken out: fatal: something nobody has seen, at "
                                       "<address> and for <address> see <address> hint: look in ~/notes, team <removed>)", head, printed=True)
        for shown in ("ghp_MadeUpToken0123456789", "someone-else", "github.com", "a third line", "A1B2C3D4E5", str(self.home),
                      "internal.example", "secret-path"):
            self.assertNotIn(shown, done.stdout + done.stderr)
        # Git that fails and says nothing.
        done = self.report(**self.git_that_fails("push", ""))
        self.assert_not_reported(done, "试了 3 次：git 没说出这个脚本认得的原因 (git: a failure of a kind this script does not know)",
                                 head, printed=True)

    def test_a_network_that_was_asleep_is_asked_once_more_before_the_report_is_written(self):
        asleep = "fatal: unable to access 'https://github.com/Roger1of1/Longroad.git/': Could not resolve host: github.com\n"
        head = self.remote_head()
        done = self.report("testflight-upload", "0", "archived", **self.git_that_fails("fetch", asleep, times=1))
        self.assert_reported(done)
        self.assertEqual(self.calls(), ["sleep 3"])
        self.assertEqual(self.git("rev-parse", f"{self.remote_head()}^", cwd=self.origin), head)
        self.assertIn(f"  origin/{BRANCH} is at {head[:7]}: this checkout is 0 ahead and 0 behind", self.remote_message())
        # Still asleep the second time: the report is written and printed, and no push is tried.
        head = self.remote_head()
        done = self.report("testflight-upload", "0", "archived", **self.git_that_fails("fetch", asleep))
        self.assert_not_reported(done, f"连不上 origin 的 {BRANCH}：连不上 GitHub，像是网络的问题 (git: a network failure)",
                                 head, printed=True)
        self.assertEqual(self.calls(), ["sleep 3"])
        self.assertIn("could not be asked (the fetch failed)", self.printed_report(done))
        # A wrong login at the fetch is not the network's failure: no second try.
        denied = "fatal: unable to access 'https://github.com/Roger1of1/Longroad.git/': The requested URL returned error: 403\n"
        done = self.report(**self.git_that_fails("fetch", denied))
        self.assert_not_reported(done, f"连不上 origin 的 {BRANCH}：这台 Mac 上 git 现在登录的 GitHub 账号推不了这个仓库", head, printed=True)
        self.assertEqual(self.calls(), [])

    def test_a_branch_that_moves_at_every_try_is_tried_three_times(self):
        # The real thing, not git's words: the cloud pushes before each of this report's pushes.
        other = self.another_clone()
        race = self.tmp / "race.sh"
        race.write_text(f'cd "{other}" && "$REAL_GIT" pull -q --rebase origin {BRANCH} && '
                        f'"$REAL_GIT" commit -q --allow-empty -m "docs: pushed in between" && "$REAL_GIT" push -q origin {BRANCH}\n')
        self.stand_in("git", '#!/bin/sh\nfor a in "$@"; do\n  if [ "$a" = push ]; then\n    sh "$FAKE_RACE" >/dev/null 2>&1\n'
                             '    break\n  fi\ndone\nexec "$REAL_GIT" "$@"\n')
        done = self.report("widget-sim-check", "0", "CHECK PASSED", FAKE_RACE=str(race))
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("没推上去，试了 3 次：这几秒里分支连着被别人推过，每次都没抢上 (git: the branch moved each time)", done.stderr)
        self.assertEqual(self.calls(), ["sleep 3", "sleep 3"])
        self.assertEqual(self.git("log", "--format=%s", "-3", self.remote_head(), cwd=self.origin).splitlines(),
                         ["docs: pushed in between"] * 3, "the three pushes from the cloud, and no report forced over them")

    def test_a_report_whose_ids_cannot_be_taken_out_is_neither_pushed_nor_shown(self):
        # sed itself fails (a pattern macOS's sed does not take), after it let every line through as it came: nothing of the
        # report leaves the Mac or reaches the terminal, and sed's own words say which line of the patterns it was.
        real_sed = shutil.which("sed")
        self.stand_in("sed", '#!/bin/sh\nfor a in "$@"; do\n  if [ "$a" = -f ]; then\n    cat\n'
                             '    echo "sed: 3: /Users/somebody/T/redact.sed: RE error: invalid repetition count(s) near A1B2C3D4E5" >&2\n'
                             f'    exit 1\n  fi\ndone\nexec "{real_sed}" "$@"\n')
        step = self.log_folder("upload-20261219-000001-aaaaaaaa", {"archive.log": "error: no such team as A1B2C3D4E5\n"})
        head = self.remote_head()
        done = self.report("testflight-upload", "1", "the archive failed", str(step), LONGROAD_REPORT_REDACT="A1B2C3D4E5")
        self.assert_not_reported(done, "报告没写成，去掉各种 ID 的那一步出了错 (the report could not be written: sed: 3: "
                                       "/Users/somebody/T/redact.sed: RE error: invalid repetition count(s) near <removed>)", head)
        self.assertNotIn("A1B2C3D4E5", done.stdout + done.stderr)
        self.assertNotIn("no such team", done.stdout + done.stderr)
        self.assertFalse((step / "mac-report.txt").exists(), "no copy either")

    def test_a_script_that_stops_by_itself_says_where_and_what_bash_said(self):
        # A mistake in the script that `set -u` stops, while the report is written (its output and errors go to files then).
        text = self.script.read_text(encoding="utf-8")
        anchor = '  echo "Reported at ${NOW_LOCAL} (${NOW_UTC})."\n'
        self.assertEqual(text.count(anchor), 1)
        self.script.write_text(text.replace(anchor, anchor + '  : "${A_NAME_WITH_SECRETWORD99}"\n'), encoding="utf-8")
        head = self.remote_head()
        done = self.report("widget-sim-check", "0", "CHECK PASSED", HOME=str(self.tmp), LONGROAD_REPORT_REDACT="SECRETWORD99")
        self.assertEqual((done.returncode, done.stdout), (1, ""))
        self.assertIn("== 这一步的结果没能自动报到分支上：报告脚本自己中途停了 (mac-report stopped while gathering the Mac's state, "
                      "exit status 1)\n   | ~/repo/tools/mac-report.sh: line ", done.stderr)
        self.assertIn(": A_NAME_WITH_<removed>: unbound variable\n   请把这几行贴到云端会话。\n"
                      "   (mac-report: nothing was pushed. Please paste these lines to the cloud session.)\n", done.stderr)
        self.assertNotIn("----------", done.stderr)
        self.assertEqual(self.remote_head(), head)
        self.assertEqual(list(self.tmp.glob("longroad-mac-report.*")), [])

    def test_a_signal_while_the_report_is_written_still_reaches_the_terminal(self):
        # While the report is written its errors go to a file, and a way out that wrote to "the error stream" would write
        # there: it writes to the terminal's, kept under a number of its own. The stand-in for sw_vers, which the script runs
        # in that part, ends the script (its parent is the subshell of a command substitution, whose parent is the script).
        self.stand_in("sw_vers", '#!/bin/sh\nkill -TERM "$(ps -o ppid= -p "$PPID" | tr -d " ")"\n')
        head = self.remote_head()
        done = self.report("widget-sim-check", "0", "CHECK PASSED", TMPDIR=str(self.tmp))
        self.assertIn(done.returncode, (-15, 143))
        self.assertIn("== 这一步的结果没能自动报到分支上：报告脚本自己中途停了 (mac-report stopped while gathering the Mac's state, "
                      "exit status ", done.stderr)
        self.assertIn("Please paste these lines to the cloud session.", done.stderr)
        self.assertEqual(self.remote_head(), head)
        self.assertEqual(list(self.tmp.glob("longroad-mac-report.*")), [])

    def test_a_script_that_a_signal_stops_says_where(self):
        # The pause between two tries ends the script as the end of its terminal would.
        self.stand_in("sleep", '#!/bin/sh\nkill -TERM "$PPID"\n')
        head = self.remote_head()
        done = self.report(TMPDIR=str(self.tmp), **self.git_that_fails("push", "fatal: unable to access 'x': Could not resolve host: x\n"))
        self.assertIn(done.returncode, (-15, 143))
        self.assertIn("== 这一步的结果没能自动报到分支上：报告脚本自己中途停了 (mac-report stopped while pushing the report, exit status ",
                      done.stderr)
        self.assertEqual(self.remote_head(), head)
        self.assertEqual(list(self.tmp.glob("longroad-mac-report.*")), [], "its temporary folder is gone all the same")

    def test_longroad_no_report(self):
        head = self.remote_head()
        done = self.report("testflight-upload", "0", "archived", LONGROAD_NO_REPORT="1")
        self.assertEqual((done.returncode, done.stdout.strip(), done.stderr), (0, "== mac-report: no report (LONGROAD_NO_REPORT=1)", ""))
        self.assertEqual(self.remote_head(), head)

    def test_outside_a_checkout(self):
        elsewhere = self.tmp / "elsewhere"
        elsewhere.mkdir()
        done = self.report(cwd=elsewhere)
        self.assert_not_reported(done, "这里不是 git 仓库", self.remote_head())

    def test_print_asks_the_remote_nothing_and_pushes_nothing(self):
        head = self.remote_head()
        self.git("remote", "set-url", "origin", str(self.tmp / "gone.git"))
        self.git("checkout", "-q", "-b", "main")
        done = self.report("--print", "widget-sim-check", "3", "CHECK FAILED: the prototype does not move")
        self.assertEqual((done.returncode, done.stderr), (0, ""))
        short = self.git("rev-parse", "--short", "HEAD")
        self.assertEqual(done.stdout.splitlines()[0], f"docs(progress): Mac step report: widget-sim-check, exit status 3 (main at {short})")
        self.assertIn("  the remote branch was not asked (--print)", done.stdout)
        self.assertIn("ended with exit status 3: CHECK FAILED: the prototype does not move", done.stdout)
        self.assertEqual(self.remote_head(), head)
        self.assertEqual(self.calls(), [])

    def test_usage_errors_and_a_machine_that_is_not_a_mac(self):
        head = self.remote_head()
        for args in (("a", "0", "b", "c", "d"), ("two words", "0"), ("step", "one"), ("step",), ("--print", "st/ep", "0")):
            with self.subTest(args=args):
                done = self.report(*args)
                self.assertEqual(done.returncode, 2, done.stdout + done.stderr)
                self.assertIn("usage: tools/mac-report.sh [--print] [<step> <exit status>", done.stderr)
        self.stand_in("uname", '#!/bin/sh\necho Linux\n')
        done = self.report("widget-sim-check", "0", "CHECK PASSED")
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("mac-report: run this on the Mac (this is Linux)", done.stderr)
        self.assertEqual(self.remote_head(), head)


if __name__ == "__main__":
    unittest.main(verbosity=1)
