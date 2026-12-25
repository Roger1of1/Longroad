import math
def interp(x,xs,ys):
    if x<=xs[0]: return ys[0]
    if x>=xs[-1]: return ys[-1]
    for i in range(len(xs)-1):
        if xs[i]<=x<=xs[i+1]:
            t=(x-xs[i])/(xs[i+1]-xs[i]); return ys[i]+(ys[i+1]-ys[i])*t
A=[25,35,45,55,65,75]
H={'M':[54.4,49.1,47.2,42.6,39.2,35.3],'F':[43.0,40.0,38.4,34.4,31.1,28.3]}
F={'M':[48.0,42.4,37.8,32.6,28.2,24.4],'F':[37.6,30.2,26.7,23.4,20.0,18.3]}
kx=[65.10,75.62,80.99,85.22,89.80]; ky=[math.log(v) for v in(1,.8,.75,.72,.70)]
b=.09
clamp=lambda x,a,c:max(a,min(c,x))
def s(a): return 1. if a<45 else .9 if a<55 else .8 if a<65 else .7
def ws(a): return 0. if a<50 else .3 if a<65 else .5
def terms(age,sex,vo2,rhr,speed,sri,new=True):
    ref=interp(age,A,(F if new else H)[sex]); rr=60 if sex=='M' else 64
    w=dict(v=.8,r=.9,s=.8) if new else dict(v=.6,r=.6,s=.5)
    t={}
    if vo2 is not None: t['vo2']=.90*w['v']*math.log(.87)/b*(clamp(vo2,15,80)-ref)/3.5
    if rhr is not None: t['rhr']=.75*w['r']*math.log(1.12)/b/10*(clamp(rhr,40,90)-rr)
    if sri is not None: t['sri']=.85*w['s']*(interp(clamp(sri,60,95),kx,ky)-interp(81,kx,ky))/b
    if speed is not None: t['speed']=.55*ws(age)*math.log(.88)/b*10*(clamp(speed,.8,1.6)-1.3)
    tot=sum(t.values())*(1 if new else s(age))
    return ref,t,clamp(tot,-10,10)
for name,a in {
 'gold 40M ref+7 (old)':(40,'M',55.15,52,1.5,93,False),
 'gold 40M same raw values':(40,'M',55.15,52,1.5,93,True),
 'gold 40M FRIEND+7':(40,'M',47.1,52,1.5,93,True),
 'gold 70M FRIEND+7':(70,'M',26.3+7,52,1.5,93,True),
 'gold 70M old':(70,'M',44.25,52,1.5,93,False),
 'RHR only 70bpm 40M':(40,'M',None,70,None,None,True),
 'P1 36M vo2 48 hr54 sri85':(36,'M',48,54,1.3,85,True),
 'P1 old':(36,'M',48,54,1.3,85,False),
 'P2 36M 55 50 86':(36,'M',55,50,1.3,86,True),
 'P2 old':(36,'M',55,50,1.3,86,False),
 'P3 36M 34 64 72':(36,'M',34,64,1.3,72,True),
 'P3 old':(36,'M',34,64,1.3,72,False),
 'P4 30F 38 56 81':(30,'F',38,56,1.3,81,True),
 'P4 old':(30,'F',38,56,1.3,81,False),
 'P5 45M 36 56 80':(45,'M',36,56,1.3,80,True),
 'P5 old':(45,'M',36,56,1.3,80,False),
 'P6 25M 42 56 78':(25,'M',42,56,1.3,78,True),
 'P6 old':(25,'M',42,56,1.3,78,False),
 'P7 60F 24 60 1.2 83':(60,'F',24,60,1.2,83,True),
 'P7 old':(60,'F',24,60,1.2,83,False),
 'sample 40M 47 54 84':(40,'M',47,54,1.3,84,True),
 'sample 40M 46 54 84':(40,'M',46,54,1.3,84,True),
 'sample rough 40M 36 54 84':(40,'M',36,54,1.3,84,True),
}.items():
    ref,t,d=terms(*a); print(f"{name:28} ref {ref:.3f}",{k:round(v,6) for k,v in t.items()},'delta',round(d,6))
print('per mL',.72*math.log(.87)/b/3.5,'per bpm',.675*math.log(1.12)/b/10)
print('sri full range',.68*(ky[-1]-interp(81,kx,ky))/b,.68*(ky[0]-interp(81,kx,ky))/b)
