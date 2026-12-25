#!/usr/bin/env python3
"""CPU survey/weight/material binding check; no engine or GPU claim."""
from pathlib import Path
import numpy as np
import json,zlib,hashlib
from PIL import Image
root=Path(__file__).resolve().parents[1]
folder=root/'assets/elevation/kilauea_survey'
m=json.loads((folder/'manifest.json').read_text())
raw=zlib.decompress((folder/'summit_float32.bin').read_bytes())
assert hashlib.sha256(raw).hexdigest()==m['original_float32_le_sha256']
a=np.frombuffer(raw,dtype='<f4').copy().reshape(2002,2002)
for r in m['exceptional_repairs']:a.flat[r['index']]=r['replacement_m']
def smooth(lo,hi,x):
 f=np.clip((x-lo)/(hi-lo),0,1);return f*f*(3-2*f)
def h(x,y):
 v=np.sin(x*127.1+y*311.7)*43758.5453;return v-np.floor(v)
def noise(x,y):
 ix=np.floor(x);iy=np.floor(y)
 sx=smooth(0,1,x-ix);sy=smooth(0,1,y-iy)
 return (1-sy)*((1-sx)*h(ix,iy)+sx*h(ix+1,iy))+sy*((1-sx)*h(ix,iy+1)+sx*h(ix+1,iy+1))
r,c=np.mgrid[1:2001:20,1:2001:20]
x=c*2-614;z=r*2-2102;alt=a[r,c]
dx=(a[r,c+1]-a[r,c-1])/4;dz=(a[r+1,c]-a[r-1,c])/4
slope=1-1/np.sqrt(1+dx*dx+dz*dz)
coarse=noise(x*.0047+29.3,z*.0047+17.1)*.68+noise(x*.019+51.7,z*.019+8.2)*.32
grains=noise(x*.061+7.5,z*.061+31.2)
exposed=smooth(.055,.40,slope+(.5-coarse)*.08)
scoria=smooth(.23,.77,coarse*.74+grains*.26)
low=1-smooth(710,1060,alt)
rock=.06+.80*exposed
loose=(1-rock)*(.11+.42*scoria*(1-.45*low))
w=np.stack([1-rock-loose,rock,loose],axis=-1)
assert np.all(np.isfinite(w)) and w.min()>=0 and w.max()<=1 and np.max(np.abs(w.sum(axis=-1)-1))<1e-6
assert rock[slope>.35].mean()>rock[slope<.025].mean()+.5
assert loose.max()-loose.min()>.23
assert (np.histogram(alt,bins=[550,700,850,1000,1150,1300])[0]>0).all()
def scan(name):
 paths=[root/'assets/terrain'/f'{name}_{ch}.jpg' for ch in ['albedo','normal','roughness']]
 assert all(p.is_file() for p in paths)
 rgb=np.asarray(Image.open(paths[0]).convert('RGB')).astype(float)/255
 linear=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
 return linear.mean(axis=(0,1)).tolist()
for file in ['mountain.gdshader','mountain_web.gdshader']:
 s=(root/'shaders'/file).read_text()
 assert 'kilauea_basalt_weights(world_p,n)' in s and 'kilauea_basalt_grade(col,survey_grade)' in s
 assert s.count('{')==s.count('}') and s.count('(')==s.count(')')
 assert 'uniform bool kilauea_basalt=false' in s
print(json.dumps({'actual_source_posts':a.size,'sampled_geography':int(w.shape[0]*w.shape[1]),'altitude_m':{'minimum':float(alt.min()),'maximum':float(alt.max())},'weights':{'mean':w.mean(axis=(0,1)).tolist(),'min':w.min(axis=(0,1)).tolist(),'max':w.max(axis=(0,1)).tolist(),'sum_error':float(np.abs(w.sum(axis=-1)-1).max())},'mean_exposed_steep':float(rock[slope>.35].mean()),'mean_exposed_flat':float(rock[slope<.025].mean()),'source_scan_linear_rgb':{'legacy_smooth':scan('volcanic_smooth'),'dark_rock':scan('caldera_dark_rock'),'loose_rock':scan('rock_ground')},'actual_shader_compile_or_visual_claim':False},indent=2))
