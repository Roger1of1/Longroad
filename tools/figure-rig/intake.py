#!/usr/bin/env python3
"""Take a delivery of new animation into the app in one command (the figure-animation handoff, "Dropping in new animation").

    python3 -I tools/figure-rig/intake.py DELIVERY [--figure ID [--title T] [--age A]] [--replace] [--no-tests]   # take it in
    python3 -I tools/figure-rig/intake.py --check                                             # CI: everything regenerates as committed

DELIVERY is a folder holding any of:

    clips/<name>.json              clip files from the parts lab (format longroad-clip, version 1 to 5, `name` = file name)
    postures.json                  what postures play: {"figure": "young", "postures": {"reading": {"plays": "clips",
                                   "enter": "sit_down", "hold": "sit_idle", "exit": "stand_up", "still": {"clip": "sit_idle", "t": 1}}}}
                                   merged into examples/character-parts-lab/postures.json
    attachments/<part>@<name>.png  the illustrator's painted attachments for the first PSD's parts (`hand_near@open.png`), each in
                                   its part's box (or a box of its own under `attachments` in art/parts.json)
    *.psd, or art/ (layer PNGs)    the illustrator's layered art, layers named as docs/ui-artist/parts-v2-spec.md (sections 3-8)

What it does, in order, stopping at the first problem (nothing in the repository changes before the checks pass):
  1. validates the clips: the lab's checker (examples/character-parts-lab/tools/clip_check.js: the schema, the lab's own parser,
     every clip played to its end with the motion lints) over the lab's clips and the delivered ones together, and the format
     versions the app reads (1 to 5); a delivered clip that would replace a different clip of the same name needs --replace;
  2. validates the art: tools/extract_psd.py --check on a PSD or a layer folder; with --figure ID (a new figure or age version)
     it is registered in the lab with tools/character.py add; without, it is only checked (the first PSD in art/ stays the
     canonical figure); attachments must name a part of the first PSD;
  3. copies the clips into examples/character-parts-lab/clips/, the attachments into art/attachments/, merges postures.json;
  4. regenerates, deterministically: the bundled clips and the postures manifest (tools/figure-rig/sync_clips.py, which
     checks the manifest against the clips), the rig's art tables (tools/figure-rig/gen_art.py: FigureRigArt.swift, and every
     other registered body's figure-body-<id>.json with the shipping bodies' index), the app's part images and their table
     (tools/watercolor-art/build_figure_parts.py: FigurePartArt.swift, figure-parts.json and Resources/figure-part-*.png, and
     every other body's figure-part-<id>-<key>.png), and the Swift player's lab goldens (tools/figure-rig/export_clip_poses.js:
     every clip's stills, so the Swift player is held to the lab's on the new clips; and with --character on the TEST-ONLY
     bodies, the retargeting's);
  5. runs the lab's player, character and motion-tuning tests (node tools/test_player.js, tools/test_characters.js,
     tools/test_motion_tune.js) and the figure tests on
     Linux (tools/linux-check/run.sh --filter FigureRigTests; skipped with --no-tests);
  6. prints what changed (git status of the generated paths) and what still needs Roger's eyes.

--check changes nothing: the clips check, every generator's --check (the art's in the order it is made: the parts with their
joint lines softened, examples/character-parts-lab/tools/joint_lines.py; the stand-ins, make_standins.py; the app's images), the
goldens regenerated to a scratch file and compared with the committed ones, and the lab's player, character and motion-tuning
tests (test_motion_tune.js since 20 November 2026: it had been failing outside any routine check). Exits 1 on any
difference. Standard library only (joint_lines.py, make_standins.py and build_figure_parts.py need numpy and Pillow, the lab
tools Node); build-time only, never shipped. Without numpy and Pillow the art's checks are skipped with a note, unless
LONGROAD_REQUIRE_IMAGING=1 (CI, .github/workflows/figure-linux.yml): then a skip is a failure.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LAB = os.path.join(ROOT, 'examples', 'character-parts-lab')
CLIPS = os.path.join(LAB, 'clips')
POSTURES = os.path.join(LAB, 'postures.json')
ATTACHMENTS = os.path.join(LAB, 'art', 'attachments')
FIXTURE = os.path.join(ROOT, 'tools', 'figure-rig', 'fixtures', 'lab-clip-poses.json')
DIRECTOR = os.path.join(ROOT, 'tools', 'figure-rig', 'fixtures', 'lab-director.json')
CLIP_VERSION_MAX = 5
FIRST_PSD_PARTS = ('thigh_far', 'shin_far', 'shoe_far', 'uarm_far', 'farm_far', 'hand_far', 'torso', 'neck', 'scarf_tail', 'face',
                   'features', 'eye_hi', 'hair', 'scarf_collar', 'thigh_near', 'shin_near', 'shoe_near', 'uarm_near', 'farm_near',
                   'hand_near')
GENERATED = ['Sources/FigureRig/Resources', 'Sources/FigureRig/FigureRigArt.swift', 'Sources/SceneRendering/FigurePartArt.swift',
             'Sources/SceneRendering/Resources', 'tools/figure-rig/fixtures', 'examples/character-parts-lab/clips',
             'examples/character-parts-lab/postures.json', 'examples/character-parts-lab/art', 'examples/character-parts-lab/characters',
             'App/Debug/FigureBodies']


# The bodies the Swift player's retargeting is held to the lab on (Tests/FigureRigTests, CharacterGoldenTests): the TEST-ONLY
# bodies, the older man (who holds a cane) and the grown-up (whose long coat's skirt follows both legs), whose goldens
# tools/figure-rig/fixtures/lab-character-<id>.json are regenerated with the reference's.
GOLDEN_BODIES = ['test_elder', 'test_child', 'old', 'middle']


def run(args, what, cwd=ROOT, quiet=False):
    """Runs a step; exits with its output on failure."""
    print('- ' + what)
    done = subprocess.run(args, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if done.returncode != 0:
        sys.stdout.write(done.stdout)
        sys.exit('intake: %s failed (%s)' % (what, ' '.join(args)))
    if not quiet:
        lines = [l for l in done.stdout.splitlines() if l.strip()]
        for line in lines[-3:]:
            print('    ' + line)
    return done.stdout


def python(script, *args):
    return [sys.executable, '-I', os.path.join(ROOT, script), *args]


def has_imaging():
    return subprocess.run([sys.executable, '-I', '-c', 'import numpy, PIL.Image'], capture_output=True).returncode == 0


def skip_without_imaging(what, note=''):
    """A step that needs numpy and Pillow, on a python3 without them: a note, or with LONGROAD_REQUIRE_IMAGING=1 a failure."""
    if os.environ.get('LONGROAD_REQUIRE_IMAGING') == '1':
        sys.exit('intake: %s needs numpy and Pillow, which this python3 lacks (LONGROAD_REQUIRE_IMAGING=1: a skipped check '
                 'fails)' % what)
    print('- %s skipped: this python3 has no numpy and Pillow%s' % (what, note))


def read_json(path):
    with open(path, 'rb') as f:
        return json.loads(f.read().decode('utf-8'))


def delivered_clips(delivery):
    folder = os.path.join(delivery, 'clips')
    if not os.path.isdir(folder):
        return {}
    out = {}
    for name in sorted(os.listdir(folder)):
        if not name.endswith('.json'):
            continue
        path = os.path.join(folder, name)
        clip = read_json(path)
        if not isinstance(clip, dict) or clip.get('format') != 'longroad-clip':
            sys.exit('intake: clips/%s is not a clip file (format longroad-clip)' % name)
        if clip.get('name') + '.json' != name:
            sys.exit('intake: clips/%s: its name is "%s"; a clip file is named after its clip' % (name, clip.get('name')))
        version = clip.get('version')
        if not isinstance(version, (int, float)) or not 1 <= version < CLIP_VERSION_MAX + 1:
            sys.exit('intake: clips/%s: format version %s; the app reads versions 1 to %d' % (name, version, CLIP_VERSION_MAX))
        out[name] = path
    return out


def check_clips(clips, replace):
    """The lab's checker over the lab's clips with the delivered ones in their place."""
    for name, path in clips.items():
        target = os.path.join(CLIPS, name)
        if os.path.exists(target) and not replace and open(target, 'rb').read() != open(path, 'rb').read():
            sys.exit('intake: clips/%s differs from the lab\'s clip of that name; pass --replace to replace it' % name)
    with tempfile.TemporaryDirectory() as scratch:
        lab_files = [os.path.join(CLIPS, f) for f in sorted(os.listdir(CLIPS))
                     if f.endswith('.json') and f not in ('clip.schema.json', 'states.json', 'poses.json') and f not in clips]
        for name, path in clips.items():
            shutil.copy(path, os.path.join(scratch, name))
        files = lab_files + [os.path.join(scratch, n) for n in clips]
        run(['node', 'tools/clip_check.js', '--quiet', *files], 'clips: the lab\'s checker (schema, parser, played to the end, lints)', cwd=LAB)


def merge_postures(delivery):
    """The manifest with the delivery's postures merged in, or None when the delivery has none."""
    path = os.path.join(delivery, 'postures.json')
    if not os.path.exists(path):
        return None
    update = read_json(path)
    manifest = read_json(POSTURES)
    figure = update.get('figure', manifest['figure'])
    if figure not in manifest['figures']:
        sys.exit('intake: postures.json names the figure "%s", which the manifest does not have (add it with --figure)' % figure)
    manifest['figures'][figure]['postures'].update(update.get('postures', {}))
    return manifest


def check_art(delivery, figure):
    psds = sorted(os.path.join(delivery, f) for f in os.listdir(delivery) if f.lower().endswith('.psd'))
    layers = os.path.join(delivery, 'art')
    sources = psds or ([layers] if os.path.isdir(layers) else [])
    attachments = os.path.join(delivery, 'attachments')
    pictures = sorted(f for f in os.listdir(attachments) if f.endswith('.png')) if os.path.isdir(attachments) else []
    for name in pictures:
        part = name.split('@')[0]
        if '@' not in name or part not in FIRST_PSD_PARTS:
            sys.exit('intake: attachments/%s: name it <part>@<attachment>.png with a part of the first PSD (%s)' % (name, ', '.join(FIRST_PSD_PARTS)))
    if sources and figure is None:
        run(python('examples/character-parts-lab/tools/extract_psd.py', *sources, '--check'), 'art: the layered art against the spec (extract_psd.py --check)')
    return sources, pictures


def regenerate():
    run(python('tools/figure-rig/sync_clips.py'), 'the bundled clips and postures manifest (sync_clips.py)')
    run(python('tools/figure-rig/gen_art.py'), 'the rig\'s art table (gen_art.py)')
    if has_imaging():
        run(python('tools/watercolor-art/build_figure_parts.py'), 'the app\'s part images and table (build_figure_parts.py)')
    else:
        skip_without_imaging('build_figure_parts.py', ' (run it with them before committing)')
    run(['node', 'tools/figure-rig/export_clip_poses.js'], 'the Swift player\'s lab goldens (export_clip_poses.js)')
    for body in GOLDEN_BODIES:
        run(['node', 'tools/figure-rig/export_clip_poses.js', '--character', body],
            'the lab goldens on the body %s (export_clip_poses.js --character)' % body)


def tests(skip):
    run(['node', 'tools/test_player.js'], 'the lab\'s player tests (test_player.js)', cwd=LAB)
    run(['node', 'tools/test_characters.js'], 'the lab\'s character tests (test_characters.js)', cwd=LAB)
    run(['node', 'tools/test_motion_tune.js'], 'the clip edits by intent and their key grid (test_motion_tune.js)', cwd=LAB)
    if skip:
        print('- the figure tests skipped (--no-tests): run tools/linux-check/run.sh --filter FigureRigTests')
        return
    run([os.path.join(ROOT, 'tools', 'linux-check', 'run.sh'), '--filter', 'FigureRigTests'], 'the figure tests (linux-check, FigureRigTests)')


def changed():
    done = subprocess.run(['git', 'status', '--short', '--', *GENERATED], cwd=ROOT, capture_output=True, text=True)
    lines = done.stdout.splitlines()
    print('\nChanged (%d):' % len(lines))
    for line in lines:
        print('  ' + line)
    return lines


def check():
    """CI: nothing changes; every generator agrees with what is committed."""
    run(['node', 'tools/clip_check.js', '--quiet'], 'clips: the lab\'s checker', cwd=LAB)
    run(python('tools/figure-rig/sync_clips.py', '--check'), 'the bundled clips and postures manifest (sync_clips.py --check)')
    run(python('tools/figure-rig/gen_art.py', '--check'), 'the rig\'s art table (gen_art.py --check)')
    if has_imaging():
        # The parts' art in the order it is made (9 November 2026): her parts with the joint lines softened, the stand-ins
        # derived from them, the app's images from both.
        run(python('examples/character-parts-lab/tools/joint_lines.py', '--check'), 'the parts with the joint lines softened (joint_lines.py --check)')
        run(python('examples/character-parts-lab/tools/make_standins.py', '--check'), 'the rig v2 stand-ins (make_standins.py --check)')
        run(python('tools/watercolor-art/build_figure_parts.py', '--check'), 'the app\'s part images and table (build_figure_parts.py --check)')
    else:
        skip_without_imaging('joint_lines.py, make_standins.py and build_figure_parts.py --check')
    with tempfile.TemporaryDirectory() as scratch:
        out, director = os.path.join(scratch, 'clips.json'), os.path.join(scratch, 'director.json')
        run(['node', 'tools/figure-rig/export_clip_poses.js', '--out', out, '--director', director], 'the lab goldens, regenerated to a scratch file')
        made = [(out, FIXTURE), (director, DIRECTOR)]
        for body in GOLDEN_BODIES:
            body_out = os.path.join(scratch, 'body-%s.json' % body)
            run(['node', 'tools/figure-rig/export_clip_poses.js', '--character', body, '--out', body_out],
                'the lab goldens on %s, regenerated to a scratch file' % body)
            made.append((body_out, os.path.join(ROOT, 'tools', 'figure-rig', 'fixtures', 'lab-character-%s.json' % body)))
        for made, committed in made:
            if read_json(made) != read_json(committed):
                sys.exit('intake --check: %s differs from what export_clip_poses.js writes now; run tools/figure-rig/intake.py'
                         % os.path.relpath(committed, ROOT))
        print('    the goldens match')
    run(['node', 'tools/test_player.js'], 'the lab\'s player tests (test_player.js)', cwd=LAB)
    run(['node', 'tools/test_characters.js'], 'the lab\'s character tests (test_characters.js)', cwd=LAB)
    run(['node', 'tools/test_motion_tune.js'], 'the clip edits by intent and their key grid (test_motion_tune.js)', cwd=LAB)
    print('intake --check: everything regenerates as committed')


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('delivery', nargs='?', help='the delivery folder')
    parser.add_argument('--figure', help='register the delivered art as this new figure (tools/character.py add)')
    parser.add_argument('--title', help='the new figure\'s title (with --figure)')
    parser.add_argument('--age', help='the new figure\'s age (with --figure): child, young, middle or old; picks its walk')
    parser.add_argument('--replace', action='store_true', help='let delivered clips replace lab clips of the same name')
    parser.add_argument('--no-tests', action='store_true', help='skip the Linux figure tests')
    parser.add_argument('--check', action='store_true', help='CI: change nothing, check that everything regenerates as committed')
    args = parser.parse_args()
    if args.check:
        check()
        return
    if not args.delivery or not os.path.isdir(args.delivery):
        parser.error('give the delivery folder (or --check)')
    delivery = os.path.abspath(args.delivery)
    print('Validating %s' % delivery)
    clips = delivered_clips(delivery)
    if clips:
        check_clips(clips, args.replace)
    sources, pictures = check_art(delivery, args.figure)
    manifest = merge_postures(delivery)
    if not clips and not sources and not pictures and manifest is None:
        sys.exit('intake: the delivery holds no clips/, postures.json, attachments/, PSD or art/')
    print('Taking it in')
    for name, path in clips.items():
        shutil.copy(path, os.path.join(CLIPS, name))
    if pictures:
        os.makedirs(ATTACHMENTS, exist_ok=True)
        for name in pictures:
            shutil.copy(os.path.join(delivery, 'attachments', name), os.path.join(ATTACHMENTS, name))
    if sources and args.figure:
        extra = (['--title', args.title] if args.title else []) + (['--age', args.age] if args.age else [])
        run(python('examples/character-parts-lab/tools/character.py', 'add', *sources, '--name', args.figure, *extra),
            'art: the new figure %s (character.py add)' % args.figure)
        lab = read_json(POSTURES)
        lab['figures'].setdefault(args.figure, {'title': args.title or args.figure, 'art': args.figure, 'postures': {}})
        manifest = manifest or lab
        if args.figure not in manifest['figures']:
            manifest['figures'][args.figure] = lab['figures'][args.figure]
    if manifest is not None:
        with open(POSTURES, 'w', encoding='utf-8') as f:
            f.write(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n')
    regenerate()
    tests(args.no_tests)
    changed()
    print('\nFor Roger\'s eyes: the new motion in the lab (node tools/motion.js compare <clip>, GIFs in the side panel) and in the app '
          '(the DEBUG preview: -DVFigureClip <clip>, or the posture on Home after the Mac round); a postures change alters what '
          'Release draws, so it ships only with his OK.')
    if args.figure:
        print('Note: figure "%s" is registered in the lab and the manifest; the app draws it once FigureRig carries per-figure art '
              'tables (the handoff\'s backlog). Until then the app keeps drawing the first PSD.' % args.figure)


if __name__ == '__main__':
    main()
