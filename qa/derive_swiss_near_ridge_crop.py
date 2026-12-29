#!/usr/bin/env python3
"""Reproduce exact source pixels from official verified original COG files.
Run with GDAL and SciPy; no fetching. NPZ container timestamp can differ;
raw source pixel arrays and final half texture are the immutable witnesses.
"""
import hashlib,json,numpy as np,sys
from pathlib import Path
from osgeo import gdal
from scipy.ndimage import map_coordinates
gdal.UseExceptions(); src,out=map(Path,sys.argv[1:]); sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
files={
 'swissalti3d_2023_2780-1190_0.5_2056_5728.tif':'9c4084baccb5069506930f80306d9949a795f34d7ed75fa0567f88c57b345c36',
 'swissalti3d_2023_2780-1190_2_2056_5728.tif':'bc030e826369991ae16fe921c42c5549781f409a5116a83cb6501ea4ec34ea43',
 'swissimage-dop10_2022_2780-1190_2_2056.tif':'8a1dcf5c9c112368acdc5e3464c0255370e4c23beb8f6a6c8742e9e69f0d7a29'}
assert all(sha(src/k)==v for k,v in files.items())
f,c,o=[gdal.Open(str(src/k)) for k in files]
assert f.GetGeoTransform()==(2780000.,.5,0.,1191000.,0.,-.5) and c.GetGeoTransform()==o.GetGeoTransform()==(2780000.,2.,0.,1191000.,0.,-2.)
fine=f.ReadAsArray(920,1280,400,400); coarse=c.ReadAsArray(230,320,100,100); optical=o.ReadAsArray(230,320,100,100).transpose(1,2,0)
i,j=np.indices((400,400)); coarse64=map_coordinates(c.ReadAsArray().astype(float),[320+(i+.5)*.25-.5,230+(j+.5)*.25-.5],order=1,mode='nearest'); coarse_at_fine_posts=coarse64.astype(np.float32)
assert hashlib.sha256(fine.tobytes()).hexdigest()=='610bea34a04ea2fb9110ef4adfbbf4a14706676779f2b9bb1a7af61be8b6c5fa'
assert hashlib.sha256(coarse.tobytes()).hexdigest()=='ee2ffdd735105af60d8bae1c3efe3e443a9297aa03bf3e8422c04a14126668ef'
assert hashlib.sha256(optical.tobytes()).hexdigest()=='eb14ce0823e19b61876a5af4d2af29cc74c138089af6da3472ac452688597250'
assert all(np.isfinite(v).all() for v in (fine,coarse,coarse_at_fine_posts)); np.savez_compressed(out,fine_0_5m=fine,coarse_2m=coarse,optical_2m=optical,coarse_at_fine_posts=coarse_at_fine_posts,delta_fine_coarse=(fine.astype(float)-coarse64).astype(np.float32))
print(json.dumps({'actual_source_files':files,'registered_full_source_neighbour_bilinear':True,'coarse_registered_sha256':hashlib.sha256(coarse_at_fine_posts.tobytes()).hexdigest(),'crop_LV95':[2780460,1190160,2780660,1190360]},indent=2))
