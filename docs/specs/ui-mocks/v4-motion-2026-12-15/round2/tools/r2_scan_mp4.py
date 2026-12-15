"""Scan a final MP4 frame by frame, the whole picture in four regions: sky (y < 300), road right of the figure
(x 720-1280, y 470-545), bank (y >= 620), the figure's box (x 420-700, y 300-545). Per frame and region: the mean abs
difference of the grey picture from the frame before. A spike is a value above 3 x its local median (+-7 frames) and
above 0.3. Prints, per region, the largest value, the largest spike and the spikes; writes OUT.json.
    r2_scan_mp4.py IN.mp4 OUT.json"""
import sys, json, subprocess, numpy as np
src, out = sys.argv[1], sys.argv[2]
W, H = 1280, 720
p = subprocess.Popen(['ffmpeg', '-v', 'error', '-i', src, '-f', 'rawvideo', '-pix_fmt', 'gray', '-'], stdout=subprocess.PIPE)
R = dict(sky=(slice(0, 300), slice(0, W)), road=(slice(470, 545), slice(720, W)), bank=(slice(620, H), slice(0, W)),
         figure=(slice(300, 545), slice(420, 700)))
prev = None; D = {k: [] for k in R}
while True:
    b = p.stdout.read(W * H)
    if len(b) < W * H: break
    f = np.frombuffer(b, np.uint8).reshape(H, W).astype(np.float32)
    for k, (ys, xs) in R.items(): D[k].append(0.0 if prev is None else float(np.abs(f[ys, xs] - prev[ys, xs]).mean()))
    prev = f
rep = {}
for k, d in D.items():
    d = np.array(d); sp = []
    for i in range(1, len(d)):
        med = float(np.median(np.concatenate([d[max(1, i - 7):i], d[i + 1:i + 8]])))
        if d[i] > 3 * med and d[i] > 0.3: sp.append(dict(frame=i, value=round(float(d[i]), 3), localMedian=round(med, 3)))
    rep[k] = dict(max=round(float(d.max()), 3), maxAt=int(d.argmax()), largestSpike=max(sp, key=lambda x: x['value']) if sp else None, spikes=sp)
    print(k, 'max', rep[k]['max'], '@', rep[k]['maxAt'], 'largest spike', rep[k]['largestSpike'], 'n spikes', len(sp))
iframes = subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'frame=pict_type', '-of', 'csv=p=0', src],
                         capture_output=True, text=True).stdout.split()
ki = [i for i, t in enumerate(iframes) if t.strip(',') == 'I']
print('frames', len(iframes), 'I frames at', ki)
json.dump(dict(file=src.split('/')[-1], frames=len(iframes), iFrames=ki, regions=rep, perFrame={k: [round(x, 3) for x in v] for k, v in D.items()}),
          open(out, 'w'))
