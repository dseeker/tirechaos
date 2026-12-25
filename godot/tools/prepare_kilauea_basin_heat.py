#!/usr/bin/env python3
"""Authored heat zone from independently selected lower-quarter survey basin.
No trajectory files, tire/score data or target coordinates are consulted.
"""
import json,zlib,hashlib
from pathlib import Path
import numpy as np
from scipy.ndimage import label,distance_transform_edt
root=Path(__file__).resolve().parents[1]
folder=root/'assets/elevation/kilauea_survey'
manifest=json.loads((folder/'manifest.json').read_text())
raw=zlib.decompress((folder/'summit_float32.bin').read_bytes())
assert hashlib.sha256(raw).hexdigest()==manifest['original_float32_le_sha256']
a=np.frombuffer(raw,'<f4').copy().reshape(2002,2002)
for patch in manifest['exceptional_repairs']:a.flat[patch['index']]=patch['replacement_m']
# Exact full playable region including final (4000m) boundary.
a=a[1:,1:]
min_y=float(a.min());rim_y=float(a[1050,300])
# Choose lower quarter of total measured rim-to-basin relief, independently
# of gameplay routes. Select only the component containing the minimum.
level=min_y+.25*(rim_y-min_y)
labels,num=label(a<=level)
minimum=np.unravel_index(a.argmin(),a.shape)
component=labels==labels[minimum]
assert not (component[0].any() or component[-1].any() or component[:,0].any() or component[:,-1].any())
ys,xs=np.where(component)
pad=24 # 48m actual dry border
x0,x1=int(xs.min())-pad,int(xs.max())+pad+1
y0,y1=int(ys.min())-pad,int(ys.max())+pad+1
mask=component[y0:y1,x0:x1]
# Distances in actual metres, 1m offset locates the interpolated interface
# between adjacent surveyed grid post centres. Sign = exact authored field.
sdf=np.where(mask,-(distance_transform_edt(mask)*2.-1.),distance_transform_edt(~mask)*2.-1.).astype('<f4')
assert np.min(sdf)<-10 and np.max(sdf)>40
assert np.all(sdf[0]>0) and np.all(sdf[-1]>0) and np.all(sdf[:,0]>0) and np.all(sdf[:,-1]>0)
encoded=zlib.compress(sdf.tobytes(),9)
(folder/'basin_heat_sdf.bin').write_bytes(encoded)
m={'authored_not_observed_lava':True,'selection':'independent lower-quarter measured rim-to-basin relief, connected component containing minimum, 4-neighbour topology; no recorded tire path inputs','source_float32_sha256':manifest['original_float32_le_sha256'],'measured_minimum_m':min_y,'measured_launch_rim_m':rim_y,'authored_threshold_m':level,'grid_step_m':2,'origin_world_xz':[x0*2-612,y0*2-2100],'width':int(sdf.shape[1]),'height':int(sdf.shape[0]),'component_posts':int(mask.sum()),'component_area_estimate_m2':int(mask.sum()*4),'map_fraction':float(mask.sum()*4/16e6),'source_component_touches_map_edge':False,'dry_border_posts':pad,'raw_float32_sha256':hashlib.sha256(sdf.tobytes()).hexdigest(),'compressed_sha256':hashlib.sha256(encoded).hexdigest(),'sdf_range_m':[float(sdf.min()),float(sdf.max())]}
(folder/'basin_heat_manifest.json').write_text(json.dumps(m,indent=2)+'\n')
print(json.dumps(m,indent=2))
