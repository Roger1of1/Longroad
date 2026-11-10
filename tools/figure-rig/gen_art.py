#!/usr/bin/env python3
"""Write the figure rig's art data, Sources/FigureRig/FigureRigArt.swift, from the parts lab's art.

    python3 -I tools/figure-rig/gen_art.py [--lab DIR]           # write the Swift file
    python3 -I tools/figure-rig/gen_art.py [--lab DIR] --check   # regenerate in memory, compare byte for byte

DIR is the parts lab (default examples/character-parts-lab); it reads art/parts.json (each part's box in PSD pixels),
art/landmarks.json (the joints, measured by hand on the PSD) and art/<part>.png (only the alpha: which 4-pixel cells
hold paint, so the rig fits each strip where the paint is). The Swift names of the parts come from the `FigurePart`
enum in Sources/FigureRig/FigurePose.swift, and every part in parts.json must have one. Rig v2's step 2 images come the
same way from the illustrator's step 2 art (art/parts.json version 2, once it arrives) over the stand-ins
(art/standins/parts.json and its PNGs), as tools/load_art.js gathers them for the lab.

Standard library only (the PNGs are read with zlib), compatible with Python 3.9. Deterministic: the same art gives the
same file on any machine.
"""
import argparse
import json
import os
import re
import struct
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_LAB = os.path.join(ROOT, 'examples', 'character-parts-lab')
OUT = os.path.join(ROOT, 'Sources', 'FigureRig', 'FigureRigArt.swift')
POSE_TYPES = os.path.join(ROOT, 'Sources', 'FigureRig', 'FigurePose.swift')
CELL = 4             # painted-cell side, px
ALPHA_PAINTED = 8    # the PSD extractor's threshold (tools/extract_psd.py): alpha above it is paint
WRAP = 112           # hex characters per source line


def part_cases():
    """FigurePart's cases in declaration order: [(swift case, file name)]."""
    text = open(POSE_TYPES, encoding='utf-8').read()
    body = re.search(r'public enum FigurePart[^{]*\{(.*?)\n\}', text, re.S)
    if not body:
        sys.exit('FigurePose.swift: no FigurePart enum')
    cases = []
    for name, raw in re.findall(r'^\s*case (\w+)(?: = "([^"]+)")?\s*$', body.group(1), re.M):
        cases.append((name, raw or name))
    return cases


def png_alpha(path):
    """(width, height, rows of alpha bytes) of an 8-bit RGBA, non-interlaced PNG."""
    data = open(path, 'rb').read()
    if data[:8] != b'\x89PNG\r\n\x1a\n':
        sys.exit('%s: not a PNG' % path)
    i, idat, size = 8, [], None
    while i < len(data):
        length, kind = struct.unpack('>I4s', data[i:i + 8])
        body = data[i + 8:i + 8 + length]
        i += 12 + length
        if kind == b'IHDR':
            width, height, depth, colour, _, _, interlace = struct.unpack('>IIBBBBB', body)
            if (depth, colour, interlace) != (8, 6, 0):
                sys.exit('%s: expected 8-bit RGBA without interlace' % path)
            size = (width, height)
        elif kind == b'IDAT':
            idat.append(body)
    width, height = size
    raw = zlib.decompress(b''.join(idat))
    stride = width * 4
    prev = bytearray(stride)
    rows = []
    for y in range(height):
        start = y * (stride + 1)
        kind = raw[start]
        line = bytearray(raw[start + 1:start + 1 + stride])
        if kind == 1:
            for x in range(4, stride):
                line[x] = (line[x] + line[x - 4]) & 255
        elif kind == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif kind == 3:
            for x in range(stride):
                left = line[x - 4] if x >= 4 else 0
                line[x] = (line[x] + (left + prev[x]) // 2) & 255
        elif kind == 4:
            for x in range(stride):
                a = line[x - 4] if x >= 4 else 0
                b = prev[x]
                c = prev[x - 4] if x >= 4 else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        elif kind != 0:
            sys.exit('%s: unknown PNG filter %d' % (path, kind))
        rows.append(bytes(line[3::4]))
        prev = line
    return width, height, rows


def painted_cells(width, height, alpha):
    """(columns, rows, hex): row-major bits, most significant bit first, one per CELL × CELL cell."""
    columns, rows = (width + CELL - 1) // CELL, (height + CELL - 1) // CELL
    bits = []
    for r in range(rows):
        band = alpha[r * CELL:min(height, r * CELL + CELL)]
        for c in range(columns):
            x0, x1 = c * CELL, min(width, c * CELL + CELL)
            bits.append(1 if any(max(line[x0:x1]) > ALPHA_PAINTED for line in band) else 0)
    bits += [0] * (-len(bits) % 4)
    digits = ''.join('%x' % (bits[i] << 3 | bits[i + 1] << 2 | bits[i + 2] << 1 | bits[i + 3]) for i in range(0, len(bits), 4))
    return columns, rows, digits


def number(value):
    return ('%d' % value) if value == int(value) else repr(float(value))


def slot_images(lab, meta):
    """Rig v2's images by key (`slot` or `slot.attachment`), as tools/load_art.js gathers them: the illustrator's step 2 art
    (art/parts.json version 2, art/<key>.png) over the stand-ins (art/standins/parts.json, art/standins/<key>.png) and their joint
    fills (`fills`: her limbs with their covered ends filled, which rig v2 draws instead of the first PSD's part of that name).
    Returns ({key: (bbox, stand_in, png path)}, {slot: (default, [attachments])})."""
    images, slots = {}, {}
    if meta.get('version') == 2:
        for key, m in (meta.get('images') or {}).items():
            path = os.path.join(lab, 'art', key + '.png')
            if os.path.exists(path):
                images[key] = (m['bbox'], False, path)
    standins = os.path.join(lab, 'art', 'standins', 'parts.json')
    if os.path.exists(standins):
        s = json.load(open(standins, encoding='utf-8'))
        for key, m in list(s['images'].items()) + list((s.get('fills') or {}).items()):
            if key not in images:
                images[key] = (m['bbox'], True, os.path.join(lab, 'art', 'standins', key + '.png'))
        merged = dict(s.get('slots') or {})
        merged.update(meta.get('slots') or {})
        for slot, m in merged.items():
            slots[slot] = (m.get('default'), list(m.get('attachments') or []))
    return images, slots


def render_slots(lab, meta, w):
    """The FigureRigArt members for rig v2's images: their boxes, whether each is a stand-in, their painted cells."""
    images, slots = slot_images(lab, meta)
    w('')
    w('    /// Rig v2: an image of a step 2 slot (`slot` or `slot.attachment`; FORMAT.md, "v2 slots"): its box in the PSD (px),')
    w('    /// whether it is a stand-in cut from the first PSD (art/standins, never final art), and its painted cells.')
    w('    struct SlotImage: Sendable {')
    w('        let box: RigRect')
    w('        let standIn: Bool')
    w('        let paint: PaintMask')
    w('    }')
    w('')
    w('    /// The step 2 images by key: the illustrator\'s step 2 art (art/parts.json version 2) over the stand-ins (art/standins).')
    w('    /// A key not here may still be a first-PSD part of that name (`FigurePart`).')
    w('    static let slotImageKeys: [String] = [%s]' % ', '.join('"%s"' % k for k in sorted(images)))
    w('')
    w('    static func slotImage(_ key: String) -> SlotImage? {')
    w('        switch key {')
    for key in sorted(images):
        (x0, y0, x1, y1), stand_in, path = images[key]
        width, height, alpha = png_alpha(path)
        if (width, height) != (x1 - x0, y1 - y0):
            sys.exit('%s is %dx%d, its box %dx%d' % (path, width, height, x1 - x0, y1 - y0))
        columns, rows, digits = painted_cells(width, height, alpha)
        w('        case "%s":' % key)
        w('            SlotImage(box: RigRect(x: %d, y: %d, width: %d, height: %d), standIn: %s, paint: PaintMask(columns: %d, rows: %d, hex: """'
          % (x0, y0, x1 - x0, y1 - y0, 'true' if stand_in else 'false', columns, rows))
        chunks = [digits[i:i + WRAP] for i in range(0, len(digits), WRAP)]
        for i, chunk in enumerate(chunks):
            w('                %s%s' % (chunk, '\\' if i < len(chunks) - 1 else ''))
        w('                """))')
    w('        default: nil')
    w('        }')
    w('    }')
    w('')
    w('    /// The slots\' manifests from the art (default attachment, attachments), over `FigureSlot`\'s own lists.')
    w('    static func slotManifest(_ slot: String) -> (default: String?, attachments: [String])? {')
    w('        switch slot {')
    for slot in sorted(slots):
        default, attachments = slots[slot]
        w('        case "%s": (%s, [%s])' % (slot, '"%s"' % default if default else 'nil', ', '.join('"%s"' % a for a in attachments)))
    w('        default: nil')
    w('        }')
    w('    }')


def render(lab):
    meta = json.load(open(os.path.join(lab, 'art', 'parts.json'), encoding='utf-8'))
    parts, canvas = meta['parts'], meta['canvas']
    landmarks = json.load(open(os.path.join(lab, 'art', 'landmarks.json'), encoding='utf-8'))
    cases = part_cases()
    names = [raw for _, raw in cases]
    if sorted(names) != sorted(parts):
        sys.exit('parts.json and FigurePart differ: %s' % sorted(set(names) ^ set(parts)))

    out = []
    w = out.append
    w('// Generated by tools/figure-rig/gen_art.py from the parts lab\'s art; do not edit. Regenerate with')
    w('//   python3 -I tools/figure-rig/gen_art.py [--lab <dir>]')
    w('// and verify with --check. Sources: art/parts.json (boxes), art/landmarks.json (joints) and the alpha of art/<part>.png')
    w('// (painted cells), in examples/character-parts-lab (branch claude/character-parts-lab).')
    w('')
    w('/// The illustrator\'s figure as the rig reads it, in the PSD\'s pixels (y down).')
    w('enum FigureRigArt {')
    w('    /// The PSD canvas (px).')
    w('    static let canvas = Vec2(x: %s, y: %s)' % (number(canvas[0]), number(canvas[1])))
    w('')
    w('    /// A part\'s box in the PSD (px): its image covers exactly this rectangle.')
    w('    static func box(_ part: FigurePart) -> RigRect {')
    w('        switch part {')
    for case, raw in cases:
        x0, y0, x1, y1 = parts[raw]['bbox']
        w('        case .%s: RigRect(x: %d, y: %d, width: %d, height: %d)' % (case, x0, y0, x1 - x0, y1 - y0))
    w('        }')
    w('    }')
    w('')
    w('    /// Joint positions measured by hand on the PSD (px). N is the near side (towards the viewer), F the far side.')
    w('    enum Landmark {')
    for key, (x, y) in landmarks.items():
        w('        static let %s = Vec2(x: %s, y: %s)' % (key, number(x), number(y)))
    w('')
    w('        /// The same by the lab\'s names, as another body\'s landmarks are read (`RigSkeleton`, `FigureBody`).')
    w('        static let byName: [String: Vec2] = [')
    for key in landmarks:
        w('            "%s": %s,' % (key, key))
    w('        ]')
    w('    }')
    w('')
    w('    /// The side of a painted cell (px).')
    w('    static let paintCell: Double = %d' % CELL)
    w('')
    w('    /// Which %d × %d px cells of a part\'s image hold paint (alpha above %d of 255, the PSD extractor\'s threshold): row-major' % (CELL, CELL, ALPHA_PAINTED))
    w('    /// bits, most significant first, in hexadecimal.')
    w('    static func paint(_ part: FigurePart) -> PaintMask {')
    w('        switch part {')
    for case, raw in cases:
        width, height, alpha = png_alpha(os.path.join(lab, 'art', raw + '.png'))
        x0, y0, x1, y1 = parts[raw]['bbox']
        if (width, height) != (x1 - x0, y1 - y0):
            sys.exit('%s.png is %dx%d, its box %dx%d' % (raw, width, height, x1 - x0, y1 - y0))
        columns, rows, digits = painted_cells(width, height, alpha)
        w('        case .%s:' % case)
        w('            PaintMask(columns: %d, rows: %d, hex: """' % (columns, rows))
        chunks = [digits[i:i + WRAP] for i in range(0, len(digits), WRAP)]
        for i, chunk in enumerate(chunks):
            w('                %s%s' % (chunk, '\\' if i < len(chunks) - 1 else ''))
        w('                """)')
    w('        }')
    w('    }')
    render_slots(lab, meta, w)
    w('}')
    return '\n'.join(out) + '\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--lab', default=DEFAULT_LAB, help='the parts lab directory (default %(default)s)')
    parser.add_argument('--check', action='store_true', help='compare with the committed file instead of writing it')
    args = parser.parse_args()
    if not os.path.isdir(os.path.join(args.lab, 'art')):
        sys.exit('no art/ in %s: pass --lab <the parts lab>' % args.lab)
    text = render(args.lab)
    if args.check:
        current = open(OUT, encoding='utf-8').read() if os.path.exists(OUT) else ''
        if current != text:
            sys.exit('%s differs from the art; run tools/figure-rig/gen_art.py' % os.path.relpath(OUT, ROOT))
        print('%s matches the art' % os.path.relpath(OUT, ROOT))
        return
    with open(OUT, 'w', encoding='utf-8') as f:
        f.write(text)
    print('wrote %s (%d bytes)' % (os.path.relpath(OUT, ROOT), len(text.encode('utf-8'))))


if __name__ == '__main__':
    main()
