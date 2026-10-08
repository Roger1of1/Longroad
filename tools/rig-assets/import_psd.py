#!/usr/bin/env python3
"""画师 PSD → 零件 PNG + 清单（人物动画实施说明书第 2、5、6 节）。

用法：
    python3 tools/rig-assets/import_psd.py --step 1 画师交的.psd [更多.psd …] --out build/rig-assets
    python3 tools/rig-assets/import_psd.py --step 2 上身.psd 下身.psd 配件.psd --out build/rig-assets

做四件事：
1. 按图层名认零件，查缺的、多的、拼错的（给出最像的正确名字）、空的、隐藏的、超出画布的；
2. 每层裁到内容边界（留 8 像素边），存成 PNG，坐标仍记在原画布上，拼回去就是原位；
3. 写 manifest.json：画布尺寸、每层的边界框、零件 → 图层对照，供渲染器与网格生成用；
4. 出三张检查图：全部线稿拼回原位的总图、零件一览、涂黑缩到约 50 pt 高的剪影小样。

依赖：psd-tools（pip install psd-tools）。只读 PSD，不改源文件。
"""
from __future__ import annotations

import argparse
import difflib
import json
import sys
from dataclasses import dataclass, field
from pathlib import Path

# 零件与图层名：与 docs/superpowers/specs/ui-animation-plan.md 第 4、6 节一致。
PARTS_TEST = [
    "head", "neck", "chest", "pelvis",
    "upperarm_near", "upperarm_far", "forearm_near", "forearm_far", "hand_near", "hand_far",
    "thigh_near", "thigh_far", "shin_near", "shin_far", "foot_near", "foot_far",
]
ACCESSORIES_TEST = ["pack_m", "scarf"]
LAYERS_BY_STEP = {
    1: ["line"],                      # 第 1 步：铅笔，每块一层线
    2: ["line", "color", "shade"],    # 第 2 步起：线稿 / 颜色 / 阴影
}
PAD = 8
SILHOUETTE_PX = 150  # 50 pt × 3 倍屏


@dataclass
class Report:
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)

    def ok(self) -> bool:
        return not self.errors


def expected_names(step: int) -> list[str]:
    kinds = LAYERS_BY_STEP[min(step, 2)]
    return [f"{p}_{k}" for p in PARTS_TEST + ACCESSORIES_TEST for k in kinds]


def walk(layers, prefix=""):
    for layer in layers:
        if layer.is_group():
            yield from walk(layer, prefix + layer.name + "/")
        else:
            yield prefix, layer


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("psd", nargs="+", type=Path)
    ap.add_argument("--step", type=int, default=1, choices=[1, 2, 3, 4])
    ap.add_argument("--out", type=Path, default=Path("build/rig-assets"))
    args = ap.parse_args(argv)

    try:
        from psd_tools import PSDImage
        from PIL import Image
    except ImportError:
        print("需要 psd-tools：pip install psd-tools", file=sys.stderr)
        return 2

    rep = Report()
    want = expected_names(args.step)
    found: dict[str, dict] = {}
    canvas = None
    images: dict[str, "Image.Image"] = {}

    for path in args.psd:
        psd = PSDImage.open(path)
        size = (psd.width, psd.height)
        if canvas is None:
            canvas = size
        elif canvas != size:
            rep.errors.append(f"{path.name} 的画布 {size} 与第一个文件 {canvas} 不同；几个文件必须同样大，零件才能对齐")
        for group, layer in walk(psd):
            name = layer.name.strip()
            if name.lower() in ("background", "背景", "layer 1", "图层 1"):
                rep.notes.append(f"跳过背景层「{name}」（{path.name}）")
                continue
            if name not in want:
                close = difflib.get_close_matches(name.lower(), want, n=1, cutoff=0.6)
                hint = f"，是不是「{close[0]}」？" if close else "，不在清单里"
                rep.errors.append(f"图层名「{group}{name}」（{path.name}）认不出{hint}")
                continue
            if name in found:
                rep.errors.append(f"图层「{name}」出现了两次（{found[name]['file']} 与 {path.name}）")
                continue
            if not layer.visible:
                rep.warnings.append(f"图层「{name}」是隐藏的；仍然导出，但请确认不是画废的那张")
            im = layer.composite()
            if im is None or im.getbbox() is None:
                rep.errors.append(f"图层「{name}」是空的")
                continue
            im = im.convert("RGBA")
            l, t = layer.left, layer.top
            r, b = l + im.width, t + im.height
            if l < 0 or t < 0 or r > size[0] or b > size[1]:
                rep.warnings.append(f"图层「{name}」有一部分画到了画布外面，外面的部分会被裁掉")
            bx = im.getbbox()
            crop = im.crop((max(0, bx[0] - PAD), max(0, bx[1] - PAD), min(im.width, bx[2] + PAD), min(im.height, bx[3] + PAD)))
            ox, oy = l + max(0, bx[0] - PAD), t + max(0, bx[1] - PAD)
            images[name] = crop
            found[name] = {"file": path.name, "x": ox, "y": oy, "w": crop.width, "h": crop.height}

    missing = [n for n in want if n not in found]
    for n in missing:
        rep.errors.append(f"缺图层「{n}」")

    if canvas:
        w, h = canvas
        if max(w, h) < 2400:
            rep.warnings.append(f"画布 {w}×{h} 偏小；说明书要求 3000×3000，人约 2300 像素高")
        heights = [v["y"] + v["h"] for v in found.values()] or [0]
        tops = [v["y"] for v in found.values()] or [0]
        fig_h = max(heights) - min(tops)
        rep.notes.append(f"人物总高约 {fig_h} 像素（目标约 2300）")
        if found and not (1800 <= fig_h <= 2800):
            rep.warnings.append(f"人物总高 {fig_h} 像素，离 2300 差得较多；后面的姿势要和它一样大")

    args.out.mkdir(parents=True, exist_ok=True)
    parts_dir = args.out / "parts"
    parts_dir.mkdir(exist_ok=True)
    for name, im in images.items():
        im.save(parts_dir / f"{name}.png")

    manifest = {
        "step": args.step,
        "canvas": {"w": canvas[0], "h": canvas[1]} if canvas else None,
        "layers": found,
        "parts": {p: [f"{p}_{k}" for k in LAYERS_BY_STEP[min(args.step, 2)]] for p in PARTS_TEST + ACCESSORIES_TEST},
        "missing": missing,
    }
    (args.out / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")

    if canvas and images:
        from PIL import Image
        # 1. 全部线稿拼回原位
        full = Image.new("RGBA", canvas, (247, 244, 238, 255))
        for name, im in images.items():
            if name.endswith("_line") or args.step == 1:
                full.alpha_composite(im, (found[name]["x"], found[name]["y"]))
        full.convert("RGB").save(args.out / "check_assembled.jpg", quality=85)
        # 2. 零件一览
        thumbs = [(n, im.copy()) for n, im in sorted(images.items())]
        cell = 260
        cols = 6
        rows = (len(thumbs) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * cell, rows * cell), (247, 244, 238, 255))
        for i, (n, im) in enumerate(thumbs):
            im.thumbnail((cell - 20, cell - 20))
            sheet.alpha_composite(im, ((i % cols) * cell + 10, (i // cols) * cell + 10))
        sheet.convert("RGB").save(args.out / "check_parts.jpg", quality=85)
        # 3. 剪影小样：所有层的不透明部分涂黑，缩到 150 像素高
        sil = Image.new("L", canvas, 0)
        for name, im in images.items():
            sil.paste(255, (found[name]["x"], found[name]["y"]), im.getchannel("A").point(lambda a: 255 if a > 8 else 0))
        bbox = sil.getbbox()
        if bbox:
            s = sil.crop(bbox)
            s = s.resize((max(1, round(s.width * SILHOUETTE_PX / s.height)), SILHOUETTE_PX), Image.LANCZOS)
            out = Image.new("L", (s.width + 20, s.height + 20), 255)
            out.paste(0, (10, 10), s)
            out.save(args.out / "check_silhouette.png")

    lines = [f"# 零件导入报告（第 {args.step} 步）", ""]
    lines.append("结论：" + ("通过" if rep.ok() else f"有 {len(rep.errors)} 处要改"))
    for title, items in (("要改", rep.errors), ("请留意", rep.warnings), ("说明", rep.notes)):
        if items:
            lines += ["", f"## {title}", *[f"- {x}" for x in items]]
    lines += ["", f"导出：{len(images)} 层 → {parts_dir}", "检查图：check_assembled.jpg、check_parts.jpg、check_silhouette.png"]
    text = "\n".join(lines) + "\n"
    (args.out / "report.md").write_text(text, encoding="utf-8")
    print(text)
    return 0 if rep.ok() else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
