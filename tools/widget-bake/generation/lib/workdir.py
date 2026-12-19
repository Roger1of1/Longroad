"""Where a generation run keeps its files, where the repository is, and the shared command-line conventions.

Every script under tools/widget-bake/generation/ takes `--work DIR` (or the environment variable LONGROAD_GEN_WORK): the
folder, outside the repository, that holds one run's lane folders. Inside it each lane has its own folder, named as in the
November 2026 scratch layout so that run can be re-checked:

    DIR/bake/     the stills lane (17 November 2026): replicate/run.py, img.py; prep/, out/, matte/
    DIR/loops/    the first loops lane (walk, stand)
    DIR/loops2/   the second loops lane (standYawn, seated, seatedYawn, knees)
    DIR/seq/      the sequences lane (walkStopStretch, tiredYawn, seatedStretch)

`--lane NAME` overrides the lane folder's name (a second outfit's run can use DIR/loops-green/, say).
`--outfit FILE` (or LONGROAD_GEN_OUTFIT) picks the outfit configuration (default: outfits/child-yellow-coat.json).

Exit codes, the same in every script: 0 done; 1 a check failed or the data is not what the step needs (the message says
what); 2 wrong usage (a missing argument, no --work). A paid step that stops part-way also exits 1 and says which
prediction to look at.
"""
import os
import sys

GEN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))      # tools/widget-bake/generation
REPO = os.path.dirname(os.path.dirname(os.path.dirname(GEN)))          # the repository's root
DRAWN = os.path.join(REPO, 'Widget', 'DrawnFigure')                   # the shipped stills and their table
ART = os.path.join(REPO, 'examples', 'character-parts-lab', 'art')    # the illustrator's original parts
LANES = {'stills': 'bake', 'loops': 'loops', 'loops2': 'loops2', 'sequences': 'seq', 'ages': 'ages'}

EXIT_OK, EXIT_FAILED, EXIT_USAGE = 0, 1, 2

_state = {}


def _take(flag, env=None):
    """Remove `flag VALUE` or `flag=VALUE` from sys.argv and return VALUE (else the environment's, else None)."""
    argv = sys.argv
    for i, arg in enumerate(argv[1:], start=1):
        if arg == flag:
            if i + 1 >= len(argv):
                usage_error(f'{flag} needs a value')
            value = argv[i + 1]
            del argv[i:i + 2]
            return value
        if arg.startswith(flag + '='):
            del argv[i]
            return arg.split('=', 1)[1]
    return os.environ.get(env) if env else None


def usage_error(message):
    print(f'{os.path.basename(sys.argv[0])}: {message}', file=sys.stderr)
    print('(every generation script takes --work DIR; see tools/widget-bake/generation/README.md)', file=sys.stderr)
    raise SystemExit(EXIT_USAGE)


def fail(message):
    """A check failed or an input is missing: say so and exit 1."""
    print(f'{os.path.basename(sys.argv[0])}: {message}', file=sys.stderr)
    raise SystemExit(EXIT_FAILED)


def init(lane):
    """Read --work, --lane and --outfit from sys.argv (removing them, so the script's own parser sees the rest) and return
    the lane's folder. `lane` is the key in LANES ('stills', 'loops', 'loops2', 'sequences'); None for the shared steps in
    lib/, which then need --lane NAME."""
    if 'root' not in _state:
        wants_help = any(a in ('-h', '--help') for a in sys.argv[1:])
        root = _take('--work', 'LONGROAD_GEN_WORK')
        name = _take('--lane')
        _state['outfit'] = _take('--outfit', 'LONGROAD_GEN_OUTFIT')
        if root is None:
            if wants_help:
                root = os.path.join(os.getcwd(), '<work>')   # let --help print without a work folder
            else:
                usage_error('no work folder: pass --work DIR (or set LONGROAD_GEN_WORK), a folder outside the repository')
        root = os.path.abspath(root)
        if not wants_help and (root == REPO or root.startswith(REPO + os.sep)):
            usage_error(f'--work {root} is inside the repository; generated clips, inputs and the API never belong there')
        _state['root'] = root
        _state['lane_name'] = name
    name = _state['lane_name'] or (LANES[lane] if lane else None)
    if name is None:
        if any(a in ('-h', '--help') for a in sys.argv[1:]):
            name = '<lane>'
        else:
            usage_error('this shared step needs --lane NAME: the lane folder in the work folder (bake, loops, loops2, seq)')
    return os.path.join(_state['root'], name)


def root():
    return _state['root']


def lane_dir(lane):
    """Another lane's folder in the same work folder (the sequences lane reads the loops lane's walk, for example)."""
    return os.path.join(_state['root'], LANES[lane])


def outfit_path():
    return _state.get('outfit')


def need(path, what):
    """Exit 1 with a clear message when an input the step needs is missing."""
    if not os.path.exists(path):
        fail(f'{what} is missing: {path}')
    return path


def positional(doc, n_min, n_max=None):
    """For the small scripts without argparse: print the docstring and exit 2 on -h, --help or a wrong argument count;
    return the arguments."""
    args = sys.argv[1:]
    if any(a in ('-h', '--help') for a in args):
        print((doc or '').strip())
        print('\nOptions every script takes: --work DIR, --lane NAME, --outfit FILE. Exit codes: 0 done, 1 check failed or '
              'input missing, 2 usage.')
        raise SystemExit(EXIT_OK)
    if len(args) < n_min or (n_max is not None and len(args) > n_max):
        print((doc or '').strip(), file=sys.stderr)
        raise SystemExit(EXIT_USAGE)
    return args


EPILOG = ('Options every generation script takes: --work DIR (or LONGROAD_GEN_WORK; outside the repository), --lane NAME, '
          '--outfit FILE. Exit codes: 0 done, 1 a check failed or an input is missing, 2 usage.')
