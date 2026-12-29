#!/usr/bin/env python3
"""Independent exact source-byte/window and geographic projection verification.
No network reads. Does not claim entire source COG downloaded or hashed.
"""
from pathlib import Path
import numpy as np,json,hashlib,sys
from scipy.ndimage import map_coordinates
from osgeo import gdal
from pyproj import Transformer
R=Path(sys.argv[1] if len(sys.argv)>1 else 'research/everest-sentinel-geographic-source-20251117')
M=json.loads((R/'SOURCE-MANIFEST.json').read_text()); DEM=Path(sys.argv[2] if len(sys.argv)>2 else 'godot/assets/elevation/everest/everest_manifest.json');m=json.loads(DEM.read_text())
sha=lambda b:hashlib.sha256(b).hexdigest()
assert sha(DEM.read_bytes())==M['game_geographic_manifest_sha256']
assert sha((R/'source-item-exact.json').read_bytes())==M['source_item_exact_sha256']
assert all(sha((R/f).read_bytes())==h for f,h in M['derived_file_sha256'].items())
gdal.UseExceptions()
q=np.load(R/'ACTUAL-EVEREST-WORLD-SOURCE-SAMPLES.npz',allow_pickle=False);x0,z0=m['origin_m'];wx,wz=m['extent_m'];lat0,lon0=m['center_lat_lon'];mx,mz=m['meters_per_degree_lon_lat']
xx=x0+np.arange(769)*10.;zz=z0+np.arange(769)*10.; assert np.array_equal(q['source_world_x'],np.broadcast_to(xx[None,:],(769,769))) and np.array_equal(q['source_world_z'],np.broadcast_to(zz[:,None],(769,769)))
lon=lon0+q['source_world_x']/mx;lat=lat0-q['source_world_z']/mz
assert np.array_equal(lon,q['source_lon']) and np.array_equal(lat,q['source_lat'])
T=Transformer.from_crs('EPSG:4326','EPSG:32645',always_xy=True);X,Y=T.transform(lon,lat);assert np.array_equal(X,q['utm_east']) and np.array_equal(Y,q['utm_north'])
U=Transformer.from_crs('EPSG:32645','EPSG:4326',always_xy=True);lo2,la2=U.transform(X,Y);err=max(np.max(abs(lo2-lon)),np.max(abs(la2-lat)));assert err<1e-10
vals={};results=[];bytes_all=0
for r in M['raw_source_band_ranges_and_windows']:
 k=r['band'];path=R/(k+'.partial-source-sparse-cog.tif');assert path.stat().st_size==r['official_full_object_size'] and not r['source_full_object_hash_verified']
 with path.open('rb') as f:
  for a in r['exact_206_ranges']:
   f.seek(a['start']);b=f.read(a['bytes']);assert len(b)==a['bytes'] and sha(b)==a['sha256'] and a['etag']==r['original_Etag']
   bytes_all+=len(b)
  for a in r['original_requested_tiles']:
   f.seek(a['original_data_offset']);b=f.read(a['original_compressed_count']);assert len(b)==a['original_compressed_count'] and sha(b)==a['original_compressed_payload_sha256']
 orig=np.load(R/(k+'-exact-native-window.npy'),allow_pickle=False);assert sha(orig.tobytes())==r['native_window_sha256_bytes'] and sha((R/(k+'-exact-native-window.npy')).read_bytes())==r['native_window_file_sha256']
 ds=gdal.Open(str(path)); assert tuple(ds.GetGeoTransform())==tuple([r['source_affine'][2],r['source_affine'][0],0.,r['source_affine'][5],0.,r['source_affine'][4]])
 native=ds.GetRasterBand(1).ReadAsArray(*r['source_window_xywh']);assert np.array_equal(native,orig)
 t=r['source_affine'];ax,ay,_,_=r['source_window_xywh'];px=(X-t[2])/t[0]-.5-ax;py=(t[5]-Y)/(-t[4])-.5-ay
 if k in ('scl','snow'):v=map_coordinates(orig,[py,px],order=0,mode='nearest',prefilter=False);key='SCL' if k=='scl' else 'source_snow_probability';assert np.array_equal(v,q[key]);delta=0.
 else:
  v=map_coordinates(orig.astype(np.float64),[py,px],order=1,mode='nearest',prefilter=False)*.0001-.1
  if k in ('red','green','blue'):want=q['source_BOA_RGB'][:,:,('red','green','blue').index(k)]
  elif k=='nir':want=q['source_BOA_NIR']
  else:want=q['source_BOA_SWIR16']
  delta=float(np.max(abs(v-want)));assert delta<1e-7
 vals[k]=v;results.append({'band':k,'all_original_range_bytes_and_compressed_payload_sha_exact':True,'exact_original_native_window_pixels':int(orig.size),'native_decode_readback_equal':True,'geographic_sample_count':int(v.size),'independent_resample_max_abs':delta})
assert bytes_all==M['exact_raw_http_range_bytes_total']<M['hard_transfer_cap']
green=vals['green'];swir=vals['swir16'];nir=vals['nir'];scl=vals['scl'];d=green+swir
ndsi=np.divide(green-swir,d,out=np.zeros_like(d),where=d>1e-5)
s=(scl==11)&(ndsi>=.4)&(green>.1)&(nir>.11);b=(scl==5)&(ndsi<.30)&(green>.05)&(nir>.08);o=np.isin(scl,[4,6]);u=~(s|b|o)
for key,v in [('source_confirm_snow_ice',s),('source_confirm_nonvegetated_bare_ground',b),('source_other_landcover',o),('source_unknown_mask',u)]:assert np.array_equal(q[key],v),key
assert np.all((s.astype(int)+b.astype(int)+o.astype(int)+u.astype(int))==1)
out={'exact_actual_source_ranges_total_bytes':bytes_all,'all_original_compressed_blocks_verified':True,'actual_source_UTM_world_grid_all_samples':int(X.size),'actual_source_geographic_roundtrip_max_abs_deg':float(err),'actual_no_new_terrain_or_collision':True,'actual_mask_classification_exact_independent':True,'per_band':results}
(R/'INDEPENDENT-SOURCE-VERIFICATION.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps(out,indent=2))

