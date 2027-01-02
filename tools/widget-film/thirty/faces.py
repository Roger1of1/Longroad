"""The child's face in the raw takes of the stop and the setting-off: his smile, his lids. Veo drew the smile away from one picture to the next in the middle of a step, and
there again from one to the next; and two of the five pictures of a blink have no line of lashes. Here the smile stays until he blinks as he comes to a stand,
goes behind his lids, and grows as he sets off; and the lids have their line.

Nothing is drawn by hand: the smile and the lashes are the take's own, from a picture in which they are whole, and go where his head goes (`lies`). Coordinates
are the take's pixels (720 x 1280).
"""
from __future__ import annotations

import cv2
import numpy as np

import raws

#: The part of a picture his head is in, and the smaller one in which the line of a mouth or of lashes is looked for.
HEAD = (285, 232, 500, 425)


def head_lies(one: np.ndarray, other: np.ndarray, box: tuple[int, int, int, int] = HEAD, first: np.ndarray | None = None) -> np.ndarray:
    """How the head of `one` lies in `other`: a turn and a shift (2 x 3), by the whole head, hair and cheek and all."""
    x0, y0, x1, y1 = box
    a, b = (raws.grey(p)[y0:y1, x0:x1] for p in (one, other))
    warp = np.eye(2, 3, dtype=np.float32) if first is None else first.astype(np.float32).copy()
    warp[:, 2] += warp[:, :2] @ np.array([x0, y0]) - np.array([x0, y0])        # in the box's own pixels
    cover = (one[y0:y1, x0:x1, 3] > 0.9).astype(np.uint8) * 255
    stop = (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 80, 1e-5)
    _, warp = cv2.findTransformECC(a, b, warp, cv2.MOTION_EUCLIDEAN, stop, cover, 5)
    warp[:, 2] -= warp[:, :2] @ np.array([x0, y0]) - np.array([x0, y0])
    return warp


def line_of(picture: np.ndarray, box: tuple[int, int, int, int], skin: float = 0.62, soft: float = 0.14) -> np.ndarray:
    """The dark line in a small part of the face: how much of each pixel is ink, 0 to 1, on the whole picture's size."""
    x0, y0, x1, y1 = box
    light = picture[..., :3].max(axis=2) / np.maximum(picture[..., 3], 1e-3)
    ink = np.zeros(picture.shape[:2], np.float32)
    ink[y0:y1, x0:x1] = np.clip((skin - light[y0:y1, x0:x1]) / soft * 0.5 + 0.5, 0, 1) * (picture[y0:y1, x0:x1, 3] > 0.9)
    return ink


def laid_line(picture: np.ndarray, ink: np.ndarray, warp: np.ndarray, much: float, about: tuple[float, float], colour=(0.07, 0.03, 0.02)) -> np.ndarray:
    """The line where the head has gone, `much` of it: it grows out of its middle (`about`, in the picture it comes from) and darkens."""
    if much <= 0:
        return picture
    grow = 0.35 + 0.65 * much
    about = np.array(about)
    m = warp.copy()
    m[:, :2] = warp[:, :2] @ np.diag([grow, 0.6 + 0.4 * much])
    m[:, 2] = warp[:, :2] @ about + warp[:, 2] - m[:, :2] @ about
    laid = cv2.warpAffine(ink, m, (picture.shape[1], picture.shape[0]), flags=cv2.INTER_LINEAR, borderValue=0) * min(1.0, 0.35 + 0.8 * much)
    laid = (np.clip(laid, 0, 1) * picture[..., 3])[..., None]
    made = picture.copy()
    made[..., :3] = made[..., :3] * (1 - laid) + np.array(colour, np.float32) * laid
    return made


#: The far sleeve in the take of the setting-off is orange (hue 37, saturation 0.78); in the walk, the stop and everywhere else it is the coat's yellow in a little
#: shade (hue 42, saturation 0.68). The coat itself lies above hue 41 or under saturation 0.7, his hair and his scarf are darker and redder.
SLEEVE = (41.5, 2.5, 0.69, 0.06, 42.5, 0.87)


def far_sleeve(picture: np.ndarray) -> np.ndarray:
    top, over, least, more, hue, pale = SLEEVE
    alpha = np.maximum(picture[..., 3:], 1e-3)
    h, s, v = cv2.split(cv2.cvtColor(np.clip(picture[..., :3] / alpha, 0, 1), cv2.COLOR_RGB2HSV))
    much = np.clip((top - h) / over, 0, 1) * np.clip((s - least) / more, 0, 1) * ((h > 31) & (v > 0.7))
    much = cv2.GaussianBlur(much.astype(np.float32), (0, 0), 0.8)
    h, s = h + much * (hue - h), s * (1 + much * (pale - 1))
    made = picture.copy()
    made[..., :3] = cv2.cvtColor(cv2.merge([h, s, v]), cv2.COLOR_HSV2RGB) * picture[..., 3:]
    return np.where(much[..., None] > 1e-3, made, picture)
