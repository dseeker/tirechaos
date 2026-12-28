#!/usr/bin/env python3
"""Original class-specific utility/agricultural tread topology.
Existing genuine photo residual atlas stays unchanged; shapes are authored,
not measured manufacturer molds. Existing nominal depth and envelope."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage
p=argparse.ArgumentParser()
p.add_argument('--profiles',type=Path,required=True)
p.add_argument('--out',type=Path,required=True)
a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=True)
W,H,TILE,G=1536,240,256,8
U,V=np.meshgrid((np.arange(W)+.5)/W,(np.arange(H)+.5)/H)
Y=V-.5; A=np.abs(Y); S=(Y>0).astype(float)
def phase(x):return x%1
def dist(x):return np.abs(phase(x+.5)-.5)
def mask_height(mask,px=2.2):
    q=np.concatenate([mask,mask,mask],axis=1)
    d=(ndimage.distance_transform_edt(q)-ndimage.distance_transform_edt(~q))[:,W:2*W]
    h=np.clip(.5+d/(2*px),0,1).astype(np.float32)
    return ndimage.gaussian_filter(h,(.38,.40),mode=('nearest','wrap'))
def crown(id):
    if id=='wheelbarrow':
        # Continuous narrow utility ribs for a low-speed inflated wheel.
        # Slight molded serpentine grooves and interrupted shoulder studs.
        def rib(c,w):
            return np.abs(Y-c-.009*np.sin(U*18*2*np.pi))<w
        center=rib(0.,.061)
        second=rib(.151,.046)|rib(-.151,.046)
        third=rib(.294,.042)|rib(-.294,.042)
        shoulder=(A>.361)&(A<.474)&(dist(U*18+S*.5+A*.24)<.40)
        h=mask_height(center|second|third|shoulder,1.9)
    else:
        # Tall agricultural radial: open-center, alternating diagonal
        # traction bars, staggered rather than copying any manufacturer.
        sweep=phase(U*24+A*1.67+S*.5)
        lug=(A>.024)&(A<.473)&(sweep>.12)&(sweep<.61)
        # Angled shoulder extensions preserve open soil-release voids.
        shoulder=(A>.32)&(A<.49)&(phase(U*24+A*.90+S*.5+.32)>.09)&(phase(U*24+A*.90+S*.5+.32)<.51)
        h=mask_height(lug|shoulder,1.8)
    edge=np.clip((.5-A)/.014,0,1).astype(np.float32)
    return 1-(1-h)*edge
specs={s['id']:s for s in json.loads(a.profiles.read_text())['tires']}
ids=['wheelbarrow','tractor'];atlas=np.zeros((len(ids)*TILE,W,4),np.uint8)
proof=[]
for k,id in enumerate(ids):
    s=specs[id];h=crown(id)
    gy,gx=np.gradient(h*s['tread_depth'])
    nx=-gx/(2*np.pi*s['radius']/W);ny=-gy/(s['width']/H)
    n=np.sqrt(1+nx*nx+ny*ny)
    row=np.uint8(np.clip(np.stack([h,np.zeros_like(h),nx/n*.5+.5,ny/n*.5+.5],-1)*255+.5,0,255))
    lo=k*TILE
    atlas[lo+G:lo+TILE-G]=row;atlas[lo:lo+G]=row[0];atlas[lo+TILE-G:lo+TILE]=row[-1]
    proof.append({'id':id,'row':k,'nominal_depth_m':s['tread_depth'],'min':float(h.min()),'max':float(h.max()),'plateau_fraction':float((h>.98).mean()),'groove_fraction':float((h<.02).mean()),'row_sha256':hashlib.sha256(atlas[lo:lo+TILE].tobytes()).hexdigest()})
Image.fromarray(atlas,'RGBA').save(a.out/'farm_tread.png',compress_level=8)
(a.out/'farm-tread-provenance.json').write_text(json.dumps({'authored_not_measured':True,'atlas_size':[W,TILE*len(ids)],'rows':proof,'atlas_sha256':hashlib.sha256((a.out/'farm_tread.png').read_bytes()).hexdigest()},indent=2)+'\n')

