#!/usr/bin/env python3
"""Catch slow type-checks on Linux before a Mac round (12 November 2026).

The Mac round on 78226561 stopped at its compile step: Xcode 26.3's type checker gave "the compiler is unable to type-check
this expression in reasonable time" on one chained expression in Tests/FigureRigTests/HomeLivelyTests.swift, which the Linux
compiler accepted after 10.7 s. The Mac's checker is the slower one here, so this guard compiles with the frontend's timing
warnings and fails on any expression or function body whose type-check takes longer on Linux than a limit set well below
that:

    -Xfrontend -warn-long-expression-type-checking=<EXPRESSION_MS>
    -Xfrontend -warn-long-function-bodies=<FUNCTION_MS>

The limits are measured in the frontend's process (CPU) time, so a busy machine moves them less than wall-clock time would. A
reported line is fixed as CLAUDE.md says: break the expression into explicitly typed steps (a `let x: T = ...` per step, a loop
for a chained map/reduce), changing no behaviour.

    python3 -I tools/linux-check/typecheck-time.py flags
        print the two swiftc flags (tools/linux-check/app-typecheck/env.sh adds them to its full-body type-checks)
    python3 -I tools/linux-check/typecheck-time.py package [CHECK] [--module NAME] [--expression-ms N] [--function-ms N]
        type-check every Swift module of the Linux package that tools/linux-check/run.sh built in CHECK (its checkout,
        default $LINUX_CHECK_DIR or /tmp/longroad-linux-check) again, from scratch and without code generation, with the
        timing warnings: run.sh does this after its build (about 1.5 minutes on 4 cores). The commands are SwiftPM's own
        (CHECK/.build/debug.yaml) with `-typecheck` in place of the outputs, so every file is checked on every run, not only
        the files an incremental build recompiles. Logs in CHECK/typecheck-time/. Exit 1 on any offender.
    python3 -I tools/linux-check/typecheck-time.py report [--root DIR] [--label TEXT] LOG...
        list the timing warnings in swiftc logs (app-typecheck/run-all.sh, over $OUT/logs/); exit 1 on any.
    python3 -I tools/linux-check/typecheck-time.py selftest
        a one-line file at a 1 ms limit must be reported: the flags are accepted and the warning's wording still parses.
        `package` and `report` run it first, so a toolchain whose wording changed cannot pass silently.

`package` and `report` print each offender as `path:line:column  <time> ms (limit <ms>)  <what>`, the path relative to the
repository (an `#expect` expansion as the macro's own line), slowest first. With low limits (`--expression-ms 300
--function-ms 1000`) `package` lists the slowest current type-checks, for measuring the limits again.

Standard library only, compatible with Python 3.9.
"""
import argparse
import concurrent.futures
import json
import os
import re
import subprocess
import sys
import tempfile
import time

# The limits, in ms of the frontend's process time on Linux, measured on 12 November 2026 with Swift 6.2.4 on the 4-core cloud
# container (docs/architecture.md, section 7):
#   - the HomeLivelyTests expression that Xcode 26.3 rejected (78226561, line 149) took 10.7 s here, its function 10.75 s;
#   - the slowest the Mac compiled took 2.9 to 3.8 s for an expression and 5.2 s for a function (five places in test code,
#     since rewritten; the function's time was a `for` loop's untyped literal, which the expression timer does not see);
#   - the slowest left take 1.2 to 1.3 s in the Linux package (FigureSkin.tangents, ForecastCalibrator.gridPoints) and 1.4
#     to 1.5 s in the App and Mac-only code (against the stubs), and the slowest function body left 4.7 s (EngineReplayLab's
#     menstrualRecordsGrid, no expression in it over 0.45 s).
# So expressions get a fifth of the rejected one's time, and function bodies, the backstop for what the expression timer does
# not see, a little over half of its function's. A machine or toolchain change moves every time: measure again with low
# limits (`package --expression-ms 300 --function-ms 1000` lists the slowest) before moving these.
EXPRESSION_MS = 2000
FUNCTION_MS = 6000

SWIFTC = os.environ.get('SWIFTC', '/opt/swift-root/usr/bin/swiftc')
WARNING = re.compile(
    r'^(?P<path>/[^:\n]+):(?P<line>\d+):(?P<column>\d+): warning: (?P<what>.+?) took (?P<ms>\d+)ms to type-check'
    r' \(limit: (?P<limit>\d+)ms\)', re.M)

# SwiftPM's per-module swiftc arguments that write outputs: a type-check writes none.
DROP = {'-emit-dependencies', '-emit-module', '-incremental', '-c', '-serialize-diagnostics', '-parseable-output',
        '-emit-objc-header', '-g'}
DROP_WITH_VALUE = {'-emit-module-path', '-output-file-map', '-index-store-path', '-emit-objc-header-path', '-Xlinker'}
PASS_THROUGH = {'-Xcc', '-Xfrontend', '-Xllvm'}


def flags(expression_ms=EXPRESSION_MS, function_ms=FUNCTION_MS):
    return ['-Xfrontend', '-warn-long-expression-type-checking=%d' % expression_ms,
            '-Xfrontend', '-warn-long-function-bodies=%d' % function_ms]


def offenders(text):
    """The timing warnings in a swiftc log: (path, line, column, ms, limit, what), deduplicated."""
    seen = {}
    for m in WARNING.finditer(text):
        key = (m.group('path'), int(m.group('line')), int(m.group('column')), m.group('what'))
        seen[key] = max(seen.get(key, (0, 0)), (int(m.group('ms')), int(m.group('limit'))))
    return [(path, line, column, ms, limit, what) for (path, line, column, what), (ms, limit) in seen.items()]


SWIFT_FILES = {}


def find_in_repository(base, repository, module=None):
    """The repository path of the one Swift file named `base` (in `module`'s Sources or Tests folder when given), or None."""
    if repository not in SWIFT_FILES:
        index = {}
        for directory, subdirectories, files in os.walk(repository):
            subdirectories[:] = [d for d in subdirectories if not d.startswith('.') and d != 'node_modules']
            for name in files:
                if name.endswith('.swift'):
                    index.setdefault(name, []).append(os.path.relpath(os.path.join(directory, name), repository))
        SWIFT_FILES[repository] = index
    hits = [relative for relative in SWIFT_FILES[repository].get(base, [])
            if module is None or relative.split(os.sep)[:2] in (['Sources', module], ['Tests', module])]
    return hits[0] if len(hits) == 1 else None


def location(path, line, column, roots, repository):
    """`path:line:column` relative to the repository: under one of `roots` (checkouts with the repository's layout); a
    macro's expansion buffer (`@__swiftmacro_<module><file>swift_…MX<line>_<column>_…`, 0-based), as the macro's own line;
    or a prepared copy of app-typecheck (`App__Home__HomeView.swift`, a flattened path; `gen/scene-debug/X.swift`)."""
    for root in roots:
        root = os.path.abspath(root) + os.sep
        if path.startswith(root):
            return '%s:%d:%d' % (path[len(root):], line, column)
    base = os.path.basename(path)
    macro = re.match(r'@__swiftmacro_(\d+)', base)
    if macro:
        start = macro.end()
        module = base[start:start + int(macro.group(1))]
        parts = re.match(r'\d{4}(?P<file>[A-Za-z0-9_]+?)swift_[A-Za-z0-9]+MX(?P<line>\d+)_(?P<column>\d+)_\d+(?P<name>[A-Za-z]+?)f',
                         base[start + int(macro.group(1)):])
        if parts:
            name = parts.group('file') + '.swift'
            source = find_in_repository(name, repository, module) or find_in_repository(name, repository) or name
            return '%s:%d:%d (in #%s)' % (source, int(parts.group('line')) + 1, int(parts.group('column')) + 1,
                                          parts.group('name'))
        return '%s:%d:%d' % (path, line, column)
    if '__' in base:
        return '%s:%d:%d' % (base.replace('__', '/'), line, column)
    source = find_in_repository(base, repository) if repository else None
    if source:
        return '%s:%d:%d (prepared copy %s)' % (source, line, column, path)
    return '%s:%d:%d' % (path, line, column)


def print_offenders(found, roots, repository, label):
    # One line per place: app-typecheck checks the App's files in four configurations and SceneRendering's twice.
    slowest = {}
    for path, line, column, ms, limit, what in found:
        key = (location(path, line, column, roots, repository), what)
        slowest[key] = max(slowest.get(key, (0, 0)), (ms, limit))
    print('typecheck-time (%s): %d over the limit, slowest first:' % (label, len(slowest)))
    for (place, what), (ms, limit) in sorted(slowest.items(), key=lambda item: (-item[1][0], item[0])):
        print('  %s  %d ms (limit %d)  %s' % (place, ms, limit, what))
    print('  The Mac compiler is slower on these: break each into explicitly typed steps (CLAUDE.md, Build and validation),'
          ' changing no behaviour.')


def module_commands(check):
    """SwiftPM's swiftc command for each Swift module it built in `check` (from the llbuild manifest), as a type-check."""
    manifest = os.path.join(check, '.build', 'debug.yaml')
    if not os.path.isfile(manifest):
        sys.exit('typecheck-time: no %s: run tools/linux-check/run.sh (or swift build --build-tests there) first' % manifest)
    commands = []
    description = ''
    with open(manifest, encoding='utf-8') as handle:
        for line in handle:
            stripped = line.strip()
            if stripped.startswith('description: '):
                description = stripped
            elif stripped.startswith('args: ') and "Compiling Swift Module '" in description:
                module = description.split("Compiling Swift Module '", 1)[1].split("'", 1)[0]
                args = json.loads(stripped[len('args: '):])
                commands.append((module, args))
                description = ''
    return commands


def as_typecheck(args, jobs, extra):
    out = [args[0], '-typecheck']
    i = 1
    while i < len(args):
        arg = args[i]
        if arg in PASS_THROUGH:  # `-Xcc -g` is clang's, not one of the outputs above
            out += args[i:i + 2]
            i += 2
            continue
        if arg in DROP_WITH_VALUE:
            i += 2
            continue
        if arg in DROP:
            i += 1
            continue
        if re.fullmatch(r'-j\d+', arg):
            arg = '-j%d' % jobs
        out.append(arg)
        i += 1
    return out + ['-diagnostic-style', 'llvm'] + extra


def generated_only(args):
    """Whether every source of the module is SwiftPM's own (the test runner it writes under .build)."""
    for arg in args:
        if arg.startswith('@') and arg.endswith('/sources'):
            try:
                with open(arg[1:], encoding='utf-8') as handle:
                    sources = [s.strip().strip('"\'') for s in handle if s.strip()]
            except OSError:
                return False
            return all('/.build/' in s for s in sources)
    return False


def run_package(options):
    if run_selftest(options) != 0:
        return 1
    check = os.path.abspath(options.check)
    extra = flags(options.expression_ms, options.function_ms)
    commands = [(m, a) for m, a in module_commands(check)
                if not generated_only(a) and (not options.module or m in options.module)]
    if not commands:
        sys.exit('typecheck-time: no Swift modules in %s/.build/debug.yaml' % check)
    logs = os.path.join(check, 'typecheck-time')
    os.makedirs(logs, exist_ok=True)
    started = time.time()

    def one(item):
        module, args = item
        result = subprocess.run(as_typecheck(args, options.jobs, extra), cwd=check, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, universal_newlines=True)
        with open(os.path.join(logs, module + '.log'), 'w', encoding='utf-8') as handle:
            handle.write(result.stdout)
        return module, result.returncode, result.stdout

    found, failed = [], []
    # Two modules at a time, each with its own jobs: the large test targets keep the cores busy, the small ones fill the gaps.
    with concurrent.futures.ThreadPoolExecutor(max_workers=options.modules) as pool:
        for module, rc, text in pool.map(one, commands):
            found += offenders(text)
            if rc != 0:
                failed.append(module)
    elapsed = time.time() - started
    status = 0
    if failed:
        status = 1
        print('typecheck-time: the type-check of %s failed (logs: %s/<module>.log); it should pass after a clean build'
              % (', '.join(failed), logs), file=sys.stderr)
        for module in failed:
            with open(os.path.join(logs, module + '.log'), encoding='utf-8') as handle:
                errors = [l for l in handle.read().splitlines() if ': error: ' in l]
            for line in errors[:10]:
                print('  ' + line, file=sys.stderr)
    if found:
        status = 1
        print_offenders(found, [check], options.repository, 'the Linux package, %d modules, %.0f s' % (len(commands), elapsed))
    else:
        print('typecheck-time: %d modules of the Linux package type-checked in %.0f s, no expression over %d ms and no '
              'function body over %d ms' % (len(commands), elapsed, options.expression_ms, options.function_ms))
    return status


def run_report(options):
    if run_selftest(options) != 0:
        return 1
    found = []
    for path in options.logs:
        try:
            with open(path, encoding='utf-8', errors='replace') as handle:
                found += offenders(handle.read())
        except OSError as error:
            print('typecheck-time: cannot read %s: %s' % (path, error), file=sys.stderr)
            return 1
    if found:
        print_offenders(found, options.root, options.repository, options.label)
        return 1
    print('typecheck-time (%s): %d logs, no expression over %d ms and no function body over %d ms'
          % (options.label, len(options.logs), EXPRESSION_MS, FUNCTION_MS))
    return 0


def run_selftest(options):
    with tempfile.TemporaryDirectory() as scratch:
        source = os.path.join(scratch, 'Probe.swift')
        with open(source, 'w', encoding='utf-8') as handle:
            # About 10 ms of type-checking here (12 November 2026), well over the 1 ms limit.
            handle.write('func probe(_ xs: [Double]) -> Double {\n'
                         '    xs.map { $0 * 2 + 1 - 3 }.reduce(0, +) / 60 * 2\n'
                         '}\n')
        result = subprocess.run([SWIFTC, '-typecheck', '-diagnostic-style', 'llvm', source] + flags(1, 1),
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        kinds = {what for _, _, _, _, _, what in offenders(result.stdout)}
    if result.returncode != 0 or kinds != {'expression', "global function 'probe'"}:
        print('typecheck-time selftest: a 1 ms limit did not report the probe\'s expression and function (swiftc %s, rc %d):\n%s'
              % (SWIFTC, result.returncode, result.stdout), file=sys.stderr)
        return 1
    if options.command == 'selftest':
        print('typecheck-time selftest: the timing warnings are reported and parsed')
    return 0


def main():
    repository = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    sub = parser.add_subparsers(dest='command')
    sub.add_parser('flags')
    package = sub.add_parser('package')
    package.add_argument('check', nargs='?', default=os.environ.get('LINUX_CHECK_DIR', '/tmp/longroad-linux-check'))
    package.add_argument('--jobs', type=int, default=os.cpu_count() or 2, help='swiftc jobs per module')
    package.add_argument('--modules', type=int, default=2, help='modules type-checked at a time')
    package.add_argument('--module', action='append', default=[], help='only this module (repeatable)')
    package.add_argument('--expression-ms', type=int, default=EXPRESSION_MS)
    package.add_argument('--function-ms', type=int, default=FUNCTION_MS)
    report = sub.add_parser('report')
    report.add_argument('--root', action='append', default=[], help='a checkout whose paths are printed relative to it')
    report.add_argument('--label', default='swiftc logs')
    report.add_argument('logs', nargs='+')
    sub.add_parser('selftest')
    options = parser.parse_args()
    options.repository = repository
    if options.command == 'flags':
        print(' '.join(flags()))
        return 0
    if options.command == 'package':
        return run_package(options)
    if options.command == 'report':
        return run_report(options)
    if options.command == 'selftest':
        return run_selftest(options)
    parser.print_help()
    return 2


if __name__ == '__main__':
    sys.exit(main())
