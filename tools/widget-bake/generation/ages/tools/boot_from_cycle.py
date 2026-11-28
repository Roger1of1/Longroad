"""Rebuild old-walk3-3s frames 19-21's far boot from the second cycle (NOTES, "Round 5 follow-up", item 2).

    boot_from_cycle.py SRC_DIR DST_DIR Y0      e.g. boot_from_cycle.py loop-before loop-out 0.68

Frames 19, 20, 21 of SRC_DIR take the lower legs of frames 61, 62, 63 (shifted 2, 5, 4 px to line up the planted boot), below
Y0 of the height with a 14-row blend, left of the second cycle's stick (capped at x 205), premultiplied; written to DST_DIR.
"""
import sys, json
import numpy as np; from PIL import Image
src_dir, dst_dir, y0f = sys.argv[1], sys.argv[2], float(sys.argv[3])
ld=lambda f: np.asarray(Image.open(f'{src_dir}/frame-{f:02d}.png').convert('RGBA')).astype(np.float32)
h,w=ld(0).shape[:2]
y0=int(h*y0f); fe=14
plan={19:(61,2),20:(62,5),21:(63,4)}
for f,(s,dx) in plan.items():
  t=ld(f); a=np.roll(ld(s),dx,1)
  xlim=np.full(h,205.0)
  for y in range(y0,h):
    op=np.nonzero(a[y,:,3]>60)[0]; op=op[op>150]
    if len(op):
      gaps=np.nonzero(np.diff(op)>3)[0]
      if len(gaps): xlim[y]=min(205,op[gaps[-1]+1]-4)
  wgt=(np.clip((np.arange(h)-y0)/fe,0,1)[:,None]*np.clip((xlim[:,None]-np.arange(w)[None,:])/4,0,1))[...,None]
  pt=t[...,:3]*t[...,3:]/255; pa=a[...,:3]*a[...,3:]/255
  al=t[...,3:]*(1-wgt)+a[...,3:]*wgt
  rgb=(pt*(1-wgt)+pa*wgt)/np.maximum(al/255,1e-3)
  o=np.concatenate([np.where(al>0,rgb,0),al],2)
  Image.fromarray(np.clip(o+0.5,0,255).astype(np.uint8),'RGBA').save(f'{dst_dir}/frame-{f:02d}.png')
