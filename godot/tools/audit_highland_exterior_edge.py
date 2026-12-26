#!/usr/bin/env python3
"""Source-only audit of edge signals dragged outside their measured crop."""
from pathlib import Path
import json,zlib,numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[1]/'assets/elevation'
m=json.loads((root/'highland_survey_exterior/manifest.json').read_text())
raw=zlib.decompress((root/'highland_survey_exterior/terrain50_decimetres.bin').read_bytes())
h=np.frombuffer(raw,'<i2').reshape((600,600))/10.-m['datum_offset_m']
origin=np.array(m['origin_world_xz']);lo=np.array([-1675.9906816,-2005.9887664]);hi=np.array([1303.9926304,973.9945456])
e=np.array(Image.open(root/'highland_survey_art/geom_exposure.png'))/255.
a=np.array(Image.open(root/'highland_survey_art/plant_likelihood.png'))/255.
def sample(im,p):
    q=np.clip((p-lo)/(hi-lo),0,1)*596;i=np.minimum(q.astype(int),595);f=q-i
    return (im[i[1],i[0]]*(1-f[0])+im[i[1],i[0]+1]*f[0])*(1-f[1])+(im[i[1]+1,i[0]]*(1-f[0])+im[i[1]+1,i[0]+1]*f[0])*f[1]
def smooth(l,u,x):
    t=np.clip((x-l)/(u-l),0,1);return t*t*(3-2*t)
dz,dx=np.gradient(h,50.,50.)
ny=1/np.sqrt(1+dx*dx+dz*dz)
slope=1-ny
cliff=smooth(.35,.68,slope);talus=smooth(.06,.24,slope)*(1-smooth(.48,.78,slope))
exposed=np.clip(slope*.75+smooth(600,920,h)*.25,0,1);wet=(1-smooth(.10,.36,slope))*(1-smooth(250,650,h))
proxy=np.stack([cliff,talus,exposed,wet],axis=2)
old_ranges=[];new_ranges=[]
for side in range(4):
    x_side=side<2
    sign=-1 if side%2==0 else 1
    for fraction in np.linspace(.08,.92,25):
        if x_side:p=np.array([lo[0] if sign<0 else hi[0],lo[1]+fraction*(hi[1]-lo[1])]);direction=np.array([sign,0])
        else:p=np.array([lo[0]+fraction*(hi[0]-lo[0]),lo[1] if sign<0 else hi[1]]);direction=np.array([0,sign])
        points=p+np.arange(100,7050,50)[:,None]*direction
        old=np.array([np.r_[sample(e,q)[:3],sample(a,q)[3]] for q in points])
        ix=np.round((points-origin)/50).astype(int);valid=(ix>=0).all(axis=1)&(ix<600).all(axis=1)
        new=proxy[ix[valid,1],ix[valid,0]]
        old_ranges.append(np.ptp(old,axis=0));new_ranges.append(np.ptp(new,axis=0))
old=np.array(old_ranges);new=np.array(new_ranges)
print(json.dumps({'transects':len(old),'distances_m':[100,7000],'old_exact_constant_signal_transects':np.sum(np.max(old,axis=1)<1e-10).item(),'old_max_variability':float(old.max()),'geometry_proxy_varying_transects':np.sum(np.max(new,axis=1)>.05).item(),'geometry_proxy_mean_range':new.mean(axis=0).tolist(),'source_limit':'Proxy signals use actual coarse geometry gradients and elevation, not real mapped exterior vegetation. Original sample geometry remains exact.'},indent=2))
assert np.max(old)<1e-10 and np.sum(np.max(new,axis=1)>.05)>90
