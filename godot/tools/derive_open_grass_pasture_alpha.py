#!/usr/bin/env python3
"""Exact CC0 source alpha silhouette around one photographed grass leaf.
Only raw source alpha values (or explicit zero mask) are written. No generated
opaque pixels, no claim of measured 3D geometry or Irish plant identity."""
from pathlib import Path
import hashlib,json
import numpy as np
from PIL import Image
from scipy.ndimage import label,find_objects,binary_dilation
ROOT=Path(__file__).resolve().parents[1]
ASSET=ROOT/'assets/irish_surface'
SOURCE=ASSET/'grass_medium_02_color.png'
OUTPUT=ASSET/'open_grass_pasture_leaf_alpha.png'
NOTICE=ASSET/'open_grass_pasture_leaf_alpha.source.json'
SHA='8e3cac3d23ea6103a698c1b51bb6dec2886494aa9f9030ef15392a44d68d63e2'
BBOX=[288,942,507,50]
def digest(b):return hashlib.sha256(b).hexdigest()
assert digest(SOURCE.read_bytes())==SHA
source=np.asarray(Image.open(SOURCE).convert('RGBA'));assert source.shape==(1024,1024,4)
connect=np.array([[0,1,0],[1,1,1],[0,1,0]],dtype=np.uint8)
components,_=label(source[:,:,3]>160,structure=connect)
islands=[]
for i,box in enumerate(find_objects(components)):
 if box is None:continue
 y,x=box
 if [x.start,y.start,x.stop-x.start,y.stop-y.start]==BBOX:islands.append(i+1)
assert len(islands)==1
mask=components==islands[0];assert int(mask.sum())==10150
# The one-texel 4-connected exterior allows real photographic feather alpha,
# but never sample another >160 alpha connected component.
edge=binary_dilation(mask,structure=connect)&((components==0)|mask)
W,H=64,256;out=np.zeros((H,W),dtype=np.uint8);coords=[]
for row in range(H):
 t=row/(H-1); sample_t=min(t,.9375)
 x=round(793-504*sample_t)
 ys=np.flatnonzero(mask[:,x]);assert len(ys)>0
 center=(ys[0]+ys[-1])/2
 # 28 px measured maximum width; retain an actual one-pixel alpha edge.
 # Last overlapped curled source section is excluded; authored tip narrows
 # by remapping toward source cross section, zeros outside, no new alpha.
 taper=max(0.,(1.-t)/(1.-.9375)) if t>.9375 else 1.
 if taper<=0:continue
 for col in range(W):
  dx=((col+.5)/W-.5)*28/taper
  y=round(center+dx)
  if y<0 or y>=source.shape[0] or not edge[y,x]:continue
  out[row,col]=source[y,x,3];coords.append((row,col,x,y))
assert all(out[row,col]==source[y,x,3] for row,col,x,y in coords)
Image.fromarray(out).save(OUTPUT,compress_level=9)
notice={"asset":"Poly Haven Grass Medium 02","license":"CC0","source_url":"https://polyhaven.com/a/grass_medium_02","license_url":"https://polyhaven.com/license","source_derivative":SOURCE.name,"source_sha256":SHA,"source_component_bbox_xywh":BBOX,"source_component_texels":10150,"measured_length_px":504,"measured_width_px":28,"canonical_size":[W,H],"alpha_rule":"exact source raw alpha inside verified connected component plus one 4-connected non-other-component exterior; zero outside; last curled end excluded and authored tip narrowed with coordinate remap","source_copy_count":len(coords),"nonzero_pixels":int((out>0).sum()),"actual_alpha_128_coverage":float((out>127).mean()),"actual_alpha_values":sorted(int(x) for x in np.unique(out)),"alpha_png_sha256":digest(OUTPUT.read_bytes()),"alpha_raw_sha256":digest(out.tobytes())}
NOTICE.write_text(json.dumps(notice,indent=2)+'\n')
print(json.dumps(notice,sort_keys=True))
