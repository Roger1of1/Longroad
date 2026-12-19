"""Small image operations for the option D tools (tools/optd/), with NumPy and Pillow only.

Images are float arrays in [0, 1], indexed [y, x] (and [y, x, channel]). Continuous coordinates put pixel centres on the integers:
pixel (i, j) covers [j - 0.5, j + 0.5] x [i - 0.5, i + 0.5].
"""
import numpy as np
from PIL import Image


# ---------- colour ----------

def srgb_to_lab(rgb):
    """sRGB in [0, 1] (..., 3) -> CIE L*a*b* (D65)."""
    c = np.asarray(rgb, np.float64)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    M = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
    xyz = lin @ M.T / np.array([0.95047, 1.0, 1.08883])
    e = 216 / 24389
    f = np.where(xyz > e, np.cbrt(xyz), (24389 / 27 * xyz + 16) / 116)
    L = 116 * f[..., 1] - 16
    a = 500 * (f[..., 0] - f[..., 1])
    b = 200 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1)


def delta_e(lab1, lab2):
    """CIE76 colour difference."""
    return np.sqrt(((lab1 - lab2) ** 2).sum(axis=-1))


# ---------- filters ----------

def _kernel(sigma):
    r = max(1, int(np.ceil(3 * sigma)))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    return k / k.sum(), r


def blur(a, sigma):
    """Separable Gaussian blur with edge padding, (H, W) or (H, W, C)."""
    if sigma <= 0:
        return a.copy()
    k, r = _kernel(sigma)
    a = np.asarray(a, np.float64)
    out = np.pad(a, [(r, r), (0, 0)] + [(0, 0)] * (a.ndim - 2), mode="edge")
    acc = sum(k[i] * out[i:i + a.shape[0]] for i in range(2 * r + 1))
    out = np.pad(acc, [(0, 0), (r, r)] + [(0, 0)] * (a.ndim - 2), mode="edge")
    return sum(k[i] * out[:, i:i + a.shape[1]] for i in range(2 * r + 1))


def downsample2(a):
    """2 x 2 box average (an odd last row or column is dropped). Pixel centres: x_small = (x + 0.5) / 2 - 0.5."""
    h, w = a.shape[0] // 2 * 2, a.shape[1] // 2 * 2
    a = a[:h, :w]
    return 0.25 * (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2])


def gradients(a):
    """Central differences (one-sided at the border), d/dx and d/dy."""
    gx = np.zeros_like(a)
    gy = np.zeros_like(a)
    gx[:, 1:-1] = 0.5 * (a[:, 2:] - a[:, :-2])
    gx[:, 0] = a[:, 1] - a[:, 0]
    gx[:, -1] = a[:, -1] - a[:, -2]
    gy[1:-1] = 0.5 * (a[2:] - a[:-2])
    gy[0] = a[1] - a[0]
    gy[-1] = a[-1] - a[-2]
    return gx, gy


# ---------- sampling ----------

def sample_bilinear(img, xs, ys):
    """img (H, W[, C]) at float coordinates -> values and a validity mask (inside the image)."""
    h, w = img.shape[:2]
    valid = (xs >= 0) & (xs <= w - 1) & (ys >= 0) & (ys <= h - 1)
    x = np.clip(xs, 0, w - 1.000001)
    y = np.clip(ys, 0, h - 1.000001)
    x0 = np.floor(x).astype(np.int64)
    y0 = np.floor(y).astype(np.int64)
    fx = x - x0
    fy = y - y0
    if img.ndim == 3:
        fx = fx[..., None]
        fy = fy[..., None]
    v = (img[y0, x0] * (1 - fx) * (1 - fy) + img[y0, x0 + 1] * fx * (1 - fy) + img[y0 + 1, x0] * (1 - fx) * fy
         + img[y0 + 1, x0 + 1] * fx * fy)
    return v, valid


def _cubic_weights(t):
    """Keys' cubic convolution (a = -0.5, Catmull-Rom) weights for the taps at -1, 0, 1, 2 of a fraction t."""
    a = -0.5
    def w(d):
        d = np.abs(d)
        return np.where(d <= 1, (a + 2) * d ** 3 - (a + 3) * d ** 2 + 1,
                        np.where(d < 2, a * d ** 3 - 5 * a * d ** 2 + 8 * a * d - 4 * a, 0.0))
    return [w(t + 1), w(t), w(1 - t), w(2 - t)]


def sample_cubic(img, xs, ys, fill=None):
    """img (H, W, C) at float coordinates with cubic convolution; outside the image -> fill (default: edge values)."""
    h, w = img.shape[:2]
    x0 = np.floor(xs).astype(np.int64)
    y0 = np.floor(ys).astype(np.int64)
    wx = _cubic_weights(xs - x0)
    wy = _cubic_weights(ys - y0)
    out = np.zeros(xs.shape + img.shape[2:], np.float64)
    for j in range(4):
        yy = np.clip(y0 + j - 1, 0, h - 1)
        row = np.zeros_like(out)
        for i in range(4):
            xx = np.clip(x0 + i - 1, 0, w - 1)
            row += img[yy, xx] * (wx[i][..., None] if img.ndim == 3 else wx[i])
        out += row * (wy[j][..., None] if img.ndim == 3 else wy[j])
    if fill is not None:
        inside = (xs >= -0.5) & (xs <= w - 0.5) & (ys >= -0.5) & (ys <= h - 0.5)
        out[~inside] = fill
    return out


def resize(img, size):
    """Antialiased resize (Pillow LANCZOS per channel, float in and out). size = (w, h)."""
    chans = img[..., None] if img.ndim == 2 else img
    out = np.stack([np.asarray(Image.fromarray(chans[..., c].astype(np.float32), "F").resize(size, Image.LANCZOS), np.float64)
                    for c in range(chans.shape[2])], axis=-1)
    return out[..., 0] if img.ndim == 2 else out


# ---------- masks ----------

def _disk(r):
    return [(dy, dx) for dy in range(-r, r + 1) for dx in range(-r, r + 1) if dx * dx + dy * dy <= r * r + r]


def _shifted(m, dy, dx, fill):
    out = np.full_like(m, fill)
    h, w = m.shape[:2]
    ys, yd = (slice(0, h - dy), slice(dy, h)) if dy >= 0 else (slice(-dy, h), slice(0, h + dy))
    xs, xd = (slice(0, w - dx), slice(dx, w)) if dx >= 0 else (slice(-dx, w), slice(0, w + dx))
    out[yd, xd] = m[ys, xs]
    return out


def dilate(mask, r):
    """Binary dilation by a disk of radius r (pixels)."""
    if r <= 0:
        return mask.copy()
    out = np.zeros_like(mask, bool)
    for dy, dx in _disk(r):
        out |= _shifted(mask, dy, dx, False)
    return out


def erode(mask, r):
    if r <= 0:
        return mask.copy()
    out = np.ones_like(mask, bool)
    for dy, dx in _disk(r):
        out &= _shifted(mask, dy, dx, True)
    return out


def label(mask):
    """8-connected components: (labels with 0 = background, count). Min-label propagation with pointer jumping, on the mask's
    bounding box."""
    out = np.zeros(mask.shape, np.int64)
    b = bbox(mask)
    if b is None:
        return out, 0
    x0, y0, x1, y1 = b
    m = mask[y0:y1, x0:x1]
    h, w = m.shape
    big = h * w + 1
    lab = np.where(m, np.arange(1, h * w + 1).reshape(h, w), big)
    while True:
        prev = lab
        lo = lab
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy or dx:
                    lo = np.minimum(lo, _shifted(lab, dy, dx, big))
        flat = np.where(m, lo, big).ravel()
        while True:   # pointer jumping: a label names a pixel of the same component whose own label is no larger
            nxt = np.where(flat < big, flat[np.minimum(flat, big - 1) - 1], big)
            if np.array_equal(nxt, flat):
                break
            flat = nxt
        lab = flat.reshape(h, w)
        if np.array_equal(lab, prev):
            break
    lab = np.where(m, lab, 0)
    ids, inv = np.unique(lab, return_inverse=True)
    inv = inv.reshape(h, w)
    if ids[0] != 0:
        inv = inv + 1
    out[y0:y1, x0:x1] = inv
    return out, int(inv.max())


def remove_small(mask, min_area):
    lab, n = label(mask)
    if n == 0:
        return mask.copy()
    areas = np.bincount(lab.ravel(), minlength=n + 1)
    keep = areas >= min_area
    keep[0] = False
    return keep[lab]


def fill_holes(mask, max_area):
    """Fills the background components enclosed by the mask (not touching its bounding box's edge) smaller than max_area."""
    b = bbox(mask)
    if b is None:
        return mask.copy()
    x0, y0, x1, y1 = b
    sub = ~mask[y0:y1, x0:x1]
    lab, n = label(sub)
    if n == 0:
        return mask.copy()
    areas = np.bincount(lab.ravel(), minlength=n + 1)
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    fill = (areas < max_area)
    fill[0] = False
    fill[edge] = False
    out = mask.copy()
    out[y0:y1, x0:x1] |= fill[lab]
    return out


def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def bbox(mask):
    """(x0, y0, x1, y1), exclusive ends, of a mask's true pixels, or None."""
    ys, xs = np.nonzero(mask)
    if not len(xs):
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def load_rgb(path):
    """An image file as float RGB in [0, 1] (alpha, if any, flattened on white)."""
    im = Image.open(path)
    im.load()
    if im.mode in ("RGBA", "LA", "P"):
        im = im.convert("RGBA")
        bg = Image.new("RGBA", im.size, (255, 255, 255, 255))
        im = Image.alpha_composite(bg, im)
    return np.asarray(im.convert("RGB"), np.float64) / 255.0


def to_uint8(a):
    return np.round(np.clip(a, 0, 1) * 255).astype(np.uint8)
