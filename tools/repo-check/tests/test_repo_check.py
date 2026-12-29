"""tools/repo-check/repo_check.py: each check finds what it should and nothing else (6 December 2026).

Standard library only (Python 3.9 and later). Each test makes a small git checkout with the files it needs. The tokens are
put together at run time, so this file holds none of the shapes the secrets check looks for (and GitHub's own scanning
finds nothing in it either).
"""

import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1]
ROOT = TOOL.parents[1]
sys.path.insert(0, str(TOOL))
import repo_check  # noqa: E402

ALNUM = "aB3dE5gH7jK9mN1pQ2rS4tU6vW8xY0zA1bC2dE3fG4hJ5kL6mN7pQ8rS9tUvWx"


def token(prefix, length):
    return prefix + (ALNUM * 3)[:length]


class Checkout(unittest.TestCase):

    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="repo-check-"))
        self.addCleanup(shutil.rmtree, self.root, True)
        self.env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        self.env.update(HOME=str(self.root), GIT_CONFIG_NOSYSTEM="1")
        self.git("init", "-q")

    def git(self, *args):
        return subprocess.run(["git", *args], cwd=self.root, env=self.env, check=True, capture_output=True, timeout=60)

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(content, bytes):
            path.write_bytes(content)
        else:
            path.write_text(content, encoding="utf-8")
        self.git("add", "--", name)
        return path

    def findings(self, check, allowed=None):
        lines = []
        allowed_path = self.root / "large-files.txt"
        if allowed is not None:
            allowed_path.write_text(allowed, encoding="utf-8")
        status = self.capture(lambda: repo_check.run(str(self.root), (check,), str(allowed_path)), lines)
        return status, [line for line in lines if not line.startswith("repo-check: ")]

    def capture(self, function, lines):
        import contextlib
        import io
        buffer = io.StringIO()
        with contextlib.redirect_stdout(buffer):
            status = function()
        lines.extend(buffer.getvalue().splitlines())
        return status


class Conflicts(Checkout):

    def test_markers_at_a_line_start_are_found(self):
        self.write("a.swift", "let a = 1\n<<<<<<< HEAD\nlet b = 2\n=======\nlet b = 3\n>>>>>>> lane\n")
        self.write("b.md", "text\n||||||| merged common ancestors\n")
        status, lines = self.findings("conflicts")
        self.assertEqual(status, 1)
        self.assertEqual(lines, ["conflicts: a.swift:2: a merge conflict marker", "conflicts: a.swift:6: a merge conflict marker",
                                 "conflicts: b.md:2: a merge conflict marker"])

    def test_headings_and_quoted_markers_are_not(self):
        self.write("c.md", "Title\n=======\n\nThe marker `<<<<<<< HEAD` in a sentence.\n    >>>>>>>> eight\n")
        self.write("d.bin", b"\0<<<<<<< HEAD\n")
        self.assertEqual(self.findings("conflicts"), (0, []))


class Links(Checkout):

    def test_a_missing_target_is_found_and_the_rest_are_not(self):
        self.write("docs/there.md", "# There\n")
        self.write("docs/folder/file.txt", "x")
        self.write("README.md", "\n".join([
            "[ok](docs/there.md) [ok with anchor](docs/there.md#there) [folder](docs/folder/)",
            "[web](https://example.com/x) [mail](mailto:a@example.com) [anchor](#top) ![image](missing.png)",
            "[space](docs/folder/file.txt \"a title\") [escaped](docs/the%20re.md)",
            "[gone](docs/gone.md)",
            "`[code](not-a-link.md)`",
            "```",
            "[fenced](also-not.md)",
            "```",
            "[root](/docs/there.md) [root gone](/nowhere.md)",
        ]) + "\n")
        status, lines = self.findings("links")
        self.assertEqual(status, 1)
        self.assertEqual(lines, ["links: README.md:3: a link to docs/the%20re.md, which does not exist",
                                 "links: README.md:4: a link to docs/gone.md, which does not exist",
                                 "links: README.md:9: a link to /nowhere.md, which does not exist"])

    def test_relative_to_the_file(self):
        self.write("docs/plans/plan.md", "[up](../there.md) [here](plan.md)\n")
        self.write("docs/there.md", "x\n")
        self.assertEqual(self.findings("links"), (0, []))


class Secrets(Checkout):

    def test_each_kind_is_found_and_not_printed(self):
        kinds = {
            "a Replicate API token": token("r8" + "_", 37),
            "a GitHub token": token("gh" + "p_", 36),
            "an Anthropic API key": token("sk-" + "ant-api03-", 40),
            "an AWS access key": "AK" + "IA" + "ABCDEFGHIJKLMNOP",
            "a Google API key": token("AI" + "za", 35),
            "a Slack token": token("xo" + "xb-", 24),
        }
        for number, (kind, value) in enumerate(kinds.items()):
            self.write("config%d.txt" % number, "before\nTOKEN = \"%s\"\n" % value)
        status, lines = self.findings("secrets")
        self.assertEqual(status, 1)
        self.assertEqual(sorted(lines), sorted("secrets: config%d.txt:2: what looks like %s (not printed)" % (number, kind)
                                               for number, kind in enumerate(kinds)))
        for value in kinds.values():
            self.assertFalse(any(value in line for line in lines))

    def test_a_private_key_and_key_files(self):
        body = "MIGTAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBHkwdwIBAQQg" + "A" * 20
        self.write("AuthKey_ABC123.p8", "-----BEGIN " + "PRIVATE KEY-----\n" + body + "\n-----END PRIVATE KEY-----\n")
        self.write("deploy/.env", "NAME=value\n")
        self.write("Signing/dist.mobileprovision", b"\0binary")
        status, lines = self.findings("secrets")
        self.assertEqual(status, 1)
        self.assertEqual(sorted(lines), [
            "secrets: AuthKey_ABC123.p8: a key file by its name (keys stay out of the repository)",
            "secrets: AuthKey_ABC123.p8:1: a private key (not printed)",
            "secrets: Signing/dist.mobileprovision: a key file by its name (keys stay out of the repository)",
            "secrets: deploy/.env: a key file by its name (keys stay out of the repository)",
        ])

    def test_what_is_not_a_secret(self):
        base64_run = "QUJD" * 10 + "AK" + "IA" + "ABCDEFGHIJKLMNOP" + "AI" + "za" + "x" * 35 + "QUJD" * 10
        self.write("mock.html", "<img src=\"data:image/gif;base64,%s\">\n" % base64_run)
        self.write("xcode_cloud.py", "text = \"-----BEGIN " + "PRIVATE KEY-----\\n\" + \"\\n\".join(lines)\n")
        self.write("notes.md", "Set REPLICATE_API_TOKEN (starts with r8" + "_) in the environment, never here.\n")
        self.write(".env.example", "NAME=\n")
        self.assertEqual(self.findings("secrets"), (0, []))


class Large(Checkout):

    def test_the_limit_and_the_list(self):
        big = b"\0" * (repo_check.LARGE + 1)
        self.write("docs/new.gif", big)
        self.write("docs/listed.html", b"x" * (repo_check.LARGE + 10))
        self.write("docs/grown.html", b"x" * (repo_check.LARGE + 100))
        self.write("docs/small.png", b"\0" * 1000)
        allowed = "# a comment\n%d docs/listed.html\n%d docs/grown.html  # recorded smaller\n" % (
            repo_check.LARGE + 10, repo_check.LARGE + 50)
        status, lines = self.findings("large", allowed)
        self.assertEqual(status, 1)
        self.assertEqual(lines, [
            "large: docs/grown.html: 5.0 MiB, grown past the 5.0 MiB recorded in tools/repo-check/large-files.txt",
            "large: docs/new.gif: 5.0 MiB, over the 5 MiB limit (make it smaller, e.g. MP4 for a GIF; or list it in"
            " tools/repo-check/large-files.txt, with Roger's yes)",
        ])

    def test_a_bad_list_line_is_an_error(self):
        path = self.root / "list.txt"
        path.write_text("12 a\nnot-a-number b\n", encoding="utf-8")
        with self.assertRaises(ValueError):
            repo_check.allowed_large(str(path))


class Python39(Checkout):

    def test_310_grammar_and_evaluated_unions(self):
        self.write("tools/match.py", "def f(x):\n    match x:\n        case 1:\n            return 2\n")
        self.write("tools/union.py", "def f(x: int | None) -> str | None:\n    return None\n\nLIMIT: int | None = None\n")
        self.write("tools/class_union.py", "class A:\n    size: int | None = None\n")
        self.write("tools/broken.py", "def f(:\n")
        status, lines = self.findings("python39")
        self.assertEqual(status, 1)
        self.assertEqual(lines[0], "python39: tools/broken.py:1: does not parse (invalid syntax)")
        self.assertEqual(lines[1], "python39: tools/class_union.py:2: an `X | Y` annotation Python 3.9 evaluates and cannot"
                                   " (add `from __future__ import annotations`)")
        # 3.10 and later read the match and name 3.9's limit; 3.9 itself cannot read it at all.
        self.assertRegex(lines[2], r"^python39: tools/match\.py:\d+: (not Python 3\.9's grammar|does not parse) \(")
        self.assertEqual([line.split(":")[2] for line in lines[3:]], ["1", "4"])

    def test_what_39_runs(self):
        self.write("tools/future.py", "from __future__ import annotations\n\ndef f(x: int | None) -> str | None:\n    pass\n")
        self.write("tools/local.py", "def f():\n    y: int | None = None\n    return y\n")
        self.write("tools/expression.py", "FLAGS = 1 | 2\n")
        self.write("tools/imaging.py", "import numpy\n\ndef f(x: int | None):\n    match x:\n        case _:\n            pass\n")
        self.assertEqual(self.findings("python39"), (0, []))


class Index(Checkout):

    def test_a_tool_the_index_does_not_name(self):
        self.write("tools/README.md", "| [named.sh](named.sh) | a script |\n| [kit/](kit/) | a folder |\n")
        self.write("tools/named.sh", "#!/bin/sh\n")
        self.write("tools/kit/a.py", "A = 1\n")
        self.write("tools/kit/tests/test_a.py", "A = 1\n")
        self.write("tools/new.py", "A = 1\n")
        self.write("tools/other/b.py", "B = 1\n")
        status, lines = self.findings("index")
        self.assertEqual(status, 1)
        self.assertEqual(lines, [
            "index: tools/new.py: not named in tools/README.md, the tools' index (add a row: what it is for, where it runs)",
            "index: tools/other: not named in tools/README.md, the tools' index (add a row: what it is for, where it runs)",
        ])

    def test_no_tools_and_no_index(self):
        self.write("docs/a.md", "x\n")
        self.assertEqual(self.findings("index"), (0, []))



class Defaults(Checkout):

    def test_a_value_of_coregraphics_in_a_public_default(self):
        self.write("Sources/A/Map.swift", """import Foundation

public struct Map {
    public init(
        from grabber: CGRect, note: CGRect = .zero, text: String = "= .zero) (",
        bound: CGRect? = CGRect.null
    ) {}
    package func place(at point: CGPoint = .zero) -> CGPoint { point }
}
""")
        status, lines = self.findings("defaults")
        self.assertEqual(status, 1)
        self.assertEqual([line.split(": ")[1] for line in lines],
                         ["Sources/A/Map.swift:5", "Sources/A/Map.swift:6", "Sources/A/Map.swift:8"])
        self.assertIn("import CoreGraphics", lines[0])

    def test_what_the_mac_compiles(self):
        # With the import, also under a condition and through a framework that carries it.
        for number, line in enumerate(("import CoreGraphics", "#if canImport(CoreGraphics)\nimport CoreGraphics\n#endif", "import SwiftUI",
                                       "@preconcurrency import UIKit")):
            self.write("Sources/A/With%d.swift" % number, line + "\nimport Foundation\npublic func f(_ r: CGRect = .zero) {}\n")
        self.write("Sources/A/Without.swift", """import Foundation
// public func commented(_ r: CGRect = .zero) {}
func inside(_ r: CGRect = .zero) {}
public func made(_ r: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1), _ p: CGPoint) {}
public func number(_ x: CGFloat = 0, _ d: Double = .zero) {}
public var stored: CGRect = .zero
public func body() { var r: CGRect = .zero; r.size = .zero }
""")
        # Outside Sources/ nobody else calls it.
        self.write("App/View.swift", "import Foundation\npublic func f(_ r: CGRect = .zero) {}\n")
        self.assertEqual(self.findings("defaults"), (0, []))


class TheRepository(unittest.TestCase):

    def test_this_checkout_is_clean(self):
        """The repository as committed passes every check (what CI's repo-check job runs)."""
        result = subprocess.run([sys.executable, "-I", "-B", str(TOOL / "repo_check.py")], capture_output=True, text=True,
                                timeout=300)
        self.assertEqual(result.returncode, 0, result.stdout[-3000:] + result.stderr[-2000:])
        self.assertIn("repo-check: conflicts 0, links 0, secrets 0, large 0, python39 0, index 0", result.stdout)

    def test_a_bad_check_name_is_refused(self):
        result = subprocess.run([sys.executable, "-I", "-B", str(TOOL / "repo_check.py"), "--only", "links,typos"],
                                capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 2)
        self.assertIn("unknown check: typos", result.stderr)


if __name__ == "__main__":
    unittest.main()
