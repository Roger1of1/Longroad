#!/usr/bin/env python3
"""Bake a one-second, 30-pose loop for the public timer-font widget experiment.

The 60 timer lanes span two seconds. The 30 image fonts repeat once per second.
Every seconds-pair selects the same glyph, so each picture is stored only once.
Font-building helpers are adapted from Custom-Widgets (see Licenses).
"""
from pathlib import Path
from PIL import Image
from font_builder import build_font, svg_document, ligature_feature, square_glyph, BASE_GLYPHS

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'Resources' / 'Fonts'
OUT.mkdir(parents=True, exist_ok=True)
total = 0
for i in range(30):
    image = Image.open(ROOT / 'Resources' / 'Frames' / f'runner-{i:02d}.png').convert('RGB')
    family = f'Longroad2DRun{i}'
    total += build_font(family, ['picture'], {}, ligature_feature(lambda _: 'picture'),
                        [('picture', svg_document(image, len(BASE_GLYPHS), 88))],
                        OUT / f'{family}-Regular.ttf')
total += build_font('LongroadBlink', ['empty', 'full'], {'full': square_glyph()},
                    ligature_feature(lambda s: 'full' if s % 2 == 0 else 'empty'),
                    [], OUT / 'LongroadBlink-Regular.ttf')
print(f'31 fonts, {total:,} bytes. 60 timer lanes / 2 seconds = 30 target FPS.')
