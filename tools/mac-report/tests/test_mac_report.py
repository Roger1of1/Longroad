"""tools/mac-report.sh: what a step on Roger's Mac leaves on the work branch by itself (19 December 2026).

Standard library only, so it runs on the Mac's own python3 too. The remote is a bare repository in a temporary folder, the
Mac's checkout a clone of it, and the Mac's tools are stand-ins (uname says Darwin; sw_vers, xcodebuild, df, security, openssl,
PlistBuddy and sleep answer from this file). The home folder, the log root, the build volume and the build lock are folders
of the test. So these tests show what the report holds, that it is one empty commit on the remote branch's head, that the
Mac's checkout, index and branch are left as they were, what is taken out of every line, and that a report that cannot be
made or pushed says so in one line and fails nothing.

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

    def assert_not_reported(self, done, why, head):
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("== 这一步的结果没能自动报到分支上：", done.stderr)
        self.assertIn(why, done.stderr)
        self.assertIn("Please paste the terminal's last screen", done.stderr)
        self.assertEqual(self.remote_head(), head, "nothing was pushed")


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
    """A report that cannot be made or pushed: one line, exit status 0, nothing pushed, the checkout as it was."""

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
        self.assert_not_reported(done, f"连不上 origin 的 {BRANCH}", head)
        self.assertNotIn("gone.git", done.stdout + done.stderr, "git's own words, which can hold the remote's address, are not shown")
        self.git("remote", "remove", "origin")
        done = self.report()
        self.assert_not_reported(done, "没有 origin 远端", head)

    def test_a_branch_the_remote_does_not_have(self):
        head = self.remote_head()
        self.git("checkout", "-q", "-b", "claude/never-pushed")
        done = self.report()
        self.assert_not_reported(done, "连不上 origin 的 claude/never-pushed", head)
        self.assertIn("远端没有这个分支", done.stderr)

    def test_a_push_that_is_refused_three_times(self):
        head = self.remote_head()
        hook = self.origin / "hooks" / "pre-receive"
        hook.write_text("#!/bin/sh\necho 'refused by the test' >&2\nexit 1\n")
        hook.chmod(0o755)
        (self.repo / "file.txt").write_text("changed\n")
        status = self.git("status", "--porcelain")
        refs = self.git("for-each-ref")

        done = self.report("testflight-upload", "0", "archived")

        self.assert_not_reported(done, "推了三次都没推上去", head)
        self.assertNotIn("refused by the test", done.stdout + done.stderr)
        self.assertEqual(self.calls(), ["sleep 3", "sleep 3"])
        self.assertEqual(self.git("status", "--porcelain"), status)
        self.assertEqual(self.git("for-each-ref"), refs, "no ref left behind")
        self.assertEqual(self.git("rev-parse", "HEAD"), head)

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
