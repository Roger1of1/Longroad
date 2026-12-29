#!/usr/bin/env python3
"""The repository's own hygiene, in seconds (6 December 2026, Roger: "把检查什么的都提升一下水平", raise the checks).

    python3 tools/repo-check/repo_check.py [--only conflicts,links,secrets,large,python39,index,defaults]

Seven checks over the tracked files (git ls-files), each finding one line, never a secret's value:

  conflicts  a merge's conflict markers left in a text file (a line that starts with <<<<<<<, ||||||| or >>>>>>>);
  links      a relative link in a Markdown file whose target does not exist (fenced code skipped; web links and
             anchors-only links are not checked);
  secrets    an API token in a text file (Replicate, GitHub, Anthropic, AWS, Google, Slack: each kind's own shape,
             not inside a longer run of base64), a private key's PEM block, or a key file by its name (.p8, .p12,
             .mobileprovision, .env): CLAUDE.md, a token or the App Store Connect key never goes into the repository;
  large      a file over 5 MiB that large-files.txt does not list, or a listed one grown past its recorded size: git keeps
             every version, so a big file is paid for again at each change (review D-14);
  python39   a standard-library Python file (no numpy, Pillow or fontTools) that Python 3.9 cannot run: the Mac's
             own python3 is 3.9 (Command Line Tools), and the rounds run these tools there. Its grammar is read as 3.9's,
             and an `X | Y` annotation that 3.9 would evaluate (a function's, or at module or class level) needs
             `from __future__ import annotations`.
  index      a script or folder directly in tools/ that tools/README.md, the tools' index, does not name (on 6 December
             2026 fourteen were missing, the Mac's own helpers among them, so a session could not find them);
  defaults   a public or package function in Sources/ whose default argument names one of CoreGraphics' own values
             (`CGRect = .zero`) in a file that imports only Foundation: an error on the Mac, where they are CoreGraphics',
             and never on Linux, where Foundation has them (28 December 2026: it stopped a Mac round at its first step).

Prints the findings, then one summary line ("repo-check: ..."). Exit status 1 when a check finds something, 2 on bad
arguments. Standard library only; runs on Python 3.9. Run by tools/check.sh and by GitHub on every push to the work branch
and main (.github/workflows/repo-check.yml). Tests: tools/repo-check/tests.
"""

import argparse
import ast
import os
import re
import subprocess
import sys
import warnings
from urllib.parse import unquote

CHECKS = ("conflicts", "links", "secrets", "large", "python39", "index", "defaults")
LARGE = 5 * 1024 * 1024
HERE = os.path.dirname(os.path.abspath(__file__))
ALLOWED_LARGE = os.path.join(HERE, "large-files.txt")
TEXT_LIMIT = 16 * 1024 * 1024
HEAVY_IMPORTS = {"numpy", "PIL", "fontTools", "scipy", "cv2", "torch", "replicate", "requests"}

CONFLICT = re.compile(r"^(<{7}|\|{7}|>{7})( |$)", re.M)
# A Markdown link [text](target "title"), not an image's ![...]: the targets the docs use.
LINK = re.compile(r"(?<!!)\[[^\]\n]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
FENCE = re.compile(r"^(```|~~~).*?^\1", re.M | re.S)
INLINE_CODE = re.compile(r"`[^`\n]*`")
# Each kind's own shape, not preceded or followed by more of a token's characters (a long run of base64 in an HTML mock
# holds "AKIA" and "AIza" by chance).
BEFORE = r"(?<![A-Za-z0-9+/=_-])"
AFTER = r"(?![A-Za-z0-9_-])"
TOKENS = (
    ("a Replicate API token", re.compile(BEFORE + r"r8_[A-Za-z0-9]{30,50}" + AFTER)),
    ("a GitHub token", re.compile(BEFORE + r"(?:gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{60,})" + AFTER)),
    ("an Anthropic API key", re.compile(BEFORE + r"sk-ant-[A-Za-z0-9_-]{32,}" + AFTER)),
    ("an AWS access key", re.compile(BEFORE + r"(?:AKIA|ASIA)[0-9A-Z]{16}" + AFTER)),
    ("a Google API key", re.compile(BEFORE + r"AIza[0-9A-Za-z_-]{35}" + AFTER)),
    ("a Slack token", re.compile(BEFORE + r"xox[abprs]-[0-9A-Za-z-]{10,}" + AFTER)),
)
# A PEM private key: the header, then a line of base64 (code that builds such a header, as tools/xcode-cloud.py does, has
# no key material on the next line).
PEM = re.compile(r"-----BEGIN (?:[A-Z]+ )*PRIVATE KEY-----\r?\n[A-Za-z0-9+/=]{40,}")
# Swift: what brings CoreGraphics' overlay into a file, a function another module may call, and a default argument that names a
# value of that overlay.
CARRIES_COREGRAPHICS = re.compile(
    r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|internal|private|fileprivate)\s+)?import\s+(?:struct\s+)?"
    r"(?:CoreGraphics|SwiftUI|UIKit|AppKit|WidgetKit|QuartzCore|CoreText|ImageIO)\b", re.M)
CALLED_FROM_OUTSIDE = re.compile(r"\b(?:public|package|open)\s[^\n(){}=;]*?\b(?:func|init|subscript)\b[^\n(){}=;]*\(")
COREGRAPHICS_DEFAULT = re.compile(r":\s*(CG(?:Rect|Point|Size|Vector|AffineTransform))\??\s*=\s*(\.[a-z]\w*|\1\.[a-z]\w*)\b(?!\s*\()")
KEY_NAMES = re.compile(r"(^|/)(\.env|[^/]+\.(p8|p12|mobileprovision))$")


def tracked(root):
    result = subprocess.run(["git", "-C", root, "-c", "core.quotepath=off", "ls-files", "-z"], stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, timeout=120, check=True)
    return [name for name in result.stdout.decode("utf-8", "surrogateescape").split("\0") if name]


def read_text(path):
    """The file as text, or None for a binary file (a NUL in its first 8 KB), a very large one, or a missing one."""
    try:
        if os.path.getsize(path) > TEXT_LIMIT:
            return None
        with open(path, "rb") as handle:
            data = handle.read()
    except OSError:
        return None
    if b"\0" in data[:8192]:
        return None
    return data.decode("utf-8", "replace")


def line_of(text, index):
    return text.count("\n", 0, index) + 1


def check_conflicts(name, text):
    return ["%s:%d: a merge conflict marker" % (name, line_of(text, m.start())) for m in CONFLICT.finditer(text)]


def check_links(root, name, text):
    findings = []
    body = FENCE.sub(lambda m: "\n" * m.group(0).count("\n"), text)
    body = INLINE_CODE.sub(lambda m: " " * len(m.group(0)), body)
    folder = os.path.dirname(os.path.join(root, name))
    for match in LINK.finditer(body):
        target = match.group(1)
        if re.match(r"^[A-Za-z][A-Za-z0-9+.-]*:", target) or target.startswith(("#", "<")):
            continue
        path = unquote(target.split("#", 1)[0].split("?", 1)[0])
        if not path:
            continue
        full = os.path.normpath(os.path.join(root, path.lstrip("/")) if path.startswith("/") else os.path.join(folder, path))
        if not os.path.exists(full):
            findings.append("%s:%d: a link to %s, which does not exist" % (name, line_of(body, match.start()), target))
    return findings


def check_secrets(name, text):
    findings = []
    if KEY_NAMES.search(name):
        findings.append("%s: a key file by its name (keys stay out of the repository)" % name)
    if text is None:
        return findings
    for kind, pattern in TOKENS:
        for match in pattern.finditer(text):
            findings.append("%s:%d: what looks like %s (not printed)" % (name, line_of(text, match.start()), kind))
    for match in PEM.finditer(text):
        findings.append("%s:%d: a private key (not printed)" % (name, line_of(text, match.start())))
    return findings


def allowed_large(path=ALLOWED_LARGE):
    """large-files.txt: "<bytes> <path>" a line; # starts a comment."""
    allowed = {}
    if not os.path.exists(path):
        return allowed
    with open(path, encoding="utf-8") as handle:
        for number, line in enumerate(handle, start=1):
            line = line.split("#", 1)[0].strip()
            if not line:
                continue
            size, _, name = line.partition(" ")
            if not size.isdigit() or not name.strip():
                raise ValueError("%s:%d: expected \"<bytes> <path>\"" % (path, number))
            allowed[name.strip()] = int(size)
    return allowed


def check_large(root, names, allowed):
    findings = []
    for name in names:
        try:
            size = os.path.getsize(os.path.join(root, name))
        except OSError:
            continue
        if name in allowed:
            if size > allowed[name]:
                findings.append("%s: %.1f MiB, grown past the %.1f MiB recorded in tools/repo-check/large-files.txt"
                                % (name, size / 1048576, allowed[name] / 1048576))
        elif size > LARGE:
            findings.append("%s: %.1f MiB, over the 5 MiB limit (make it smaller, e.g. MP4 for a GIF; or list it in"
                            " tools/repo-check/large-files.txt, with Roger's yes)" % (name, size / 1048576))
    return findings


def heavy(tree):
    for node in ast.walk(tree):
        if isinstance(node, ast.Import) and any(alias.name.split(".")[0] in HEAVY_IMPORTS for alias in node.names):
            return True
        if isinstance(node, ast.ImportFrom) and node.level == 0 and node.module and \
                node.module.split(".")[0] in HEAVY_IMPORTS:
            return True
    return False


def evaluated_unions(tree):
    """Lines of `X | Y` annotations that Python evaluates when the code runs: a function's arguments and return, and
    annotated names at module or class level (a local variable's annotation is never evaluated)."""
    def union(annotation):
        return annotation is not None and any(isinstance(node, ast.BinOp) and isinstance(node.op, ast.BitOr)
                                              for node in ast.walk(annotation))
    lines = []
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            arguments = node.args
            every = arguments.posonlyargs + arguments.args + arguments.kwonlyargs + [arguments.vararg, arguments.kwarg]
            if any(argument is not None and union(argument.annotation) for argument in every) or union(node.returns):
                lines.append(node.lineno)
    scopes = [tree] + [node for node in ast.walk(tree) if isinstance(node, ast.ClassDef)]
    for scope in scopes:
        for statement in scope.body:
            if isinstance(statement, ast.AnnAssign) and union(statement.annotation):
                lines.append(statement.lineno)
    return sorted(set(lines))


HEAVY_LINE = re.compile(r"^\s*(?:import|from)\s+(?:%s)\b" % "|".join(sorted(HEAVY_IMPORTS)), re.M)


def check_python39(name, text):
    try:
        tree = ast.parse(text, filename=name)
    except SyntaxError as error:
        # An imaging tool runs on CI's newer Python only; this interpreter (3.9 on the Mac) may not read its grammar.
        if HEAVY_LINE.search(text):
            return []
        return ["%s:%s: does not parse (%s)" % (name, error.lineno, error.msg)]
    if heavy(tree):
        return []
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            ast.parse(text, filename=name, feature_version=(3, 9))
    except SyntaxError as error:
        return ["%s:%s: not Python 3.9's grammar (%s); the Mac's python3 is 3.9" % (name, error.lineno, error.msg)]
    future = any(isinstance(node, ast.ImportFrom) and node.module == "__future__" and
                 any(alias.name == "annotations" for alias in node.names) for node in tree.body)
    if future:
        return []
    return ["%s:%d: an `X | Y` annotation Python 3.9 evaluates and cannot (add `from __future__ import annotations`)"
            % (name, line) for line in evaluated_unions(tree)]


def check_index(root, names):
    """Each entry directly in tools/ (a script, or a folder of them) is named in tools/README.md, the tools' index."""
    entries = sorted({name.split("/")[1] for name in names if name.startswith("tools/") and name.count("/") >= 1} - {"README.md"})
    if not entries:
        return []
    index = read_text(os.path.join(root, "tools", "README.md")) or ""
    return ["tools/%s: not named in tools/README.md, the tools' index (add a row: what it is for, where it runs)" % entry
            for entry in entries if entry not in index]


def check_defaults(name, text):
    """Default arguments of a module's outward functions are compiled into the caller, so what they name must be imported by the
    file itself (Swift 6: "static property 'zero' cannot be used in a default argument value because 'CoreGraphics' was not
    imported by this file")."""
    if CARRIES_COREGRAPHICS.search(text):
        return []
    # Comments and strings blanked, every other character in its place.
    code = re.sub(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\\n])*"', lambda m: re.sub(r"[^\n]", " ", m.group(0)), text, flags=re.S)
    findings = []
    for declaration in CALLED_FROM_OUTSIDE.finditer(code):
        depth, end = 1, declaration.end()
        while end < len(code) and depth:
            depth += {"(": 1, ")": -1}.get(code[end], 0)
            end += 1
        for match in COREGRAPHICS_DEFAULT.finditer(code, declaration.end(), end):
            findings.append("%s:%d: the default argument %s = %s needs `import CoreGraphics` in this file on the Mac (under"
                            " `#if canImport(CoreGraphics)`, so that Linux still builds it)"
                            % (name, line_of(code, match.start()), match.group(1), match.group(2)))
    return findings


def run(root, checks=CHECKS, allowed_path=ALLOWED_LARGE):
    names = tracked(root)
    findings = {check: [] for check in checks}
    markdown = python = 0
    for name in names:
        path = os.path.join(root, name)
        text = read_text(path)
        if "conflicts" in checks and text is not None:
            findings["conflicts"] += check_conflicts(name, text)
        if "links" in checks and text is not None and name.lower().endswith(".md"):
            markdown += 1
            findings["links"] += check_links(root, name, text)
        if "secrets" in checks:
            findings["secrets"] += check_secrets(name, text)
        if "python39" in checks and text is not None and name.endswith(".py"):
            python += 1
            findings["python39"] += check_python39(name, text)
        if "defaults" in checks and text is not None and name.startswith("Sources/") and name.endswith(".swift"):
            findings["defaults"] += check_defaults(name, text)
    if "large" in checks:
        findings["large"] += check_large(root, names, allowed_large(allowed_path))
    if "index" in checks:
        findings["index"] += check_index(root, names)
    for check in checks:
        for line in findings[check]:
            print("%s: %s" % (check, line))
    print("repo-check: %s (%d files, %d Markdown, %d Python)"
          % (", ".join("%s %d" % (check, len(findings[check])) for check in checks), len(names), markdown, python))
    return 1 if any(findings.values()) else 0


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--only", help="a comma-separated subset of: " + ", ".join(CHECKS))
    parser.add_argument("--root", help="the checkout (default: the one this file is in)")
    arguments = parser.parse_args(argv)
    checks = CHECKS
    if arguments.only:
        checks = tuple(part.strip() for part in arguments.only.split(",") if part.strip())
        unknown = [check for check in checks if check not in CHECKS]
        if unknown:
            parser.error("unknown check: %s" % ", ".join(unknown))
    root = arguments.root or subprocess.run(["git", "-C", HERE, "rev-parse", "--show-toplevel"], stdout=subprocess.PIPE,
                                            check=True, timeout=60).stdout.decode().strip()
    return run(root, checks)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
