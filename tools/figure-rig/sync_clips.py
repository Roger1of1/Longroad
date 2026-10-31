#!/usr/bin/env python3
"""Copy the parts lab's action clips into FigureRig's resources, Sources/FigureRig/Resources/<name>.json.

    python3 -I tools/figure-rig/sync_clips.py [--lab DIR]           # copy the clips
    python3 -I tools/figure-rig/sync_clips.py [--lab DIR] --check   # compare byte for byte, change nothing

DIR is the parts lab (default examples/character-parts-lab). The Swift player reads clip format versions 1 and 2 (rig v2,
30 October 2026), so the bundle follows the lab's own clips/, whichever version each file is. Every *.json there whose
format is longroad-clip is a clip (clips/FORMAT.md), copied byte for byte. The director's state table, clips/states.json
(format longroad-states), is copied too, as Resources/states.json (FigureStates.bundled; 31 October 2026, for the app's
DEBUG preview of the actions). Other JSON is skipped: the schema and the pose library (longroad-poses). The frozen
version 1 copies in tools/fixtures/clips-v1/ are not bundled; Tests/FigureRigTests reads them from the lab as a
back-compatibility check. FigureClipLibrary.bundled reads the copies through Bundle.module. A clip in the resources that
the source no longer has is removed (--check reports it), so the bundle cannot drift from it.

Standard library only, compatible with Python 3.9.
"""
import argparse
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_LAB = os.path.join(ROOT, 'examples', 'character-parts-lab')
OUT = os.path.join(ROOT, 'Sources', 'FigureRig', 'Resources')
SCHEMA = 'clip.schema.json'
FORMAT = 'longroad-clip'
STATES = 'states.json'
STATES_FORMAT = 'longroad-states'


def lab_clips(lab):
    """{file name: bytes} for the lab's clips; each must name itself after its file."""
    folder = os.path.join(lab, 'clips')
    if not os.path.isdir(folder):
        sys.exit('no clips/ in %s: pass --lab <the parts lab>' % lab)
    clips = {}
    for name in sorted(os.listdir(folder)):
        if not name.endswith('.json') or name == SCHEMA:
            continue
        data = open(os.path.join(folder, name), 'rb').read()
        clip = json.loads(data.decode('utf-8'))
        if not isinstance(clip, dict) or clip.get('format') != FORMAT:
            continue
        if clip.get('name') + '.json' != name:
            sys.exit('%s: not named after its clip' % name)
        clips[name] = data
    if not clips:
        sys.exit('no clips in %s' % folder)
    states = os.path.join(folder, STATES)
    if os.path.exists(states):
        data = open(states, 'rb').read()
        if json.loads(data.decode('utf-8')).get('format') != STATES_FORMAT:
            sys.exit('%s: not a %s table' % (STATES, STATES_FORMAT))
        clips[STATES] = data
    return clips


def bundled_clips():
    """{file name: bytes} for the clip files already in the resources (other JSON there is left alone)."""
    out = {}
    if not os.path.isdir(OUT):
        return out
    for name in sorted(os.listdir(OUT)):
        if not name.endswith('.json'):
            continue
        data = open(os.path.join(OUT, name), 'rb').read()
        try:
            is_clip = json.loads(data.decode('utf-8')).get('format') in (FORMAT, STATES_FORMAT)
        except ValueError:
            is_clip = False
        if is_clip:
            out[name] = data
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--lab', default=DEFAULT_LAB, help='the parts lab (default: %(default)s)')
    parser.add_argument('--check', action='store_true', help='compare with the resources instead of copying')
    args = parser.parse_args()
    want, have = lab_clips(args.lab), bundled_clips()
    stale = sorted(set(have) - set(want))
    changed = sorted(name for name in want if have.get(name) != want[name])
    where = os.path.relpath(OUT, ROOT)
    if args.check:
        if stale or changed:
            sys.exit('%s differs from the lab\'s clips (%s); run tools/figure-rig/sync_clips.py'
                     % (where, ', '.join(['changed or missing: ' + n for n in changed] + ['not in the lab: ' + n for n in stale])))
        print('%s matches the lab\'s %d clips%s' % (where, len(want) - (STATES in want), ' and state table' if STATES in want else ''))
        return
    os.makedirs(OUT, exist_ok=True)
    for name in changed:
        with open(os.path.join(OUT, name), 'wb') as f:
            f.write(want[name])
    for name in stale:
        os.remove(os.path.join(OUT, name))
    print('%s: %d clips%s (%d written, %d removed)' % (where, len(want) - (STATES in want), ' and state table' if STATES in want else '',
                                                     len(changed), len(stale)))


if __name__ == '__main__':
    main()
