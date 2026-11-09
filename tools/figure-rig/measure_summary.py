#!/usr/bin/env python3
"""Summarise the Instruments traces that tools/figure-rig/measure-device.sh records on a phone.

    python3 -I tools/figure-rig/measure_summary.py OUT_DIR        # reads OUT_DIR/*.trace, writes OUT_DIR/summary.md
    python3 -I tools/figure-rig/measure_summary.py --self-test    # the parser and the sums, on small made-up exports

For every trace it asks `xcrun xctrace export` for the table of contents and for the tables it knows, then prints:

- frame intervals: the gaps between the starts of the figure's "draw" intervals (the signposts in
  Sources/SceneRendering/FigureSignposts.swift, subsystem com.longroad.app, category figure; "encode" on the Metal path), as a
  histogram, the share within 2 ms of the expected interval (33.3 ms, or
  66.7 ms while the clock runs at the reduced rate) and the hitch estimate. Gaps over 0.5 s are pauses or holds, not intervals.
- the hitch time ratio: Animation Hitches' hitch time over the recording, in ms per second (Apple: up to 5 good, 5-10 warning,
  over 10 critical), for the app's process.
- cost per frame: "pose" and "draw" (or "encode") durations (mean, median, 95th percentile, max), and the hand-overs.
- main thread: Time Profiler's samples on the main thread, and those inside the figure's code (ms per second and per frame).
- the share of time paused: "held" (nothing moved) and "paused" (out of sight) over the recording.
- Power Profiler: the tables it recorded and their numeric columns' means; read the trace in Instruments for the lanes.

Standard library only (python3 -I). The export's XML: each table is a <node> holding a <schema> of <col><mnemonic> and <row>s
whose children follow the columns; a value repeated later is written as <tag ref="id"/>, pointing at an earlier element's id.
Tables or columns that are missing are reported as missing, never guessed. The format is Apple's and undocumented: if a
number looks wrong, open the trace in Instruments, which is the authority.
"""
import json
import os
import statistics
import subprocess
import sys
import xml.etree.ElementTree as ET

SUBSYSTEM = 'com.longroad.app'
CATEGORY = 'figure'
# The Canvas path's names (Sources/SceneRendering/FigureSignposts.swift) and the Metal path's encode (FigureMetalView, the GPU lane).
POSE, DRAW, ENCODE, HANDOVER, HELD, PAUSED, RATE = 'pose', 'draw', 'encode', 'hand-over', 'held', 'paused', 'rate'
# Symbols of the figure's code in Time Profiler's backtraces.
FIGURE_SYMBOLS = ('RigPoseSource', 'FigureDrawing', 'WatercolorFigure', 'FigureRig', 'StripLayout', 'FigureSkin',
                  'FigureActionPlayer', 'FigureActionStage', 'FigurePose', 'SceneAnimationClock')
PAUSE = 0.5
APP = 'Longroad'


# ---- the export's XML ----------------------------------------------------------------------------------------------------

class Table:
    """One exported table: its schema's mnemonics and its rows, each a dict mnemonic -> element (refs resolved)."""

    def __init__(self, schema, columns, rows):
        self.schema, self.columns, self.rows = schema, columns, rows


def parse_tables(xml_text):
    root = ET.fromstring(xml_text)
    ids = {}
    for element in root.iter():
        if 'id' in element.attrib:
            ids[element.attrib['id']] = element

    def resolve(element):
        seen = 0
        while element is not None and 'ref' in element.attrib and seen < 64:
            element = ids.get(element.attrib['ref'])
            seen += 1
        return element

    tables = []
    for node in root.iter('node'):
        schema = node.find('schema')
        if schema is None:
            continue
        columns = [(col.findtext('mnemonic') or '').strip() for col in schema.findall('col')]
        rows = []
        for row in node.findall('row'):
            cells = {}
            for mnemonic, cell in zip(columns, list(row)):
                cells[mnemonic] = None if cell.tag == 'sentinel' else resolve(cell)
            rows.append(cells)
        tables.append(Table(schema.attrib.get('name', ''), columns, rows))
    return tables, resolve


def text(element):
    """A cell's raw value: its text, else its formatted value."""
    if element is None:
        return None
    value = (element.text or '').strip()
    return value if value else element.attrib.get('fmt')


def label(element):
    """A cell's formatted value, else its text."""
    if element is None:
        return ''
    return element.attrib.get('fmt') or (element.text or '').strip()


def number(element):
    try:
        return float(text(element))
    except (TypeError, ValueError):
        return None


def first(cells, *names):
    for name in names:
        if name in cells and cells[name] is not None:
            return cells[name]
    return None


# ---- signposts -----------------------------------------------------------------------------------------------------------

def ours(cells):
    subsystem, category = label(first(cells, 'subsystem')), label(first(cells, 'category'))
    return (not subsystem or subsystem == SUBSYSTEM) and (not category or category == CATEGORY)


def has_name(table):
    return 'name' in table.columns or 'signpost-name' in table.columns


def signpost_name(cells):
    return label(first(cells, 'name', 'signpost-name'))


def signpost_intervals(tables):
    """{name: [(start s, duration s, message)]} from an interval table, else from Begin/End events paired by name and id."""
    intervals = {}
    for table in tables:
        if 'start' in table.columns and 'duration' in table.columns and has_name(table):
            for cells in table.rows:
                if not ours(cells):
                    continue
                start, duration = number(cells.get('start')), number(cells.get('duration'))
                if start is None or duration is None:
                    continue
                message = label(first(cells, 'start-message', 'message', 'begin-message'))
                intervals.setdefault(signpost_name(cells), []).append((start / 1e9, duration / 1e9, message))
    if intervals:
        return intervals
    for table in tables:
        if 'event-type' not in table.columns or not has_name(table):
            continue
        open_ = {}
        for cells in table.rows:
            if not ours(cells):
                continue
            time = number(first(cells, 'time', 'event-time', 'start'))
            kind = label(cells.get('event-type')).lower()
            name = signpost_name(cells)
            key = (name, label(first(cells, 'identifier', 'signpost-id')))
            if time is None:
                continue
            if kind.startswith('begin'):
                open_[key] = (time, label(first(cells, 'message', 'format-string')))
            elif kind.startswith('end') and key in open_:
                begun, message = open_.pop(key)
                intervals.setdefault(name, []).append((begun / 1e9, (time - begun) / 1e9, message))
    return intervals


def signpost_events(tables):
    """[(time s, name, message)] of single events (the rate changes)."""
    events = []
    for table in tables:
        if 'event-type' not in table.columns:
            continue
        for cells in table.rows:
            if ours(cells) and label(cells.get('event-type')).lower() == 'event':
                time = number(first(cells, 'time', 'event-time'))
                if time is not None:
                    events.append((time / 1e9, signpost_name(cells), label(first(cells, 'message', 'format-string'))))
    return sorted(events)


def stats(values):
    if not values:
        return None
    ordered = sorted(values)
    p95 = ordered[min(len(ordered) - 1, int(round(0.95 * (len(ordered) - 1))))]
    return {'n': len(values), 'mean': statistics.fmean(values), 'median': statistics.median(values), 'p95': p95, 'max': ordered[-1]}


def ms(x):
    return '%.2f' % (x * 1000)


def describe(name, values):
    s = stats(values)
    if not s:
        return '%s: none recorded' % name
    return '%s: %d, mean %s ms, median %s, p95 %s, max %s' % (name, s['n'], ms(s['mean']), ms(s['median']), ms(s['p95']), ms(s['max']))


def frame_lines(draws, rate_events):
    """The intervals between draws (starts, s), against the interval the clock was asked for at the time."""
    starts = sorted(start for start, _, _ in draws)
    if len(starts) < 2:
        return ['frame intervals: fewer than two draws (the figure was held or out of sight the whole time?)']
    reduced = []   # (time, is reduced) from the rate events, in order
    for time, _, message in rate_events:
        reduced.append((time, '15' in message or 'reduced' in message))

    def expected(at):
        state = False
        for time, is_reduced in reduced:
            if time <= at:
                state = is_reduced
        return 2 / 30 if state else 1 / 30

    intervals, pauses = [], 0
    for a, b in zip(starts, starts[1:]):
        if b - a > PAUSE:
            pauses += 1
        else:
            intervals.append((b - a, expected(b)))
    if not intervals:
        return ['frame intervals: %d draws, all apart by pauses' % len(starts)]
    edges = [25, 31.33, 35.33, 45, 55, 70]
    names = ['<25', '25-31', '31-35', '35-45', '45-55', '55-70', '>=70']
    counts = [0] * (len(edges) + 1)
    for gap, _ in intervals:
        g = gap * 1000
        counts[next((k for k, edge in enumerate(edges) if g < edge), len(edges))] += 1
    within = sum(1 for gap, want in intervals if abs(gap - want) <= 0.002) / len(intervals)
    drawn = sum(gap for gap, _ in intervals)
    late = sum(gap - want for gap, want in intervals if gap - want > 0.004)
    return [
        'frame intervals: %d draws, %d intervals, %d pauses over %.1f s; %.1f fps while drawing' % (
            len(starts), len(intervals), pauses, starts[-1] - starts[0], len(intervals) / drawn),
        'interval histogram (ms): ' + ', '.join('%s %d' % (n, c) for n, c in zip(names, counts)),
        'within 2 ms of the expected interval: %.1f %% (pass: 99 %%); hitch estimate %.1f ms/s (over 4 ms late, summed)' % (
            within * 100, late * 1000 / drawn),
    ]


def union_length(spans, begin, end):
    """The length of the union of (start, duration) spans clipped to [begin, end]."""
    pieces = sorted((max(begin, s), min(end, s + d)) for s, d, _ in spans if d >= 0)
    total, cursor = 0.0, begin
    for a, b in pieces:
        a = max(a, cursor)
        if b > a:
            total += b - a
            cursor = b
    return total


# ---- hitches, time profile, power ----------------------------------------------------------------------------------------

def hitch_lines(tables, duration):
    rows = [cells for table in tables if 'hitch' in table.schema and 'duration' in table.columns for cells in table.rows]
    if not rows:
        return ['hitch time ratio: no hitch table in this trace']
    mine = [cells for cells in rows if APP in label(first(cells, 'process')) or first(cells, 'process') is None]
    values = [number(cells.get('duration')) for cells in mine]
    values = [v / 1e9 for v in values if v is not None]
    if duration <= 0:
        return ['hitch time ratio: the recording has no duration']
    total = sum(values)
    return ['hitch time ratio: %.1f ms/s (%d hitches, %.0f ms in all, the longest %.0f ms; Apple: under 5 good, over 10 critical)' % (
        total * 1000 / duration, len(values), total * 1000, max(values, default=0) * 1000)]


def profile_lines(tables, resolve, duration, draws):
    rows = [cells for table in tables if 'time-profile' in table.schema or 'time-sample' in table.schema for cells in table.rows]
    if not rows:
        return ['main thread: no time profile in this trace']
    main = figure = 0.0
    for cells in rows:
        thread = label(first(cells, 'thread'))
        if 'Main Thread' not in thread or (APP not in thread and APP not in label(first(cells, 'process'))):
            continue
        weight = number(first(cells, 'weight'))
        weight = weight / 1e9 if weight is not None else 0.001
        main += weight
        trace = first(cells, 'stack', 'backtrace')
        names = []
        if trace is not None:
            for frame in trace.iter('frame'):
                frame = resolve(frame)
                if frame is not None:
                    names.append(frame.attrib.get('name', ''))
        if any(symbol in name for name in names for symbol in FIGURE_SYMBOLS):
            figure += weight
    if duration <= 0:
        return ['main thread: the recording has no duration']
    line = 'main thread: %.1f ms/s busy, %.1f ms/s in the figure\'s code' % (main * 1000 / duration, figure * 1000 / duration)
    if draws:
        line += ' (%.2f ms per frame drawn)' % (figure * 1000 / len(draws))
    return [line]


def power_lines(tables):
    found = [table for table in tables if any(word in table.schema for word in ('power', 'energy'))]
    if not found:
        return []
    lines = []
    for table in found:
        means = []
        for column in table.columns:
            values = [number(cells.get(column)) for cells in table.rows]
            values = [v for v in values if v is not None]
            if values and any(word in column for word in ('power', 'energy', 'impact', 'cpu', 'gpu', 'display')):
                means.append('%s %.3g' % (column, statistics.fmean(values)))
        lines.append('power (%s, %d rows): %s' % (table.schema, len(table.rows), ', '.join(means) or 'no numeric power column'))
    return lines


# ---- one trace -----------------------------------------------------------------------------------------------------------

def summarise(tables, resolve, duration, title):
    intervals = signpost_intervals(tables)
    events = signpost_events(tables)
    poses = intervals.get(POSE, [])
    # The Metal path encodes instead of drawing a Canvas: its frames are its encodes.
    draws = intervals.get(DRAW, []) or intervals.get(ENCODE, [])
    drawn_name = DRAW if intervals.get(DRAW) else ENCODE
    lines = ['## ' + title, '']
    body = []
    if draws or poses:
        body += frame_lines(draws, [e for e in events if e[1] == RATE])
        body.append(describe('pose a frame (%s)' % POSE, [d for _, d, _ in poses]))
        body.append(describe('draw a frame (%s)' % drawn_name, [d for _, d, _ in draws]))
        postures = {}
        for _, _, message in poses:
            postures[message or '?'] = postures.get(message or '?', 0) + 1
        if postures:
            body.append('frames posed by posture: ' + ', '.join('%s %d' % kv for kv in sorted(postures.items())))
    else:
        body.append('signposts: none of the figure\'s (subsystem %s, category %s) in this trace' % (SUBSYSTEM, CATEGORY))
    body.append(describe('hand-over (%s)' % HANDOVER, [d for _, d, _ in intervals.get(HANDOVER, [])]))
    if duration > 0:
        held = union_length(intervals.get(HELD, []), 0, duration)
        paused = union_length(intervals.get(PAUSED, []), 0, duration)
        body.append('share of time paused: held (nothing moved) %.1f %%, out of sight %.1f %%, drawing %.1f %%' % (
            100 * held / duration, 100 * paused / duration, max(0.0, 100 - 100 * (held + paused) / duration)))
    rates = [e for e in events if e[1] == RATE]
    if rates:
        body.append('frame rate changes: ' + '; '.join('%.1f s %s' % (t, m) for t, _, m in rates))
    body += hitch_lines(tables, duration)
    body += profile_lines(tables, resolve, duration, draws)
    body += power_lines(tables)
    return lines + ['- ' + line for line in body] + ['']


def xctrace(*args):
    done = subprocess.run(['xcrun', 'xctrace', *args], capture_output=True, text=True)
    if done.returncode != 0:
        raise RuntimeError('xctrace %s failed: %s' % (' '.join(args[:3]), (done.stderr or done.stdout).strip()[:300]))
    return done.stdout


def export_trace(path):
    toc = ET.fromstring(xctrace('export', '--input', path, '--toc'))
    duration = 0.0
    for element in toc.iter('duration'):
        try:
            duration = float(element.text)
            break
        except (TypeError, ValueError):
            pass
    schemas = sorted({table.attrib.get('schema', '') for table in toc.iter('table')})
    wanted = [s for s in schemas if any(word in s for word in ('signpost', 'hitch', 'time-profile', 'time-sample', 'power', 'energy'))]
    tables, resolvers = [], []
    for schema in wanted:
        xpath = '/trace-toc/run[@number="1"]/data/table[@schema="%s"]' % schema
        try:
            found, resolve = parse_tables(xctrace('export', '--input', path, '--xpath', xpath))
        except (RuntimeError, ET.ParseError) as error:
            print('  %s: %s' % (schema, error), file=sys.stderr)
            continue
        tables += found
        resolvers.append(resolve)

    def resolve(element):
        for r in resolvers:
            element = r(element)
        return element
    return tables, resolve, duration, schemas


def main(out_dir):
    traces = sorted(name for name in os.listdir(out_dir) if name.endswith('.trace'))
    meta = {}
    meta_path = os.path.join(out_dir, 'meta.json')
    if os.path.exists(meta_path):
        with open(meta_path) as f:
            meta = json.load(f)
    lines = ['# The figure on a phone: %s' % meta.get('phase', 'measurement'), '']
    for key in ('date', 'commit', 'branch', 'device', 'model', 'os', 'configuration', 'seconds', 'note'):
        if key in meta:
            lines.append('- %s: %s' % (key, meta[key]))
    lines.append('')
    if not traces:
        lines.append('No .trace in %s.' % out_dir)
    for name in traces:
        try:
            tables, resolve, duration, schemas = export_trace(os.path.join(out_dir, name))
        except (RuntimeError, ET.ParseError, OSError) as error:
            lines += ['## ' + name, '', '- could not read: %s' % error, '']
            continue
        lines += summarise(tables, resolve, duration, '%s (%.1f s)' % (name, duration))
        lines.append('  tables: ' + ', '.join(schemas))
        lines.append('')
    text_out = '\n'.join(lines) + '\n'
    with open(os.path.join(out_dir, 'summary.md'), 'w') as f:
        f.write(text_out)
    print(text_out)


# ---- self-test -----------------------------------------------------------------------------------------------------------

def self_test():
    """Made-up exports in the format above: intervals with refs, Begin/End events, hitches and a time profile."""
    def col(*names):
        return ''.join('<col><mnemonic>%s</mnemonic></col>' % n for n in names)
    rows = []
    # Ten draws 33.3 ms apart, one 50 ms gap, a 2 s hold, then three more; poses 0.4 ms, draws 1.2 ms.
    starts, t = [], 1.0
    for k in range(14):
        starts.append(t)
        t += 2.0 if k == 10 else (0.050 if k == 5 else 1 / 30)
    sid = 100
    for k, s in enumerate(starts):
        for name, d in ((POSE, 0.0004), (DRAW, 0.0012)):
            sid += 1
            if k == 0 and name == POSE:
                rows.append('<row><start-time id="s%d">%d</start-time><duration>%d</duration><string id="n1">%s</string>'
                            '<string id="sub">%s</string><string id="cat">%s</string><string id="m1">walking</string></row>' % (
                                sid, s * 1e9, d * 1e9, name, SUBSYSTEM, CATEGORY))
            elif name == POSE:
                rows.append('<row><start-time>%d</start-time><duration>%d</duration><string ref="n1"/><string ref="sub"/>'
                            '<string ref="cat"/><string ref="m1"/></row>' % (s * 1e9, d * 1e9))
            else:
                rows.append('<row><start-time>%d</start-time><duration>%d</duration><string>%s</string><string ref="sub"/>'
                            '<string ref="cat"/><sentinel/></row>' % (s * 1e9, d * 1e9, name))
    rows.append('<row><start-time>%d</start-time><duration>%d</duration><string>%s</string><string ref="sub"/><string ref="cat"/>'
                '<sentinel/></row>' % (starts[10] * 1e9 + 1e6, 1.9e9, HELD))
    rows.append('<row><start-time>1</start-time><duration>5</duration><string>Other</string><string>com.other</string>'
                '<string ref="cat"/><sentinel/></row>')
    intervals = ('<trace-query-result><node><schema name="os-signpost-interval">%s</schema>%s</node></trace-query-result>' % (
        col('start', 'duration', 'name', 'subsystem', 'category', 'start-message'), ''.join(rows)))
    tables, resolve = parse_tables(intervals)
    found = signpost_intervals(tables)
    assert len(found[DRAW]) == 14 and len(found[POSE]) == 14 and len(found[HELD]) == 1 and 'Other' not in found, found.keys()
    assert all(m == 'walking' for _, _, m in found[POSE])
    lines = frame_lines(found[DRAW], [])
    assert lines[0].startswith('frame intervals: 14 draws, 12 intervals, 1 pauses'), lines[0]
    assert 'within 2 ms of the expected interval: 91.7 %' in lines[2], lines[2]
    assert abs(union_length(found[HELD], 0, 10) - 1.9) < 1e-9
    # Begin/End events paired by name and id; a rate event.
    events = ('<trace-query-result><node><schema name="os-signpost">%s</schema>'
              '<row><event-time>1000000000</event-time><event-type id="b">Begin</event-type><string id="p">%s</string><uint64 id="i">7</uint64><string id="sub2">%s</string><string id="cat2">%s</string><string>reading</string></row>'
              '<row><event-time>1000500000</event-time><event-type id="e">End</event-type><string ref="p"/><uint64 ref="i"/><string ref="sub2"/><string ref="cat2"/><sentinel/></row>'
              '<row><event-time>3000000000</event-time><event-type>Event</event-type><string>%s</string><uint64>0</uint64><string ref="sub2"/><string ref="cat2"/><string>15 fps</string></row>'
              '</node></trace-query-result>' % (col('time', 'event-type', 'name', 'identifier', 'subsystem', 'category', 'message'), POSE, SUBSYSTEM, CATEGORY, RATE))
    tables, _ = parse_tables(events)
    paired = signpost_intervals(tables)
    assert len(paired[POSE]) == 1 and abs(paired[POSE][0][1] - 0.0005) < 1e-12 and paired[POSE][0][2] == 'reading', paired
    assert signpost_events(tables) == [(3.0, RATE, '15 fps')]
    # Hitches for the app's process only; a time profile with a backtrace through the figure's code.
    hitches = ('<trace-query-result><node><schema name="hitches">%s</schema>'
               '<row><start-time>1</start-time><duration>40000000</duration><process id="pr" fmt="Longroad (412)"/></row>'
               '<row><start-time>2</start-time><duration>10000000</duration><process ref="pr"/></row>'
               '<row><start-time>3</start-time><duration>90000000</duration><process fmt="SpringBoard (40)"/></row>'
               '</node></trace-query-result>' % col('start', 'duration', 'process'))
    tables, _ = parse_tables(hitches)
    assert hitch_lines(tables, 10)[0].startswith('hitch time ratio: 5.0 ms/s (2 hitches, 50 ms'), hitch_lines(tables, 10)
    profile = ('<trace-query-result><node><schema name="time-profile">%s</schema>'
               '<row><sample-time>1</sample-time><thread id="t" fmt="Main Thread 0x1 (Longroad, pid: 412)"/><weight id="w">1000000</weight>'
               '<backtrace id="bt"><frame id="f1" name="RigPoseSource.pose(for:)"/><frame id="f2" name="main"/></backtrace></row>'
               '<row><sample-time>2</sample-time><thread ref="t"/><weight ref="w"/><backtrace ref="bt"/></row>'
               '<row><sample-time>3</sample-time><thread ref="t"/><weight ref="w"/><backtrace><frame ref="f2"/></backtrace></row>'
               '<row><sample-time>4</sample-time><thread fmt="Thread 0x9 (Longroad, pid: 412)"/><weight ref="w"/><backtrace ref="bt"/></row>'
               '</node></trace-query-result>' % col('time', 'thread', 'weight', 'stack'))
    tables, resolve = parse_tables(profile)
    line = profile_lines(tables, resolve, 1.0, [(0, 0, '')] * 2)[0]
    assert line == 'main thread: 3.0 ms/s busy, 2.0 ms/s in the figure\'s code (1.00 ms per frame drawn)', line
    print('measure_summary self-test: passed')


if __name__ == '__main__':
    if sys.argv[1:] == ['--self-test']:
        self_test()
    elif len(sys.argv) == 2:
        main(sys.argv[1])
    else:
        sys.exit(__doc__)
