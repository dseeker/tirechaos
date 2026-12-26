#!/usr/bin/env python3
"""Original official 2m national SwissALTI3D tiles -> exact 10m source post grid.
The entire derivative is outside the game's physical Swiss survey rectangle.
Requires GDAL + NumPy (system python), no altered datum or elevation fitting.
"""
import json,urllib.request,hashlib,struct,concurrent.futures,sys,time
from pathlib import Path
import numpy as np
from osgeo import gdal
ROOT=Path(sys.argv[1] if len(sys.argv)>1 else '.').resolve()
ROOT.mkdir(parents=True,exist_ok=True);TILES=ROOT/'tiles';TILES.mkdir(exist_ok=True)
BASE='https://data.geo.admin.ch/api/stac/v1/collections/ch.swisstopo.swissalti3d/items/'
E0,N0=2780960,1190720
X0,Z0,X1,Z1=-3840,5280,1440,9280
STEP=10; W=(X1-X0)//STEP+1; H=(Z1-Z0)//STEP+1
YEARS=[2023,2022,2024] # Prefer surrounding game source vintage2023; document fallback exactly.
HEADERS={'User-Agent':'TireChaos-SwissALTI3D-Source-Provenance/1.0'}
def get(url):
 for n in range(3):
  try:return urllib.request.urlopen(urllib.request.Request(url,headers=HEADERS),timeout=45).read()
  except Exception:
   if n==2:raise
   time.sleep(1.5*(n+1))
def tile(p):
 e,n=p
 for year in YEARS:
  item=f'swissalti3d_{year}_{e}-{n}'
  try:d=json.loads(get(BASE+item))
  except urllib.error.HTTPError as ex:
   if ex.code==404:continue
   raise
  choices=[a for k,a in d['assets'].items() if '_2_2056_5728.tif' in k and k.endswith('.tif')]
  if not choices:continue
  a=choices[0];checksum=a['file:checksum'].lower();assert checksum.startswith('1220')
  path=TILES/(item+'.tif')
  if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest()!=checksum[4:]:
   raw=get(a['href']);assert hashlib.sha256(raw).hexdigest()==checksum[4:],item
   path.write_bytes(raw)
  ds=gdal.Open(str(path));assert ds is not None
  gt=ds.GetGeoTransform();assert gt[1]==2 and gt[5]==-2 and ds.RasterXSize==500 and ds.RasterYSize==500,(item,gt,ds.RasterXSize,ds.RasterYSize)
  info={'year':year,'tile':[e,n],'item_id':item,'url':a['href'],'stac_multihash':checksum,'sha256':checksum[4:],'bytes':path.stat().st_size,'geotransform':gt,'proj_wkt':ds.GetProjection()}
  print(item,path.stat().st_size,flush=True)
  return path,info
 raise RuntimeError(f'No original 2m EPSG2056/LN02 tile for {p}')
coords=[(e,n) for e in range((E0+X0)//1000,(E0+X1)//1000+1) for n in range((N0-Z1)//1000,(N0-Z0)//1000+1)]
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex: results=list(ex.map(tile,coords))
paths,records=zip(*results)
vrt=gdal.BuildVRT(str(ROOT/'davos_exterior.vrt'),[str(p) for p in paths]);assert vrt is not None
gt=vrt.GetGeoTransform();assert gt[1]==2 and gt[5]==-2
arr=vrt.ReadAsArray().astype(np.float64);nodata=vrt.GetRasterBand(1).GetNoDataValue()
xs=E0+np.arange(W)*STEP+X0;ns=N0-(np.arange(H)*STEP+Z0)
u=(xs-gt[0])/gt[1]-.5;v=(ns-gt[3])/gt[5]-.5
ix=np.floor(u).astype(int);iy=np.floor(v).astype(int);fx=u-ix;fy=v-iy
assert ix.min()>=0 and ix.max()+1<arr.shape[1] and iy.min()>=0 and iy.max()+1<arr.shape[0]
a=arr[iy[:,None],ix[None,:]];b=arr[iy[:,None],ix[None,:]+1];c=arr[iy[:,None]+1,ix[None,:]];d=arr[iy[:,None]+1,ix[None,:]+1]
assert all(np.isfinite(k).all() and (nodata is None or np.all(k!=nodata)) for k in [a,b,c,d])
h=(a*(1-fx)+b*fx)*(1-fy[:,None])+(c*(1-fx)+d*fx)*fy[:,None]
assert h.shape==(H,W) and h.min()>1000 and h.max()<3400
floats=(h-1000).astype('<f4')
raw=b'SWEX'+struct.pack('<IiiIII',1,X0,Z0,STEP,W,H)+floats.tobytes()
out=ROOT/'davos_exterior_10m.bin';out.write_bytes(raw)
meta={'source':'Federal Office of Topography swisstopo, swissALTI3D 2m DTM','source_product':'https://www.swisstopo.admin.ch/en/height-model-swissalti3d','terms':'https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices','credit':'© swisstopo','source_vertical_datum':'LN02 (EPSG:5728) from original source asset filename, no vertical transform','source_horizontal_crs':'CH1903+ LV95 EPSG:2056','anchor_lv95':[E0,N0],'world_post_origin':[X0,Z0],'world_post_end':[X1,Z1],'spacing_m':STEP,'dimensions':[W,H],'relative_altitude_datum_m':1000,'minimum_absolute_height_m':float(h.min()),'maximum_absolute_height_m':float(h.max()),'source_sampling':'bilinear interpolation native official 2m COG center posts at exact projected 10m world grid, no smoothing/vertical adjustment. Full source tiles verified by official STAC SHA256 multihash. Later rendering apron only transitions to existing ring at same boundary.','binary_header':'SWEX, uint32 version, int32 x0,z0, uint32 spacing,width,height then little-endian float32 height_minus_1000 rows from north to south','derivative_bytes':len(raw),'derivative_sha256':hashlib.sha256(raw).hexdigest(),'tile_count':len(records),'source_tiles':list(records)}
(ROOT/'davos_exterior_10m.json').write_text(json.dumps(meta,indent=2)+'\n')
print('COMPLETE',W,H,len(records),float(h.min()),float(h.max()),len(raw),meta['derivative_sha256'],flush=True)
