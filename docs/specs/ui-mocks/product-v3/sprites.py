"""Transparent figure sprites for the v3 prototype from app-probe pose exports (the app's own poses and her painted parts)."""
import json, sys
from pathlib import Path
from PIL import Image
ROOT = Path(sys.argv[1]); OUT = Path(sys.argv[2]); POSES = Path(sys.argv[3])
sys.path.insert(0, str(ROOT / "tools" / "watercolor-art"))
import figure_parts  # noqa: E402

UNIT = 0.62          # px per PSD px: the child (about 1166 PSD px) comes out about 720 px tall
picks = {"walk": 1.2, "stand": 6.0, "rest": 20.0, "read": 31.0, "run": 35.0}
meta = {}
for body in ("child", "middle", "old"):
    doc = json.loads((POSES / f"{body}.json").read_text())
    figure_parts.use_body(doc.get("body"))
    frames = [f for f in doc["frames"] if "pose" in f]
    fps = doc.get("fps", 30)
    for name, t in picks.items():
        pose = frames[min(len(frames) - 1, round(t * fps))]["pose"]
        W, H = 1500, 1300
        sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        origin = (W / 2, H - 120)
        figure_parts.draw_pose(sheet, pose, origin, UNIT, 1.5)
        box = sheet.getbbox()
        crop = sheet.crop(box)
        crop.save(OUT / f"fig-{body}-{name}.png", optimize=True)
        meta[f"{body}-{name}"] = dict(w=crop.width, h=crop.height, ox=round(origin[0] - box[0], 1), oy=round(origin[1] - box[1], 1))
        print(body, name, crop.size, meta[f"{body}-{name}"])
(OUT / "sprites.json").write_text(json.dumps(meta, indent=1))
