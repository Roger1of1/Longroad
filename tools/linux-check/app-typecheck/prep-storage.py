#!/usr/bin/env python3
"""Expand SwiftData macros in Storage sources into what the real macros synthesize (declaration level only).

@Model class X { ... }   -> class X: SwiftData.PersistentModel { ... }   (macro removed)
@Attribute(...) / @Transient / @Relationship(...) -> removed
#Index<X>([\\.a, \\.b], [\\.c]) -> a computed static property holding the key paths as [[PartialKeyPath<X>]], so the paths are
                              still type-checked against the model (the real macro, iOS 18 and later, adds schema metadata)
@ModelActor actor A {    -> actor A: SwiftData.ModelActor { nonisolated let modelExecutor/modelContainer; init(modelContainer:) }
Usage: prep-storage.py <src> <dst>
"""
import re
import sys

src, dst = sys.argv[1], sys.argv[2]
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
    index = re.match(r"^(\s*)#Index<(\w+)>\((.*)\)\s*$", line)
    if index:
        indent, model, paths = index.groups()
        line = f"{indent}static var swiftDataIndexKeyPaths: [[PartialKeyPath<{model}>]] {{ [{paths}] }}"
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
open(dst, "w", encoding="utf-8").write("\n".join(out))
