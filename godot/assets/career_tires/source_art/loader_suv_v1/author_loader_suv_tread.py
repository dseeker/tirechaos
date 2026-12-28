#!/usr/bin/env python3
"""Original authored SUV and quarry loader tire tread geometry, independent from real-photo
luminance assets and protected product artwork. Class-level observed traits
guide the design; not measured tread geometry. Exact existing nominal depth."""
import argparse,json,math,hashlib
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage
p=argparse.ArgumentParser();p.add_argument('--profiles',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=True)
W,H,TILE,G=1536,240,256,8
U,V=np.meshgrid((np.arange(W)+.5)/W,(np.arange(H)+.5)/H)
Y=V-.5;A=np.abs(Y);S=(Y>0).astype(float)
def phase(x):return x%1
def dist(x):return np.abs(phase(x+.5)-.5)
def mask_height(mask,px=2.2):
 q=np.concatenate([mask,mask,mask],axis=1)
 d=(ndimage.distance_transform_edt(q)-ndimage.distance_transform_edt(~q))[:,W:2*W]
 h=np.clip(.5+d/(2*px),0,1).astype(np.float32)
 return ndimage.gaussian_filter(h,(.38,.40),mode=('nearest','wrap'))
def crown(id):
 if id=='suv':
  # Original all-terrain layout: five independent staggered block lanes,
  # alternating center offset and small open shoulder slots.
  lane=np.floor(V*5).clip(0,4); ylane=np.abs(phase(V*5)-.5)
  phi=dist(U*36+lane*.43+Y*.72)
  pad=(phi<.39)&(ylane<.43)&(phi+ylane*.25<.47)
  shoulder=(A>.42)&(A<.475)&(dist(U*36+S*.5+.14)<.31)
  sipe=(A<.33)&(A>.11)&(dist(U*36+lane*.43+Y*.72-.20)<.027)&(ylane<.25)
  h=mask_height((pad|shoulder)&~sipe,1.35)
 else:
  # Original severe-duty loader wide continuous solid center contact area,
  # with deep large transverse buttress shoulder channels and tapered ends.
  spine=(A<.18)&(A>.013+.004*np.sin(U*20*2*np.pi))
  phi=phase(U*20+A*.76+S*.5)
  shoulder=(A>.17)&(A<.48)&(phi>.095)&(phi<.83)
  relief=(A>.31)&(A<.44)&(dist(U*20+A*.76+S*.5-.40)<.055)
  h=mask_height(spine|(shoulder&~relief),2.10)
 edge=np.clip((.5-A)/.014,0,1).astype(np.float32)
 return 1-(1-h)*edge
specs={s['id']:s for s in json.loads(a.profiles.read_text())['tires']}
ids=['suv','quarry_loader'];atlas=np.zeros((len(ids)*TILE,W,4),np.uint8)
board=Image.new('RGB',(1100,460),'#1c2631');draw=ImageDraw.Draw(board)
proof=[]
for k,id in enumerate(ids):
 s=specs[id];h=crown(id);gy,gx=np.gradient(h*s['tread_depth']);nx=-gx/(2*np.pi*s['radius']/W);ny=-gy/(s['width']/H);n=np.sqrt(1+nx*nx+ny*ny)
 row=np.uint8(np.clip(np.stack([h,np.zeros_like(h),nx/n*.5+.5,ny/n*.5+.5],-1)*255+.5,0,255));lo=k*TILE
 atlas[lo+G:lo+TILE-G]=row;atlas[lo:lo+G]=row[0];atlas[lo+TILE-G:lo+TILE]=row[-1]
 draw.text((10,k*230+8),id+' / authored nominal class depth '+str(s['tread_depth']),fill='white')
 board.paste(Image.fromarray(np.uint8(h*255),'L').resize((1080,190)),(10,k*230+25))
 proof.append({'id':id,'row':k,'nominal_depth_m':s['tread_depth'],'min':float(h.min()),'max':float(h.max()),'plateau_fraction':float((h>.98).mean()),'groove_fraction':float((h<.02).mean()),'row_sha256':hashlib.sha256(atlas[lo:lo+TILE].tobytes()).hexdigest()})
Image.fromarray(atlas,'RGBA').save(a.out/'loader_suv_tread.png',compress_level=8)
board.save(a.out/'authored-loader-suv-tread-geometry-review.jpg',quality=96)
(a.out/'loader-suv-tread-provenance.json').write_text(json.dumps({'authored_not_measured':True,'atlas_size':[W,TILE*len(ids)],'rows':proof,'atlas_sha256':hashlib.sha256((a.out/'loader_suv_tread.png').read_bytes()).hexdigest()},indent=2)+'\n')
