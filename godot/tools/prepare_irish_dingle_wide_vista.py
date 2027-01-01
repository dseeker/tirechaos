#!/usr/bin/env python3
"""Reproject preserved actual GLO30/WBM source to Dingle C visual-only lattice.
Requires Python NumPy and GDAL. Existing C geometry and datum stay unchanged.
"""
import argparse,hashlib,json,zlib
from pathlib import Path
import numpy as np
from osgeo import gdal,osr
ap=argparse.ArgumentParser();ap.add_argument('--dem',type=Path,required=True);ap.add_argument('--wbm',type=Path,required=True);ap.add_argument('--out',type=Path,required=True);arg=ap.parse_args()
sha=lambda x:hashlib.sha256(x).hexdigest()
assert sha(arg.dem.read_bytes())=='7437dfedda4c3d1cfa39f628316daba2449bff69781fe2fe3cdf122ee209e3ec'
assert sha(arg.wbm.read_bytes())=='a8d4910dd8cdf6e096d947ba402a82782e7626fc7f2a82ff1da681067b90fdf7'
d=gdal.Open(str(arg.dem));w=gdal.Open(str(arg.wbm));assert d.GetGeoTransform()==w.GetGeoTransform() and d.RasterXSize==w.RasterXSize and d.RasterYSize==w.RasterYSize
s=osr.SpatialReference();s.ImportFromEPSG(2157);s.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER);t=osr.SpatialReference();t.ImportFromEPSG(4326);t.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER);transform=osr.CoordinateTransformation(s,t)
X,Z=np.meshgrid(np.arange(-8192,8193,32),np.arange(-8192,8193,32),indexing='ij');a=np.array(transform.TransformPoints(np.column_stack([443600-X.ravel(),602500-Z.ravel()]).tolist()));gt=d.GetGeoTransform();px=(a[:,0]-gt[0])/gt[1]-.5;py=(a[:,1]-gt[3])/gt[5]-.5;i=np.floor(px).astype(int);j=np.floor(py).astype(int);u=px-i;v=py-j
A=d.ReadAsArray();a=A[j,i];b=A[j,i+1];c=A[j+1,i];e=A[j+1,i+1];H=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,e+(c-e)*(1-u)+(b-e)*(1-v)).reshape(513,513).astype('<f4');assert np.isfinite(H).all()
C=w.ReadAsArray()[np.floor(py+.5).astype(int),np.floor(px+.5).astype(int)].reshape(513,513).astype(np.uint8)
assert sha(H.tobytes())=='6f7f09b5fa3feb6ebbcee0549d410dea15f1ef6f7729d6610de15442c13ea66e'
assert sha(C.tobytes())=='57727d9fd531132b850c1da45e1b33b0742635aa71f0ba3e15be30625fe96780'
arg.out.mkdir(parents=True,exist_ok=True);files={}
for key,raw in [('height',H.tobytes()),('water-class',C.tobytes())]:
 packed=zlib.compress(raw,9);chunks=[]
 for n,i in enumerate(range(0,len(packed),96*1024)):
  b=packed[i:i+96*1024];f=f'{key}.{n:02}.bin';(arg.out/f).write_bytes(b);chunks.append({'file':f,'bytes':len(b),'sha256':sha(b)})
 files[key]={'raw_bytes':len(raw),'raw_sha256':sha(raw),'compressed_bytes':len(packed),'compressed_sha256':sha(packed),'chunks':chunks}
(arg.out/'packet-receipt.json').write_text(json.dumps(files,indent=2));print(json.dumps(files,indent=2))
