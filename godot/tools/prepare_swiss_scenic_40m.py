#!/usr/bin/env python3
"""Derive genuine near-native 40m projected posts from the same pinned GLO30 DSM COGs.
Exterior visual-only ring; no new gameplay/collision elevations or artificial roughness.
"""
import argparse,hashlib,json,struct,time,urllib.request,zlib
from pathlib import Path
from osgeo import gdal
import numpy as np
gdal.UseExceptions()
SOURCE=[('davos-glo30.tif','N46_00_E009_00','6a7eccb6d198f01a1fdfcca0e1cef837ef294456fb7243ec4d0966e089b1e7fc'),('davos-glo30-east.tif','N46_00_E010_00','d24d707f394668ef429b28b22d1afc51f7ac5047293de177e46d9dc186c6b448')]
E0,N1=2765760,1206240;STEP=40;DIM=769;ORIGIN=(-15200,-15520)
def sha(b):return hashlib.sha256(b).hexdigest()
def get_source(cache,file,tile,expected):
 p=cache/file;url=f'https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_{tile}_DEM/Copernicus_DSM_COG_10_{tile}_DEM.tif'
 if not p.exists() or sha(p.read_bytes())!=expected:
  for i in range(3):
   try:
    with urllib.request.urlopen(url,timeout=90) as r:b=r.read()
    assert sha(b)==expected,(file,'official source hash mismatch');tmp=p.with_suffix('.part');tmp.write_bytes(b);tmp.replace(p);break
   except Exception:
    if i==2:raise
    time.sleep(2**i)
 assert sha(p.read_bytes())==expected
 print('Verified official pinned GLO30',file,p.stat().st_size,flush=True)
 return p,{'url':url,'sha256':expected,'bytes':p.stat().st_size}
def sample(vrt,step,dim):
 e1=E0+(dim-1)*step;n0=N1-(dim-1)*step
 out=gdal.Warp('',vrt,dstSRS='EPSG:2056',outputBounds=(E0-step/2,n0-step/2,e1+step/2,N1+step/2),width=dim,height=dim,resampleAlg=gdal.GRA_Bilinear,dstNodata=-9999,format='MEM',outputType=gdal.GDT_Float32)
 assert out.GetGeoTransform()==(E0-step/2,step,0.,N1+step/2,0.,-step)
 a=out.ReadAsArray().astype('<f4');assert a.shape==(dim,dim) and np.isfinite(a).all() and (a>0).all()
 return a
def coarse_at_fine(coarse):
 z,x=np.indices((DIM,DIM));ix=np.minimum(x//4,191);iz=np.minimum(z//4,191);u=(x-ix*4)/4.;v=(z-iz*4)/4.
 a=coarse[iz,ix];b=coarse[iz,ix+1];c=coarse[iz+1,ix];d=coarse[iz+1,ix+1]
 return np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--cache',type=Path,required=True);p.add_argument('--out',type=Path,required=True);args=p.parse_args();args.cache.mkdir(parents=True,exist_ok=True);args.out.mkdir(parents=True,exist_ok=True)
 paths=[];sources=[]
 for row in SOURCE:
  path,info=get_source(args.cache,*row);paths.append(str(path));sources.append(info)
 vrt=gdal.BuildVRT(str(args.cache/'scenic-adjacent.vrt'),paths);assert vrt is not None
 fine=sample(vrt,STEP,DIM);coarse=sample(vrt,160,193);coarse_raw=coarse.tobytes();legacy=coarse_at_fine(coarse)
 z,x=np.indices((DIM,DIM));outer=(x<256)|(x>512)|(z<256)|(z>512)
 residual=np.abs((fine-legacy)[outer]);local=(fine-1000.).astype('<f4');raw=local.tobytes();packed=struct.pack('<4sIiiIII',b'SW40',1,*ORIGIN,STEP,DIM,DIM)+zlib.compress(raw,9)
 assert len(raw)==DIM*DIM*4
 data=args.out/'swiss_scenic_40m.bin';data.write_bytes(packed)
 m={'schema':1,'complete':True,'source':'Copernicus GLO30 WorldDEM surface model; same pinned source as existing 160m ring; projected near-native 40m exterior surface only','source_cog':sources,'license':'https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf','notice':'Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.','sample_spacing_m':STEP,'sample_dimensions':[DIM,DIM],'origin_m':list(ORIGIN),'grid_lv95_bounds':[E0,N1-(DIM-1)*STEP,E0+(DIM-1)*STEP,N1],'absolute_datum_m':1000,'minimum_maximum_absolute_m':[float(fine.min()),float(fine.max())],'raw_sha256':sha(raw),'packed_sha256':sha(packed),'packed_bytes':len(packed),'legacy_regenerated_raw_sha256':sha(coarse_raw),'legacy_checked_source_raw_sha256':'75401115028001cf5fd4c3713e4f61d7829d422b937821871fd416045c7c0040','outside_unique_posts':int(outer.sum()),'outside_source_residual_from_160m_triangles_m':{str(k):float(np.quantile(residual,k)) for k in [0.5,0.9,0.95,0.99,1]},'visual_only':True,'runtime_download':False,'seam':'Physical 10m border exact, 640m datum feather, existing national exterior10m patch retains old apron; new visual surface blends over 160m outside its edge.'}
 (args.out/'manifest.json').write_text(json.dumps(m,indent=2)+'\n')
 assert sha(coarse_raw)==m['legacy_checked_source_raw_sha256']
 assert sha(packed)=='18d222b67f0e913695c496d15c4ce734a9aaacd397a888c944f05fb7aed9dcdb'
 assert sha((args.out/'manifest.json').read_bytes())=='e35f1ba3f3abe92984c4cd1877a700eeb350de2eae14cc01747f9296e5c4e5ca'
 print(json.dumps(m,indent=2),flush=True)
if __name__=='__main__':main()
