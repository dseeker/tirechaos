#!/usr/bin/env python3
"""Build a contiguous, auditable 1.12 km survey region, not a runtime downloader.
Only the four pinned official LV95 source tile pairs required by the 49
specific microtiles are downloaded. Art/physics remain independent; photo
pack is exact original native pixel areas and never fake-upsampled.
"""
from pathlib import Path
import argparse,hashlib,json,math,zipfile
import numpy as np
from PIL import Image
from prepare_swiss_source_coverage import rect_for_micro,deps
from build_swiss_source_neighborhood import source_file,read_dtm_patch,read_photo_patch
CATALOG_SHA="7202939827508211bd3bfc5b89b091a091e559706471c4c89ea359f7a2b4c96d"
INDEX_SHA="ba37785ba59d5db39cde89872cd77176e9aabf351280589e58d6e8c49a36b8f8"
ANCHOR=(2780960,1190720);SIZE=160;N=321
REGION_X=range(52,59);REGION_Z=range(35,42)
OLD={"55,38":("4792d767ad74ba9f7d6aee3da67c80ca3527b33466557617dbca8298a1965f6a","0dbf4d65572d99846b8f38b4b3ea16fac4a1c22e1b66a2963ea6cc4953c1719e"),"56,38":("4a76e9d92e21423905602c598fb080f5eac5994aa4761a48a8a6f15b0db00849","2cc490b6622f980e089c56cfa79470138c9fbf9a8870b439b8084100230a6d7a"),"57,38":("954ef06b9f80b9b335335f327706a3a47f658d33974523c3e37cdc20763041ee","062b7e27effdc663a44f7d5459af481b32faf0f61747830d809b8c3946c52edf")}
def sha(b):return hashlib.sha256(b).hexdigest()
def file_sha(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  while b:=f.read(1024*1024):h.update(b)
 return h.hexdigest()
def save_json(p,v):p.write_text(json.dumps(v,sort_keys=True,indent=2)+'\n')
def make_zip(path,files):
 with zipfile.ZipFile(path,'w',allowZip64=True) as z:
  for f in sorted(files,key=lambda x:x.name):
   info=zipfile.ZipInfo(f.name,(2020,1,1,0,0,0));info.external_attr=0o100644<<16
   # Use original PNG bytes, and exact lossless deflate for raw DTM and JSON.
   z.writestr(info,f.read_bytes(),compress_type=zipfile.ZIP_STORED if f.suffix=='.png' else zipfile.ZIP_DEFLATED,compresslevel=9)
 return {"file":path.name,"bytes":path.stat().st_size,"sha256":file_sha(path)}
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--catalog',type=Path,required=True);ap.add_argument('--index',type=Path,required=True);ap.add_argument('--cache',type=Path,required=True);ap.add_argument('--out',type=Path,required=True);a=ap.parse_args()
 assert file_sha(a.catalog)==CATALOG_SHA and file_sha(a.index)==INDEX_SHA
 a.cache.mkdir(parents=True,exist_ok=True);a.out.mkdir(parents=True,exist_ok=True)
 files=a.out/'tiles';files.mkdir(exist_ok=True)
 manifest=json.loads(a.catalog.read_text());full_index=json.loads(a.index.read_text())
 keys=[(x,z) for z in REGION_Z for x in REGION_X]
 dtm_rows=manifest['dtm_tiles'];photo_rows=manifest['photo_tiles'];di={tuple(r["tile"]):i for i,r in enumerate(dtm_rows)};pi={tuple(r["tile"]):i for i,r in enumerate(photo_rows)}
 dd=sorted({i for k in keys for i in deps(k,di,pi)['dtm_indices']});pp=sorted({i for k in keys for i in deps(k,di,pi)['photo_indices']})
 assert len(dd)==4 and len(pp)==4
 sources=[];dtm={};photo={};photo_meta={}
 for indices,rows,out,kind in [(dd,dtm_rows,dtm,'dtm'),(pp,photo_rows,photo,'photo')]:
  for i in indices:
   r=rows[i];path,ds,s=source_file(r,a.cache,None,kind)
   sources.append(s);out[tuple(r['tile'])]=ds
   if kind=='photo':photo_meta[tuple(r['tile'])]=r
 results=[];fields={};raw_paths=[];photo_paths=[]
 for k in keys:
  row=deps(k,di,pi);rect=rect_for_micro(k)
  dset={tuple(dtm_rows[i]['tile']):dtm[tuple(dtm_rows[i]['tile'])] for i in row['dtm_indices']}
  pset={tuple(photo_rows[i]['tile']):photo[tuple(photo_rows[i]['tile'])] for i in row['photo_indices']}
  grid=read_dtm_patch(rect,dset);im,gsd,method=read_photo_patch(rect,pset,photo_meta)
  assert gsd==0.1 and im.shape==(1600,1600,3) and np.isfinite(grid).all()
  fields[k]=grid
  base=f'micro_{k[0]:02}_{k[1]:02}'
  raw=files/(base+'_dtm_50cm.bin');raw.write_bytes(grid.tobytes());raw_paths.append(raw)
  png=files/(base+'_photo.png');Image.fromarray(im).save(png,compress_level=6);photo_paths.append(png)
  row.update({"world_origin_m":[rect[0]-ANCHOR[0],ANCHOR[1]-rect[3]],"dtm_file":raw.name,"dtm_sha256":file_sha(raw),"grid_shape":[N,N],"native_dtm_gsd_m":.5,"dtm_bytes":raw.stat().st_size,"photo_file":png.name,"photo_sha256":file_sha(png),"photo_decoded_sha256":sha(im.tobytes()),"photo_shape":list(im.shape),"photo_native_gsd_m":gsd,"photo_method":method,"photo_bytes":png.stat().st_size,"altitude_minmax_m":[float(grid.min()+1000),float(grid.max()+1000)]})
  # Independently map corner/interior samples to provider actual pixels.
  for z,x in [(0,0),(0,1599),(1599,0),(1599,1599),(300,810),(1000,1234)]:
   e=rect[0]+(x+.5)*gsd;n=rect[3]-(z+.5)*gsd
   key=(math.floor(e/1000),math.floor(n/1000));ds=pset[key]
   px=math.floor((e-key[0]*1000)/gsd);pz=math.floor(((key[1]+1)*1000-n)/gsd)
   independent=ds.ReadAsArray(px,pz,1,1).reshape(3)
   assert np.array_equal(independent,im[z,x])
  old=OLD.get(f'{k[0]},{k[1]}')
  if old:assert (row['dtm_sha256'],row['photo_decoded_sha256'])==old
  results.append(row);print('REGIONAL_SOURCE_TILE',k,row['dtm_sha256'],row['photo_decoded_sha256'],flush=True)
 edges=[]
 for k in keys:
  for axis,delta in [('x',(1,0)),('z',(0,1))]:
   q=(k[0]+delta[0],k[1]+delta[1])
   if q not in fields:continue
   one=fields[k][:,-1] if axis=='x' else fields[k][-1,:];two=fields[q][:,0] if axis=='x' else fields[q][0,:]
   assert np.array_equal(one,two)
   edges.append({"a":list(k),"b":list(q),"axis":axis,"matching_native_grid_posts":N,"max_error_m":float(np.max(np.abs(one-two)))})
 assert len(edges)==84
 # This catalog is not a claim all 4096 are installed. Record actual
 # acquired/verified coverage separately from source availability/fallback.
 acquired=set(keys);progressive=[{"k":r['k'],"dtm_source_indices":r['d'],"photo_source_indices":r['p'],"native_05_and_native_photo_pack_verified":tuple(r['k']) in acquired,"runtime_fallback":"verified_native_2m_archive_or_original_10m"} for r in full_index]
 assert len(progressive)==4096 and sum(r['native_05_and_native_photo_pack_verified'] for r in progressive)==49
 coverage={"source_catalog_sha256":CATALOG_SHA,"microtile_index_sha256":INDEX_SHA,"world_anchor_lv95":list(ANCHOR),"world_origin_east_south":[-4960,-5280],"world_span_m":10240,"region_world_bounds":[3360,320,4480,1440],"region_lv95_bounds":[2784320,1189280,2785440,1190400],"region_tiles":49,"region_area_km2":1.2544,"native_pack_map_percent":49/4096*100,"remaining_catalog_only_microtiles":4047,"high_detail_residency_policy":"bounded loaded subset only; not all 49 in physics","photo_stage_use":"separate exact native art source package, no runtime visual integration claim","runtime_download":False,"authored_pond_protected_microtiles":[[58,35],[58,36]],"physics_note":"source data packaged for every region tile; protect existing authored pond physics in [58,35],[58,36] until bathymetry integration separately verified","map":progressive}
 save_json(a.out/'progressive_source_coverage.json',coverage)
 region={"source_catalog_sha256":CATALOG_SHA,"source_index_sha256":INDEX_SHA,"region_world_bounds":coverage["region_world_bounds"],"region_lv95_bounds":coverage["region_lv95_bounds"],"microtile_results":results,"source_inputs":sources,"shared_source_edges":edges,"all_original_sample_checks":49*6*3,"total_source_native_post_values":49*N*N,"total_original_photo_pixels":49*1600*1600,"total_raw_source_bytes":sum(row['bytes'] for row in sources),"total_dtm_tile_bytes":sum(x.stat().st_size for x in raw_paths),"total_photo_tile_bytes":sum(x.stat().st_size for x in photo_paths),"runtime_download":False}
 save_json(a.out/'regional_source_manifest.json',region)
 # Deterministic separate terrain/photography archives. Same manifest in
 # both, runtime terrain doesn't need to read 49 full-resolution photos.
 packages={"terrain":make_zip(a.out/'swiss_region_native_terrain.zip',raw_paths+[a.out/'regional_source_manifest.json']),"photography":make_zip(a.out/'swiss_region_native_photo.zip',photo_paths+[a.out/'regional_source_manifest.json']),"progressive_coverage_sha256":file_sha(a.out/'progressive_source_coverage.json'),"region_manifest_sha256":file_sha(a.out/'regional_source_manifest.json')}
 save_json(a.out/'package_checksums.json',packages)
 print('REGIONAL_SOURCE_PACKAGE',json.dumps(packages),flush=True)
 print('REGIONAL_SOURCE_COMPLETE',json.dumps({k:v for k,v in region.items() if k not in ('microtile_results','source_inputs','shared_source_edges')}),flush=True)
if __name__=='__main__':main()
