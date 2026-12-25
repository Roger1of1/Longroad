"""How far body age moves from real age in a population: today's formula (AgeEngine 3.7.0) and the 3.8.0 proposal.

Usage: python3 tools/age-sim/simulate.py (numpy; about 7 s). Written by the statistician of the panel of 24 December 2026; the
argument is in docs/plans/2026-12-24-clear-first-minute.md, section 4. The first line reproduces two goldens of
BaselineAgeCalculatorTests, so the arithmetic is the engine's. The people are simulated, never real.
"""
import numpy as np
rng=np.random.default_rng(20261225); N=200_000; b=.09
A=[25,35,45,55,65,75]
HUNT={'M':[54.4,49.1,47.2,42.6,39.2,35.3],'F':[43.0,40.0,38.4,34.4,31.1,28.3]}
HSD ={'M':[8.4,7.5,7.7,7.4,6.7,6.5],'F':[7.7,6.8,6.9,5.7,5.1,5.2]}
FR  ={'M':[48.0,42.4,37.8,32.6,28.2,24.4],'F':[37.6,30.2,26.7,23.4,20.0,18.3]} # FRIEND 2015 P50, treadmill (docs/research/2026-12-24-fitness-reference-check.md)
FSD ={'M':[11.0,9.9,9.6,9.1,7.9,7.1],'F':[10.0,8.0,7.7,6.1,5.0,3.6]}          # assumption
SPD=[1.35,1.33,1.31,1.30,1.25,1.18]
R=np.array([[1,.30,.50,.10],[.30,1,.15,.10],[.50,.15,1,.05],[.10,.10,.05,1]]); L=np.linalg.cholesky(R)
kx=np.array([65.10,75.62,80.99,85.22,89.80]); ky=np.log([1,.80,.75,.72,.70]); lnref=np.interp(81,kx,ky)
from math import erf
Phi=np.vectorize(lambda z:.5*(1+erf(z/2**.5)))
grid=np.linspace(-5,5,2001); PG=Phi(grid)
def sri(z): return np.interp(np.interp(z,grid,PG),[0,.1,.3,.5,.7,.9,1],[40,65.1,75.62,81,85.22,89.8,98])
def s_age(a): return 1. if a<45 else .9 if a<55 else .8 if a<65 else .7
def wspd(a): return 0. if a<50 else .3 if a<65 else .5
def delta(a,sex,vo2,rhr,sp,si,ref,f,hasvo2=True):
    # f: dict(cv,cr,cs,s,rr)
    rref=60 if sex=='M' else 64
    y=0
    if hasvo2: y=y+.90*f['cv']*np.log(.87)/b*(np.clip(vo2,15,80)-ref)/3.5
    rr=.75 if hasvo2 or not f['adapt'] else 1.0
    y=y+rr*f['cr']*np.log(1.12)/b/10*(np.clip(rhr,40,90)-rref)
    y=y+.85*f['cs']*(np.interp(si,kx,ky)-lnref)/b
    rs=.55 if hasvo2 or not f['adapt'] else .70
    y=y+rs*wspd(a)*np.log(.88)/b*10*(np.clip(sp,.8,1.6)-1.3)
    return np.clip((s_age(a) if f['s'] else 1)*y,-10,10)
OLD=dict(cv=.6,cr=.6,cs=.5,s=True,adapt=False)
NEW=dict(cv=.8,cr=.9,cs=.8,s=False,adapt=True)
NOW=dict(cv=1,cr=1,cs=1,s=False,adapt=True)
# golden check vs BaselineAgeCalculatorTests
print('golden 40M',delta(40,'M',48.15+7,52,1.5,93,48.15,OLD),'expect -2.449803; 70M',delta(70,'M',37.25+7,52,1.5,93,37.25,OLD),'expect -2.261705')
def pop(i,sex,kind):
    z=rng.standard_normal((N,4))@L.T   # favourable direction
    if kind=='ideal': vo2=HUNT[sex][i]+HSD[sex][i]*z[:,0]; rhr=(60 if sex=='M' else 64)-7*z[:,1]
    else:
        true=np.clip(FR[sex][i]+FSD[sex][i]*z[:,0],12,85)
        vo2=.66*true+10.3+rng.normal(0,4.5,N)      # watch: about -6 at 48, about 0 at 30 (validation studies)
        rhr=(56 if sex=='M' else 59)-7*z[:,1]       # sleeping HR, Fenland pooled mean 56.9
    sp=SPD[i]+.18*z[:,2]; return vo2,rhr,sp,sri(z[:,3])
def line(d):
    q=np.percentile(d,[5,25,50,75,95]); r=np.round(d)
    return f"mean {d.mean():+.1f} SD {d.std():.2f} P5/25/50/75/95 "+'/'.join(f'{x:+.1f}' for x in q)+f" | |rounded|<=1 {np.mean(abs(r)<=1):.0%} <=2 {np.mean(abs(r)<=2):.0%} <=4 {np.mean(abs(r)<=4):.0%} >=+5 {np.mean(r>=5):.1%} <=-5 {np.mean(r<=-5):.1%} clamp {np.mean(abs(d)>=10):.2%}"
runs=[('ideal','HUNT',OLD,'A today, calibrated Norwegian-norm population'),
      ('ideal','HUNT',NEW,'A new gains, same population'),
      ('us','HUNT',OLD,'B today, typical US watch wearer'),
      ('us','HUNT',NEW,'B new gains but HUNT reference (wrong)'),
      ('us','FR',NEW,'B PROPOSED: new gains + FRIEND reference'),
      ('us','FR',NOW,'B w=1 everywhere, no s'),
      ('us','FR',OLD,'B old gains + FRIEND')]
for kind,ref,f,name in runs:
    print('\n##',name); allv=[]
    for sex in 'MF':
        for i,a in enumerate(A):
            v=pop(i,sex,kind); d=delta(a,sex,*v,(HUNT if ref=='HUNT' else FR)[sex][i],f); allv.append(d); print(sex,a,line(d))
    print('ALL (equal weights)',line(np.concatenate(allv))); print('ALL 20-59',line(np.concatenate(allv[0:4]+allv[6:10])))
for f,n in((OLD,'today'),(NEW,'proposed')):
    print('\n## no VO2 max,',n); al=[]
    for sex in 'MF':
        for i,a in enumerate(A): v=pop(i,sex,'us'); al.append(delta(a,sex,*v,0,f,False))
    print(line(np.concatenate(al)))
# first-number error: 7 nights RHR (night SD 3.5), k VO2 samples (sample SD 1.2-3), SRI missing
for k in(1,2,3,6):
    for sd in (1.2,2,3): print('VO2 samples',k,'sample SD',sd,'-> number SD',round(((.72*1.547*sd/3.5/k**.5)**2+(.675*.1259*3.5/7**.5)**2)**.5,2),'years')
v=np.concatenate([(np.interp(sri(rng.standard_normal(N)),kx,ky)-lnref)/b*.68]);print('SRI item alone',line(v))
# contributions of each per SD
print('VO2 per 8 mL: today',.54*1.547*8/3.5,'new',.72*1.547*8/3.5,' RHR per 7bpm',.45*.1259*7,.675*.1259*7)
# reliability lambda for watch
for a_,st,se in((1,9.6,6.1),(.66,9.6,4.5),(.8,8,5),(1,7.5,6.1)): print('slope,trueSD,err',a_,st,se,'E[true|watch] slope',round(a_*st**2/(a_**2*st**2+se**2),2))
