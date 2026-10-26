#!/usr/bin/env python3
"""List identifiers used in App/Shared/Widget/SceneRendering that no repo source and no stub declares (stub-gap finder)."""
import glob
import os
import re
import sys

WT = os.environ.get("WT") or os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
HERE = os.path.dirname(os.path.abspath(__file__))
ui = []
for d in ["App", "Shared", "Widget", "Sources/SceneRendering", "Sources/WidgetCore"]:
    ui += glob.glob(f"{WT}/{d}/**/*.swift", recursive=True)
decl_files = glob.glob(f"{WT}/Sources/**/*.swift", recursive=True) + glob.glob(f"{WT}/App/**/*.swift", recursive=True)
decl_files += glob.glob(f"{WT}/Shared/**/*.swift", recursive=True) + glob.glob(f"{WT}/Widget/**/*.swift", recursive=True)
decl_files += glob.glob(f"{HERE}/stubs/**/*.swift", recursive=True)
declared = set()
for f in decl_files:
    t = open(f, encoding="utf-8").read()
    declared |= set(re.findall(r"\b(?:func|var|let|case|class|struct|enum|protocol|typealias|actor|associatedtype)\s+`?(\w+)", t))
    declared |= set(re.findall(r"\bcase\s+[^\n]*", t) and re.findall(r"(?<=[,\s])(\w+)(?=\s*[,=(\n])", " ".join(re.findall(r"\bcase\s+([^\n:]*)", t))))
    declared |= set(re.findall(r"\binit\b", t))
used_members = {}
used_types = {}
for f in ui:
    t = open(f, encoding="utf-8").read()
    t = re.sub(r"//[^\n]*", "", t)
    t = re.sub(r'"(?:[^"\\\n]|\\.)*"', '""', t)
    for m in re.findall(r"\.([a-z]\w*)\b", t):
        used_members.setdefault(m, set()).add(f)
    for m in re.findall(r"\b([A-Z]\w*)\b", t):
        used_types.setdefault(m, set()).add(f)
std = set(dir(__builtins__))
mm = sorted(k for k in used_members if k not in declared)
mt = sorted(k for k in used_types if k not in declared)
print("MEMBERS", len(mm))
print(" ".join(mm))
print("TYPES", len(mt))
print(" ".join(mt))
