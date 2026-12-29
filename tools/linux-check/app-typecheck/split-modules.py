#!/usr/bin/env python3
"""Split a combined stand-in file into one file per module, at its `// MODULE: <name>` lines.

Usage: split-modules.py <combined.swift> <folder>            writes <folder>/<name>.swift
       split-modules.py --folders <combined.swift> <folder>  writes <folder>/<name>/<name>.swift, a SwiftPM target each
"""
import os
import re
import sys

folders = sys.argv[1] == "--folders"
source, folder = sys.argv[-2], sys.argv[-1]
parts = re.split(r"^// MODULE: (\w+)\n", open(source, encoding="utf-8").read(), flags=re.M)
for name, text in zip(parts[1::2], parts[2::2]):
    place = os.path.join(folder, name) if folders else folder
    os.makedirs(place, exist_ok=True)
    open(os.path.join(place, name + ".swift"), "w", encoding="utf-8").write(text)
