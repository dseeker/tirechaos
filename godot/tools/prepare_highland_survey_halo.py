#!/usr/bin/env python3
"""Archive every additional actual original Float32 LiDAR post, including exact NoData mask."""
import argparse,hashlib,json,zlib
from pathlib import Path
import numpy as np
from osgeo import gdal
p=argparse.ArgumentParser()
p.add_argument('halo',type=Path)
p.add_argument('output',type=Path)
a=p.parse_args()
gdal.UseExceptions()
out=a.output;out.mkdir(parents=True,exist_ok=True)
original_hash='42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c'
source_url='https://srsp-open-data.s3.amazonaws.com/lidar/phase-1/dtm/27700/gridded/NN15_1M_DTM_PHASE1.tif'
source_full_sha='8a4559a961f3fa2e33d8568a15c58aff2a44c3557f788a4e16478533dceb21c1'
d=gdal.Open(str(a.halo));band=d.GetRasterBand(1);field=band.ReadAsArray().astype('<f4');gt=d.GetGeoTransform()
assert field.shape==(3981,3981) and band.GetNoDataValue()==-9999 and abs(gt[1]-.9999944)<1e-10
assert hashlib.sha256(field[500:3481,500:3481].tobytes()).hexdigest()==original_hash
regions={'north':(0,0,3981,500),'south':(0,3481,3981,500),'west':(0,500,500,2981),'east':(3481,500,500,2981)}
rows=[]
for name,(x,z,w,h) in regions.items():
    f=field[z:z+h,x:x+w].copy();valid=np.isfinite(f)&(f!=-9999.)
    # Integer hundredths retain the original Float32 values, including
    # sentinel -9999, with explicit exceptions if source has other precision.
    q=np.round(f.astype(np.float64)*100).astype('<i4')
    reconstructed=(q.astype(np.float64)/100.).astype('<f4')
    exceptions=np.flatnonzero(reconstructed.ravel()!=f.ravel()).astype('<u4')
    ex=np.empty((len(exceptions),2),dtype='<u4')
    ex[:,0]=exceptions;ex[:,1]=f.ravel()[exceptions].view('<u4')
    pred=q.copy()
    pred[1:,:]-=q[:-1,:]
    pred[:,1:]-=pred[:,:-1].copy()
    packed=zlib.compress(pred.tobytes()+ex.tobytes(),9)
    (out/(name+'.bin')).write_bytes(packed)
    row={'name':name,'rect_posts_xzwh':[x,z,w,h],'valid_posts':int(valid.sum()),'posts':f.size,'exact_float32_sha256':hashlib.sha256(f.tobytes()).hexdigest(),'valid_mask_sha256':hashlib.sha256(np.packbits(valid.ravel(),bitorder='little').tobytes()).hexdigest(),'compressed_sha256':hashlib.sha256(packed).hexdigest(),'exceptions':len(exceptions),'packed_bytes':len(packed)}
    rows.append(row);print(row)
o={'schema':1,'source':'Scottish Public Sector LiDAR Phase I DTM, Scottish Government / SEPA / Scottish Water; captured March 2011-May 2012','source_url':source_url,'license':'Open Government Licence v3','license_url':'https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/','source_crs':'EPSG:27700','source_full_sha256':source_full_sha,'source_original_window':[2980,1500,3981,3981],'raw_window_sha256':hashlib.sha256(a.halo.read_bytes()).hexdigest(),'raw_window_bytes':a.halo.stat().st_size,'geotransform':list(gt),'original_central_float32_sha256':original_hash,'raw_outside_posts':sum(r['posts'] for r in rows),'raw_outside_valid_posts':sum(r['valid_posts'] for r in rows),'grid_size':3981,'spacing_m':gt[1],'source_world_origin_xz':[-1675.9906815999932-500*gt[1],-2005.9887663999918-500*gt[1]],'nodata':-9999.,'bands':rows,'source_limit':'All actual original adjacent 1m LiDAR posts outside currently verified crop, including original NoData (sentinel intact and packed mask hash). Original crop remains bit-identical/physical. Geometry may sample measured posts at a coarser visual grid; NoData queries genuine OS Terrain 50 only, not interpolated fictional heights.'}
(out/'manifest.json').write_text(json.dumps(o,indent=2)+'\n')
print('TOTAL',o['raw_outside_posts'],o['raw_outside_valid_posts'])
