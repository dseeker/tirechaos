#!/usr/bin/env python3
"""Reproduce the original surface-FX sprite atlas; source PBR scan crops + authored masks.
No network, no third-party flipbook, no claim of a photograph of animated dust or liquid.
"""
from pathlib import Path
import hashlib,json
import numpy as np
from scipy.ndimage import label
from PIL import Image,ImageDraw,ImageFilter
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/terrain'; OUT=ROOT/'assets/surface_fx'; OUT.mkdir(exist_ok=True)
T=96; COLS=4; ROWS=10
rng=np.random.default_rng(20261227)
atlas=Image.new('RGBA',(COLS*T,ROWS*T),(0,0,0,0))
rows=['dust','grass_blade','dry_soil','wet_mud','snow_powder','snow_grain','water_drop','water_mist','molten_drop','dark_smoke']
src_names=['grass_atlas_alpha.png','grass_atlas_albedo.jpg','grass_path_2_albedo.jpg','snow_02_albedo.jpg']
sources={n:Image.open(SRC/n) for n in src_names}
yy,xx=np.mgrid[-1:1:complex(T),-1:1:complex(T)]
def noise():
 a=np.zeros((T,T),float)
 for n,amp in [(5,.52),(11,.28),(23,.13),(46,.07)]:
  g=(rng.random((n,n))*255).astype(np.uint8)
  a+=np.asarray(Image.fromarray(g).resize((T,T),Image.Resampling.BICUBIC))/255*amp
 return a
def rgba(rgb,alpha):
 rgb=np.broadcast_to(np.array(rgb),(T,T,3))
 return Image.fromarray(np.dstack((np.clip(rgb,0,255),np.clip(alpha*255,0,255))).astype(np.uint8),'RGBA')
def soft(row,col):
 n=noise(); phase=col/3; x=xx+(n-.5)*.11; y=yy+.08*(n-.5)
 sx=.75 if row!=7 else .65; sy=.69 if row!=9 else .85
 radius=np.sqrt((x/sx)**2+(y/sy)**2)
 radius+=.30*(n-.5)
 fall=np.clip(1-radius,0,1)**1.25
 alpha=fall*(.32+.82*n)*(1-.19*phase)
 alpha*=np.clip(.62+.52*n+ .18*np.sin(yy*13+xx*3+phase*2),0,1)
 # Feathered diffuse small-scale density; color is neutral for material tint.
 rgb=np.stack([180+68*n]*3,axis=-1)
 return rgba(rgb,alpha)
def crop_tex(name,col):
 im=sources[name].convert('RGB');w,h=im.size
 a=128+col*311;b=190+col*263
 return np.asarray(im.crop((a,b,a+384,b+384)).resize((T,T),Image.Resampling.LANCZOS)).astype(float)
def solid(row,col):
 # Fine asymmetric authored silhouettes sampled with original photographed material texels.
 a=Image.new('L',(T*3,T*3),0);dr=ImageDraw.Draw(a);pts=[]
 for j in range(21):
  angle=j*2*np.pi/21+rng.uniform(-.09,.09);r=rng.uniform(.69,.97)
  sx=.64 if row in (2,3) else .58
  sy=.72 if row in (2,3) else .75
  pts.append((T*1.5+np.cos(angle)*r*T*1.5*sx,T*1.5+np.sin(angle)*r*T*1.5*sy))
 dr.polygon(pts,fill=255)
 a=a.resize((T,T),Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(.35))
 alpha=np.asarray(a).astype(float)/255
 alpha*=np.clip(.72+.42*noise(),0,1)
 if row==5:
  rgb=crop_tex('snow_02_albedo.jpg',col)*.88+15
 else:
  rgb=crop_tex('grass_path_2_albedo.jpg',col)
  if row==3:rgb*=np.array([.50,.43,.36]); rgb+=7*noise()[:,:,None]
 return rgba(rgb,alpha)
def grass(col):
 a=sources['grass_atlas_alpha.png'];im=sources['grass_atlas_albedo.jpg'].convert('RGB');w,h=im.size
 # Complete tapered leaves from the existing documented source scan.
 # Preserve source leaf silhouette, including authentic ends and folds.
 boxes=[(.35,.225,.43,.735),(.668,.165,.831,.90),(.275,.912,.78,.985),(.448,.046,.621,.768)]
 u0,v0,u1,v1=boxes[col]
 box=(int(w*u0),int(h*v0),int(w*u1),int(h*v1))
 rgb=im.crop(box);m=np.asarray(a.crop(box),dtype=float)
 alpha=(np.clip(m/65535.,0,1)*255).astype(np.uint8)
 components,n=label(alpha>8)
 if n:
  counts=np.bincount(components.ravel());counts[0]=0;alpha[components!=int(np.argmax(counts))]=0
 crop=rgb.convert('RGBA');crop.putalpha(Image.fromarray(alpha,'L'))
 bbox=crop.getbbox();crop=crop.crop(bbox) if bbox else crop
 if crop.width>crop.height:crop=crop.transpose(Image.Transpose.ROTATE_90)
 crop.thumbnail((68,76),Image.Resampling.LANCZOS)
 out=Image.new('RGBA',(T,T),(0,0,0,0));out.alpha_composite(crop,((T-crop.width)//2,(T-crop.height)//2));return out
def droplet(row,col):
 n=noise();x=xx*(1+.11*col);y=yy
 # Authored fine fluid silhouettes, curved edge and specular intensity.
 r=np.sqrt((x/.35)**2+(y/.77)**2)
 alpha=np.clip((1-r)*8,0,1)
 if row==6:
  edge=np.clip(1-abs(r-.74)*6,0,1)
  highlight=np.exp(-((x+.10)**2/.017+(y+.23)**2/.11))
  rgb=np.stack([108+110*edge+35*highlight,153+83*edge+18*highlight,175+73*edge+9*highlight],axis=-1)
  alpha*=.32+.17*edge+.51*highlight
 else:
  # Authored hot molten skin, shading driven by thermal color in shader,
  # actual game hazards are fictional, not observed physical lava imagery.
  rgb=np.stack([218+35*n,85+65*n,28+22*n],axis=-1)
 return rgba(rgb,alpha)
for r,row in enumerate(rows):
 for c in range(COLS):
  if r in [0,4,7,9]:im=soft(r,c)
  elif r==1:im=grass(c)
  elif r in [2,3,5]:im=solid(r,c)
  else:im=droplet(r,c)
  atlas.paste(im,(c*T,r*T))
path=OUT/'contact_atlas.png';atlas.save(path,optimize=True)
manifest={'atlas_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'dimensions':[COLS*T,ROWS*T],'tile_size':T,'columns':COLS,'rows':rows,'source_license':'Poly Haven source CC0; new original procedural sprite masks and transforms MIT with the game, no proprietary inputs','original_asset_sources':'res://assets/ASSET-SOURCES.md','source_urls':{'grass_atlas_alpha.png':'https://polyhaven.com/a/grass_medium_02','grass_atlas_albedo.jpg':'https://polyhaven.com/a/grass_medium_02','grass_path_2_albedo.jpg':'https://polyhaven.com/a/grass_path_2','snow_02_albedo.jpg':'https://polyhaven.com/a/snow_02'},'inputs':{n:hashlib.sha256((SRC/n).read_bytes()).hexdigest() for n in src_names},'method':'Grass actual provider atlas excerpts; dry/mud/snow grain actual existing PBR color source crops with authored fine irregular alpha; soft dust, powder, mist, smoke and water/molten drops strictly authored original procedural sprite shapes, four phase/shape frames each; no observed fluid simulations or photographic flipbook claim.'}
(OUT/'SOURCES.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(path,manifest['atlas_sha256'])
