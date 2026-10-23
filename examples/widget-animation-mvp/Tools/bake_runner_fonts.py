#!/usr/bin/env python3
"""Bake one-second, 30-pose loops into picture fonts for the public timer-font widget experiment.

The 60 timer lanes span two seconds. The 30 image fonts of a bank repeat once per second.
Every seconds-pair selects the same glyph, so each picture is stored only once.
Font-building helpers are adapted from Custom-Widgets (see Licenses).

Without arguments this keeps the original behaviour: Resources/Frames/runner-NN.png ->
Resources/Fonts/Longroad2DRunN-Regular.ttf plus the shared LongroadBlink shutter font.

With --banks it bakes every non-legacy bank of a manifest (Tools/banks.json) from frames exported by
`export_frames.mjs --banks`:

    python3 Tools/bake_runner_fonts.py --banks Tools/banks.json \
        --frames build/banks --out build/fonts --catalog build/scene-catalog.json

Each bank gets its own font family per frame (fontPrefix + index, PostScript name
'<family>-Regular'); names are checked for uniqueness across banks and for PostScript validity.
The catalog lists every bank's font names, byte sizes and poster frame for configure_resources.py
and for the Swift adapter sketch.
"""
import argparse
import json
import re
import sys
from pathlib import Path

from PIL import Image

from font_builder import build_font, svg_document, ligature_feature, square_glyph, BASE_GLYPHS

ROOT = Path(__file__).resolve().parents[1]
JPEG_QUALITY = 88
BLINK_FAMILY = 'LongroadBlink'
PS_NAME = re.compile(r'^[A-Za-z0-9-]{1,63}$')


def bake_picture_font(image_path, family, out_dir):
    image = Image.open(image_path).convert('RGB')
    return build_font(family, ['picture'], {}, ligature_feature(lambda _: 'picture'),
                      [('picture', svg_document(image, len(BASE_GLYPHS), JPEG_QUALITY))],
                      out_dir / f'{family}-Regular.ttf')


def bake_blink_font(out_dir):
    return build_font(BLINK_FAMILY, ['empty', 'full'], {'full': square_glyph()},
                      ligature_feature(lambda s: 'full' if s % 2 == 0 else 'empty'),
                      [], out_dir / f'{BLINK_FAMILY}-Regular.ttf')


def legacy():
    out = ROOT / 'Resources' / 'Fonts'
    out.mkdir(parents=True, exist_ok=True)
    total = 0
    for i in range(30):
        total += bake_picture_font(ROOT / 'Resources' / 'Frames' / f'runner-{i:02d}.png', f'Longroad2DRun{i}', out)
    total += bake_blink_font(out)
    print(f'31 fonts, {total:,} bytes. 60 timer lanes / 2 seconds = 30 target FPS.')


def check_names(manifest):
    seen = {}
    problems = []
    for bank in manifest['banks']:
        for i in range(manifest['framesPerLoop']):
            ps = f"{bank['fontPrefix']}{i}-Regular"
            if not PS_NAME.match(ps):
                problems.append(f'{bank["id"]}: invalid PostScript name {ps}')
            if ps in seen:
                problems.append(f'{bank["id"]}: {ps} already used by {seen[ps]}')
            seen[ps] = bank['id']
    if f'{BLINK_FAMILY}-Regular' in seen:
        problems.append('a bank collides with the shared blink font')
    # The adapter picks a bank by scene key; two selectable banks with one key would leave the choice to
    # catalog order. Legacy banks are size references the adapter never selects, so they may share a key.
    ids, keys = set(), {}
    for bank in manifest['banks']:
        if bank['id'] in ids:
            problems.append(f"duplicate bank id {bank['id']}")
        ids.add(bank['id'])
        if bank.get('legacy'):
            continue
        # The catalog copies these axes, but the rig draws only the level body, no cane and one fixed pose;
        # a bank declaring anything else would be served for a person or spirit it does not show.
        if bank.get('bodyTier', 2) != 2 or bank.get('cane', False) or bank.get('spirit') is not None:
            problems.append(f"{bank['id']}: slope-rig.js has no body, cane or spirit input; "
                            'only the level body without cane and spirit can be baked')
        key = (bank['gait'], bank['slopeDegrees'], bank['sky'], bank.get('bodyTier', 2), bool(bank.get('cane', False)),
               bank.get('spirit'))
        if key in keys:
            problems.append(f"{bank['id']}: scene key {key} already used by {keys[key]}")
        keys[key] = bank['id']
    return problems


def banks(args):
    manifest = json.loads(Path(args.banks).read_text())
    problems = check_names(manifest)
    if problems:
        print('\n'.join(problems))
        return 1
    frames_root, out = Path(args.frames), Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    frames = manifest['framesPerLoop']
    catalog = {'framesPerLoop': frames, 'canvas': manifest['canvas'], 'blinkFont': f'{BLINK_FAMILY}-Regular',
               'blinkBytes': bake_blink_font(out), 'banks': []}
    only = set(args.only.split(',')) if args.only else None
    for bank in manifest['banks']:
        if only and bank['id'] not in only:
            continue
        entry = {k: bank[k] for k in ('id', 'gait', 'slopeDegrees', 'sky', 'fontPrefix')}
        # Optional scene axes (absent in the prototype: level body, no cane, the rig's fixed pose).
        entry.update({k: bank[k] for k in ('bodyTier', 'cane', 'spirit') if k in bank})
        entry['legacy'] = bool(bank.get('legacy'))
        entry['fonts'] = [f"{bank['fontPrefix']}{i}-Regular" for i in range(frames)]
        entry['poster'] = f"{bank['id']}/frame-00.png"
        if entry['legacy']:
            # The installed bank is already baked in Resources/Fonts; measure it instead of rebuilding.
            sizes = [(ROOT / 'Resources' / 'Fonts' / f'{name}.ttf').stat().st_size for name in entry['fonts']]
        else:
            sizes = [bake_picture_font(frames_root / bank['id'] / f'frame-{i:02d}.png',
                                       f"{bank['fontPrefix']}{i}", out) for i in range(frames)]
        entry['fontBytes'] = sum(sizes)
        catalog['banks'].append(entry)
        print(f"{bank['id']}: {frames} fonts, {entry['fontBytes']:,} bytes")
    total = sum(b['fontBytes'] for b in catalog['banks']) + catalog['blinkBytes']
    catalog['totalFontBytes'] = total
    print(f"{len(catalog['banks'])} banks + shared blink font: {total:,} bytes")
    if args.catalog:
        Path(args.catalog).parent.mkdir(parents=True, exist_ok=True)
        Path(args.catalog).write_text(json.dumps(catalog, indent=2) + '\n')
    return 0


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--banks', help='bank manifest (Tools/banks.json); omit for the original single bank')
    parser.add_argument('--frames', default=str(ROOT / 'build' / 'banks'), help='frames exported per bank id')
    parser.add_argument('--out', default=str(ROOT / 'build' / 'fonts'), help='output directory for the fonts')
    parser.add_argument('--catalog', help='write the scene catalog JSON here')
    parser.add_argument('--only', help='comma-separated bank ids')
    parsed = parser.parse_args()
    if parsed.banks:
        sys.exit(banks(parsed))
    legacy()
