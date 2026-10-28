#!/usr/bin/env python3
"""Build the self-contained pages: inline the art parts, the walk parameter sets, the rig and the figure renderer.

    python3 examples/character-parts-lab/lab/build.py            # the lab: examples/character-parts-lab/build/parts-lab.html
    python3 examples/character-parts-lab/lab/build.py --review   # also the walk review page: docs/specs/ui-mocks/walk/walk-review.html

The lab output folder is ignored by git (build/); the review page is committed with its media. `--fragment PATH` also writes the
review page without the document skeleton (for hosts that add their own). Standard library only.
"""
import argparse
import base64
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
REVIEW_OUT = REPO / "docs" / "specs" / "ui-mocks" / "walk" / "walk-review.html"

# The production backdrop: the watercolor renderer's sky, hill and sun (light), and the wash masks that set Home's picture (and
# the onboarding tour's wider one) into the pad
BACKDROP = {
    "sky": "Sources/SceneRendering/Resources/watercolor-sky-clear.png",
    "hill": "Sources/SceneRendering/Resources/watercolor-hill.png",
    "sun": "Sources/SceneRendering/Resources/watercolor-sun.png",
    "edge": "App/Assets.xcassets/wash-edge.imageset/wash-edge@2x.png",
    "rim": "App/Assets.xcassets/wash-rim.imageset/wash-rim@2x.png",
    "tourEdge": "App/Assets.xcassets/tour-wash-edge.imageset/tour-wash-edge@2x.png",
    "tourRim": "App/Assets.xcassets/tour-wash-rim.imageset/tour-wash-rim@2x.png",
}


def data_url(path):
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode()


def art_json():
    """The parts (bounding boxes and PNG data URLs) and the landmarks, as the rig and the pages read them."""
    meta = json.loads((ROOT / "art" / "parts.json").read_text())
    parts = {name: {"bbox": m["bbox"], "src": data_url(ROOT / "art" / f"{name}.png")} for name, m in meta["parts"].items()}
    return {"parts": parts, "landmarks": json.loads((ROOT / "art" / "landmarks.json").read_text())}


def js(name):
    """A shared script from lab/, without its Node export (the last statement, from `if (typeof module` on)."""
    text = (ROOT / "lab" / name).read_text()
    cut = text.find("if (typeof module !== 'undefined')")
    return text if cut < 0 else text[:cut]


def inline(template, extra=None):
    """Fill the placeholders: art, walk parameter sets (walk-variants.json), the rig (lab/rig.js), the renderer (lab/figure-gl.js)."""
    walks = json.loads((ROOT / "walk-variants.json").read_text())
    values = {"/*ART_JSON*/null": json.dumps(art_json()), "/*WALKS_JSON*/null": json.dumps(walks, ensure_ascii=False),
              "/*RIG_JS*/": js("rig.js"), "/*FIGURE_GL_JS*/": js("figure-gl.js"), **(extra or {})}
    for marker, value in values.items():
        assert marker in template, marker
        template = template.replace(marker, value)
    return template


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--review", action="store_true", help="also build the walk review page")
    ap.add_argument("--fragment", type=Path, help="also write the review page without the document skeleton here")
    a = ap.parse_args()

    html = inline((ROOT / "lab" / "template.html").read_text())
    out = ROOT / "build" / "parts-lab.html"
    out.parent.mkdir(exist_ok=True)
    out.write_text(html)
    print(f"{out} ({len(html):,} bytes)")

    if a.review or a.fragment:
        backdrop = {k: data_url(REPO / p) for k, p in BACKDROP.items()}
        body = inline((ROOT / "lab" / "review.html").read_text(), {"/*BACKDROP_JSON*/null": json.dumps(backdrop)})
        page = ('<!doctype html>\n<html lang="zh-Hans">\n<head>\n<meta charset="utf-8">\n'
                '<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n'
                "</head>\n<body>\n" + body + "</body>\n</html>\n")
        REVIEW_OUT.parent.mkdir(parents=True, exist_ok=True)
        REVIEW_OUT.write_text(page)
        print(f"{REVIEW_OUT} ({len(page):,} bytes)")
        if a.fragment:
            a.fragment.write_text(body)
            print(f"{a.fragment} ({len(body):,} bytes)")


if __name__ == "__main__":
    main()
