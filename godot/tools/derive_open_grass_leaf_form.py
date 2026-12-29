#!/usr/bin/env python3
"""Measure the projected silhouette of the verified connected real grass leaf.

Extract cross-width and lateral center from alpha, not generated geometry or
paint. The original source curled tip overlaps the x axis; sample the first
15/16 of projected leaf length and explicitly taper the final mesh tip. No
claim of measured 3D leaf posture or surveyed individual plants.
"""
from pathlib import Path
import hashlib, json
import numpy as np
from PIL import Image
from scipy.ndimage import label, find_objects
ROOT=Path(__file__).resolve().parents[1]
ASSET=ROOT/'assets/irish_surface'
SOURCE=ASSET/'grass_medium_02_color.png'
MANIFEST=ASSET/'open_grass_leaf_form.source.json'
INCLUDE=ROOT/'shaders/open_grass_source_leaf_form.gdshaderinc'
SHA='8e3cac3d23ea6103a698c1b51bb6dec2886494aa9f9030ef15392a44d68d63e2'
BBOX=[288,942,507,50]
def digest(b):return hashlib.sha256(b).hexdigest()
assert digest(SOURCE.read_bytes())==SHA
source=np.asarray(Image.open(SOURCE).convert('RGBA'));assert source.shape==(1024,1024,4)
components,_=label(source[:,:,3]>160,structure=np.array([[0,1,0],[1,1,1],[0,1,0]],dtype=np.uint8))
islands=[]
for i,box in enumerate(find_objects(components)):
 if box is None:continue
 y,x=box
 if [x.start,y.start,x.stop-x.start,y.stop-y.start]==BBOX:islands.append(i+1)
assert len(islands)==1
mask=components==islands[0];assert int(mask.sum())==10150
length=504;start=793;end=289
rows=[]
for i in range(16):
 t=i/16;cx=round(start-length*t)
 bands=[np.flatnonzero(mask[:,x]) for x in range(max(end,cx-3),min(start,cx+3)+1)]
 bands=[ys for ys in bands if len(ys)]
 assert bands
 width=float(np.median([ys[-1]-ys[0]+1 for ys in bands]))
 center=float(np.median([(ys[-1]+ys[0])/2 for ys in bands]))
 rows.append({'t':t,'source_x':cx,'median_width_px':width,'median_center_y_px':center})
maxwidth=max(row['median_width_px'] for row in rows);base=rows[0]['median_center_y_px']
assert maxwidth==28 and base==980.5
ratio=maxwidth/length
widths=[round(row['median_width_px']/maxwidth,8) for row in rows]
curves=[round((row['median_center_y_px']-base)/length,8) for row in rows]
def lit(values):return ','.join(f'{v:.8f}' for v in values)
include='''// Derived exact projected silhouette: Poly Haven Grass Medium 02 CC0.
// Reproduce tools/derive_open_grass_leaf_form.py; source manifest adjacent to asset.
// Measured alpha widths and lateral center, not measured 3D physiology.
// Last overlapping curled photo segment excluded; actual mesh tip tapers to zero.
'''
include+=f'const float OPEN_GRASS_LEAF_ASPECT={ratio:.8f};\n'
include+=f'const float OPEN_GRASS_LEAF_WIDTH[16]=float[16]({lit(widths)});\n'
include+=f'const float OPEN_GRASS_LEAF_CENTER[16]=float[16]({lit(curves)});\n'
include+='''vec2 open_grass_source_leaf_form(float t){
 float sample_t=clamp(t,0.,.9375)*16.;
 int i=min(int(floor(sample_t)),14);
 float s=clamp(sample_t-float(i),0.,1.);
 float width=mix(OPEN_GRASS_LEAF_WIDTH[i],OPEN_GRASS_LEAF_WIDTH[i+1],s);
 float center=mix(OPEN_GRASS_LEAF_CENTER[i],OPEN_GRASS_LEAF_CENTER[i+1],s);
 width*=1.-smoothstep(.9375,1.,t);
 return vec2(width,center);
}
'''
INCLUDE.write_text(include)
manifest={'schema':1,'asset':'Poly Haven Grass Medium 02','source_url':'https://polyhaven.com/a/grass_medium_02','license':'CC0','license_url':'https://polyhaven.com/license','source_png':'grass_medium_02_color.png','source_png_sha256':SHA,'source_component_bbox_xywh':BBOX,'component_texels':int(mask.sum()),'component_connectivity':4,'component_alpha_threshold_exclusive':160,'projected_length_px':length,'measured_max_width_px':maxwidth,'projected_width_length_ratio':ratio,'sampling':'Source x from verified connected leaf albedo mapping root-right to tip-left, median of cross section widths/centers within ±3 pixels; 16 samples through t=0.9375. End curled photo overlaps x axis, so final mesh tip uses explicit taper, not an asserted measured point. Source is a 2D silhouette, no absolute size/3D curvature or plant location claim.','rows':rows,'normalized_widths':widths,'normalized_center_offsets_per_length':curves,'shader_include_sha256':digest(INCLUDE.read_bytes())}
MANIFEST.write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps({'source_sha256':SHA,'component_texels':int(mask.sum()),'width_px':maxwidth,'length_px':length,'aspect':ratio,'include_sha256':manifest['shader_include_sha256']},sort_keys=True))
