#!/usr/bin/env python3
"""Build the self-contained pages: inline the art parts, the walk parameter sets, the clips, the rig and the figure renderer.

    python3 examples/character-parts-lab/lab/build.py            # the lab and the action editor, in examples/character-parts-lab/build/
    python3 examples/character-parts-lab/lab/build.py --review   # also the walk review page: docs/specs/ui-mocks/walk/walk-review.html
    python3 examples/character-parts-lab/lab/build.py --actions  # also the actions review page, the motion library page and the editor in docs/specs/ui-mocks/actions/

The build folder is ignored by git (build/); the review pages are committed with their media. `--fragment PATH` also writes the
walk review page without the document skeleton (for hosts that add their own). Standard library only.
"""
import argparse
import base64
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
REVIEW_OUT = REPO / "docs" / "specs" / "ui-mocks" / "walk" / "walk-review.html"
ACTIONS_DIR = REPO / "docs" / "specs" / "ui-mocks" / "actions"

# The production backdrop: the watercolor renderer's sky, hill and sun (light), and the wash masks that set Home's picture into
# the pad. The wide picture's masks (386 x 204 pt) are the lab's own (lab/backdrop/): they were the onboarding tour's example's
# until the app stopped drawing a wash edge there (23 November 2026), and left the app's asset catalog on 14 December 2026.
BACKDROP = {
    "sky": "Sources/SceneRendering/Resources/watercolor-sky-clear.png",
    "hill": "Sources/SceneRendering/Resources/watercolor-hill.png",
    "sun": "Sources/SceneRendering/Resources/watercolor-sun.png",
    "edge": "App/Assets.xcassets/wash-edge.imageset/wash-edge@2x.png",
    "rim": "App/Assets.xcassets/wash-rim.imageset/wash-rim@2x.png",
    "tourEdge": "examples/character-parts-lab/lab/backdrop/tour-wash-edge@2x.png",
    "tourRim": "examples/character-parts-lab/lab/backdrop/tour-wash-rim@2x.png",
}


def data_url(path):
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode()


def art_json(art=ROOT / "art"):
    """The parts (bounding boxes and PNG data URLs) and the landmarks, as the rig and the pages read them; plus any part swaps
    (attachments) in art/attachments/ named part@attachment.png, drawn in the part's box unless parts.json gives their own."""
    meta = json.loads((art / "parts.json").read_text())
    parts = {name: {"bbox": m["bbox"], "src": data_url(art / f"{name}.png")} for name, m in meta.get("parts", {}).items()}
    attachments = {}
    for png in sorted((art / "attachments").glob("*@*.png")) if (art / "attachments").is_dir() else []:
        part, name = png.stem.split("@", 1)
        box = meta.get("attachments", {}).get(f"{part}@{name}", {}).get("bbox")
        attachments[f"{part}:{name}"] = {"src": data_url(png), **({"bbox": box} if box else {})}
    return {"parts": parts, "landmarks": json.loads((art / "landmarks.json").read_text()), "attachments": attachments}


# Files in clips/ that are not clips: the clip schema, the state machine (FORMAT.md, appendix "State machine") and the pose library
# (poses.json, format longroad-poses; clips/LIBRARY.md)
NOT_CLIPS = {"clip.schema.json", "states.json", "poses.json"}
# The action editor's own scripts, inlined in this order after the rig, the renderer and the scene (lab/editor-*.js)
EDITOR_MODULES = ["editor-common.js", "editor-touch.js", "editor-graph.js", "editor-overlays.js", "editor-poses.js", "editor-check.js",
                  "editor-states.js"]


def clips_json():
    """Every clip in clips/ (the format's own files), sorted by name."""
    return [json.loads(p.read_text()) for p in sorted((ROOT / "clips").glob("*.json")) if p.name not in NOT_CLIPS]


def poses_json():
    """The pose library (clips/poses.json) as the pages embed it, or null."""
    poses = ROOT / "clips" / "poses.json"
    return json.dumps(json.loads(poses.read_text()), ensure_ascii=False) if poses.exists() else "null"


def editor_extra():
    """The editor's modules, the state machine (clips/states.json) and the pose library (clips/poses.json, read by editor-poses.js)."""
    found = sorted(p.name for p in (ROOT / "lab").glob("editor-*.js"))
    assert sorted(EDITOR_MODULES) == found, f"EDITOR_MODULES does not list every lab/editor-*.js: {found}"
    states = ROOT / "clips" / "states.json"
    return {"/*EDITOR_MODULES_JS*/": "\n".join(js(name) for name in EDITOR_MODULES),
            "/*STATES_JSON*/null": json.dumps(json.loads(states.read_text()), ensure_ascii=False) if states.exists() else "null",
            "/*POSES_JSON*/null": poses_json()}


def js(name):
    """A shared script from lab/, without its Node export (the last statement, from `if (typeof module` on)."""
    text = (ROOT / "lab" / name).read_text()
    cut = text.find("if (typeof module !== 'undefined')")
    return text if cut < 0 else text[:cut]


def inline(template, extra=None):
    """Fill the placeholders: art, walk parameter sets (walk-variants.json), the rig (lab/rig.js), the renderer (lab/figure-gl.js),
    and the page's own (extra)."""
    walks = json.loads((ROOT / "walk-variants.json").read_text())
    values = {"/*ART_JSON*/null": json.dumps({**art_json(), **art_v2_json()}), "/*WALKS_JSON*/null": json.dumps(walks, ensure_ascii=False),
              "/*RIG_JS*/": js("rig.js"), "/*FIGURE_GL_JS*/": js("figure-gl.js"), **(extra or {})}
    for marker, value in values.items():
        assert marker in template, marker
        template = template.replace(marker, value)
    return template


def art_v2_json(art=ROOT / "art"):
    """Rig v2's art (tools/load_art.js does the same for the Node tools): `images`, the step 2 images by key (`slot` or
    `slot.attachment`), the illustrator's (art/parts.json version 2, art/<key>.png) over the stand-ins (art/standins/, flagged
    standIn) and the joint fills (the stand-ins' `fills`, flagged fill: rig v2 draws them instead of the first PSD's part of the same
    name), and `slots`, their manifests. A first-PSD part of a slot's name needs no entry: the rig finds it in `parts`."""
    meta = json.loads((art / "parts.json").read_text())
    images = {k: {"bbox": m["bbox"], "src": data_url(art / f"{k}.png")} for k, m in meta.get("images", {}).items()
              if meta.get("version") == 2 and (art / f"{k}.png").exists()}
    slots = {}
    standins = art / "standins" / "parts.json"
    if standins.exists():
        s = json.loads(standins.read_text())
        for k, m in s["images"].items():
            images.setdefault(k, {"bbox": m["bbox"], "standIn": True, "src": data_url(art / "standins" / f"{k}.png")})
        for k, m in s.get("fills", {}).items():
            images.setdefault(k, {"bbox": m["bbox"], "standIn": True, "fill": True, "src": data_url(art / "standins" / f"{k}.png")})
        slots = {**s.get("slots", {}), **meta.get("slots", {})}
    return {"images": images, "slots": slots}


def characters_json():
    """The bodies of characters/index.json for the pickers (tools/load_art.js does the same for the Node tools): the list, and each
    body's art but the reference's (the page's ART) with its character.json and the reference's landmarks. Images that are the
    same picture (stand-ins copied from a default) are sent once: `srcs` holds the data URLs, an image's `srcRef` its index; the
    page puts `src` back (resolveCharacters in the pages)."""
    reg = json.loads((ROOT / "characters" / "index.json").read_text())
    ref_lm = json.loads((ROOT / "art" / "landmarks.json").read_text())
    srcs, index, arts, listed = [], {}, {}, []
    for c in reg["characters"]:
        d = ROOT / c["dir"]
        info = json.loads((d / "character.json").read_text())
        listed.append({"id": c["id"], "title": info["title"], "age": info["age"], "walk": info.get("walk"), "testOnly": bool(info.get("testOnly"))})
        if c["id"] == reg["default"]:
            continue
        art = (d / info.get("art", ".")).resolve()
        meta = json.loads((art / "parts.json").read_text())
        A = art_json(art) if meta.get("parts") else {"parts": {}, "landmarks": json.loads((art / "landmarks.json").read_text()), "attachments": {}}
        A.update(art_v2_json(art))
        for group in ("parts", "images"):
            for m in A[group].values():
                src = m.pop("src")
                if src not in index:
                    index[src] = len(srcs)
                    srcs.append(src)
                m["srcRef"] = index[src]
        A["character"] = {**{k: v for k, v in info.items() if k != "measured"}, "reference": {"landmarks": ref_lm}}
        arts[c["id"]] = A
    return json.dumps({"default": reg["default"], "list": listed, "arts": arts, "srcs": srcs}, ensure_ascii=False)


def page(body, title_lang="zh-Hans"):
    """A fragment (style, markup, script) in a document skeleton."""
    return (f'<!doctype html>\n<html lang="{title_lang}">\n<head>\n<meta charset="utf-8">\n'
            '<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n'
            "</head>\n<body>\n" + body + "</body>\n</html>\n")


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    print(f"{path} ({len(text):,} bytes)")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--review", action="store_true", help="also build the walk review page")
    ap.add_argument("--actions", action="store_true", help="also build the actions review page, the motion library page and a copy of the editor beside them")
    ap.add_argument("--fragment", type=Path, help="also write the walk review page without the document skeleton here")
    a = ap.parse_args()

    chars = {"/*CHARACTERS_JSON*/null": characters_json()}
    write(ROOT / "build" / "parts-lab.html", inline((ROOT / "lab" / "template.html").read_text(), chars))
    backdrop = json.dumps({k: data_url(REPO / p) for k, p in BACKDROP.items()})
    clips = json.dumps(clips_json(), ensure_ascii=False)
    actions = {"/*BACKDROP_JSON*/null": backdrop, "/*CLIPS_JSON*/null": clips, "/*SCENE_JS*/": js("scene.js")}
    editor = inline((ROOT / "lab" / "editor.html").read_text(), {**actions, **editor_extra(), **chars})
    write(ROOT / "build" / "action-editor.html", editor)
    # The pose maker's annotation page (clips/POSES.md, "From a drawing"): her art, the rig and lab/pose-maker.js
    write(ROOT / "build" / "pose-fit.html", page(inline((ROOT / "lab" / "pose-fit.html").read_text(), {"/*POSE_MAKER_JS*/": js("pose-maker.js")})))

    if a.review or a.fragment:
        body = inline((ROOT / "lab" / "review.html").read_text(), {"/*BACKDROP_JSON*/null": backdrop})
        write(REVIEW_OUT, page(body))
        if a.fragment:
            write(a.fragment, body)
    if a.actions:
        write(ACTIONS_DIR / "actions-review.html", page(inline((ROOT / "lab" / "actions-review.html").read_text(), actions)))
        write(ACTIONS_DIR / "action-editor.html", editor)
        library = inline((ROOT / "lab" / "library.html").read_text(), {**actions, "/*POSES_JSON*/null": poses_json()})
        write(ACTIONS_DIR / "library.html", page(library))


if __name__ == "__main__":
    main()
