#!/usr/bin/env python3
"""Build the self-contained lab page: inline the art parts into lab/template.html.

    python3 examples/character-parts-lab/lab/build.py   # writes examples/character-parts-lab/build/parts-lab.html

Standard library only. The output folder is ignored by git (build/).
"""
import base64
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main():
    meta = json.loads((ROOT / "art" / "parts.json").read_text())
    parts = {}
    for name, m in meta["parts"].items():
        data = base64.b64encode((ROOT / "art" / f"{name}.png").read_bytes()).decode()
        parts[name] = {"bbox": m["bbox"], "src": "data:image/png;base64," + data}
    art = {"parts": parts, "landmarks": json.loads((ROOT / "art" / "landmarks.json").read_text())}
    html = (ROOT / "lab" / "template.html").read_text().replace("/*ART_JSON*/null", json.dumps(art))
    out = ROOT / "build" / "parts-lab.html"
    out.parent.mkdir(exist_ok=True)
    out.write_text(html)
    print(f"{out} ({len(html):,} bytes)")


if __name__ == "__main__":
    main()
