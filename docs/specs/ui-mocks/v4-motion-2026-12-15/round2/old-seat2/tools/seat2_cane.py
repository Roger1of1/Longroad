"""The older man's new seat (seat A, round 2b): his body on the ground line and the cane lying flat on that same line.
    seat2_cane.py REST.png OUT.png SHIFT_DOWN GROUND_ROW [--video]
The cane is the rest's own (the ink not joined to his body). Its crook, which curls down below the shaft, is cut at the
shaft's lower edge: what stays is the shaft and the rounded top of the crook, a handle lying on its side. The body moves
down SHIFT_DOWN px (whole pixels); the cane is placed so the shaft's lower edge rests on GROUND_ROW, drawn in front of
him. --video: REST is a key on blue (the key colour is kept as background)."""
import sys, numpy as np, cv2
from PIL import Image
src, out, sd, gr = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]); video = '--video' in sys.argv
im = np.asarray(Image.open(src).convert('RGBA')).astype(np.float32)
if video:
    rgb = im[..., :3]; blue = np.median(np.concatenate([rgb[:8].reshape(-1, 3), rgb[-8:].reshape(-1, 3)]), 0)
    d = np.abs(rgb - blue).max(2); al = np.clip((d - 20) / 60, 0, 1) * 255      # a rough key, only for separating
    a = np.dstack([rgb, al])
else:
    a = im
n, lab, st, _ = cv2.connectedComponentsWithStats((a[..., 3] > 20).astype(np.uint8), connectivity=8)
main = 1 + np.argmax(st[1:, 4]); body = lab == main
ys_b = np.where(body.any(1))[0]; bb = ys_b.max()
cane = (lab > 0) & ~body & (np.arange(a.shape[0])[:, None] > bb)
# the shaft: rows where the cane is wide; its lower edge
rows = np.where(cane.sum(1) > 0.5 * cane.sum(1).max())[0]; s0, s1 = rows.min(), rows.max()
cut = cane.copy(); cut[s1 + 2:] = False                    # the crook below the shaft's lower edge is cut
H, W = a.shape[:2]
def move(x, dy):
    return cv2.warpAffine(x, np.float32([[1, 0, 0], [0, 1, dy]]), (W, H), flags=cv2.INTER_NEAREST, borderValue=0)
caneshift = gr - (s1 + 1)
if video:
    out_img = im.copy(); out_img[...] = np.append(blue, 255)
    bodyimg = im.copy(); bodyimg[~body] = np.append(blue, 255)
    ob = move(bodyimg, sd); bm = move(body.astype(np.float32), sd) > 0.5
    out_img[bm] = ob[bm]
    ci = move(im, caneshift); cm = move(cut.astype(np.float32), caneshift) > 0.5
    cm = cv2.dilate(cm.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    keep = cm & (np.abs(ci[..., :3] - blue).max(2) > 12)
    out_img[keep] = ci[keep]
else:
    pm = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3:] / 255])
    m_body = cv2.dilate(body.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)[..., None]
    m_cane = cv2.dilate(cut.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)[..., None] * (1 - m_body)
    B = move(pm * m_body, sd); C = move(pm * m_cane, caneshift)
    o = C + B * (1 - C[..., 3:])
    al = o[..., 3:]; rgb = np.where(al > 1e-4, o[..., :3] / np.maximum(al, 1e-4), 0)
    out_img = np.dstack([rgb, al * 255])
Image.fromarray(np.clip(out_img + 0.5, 0, 255).astype(np.uint8), 'RGBA' if not video else 'RGBA').convert('RGBA' if not video else 'RGB').save(out)
print(dict(bodyBottom=int(bb), shaft=[int(s0), int(s1)], cut=int(s1 + 2), caneShift=int(caneshift), bodyShift=sd))
