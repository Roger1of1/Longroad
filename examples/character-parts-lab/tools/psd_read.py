#!/usr/bin/env python3
"""Read the layers of a Photoshop file (PSD) with the standard library and NumPy only: no psd-tools (the owner does not add
third-party packages, CLAUDE.md).

    from psd_read import read_psd
    psd = read_psd("longroad-body.psd")
    for layer in psd.descendants():          # back to front, groups before their children
        print(layer.path, layer.kind, layer.visible, layer.box)
    rgba, box = layer.composite()            # a group's visible children composited; a pixel layer's own pixels
    flat = psd.flat()                        # the merged image the file carries (the canvas), or None

    python3 examples/character-parts-lab/tools/psd_read.py file.psd   # list the layers

What it reads: version 1 PSD (and version 2 PSB) in 8-bit RGB or grayscale; each layer's pixels from raw, RLE (PackBits) or ZIP
channel data (with or without prediction); the layer's place on the canvas (top, left, bottom, right); its name (the Unicode name
block `luni` when present, else the Pascal name in the system's legacy encoding); the hidden flag; opacity, blend mode and
clipping; the user mask (applied to alpha); the group tree from the section dividers (`lsct` / `lsdk`); and the name of the colour
profile the file carries (`Psd.icc_name`: Procreate exports "Display P3"). Groups composite their
visible children with Normal or Multiply blending, opacity and clipping masks; other blend modes draw as Normal and are reported in
`Layer.warnings`. Not read: 16- and 32-bit files, CMYK and Lab, adjustment layers' effects, layer styles, vector and smart objects
beyond their rendered pixels. Build-time tool, never shipped.
"""
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

# Section divider types (the `lsct` block): 1 and 2 open a group (open or closed folder) and carry its name; 3 is the bounding
# divider that ends a group (it comes first in the file, which stores layers back to front)
GROUP_OPEN, GROUP_CLOSED, GROUP_END = 1, 2, 3
SUPPORTED_BLENDS = {"norm": "normal", "mul ": "multiply", "pass": "pass through"}


class PsdError(ValueError):
    pass


class Reader:
    def __init__(self, data):
        self.d, self.p = data, 0

    def take(self, n):
        if n < 0 or self.p + n > len(self.d):
            raise PsdError(f"file ends early (wanted {n} bytes at {self.p} of {len(self.d)})")
        b = self.d[self.p:self.p + n]
        self.p += n
        return b

    def u8(self): return self.take(1)[0]
    def u16(self): return struct.unpack(">H", self.take(2))[0]
    def i16(self): return struct.unpack(">h", self.take(2))[0]
    def u32(self): return struct.unpack(">I", self.take(4))[0]
    def i32(self): return struct.unpack(">i", self.take(4))[0]
    def u64(self): return struct.unpack(">Q", self.take(8))[0]


def unpackbits(src, size):
    """PackBits (Apple RLE) as PSD uses it: a header n; 0..127: n + 1 literal bytes; -127..-1: the next byte 1 - n times; -128: skip."""
    out, i, n_src = bytearray(), 0, len(src)
    while i < n_src and len(out) < size:
        n = src[i]
        i += 1
        if n < 128:
            out += src[i:i + n + 1]
            i += n + 1
        elif n > 128:
            out += src[i:i + 1] * (257 - n)
            i += 1
    if len(out) < size:
        raise PsdError(f"RLE row decodes to {len(out)} bytes, expected {size}")
    return bytes(out[:size])


def decode_channel(r, comp, w, h, psb, data_len=None):
    """One channel's pixels (h, w) uint8 from the reader at its data (after the compression word)."""
    if w <= 0 or h <= 0:
        if data_len:
            r.take(data_len)
        return np.zeros((max(h, 0), max(w, 0)), np.uint8)
    if comp == 0:
        return np.frombuffer(r.take(w * h), np.uint8).reshape(h, w)
    if comp == 1:
        counts = [r.u32() if psb else r.u16() for _ in range(h)]
        rows = [unpackbits(r.take(c), w) for c in counts]
        return np.frombuffer(b"".join(rows), np.uint8).reshape(h, w)
    if comp in (2, 3):
        if data_len is None:
            raise PsdError("ZIP data needs its length")
        a = np.frombuffer(zlib.decompress(r.take(data_len)), np.uint8)[:w * h].reshape(h, w)
        if comp == 3:   # prediction: each byte is the difference from its left neighbour
            a = np.cumsum(a.astype(np.uint16), axis=1, dtype=np.uint16).astype(np.uint8)
        return a
    raise PsdError(f"unknown compression {comp}")


class Layer:
    """A pixel layer or a group. Coordinates are canvas pixels; box = (left, top, right, bottom)."""

    def __init__(self):
        self.name, self.kind, self.visible = "", "pixel", True
        self.opacity, self.blend, self.clipping = 255, "norm", False
        self.top = self.left = self.bottom = self.right = 0
        self.channels, self.mask, self.children, self.parent = {}, None, [], None
        self.warnings = []
        self.divider = 0

    @property
    def box(self):
        return (self.left, self.top, self.right, self.bottom)

    @property
    def path(self):
        names, l = [], self
        while l is not None:
            names.append(l.name)
            l = l.parent
        return "/".join(reversed(names))

    def descendants(self):
        for c in self.children:
            yield c
            yield from c.descendants()

    def rgba(self):
        """The layer's own pixels as (h, w, 4) uint8 in its box, the user mask applied to alpha. Grayscale files give r = g = b."""
        w, h = self.right - self.left, self.bottom - self.top
        if w <= 0 or h <= 0:
            return np.zeros((0, 0, 4), np.uint8)
        c = self.channels
        if 0 in c and 1 in c and 2 in c:
            rgb = [c[0], c[1], c[2]]
        elif 0 in c:
            rgb = [c[0]] * 3
        else:
            rgb = [np.zeros((h, w), np.uint8)] * 3
        alpha = c.get(-1, np.full((h, w), 255, np.uint8))
        if self.mask is not None:
            alpha = (alpha.astype(np.uint16) * self.mask_in_box() // 255).astype(np.uint8)
        return np.dstack(rgb + [alpha])

    def mask_in_box(self):
        """The user mask (channel -2) over the layer's box: its own rectangle, the mask's default colour outside it."""
        m = self.mask
        w, h = self.right - self.left, self.bottom - self.top
        out = np.full((h, w), m["default"], np.uint16)
        x0, y0 = max(m["left"], self.left), max(m["top"], self.top)
        x1, y1 = min(m["right"], self.right), min(m["bottom"], self.bottom)
        if x1 > x0 and y1 > y0:
            out[y0 - self.top:y1 - self.top, x0 - self.left:x1 - self.left] = \
                m["pixels"][y0 - m["top"]:y1 - m["top"], x0 - m["left"]:x1 - m["left"]]
        return out

    def composite(self, include_hidden=False):
        """(rgba uint8 (h, w, 4), box) of what this layer shows on its own: a pixel layer's pixels (opacity applied), a group's
        children composited back to front (hidden children skipped unless include_hidden). An empty result has box None."""
        if self.kind == "pixel":
            a = self.rgba()
            if self.opacity < 255 and a.size:
                a = a.copy()
                a[..., 3] = (a[..., 3].astype(np.uint16) * self.opacity // 255).astype(np.uint8)
            return (a, self.box) if a.size else (a, None)
        a, box = composite_layers(self.children, include_hidden)
        if self.opacity < 255 and a.size:
            a = a.copy()
            a[..., 3] = (a[..., 3].astype(np.uint16) * self.opacity // 255).astype(np.uint8)
        return a, box


def inline_pass_through(layers, include_hidden):
    """The layers to composite in one stack: a pass-through group's children join the stack in its place (Photoshop's default for
    groups), so a Multiply layer inside it darkens what is under the group; other groups composite on their own first."""
    out = []
    for l in layers:
        if not (l.visible or include_hidden):
            continue
        if l.kind == "group" and l.blend == "pass" and l.opacity == 255:
            out += inline_pass_through(l.children, include_hidden)
        else:
            out.append(l)
    return out


def composite_layers(layers, include_hidden=False):
    """Back-to-front compositing of layers (premultiplied float), cropped to the union of their boxes."""
    shown = inline_pass_through(layers, include_hidden)
    boxes = []
    for l in shown:
        if l.kind == "pixel" and l.right > l.left and l.bottom > l.top:
            boxes.append(l.box)
        elif l.kind == "group":
            for d in l.descendants():
                if d.kind == "pixel" and d.right > d.left and d.bottom > d.top:
                    boxes.append(d.box)
    if not boxes:
        return np.zeros((0, 0, 4), np.uint8), None
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    acc = np.zeros((y1 - y0, x1 - x0, 4), np.float64)
    base_alpha = None   # the alpha of the last unclipped layer, for clipping masks
    for l in shown:
        a, box = l.composite(include_hidden)
        layer = np.zeros_like(acc)
        if box is not None and a.size:
            f = a.astype(np.float64) / 255.0
            f[..., :3] *= f[..., 3:4]
            layer[box[1] - y0:box[3] - y0, box[0] - x0:box[2] - x0] = f
        if l.clipping and base_alpha is not None:
            layer *= base_alpha[..., None]
        elif not l.clipping:
            base_alpha = layer[..., 3].copy()
        if l.blend == "mul ":
            # Multiply, premultiplied: colour = src * dst + src * (1 - dst_a) + dst * (1 - src_a); alpha as source over
            alpha = layer[..., 3] + acc[..., 3] * (1 - layer[..., 3])
            acc = layer * acc + layer * (1 - acc[..., 3:4]) + acc * (1 - layer[..., 3:4])
            acc[..., 3] = alpha
        else:
            acc = layer + acc * (1 - layer[..., 3:4])
    al = acc[..., 3:4]
    rgb = np.where(al > 0, acc[..., :3] / np.maximum(al, 1e-12), 0)
    out = np.round(np.clip(np.concatenate([rgb, al], axis=2), 0, 1) * 255).astype(np.uint8)
    return out, (x0, y0, x1, y1)


class Psd:
    def __init__(self):
        self.width = self.height = self.depth = self.mode = self.n_channels = 0
        self.version = 1
        self.icc_name = None   # the colour profile's description, when the file carries one ("Display P3" from Procreate)
        self.root = Layer()
        self.root.kind, self.root.name = "group", ""
        self._flat = None

    @property
    def layers(self):
        return self.root.children

    def descendants(self):
        return self.root.descendants()

    def flat(self):
        """The merged image the file carries, (h, w, 4) uint8 (alpha 255 when it has none), or None when the file has none."""
        return self._flat


def read_layer_record(r, psb):
    L = Layer()
    L.top, L.left, L.bottom, L.right = r.i32(), r.i32(), r.i32(), r.i32()
    n = r.u16()
    L._chan = [(r.i16(), r.u64() if psb else r.u32()) for _ in range(n)]
    if r.take(4) != b"8BIM":
        raise PsdError("bad blend mode signature in a layer record")
    L.blend = r.take(4).decode("latin-1")
    L.opacity, L.clipping, flags = r.u8(), r.u8() == 1, r.u8()
    r.u8()   # filler
    L.visible = not (flags & 0x02)
    if L.blend not in SUPPORTED_BLENDS:
        L.warnings.append(f"blend mode '{L.blend.strip()}' drawn as normal")
    extra = r.u32()
    end = r.p + extra
    mlen = r.u32()
    if mlen:
        mp = r.p
        mt, ml, mb, mr = r.i32(), r.i32(), r.i32(), r.i32()
        default = r.u8()
        mflags = r.u8()
        L._mask = {"top": mt, "left": ml, "bottom": mb, "right": mr, "default": default, "disabled": bool(mflags & 0x02)}
        r.p = mp + mlen
    else:
        L._mask = None
    blen = r.u32()
    r.take(blen)
    nlen = r.u8()
    pascal = r.take(nlen)
    r.take((4 - (nlen + 1) % 4) % 4)
    L.name = pascal.decode("mac_roman", errors="replace")
    while r.p + 12 <= end:
        sig = r.take(4)
        if sig not in (b"8BIM", b"8B64"):
            break
        key = r.take(4).decode("latin-1")
        long_keys = {"LMsk", "Lr16", "Lr32", "Layr", "Mt16", "Mt32", "Mtrn", "Alph", "FMsk", "lnk2", "FEid", "FXid", "PxSD"}
        blk = r.u64() if (psb and key in long_keys) else r.u32()
        bp = r.p
        if key == "luni":
            cnt = r.u32()
            L.name = r.take(cnt * 2).decode("utf-16-be").rstrip("\x00")
        elif key in ("lsct", "lsdk"):
            L.divider = r.u32()
            if blk >= 12 and r.take(4) == b"8BIM":
                L.blend = r.take(4).decode("latin-1")
        r.p = bp + blk
        for pad in (0, 1, 2, 3):   # blocks are padded to an even (some writers: four-byte) length
            if r.d[r.p + pad:r.p + pad + 4] in (b"8BIM", b"8B64"):
                r.p += pad
                break
    r.p = end
    return L


def icc_name(resources):
    """The description of the colour profile the file carries (image resource 1039, an ICC profile's `desc` tag, version 2 `desc`
    or version 4 `mluc`), e.g. "Display P3" from Procreate or "sRGB IEC61966-2.1"; None when it has none or it cannot be read."""
    p = 0
    try:
        while p + 12 <= len(resources) and resources[p:p + 4] == b"8BIM":
            rid, n = struct.unpack(">H", resources[p + 4:p + 6])[0], resources[p + 6]
            q = p + 7 + n + ((1 + n) % 2)
            size = struct.unpack(">I", resources[q:q + 4])[0]
            body = resources[q + 4:q + 4 + size]
            if rid == 1039 and len(body) > 132:
                for k in range(struct.unpack(">I", body[128:132])[0]):
                    sig, o, s = struct.unpack(">4sII", body[132 + 12 * k:144 + 12 * k])
                    if sig != b"desc":
                        continue
                    t = body[o:o + s]
                    if t[:4] == b"desc":
                        return t[12:12 + struct.unpack(">I", t[8:12])[0]].rstrip(b"\0").decode("latin-1")
                    if t[:4] == b"mluc":
                        length, at = struct.unpack(">II", t[20:28])
                        return t[at:at + length].decode("utf-16-be")
            p = q + 4 + size + size % 2
    except (struct.error, UnicodeDecodeError, IndexError):
        return None
    return None


def read_psd(path):
    """Read a PSD (or PSB) file: the canvas size, its colour profile's name (`icc_name`) and the layer tree with every layer's
    pixels."""
    data = Path(path).read_bytes()
    r = Reader(data)
    if r.take(4) != b"8BPS":
        raise PsdError(f"{path}: not a Photoshop file")
    psd = Psd()
    psd.version = r.u16()
    if psd.version not in (1, 2):
        raise PsdError(f"{path}: unknown version {psd.version}")
    psb = psd.version == 2
    r.take(6)
    psd.n_channels, psd.height, psd.width, psd.depth, psd.mode = r.u16(), r.u32(), r.u32(), r.u16(), r.u16()
    if psd.depth != 8:
        raise PsdError(f"{path}: {psd.depth}-bit channels; export 8-bit (Procreate: Share, PSD)")
    if psd.mode not in (1, 3):
        raise PsdError(f"{path}: colour mode {psd.mode}; export RGB")
    r.take(r.u32())          # colour mode data
    psd.icc_name = icc_name(r.take(r.u32()))   # image resources: only the colour profile's name is read
    lm_len = r.u64() if psb else r.u32()
    lm_end = r.p + lm_len
    records = []
    if lm_len:
        li_len = r.u64() if psb else r.u32()
        li_end = r.p + li_len
        if li_len:
            count = abs(r.i16())
            records = [read_layer_record(r, psb) for _ in range(count)]
            for L in records:
                h, w = L.bottom - L.top, L.right - L.left
                for cid, clen in L._chan:
                    start = r.p
                    comp = r.u16()
                    if cid == -2 and L._mask is not None:
                        m = L._mask
                        mh, mw = m["bottom"] - m["top"], m["right"] - m["left"]
                        px = decode_channel(r, comp, mw, mh, psb, clen - 2)
                        if not m["disabled"]:
                            L.mask = dict(m, pixels=px)
                    elif cid < -1:
                        r.take(clen - 2)   # the real user mask or vector masks: not used
                    else:
                        L.channels[cid] = decode_channel(r, comp, w, h, psb, clen - 2)
                    r.p = start + clen
        r.p = li_end
    r.p = lm_end
    build_tree(psd, records)
    psd._flat = read_flat(r, psd, psb)
    return psd


def build_tree(psd, records):
    """Records come back to front; a group's bounding divider (type 3) comes before its children and the group's own record
    (type 1 or 2, with the name) after them."""
    pending = [[]]
    for L in records:
        if L.divider == GROUP_END:
            pending.append([])
        elif L.divider in (GROUP_OPEN, GROUP_CLOSED):
            kids = pending.pop() if len(pending) > 1 else []
            L.kind = "group"
            L.children = kids
            for k in kids:
                k.parent = L
            pending[-1].append(L)
        else:
            pending[-1].append(L)
    while len(pending) > 1:   # an unclosed group: its children stay at the level above
        kids = pending.pop()
        pending[-1].extend(kids)
    psd.root.children = pending[0]
    for k in psd.root.children:
        k.parent = None


def read_flat(r, psd, psb):
    if r.p + 2 > len(r.d):
        return None
    comp = r.u16()
    w, h, n = psd.width, psd.height, psd.n_channels
    try:
        if comp == 1:
            counts = [r.u32() if psb else r.u16() for _ in range(h * n)]
            planes = []
            for c in range(n):
                rows = [unpackbits(r.take(counts[c * h + y]), w) for y in range(h)]
                planes.append(np.frombuffer(b"".join(rows), np.uint8).reshape(h, w))
        elif comp == 0:
            planes = [np.frombuffer(r.take(w * h), np.uint8).reshape(h, w) for _ in range(n)]
        else:
            raw = zlib.decompress(r.d[r.p:])
            planes = [np.frombuffer(raw[c * w * h:(c + 1) * w * h], np.uint8).reshape(h, w) for c in range(n)]
    except PsdError:
        return None
    if psd.mode == 1:
        planes = [planes[0]] * 3 + planes[1:2]
    alpha = planes[3] if len(planes) > 3 else np.full((h, w), 255, np.uint8)
    return np.dstack(planes[:3] + [alpha])


def main(argv):
    if len(argv) != 1:
        sys.exit("usage: psd_read.py file.psd")
    psd = read_psd(argv[0])
    profile = f", colour profile {psd.icc_name}" if psd.icc_name else ""
    print(f"{argv[0]}: {psd.width} x {psd.height}{profile}, {sum(1 for _ in psd.descendants())} layers (back to front)")
    for l in psd.descendants():
        depth = l.path.count("/")
        flag = "" if l.visible else "  (hidden)"
        box = "" if l.kind == "group" else f"  {l.box}"
        print(f"  {'  ' * depth}{l.name or '(unnamed)'}  [{l.kind}]{box}{flag}" + "".join(f"  ! {w}" for w in l.warnings))


if __name__ == "__main__":
    main(sys.argv[1:])
