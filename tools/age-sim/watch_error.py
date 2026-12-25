"""The same simulation under other assumptions about the watch's error: 0, -3 and -6 mL/kg/min flat, and the shrinking error the
validation studies found ("reg"); then a few made-up persons, old formula and new; then today's formula and 3.8.0 side by side.

In the first block every row compares with the FRIEND medians, "OLD" (the old discounts) too. The last block is the comparison as it
ships: today's formula with its own reference (HUNT), 3.8.0 with FRIEND, the same people in both.

Usage: python3 tools/age-sim/watch_error.py (numpy; about 10 s). See simulate.py.
"""
import contextlib
import io
import pathlib

src=(pathlib.Path(__file__).parent/'simulate.py').read_text().split("runs=[")[0].replace("N=200_000","N=60_000")
g={}
with contextlib.redirect_stdout(io.StringIO()): exec(src,g)
np=g['np'];rng=np.random.default_rng(3);N=60000;L=g['L'];A=g['A'];FR=g['FR'];FSD=g['FSD'];HUNT=g['HUNT'];SPD=g['SPD']
def pop(i,sex,bias):
    z=rng.standard_normal((N,4))@L.T
    t=np.clip(FR[sex][i]+FSD[sex][i]*z[:,0],12,85)
    if bias=='reg': v=.66*t+10.3+rng.normal(0,4.5,N)
    else: v=t+bias+rng.normal(0,4.5,N)
    return v,(56 if sex=='M' else 59)-7*z[:,1],SPD[i]+.18*z[:,2],g['sri'](z[:,3])
MIX=dict(cv=.8,cr=.9,cs=.8,s=True,adapt=True)
C1=dict(cv=1,cr=.9,cs=.8,s=False,adapt=True)
for name,f in (('OLD',g['OLD']),('A1',g['NEW']),('A1+keep s',MIX),('cv=1',C1),('w gone',g['NOW'])):
  for b in ('reg',0,-3,-6):
    d={}
    for sex in 'MF':
      for i,a in enumerate(A): d[sex,a]=g['delta'](a,sex,*pop(i,sex,b),FR[sex][i],f)
    al=np.concatenate(list(d.values())); m=d['M',25]; r=np.round(al)
    print(f"{name:10} bias {b!s:4} all mean {al.mean():+.2f} sd {al.std():.2f} <=1 {np.mean(abs(r)<=1):.0%} exact0 {np.mean(r==0):.0%} >=5 {np.mean(r>=5):.0%} | M25 mean {m.mean():+.2f} >=5 {np.mean(np.round(m)>=5):.0%} | M35 {d['M',35].mean():+.2f} F35 {d['F',35].mean():+.2f}")
# HUNT + old means exact 0
f=g['NEW']
# persona examples
for a,sex,v,h,s,ref in ((36,'M',42,54,81,None),(36,'M',48,54,85,None),(36,'M',55,50,86,None),(36,'M',34,64,72,None),(30,'F',38,56,81,None),(25,'M',42,56,78,None),(45,'M',36,56,80,None)):
    rf=np.interp(a,A,FR[sex]); rh=np.interp(a,A,HUNT[sex]); 
    print(a,sex,'vo2',v,'hr',h,'sri',s,'old',round(float(g['delta'](a,sex,v,h,1.3,s,rh,g['OLD'])),2),'new',round(float(g['delta'](a,sex,v,h,1.3,s,rf,f)),2),'w gone',round(float(g['delta'](a,sex,v,h,1.3,s,rf,g['NOW'])),2))
# The table of docs/plans/2026-12-25-age-engine-3-8-preregistration.md, section 5. Its own random stream, so the lines above stay what they were.
rng=np.random.default_rng(38)
print('\n## the same people read by both formulas (60,000 per age and sex, equal weights)')
for b,words in (('reg','error as the studies found it'),(0,'no error'),(-3,'3 mL/kg/min low'),(-6,'6 mL/kg/min low')):
    both={'today':{},'3.8.0':{}}
    for sex in 'MF':
      for i,a in enumerate(A):
        p=pop(i,sex,b)
        both['today'][sex,a]=g['delta'](a,sex,*p,HUNT[sex][i],g['OLD']); both['3.8.0'][sex,a]=g['delta'](a,sex,*p,FR[sex][i],g['NEW'])
    for name,d in both.items():
        al=np.concatenate(list(d.values())); r=np.round(al); m=d['M',25]
        print(f"{words:29} {name}: centre {al.mean():+.1f} spread {al.std():.1f} within 1 year {np.mean(abs(r)<=1):.0%} exactly 0 {np.mean(r==0):.0%} 5+ older {np.mean(r>=5):.0%} 5+ younger {np.mean(r<=-5):.0%} | men of 25: centre {m.mean():+.1f} 5+ older {np.mean(np.round(m)>=5):.0%}")
