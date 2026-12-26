#!/usr/bin/env python3
"""Audit the entire Swiss true-scale playable map against pinned official STAC assets.
Catalog metadata only: no source raster downloads. Enumerate source tile IDs,
exact published SHA-256, native resolution, pixel-center DTM halo, photo area
coverage and deterministic per-microtile dependencies.
"""
from pathlib import Path
import argparse,hashlib,json,math,urllib.parse,urllib.request,time
from collections import Counter
ROOT="https://data.geo.admin.ch/api/stac/v1/collections"
TERMS="https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices"
BOUNDS=(2776000,1185760,2786240,1196000) # E min,N min,E max,N max
ANCHOR=(2780960,1190720); ORIGIN=(-4960,-5280); SPAN=10240; MICRO=160
BBOX="9.72,46.78,9.91,46.91" # encompasses LV95 extent + DTM halo
DTM_KEYS={(x,y) for x in range(2775,2787) for y in range(1185,1197)}
PHOTO_KEYS={(x,y) for x in range(2776,2787) for y in range(1185,1196)}
def sha(b):return hashlib.sha256(b).hexdigest()
def request(url,timeout=60):
 for i in range(3):
  try:
   with urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"Tire Chaos open source geography catalog audit (swisstopo attribution)"}),timeout=timeout) as r:return r.read()
  except OSError:
   if i==2:raise
   time.sleep(2**i)
def asset(a):
 d=str(a['file:checksum']).lower();assert len(d)==68 and d[:4]=='1220' and int(a['proj:epsg'])==2056
 return {'gsd_m':float(a['gsd']),'sha256':d[4:],'url':a['href'],'epsg':int(a['proj:epsg'])}
def catalog(collection,year,needed):
 name=collection.split('.')[-1]
 url=f"{ROOT}/{collection}/items?"+urllib.parse.urlencode({'bbox':BBOX,'datetime':f'{year}-01-01T00:00:00Z/{year}-12-31T23:59:59Z','limit':100})
 rows={};pages=0
 while url:
  data=json.loads(request(url));pages+=1
  for it in data['features']:
   prefix,yr,cell=it['id'].split('_');k=tuple(map(int,cell.split('-')))
   if prefix!=name or int(yr)!=year or k not in needed:continue
   assert k not in rows,it['id']
   choices=sorted([asset(a) for a in it['assets'].values() if a.get('href','').endswith('.tif') and int(a.get('proj:epsg',0))==2056],key=lambda a:a['gsd_m'])
   assert choices and any(a['gsd_m']==2.0 for a in choices),it['id']
   rows[k]={'tile':list(k),'item_id':it['id'],'year':year,'bounds_lv95':[k[0]*1000,k[1]*1000,(k[0]+1)*1000,(k[1]+1)*1000],'native':choices[0],'product_2m':next(a for a in choices if a['gsd_m']==2.0),'catalog_gsd_m':[a['gsd_m'] for a in choices]}
  url=next((x['href'] for x in data.get('links',[]) if x['rel']=='next'),None)
 assert set(rows)==needed,f"{collection} missing {sorted(needed-set(rows))}"
 print(f"CATALOG {collection} pages={pages} exact_tiles={len(rows)} native_resolution={dict(Counter(r['native']['gsd_m'] for r in rows.values()))}",flush=True)
 return [rows[k] for k in sorted(rows)]
def rect_for_micro(key):
 x,z=key
 assert 0<=x<64 and 0<=z<64
 west=BOUNDS[0]+x*MICRO;north=BOUNDS[3]-z*MICRO
 return (west,north-MICRO,west+MICRO,north)
def tiles(rect,halo=0.0,area=False):
 e0,n0,e1,n1=rect
 # DTM is point query on .5m vertex grid and requires four source
 # pixel-centered samples; photo is area coverage, east/north edge exclusive.
 if area:
  e1=math.nextafter(float(e1),-math.inf);n1=math.nextafter(float(n1),-math.inf)
 return [(x,y) for x in range(math.floor((e0-halo)/1000),math.floor((e1+halo)/1000)+1) for y in range(math.floor((n0-halo)/1000),math.floor((n1+halo)/1000)+1)]
def deps(key,dtm,photo):
 rect=rect_for_micro(key)
 d=tiles(rect,halo=.25);p=tiles(rect,area=True)
 assert all(k in dtm for k in d) and all(k in photo for k in p)
 return {'micro':list(key),'bounds_lv95':list(rect),'dtm_indices':[dtm[k] for k in d],'photo_indices':[photo[k] for k in p]}
def compare_existing(pinned,dtm,photo):
 photo_path=pinned/'swiss_photo_manifest.json'
 if not photo_path.exists():photo_path=pinned/'photo/swiss_photo_manifest.json'
 old=json.loads((pinned/'swissalti3d_2023_sources.json').read_text());old_photo=json.loads(photo_path.read_text())['source_tiles']
 old_d={tuple(r['tile']):r for r in old};old_p={tuple(r['tile']):r for r in old_photo}
 assert len(old_d)==144 and len(old_p)==121
 for r in dtm:
  o=old_d[tuple(r['tile'])];assert r['item_id']==o['item_id'] and r['product_2m']['sha256']==o['stac_multihash'].lower()[4:] and r['product_2m']['url']==o['url']
 for r in photo:
  o=old_p[tuple(r['tile'])];assert r['item_id']==o['item_id'] and r['product_2m']['sha256']==o['stac_multihash'].lower()[4:] and r['product_2m']['url']==o['source_url']
 manifest=json.loads((pinned/'swiss_manifest.json').read_text());assert manifest['source_extent_lv95_m']==list(BOUNDS) and manifest['anchor_lv95_m']==list(ANCHOR)
 return {'existing_2m_DTM_catalog_matches':len(old_d),'existing_2m_photo_catalog_matches':len(old_p),'existing_dtm_manifest_sha256':sha((pinned/'swissalti3d_2023_sources.json').read_bytes()),'existing_photo_manifest_sha256':sha(photo_path.read_bytes()),'existing_10m_base_post_sha256':manifest['raw_post_sha256']}
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--pinned',type=Path,required=True,help="Existing versioned Swiss 2m DTM and photo manifests (copy photo manifest from photo/).");ap.add_argument('--out',type=Path,required=True);a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 d=catalog('ch.swisstopo.swissalti3d',2023,DTM_KEYS);p=catalog('ch.swisstopo.swissimage-dop10',2022,PHOTO_KEYS)
 assert all(r['native']['gsd_m']==.5 for r in d)
 comparison=compare_existing(a.pinned,d,p)
 di={tuple(r['tile']):i for i,r in enumerate(d)};pi={tuple(r['tile']):i for i,r in enumerate(p)}
 rows=[deps((x,z),di,pi) for z in range(64) for x in range(64)]
 assert len(rows)==4096 and len(set(tuple(r['micro']) for r in rows))==4096
 c_d=Counter(len(r['dtm_indices']) for r in rows);c_p=Counter(len(r['photo_indices']) for r in rows)
 dd={i for r in rows for i in r['dtm_indices']};pp={i for r in rows for i in r['photo_indices']}
 assert dd==set(range(len(d))) and pp==set(range(len(p)))
 # Compact row index reconstructs deterministic dependencies on demand.
 index=[{'k':r['micro'],'d':r['dtm_indices'],'p':r['photo_indices']} for r in rows]
 ix=json.dumps(index,separators=(',',':'),ensure_ascii=True).encode()+b'\n'
 (a.out/'swiss_microtile_source_index.json').write_bytes(ix)
 area=SPAN*SPAN
 result={'kind':'official catalog coverage, not downloaded full-res source content','source':'Federal Office of Topography swisstopo / ©swisstopo','license_terms':TERMS,'dtm_catalog':ROOT+'/ch.swisstopo.swissalti3d','photo_catalog':ROOT+'/ch.swisstopo.swissimage-dop10','catalog_query_bbox_wgs84':BBOX,'dtm_pinned_year':2023,'photo_pinned_year':2022,'horizontal_crs':'EPSG:2056','vertical_crs':'EPSG:5728 LN02 orthometric metres for swissALTI3D','dtm_source_natural_no_exaggeration':True,'bounds_lv95':BOUNDS,'anchor_lv95':ANCHOR,'world_origin_east_south':ORIGIN,'world_span_m':SPAN,'playable_area_km2':area/1e6,'physical_640m_chunk_grid':[16,16],'microtile_grid':[64,64],'microtile_size_m':MICRO,'native_dtm_grid_per_microtile':[321,321],'registration':'DTM point-vertex centers require ±0.25m sampling halo from genuine 0.5m source pixel centers. Photo pixel area uses half-open native coverage. World +X east/+Z south. DTM raw input not warped or exaggerated.','dtm_tile_count':len(d),'photo_tile_count':len(p),'dtm_native_resolutions':dict(Counter(r['native']['gsd_m'] for r in d)),'photo_native_resolutions':dict(Counter(r['native']['gsd_m'] for r in p)),'microtile_count':len(rows),'microtile_dtm_source_dependency_counts':dict(c_d),'microtile_photo_source_dependency_counts':dict(c_p),'microtile_index_sha256':sha(ix),'playable_map_source_catalog_coverage_percent':100.,'comparison_existing_source':comparison,'existing_verified_native_2m':{'full_archive_sha256':'0a1f98ebecd64607df762fb0d5e6d3ea6640f229a47f53ff86df13d4e33c702f','full_manifest_sha256':'2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3','physical_chunk_count':256,'native_source-posts':26224641,'canonical_archive_bytes':26237764,'default_pilot_chunks':42,'full_runtime_opt_in':True},'existing_highres_review_microtiles':[[50,39],[53,38]],'existing_highres_review_union_km2':2*MICRO*MICRO/1e6,'existing_highres_review_union_map_percent':2*MICRO*MICRO/area*100,'existing_highres_review_simultaneous_microtiles':1,'existing_highres_native_photo_source_tile':'swissimage-dop10_2022_2784-1189','existing_highres_photo_source_tile_map_percent_if_full_tile':1e6/area*100,'existing_macro_photo_source':'121 actual 2m source tiles; previously 2048px desktop macro mosaic, 1024px Web fallback; do not call render texture native 2m','bounded_extension_microtiles':[[55,38],[56,38],[57,38]],'dtm_tiles':d,'photo_tiles':p}
 # Preserve exact row order; no timestamp in manifest so regeneration is deterministic
 encoded=json.dumps(result,separators=(',',':'),ensure_ascii=True,sort_keys=False).encode()+b'\n'
 (a.out/'swiss_source_coverage.json').write_bytes(encoded)
 print(json.dumps({k:v for k,v in result.items() if k not in ('dtm_tiles','photo_tiles')},indent=2));print('manifest_sha',sha(encoded),'index_sha',sha(ix))
if __name__=='__main__':main()
