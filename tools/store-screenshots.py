#!/usr/bin/env python3
"""Helpers for tools/store-screenshots.sh, the App Store screenshot run (docs/release/app-store-submission.md, section 4).

Standard library only, and Python 3.9 compatible: it runs on the python3 that comes with Xcode's command line tools. Run it
with `python3 -I`.

Subcommands:
  simulator      read `xcrun simctl list -j` on stdin and say which simulator to use for a device type, or how to create it
  collect        find the store set in an `xcrun xcresulttool export attachments` folder, check every shot (PNG, exact pixel
                 size, RGB without alpha: an alpha channel is removed when every pixel is opaque, and any transparency fails;
                 no two shots alike) and copy it to <out>/<locale>/<device>/<stop>.png
  contact-sheet  lay PNG thumbnails out in a grid as one PNG; fails on a blank shot
  selftest       check the PNG reading and writing, the alpha removal and the simulator choice on synthetic data

The store test (`UITests/StoreScreenshotTests.swift`) attaches one text manifest (`store-manifest`) and one screenshot per stop
and language (`store_<stop>_<language>`); the manifest lists every shot it means to take, so a shot that never arrived fails
the run instead of going missing quietly.
"""

import argparse
import hashlib
import json
import os
import re
import struct
import sys
import tempfile
import zlib

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
# Colour chunks kept when a shot is rewritten without its alpha channel; everything else ancillary is dropped (text, and
# Apple's private `iDOT`, whose offsets point into the old image data).
KEPT_CHUNKS = (b"iCCP", b"sRGB", b"gAMA", b"cHRM", b"cICP", b"pHYs")
MANIFEST_NAME = "store-manifest"
MANIFEST_HEADER = "# Longroad store screenshots v1"
# App Store Connect takes at most 10 screenshots per display size and locale.
MAX_SHOTS = 10
# A thumbnail with fewer distinct colours than this is a blank (black, white or one-colour) shot.
BLANK_COLOURS = 32
EXPORT_SUFFIX = r"_\d+_[0-9A-Fa-f-]{36}(\.[A-Za-z0-9]+)?$"


class Problem(Exception):
    """A check that failed; the message names the file and what is wrong."""


# MARK: - PNG reading and writing


def read_chunks(data, label):
    """The chunks of a PNG file as (type, payload) pairs, after checking the signature, every CRC, IHDR first and IEND last."""
    if not data.startswith(PNG_SIGNATURE):
        raise Problem(f"{label}: not a PNG file")
    chunks = []
    position = len(PNG_SIGNATURE)
    while position < len(data):
        if position + 8 > len(data):
            raise Problem(f"{label}: truncated chunk header")
        length, kind = struct.unpack(">I4s", data[position:position + 8])
        payload = data[position + 8:position + 8 + length]
        if len(payload) != length or position + 12 + length > len(data):
            raise Problem(f"{label}: truncated {kind!r} chunk")
        (crc,) = struct.unpack(">I", data[position + 8 + length:position + 12 + length])
        if zlib.crc32(kind + payload) & 0xFFFFFFFF != crc:
            raise Problem(f"{label}: bad CRC in {kind!r} chunk")
        chunks.append((kind, payload))
        position += 12 + length
        if kind == b"IEND":
            break
    if not chunks or chunks[0][0] != b"IHDR" or chunks[-1][0] != b"IEND":
        raise Problem(f"{label}: IHDR must come first and IEND last")
    return chunks


def header(chunks):
    """(width, height, bit depth, colour type, interlace) from IHDR."""
    width, height, depth, colour, compression, filtering, interlace = struct.unpack(">IIBBBBB", chunks[0][1])
    if compression != 0 or filtering != 0:
        raise Problem("unknown PNG compression or filter method")
    return width, height, depth, colour, interlace


def image_data(chunks, label):
    """The decompressed, still filtered scanlines."""
    try:
        return zlib.decompress(b"".join(payload for kind, payload in chunks if kind == b"IDAT"))
    except zlib.error as error:
        raise Problem(f"{label}: image data does not decompress ({error})") from None


def chunk(kind, payload):
    return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)


def encode_png(width, height, filtered_rgb, extra_chunks=(), depth=8):
    """An RGB PNG from filtered scanlines (each row: a filter-type byte and width × 3 samples of `depth` bits)."""
    ihdr = struct.pack(">IIBBBBB", width, height, depth, 2, 0, 0, 0)
    compressed = zlib.compress(bytes(filtered_rgb), 9)
    parts = [PNG_SIGNATURE, chunk(b"IHDR", ihdr)]
    parts.extend(chunk(kind, payload) for kind, payload in extra_chunks)
    step = 1 << 20
    for start in range(0, len(compressed), step):
        parts.append(chunk(b"IDAT", compressed[start:start + step]))
    parts.append(chunk(b"IEND", b""))
    return b"".join(parts)


def opaque_alpha_rows(width):
    """The filtered bytes of an alpha byte lane that is 255 everywhere, per filter type, for the first row and for the others.

    PNG filters work byte by byte against the same byte of the pixel to the left, above and above-left, so an all-255 alpha
    lane filters to fixed bytes (a 16-bit alpha has two such lanes). If a row's filtered alpha bytes equal these, its alpha is
    all ones throughout, row after row by induction; anything else means a pixel is not fully opaque.
    """
    rest = width - 1
    first = {
        0: b"\xff" * width,
        1: b"\xff" + b"\x00" * rest,
        2: b"\xff" * width,
        3: b"\xff" + b"\x80" * rest,
        4: b"\xff" + b"\x00" * rest,
    }
    other = {
        0: b"\xff" * width,
        1: b"\xff" + b"\x00" * rest,
        2: b"\x00" * width,
        3: b"\x80" + b"\x00" * rest,
        4: b"\x00" * width,
    }
    return first, other


def strip_opaque_alpha(raw, width, height, label, sample_bytes=1):
    """Filtered RGBA scanlines → filtered RGB scanlines, without unfiltering.

    Dropping the alpha bytes of a filtered RGBA row gives the filtered RGB row: each filter predicts a byte from the same byte
    of neighbouring pixels only. `sample_bytes` is 1 for 8-bit and 2 for 16-bit samples. Raises when any pixel is not fully
    opaque.
    """
    pixel = 4 * sample_bytes
    kept = 3 * sample_bytes
    stride = width * pixel
    first, other = opaque_alpha_rows(width)
    out = bytearray()
    for y in range(height):
        start = y * (stride + 1)
        kind = raw[start]
        if kind > 4:
            raise Problem(f"{label}: unknown filter type {kind} in row {y}")
        row = raw[start + 1:start + 1 + stride]
        expected = (first if y == 0 else other)[kind]
        if any(row[offset::pixel] != expected for offset in range(kept, pixel)):
            raise Problem(f"{label}: has transparent or translucent pixels (row {y}); App Store screenshots must be opaque")
        rgb = bytearray(width * kept)
        for offset in range(kept):
            rgb[offset::kept] = row[offset::pixel]
        out.append(kind)
        out += rgb
    return out


def unfilter(raw, width, height, channels):
    """Reconstructed pixels from filtered scanlines (non-interlaced); `channels` is the bytes per pixel."""
    stride = width * channels
    out = bytearray(height * stride)
    previous = bytearray(stride)
    position = 0
    for y in range(height):
        kind = raw[position]
        line = bytearray(raw[position + 1:position + 1 + stride])
        position += stride + 1
        if kind == 1:
            for i in range(channels, stride):
                line[i] = (line[i] + line[i - channels]) & 0xFF
        elif kind == 2:
            line = bytearray((a + b) & 0xFF for a, b in zip(line, previous))
        elif kind == 3:
            for i in range(stride):
                left = line[i - channels] if i >= channels else 0
                line[i] = (line[i] + ((left + previous[i]) >> 1)) & 0xFF
        elif kind == 4:
            for i in range(stride):
                if i >= channels:
                    a = line[i - channels]
                    c = previous[i - channels]
                else:
                    a = c = 0
                b = previous[i]
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                if pa <= pb and pa <= pc:
                    predictor = a
                elif pb <= pc:
                    predictor = b
                else:
                    predictor = c
                line[i] = (line[i] + predictor) & 0xFF
        elif kind != 0:
            raise Problem(f"unknown filter type {kind} in row {y}")
        out[y * stride:(y + 1) * stride] = line
        previous = line
    return out


def decode_rgb(path):
    """(width, height, 8-bit RGB bytes) of an 8- or 16-bit, non-interlaced PNG (grey, RGB, grey + alpha or RGBA; alpha is
    dropped, and 16-bit samples keep their high byte)."""
    with open(path, "rb") as handle:
        chunks = read_chunks(handle.read(), path)
    width, height, depth, colour, interlace = header(chunks)
    channels = {0: 1, 2: 3, 4: 2, 6: 4}.get(colour)
    if depth not in (8, 16) or channels is None or interlace != 0:
        raise Problem(f"{path}: needs an 8- or 16-bit, non-interlaced grey or RGB PNG (depth {depth}, colour type {colour})")
    sample_bytes = depth // 8
    pixels = unfilter(image_data(chunks, path), width, height, channels * sample_bytes)
    if sample_bytes == 2:
        pixels = pixels[0::2]
    if channels == 3:
        return width, height, pixels
    rgb = bytearray(width * height * 3)
    grey = pixels[0::channels]
    if colour in (0, 4):
        rgb[0::3] = grey
        rgb[1::3] = grey
        rgb[2::3] = grey
    else:
        rgb[0::3] = pixels[0::4]
        rgb[1::3] = pixels[1::4]
        rgb[2::3] = pixels[2::4]
    return width, height, rgb


# MARK: - Checking one shot


def checked_shot(data, label, width, height):
    """(PNG bytes to keep, note, content digest) for a shot that is a PNG of exactly width × height pixels, RGB without alpha
    (8-bit, or 16-bit as the simulator gave it). A fully opaque RGBA shot is rewritten as RGB; anything else raises."""
    chunks = read_chunks(data, label)
    got_width, got_height, depth, colour, interlace = header(chunks)
    if (got_width, got_height) != (width, height):
        raise Problem(f"{label}: {got_width} x {got_height} pixels, expected {width} x {height}")
    if depth not in (8, 16) or colour not in (2, 6) or interlace != 0:
        raise Problem(f"{label}: needs RGB or RGBA without interlacing (depth {depth}, colour type {colour}, interlace {interlace})")
    raw = image_data(chunks, label)
    sample_bytes = depth // 8
    channels = 3 if colour == 2 else 4
    expected_length = height * (width * channels * sample_bytes + 1)
    if len(raw) != expected_length:
        raise Problem(f"{label}: image data has {len(raw)} bytes, expected {expected_length}")
    if colour == 2:
        if any(kind == b"tRNS" for kind, _ in chunks):
            raise Problem(f"{label}: has a transparency chunk (tRNS)")
        return data, f"RGB, {depth}-bit", hashlib.sha256(raw).hexdigest()
    rgb = strip_opaque_alpha(raw, width, height, label, sample_bytes)
    kept = [(kind, payload) for kind, payload in chunks if kind in KEPT_CHUNKS]
    flattened = encode_png(width, height, rgb, kept, depth)
    return flattened, f"RGB, {depth}-bit (opaque alpha channel removed)", hashlib.sha256(rgb).hexdigest()


# MARK: - Subcommands


def version_key(text):
    return tuple(int(part) if part.isdigit() else 0 for part in re.split(r"[.\-]", text or "0"))


def plan_simulator(listing, name, device_type):
    """("use", udid, runtime name) for an available simulator called `name` on the newest iOS runtime that supports
    `device_type`, else ("create", device type identifier, runtime identifier, runtime name)."""
    types = [entry for entry in listing.get("devicetypes", []) if entry.get("name") == device_type]
    if not types:
        raise Problem(f"this Xcode has no '{device_type}' simulator type; update Xcode (Xcode 26 or later has it)")
    type_id = types[0]["identifier"]
    runtimes = []
    for runtime in listing.get("runtimes", []):
        is_ios = runtime.get("platform") == "iOS" or str(runtime.get("name", "")).startswith("iOS ")
        if not is_ios or not runtime.get("isAvailable", False):
            continue
        supported = runtime.get("supportedDeviceTypes")
        if supported is not None and type_id not in [entry.get("identifier") for entry in supported]:
            continue
        runtimes.append(runtime)
    if not runtimes:
        raise Problem(f"no installed iOS simulator runtime runs '{device_type}'; add one in Xcode > Settings > Components")
    runtime = max(runtimes, key=lambda entry: version_key(entry.get("version")))
    for device in listing.get("devices", {}).get(runtime["identifier"], []):
        same_type = device.get("deviceTypeIdentifier", type_id) == type_id
        if device.get("name") == name and same_type and device.get("isAvailable", True):
            return ("use", device["udid"], runtime.get("name", runtime["identifier"]))
    return ("create", type_id, runtime["identifier"], runtime.get("name", runtime["identifier"]))


def command_simulator(args):
    try:
        listing = json.load(sys.stdin)
        print("\t".join(plan_simulator(listing, args.name, args.device_type)))
    except (Problem, ValueError, KeyError) as error:
        print(f"store-screenshots: {error}", file=sys.stderr)
        return 1
    return 0


def exported_attachments(folder):
    """(suggested name, exported file path) of every attachment in an `xcresulttool export attachments` folder."""
    manifest_path = os.path.join(folder, "manifest.json")
    if not os.path.exists(manifest_path):
        raise Problem(f"{folder}: no manifest.json (did `xcrun xcresulttool export attachments` run?)")
    with open(manifest_path, encoding="utf-8") as handle:
        manifest = json.load(handle)
    found = []

    def walk(node):
        if isinstance(node, dict):
            if "exportedFileName" in node:
                name = node.get("suggestedHumanReadableName") or node["exportedFileName"]
                found.append((name, os.path.join(folder, node["exportedFileName"])))
            for value in node.values():
                walk(value)
        elif isinstance(node, list):
            for value in node:
                walk(value)

    walk(manifest)
    return found


def attachment_files(attachments, name):
    """The exported files of the attachments called `name` (xcresulttool suggests `<name>_<n>_<UUID>.<ext>`)."""
    pattern = re.compile(re.escape(name) + "(" + EXPORT_SUFFIX + r"|\.[A-Za-z0-9]+$|$)")
    return [path for suggested, path in attachments if pattern.match(os.path.basename(suggested))]


def parse_manifest(text):
    """[(attachment name, locale, stop)] from the store test's manifest."""
    lines = [line for line in text.splitlines() if line.strip()]
    if not lines or lines[0].strip() != MANIFEST_HEADER:
        raise Problem("the store manifest does not start with '" + MANIFEST_HEADER + "'")
    entries = []
    for line in lines[1:]:
        fields = line.split("\t")
        if len(fields) != 3 or not all(fields):
            raise Problem(f"bad store manifest line: {line!r}")
        entries.append(tuple(fields))
    if not entries:
        raise Problem("the store manifest lists no shot")
    return entries


def command_collect(args):
    problems = []
    try:
        attachments = exported_attachments(args.export)
        manifests = attachment_files(attachments, MANIFEST_NAME)
        if len(manifests) != 1:
            raise Problem(
                f"{args.export}: {len(manifests)} store manifests, expected 1 (was StoreScreenshotTests skipped, or did the "
                "UI test build fail?)"
            )
        with open(manifests[0], encoding="utf-8") as handle:
            entries = parse_manifest(handle.read())
    except (Problem, ValueError, OSError) as error:
        print(f"store-screenshots: {error}", file=sys.stderr)
        return 1
    wanted = set(args.locales.split(","))
    listed = {locale for _, locale, _ in entries}
    if listed != wanted:
        problems.append(f"the store test took locales {sorted(listed)}, expected {sorted(wanted)}")
    digests = {}
    counts = {}
    for name, locale, stop in entries:
        counts[locale] = counts.get(locale, 0) + 1
        files = attachment_files(attachments, name)
        label = f"{locale}/{args.device}/{stop}"
        if not files:
            problems.append(f"{label}: missing (no attachment '{name}'; the stop did not open, see the test log)")
            continue
        if len(files) > 1:
            problems.append(f"{label}: attached {len(files)} times")
            continue
        try:
            with open(files[0], "rb") as handle:
                data, note, digest = checked_shot(handle.read(), label, args.width, args.height)
        except Problem as error:
            problems.append(str(error))
            continue
        except OSError as error:
            problems.append(f"{label}: cannot read the exported file ({error})")
            continue
        if digest in digests:
            problems.append(f"{label}: the same picture as {digests[digest]}")
            continue
        digests[digest] = label
        folder = os.path.join(args.out, locale, args.device)
        os.makedirs(folder, exist_ok=True)
        with open(os.path.join(folder, stop + ".png"), "wb") as handle:
            handle.write(data)
        print(f"ok  {label}.png  {args.width} x {args.height}  {note}")
    for locale, count in sorted(counts.items()):
        if count > MAX_SHOTS:
            problems.append(f"{locale}: {count} shots; App Store Connect takes at most {MAX_SHOTS} per display size")
    for problem in problems:
        print(f"FAIL {problem}", file=sys.stderr)
    return 1 if problems else 0


def resample(width, height, rgb, target_height):
    """Nearest-neighbour scale to `target_height` (no change when the image is not taller)."""
    if height <= target_height:
        return width, height, rgb
    target_width = max(1, round(width * target_height / height))
    columns = [(x * width // target_width) * 3 + channel for x in range(target_width) for channel in range(3)]
    out = bytearray()
    for y in range(target_height):
        source = (y * height // target_height) * width * 3
        row = rgb[source:source + width * 3]
        out += bytes(row[i] for i in columns)
    return target_width, target_height, out


def command_contact_sheet(args):
    images = []
    problems = []
    for path in sorted(args.images):
        try:
            width, height, rgb = resample(*decode_rgb(path), args.height)
        except (Problem, OSError) as error:
            problems.append(str(error))
            continue
        colours = len({bytes(rgb[i:i + 3]) for i in range(0, len(rgb), 3)})
        if colours < BLANK_COLOURS:
            problems.append(f"{path}: looks blank ({colours} colours)")
        images.append((width, height, rgb))
    if not images and not problems:
        problems.append("no image to lay out")
    if problems:
        for problem in problems:
            print(f"FAIL {problem}", file=sys.stderr)
        return 1
    gutter = 24
    columns = min(args.columns, len(images))
    rows = (len(images) + columns - 1) // columns
    cell_width = max(width for width, _, _ in images)
    cell_height = max(height for _, height, _ in images)
    sheet_width = columns * cell_width + (columns + 1) * gutter
    sheet_height = rows * cell_height + (rows + 1) * gutter
    background = bytes((0xE6, 0xE4, 0xDF))
    canvas = bytearray(background * (sheet_width * sheet_height))
    for index, (width, height, rgb) in enumerate(images):
        left = gutter + (index % columns) * (cell_width + gutter) + (cell_width - width) // 2
        top = gutter + (index // columns) * (cell_height + gutter)
        for y in range(height):
            start = ((top + y) * sheet_width + left) * 3
            canvas[start:start + width * 3] = rgb[y * width * 3:(y + 1) * width * 3]
    stride = sheet_width * 3
    filtered = bytearray()
    for y in range(sheet_height):
        filtered.append(0)
        filtered += canvas[y * stride:(y + 1) * stride]
    with open(args.out, "wb") as handle:
        handle.write(encode_png(sheet_width, sheet_height, filtered))
    print(f"contact sheet {args.out}: {len(images)} shots, {sheet_width} x {sheet_height}")
    return 0


# MARK: - Self-test


def filter_rows(pixels, width, height, channels, kinds):
    """Filtered scanlines of raw pixels, row y with filter kinds[y % len(kinds)] (the reference for the self-test)."""
    stride = width * channels
    out = bytearray()
    previous = bytes(stride)
    for y in range(height):
        line = pixels[y * stride:(y + 1) * stride]
        kind = kinds[y % len(kinds)]
        out.append(kind)
        for i in range(stride):
            a = line[i - channels] if i >= channels else 0
            b = previous[i]
            c = previous[i - channels] if i >= channels else 0
            if kind == 0:
                value = line[i]
            elif kind == 1:
                value = line[i] - a
            elif kind == 2:
                value = line[i] - b
            elif kind == 3:
                value = line[i] - ((a + b) >> 1)
            else:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                value = line[i] - (a if pa <= pb and pa <= pc else b if pb <= pc else c)
            out.append(value & 0xFF)
        previous = line
    return out


def raw_png(width, height, colour, filtered, extra=(), depth=8):
    """A PNG from already filtered scanlines, with any colour type and depth (the self-test's inputs)."""
    ihdr = struct.pack(">IIBBBBB", width, height, depth, colour, 0, 0, 0)
    parts = [PNG_SIGNATURE, chunk(b"IHDR", ihdr)]
    parts.extend(chunk(kind, payload) for kind, payload in extra)
    parts.append(chunk(b"IDAT", zlib.compress(bytes(filtered))))
    parts.append(chunk(b"IEND", b""))
    return b"".join(parts)


def command_selftest(_args):
    """Runs the checks on synthetic data; the expected failures' messages are held back unless something goes wrong."""
    import contextlib
    import io

    held = io.StringIO()
    with contextlib.redirect_stdout(held), contextlib.redirect_stderr(held):
        failures = selftest_failures()
    for failure in failures:
        print(f"FAIL {failure}", file=sys.stderr)
    if failures:
        print(held.getvalue(), file=sys.stderr)
    print(f"selftest: {'failed' if failures else 'ok'}")
    return 1 if failures else 0


def selftest_failures():
    """The self-test's failed expectations (empty when everything holds)."""
    import random

    generator = random.Random(7)
    width, height = 13, 11
    rgb = bytes(generator.randrange(256) for _ in range(width * height * 3))
    rgba = bytearray(width * height * 4)
    rgba[0::4] = rgb[0::3]
    rgba[1::4] = rgb[1::3]
    rgba[2::4] = rgb[2::3]
    rgba[3::4] = b"\xff" * (width * height)
    profile = (b"sRGB", b"\x00")
    failures = []

    def expect(condition, message):
        if not condition:
            failures.append(message)

    # Every filter type, alone and mixed: the alpha is removed without unfiltering and the pixels survive exactly.
    for kinds in ([0], [1], [2], [3], [4], [0, 1, 2, 3, 4], [4, 3, 2, 1, 0]):
        png = raw_png(width, height, 6, filter_rows(bytes(rgba), width, height, 4, kinds), [profile, (b"iDOT", b"\x00" * 28)])
        data, note, _ = checked_shot(png, f"filters {kinds}", width, height)
        chunks = read_chunks(data, "flattened")
        expect(header(chunks)[3] == 2, f"filters {kinds}: not RGB after flattening")
        expect([kind for kind, _ in chunks] == [b"IHDR", b"sRGB", b"IDAT", b"IEND"], f"filters {kinds}: chunks {chunks}")
        expect(unfilter(image_data(chunks, "flattened"), width, height, 3) == bytearray(rgb), f"filters {kinds}: pixels changed")
        expect("removed" in note, f"filters {kinds}: note {note!r}")
        expect(unfilter(filter_rows(bytes(rgba), width, height, 4, kinds), width, height, 4) == rgba, f"unfilter {kinds}")

    # One translucent pixel anywhere fails, whatever the filter.
    for position in (0, 5, width * 4, width * height - 1):
        translucent = bytearray(rgba)
        translucent[position * 4 + 3] = 254
        for kinds in ([0], [1], [2], [3], [4]):
            png = raw_png(width, height, 6, filter_rows(bytes(translucent), width, height, 4, kinds))
            try:
                checked_shot(png, "translucent", width, height)
                failures.append(f"translucent pixel {position} with filters {kinds} passed")
            except Problem as error:
                expect("translucent" in str(error), f"translucent: {error}")

    # 16-bit samples: the same, with two alpha bytes per pixel; the contact sheet reads the high bytes.
    rgb16 = bytes(generator.randrange(256) for _ in range(width * height * 6))
    rgba16 = bytearray(width * height * 8)
    for offset in range(6):
        rgba16[offset::8] = rgb16[offset::6]
    rgba16[6::8] = b"\xff" * (width * height)
    rgba16[7::8] = b"\xff" * (width * height)
    for kinds in ([0, 1, 2, 3, 4], [4, 4, 3]):
        png = raw_png(width, height, 6, filter_rows(bytes(rgba16), width, height, 8, kinds), depth=16)
        data, note, _ = checked_shot(png, f"16-bit {kinds}", width, height)
        chunks = read_chunks(data, "flattened 16-bit")
        expect(header(chunks)[2:4] == (16, 2), f"16-bit {kinds}: header {header(chunks)}")
        expect(unfilter(image_data(chunks, "16"), width, height, 6) == bytearray(rgb16), f"16-bit {kinds}: pixels changed")
        translucent16 = bytearray(rgba16)
        translucent16[(width * height // 2) * 8 + 7] = 0xFE
        try:
            checked_shot(raw_png(width, height, 6, filter_rows(bytes(translucent16), width, height, 8, kinds), depth=16), "t16", width, height)
            failures.append(f"16-bit translucent pixel with filters {kinds} passed")
        except Problem:
            pass
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "16.png")
        with open(path, "wb") as handle:
            handle.write(raw_png(width, height, 2, filter_rows(rgb16, width, height, 6, [4, 1]), depth=16))
        expect(decode_rgb(path)[2] == bytearray(rgb16[0::2]), "16-bit decode")

    # An RGB shot passes unchanged; a wrong size, a tRNS chunk, a bad CRC, a JPEG, missing image data and 4-bit data fail.
    rgb_png = raw_png(width, height, 2, filter_rows(rgb, width, height, 3, [1, 4]))
    expect(checked_shot(rgb_png, "rgb", width, height)[0] == rgb_png, "an RGB shot was rewritten")
    broken = bytearray(rgb_png)
    broken[40] ^= 0xFF
    cases = [
        ("size", rgb_png, width + 1, height),
        ("tRNS", raw_png(width, height, 2, filter_rows(rgb, width, height, 3, [0]), [(b"tRNS", b"\x00\x00\x00\x00\x00\x00")]), width, height),
        ("crc", bytes(broken), width, height),
        ("jpeg", b"\xff\xd8\xff\xe0" + rgb_png, width, height),
        ("no data", PNG_SIGNATURE + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) + chunk(b"IEND", b""), width, height),
        ("4-bit", raw_png(width, height, 0, b"", depth=4), width, height),
    ]
    for label, data, expected_width, expected_height in cases:
        try:
            checked_shot(data, label, expected_width, expected_height)
            failures.append(f"{label}: passed")
        except Problem:
            pass

    # The simulator choice: the newest iOS runtime that supports the type; an existing device by name is reused.
    type_id = "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max"
    listing = {
        "devicetypes": [{"name": "iPhone 17 Pro Max", "identifier": type_id}],
        "runtimes": [
            {"identifier": "rt-26-0", "name": "iOS 26.0", "version": "26.0", "platform": "iOS", "isAvailable": True,
             "supportedDeviceTypes": [{"identifier": type_id}]},
            {"identifier": "rt-26-2", "name": "iOS 26.2", "version": "26.2", "platform": "iOS", "isAvailable": True,
             "supportedDeviceTypes": [{"identifier": type_id}]},
            {"identifier": "rt-27-0", "name": "iOS 27.0", "version": "27.0", "platform": "iOS", "isAvailable": False},
            {"identifier": "rt-watch", "name": "watchOS 26.0", "version": "26.0", "platform": "watchOS", "isAvailable": True},
        ],
        "devices": {"rt-26-0": [{"name": "Store", "udid": "OLD", "isAvailable": True}]},
    }
    expect(plan_simulator(listing, "Store", "iPhone 17 Pro Max") == ("create", type_id, "rt-26-2", "iOS 26.2"), "plan: create")
    listing["devices"]["rt-26-2"] = [{"name": "Store", "udid": "NEW", "isAvailable": True}]
    expect(plan_simulator(listing, "Store", "iPhone 17 Pro Max") == ("use", "NEW", "iOS 26.2"), "plan: use")
    for device_type in ("iPhone 99",):
        try:
            plan_simulator(listing, "Store", device_type)
            failures.append("plan: unknown type passed")
        except Problem:
            pass

    # Manifest and attachment names, the collect step end to end, and the contact sheet.
    expect(parse_manifest(MANIFEST_HEADER + "\nstore_01-home_en\ten-US\t01-home\n") == [("store_01-home_en", "en-US", "01-home")], "manifest")
    attachments = [("store_01-home_en_0_0A1B2C3D-0000-4000-8000-000000000000.png", "a.png"), ("store_01-home_en_2_0A1B2C3D-0000-4000-8000-000000000001.png", "b.png"),
                   ("store_01-home_enx_0_0A1B2C3D-0000-4000-8000-000000000000.png", "c.png")]
    expect(attachment_files(attachments, "store_01-home_en") == ["a.png", "b.png"], "attachment names")
    with tempfile.TemporaryDirectory() as folder:
        export = os.path.join(folder, "export")
        os.makedirs(export)
        entries = [("store-manifest_0_0A1B2C3D-0000-4000-8000-00000000000A.txt", "m.txt")]
        manifest_lines = [MANIFEST_HEADER]
        stops = ["01-home", "02-rain"]
        for index, stop in enumerate(stops):
            shifted = bytearray(rgba)
            shifted[0] = index
            name = f"store_{stop}_en"
            manifest_lines.append(f"{name}\ten-US\t{stop}")
            with open(os.path.join(export, f"{index}.png"), "wb") as handle:
                handle.write(raw_png(width, height, 6, filter_rows(bytes(shifted), width, height, 4, [index, 4])))
            entries.append((f"{name}_0_0A1B2C3D-0000-4000-8000-00000000000{index}.png", f"{index}.png"))
        with open(os.path.join(export, "m.txt"), "w", encoding="utf-8") as handle:
            handle.write("\n".join(manifest_lines) + "\n")
        with open(os.path.join(export, "manifest.json"), "w", encoding="utf-8") as handle:
            json.dump([{"testIdentifier": "StoreScreenshotTests/testStoreSet()", "attachments": [
                {"exportedFileName": exported, "suggestedHumanReadableName": suggested} for suggested, exported in entries]}], handle)
        out = os.path.join(folder, "out")
        collect = argparse.Namespace(export=export, device="Phone", width=width, height=height, locales="en-US", out=out)
        expect(command_collect(collect) == 0, "collect: failed")
        written = sorted(os.listdir(os.path.join(out, "en-US", "Phone")))
        expect(written == ["01-home.png", "02-rain.png"], f"collect wrote {written}")
        expect(command_collect(argparse.Namespace(**{**vars(collect), "width": width + 1, "out": os.path.join(folder, "bad")})) == 1, "collect: wrong size passed")
        expect(command_collect(argparse.Namespace(**{**vars(collect), "locales": "en-US,zh-Hans", "out": os.path.join(folder, "bad2")})) == 1, "collect: missing locale passed")
        os.remove(os.path.join(export, "1.png"))
        expect(command_collect(argparse.Namespace(**{**vars(collect), "out": os.path.join(folder, "bad3")})) == 1, "collect: missing shot passed")
        sheet = os.path.join(folder, "sheet.png")
        shots = [os.path.join(out, "en-US", "Phone", name) for name in written]
        expect(command_contact_sheet(argparse.Namespace(out=sheet, images=shots, columns=4, height=8)) == 0, "contact sheet failed")
        sheet_width, sheet_height, _ = decode_rgb(sheet)
        expect((sheet_width, sheet_height) == (2 * 9 + 3 * 24, 8 + 2 * 24), f"contact sheet {sheet_width} x {sheet_height}")
        blank = os.path.join(folder, "blank.png")
        with open(blank, "wb") as handle:
            handle.write(raw_png(width, height, 2, filter_rows(bytes(width * height * 3), width, height, 3, [0])))
        expect(command_contact_sheet(argparse.Namespace(out=sheet, images=[blank], columns=4, height=64)) == 1, "a blank shot passed")
    return failures


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    simulator = commands.add_parser("simulator", help="choose the simulator for a device type (`xcrun simctl list -j` on stdin)")
    simulator.add_argument("--name", required=True, help="the simulator's name, created when missing")
    simulator.add_argument("--device-type", required=True, help="the device type's name, for example 'iPhone 17 Pro Max'")
    simulator.set_defaults(run=command_simulator)
    collect = commands.add_parser("collect", help="check the exported shots of one device and copy them into place")
    collect.add_argument("--export", required=True, help="the `xcresulttool export attachments` folder")
    collect.add_argument("--device", required=True, help="the device folder name, for example iPhone-17-Pro-Max")
    collect.add_argument("--width", type=int, required=True)
    collect.add_argument("--height", type=int, required=True)
    collect.add_argument("--locales", required=True, help="the expected App Store locales, comma-separated (en-US,zh-Hans)")
    collect.add_argument("--out", required=True, help="writes <out>/<locale>/<device>/<stop>.png")
    collect.set_defaults(run=command_collect)
    sheet = commands.add_parser("contact-sheet", help="lay PNG files out in a grid, in file-name order")
    sheet.add_argument("--out", required=True)
    sheet.add_argument("--columns", type=int, default=4)
    sheet.add_argument("--height", type=int, default=640, help="thumbnail height in pixels (taller images are scaled down)")
    sheet.add_argument("images", nargs="+")
    sheet.set_defaults(run=command_contact_sheet)
    selftest = commands.add_parser("selftest", help="run the self-test on synthetic data")
    selftest.set_defaults(run=command_selftest)
    args = parser.parse_args()
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main())
