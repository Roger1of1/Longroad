#!/usr/bin/env python3
"""Create asset metadata. project.yml declares the bundled fonts for both targets."""
from pathlib import Path
import json
from PIL import Image

root = Path(__file__).resolve().parents[1]
assets = root / 'Resources' / 'Assets.xcassets'
poster = assets / 'RunnerPoster.imageset'
icon = assets / 'AppIcon.appiconset'
poster.mkdir(parents=True, exist_ok=True)
icon.mkdir(parents=True, exist_ok=True)
metadata = {'info': {'author': 'xcode', 'version': 1}}
(assets / 'Contents.json').write_text(json.dumps(metadata, indent=2))
image = Image.open(root / 'Resources' / 'Frames' / 'runner-00.png')
image.save(poster / 'RunnerPoster.png')
(poster / 'Contents.json').write_text(json.dumps({**metadata, 'images': [{'filename': 'RunnerPoster.png', 'idiom': 'universal'}]}, indent=2))
image.resize((1024, 1024), Image.Resampling.LANCZOS).convert('RGB').save(icon / 'AppIcon.png')
(icon / 'Contents.json').write_text(json.dumps({**metadata, 'images': [{'filename': 'AppIcon.png', 'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'}]}, indent=2))
fonts = sorted(p.name for p in (root / 'Resources' / 'Fonts').glob('*.ttf'))
spec = (root / 'project.yml').read_text()
assert len(fonts) == 31 and all(name in spec for name in fonts)
print(f'Assets created; {len(fonts)} font declarations verified in project.yml.')
