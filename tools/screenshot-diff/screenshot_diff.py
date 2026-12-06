#!/usr/bin/env python3
"""Keep a committed screenshot when the round's new one shows the same picture (6 December 2026, the repository's size).

Every full Mac round (tools/mac-close-out.sh --ui-tests) replaced all of docs/ui-screenshots/ (about 264 pictures of about
330 KB), and git keeps every version: by 6 December 2026 the screenshots were 2.26 GiB of the branch's 2.82 GiB history. Of the
264 that changed between the rounds on 7f1a7d9b and 0db3657b, 181 differed only in the status bar's clock and 24 only by
rendering noise (at most 3 levels in a channel, at most 974 pixels); 59 showed something else (the walking figure's step, a
time in the text, real changes). The round now pins the simulator's status bar, and this tool puts the committed bytes back
for every new picture that is the same within the noise, so git stores nothing new for it.

    python3 tools/screenshot-diff/screenshot_diff.py keep <folder> [--against <commit>]

For each PNG directly in <folder> that <commit> (default HEAD) also has: the same bytes need nothing; the same picture within
the noise (same size, no channel more than TOLERANCE levels apart, at most SHARE of the pixels different) gets the committed
bytes back; anything else stays as the round wrote it. A new name, a picture this reader cannot read, or a git that fails
leaves the new file as it is, which is what the round did before. Prints one line per changed or unreadable picture, then a
summary line ("screenshot-diff: ...", the round's summary takes the last line). Never fails the round: exit 0 unless the
arguments are wrong.

    python3 tools/screenshot-diff/screenshot_diff.py compare <old.png> <new.png>

Prints the verdict for two files (the same check), for a look by hand.

Standard library only (the Mac's own python3, 3.9): a small PNG reader for 8-bit RGB and RGBA without interlacing, which is
what sips writes for the round's pictures; anything else counts as unreadable. Tested on Linux (tests/).
"""

import argparse
import os
import struct
import subprocess
import sys
import zlib

TOLERANCE = 3
SHARE = 0.01
SIGNATURE = b"\x89PNG\r\n\x1a\n"


class Unreadable(Exception):
    """A file this reader does not handle (not a PNG, or a kind of PNG the round does not write)."""


class Png:
    """A PNG's size and its filtered rows, decoded one row at a time by `rows()`."""

    def __init__(self, data):
        if data[:8] != SIGNATURE:
            raise Unreadable("not a PNG")
        header = None
        compressed = []
        offset = 8
        while offset + 8 <= len(data):
            length, kind = struct.unpack(">I4s", data[offset:offset + 8])
            body = data[offset + 8:offset + 8 + length]
            if len(body) != length:
                raise Unreadable("a chunk runs past the end")
            if kind == b"IHDR":
                header = struct.unpack(">IIBBBBB", body)
            elif kind == b"IDAT":
                compressed.append(body)
            elif kind == b"IEND":
                break
            offset += 12 + length
        if header is None or not compressed:
            raise Unreadable("no header or no image data")
        width, height, depth, color, _, _, interlace = header
        if depth != 8 or color not in (2, 6) or interlace != 0:
            raise Unreadable("depth %d, color type %d, interlace %d (only 8-bit RGB or RGBA without interlace)"
                             % (depth, color, interlace))
        self.width = width
        self.height = height
        self.channels = 3 if color == 2 else 4
        self.stride = width * self.channels
        try:
            self.raw = zlib.decompress(b"".join(compressed))
        except zlib.error as error:
            raise Unreadable("image data: %s" % error)
        if len(self.raw) != height * (self.stride + 1):
            raise Unreadable("image data of %d bytes for %d rows of %d" % (len(self.raw), height, self.stride + 1))

    def filtered(self, y):
        """Row y as stored: its filter byte and its bytes."""
        start = y * (self.stride + 1)
        return self.raw[start:start + self.stride + 1]


def unfilter(kind, row, prior, bpp):
    """Row `row` (a bytearray of filtered bytes) decoded in place against the decoded row above it, `prior`."""
    n = len(row)
    if kind == 0:
        return row
    if kind == 1:
        for i in range(bpp, n):
            row[i] = (row[i] + row[i - bpp]) & 255
    elif kind == 2:
        row[:] = bytes([(x + y) & 255 for x, y in zip(row, prior)])
    elif kind == 3:
        for i in range(min(bpp, n)):
            row[i] = (row[i] + (prior[i] >> 1)) & 255
        for i in range(bpp, n):
            row[i] = (row[i] + ((row[i - bpp] + prior[i]) >> 1)) & 255
    elif kind == 4:
        for i in range(min(bpp, n)):
            row[i] = (row[i] + prior[i]) & 255
        for i in range(bpp, n):
            a = row[i - bpp]
            b = prior[i]
            c = prior[i - bpp]
            pa = b - c
            pb = a - c
            pc = pa + pb
            if pa < 0:
                pa = -pa
            if pb < 0:
                pb = -pb
            if pc < 0:
                pc = -pc
            if pa <= pb and pa <= pc:
                row[i] = (row[i] + a) & 255
            elif pb <= pc:
                row[i] = (row[i] + b) & 255
            else:
                row[i] = (row[i] + c) & 255
    else:
        raise Unreadable("filter type %d" % kind)
    return row


class Verdict:
    """What `compare` found: `same` (keep the committed bytes) and a few words why."""

    def __init__(self, same, reason, row=None):
        self.same = same
        self.reason = reason
        self.row = row

    def __repr__(self):
        return "Verdict(%r, %r)" % (self.same, self.reason)


def compare(old, new, tolerance=TOLERANCE, share=SHARE):
    """Whether two PNGs' bytes show the same picture within the noise.

    Same size and kind, no channel of any pixel more than `tolerance` apart, at most `share` of the pixels different at all.
    Decodes both a row at a time and stops at the first row that settles it: a difference beyond the tolerance, or a row
    from which on both files hold the same bytes and the rows above them decoded the same (nothing below can differ then).
    Raises Unreadable for a file it cannot read.
    """
    if old == new:
        return Verdict(True, "the same bytes")
    a = Png(old)
    b = Png(new)
    if (a.width, a.height, a.channels) != (b.width, b.height, b.channels):
        return Verdict(False, "size %dx%d (%d channels), was %dx%d (%d)"
                       % (b.width, b.height, b.channels, a.width, a.height, a.channels))
    height = a.height
    # From `tail` on, every stored row is the same in both files (found from the bottom, once).
    tail = height
    while tail > 0 and a.filtered(tail - 1) == b.filtered(tail - 1):
        tail -= 1
    limit = int(share * a.width * height)
    bpp = a.channels
    prior_a = bytearray(a.stride)
    prior_b = bytearray(b.stride)
    different = 0
    largest = 0
    for y in range(height):
        if y >= tail and prior_a == prior_b:
            break
        row_a = a.filtered(y)
        row_b = b.filtered(y)
        current_a = unfilter(row_a[0], bytearray(row_a[1:]), prior_a, bpp)
        current_b = current_a if (row_a == row_b and prior_a == prior_b) else \
            unfilter(row_b[0], bytearray(row_b[1:]), prior_b, bpp)
        if current_a != current_b:
            for x in range(0, a.stride, bpp):
                gap = max(abs(current_a[x + k] - current_b[x + k]) for k in range(bpp))
                if gap:
                    different += 1
                    if gap > largest:
                        largest = gap
            if largest > tolerance:
                return Verdict(False, "row %d: a channel %d levels apart" % (y, largest), y)
            if different > limit:
                return Verdict(False, "%d pixels different by row %d (more than %d)" % (different, y, limit), y)
        prior_a, prior_b = current_a, current_b
    if different == 0:
        return Verdict(True, "the same pixels")
    return Verdict(True, "%d pixels at most %d levels apart" % (different, largest))


def git(root, *args):
    return subprocess.run(["git", "-C", root, *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120)


def keep(folder, against="HEAD"):
    """The `keep` command: returns the counts and prints the changed pictures and the summary line."""
    top = git(folder, "rev-parse", "--show-toplevel")
    if top.returncode != 0:
        print("screenshot-diff: %s is not in a git checkout; nothing kept" % folder)
        return {}
    root = top.stdout.decode().strip()
    counts = {"same bytes": 0, "kept": 0, "changed": 0, "new": 0, "unreadable": 0}
    names = sorted(name for name in os.listdir(folder) if name.lower().endswith(".png")
                   and os.path.isfile(os.path.join(folder, name)))
    for name in names:
        path = os.path.join(folder, name)
        relative = os.path.relpath(os.path.realpath(path), os.path.realpath(root)).replace(os.sep, "/")
        committed = git(root, "cat-file", "blob", "%s:%s" % (against, relative))
        if committed.returncode != 0:
            counts["new"] += 1
            continue
        with open(path, "rb") as handle:
            current = handle.read()
        if current == committed.stdout:
            counts["same bytes"] += 1
            continue
        try:
            verdict = compare(committed.stdout, current)
        except Unreadable as error:
            counts["unreadable"] += 1
            print("unreadable %s: %s" % (name, error))
            continue
        if verdict.same:
            with open(path, "wb") as handle:
                handle.write(committed.stdout)
            counts["kept"] += 1
        else:
            counts["changed"] += 1
            print("changed %s: %s" % (name, verdict.reason))
    print("screenshot-diff: of %d pictures, %d changed, %d new, %d kept as committed (the same within rendering noise),"
          " %d already the same bytes%s"
          % (len(names), counts["changed"], counts["new"], counts["kept"], counts["same bytes"],
             ", %d unreadable (left as new)" % counts["unreadable"] if counts["unreadable"] else ""))
    return counts


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    keep_parser = commands.add_parser("keep", help="put back the committed bytes of pictures that did not change")
    keep_parser.add_argument("folder")
    keep_parser.add_argument("--against", default="HEAD")
    compare_parser = commands.add_parser("compare", help="the verdict for two files")
    compare_parser.add_argument("old")
    compare_parser.add_argument("new")
    arguments = parser.parse_args(argv)
    if arguments.command == "keep":
        keep(arguments.folder, arguments.against)
        return 0
    with open(arguments.old, "rb") as handle:
        old = handle.read()
    with open(arguments.new, "rb") as handle:
        new = handle.read()
    try:
        verdict = compare(old, new)
    except Unreadable as error:
        print("unreadable: %s" % error)
        return 1
    print("%s: %s" % ("same" if verdict.same else "changed", verdict.reason))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
