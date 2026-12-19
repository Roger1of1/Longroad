"""A filmstrip of `app-probe export-home` files: the figure's region at each time, in a grid with the time written on each cell.

    /usr/bin/python3 -I tools/figure-rig/film.py --poses OUT.json[@OFFSET][=LABEL] [--poses ...] --body reference --out film.jpg
        [--crop 0.22,0.50,0.62,0.71] [--columns 8] [--from 3] [--to 9] [--step 0.2] [--scale 0.8] [--u 0.5] [--mp4 clip.mp4 --fps 30]

Each frame is drawn by tools/watercolor-art/render_scene_screen.py (the illustrator's parts on Home's picture, the pose source's
own poses). With several --poses files the strips are stacked (old over new); `@OFFSET` shifts a file's clock (seconds added to
the time asked for, so an old and a new take can be lined up on the moment the figure stops). `=LABEL` is written on its cells.
--mp4 writes a video of the same crop (30 fps by default, the same files, in order) beside the sheet. Frames render in parallel
(one process per CPU). Deterministic: the same files and arguments give the same pixels.
"""
import argparse
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONT = Path("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")   # the labels may be Chinese (as tools/watercolor-art/render_figure_home.py)


def render(poses, body, u, scale, at, out):
    subprocess.run(
        [sys.executable, "-I", str(ROOT / "tools/watercolor-art/render_scene_screen.py"), "--poses", poses, "--body", body,
         "--u", str(u), "--at", f"{at:.4f}", "--scale", str(scale), "--out", str(out)],
        check=True, capture_output=True,
    )


def cell(path, crop, label):
    image = Image.open(path).convert("RGB")
    w, h = image.size
    x0, y0, x1, y1 = crop
    piece = image.crop((int(w * x0), int(h * y0), int(w * x1), int(h * y1)))
    font = ImageFont.truetype(str(FONT), 18) if FONT.exists() else ImageFont.load_default()
    ImageDraw.Draw(piece).text((6, 4), label, fill=(60, 40, 30), font=font)
    return piece


def parse_source(text):
    label = ""
    if "=" in text:
        text, label = text.rsplit("=", 1)
    offset = 0.0
    if "@" in text:
        text, number = text.rsplit("@", 1)
        offset = float(number)
    return text, offset, label


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--poses", action="append", required=True)
    parser.add_argument("--body", default="reference")
    parser.add_argument("--out", required=True)
    parser.add_argument("--crop", default="0.22,0.50,0.62,0.71")
    parser.add_argument("--columns", type=int, default=8)
    parser.add_argument("--from", dest="t0", type=float, required=True)
    parser.add_argument("--to", dest="t1", type=float, required=True)
    parser.add_argument("--step", type=float, default=0.2)
    parser.add_argument("--scale", type=float, default=0.8)
    parser.add_argument("--u", type=float, default=0.5)
    parser.add_argument("--mp4")
    parser.add_argument("--fps", type=float, default=30.0)
    args = parser.parse_args()
    crop = [float(v) for v in args.crop.split(",")]
    sources = [parse_source(text) for text in args.poses]
    times = []
    t = args.t0
    while t <= args.t1 + 1e-6:
        times.append(round(t, 4))
        t += args.step
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        jobs = []
        for s, (poses, offset, label) in enumerate(sources):
            for t in times:
                jobs.append((s, t, tmp / f"f-{s}-{t:.4f}.png"))
        with ThreadPoolExecutor(max_workers=4) as pool:
            list(pool.map(lambda j: render(sources[j[0]][0], args.body, args.u, args.scale, j[1] + sources[j[0]][1], j[2]), jobs))
        strips = []
        for s, (poses, offset, label) in enumerate(sources):
            cells = [cell(tmp / f"f-{s}-{t:.4f}.png", crop, f"{label} {t:.2f} s".strip()) for t in times]
            strips.append(cells)
        cw, ch = strips[0][0].size
        columns = args.columns
        rows_per_strip = (len(times) + columns - 1) // columns
        rows = rows_per_strip * len(strips)
        sheet = Image.new("RGB", (cw * columns + 4 * (columns - 1), ch * rows + 4 * (rows - 1)), "white")
        for s, cells in enumerate(strips):
            for i, c in enumerate(cells):
                row = s * rows_per_strip + i // columns
                sheet.paste(c, ((i % columns) * (cw + 4), row * (ch + 4)))
        sheet.save(args.out, quality=90)
        print(args.out, sheet.size, len(times), "frames x", len(strips))
        if args.mp4:
            n = 0
            frames = []
            t = args.t0
            step = 1.0 / args.fps
            video = []
            while t <= args.t1 + 1e-6:
                video.append(round(t, 4))
                t += step
            with ThreadPoolExecutor(max_workers=4) as pool:
                paths = []
                for s, (poses, offset, label) in enumerate(sources):
                    for t in video:
                        paths.append((s, t, tmp / f"v-{s}-{t:.4f}.png"))
                list(pool.map(lambda j: render(sources[j[0]][0], args.body, args.u, args.scale, j[1] + sources[j[0]][1], j[2]), paths))
            for t in video:
                row = [cell(tmp / f"v-{s}-{t:.4f}.png", crop, f"{sources[s][2]} {t:.2f} s".strip()) for s in range(len(sources))]
                w = sum(c.size[0] for c in row) + 4 * (len(row) - 1)
                canvas = Image.new("RGB", (w - w % 2, row[0].size[1] - row[0].size[1] % 2), "white")
                x = 0
                for c in row:
                    canvas.paste(c, (x, 0))
                    x += c.size[0] + 4
                canvas.save(tmp / f"m-{n:05d}.png")
                n += 1
            subprocess.run(
                ["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(args.fps), "-i", str(tmp / "m-%05d.png"), "-c:v", "libx264",
                 "-pix_fmt", "yuv420p", "-crf", "20", args.mp4], check=True)
            print(args.mp4, n, "frames")


main()
