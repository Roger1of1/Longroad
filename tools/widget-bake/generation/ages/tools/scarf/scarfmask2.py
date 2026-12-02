"""The scarf's pixels in one frame: red paint inside the loop's scarf box, joined into the big red regions, holes
filled. Used only to measure (the zone's extent, the tail's shape), never to cut a frame."""
import cv2
import numpy as np

from scarfmask import hsv


def box_mask(shape, origin, box):
    h, w = shape
    ox, oy = origin
    x0, x1, y0, y1 = box
    m = np.zeros((h, w), bool)
    m[max(0, int(round(oy + y0))):max(0, int(round(oy + y1))), max(0, int(round(ox + x0))):max(0, int(round(ox + x1)))] = True
    return m


def scarf_mask(rgba, origin, cfg, min_area=150):
    h, s, v = hsv(rgba[..., :3])
    hh = np.where(h > 180, h - 360, h)
    red = (hh >= -20) & (hh <= 14) & (s >= 0.33) & (v >= 0.30) & (rgba[..., 3] >= 100)
    region = box_mask(rgba.shape[:2], origin, cfg['scarf_box'])
    for b in cfg['not_scarf']:
        region &= ~box_mask(rgba.shape[:2], origin, b)
    red &= region
    n, lab, stats, _ = cv2.connectedComponentsWithStats(red.astype(np.uint8), connectivity=8)
    keep = np.zeros(n, bool)
    keep[1:] = stats[1:, cv2.CC_STAT_AREA] >= min_area
    m = keep[lab]
    # fill holes (the scarf's own dark folds and inner outlines)
    inv = (~m).astype(np.uint8)
    n2, lab2, stats2, _ = cv2.connectedComponentsWithStats(inv, connectivity=4)
    border = set(np.unique(np.concatenate([lab2[0], lab2[-1], lab2[:, 0], lab2[:, -1]])))
    for k in range(1, n2):
        if k not in border and stats2[k, cv2.CC_STAT_AREA] < 4000:
            m |= lab2 == k
    return m


def scarf_paint(rgba, origin, cfg, keep=None, outline=3):
    """The scarf's whole paint in one frame, for the zone's extent only: the red (scarf_mask), the pale peach
    highlights joined to it (hue up to 35 degrees; the coat's yellow starts at 35), holes filled, and the dark outline
    and edge within `outline` px that is not the coat's yellow."""
    red = scarf_mask(rgba, origin, cfg)
    h, s, v = hsv(rgba[..., :3])
    hh = np.where(h > 180, h - 360, h)
    paint = rgba[..., 3] > 0
    region = box_mask(rgba.shape[:2], origin, cfg['scarf_box'])
    for b in cfg['not_scarf']:
        region &= ~box_mask(rgba.shape[:2], origin, b)
    if keep is not None:
        region &= ~keep
    peach = (hh >= -25) & (hh < 35) & (s >= 0.18) & (v >= 0.45) & paint & region
    n, lab = cv2.connectedComponents((peach | red).astype(np.uint8), connectivity=8)
    hit = np.unique(lab[red])
    m = np.isin(lab, hit[hit > 0]) | red
    inv = (~m).astype(np.uint8)
    n2, lab2, st2, _ = cv2.connectedComponentsWithStats(inv, connectivity=4)
    border = set(np.unique(np.concatenate([lab2[0], lab2[-1], lab2[:, 0], lab2[:, -1]])).tolist())
    for k in range(1, n2):
        if k not in border and st2[k, cv2.CC_STAT_AREA] < 4000:
            m |= lab2 == k
    yellow = (hh >= 35) & (hh <= 70) & (s >= 0.12) & (v >= 0.5)
    ring = cv2.dilate(m.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * outline + 1, 2 * outline + 1))).astype(bool)
    m |= ring & paint & ~yellow & region
    return m
