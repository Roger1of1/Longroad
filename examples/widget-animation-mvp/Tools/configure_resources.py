#!/usr/bin/env python3
"""Create asset metadata. project.yml declares the bundled fonts for both targets.

Without arguments this keeps the original behaviour for the single installed bank: poster and app
icon from Resources/Frames/runner-00.png, and a check that project.yml declares all 31 runner fonts (and the Figure Overlay
test's 30, when present).

With --catalog (written by `bake_runner_fonts.py --banks`) it prepares a multi-bank build:

    python3 Tools/configure_resources.py --catalog build/scene-catalog.json \
        --fonts build/fonts --frames build/banks --out build/resources [--check-project]

It verifies that every catalogued font exists, opens, carries an SVG picture table and the digit
ligatures, and has the PostScript name its file name promises; writes one poster image set per bank
(Poster-<bank id>.imageset) into <out>/Assets.xcassets; writes <out>/UIAppFonts.txt (one font file
per line, for the Info.plist UIAppFonts array of BOTH the app and the widget extension) and
<out>/memory.json (decoded-frame memory per bank). --check-project additionally requires project.yml
to list every font file.
"""
import argparse
import json
import sys
from pathlib import Path

from PIL import Image

root = Path(__file__).resolve().parents[1]
metadata = {'info': {'author': 'xcode', 'version': 1}}


def legacy():
    assets = root / 'Resources' / 'Assets.xcassets'
    poster = assets / 'RunnerPoster.imageset'
    icon = assets / 'AppIcon.appiconset'
    poster.mkdir(parents=True, exist_ok=True)
    icon.mkdir(parents=True, exist_ok=True)
    (assets / 'Contents.json').write_text(json.dumps(metadata, indent=2))
    image = Image.open(root / 'Resources' / 'Frames' / 'runner-00.png')
    image.save(poster / 'RunnerPoster.png')
    (poster / 'Contents.json').write_text(json.dumps({**metadata, 'images': [{'filename': 'RunnerPoster.png', 'idiom': 'universal'}]}, indent=2))
    image.resize((1024, 1024), Image.Resampling.LANCZOS).convert('RGB').save(icon / 'AppIcon.png')
    (icon / 'Contents.json').write_text(json.dumps({**metadata, 'images': [{'filename': 'AppIcon.png', 'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'}]}, indent=2))
    fonts = sorted(p.name for p in (root / 'Resources' / 'Fonts').glob('*.ttf'))
    spec = (root / 'project.yml').read_text()
    # The runner's 31 fonts, plus (since 2 November 2026) the Figure Overlay test's 30 (LRFigure0..29).
    runner = [name for name in fonts if not name.startswith('LRFigure')]
    assert len(runner) == 31 and len(fonts) - len(runner) in (0, 30) and all(name in spec for name in fonts)
    print(f'Assets created; {len(fonts)} font declarations verified in project.yml.')


def verify_font(path, ps_name, picture):
    from fontTools.ttLib import TTFont  # imported here so the legacy path needs only Pillow
    font = TTFont(path)
    problems = []
    actual = font['name'].getDebugName(6)
    if actual != ps_name:
        problems.append(f'{path.name}: PostScript name {actual!r}, expected {ps_name!r}')
    if picture and 'SVG ' not in font:
        problems.append(f'{path.name}: no SVG picture table')
    if 'GSUB' not in font:
        problems.append(f'{path.name}: no ligature table')
    cmap = font.getBestCmap() or {}
    if any(0x30 + d not in cmap for d in range(10)) or 0x3A not in cmap:
        problems.append(f'{path.name}: digits or colon missing from cmap')
    return problems


def multi(args):
    catalog = json.loads(Path(args.catalog).read_text())
    fonts_dir, frames_dir, out = Path(args.fonts), Path(args.frames), Path(args.out)
    assets = out / 'Assets.xcassets'
    assets.mkdir(parents=True, exist_ok=True)
    (assets / 'Contents.json').write_text(json.dumps(metadata, indent=2))
    problems = verify_font(fonts_dir / f"{catalog['blinkFont']}.ttf", catalog['blinkFont'], picture=False)
    files = [f"{catalog['blinkFont']}.ttf"]
    memory = {}
    for bank in catalog['banks']:
        source = root / 'Resources' / 'Fonts' if bank['legacy'] else fonts_dir
        for name in bank['fonts']:
            problems += verify_font(source / f'{name}.ttf', name, picture=True)
            files.append(f'{name}.ttf')
        poster_dir = assets / f"Poster-{bank['id']}.imageset"
        poster_dir.mkdir(parents=True, exist_ok=True)
        # A legacy bank's installed fonts were baked from the checked-in frames, so its poster must come
        # from there too; a fresh browser re-export can differ (frame pixels depend on the browser build).
        poster_src = root / 'Resources' / 'Frames' / 'runner-00.png' if bank['legacy'] else frames_dir / bank['poster']
        poster = Image.open(poster_src)
        poster.save(poster_dir / 'Poster.png')
        (poster_dir / 'Contents.json').write_text(json.dumps({**metadata, 'images': [{'filename': 'Poster.png', 'idiom': 'universal'}]}, indent=2))
        w, h = poster.size
        memory[bank['id']] = {'frames': len(bank['fonts']), 'pixels': [w, h],
                              'decodedBytesPerFrame': w * h * 4,
                              'decodedBytesPerLoop': w * h * 4 * len(bank['fonts']),
                              'fontBytes': bank['fontBytes']}
    if len(set(files)) != len(files):
        problems.append('duplicate font file names across banks')
    if args.check_project:
        spec = (root / 'project.yml').read_text()
        missing = [f for f in files if f not in spec]
        if missing:
            problems.append(f'project.yml does not declare {len(missing)} font files, e.g. {missing[:3]}')
    (out / 'UIAppFonts.txt').write_text('\n'.join(files) + '\n')
    (out / 'memory.json').write_text(json.dumps(memory, indent=2) + '\n')
    for line in problems:
        print(line)
    print(f"{len(catalog['banks'])} banks, {len(files)} fonts verified, posters in {assets}; "
          f"{'FAILED' if problems else 'ok'}")
    return 1 if problems else 0


if __name__ == '__main__':
    if len(sys.argv) == 1:
        legacy()
        sys.exit(0)
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--catalog', required=True)
    parser.add_argument('--fonts', default=str(root / 'build' / 'fonts'))
    parser.add_argument('--frames', default=str(root / 'build' / 'banks'))
    parser.add_argument('--out', default=str(root / 'build' / 'resources'))
    parser.add_argument('--check-project', action='store_true')
    sys.exit(multi(parser.parse_args()))
