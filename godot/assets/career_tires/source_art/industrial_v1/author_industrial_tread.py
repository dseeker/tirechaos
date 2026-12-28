#!/usr/bin/env python3
"""Original authored industrial pneumatic tire tread geometry, independent from real-photo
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
 if id=='forklift':
  # Original industrial pneumatic: strong contiguous center contact bands,
  # chunky transverse slots ending in dense outer shoulder edges.
  rib=(A<.16)&(A>.023+.012*np.sin(U*20*2*np.pi))
  lane=dist(U*21+S*.5+A*.48)
  shoulder=(A>.13)&(A<.47)&(lane<.39)
  notch=(A>.35)&(A<.46)&(dist(U*21+S*.5+.28)<.08)
  h=mask_height(rib|(shoulder&~notch),1.8)
 else:
  # Original skid-steer load-bearing open diagonal traction bars with
  # wide voids and staggered shoulder lug caps; not a solid tire replica.
  phi=phase(U*17+A*1.65+S*.5)
  lugs=(A>.036)&(A<.46)&(phi>.12)&(phi<.68)
  cap=(A>.33)&(A<.48)&(phase(U*17+A*.65+S*.5+.3)>.12)&(phase(U*17+A*.65+S*.5+.3)<.65)
  center=(A<.10)&(dist(U*34+S*.3)<.29)
  h=mask_height(lugs|cap|center,1.9)
 edge=np.clip((.5-A)/.014,0,1).astype(np.float32)
 return 1-(1-h)*edge
specs={s['id']:s for s in json.loads(a.profiles.read_text())['tires']}
ids=['forklift','skid_steer'];atlas=np.zeros((len(ids)*TILE,W,4),np.uint8)
board=Image.new('RGB',(1100,460),'#1c2631');draw=ImageDraw.Draw(board)
proof=[]
for k,id in enumerate(ids):
 s=specs[id];h=crown(id);gy,gx=np.gradient(h*s['tread_depth']);nx=-gx/(2*np.pi*s['radius']/W);ny=-gy/(s['width']/H);n=np.sqrt(1+nx*nx+ny*ny)
 row=np.uint8(np.clip(np.stack([h,np.zeros_like(h),nx/n*.5+.5,ny/n*.5+.5],-1)*255+.5,0,255));lo=k*TILE
 atlas[lo+G:lo+TILE-G]=row;atlas[lo:lo+G]=row[0];atlas[lo+TILE-G:lo+TILE]=row[-1]
 draw.text((10,k*230+8),id+' / authored nominal class depth '+str(s['tread_depth']),fill='white')
 board.paste(Image.fromarray(np.uint8(h*255),'L').resize((1080,190)),(10,k*230+25))
 proof.append({'id':id,'row':k,'nominal_depth_m':s['tread_depth'],'min':float(h.min()),'max':float(h.max()),'plateau_fraction':float((h>.98).mean()),'groove_fraction':float((h<.02).mean()),'row_sha256':hashlib.sha256(atlas[lo:lo+TILE].tobytes()).hexdigest()})
Image.fromarray(atlas,'RGBA').save(a.out/'industrial_tread.png',compress_level=8)
board.save(a.out/'authored-industrial-tread-geometry-review.jpg',quality=96)
(a.out/'industrial-tread-provenance.json').write_text(json.dumps({'authored_not_measured':True,'atlas_size':[W,TILE*len(ids)],'rows':proof,'atlas_sha256':hashlib.sha256((a.out/'industrial_tread.png').read_bytes()).hexdigest()},indent=2)+'\n')
