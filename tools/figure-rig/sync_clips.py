#!/usr/bin/env python3
"""Copy the parts lab's action clips into FigureRig's resources, Sources/FigureRig/Resources/<name>.json.

    python3 -I tools/figure-rig/sync_clips.py [--lab DIR]           # copy the clips
    python3 -I tools/figure-rig/sync_clips.py [--lab DIR] --check   # compare byte for byte, change nothing

DIR is the parts lab (default examples/character-parts-lab). The Swift player reads clip format versions 1 to 5
(FigureClip.version; version 5, deform, since 3 November 2026), so the bundle follows the lab's own clips/, whichever version
each file is; a clip of a later version is refused here, before the app's reader would skip it. Every *.json there whose
format is longroad-clip is a clip (clips/FORMAT.md), copied byte for byte. The director's state table, clips/states.json
(format longroad-states), is copied too, as Resources/states.json (FigureStates.bundled; 31 October 2026, for the app's
DEBUG preview of the actions); and the postures manifest, DIR/postures.json (format longroad-postures, FigurePostures.bundled:
what each of the scene's postures plays), as Resources/postures.json, after checking it against the clips: every clip it
names exists, a posture's hold loops, and its keys are the format's. Other JSON is skipped: the schema and the pose library
(longroad-poses). The frozen version 1 copies in tools/fixtures/clips-v1/ are not bundled; Tests/FigureRigTests reads them
from the lab as a back-compatibility check. FigureClipLibrary.bundled reads the copies through Bundle.module. A clip in the
resources that the source no longer has is removed (--check reports it), so the bundle cannot drift from it.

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
POSTURES = 'postures.json'
POSTURES_FORMAT = 'longroad-postures'
# The newest clip format version FigureClip reads (Sources/FigureRig/FigureClip.swift, `version`).
CLIP_VERSION_MAX = 5
# The scene's postures (SceneEngine's Posture) and what each may play (FigurePostures).
POSTURE_NAMES = ('walking', 'standing', 'running', 'reading', 'resting')
# The postures that may play the walk (FigurePostures.walkingPostures): walking, and running where a manifest asks for the walk
# instead of the run (the bundled manifest runs).
WALKING_POSTURES = ('walking', 'running')
DRAWABLE_ART = 'first_psd'


def is_name(s):
    return isinstance(s, str) and len(s) > 0 and 'a' <= s[0] <= 'z' and all(c.isdigit() or c == '_' or 'a' <= c <= 'z' for c in s)


def posture_problems(manifest, clips):
    """The postures manifest's problems (FigurePostures' checks), with its clips looked up in `clips` ({name: clip})."""
    problems = []

    def known(o, keys, at):
        problems.extend('%s: unknown key "%s"' % (at, k) for k in sorted(o) if k not in keys)

    if not isinstance(manifest, dict):
        return ['not an object']
    known(manifest, ('$schema', 'format', 'version', 'note', 'figure', 'figures'), 'manifest')
    if manifest.get('format') != POSTURES_FORMAT:
        problems.append('format must be "%s"' % POSTURES_FORMAT)
    if manifest.get('version') != 1:
        problems.append('version must be 1')
    figures = manifest.get('figures') if isinstance(manifest.get('figures'), dict) else {}
    if manifest.get('figure') not in figures:
        problems.append('figure: the figure drawn, one of figures')
    for fid, figure in sorted(figures.items()):
        at = 'figures.' + fid
        if not is_name(fid) or not isinstance(figure, dict):
            problems.append('%s: a lower_snake_case name and an object' % at)
            continue
        known(figure, ('title', 'note', 'art', 'postures'), at)
        if not is_name(figure.get('art')):
            problems.append('%s.art: the art set (%s for the first PSD)' % (at, DRAWABLE_ART))
        for name, plan in sorted((figure.get('postures') or {}).items()):
            where = '%s.postures.%s' % (at, name)
            if name not in POSTURE_NAMES:
                problems.append('%s: not a posture of the scene (%s)' % (where, ', '.join(POSTURE_NAMES)))
                continue
            plays = plan.get('plays') if isinstance(plan, dict) else None
            if plays == 'walk':
                known(plan, ('plays', 'note'), where)
                if name not in WALKING_POSTURES:
                    problems.append('%s: only walking and running play the walk' % where)
            elif plays == 'run':
                known(plan, ('plays', 'note'), where)
                if name != 'running':
                    problems.append('%s: only running plays the run' % where)
            elif plays == 'drawn':
                known(plan, ('plays', 'note'), where)
            elif plays == 'clips':
                known(plan, ('plays', 'note', 'enter', 'hold', 'exit', 'still'), where)
                still = plan.get('still')
                if still is not None:
                    if not isinstance(still, dict) or not is_name(still.get('clip')) or not isinstance(still.get('t'), (int, float)) or still['t'] < 0:
                        problems.append('%s.still: { clip, t >= 0 }' % where)
                    else:
                        known(still, ('clip', 't'), where + '.still')
                if plan.get('hold') is None:
                    problems.append('%s.hold: the loop held in the posture' % where)
                for key in ('enter', 'hold', 'exit'):
                    if plan.get(key) is None:
                        continue
                    if plan[key] not in clips:
                        problems.append('%s.%s: no clip "%s" in clips/' % (where, key, plan[key]))
                if plan.get('hold') in clips and not clips[plan['hold']].get('loop'):
                    problems.append('%s.hold: "%s" has no loop to hold' % (where, plan['hold']))
                if isinstance(still, dict) and is_name(still.get('clip')) and still['clip'] not in clips:
                    problems.append('%s.still: no clip "%s" in clips/' % (where, still['clip']))
            else:
                problems.append('%s.plays: walk, run, drawn or clips' % where)
    return problems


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
        if not isinstance(clip.get('version'), (int, float)) or not 1 <= clip['version'] < CLIP_VERSION_MAX + 1:
            sys.exit('%s: format version %s; the app\'s reader reads versions 1 to %d' % (name, clip.get('version'), CLIP_VERSION_MAX))
        clips[name] = data
    if not clips:
        sys.exit('no clips in %s' % folder)
    states = os.path.join(folder, STATES)
    if os.path.exists(states):
        data = open(states, 'rb').read()
        if json.loads(data.decode('utf-8')).get('format') != STATES_FORMAT:
            sys.exit('%s: not a %s table' % (STATES, STATES_FORMAT))
        clips[STATES] = data
    postures = os.path.join(lab, POSTURES)
    if os.path.exists(postures):
        data = open(postures, 'rb').read()
        known = {json.loads(v.decode('utf-8'))['name']: json.loads(v.decode('utf-8')) for k, v in clips.items() if k != STATES}
        problems = posture_problems(json.loads(data.decode('utf-8')), known)
        if problems:
            sys.exit('%s: %s' % (POSTURES, '; '.join(problems)))
        clips[POSTURES] = data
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
            is_clip = json.loads(data.decode('utf-8')).get('format') in (FORMAT, STATES_FORMAT, POSTURES_FORMAT)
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
        print('%s matches the lab\'s %d clips%s' % (where, count(want), extras(want)))
        return
    os.makedirs(OUT, exist_ok=True)
    for name in changed:
        with open(os.path.join(OUT, name), 'wb') as f:
            f.write(want[name])
    for name in stale:
        os.remove(os.path.join(OUT, name))
    print('%s: %d clips%s (%d written, %d removed)' % (where, count(want), extras(want), len(changed), len(stale)))
    for name in changed:
        print('  written: ' + name)
    for name in stale:
        print('  removed: ' + name)


def count(files):
    return len([n for n in files if n not in (STATES, POSTURES)])


def extras(files):
    named = [label for key, label in ((STATES, 'state table'), (POSTURES, 'postures manifest')) if key in files]
    return (' and ' + ' and '.join(named)) if named else ''


if __name__ == '__main__':
    main()
