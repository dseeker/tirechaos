#!/usr/bin/env python3
"""Actual public Copernicus Sentinel-2 L2A source crop for exact Everest
game geographic domain. No full COG download. Hard 39 MB transferred source
range cap; exact HTTP 206 / original source offsets / ETag / bytes SHA.
Only basic local GDAL native source window reads, no game import/render.
"""
from pathlib import Path
import urllib.request, json, struct, hashlib, math, sys
import numpy as np
from osgeo import gdal
from pyproj import Transformer
R=Path(sys.argv[1] if len(sys.argv)>1 else 'research/everest-sentinel-geographic-source-20251117')
R.mkdir(exist_ok=True)
SRC='S2B_T45RVL_20251117T045240_L2A';BASE='https://earth-search.aws.element84.com/v1/collections/sentinel-2-c1-l2a/items/'
META=BASE+SRC
rawmeta=urllib.request.urlopen(META,timeout=20).read()
meta=json.loads(rawmeta);assert meta['id']==SRC and meta['properties']['proj:epsg']==32645
(R/'source-item-exact.json').write_bytes(rawmeta)
dempath=Path(sys.argv[2] if len(sys.argv)>2 else 'godot/assets/elevation/everest/everest_manifest.json');dem=json.loads(dempath.read_text())
assert dem['derived_resource_sha256']=='84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2'
lat0,lon0=dem['center_lat_lon'];mx,mz=dem['meters_per_degree_lon_lat'];x0,z0=dem['origin_m'];wx,wz=dem['extent_m']
gx,gz=np.meshgrid(np.linspace(x0,x0+wx,769),np.linspace(z0,z0+wz,769));lon=lon0+gx/mx;lat=lat0-gz/mz
T=Transformer.from_crs(4326,32645,always_xy=True);X,Y=T.transform(lon,lat)
world_bounds=[float(X.min()),float(Y.min()),float(X.max()),float(Y.max())];assert 488000<world_bounds[0]<489000 and 3090100<world_bounds[1]<3090200 and 496000<world_bounds[2]<497000 and 3097700<world_bounds[3]<3097900
gdal.UseExceptions()
LIMIT=39_000_000;total=0;records=[];arrays={}
BANDS=('scl','green','swir16','nir','red','blue','snow')
def sha(b):return hashlib.sha256(b).hexdigest()
for band in BANDS:
 a=meta['assets'][band];u=a['href'];size=a['file:size'];assert u.startswith('https://e84-earth-search-sentinel-data.s3.us-west-2.amazonaws.com/')
 t=a['proj:transform'];H,W=a['proj:shape']; assert t[1]==0 and t[3]==0 and t[0]==-t[4] and t[0] in (10,20)
 pix=t[0]; px=(X-t[2])/pix-.5; py=(t[5]-Y)/pix-.5
 assert px.min()>3 and py.min()>3 and px.max()<W-4 and py.max()<H-4,band
 ax=max(0,int(np.floor(px.min()))-2);bx=min(W,int(np.ceil(px.max()))+3)
 ay=max(0,int(np.floor(py.min()))-2);by=min(H,int(np.ceil(py.max()))+3); win=[ax,ay,bx-ax,by-ay]
 path=R/(band+'.partial-source-sparse-cog.tif'); file=path.open('wb+'); file.truncate(size)
 ranges=[];cached=[];etag=None
 def fetch(start,end):
  global total
  nonlocal_dummy=None
  start=int(start);end=int(end);assert 0<=start<=end<size
  n=end-start+1
  assert n<=LIMIT-total,("hard source byte cap",band,n,total)
  h={'Range':f'bytes={start}-{end}','User-Agent':'Tire-Chaos public source crop research'}
  if ranges:h['If-Match']=ranges[0]['etag']
  req=urllib.request.Request(u,headers=h)
  with urllib.request.urlopen(req,timeout=30) as resp:
   assert resp.status==206,(band,resp.status,resp.headers)
   assert resp.headers.get('Content-Range')==f'bytes {start}-{end}/{size}',(band,resp.headers.get('Content-Range'))
   assert int(resp.headers.get('Content-Length',-1))==n
   et=resp.headers.get('ETag');assert et and (not ranges or et==ranges[0]['etag'])
   b=resp.read(n+1);assert len(b)==n
  total+=n;file.seek(start);file.write(b);file.flush();cached.append((start,end));ranges.append({'start':start,'end_inclusive':end,'bytes':n,'sha256':sha(b),'etag':et})
  return b
 def read(start,n):
  start=int(start);n=int(n)
  assert n>0 and n<=2_000_000
  if not any(a<=start and start+n-1<=b for a,b in cached):return fetch(start,start+n-1)
  file.seek(start);b=file.read(n);assert len(b)==n;return b
 h=fetch(0,min(size-1,131071));order=h[:2];assert order in (b'II',b'MM');endian='<' if order==b'II' else '>'
 ver=struct.unpack_from(endian+'H',h,2)[0];assert ver in (42,43)
 if ver==42:off=struct.unpack_from(endian+'I',h,4)[0];num=struct.unpack(endian+'H',read(off,2))[0];start=off+2;esize=12;inline=4
 else:
  assert struct.unpack_from(endian+'H',h,4)[0]==8;off=struct.unpack_from(endian+'Q',h,8)[0];num=struct.unpack(endian+'Q',read(off,8))[0];start=off+8;esize=20;inline=8
 assert 0<num<200
 it=read(start,num*esize);tags={}
 types={1:(1,'B'),3:(2,'H'),4:(4,'I'),16:(8,'Q'),17:(8,'q'),18:(8,'Q')}
 for i in range(num):
  chunk=it[i*esize:(i+1)*esize];tag,typ=struct.unpack_from(endian+'HH',chunk,0)
  count=struct.unpack_from(endian+('I' if ver==42 else 'Q'),chunk,4)[0];val=chunk[-inline:]
  if tag not in (256,257,258,259,277,284,322,323,324,325):continue
  assert typ in types,(band,tag,typ)
  length,fmt=types[typ];count=int(count);nbytes=count*length
  if nbytes<=inline:data=val[:nbytes]
  else:
   ptr=struct.unpack(endian+('I' if ver==42 else 'Q'),val)[0];data=read(ptr,nbytes)
  tags[tag]=struct.unpack(endian+str(count)+fmt,data)
 assert int(tags[256][0])==W and int(tags[257][0])==H,(band,tags.get(256),tags.get(257),W,H)
 assert int(tags[277][0])==1
 tw,th=int(tags[322][0]),int(tags[323][0]);offv=tags[324];cntv=tags[325];cols=math.ceil(W/tw);rows=math.ceil(H/th);assert len(offv)==len(cntv)==cols*rows
 blocks=[]
 for iy in range(ay//th,(by-1)//th+1):
  for ix in range(ax//tw,(bx-1)//tw+1):
   idx=iy*cols+ix;o=int(offv[idx]);n=int(cntv[idx]);assert o>0 and n>0
   # TIFF compressed payload, with up to 8 actual source adjacent bytes
   # for GDAL COG block leader/trailer read; no unrelated whole tile.
   start=max(0,o-8);end=min(size-1,o+n+7);b=read(start,end-start+1);payload=b[o-start:o-start+n];assert len(payload)==n
   blocks.append({'tile_col':ix,'tile_row':iy,'original_data_offset':o,'original_compressed_count':n,'original_compressed_payload_sha256':sha(payload),'preserved_range_start':start,'preserved_range_end_inclusive':end})
 file.close()
 ds=gdal.Open(str(path));assert ds.RasterXSize==W and ds.RasterYSize==H and ds.RasterCount==1
 assert tuple(ds.GetGeoTransform())==(float(t[2]),float(t[0]),0.0,float(t[5]),0.0,float(t[4]))
 gd=ds.GetRasterBand(1);assert gd.GetBlockSize()==[tw,th]
 ar=gd.ReadAsArray(*win);assert ar.shape==(win[3],win[2]);ar=np.ascontiguousarray(ar)
 assert ar.dtype==np.dtype('uint8' if band in ('scl','snow') else 'uint16') and np.count_nonzero(ar)>0,band
 ds=None; dest=R/(band+'-exact-native-window.npy');np.save(dest,ar,allow_pickle=False)
 record={'band':band,'source_asset_url':u,'official_full_object_size':size,'source_full_object_hash_verified':False,'original_Etag':ranges[0]['etag'],'original_projection':'EPSG:32645','source_affine':t,'source_native_shape':[H,W],'source_window_xywh':win,'source_pixel_spacing_m':pix,'original_storage_tile_width_height':[tw,th],'original_requested_tiles':blocks,'exact_206_ranges':ranges,'exact_total_range_bytes':sum(q['bytes'] for q in ranges),'native_window_dtype':str(ar.dtype),'native_window_sha256_bytes':sha(ar.tobytes()),'native_window_file_sha256':sha(dest.read_bytes()),'source_STAC_raster_bands':a['raster:bands'],'source_valid_nonzero_fraction':float(np.count_nonzero(ar)/ar.size)}
 records.append(record);arrays[band]=(ar,px-ax,py-ay);print('ACTUAL_SOURCE_BAND',band,win,'tiles',len(blocks),'bytes',record['exact_total_range_bytes'],'cumulative',total,'range_count',len(ranges),flush=True)
 if band=='scl':
  G=ar[np.rint(py-ay).astype(int),np.rint(px-ax).astype(int)];vals,counts=np.unique(G,return_counts=True); hist={int(k):int(v) for k,v in zip(vals,counts)};print('ACTUAL_LOCAL_REGION_SCL',hist,flush=True)
  unknown_cloud=sum(hist.get(k,0) for k in (0,1,8,9,10));assert unknown_cloud/G.size<.02 and hist.get(0,0)==0,("local cloud/no data",hist)
 (R/'SOURCE-RANGE-PROGRESS.json').write_text(json.dumps({'actual_source_item':SRC,'exact_read_only_source_ranges_total':total,'hard_cap':LIMIT,'asset_records':records},indent=2)+'\n')
# Save exact world domain bilinear sample source arrays, and nearest native
# classification at actual co-registered game post centers. No interpolated
# new topographic heights or source cloud filling.
def bilinear(k):
 ar,u,v=arrays[k];ix=np.floor(u).astype(int);iy=np.floor(v).astype(int);fx=u-ix;fy=v-iy
 assert ix.min()>=0 and iy.min()>=0 and ix.max()+1<ar.shape[1] and iy.max()+1<ar.shape[0]
 val=(ar[iy,ix]*(1-fx)+ar[iy,ix+1]*fx)*(1-fy)+(ar[iy+1,ix]*(1-fx)+ar[iy+1,ix+1]*fx)*fy
 return val*.0001-.1
def nearest(k):
 ar,u,v=arrays[k];return ar[np.rint(v).astype(int),np.rint(u).astype(int)]
rgb=np.stack([bilinear(k) for k in ('red','green','blue')],axis=-1);nir=bilinear('nir');green=rgb[:,:,1];swir=bilinear('swir16');scl=nearest('scl');snw=nearest('snow')
den=green+swir; ndsi=np.divide(green-swir,den,out=np.zeros_like(green),where=den>1e-5)
valid_snow=(scl==11)&(ndsi>=.4)&(green>.1)&(nir>.11)
bare=(scl==5)&(ndsi<.30)&(green>.05)&(nir>.08)
other=np.isin(scl,[4,6])
unknown=~(valid_snow|bare|other);assert not np.any(valid_snow&bare)
raw=np.savez_compressed(R/'ACTUAL-EVEREST-WORLD-SOURCE-SAMPLES.npz',source_world_x=gx.astype('<f8'),source_world_z=gz.astype('<f8'),source_lon=lon.astype('<f8'),source_lat=lat.astype('<f8'),utm_east=X.astype('<f8'),utm_north=Y.astype('<f8'),source_BOA_RGB=rgb.astype('<f4'),source_BOA_NIR=nir.astype('<f4'),source_BOA_SWIR16=swir.astype('<f4'),NDSI=ndsi.astype('<f4'),SCL=scl,source_snow_probability=snw,source_confirm_snow_ice=valid_snow,source_confirm_nonvegetated_bare_ground=bare,source_other_landcover=other,source_unknown_mask=unknown)
from PIL import Image
# Fixed sRGB display encoding of clipped BOA color, for source comparison
# only; not calibrated intrinsic reflectance or gameplay material.
rgb0=np.clip(rgb,0,1);srgb=np.where(rgb0<=.0031308,12.92*rgb0,1.055*rgb0**(1/2.4)-.055);photo8=np.round(srgb*255).astype(np.uint8)
Image.fromarray(photo8).save(R/'actual-sentinel-BOA-rgb-display-not-albedo.png')
mask=np.stack((valid_snow,bare,other,unknown),axis=2).astype(np.uint8)*255
Image.fromarray(mask).save(R/'actual-sentinel-snow-bare-other-unknown-mask.png')
actual_manifest={'scope':'actual regional Sentinel-2 L2A spectral/scene-class crop only; not measured intrinsic albedo, source date distinct from DEM, no geometry/collision/map modifications','source_item_id':SRC,'source_item_url':META,'source_item_exact_sha256':sha(rawmeta),'source_Copernicus_notice':'Contains modified Copernicus Sentinel data (2025).','source_license':'https://ewds.climate.copernicus.eu/licences/ec-sentinel','source_product':meta['properties']['s2:product_uri'],'source_timestamp':meta['properties']['datetime'],'source_sun_azimuth_deg':meta['properties']['view:sun_azimuth'],'source_sun_elevation_deg':meta['properties']['view:sun_elevation'],'official_asset_registry':'https://registry.opendata.aws/sentinel-2-l2a-cogs/','game_DEM_sha256':dem['derived_resource_sha256'],'game_geographic_manifest_sha256':sha(dempath.read_bytes()),'game_domain_xz_origin_m':[x0,z0],'game_domain_extent_m':[wx,wz],'actual_sample_size':[769,769],'world_grid_pitch_m':10,'source_class_actual_resolution_m':20,'source_projection':'WGS84 to EPSG:32645 via pyproj; same existing game local tangent conversion','actual_world_projected_bounds':world_bounds,'exact_raw_http_range_bytes_total':total,'hard_transfer_cap':LIMIT,'full_source_tiles_never_downloaded':True,'actual_local_SCL_histogram':{str(int(k)):int(v) for k,v in zip(*np.unique(scl,return_counts=True))},'actual_snow_ice_confirmation_fraction':float(valid_snow.mean()),'actual_bare_ground_confirmation_fraction':float(bare.mean()),'actual_other_landcover_fraction':float(other.mean()),'actual_unknown_fraction':float(unknown.mean()),'actual_class_rule':'known snow/ice only class11,NDSI>=.4,green>.1,NIR>.11; bare/nonvegetated only class5,NDSI<.30,green>.05,NIR>.08; other4/6; all else unknown. Robust classification proxy not measured lithology. No unknown filled.','raw_source_band_ranges_and_windows':records,'derived_file_sha256':{f.name:sha(f.read_bytes()) for f in [R/'ACTUAL-EVEREST-WORLD-SOURCE-SAMPLES.npz',R/'actual-sentinel-BOA-rgb-display-not-albedo.png',R/'actual-sentinel-snow-bare-other-unknown-mask.png']}}
assert total<LIMIT and abs(valid_snow.mean()+bare.mean()+other.mean()+unknown.mean()-1)<1e-12
(R/'SOURCE-MANIFEST.json').write_text(json.dumps(actual_manifest,indent=2)+'\n')
print(json.dumps({k:v for k,v in actual_manifest.items() if k not in ('raw_source_band_ranges_and_windows',)},indent=2),flush=True)

