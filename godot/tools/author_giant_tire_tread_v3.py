#!/usr/bin/env python3
"""Original authored large-tire tread geometry, independent from real-photo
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
 if id=='monster_truck':
  # Broad, separated flotation paddles. Wide open evacuation between
  # alternating lugs, with independent rounded outer shoulder caps.
  phi=phase(U*16+A*1.76+S*.50)
  paddle=(phi>.13)&(phi<.70)&(A>.040)&(A<.455)
  outer=phase(U*16+A*.68+S*.50+.40)
  shoulder=(outer>.15)&(outer<.65)&(A>.345)&(A<.490)
  center=(A<.08)&(phase(U*32+.20*S)>.24)&(phase(U*32+.20*S)<.72)
  h=mask_height(paddle|shoulder|center,2.4)
 elif id=='mining_truck':
  # Distinct weather-exposed interlocking haul block lanes. Solid
  # large block faces separated by wide stepped diagonal channels.
  lane=np.floor(V*4).clip(0,3)
  a_lane=np.abs(phase(V*4)-.5)
  phi=dist(U*18+lane*.48+Y*.64+np.sign(Y)*.05)
  blocks=(phi<.38)&(a_lane<.42)&(phi+a_lane*.36<.47)
  # shoulders have slightly widened deeper ends, no center spine
  wing=dist(U*18+S*.50+.29)
  shoulder=(wing<.33)&(A>.405)&(A<.488)
  h=mask_height(blocks|shoulder,2.25)
 else:
  # Extra-large radial haul tire: strong connected central ribs with
  # distinct broad interrupted shoulders and no all-block grid.
  spine=(A<.155)&(A>.017+0.009*np.sin(U*18*2*np.pi))
  seam=(A<.155)&(A>.116)&(dist(U*19+S*.50)<.13)
  spine=spine&~seam
  phi=phase(U*19+A*1.35+S*.50)
  broad=(phi>.11)&(phi<.79)&(A>.177)&(A<.485)
  # Long original swept shoulder slots stop short of the spine.
  key=(A>.31)&(A<.445)&(dist(U*19+A*1.35+S*.50-.37)<.048)
  h=mask_height(spine|(broad&~key),2.4)
 edge=np.clip((.5-A)/.014,0,1).astype(np.float32)
 return 1-(1-h)*edge
specs={s['id']:s for s in json.loads(a.profiles.read_text())['tires']}
ids=['monster_truck','mining_truck','ultra_mining_truck'];atlas=np.zeros((len(ids)*TILE,W,4),np.uint8)
board=Image.new('RGB',(1100,690),'#1c2631');draw=ImageDraw.Draw(board)
proof=[]
for k,id in enumerate(ids):
 s=specs[id];h=crown(id);gy,gx=np.gradient(h*s['tread_depth']);nx=-gx/(2*np.pi*s['radius']/W);ny=-gy/(s['width']/H);n=np.sqrt(1+nx*nx+ny*ny)
 row=np.uint8(np.clip(np.stack([h,np.zeros_like(h),nx/n*.5+.5,ny/n*.5+.5],-1)*255+.5,0,255));lo=k*TILE
 atlas[lo+G:lo+TILE-G]=row;atlas[lo:lo+G]=row[0];atlas[lo+TILE-G:lo+TILE]=row[-1]
 draw.text((10,k*230+8),id+' / authored nominal class depth '+str(s['tread_depth']),fill='white')
 board.paste(Image.fromarray(np.uint8(h*255),'L').resize((1080,190)),(10,k*230+25))
 proof.append({'id':id,'row':k,'nominal_depth_m':s['tread_depth'],'min':float(h.min()),'max':float(h.max()),'plateau_fraction':float((h>.98).mean()),'groove_fraction':float((h<.02).mean()),'row_sha256':hashlib.sha256(atlas[lo:lo+TILE].tobytes()).hexdigest()})
Image.fromarray(atlas,'RGBA').save(a.out/'giant_tread.png',compress_level=8)
board.save(a.out/'authored-giant-tread-geometry-review.jpg',quality=96)
(a.out/'giant-tread-provenance.json').write_text(json.dumps({'authored_not_measured':True,'atlas_size':[W,TILE*len(ids)],'rows':proof,'atlas_sha256':hashlib.sha256((a.out/'giant_tread.png').read_bytes()).hexdigest()},indent=2)+'\n')
