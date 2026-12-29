#!/usr/bin/env python3
"""Reproducibly unroll one exact connected photographed CC0 grass leaf.

No generated pixels: every output RGB texel is copied exactly from an opaque
valid source RGBA texel in the one labeled component. The remap is for albedo
only; the existing actual OpenGrass mesh defines leaf silhouette/physics.
"""
from pathlib import Path
import hashlib, json
import numpy as np
from PIL import Image
from scipy.ndimage import label, find_objects
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'assets/irish_surface'
SOURCE=BASE/'grass_medium_02_color.png'
OUTPUT=BASE/'open_grass_leaf_albedo.png'
NOTICE=BASE/'open_grass_leaf_albedo.source.json'
SOURCE_SHA='8e3cac3d23ea6103a698c1b51bb6dec2886494aa9f9030ef15392a44d68d63e2'
BBOX=(288,942,507,50)
WIDTH,HEIGHT=32,256

def digest(b):return hashlib.sha256(b).hexdigest()
assert digest(SOURCE.read_bytes())==SOURCE_SHA
source=np.asarray(Image.open(SOURCE).convert('RGBA'));assert source.shape==(1024,1024,4)
components,_=label(source[:,:,3]>160,structure=np.array([[0,1,0],[1,1,1],[0,1,0]],dtype=np.uint8))
found=[]
for i,box in enumerate(find_objects(components)):
 if box is None:continue
 y,x=box
 if (x.start,y.start,x.stop-x.start,y.stop-y.start)==BBOX:found.append(i+1)
assert len(found)==1
component=components==found[0];assert int(component.sum())==10150
# The recorded source albedo is already an RGBA derivative of Poly Haven's
# exact original diffuse plus alpha. Exclude alpha-border bleed and black
# filler even inside the one component, then select only valid interior data.
valid=component&(source[:,:,3]>=235)&(source[:,:,:3].max(axis=2)>45)
ys,xs=np.where(valid);assert len(xs)==9259
valid_x=np.unique(xs);xlo,xhi=int(valid_x[0]),int(valid_x[-1]);assert (xlo,xhi)==(289,793)
out=np.zeros((HEIGHT,WIDTH,3),dtype=np.uint8);coords=np.zeros((HEIGHT,WIDTH,2),dtype='<u2')
for row in range(HEIGHT):
 # The actual selected photographed leaf runs from base on the right to
 # its curled tip on the left. UV.y=0 is the existing mesh's root.
 x=round(xhi-(xhi-xlo)*row/(HEIGHT-1));x=int(valid_x[np.argmin(abs(valid_x-x))]);valid_y=np.flatnonzero(valid[:,x]);assert len(valid_y)>0
 for col in range(WIDTH):
  # The geometry already defines silhouette. Remap the central 14–86%
  # of the actual valid cross-leaf interval, avoiding edge alpha bleed.
  y=round(int(valid_y[0])+int(valid_y[-1]-valid_y[0])*(.14+.72*col/(WIDTH-1)));y=int(valid_y[np.argmin(abs(valid_y-y))]);assert valid[y,x]
  out[row,col]=source[y,x,:3];coords[row,col]=(x,y)
assert np.array_equal(out,source[coords[:,:,1],coords[:,:,0],:3])
Image.fromarray(out).save(OUTPUT,compress_level=9)
mean=out.mean(axis=(0,1)).tolist();unique=len(np.unique(coords.reshape(-1,2),axis=0))
manifest={
 'schema':1,'asset':'Poly Haven Grass Medium 02','source_url':'https://polyhaven.com/a/grass_medium_02','license':'CC0','license_url':'https://polyhaven.com/license',
 'original_diffuse_md5':'4bb5230e09358d60dd767331685b2d36','original_alpha_md5':'b231cd6a1b5eb7ae21e7c2e626f8318c','source_derivative':'grass_medium_02_color.png','source_derivative_sha256':SOURCE_SHA,'existing_source_notice':'README.md and source-hashes.txt',
 'source_component_bbox_xywh':list(BBOX),'component_connectivity':4,'component_alpha_threshold_exclusive':160,'component_texels':int(component.sum()),'valid_alpha_threshold_inclusive':235,'valid_max_rgb_threshold_exclusive':45,'valid_component_texels':int(valid.sum()),'source_x_range_inclusive':[xlo,xhi],
 'mapping':'UV.y root rightmost x to tip leftmost x; UV.x central 14 through 86 percent of valid vertical interval. Exact nearest valid source x and y; no filtering, color invention, alpha padding or repaint. Existing blade mesh defines silhouette.',
 'output_size':[WIDTH,HEIGHT],'output_sha256':digest(OUTPUT.read_bytes()),'output_rgb_pixel_sha256':digest(out.tobytes()),'source_coordinate_le_u16_sha256':digest(coords.tobytes()),'unique_source_texels':unique,'output_mean_rgb_0_255':mean,
 'all_output_pixels_match_valid_source':True,'witnesses':[{'out_xy':[x,y],'source_xy':coords[y,x].tolist(),'rgb':out[y,x].tolist()} for x,y in [(0,0),(16,32),(8,128),(31,200),(16,255)]]}
NOTICE.write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps(manifest,indent=2))
