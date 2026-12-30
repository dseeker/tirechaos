#!/usr/bin/env python3
"""Rollback recovery of bounded exact Swiss source. Read-only game source."""
import concurrent.futures,ctypes,ctypes.util,hashlib,json,pathlib,struct,sys,time,urllib.request,urllib.parse,zlib
from osgeo import gdal
import numpy as np
gdal.UseExceptions()
ROOT=pathlib.Path(sys.argv[1]); CACHE=pathlib.Path(sys.argv[2]);full='--all' in sys.argv
TILES=CACHE/'tiles';DEST=CACHE/'missing-detail'
TILES.mkdir(parents=True,exist_ok=True);DEST.mkdir(exist_ok=True)
source_path=ROOT/'swissalti3d_2023_sources.json'
manifest=json.loads((ROOT/'swiss_manifest.json').read_text())
pilot=json.loads((ROOT/'detail/manifest.json').read_text())
source=json.loads(source_path.read_text())
assert len(source)==144 and hashlib.sha256(source_path.read_bytes()).hexdigest()==manifest['source_tile_manifest_sha256']=='047b07dcf11e3d859cc2843fbbfc9f0e69b4ea0aecbc72a8796c4572e008cdb8'
assert pilot['source_manifest_sha256']==manifest['source_tile_manifest_sha256'] and pilot['base_10m_raw_sha256']==manifest['raw_post_sha256']
expected_total=manifest['downloaded_source_bytes'];assert expected_total==162769384
pilot_entries={tuple(q['key']):q for q in pilot['chunks']};assert len(pilot_entries)==42
def digest(b):return hashlib.sha256(b).hexdigest()
def pilot_snapshot():
 rows={}
 for k,q in pilot_entries.items():
  p=ROOT/'detail'/q['file'];b=p.read_bytes()
  assert len(b)==q['packed_bytes'] and digest(b)==q['packed_sha256'] and digest(zlib.decompress(b))==q['raw_sha256']
  rows[q['file']]=digest(b)
 rows['manifest.json']=digest((ROOT/'detail/manifest.json').read_bytes())
 return rows
before=pilot_snapshot()
# Exact existing Godot resource; decode standard RSCC ZSTD blocks and witness
# byte-for-byte original raw10m source SHA before any residual computation.
b=(ROOT/'swiss_dem_10m.res').read_bytes()
assert digest(b)==manifest['godot_resource_sha256'] and b[:4]==b'RSCC' and b[-4:]==b'RSCC'
mode,block,n=struct.unpack_from('<III',b,4);nc=(n//block)+1
assert (mode,block,n,nc)==(2,4096,4202923,1027)
sizes=struct.unpack_from('<'+'I'*nc,b,16)
assert sum(sizes)+16+4*nc+4==len(b)
lib=ctypes.CDLL(ctypes.util.find_library('zstd')); f=lib.ZSTD_decompress
f.argtypes=[ctypes.c_void_p,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t];f.restype=ctypes.c_size_t
off=16+4*nc;out=bytearray()
for s in sizes:
 src=b[off:off+s];dst=ctypes.create_string_buffer(block);m=f(dst,block,src,len(src));assert m<=block
 out.extend(dst.raw[:m]);off+=s
assert len(out)==n and out[-4:]==b'RSRC'
raw=bytes(out[419:419+1025*1025*4]);assert digest(raw)==manifest['raw_post_sha256']=='25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b'
base=np.frombuffer(raw,dtype='<f4').reshape(1025,1025)
(CACHE/'swiss_10m_posts.f32').write_bytes(raw)
keys=[(x,z) for z in range(16) for x in range(16)] if full else [(14,z) for z in range(11,16)]+[(15,z) for z in range(16)]
needed=set()
for x,z in keys:
 e=2776000+x*640;n=1196000-z*640
 for a in range((e-2)//1000,(e+642)//1000+1):
  for b in range((n-642)//1000,(n+2)//1000+1):needed.add((a,b))
selected=[t for t in source if tuple(t['tile']) in needed]
assert len(selected)==(144 if full else 28)
def fetch(t):
 assert t['year']==2023 and t['gsd']==2.0 and t['proj_epsg']==2056
 want=t['stac_multihash'].lower();assert want.startswith('1220') and len(want)==68
 u=urllib.parse.urlparse(t['url']);assert u.scheme=='https' and u.hostname=='data.geo.admin.ch' and not u.query and not u.fragment
 p=TILES/(t['item_id']+'.tif')
 if p.exists():
  b=p.read_bytes();assert digest(b)==want[4:]
  status='verified_existing_same_source'
 else:
  req=urllib.request.Request(t['url'],headers={'User-Agent':'Tire Chaos Swiss terrain survey derivative (swisstopo attribution)'})
  with urllib.request.urlopen(req,timeout=35) as f:
   assert f.status==200 and urllib.parse.urlparse(f.geturl()).hostname=='data.geo.admin.ch'
   length=f.headers.get('Content-Length')
   if length is not None:assert 0<int(length)<=3*1024*1024
   b=f.read(3*1024*1024+1)
   assert 0<len(b)<=3*1024*1024 and (length is None or len(b)==int(length))
   assert digest(b)==want[4:],(t['item_id'],digest(b),want[4:])
  p.write_bytes(b);status='downloaded_verified'
  time.sleep(.15)
 ds=gdal.Open(str(p));gt=ds.GetGeoTransform()
 assert ds.RasterXSize==500 and ds.RasterYSize==500 and gt[1]==2 and gt[5]==-2
 assert abs(gt[0]-t['tile'][0]*1000)<2 and abs(gt[3]-(t['tile'][1]+1)*1000)<2
 ref=ds.GetSpatialRef();assert ref is not None
 return {'tile':t['tile'],'item_id':t['item_id'],'url':t['url'],'bytes':len(b),'sha256':digest(b),'geotransform':list(gt),'authority':ref.GetAuthorityName(None),'authority_code':ref.GetAuthorityCode(None),'status':status}
inventory=[];total=0
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as ex:
 for start in range(0,len(selected),2):
  rows=list(ex.map(fetch,selected[start:start+2]));inventory.extend(rows);total+=sum(q['bytes'] for q in rows);assert total<=expected_total
  print('VERIFIED OFFICIAL SOURCE',len(inventory),'/',len(selected),total,'/',expected_total,flush=True)
assert len(inventory)==len(selected)
if full:assert total==expected_total
(CACHE/('acquisition.json' if full else 'acquisition-missing21.json')).write_text(json.dumps({'source':'Federal Office of Topography swisstopo / ©swisstopo','license':'https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices','dataset':'SwissALTI3D 2023 official native2m COG tiles (not sample data)','exact_source_manifest_sha256':manifest['source_tile_manifest_sha256'],'verified_source_count':len(inventory),'verified_source_bytes':total,'files':inventory},indent=2)+'\n')
inputs=[str(TILES/(t['item_id']+'.tif')) for t in selected]
vrt=gdal.BuildVRT(str(CACHE/'national-vrt.vrt'),inputs);assert vrt is not None
if full:
 tif=gdal.Warp(str(CACHE/'swiss_10m_posts.tif'),vrt,format='GTiff',outputBounds=[2775995,1185755,2786245,1196005],xRes=10,yRes=10,resampleAlg=gdal.GRA_Bilinear,dstSRS='EPSG:2056',outputType=gdal.GDT_Float32,creationOptions=['COMPRESS=DEFLATE'])
 base_reconstructed=tif.ReadAsArray().astype('<f4');assert base_reconstructed.shape==(1025,1025) and np.isfinite(base_reconstructed).all() and np.min(base_reconstructed)>500
 assert tif.GetGeoTransform()==(2775995.,10.,0.,1196005.,0.,-10.) and base_reconstructed.tobytes()==raw
print('EXACT ORIGINAL BASE VERIFIED',digest(raw),flush=True)
rows=[];borders={};packed_total=0;additional_total=0;raw_total=0;max_residual=0.;pilot_delta=[]
for x,z in keys:
 e=2776000+x*640;n=1196000-z*640
 raster=gdal.Warp('',vrt,format='MEM',outputBounds=[e-1,n-641,e+641,n+1],xRes=2,yRes=2,resampleAlg=gdal.GRA_Bilinear,dstSRS='EPSG:2056',outputType=gdal.GDT_Float32,dstNodata=-9999)
 actual=raster.ReadAsArray().astype('<f4')
 assert actual.shape==(321,321) and (actual>500).all() and np.isfinite(actual).all() and raster.GetGeoTransform()==(e-1,2.,0.,n+1,0.,-2.)
 gx=x*320+np.arange(321);gz=z*320+np.arange(321);ix=np.minimum(gx//5,1023);iz=np.minimum(gz//5,1023);u=(gx-ix*5)[None,:]/5.;v=(gz-iz*5)[:,None]/5.
 a=base[iz[:,None],ix[None,:]];b=base[iz[:,None],ix[None,:]+1];c=base[iz[:,None]+1,ix[None,:]];d=base[iz[:,None]+1,ix[None,:]+1]
 interp=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
 residual=np.rint((actual-interp)*100.);assert residual.min()>=-32768 and residual.max()<=32767
 error=float(np.max(np.abs(interp+residual/100.-actual)));assert error<=.00501
 rr=residual.astype('<i2');data=rr.tobytes();packed=zlib.compress(data,9);name=f'detail_{x:02}_{z:02}.bin'
 borders[(x,z)]=[rr[0,:].copy(),rr[-1,:].copy(),rr[:,0].copy(),rr[:,-1].copy()]
 key=(x,z);old=pilot_entries.get(key)
 if old is not None:
  assert digest(data)==old['raw_sha256']
  if digest(packed)!=old['packed_sha256']:pilot_delta.append([x,z,digest(packed),old['packed_sha256']])
  packed_sha=old['packed_sha256'];packed_len=old['packed_bytes'];location='original_pilot'
 else:
  assert additional_total+len(packed)<=45*1024*1024
  dst=DEST/name
  if dst.exists():assert dst.read_bytes()==packed
  else:dst.write_bytes(packed)
  packed_sha=digest(packed);packed_len=len(packed);location='optional_complete';additional_total+=packed_len
 packed_total+=packed_len;raw_total+=len(data);max_residual=max(max_residual,float(np.abs(residual).max()/100.))
 rows.append({'key':[x,z],'file':name,'location':location,'packed_sha256':packed_sha,'raw_sha256':digest(data),'packed_bytes':packed_len,'source_min_max_m':[float(actual.min()),float(actual.max())],'residual_min_max_cm':[int(residual.min()),int(residual.max())],'residual_rms_m':float(np.sqrt(np.mean((residual/100.)**2))),'residual_abs_p95_m':float(np.percentile(np.abs(residual)/100.,95)),'quantization_max_error_m':error})
 if len(rows)%16==0:print('DERIVED',len(rows),'/',len(keys),additional_total,'optional bytes',flush=True)
assert before==pilot_snapshot()
if not full:
 (CACHE/'missing21-derivation.json').write_text(json.dumps(rows,indent=2)+'\n')
 print('MISSING21 VERIFIED',len(rows),additional_total,flush=True);sys.exit(0)
seam_rows=[]
for z in range(16):
 for x in range(16):
  q=borders[x,z]
  if x<15:
   r=borders[x+1,z];assert np.array_equal(q[3],r[2])
   seam_rows.append({'a':[x,z],'b':[x+1,z],'edge':'east-west','samples':321,'raw_edge_sha256':digest(q[3].tobytes())})
  if z<15:
   r=borders[x,z+1];assert np.array_equal(q[1],r[0])
   seam_rows.append({'a':[x,z],'b':[x,z+1],'edge':'south-north','samples':321,'raw_edge_sha256':digest(q[1].tobytes())})
assert len(seam_rows)==480 and len(rows)==256 and sum(q['location']=='optional_complete' for q in rows)==214
report={'source':'Federal Office of Topography swisstopo / ©swisstopo','license':'https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices','source_dataset':'SwissALTI3D 2023 official 2m source COG, not sample data','source_manifest_sha256':manifest['source_tile_manifest_sha256'],'original_10m_raw_sha256':digest(raw),'source_tile_count':144,'actual_total_source_bytes':total,'source_post_registration':'exact source 2m post centers; original 10m triangulated interpolation; int16 centimeter residual','source_horizontal':'EPSG:2056 LV95','source_vertical':'EPSG:5728 LN02','world_origin_xz':[-4960,-5280],'tile_extent_m':640,'source_post_spacing_m':2,'tile_posts':[321,321],'gdal_version':gdal.VersionInfo(),'numpy_version':np.__version__,'zlib_version':zlib.ZLIB_RUNTIME_VERSION,'coverage_chunks':256,'original_pilot_chunks':42,'optional_new_chunks':214,'original_pilot_source_bytes_unchanged':True,'pilot_current_compression_encoding_differences_not_applied':pilot_delta,'actual_original_pilot_packed_bytes':pilot['packed_bytes'],'actual_optional_new_packed_bytes':additional_total,'actual_full_packed_bytes':packed_total,'actual_full_residual_raw_bytes':raw_total,'actual_max_abs_residual_m':max_residual,'actual_source_seam_pairs':len(seam_rows),'actual_source_seam_samples_each':321,'actual_max_source_seam_residual_difference_cm':0,'chunks':rows}
(CACHE/'full-derived-manifest.json').write_text(json.dumps(report,indent=2)+'\n')
(CACHE/'exact-source-seam-witness.json').write_text(json.dumps(seam_rows,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items() if k!='chunks'},indent=2),flush=True)
