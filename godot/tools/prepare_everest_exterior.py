#!/usr/bin/env python3
"""Actual 36km²-side Copernicus GLO30 exterior, source native windows only."""
import argparse,pathlib,json,math,hashlib,zlib,concurrent.futures
import numpy as np
from scipy.ndimage import map_coordinates
from osgeo import gdal
p=argparse.ArgumentParser();p.add_argument('raw',type=pathlib.Path);p.add_argument('output',type=pathlib.Path);p.add_argument('--fetch',action='store_true');a=p.parse_args()
r=a.raw;o=a.output;r.mkdir(parents=True,exist_ok=True);o.mkdir(parents=True,exist_ok=True)
gdal.UseExceptions()
for k,v in {'GDAL_DISABLE_READDIR_ON_OPEN':'EMPTY_DIR','CPL_VSIL_CURL_ALLOWED_EXTENSIONS':'.tif','GDAL_HTTP_TIMEOUT':'45','GDAL_HTTP_MAX_RETRY':'1','GDAL_HTTP_MULTIRANGE':'SERIAL','GDAL_CACHEMAX':'128'}.items():gdal.SetConfigOption(k,v)
lat,lon=27.988,86.925;mlon,mlat=98372.76223844873,110819.25720041711
x,z=np.meshgrid(np.arange(-18000,18001,60),1920+np.arange(-18000,18001,60));row=(29-(lat-z/mlat))*3600;col=((lon+x/mlon)-86)*3600
r0=math.floor(row.min())-3;r1=math.ceil(row.max())+4;c0=math.floor(col.min())-3;c1=math.ceil(col.max())+4
tasks=[]
for north in [28,27]:
 for east in [86,87]:
  row_base=(28-north)*3600;col_base=(east-86)*3600
  i0=max(0,r0-row_base);i1=min(3600,r1-row_base);j0=max(0,c0-col_base);j1=min(3600,c1-col_base)
  assert i1>i0 and j1>j0
  key=f'Copernicus_DSM_COG_10_N{north}_00_E{east:03d}_00_DEM';url=f'https://copernicus-dem-30m.s3.amazonaws.com/{key}/{key}.tif'
  path=r/f'N{north}E{east:03d}-native-crop.tif'
  tasks.append((north,east,row_base,col_base,i0,i1,j0,j1,url,path))
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def get(t):
 north,east,rb,cb,i0,i1,j0,j1,url,path=t
 if a.fetch:
  ds=gdal.Open('/vsicurl/'+url);assert (ds.RasterXSize,ds.RasterYSize)==(3600,3600)
  gt=ds.GetGeoTransform();assert abs(gt[0]+gt[1]*.5-east)<1e-8 and abs(gt[3]+gt[5]*.5-(north+1))<1e-8
  data=ds.ReadAsArray(j0,i0,j1-j0,i1-i0).astype(np.float32)
  cp=gdal.GetDriverByName('GTiff').Create(str(path),j1-j0,i1-i0,1,gdal.GDT_Float32,options=['COMPRESS=DEFLATE','PREDICTOR=3'])
  cp.SetGeoTransform((gt[0]+j0*gt[1],gt[1],0,gt[3]+i0*gt[5],0,gt[5]));cp.SetProjection(ds.GetProjection());cp.GetRasterBand(1).WriteArray(data);cp=None
 else:
  cp=gdal.Open(str(path));data=cp.ReadAsArray().astype(np.float32);assert data.shape==(i1-i0,j1-j0)
 print('NATIVE CROP',path.name,'bytes',path.stat().st_size,'sha',sha(path),flush=True)
 return (t,data,{'url':url,'source_native_grid':'1 arc-second, RasterPixelIsPoint','cropped_window_px':[j0,i0,j1-j0,i1-i0],'crop_file':path.name,'crop_sha256':sha(path),'crop_bytes':path.stat().st_size,'no_full_source_hash_claim':True})
area=np.full((r1-r0,c1-c0),np.nan,np.float32);rows=[]
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
 for t,v,m in pool.map(get,tasks):
  _,_,rb,cb,i0,i1,j0,j1,_,_=t;area[rb+i0-r0:rb+i1-r0,cb+j0-c0:cb+j1-c0]=v;rows.append(m)
assert np.isfinite(area).all()
dem=map_coordinates(area,[row-r0,col-c0],order=1).astype('<f4');assert dem.shape==(601,601) and np.isfinite(dem).all()
payload=dem.tobytes();f=o/'everest-exterior-60m.bin';f.write_bytes(zlib.compress(payload,9))
m={'schema':1,'sources':rows,'source_dataset':'Copernicus GLO30 public actual DSM','source_vertical_datum':'EGM2008','existing_game_projection':'WGS84 local tangent at 27.988,86.925 (not survey projection beyond original local footprint)','center_world_xz':[0,1920],'extent_m':[36000,36000],'grid_width':601,'spacing_m':60,'valid_posts':dem.size,'elevation_range_m':[float(dem.min()),float(dem.max())],'raw_sha256':hashlib.sha256(payload).hexdigest(),'compressed_sha256':sha(f),'compressed_bytes':f.stat().st_size,'source_no_native_resolution_claim':True,'license':'Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf'}
(o/'everest-exterior.json').write_text(json.dumps(m,indent=2)+'\n')
print(json.dumps(m,indent=2))
