#!/usr/bin/env python3
"""Rewrite `#Preview` macros (no macro plugin on Linux) into plain functions so their bodies are type-checked too.

View previews  `#Preview("Name", traits: …) { body }` -> `@MainActor @ViewBuilder func __previewN() -> some View { body }`
Widget / Live Activity previews `#Preview("Name", as: …, using: …) { W() } timeline: { … }` ->
    `@MainActor func __previewN() { __widgetPreview("Name", as: …, using: …) { W() } timeline: { … } }`
(`__widgetPreview` overloads in the WidgetKit stub mirror the SDK's widget preview macros.)
`@Previewable` is dropped (a local property wrapper is legal in a function body).
Usage: preview.py <src> <dst>"""
import re
import sys
import zlib

path, dst = sys.argv[1], sys.argv[2]
src = open(path, encoding="utf-8").read()
# The whole CRC (20 November 2026): `% 100000` let two files' tags collide for one checkout path (IndexPage.swift and
# StampPress.swift under a worktree in .claude/worktrees/), and their previews then redeclared each other.
tag = zlib.crc32(path.encode())
n = [0]
pattern = re.compile(r"#Preview(\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\))?\s*\{")


def match_brace(text, open_index):
    depth = 0
    i = open_index
    in_str = False
    while i < len(text):
        c = text[i]
        if in_str:
            if c == "\\":
                i += 2
                continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    raise ValueError("unbalanced braces in " + path)


def returns_at_top(body):
    """Whether `return` appears in the body itself, outside any nested braces (closures, builders)."""
    depth = 0
    for token in re.finditer(r"[{}]|\breturn\b", body):
        text = token.group(0)
        if text == "{":
            depth += 1
        elif text == "}":
            depth -= 1
        elif depth == 0:
            return True
    return False


out = []
pos = 0
while True:
    m = pattern.search(src, pos)
    if not m:
        out.append(src[pos:])
        break
    out.append(src[pos:m.start()])
    n[0] += 1
    args = m.group(1) or ""
    if "as:" in args:
        brace = m.end() - 1
        end = match_brace(src, brace)
        while True:
            follow = re.match(r"\s*\w+:\s*\{", src[end + 1:])
            if not follow:
                break
            end = match_brace(src, end + 1 + follow.end() - 1)
        call_args = args if args else "()"
        out.append("@MainActor func __preview%d_%d() { __widgetPreview%s {" % (n[0], tag, call_args))
        out.append(src[m.end():end + 1])
        out.append(" }")
        pos = end + 1
    else:
        # A body that returns its view explicitly is not built by `@ViewBuilder` (the macro's closure is not either): the
        # attribute would only add a warning that the explicit `return` disables it.
        body = src[m.end():match_brace(src, m.end() - 1)]
        builder = "" if returns_at_top(body) else "@ViewBuilder "
        out.append("@MainActor %sfunc __preview%d_%d() -> some View {" % (builder, n[0], tag))
        pos = m.end()
src = "".join(out).replace("@Previewable ", "")
open(dst, "w", encoding="utf-8").write(src)
