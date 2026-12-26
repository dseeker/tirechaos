#!/usr/bin/env python3
"""Derive all-map Highland visual LOD from original exact measured 1m terrain.
Visual-only selection. Never changes source elevations or physical sampling.
Requires NumPy; output canonical rounded JSON, no runtime source fetch.
"""
import argparse,hashlib,json,zlib
from pathlib import Path
import numpy as np
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
source=a.project/'assets/elevation/highland_survey';m=json.loads((source/'manifest.json').read_text());data=(source/'glencoe_lossless.bin').read_bytes();assert hashlib.sha256(data).hexdigest()==m['compressed_sha256']=='a9366c1bfce682503e4bc38da69cd69f398e65433d4ee365a24e1bfe3e3f972c'
assert m['width']==m['height']==2981 and m['float32_exceptions']==0
raw=zlib.decompress(data);d=np.frombuffer(raw,dtype='<i4').reshape(2981,2981);h=(np.cumsum(np.cumsum(d,axis=0,dtype=np.int64),axis=1,dtype=np.int64)/100.).astype('<f4');assert hashlib.sha256(h.tobytes()).hexdigest()==m['original_float32_le_sha256']=='42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c'
o=np.array(m['source_world_origin_xz']);sp=m['spacing_m'];assert m['play_min_xz']==[-1280.,-1600.] and m['play_max_xz']==[960.,640.]
X,Z=np.meshgrid(np.arange(161.),np.arange(161.))
def sample(x,z):
 u=(x-o[0])/sp;v=(z-o[1])/sp;ix=np.floor(u).astype(int);iz=np.floor(v).astype(int);fx=u-ix;fz=v-iz;return (h[iz,ix]*(1-fx)+h[iz,ix+1]*fx)*(1-fz)+(h[iz+1,ix]*(1-fx)+h[iz+1,ix+1]*fx)*fz
def approx(H,s):
 ix=np.minimum((X/s).astype(int),160//s-1)*s;iz=np.minimum((Z/s).astype(int),160//s-1)*s;fx=(X-ix)/s;fz=(Z-iz)/s;a=H[iz,ix];b=H[iz,ix+s];c=H[iz+s,ix];d=H[iz+s,ix+s];return np.where(fx+fz<=1,a+(b-a)*fx+(c-a)*fz,d+(c-d)*(1-fx)+(b-d)*(1-fz))
rows=[]
for j in range(14):
 for i in range(14):
  H=sample(-1280+160*i+X,-1600+160*j+Z);dz,dx=np.gradient(H);slope=np.degrees(np.arctan(np.hypot(dx,dz)));cliff=float((slope>=35).mean());curvature=np.abs(np.gradient(dx,axis=1)+np.gradient(dz,axis=0));errs={n:np.abs(approx(H,n)-H) for n in [8,4,2]};ep={n:float(np.quantile(e,.95)) for n,e in errs.items()};spacing=2 if cliff>=.25 and ep[8]>=1.8 else (4 if cliff>=.10 and ep[8]>=.75 else 8)
  rows.append({'tile':[i,j],'spacing_m':spacing,'source_cliff_fraction':round(cliff,6),'source_curvature_p95_m_inv':round(float(np.quantile(curvature,.95)),6),'p95_height_error_m':{str(n):round(ep[n],6) for n in (8,4,2)},'max_height_error_m':{str(n):round(float(errs[n].max()),6) for n in (8,4,2)}})
counts={str(n):sum(r['spacing_m']==n for r in rows) for n in [2,4,8]};assert counts=={'2':58,'4':55,'8':83}
plan={'schema':1,'original_float32_source_sha256':m['original_float32_le_sha256'],'original_compressed_sha256':m['compressed_sha256'],'source_spacing_m':sp,'tile_m':160,'play_min_xz':m['play_min_xz'],'play_max_xz':m['play_max_xz'],'tile_dimensions':[14,14],'source_method':'Evaluate original exact bilinear source at each world-meter post within each 160m tile against original 8/4/2m triangle-diagonal sampling. Source error captures local relief/curvature; slope>=35 deg fraction. 2m iff cliff>=.25 & coarse p95>=1.8m; else 4m iff cliff>=.10 & coarse p95>=.75m; else 8m. No artificial geometry or height. Full playable tile coverage. Measured nonphysical apron uses exact source at 8m instead of original 12m; actual outer OS50/halo original unchanged.','counts':counts,'baseline_triangles':196*800,'selected_triangles':sum((160//r['spacing_m'])**2*2 for r in rows),'baseline_worst_tile_p95_m':max(r['p95_height_error_m']['8'] for r in rows),'selected_worst_tile_p95_m':max(r['p95_height_error_m'][str(r['spacing_m'])] for r in rows),'rows':rows}
a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(plan,separators=(',',':'),sort_keys=True)+'\n');print({k:v for k,v in plan.items() if k!='rows'});print('plan SHA256',hashlib.sha256(a.out.read_bytes()).hexdigest())
