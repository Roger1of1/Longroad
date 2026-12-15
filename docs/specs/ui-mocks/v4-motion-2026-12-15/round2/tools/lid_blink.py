"""A blink painted on a rest picture's eye only (for the older man, whose glasses' rim sits too close to the eye for a
patch from another frame):  lid_blink.py REST.png OUT_DIR CX,CY,RX,RY
The eye is the dark oval (and its highlight) inside the ellipse CX,CY,RX,RY (pack px). For each step the eye is covered
from the top down to the lid's height with the skin colour from just round the eye, and the lid's edge is drawn across it as
a thin line in the eye's own dark colour; closed, the lid is a slightly downward-curved line at 0.6 of the eye's height (as
his closed eye is drawn in his clips). Closure per frame: 0 (rest), 0.5, 1, 1, 0.65, 0.3, 0 (rest): 7 frames, 0.23 s at
30 fps. Everything outside the eye is the rest picture, unchanged."""
import sys, os, json, numpy as np, cv2
from PIL import Image
rest_p, out, e = sys.argv[1], sys.argv[2], [float(v) for v in sys.argv[3].split(',')]
os.makedirs(out, exist_ok=True)
A = np.asarray(Image.open(rest_p).convert('RGBA')).astype(np.float32)
rgb = A[..., :3]; lum = rgb.mean(2)
H, W = lum.shape
ell = np.zeros((H, W), np.uint8); cv2.ellipse(ell, (int(e[0]), int(e[1])), (int(e[2]), int(e[3])), 0, 0, 360, 1, -1)
dark = ((lum < 120) & (ell > 0)).astype(np.uint8)
n, lab, st, _ = cv2.connectedComponentsWithStats(dark)
k = 1 + np.argmax(st[1:, 4]); x, y, w, h, _ = st[k]
eye = (lab == k).astype(np.uint8)
eye = cv2.morphologyEx(eye, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))           # the highlight inside it
eye = cv2.dilate(eye, np.ones((3, 3), np.uint8))
ring = (cv2.dilate(eye, np.ones((5, 5), np.uint8)) - eye).astype(bool) & (lum > 170)
skin = np.median(rgb[ring], 0)
ink = np.percentile(rgb[(lab == k)].reshape(-1, 3), 20, axis=0)
ys, xs = np.where(eye); top, bot, left, right = ys.min(), ys.max(), xs.min(), xs.max()
def frame(f):
    if f == 0: return A.copy()
    o = rgb.copy()
    lid = top + f * (bot - top + 1)
    cover = eye.astype(bool) & (np.arange(H)[:, None] < lid)
    soft = cv2.GaussianBlur(cover.astype(np.float32), (0, 0), 0.6)[..., None] * cv2.GaussianBlur(eye.astype(np.float32), (0, 0), 0.6)[..., None]
    o = o * (1 - soft) + skin * soft
    # the lid's edge, drawn at 4x and reduced (anti-aliased)
    Z = 4; L = np.zeros((H * Z, W * Z), np.uint8)
    yl = (top + 0.6 * (bot - top + 1)) if f >= 1 else lid
    sag = 1.2 if f >= 1 else 0.4
    pts = [(int((left - 0.5 + t * (right - left + 1)) * Z), int((yl + sag * (1 - (2 * t - 1) ** 2)) * Z)) for t in np.linspace(0, 1, 12)]
    cv2.polylines(L, [np.array(pts, np.int32)], False, 255, thickness=int(1.5 * Z), lineType=cv2.LINE_AA)
    l = cv2.resize(L.astype(np.float32) / 255, (W, H), interpolation=cv2.INTER_AREA)[..., None]
    o = o * (1 - l) + ink * l
    return np.dstack([np.clip(o, 0, 255), A[..., 3]])
steps = [0, 0.5, 1, 1, 0.65, 0.3, 0]
for i, f in enumerate(steps):
    Image.fromarray(frame(f).round().astype(np.uint8), 'RGBA').save(os.path.join(out, f'frame-{i:02d}.png'))
info = dict(method='lid painted on the eye only', eyeBox=[int(left), int(top), int(right), int(bot)], closure=steps,
            skin=skin.round().tolist(), ink=ink.round().tolist(), frames=len(steps))
json.dump(info, open(os.path.join(out, 'blink.json'), 'w')); print(json.dumps(info))
