#!/usr/bin/env python3
"""Bake exact adaptive survey pilot source heights for optional Terrain3D clipmap.
Same 2m vertex grid and deterministic 8m seam feather as SwissSurveyDetail.
No GPU displacement in actual tire area; authoritative physical mesh remains Jolt.
"""
from pathlib import Path
import hashlib,json,sys,zlib
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parents[1];A=ROOT/'assets/elevation/swiss';O=A/'terrain3d';O.mkdir(exist_ok=True)
manifest=json.loads((A/'swiss_manifest.json').read_text());raw=Path(sys.argv[1]).read_bytes();assert hashlib.sha256(raw).hexdigest()==manifest['raw_post_sha256'];base=np.frombuffer(raw,dtype='<f4').reshape(1025,1025)
# Common 640m multiple boundaries, aligned to 256m Terrain3D regions.
X0,Z0=-2560,0;W=H=1280; STEP=2
x=X0+np.arange(W)*STEP;z=Z0+np.arange(H)*STEP;gx=(x+4960)//2;gz=(z+5280)//2;ix=np.minimum(gx//5,1023);iz=np.minimum(gz//5,1023);u=(gx-ix*5)[None,:]/5.;v=(gz-iz*5)[:,None]/5.
a=base[iz[:,None],ix[None,:]];b=base[iz[:,None],ix[None,:]+1];c=base[iz[:,None]+1,ix[None,:]];d=base[iz[:,None]+1,ix[None,:]+1]
height=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))-1000.
res=np.zeros((H,W),np.float32)
for tx in range(16):
 for tz in range(16):
  p=A/'detail'/f'detail_{tx:02}_{tz:02}.bin'
  if not p.exists():continue
  xs=np.flatnonzero((gx>=tx*320)&(gx<(tx+1)*320));zs=np.flatnonzero((gz>=tz*320)&(gz<(tz+1)*320))
  if not len(xs) or not len(zs):continue
  data=np.frombuffer(zlib.decompress(p.read_bytes()),dtype='<i2').reshape(321,321)
  res[np.ix_(zs,xs)]=data[(gz[zs]-tz*320)[:,None],(gx[xs]-tx*320)[None,:]]*.01
xx,zz=np.meshgrid(x,z);e=np.minimum(np.minimum(xx%160,160-xx%160),np.minimum(zz%160,160-zz%160));w=np.clip(e/8.,0,1);w=w*w*(3-2*w)
# No authored ponds in this selected footprint. Retain source if missing
# pilot tile (same exact 10m fallback as current SwissTerrain).
height=(height+res*w).astype('<f4');assert np.isfinite(height).all()
# Actual altitude/slope landcover; two strongest of snow/rock/grass, official
# Terrain3D control-map bits (not reinterpretation of float numeric values).
dz,dx=np.gradient(height,STEP);ny=1/np.sqrt(1+dx*dx+dz*dz)
def smooth(a,b,p):t=np.clip((p-a)/(b-a),0,1);return t*t*(3-2*t)
alt=height+1000;snowline=2100+90*np.sin(xx*.004+zz*.003)+70*np.cos(zz*.006-xx*.003)
snow=smooth(snowline-120,snowline+160,alt)*(1-smooth(.15,.43,1-ny)*.9);rock=np.minimum(1-snow,smooth(.15,.43,1-ny)*.9);grass=np.maximum(0,1-snow-rock)
weights=np.stack([snow,rock,grass],axis=-1);order=np.argsort(weights,axis=-1);first=order[...,2];second=order[...,1];f=np.take_along_axis(weights,first[...,None],-1)[...,0];s=np.take_along_axis(weights,second[...,None],-1)[...,0];blend=np.rint(s/np.maximum(f+s,.0001)*255).astype(np.uint32)
control=((first.astype(np.uint32)<<27)|(second.astype(np.uint32)<<22)|(blend<<14)).astype('<u4')
files={}
for name,array in [('height',height),('control',control)]:
 data=array.tobytes();packed=zlib.compress(data,9);file=O/(name+'.bin');file.write_bytes(packed);files[name]={'file':file.name,'packed_bytes':len(packed),'sha256':hashlib.sha256(packed).hexdigest(),'uncompressed_bytes':len(data),'raw_sha256':hashlib.sha256(data).hexdigest()}
for role,material in [('snow','snow_02'),('rock','marble_cliff_03'),('grass','short_grass')]:
 T=ROOT/'assets/terrain'; alb=Image.open(T/f'{material}_albedo.jpg').convert('RGB');normal=Image.open(T/f'{material}_normal.jpg').convert('RGB');rough=Image.open(T/f'{material}_roughness.jpg').convert('L')
 size=(1024,1024);alb=alb.resize(size,Image.Resampling.LANCZOS);normal=normal.resize(size,Image.Resampling.LANCZOS);rough=rough.resize(size,Image.Resampling.LANCZOS)
 alb.putalpha(Image.new('L',size,128));normal.putalpha(rough);alb.save(O/f'{role}_albedo_height.png',optimize=True);normal.save(O/f'{role}_normal_roughness.png',optimize=True)
result={'source':'© swisstopo SwissALTI3D 2023 native2m pilot, see detail/manifest.json','source_detail_manifest_sha256':hashlib.sha256((A/'detail'/'manifest.json').read_bytes()).hexdigest(),'source_base_raw_sha256':manifest['raw_post_sha256'],'world_origin_m':[X0,Z0],'dimensions':[W,H],'step_m':STEP,'vertical_datum_m':1000,'height_min_max_world_m':[float(height.min()),float(height.max())],'transform':'same 10m triangle baseline + measured2m residual feathered8m at160m microtile seam; no ponds within selected visual slice','control_format':'Terrain3D 1.1 uint32 bit field stored raw in Image.FORMAT_RF; blend slope/altitude surveyed snow/rock/grass; no texture displacement','files':files,'texture_origin':'existing credited CC0 terrain assets snow_02, marble_cliff_03, short_grass; alpha albedo constant neutral (no height displacement), original normal RGB and roughness grayscale alpha; see assets/ASSET-SOURCES.md'};(O/'manifest.json').write_text(json.dumps(result,indent=2)+'\n');print(result)
