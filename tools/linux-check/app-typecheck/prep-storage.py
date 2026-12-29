#!/usr/bin/env python3
"""Expand SwiftData macros in Storage sources into what the real macros synthesize.

@Model class X { ... }   -> class X: SwiftData.PersistentModel { ... }   (macro removed)
@Attribute(...) / @Transient / @Relationship(...) -> removed
@ModelActor actor A {    -> actor A: SwiftData.ModelActor { nonisolated let modelExecutor/modelContainer; init(modelContainer:) }
Usage: prep-storage.py [--run] <src> <dst>
--run: for code that is run and not only type-checked (../app-tests): each column of a @Model class becomes a backing variable and a
computed property, as the real macro makes it. A predicate names a column by its key path, and swift-foundation refuses the key path
of a class's stored property in another module ("Predicate does not support keypaths with multiple components").
"""
import re
import sys

run = sys.argv[1] == "--run"
src, dst = sys.argv[-2], sys.argv[-1]
text = open(src, encoding="utf-8").read()
lines = text.split("\n")
out = []
pending_model = False
pending_actor = False
for line in lines:
    stripped = line.strip()
    if stripped == "@Model":
        pending_model = True
        continue
    if stripped == "@ModelActor":
        pending_actor = True
        continue
    line = re.sub(r"@Attribute\([^)]*\)\s*", "", line)
    line = re.sub(r"@Relationship\([^)]*\)\s*", "", line)
    line = re.sub(r"@Transient\s+", "", line)
    if pending_model and re.search(r"\bclass\s+\w+", line):
        m = re.search(r"(\bclass\s+\w+)(\s*:\s*)?", line)
        if m.group(2):
            line = line[: m.end(1)] + ": SwiftData.PersistentModel, " + line[m.end():]
        else:
            line = line[: m.end(1)] + ": SwiftData.PersistentModel" + line[m.end(1):]
        pending_model = False
    if pending_actor and re.search(r"\bactor\s+\w+", line):
        access = "public " if re.search(r"\bpublic\b", line) else ""
        m = re.search(r"(\bactor\s+\w+)(\s*:\s*)?", line)
        if m.group(2):
            line = line[: m.end(1)] + ": SwiftData.ModelActor, " + line[m.end():]
        else:
            line = line[: m.end(1)] + ": SwiftData.ModelActor" + line[m.end(1):]
        assert line.rstrip().endswith("{"), line
        line += (
            f"\n    {access}nonisolated let modelExecutor: any SwiftData.ModelExecutor"
            f"\n    {access}nonisolated let modelContainer: SwiftData.ModelContainer"
            f"\n    {access}init(modelContainer: SwiftData.ModelContainer) {{ self.modelContainer = modelContainer; "
            "self.modelExecutor = SwiftData.DefaultSerialModelExecutor(modelContext: SwiftData.ModelContext(modelContainer)) }"
        )
        pending_actor = False
    out.append(line)


def with_computed_columns(lines):
    done, inside = [], False
    for line in lines:
        if re.search(r"\bclass\s+\w+\s*:\s*SwiftData\.PersistentModel\b", line):
            inside = True
        elif inside and re.match(r"\s*(public |internal |private )?(convenience )?init\(", line):
            inside = False
        column = re.match(r"^(\s*)((?:public |internal )?)var (\w+): ([^={]+?)(\s*=\s*(.+))?$", line) if inside else None
        if not column:
            done.append(line)
            continue
        indent, access, name, kind, _, default = column.groups()
        initial = f" = {default}" if default else (" = nil" if kind.strip().endswith("?") else "")
        done.append(f"{indent}private var _{name}: {kind}{initial}")
        done.append(f"{indent}{access}var {name}: {kind} {{ get {{ _{name} }} set {{ _{name} = newValue }} }}")
    return done


text = "\n".join(out)
if run:
    text = "\n".join(with_computed_columns(text.split("\n")))
open(dst, "w", encoding="utf-8").write(text)
