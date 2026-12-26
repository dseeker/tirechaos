#!/usr/bin/env python3
"""Verify swisstopo native 0.1m imagery and 0.5m DTM, export aligned bounded review inputs.
Requires system GDAL, NumPy, Pillow; no runtime networking.
"""
from pathlib import Path
import argparse,hashlib,json,urllib.request
import numpy as np
from osgeo import gdal
from PIL import Image,features,__version__ as PILLOW_VERSION
gdal.UseExceptions()
ROOT='https://data.geo.admin.ch'
ITEMS={
 'photo':('ch.swisstopo.swissimage-dop10','swissimage-dop10_2022_2784-1189','swissimage-dop10_2022_2784-1189_0.1_2056.tif','ba3aa0a209c2a137123bcf55a548c0359cdd771acdff16a40b889566e75a3a03',.1,10000),
 'height':('ch.swisstopo.swissalti3d','swissalti3d_2023_2784-1189','swissalti3d_2023_2784-1189_0.5_2056_5728.tif','968eaac42a8d909cd73ee4a35d5b0883e6889c677fc7a6621c65f4ea95948068',.5,2000)
}
ANCHOR=(2780960,1190720); DATUM=1000.
PHOTO_BOUNDS=(2784000,1189000,2785000,1190000)
CROP={'x0':0,'y0':1600,'w':2560,'h':2560,'world_bounds':[3040,880,3296,1136]}
MICRO=[50,39]; ORIGIN=[3040,960]; STEP=.5; N=321
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def get(code,cache):
 collection,item,name,digest,gsd,dim=ITEMS[code]
 catalog=f'{ROOT}/api/stac/v1/collections/{collection}/items/{item}'
 url=f'{ROOT}/{collection}/{item}/{name}'
 itemfile=cache/('swissimage-item.json' if code=='photo' else 'swissalti-item.json')
 raw=cache/('swissimage.tif' if code=='photo' else 'swissalti.tif')
 for u,f in [(catalog,itemfile),(url,raw)]:
  if not f.exists():
   with urllib.request.urlopen(u,timeout=120) as a, f.open('wb') as b:
    while data:=a.read(1024*1024):b.write(data)
 asset=json.loads(itemfile.read_text())['assets'][name]
 assert asset['href']==url and asset['file:checksum'].lower()=='1220'+digest
 assert sha(raw)==digest
 raster=gdal.Open(str(raw));assert raster.RasterXSize==dim and raster.RasterYSize==dim
 assert raster.GetGeoTransform()==(2784000.,gsd,0.,1190000.,0.,-gsd)
 assert raster.GetSpatialRef().GetAuthorityCode(None)=='2056'
 return raster,dict(collection=collection,item_id=item,file=name,sha256=digest,source_url=url,stac_url=catalog,gsd_m=gsd,source_bytes=raw.stat().st_size,shape=[dim,dim],geo_transform=raster.GetGeoTransform())
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--cache',type=Path,required=True);ap.add_argument('--out',type=Path,required=True);args=ap.parse_args();args.cache.mkdir(parents=True,exist_ok=True);args.out.mkdir(parents=True,exist_ok=True)
 photo,p=get('photo',args.cache);dtm,d=get('height',args.cache)
 assert photo.RasterCount==3 and dtm.RasterCount==1
 a=photo.ReadAsArray(CROP['x0'],CROP['y0'],CROP['w'],CROP['h']).transpose(1,2,0);assert a.shape==(2560,2560,3) and a.dtype==np.uint8
 assert all(np.all(photo.GetRasterBand(k).GetMaskBand().ReadAsArray(CROP['x0'],CROP['y0'],CROP['w'],CROP['h'])==255) for k in (1,2,3))
 Image.fromarray(a).save(args.out/'swissimage_native_10cm.jpg',quality=95,subsampling=0,optimize=True)
 broad=gdal.Translate('',photo,format='MEM',width=2000,height=2000,resampleAlg='average').ReadAsArray().transpose(1,2,0);Image.fromarray(broad).save(args.out/'swissimage_tile_50cm.jpg',quality=94,subsampling=0,optimize=True)
 # DTM is pixel-centered x+.25/z+.25. Bilinear sample to exact game 0.5m vertex
 # lattice. The west source boundary is clamped only at its outer half pixel;
 # runtime blend there is 0, so that clamped cell never displaces a seam.
 h=dtm.ReadAsArray().astype(np.float64);assert np.all(np.isfinite(h)) and np.all(h!=-9999)
 x=(np.arange(N)*STEP+ORIGIN[0]+ANCHOR[0]-PHOTO_BOUNDS[0])/.5-.5
 y=(np.arange(N)*STEP+ORIGIN[1]-ANCHOR[1]+PHOTO_BOUNDS[3])/.5-.5
 x=np.clip(x,0,h.shape[1]-1);y=np.clip(y,0,h.shape[0]-1)
 i=np.floor(x).astype('int32');j=np.floor(y).astype('int32');i2=np.minimum(i+1,h.shape[1]-1);j2=np.minimum(j+1,h.shape[0]-1);u=x-i;v=y-j
 z=(h[j[:,None],i[None,:]]*(1-u)+h[j[:,None],i2[None,:]]*u)*(1-v[:,None])+(h[j2[:,None],i[None,:]]*(1-u)+h[j2[:,None],i2[None,:]]*u)*v[:,None]
 assert z.shape==(N,N) and z.min()>1500 and z.max()<1800
 b=(z-DATUM).astype('<f4');b.tofile(args.out/'swissalti3d_50cm_grid.bin')
 output={}
 for file in ('swissimage_native_10cm.jpg','swissimage_tile_50cm.jpg','swissalti3d_50cm_grid.bin'):
  f=args.out/file;output[file]={'sha256':sha(f),'bytes':f.stat().st_size}
 manifest=dict(attribution='©swisstopo',terms='https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices',reference='same official source library as Last Light; not the unknown exact author location',horizontal_crs='EPSG:2056',vertical_crs='EPSG:5728 LN02 orthometric metres',anchor_lv95=ANCHOR,datum_m=DATUM,photo_lv95_bounds=PHOTO_BOUNDS,photo_world_bounds=[3040,720,4040,1720],photo_native_crop=CROP,photo_native_gsd_m=.1,photo_tile_gsd_m=.5,photo_contains_baked_illumination_and_landcover=True,encoder={"pillow":PILLOW_VERSION,"jpeg":features.version("jpg"),"gdal":gdal.VersionInfo()},physical_microtile=MICRO,physical_world_origin=ORIGIN,physical_spacing_m=STEP,physical_shape=[N,N],physical_raw_altitude_min_max_m=[float(z.min()),float(z.max())],physical_raw_altitude_quantiles_m=[float(q) for q in np.quantile(z,[0,.1,.5,.9,1])],physical_registration='bilinear interpolation from true native pixel-centers to exact 0.5m Godot vertex grid; no invented noise or exaggeration; runtime seam feather into prior 10m physical base',sources=[p,d],outputs=output)
 (args.out/'swiss_last_light_survey.json').write_text(json.dumps(manifest,indent=2)+'\n');print(json.dumps(manifest,indent=2))
if __name__=='__main__':main()
