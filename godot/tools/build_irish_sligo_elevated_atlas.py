#!/usr/bin/env python3
"""Lossless source-only signed DSM delta companion atlas.
All original signed source values and existing exact class IDs retained.
No network, no runtime, no inferred building/tree topology, no collision.
Use /usr/bin/python3 (GDAL/NumPy) and a fresh output directory.
"""
import argparse,hashlib,json,pathlib,shutil,zlib
import numpy as np
from osgeo import gdal
gdal.UseExceptions()
PACK="b155ead3d175a2033d6327279b8e38acf4b7418c5279e89734d16df9769abf15"
REPORT="e78623a2f8ce0631d90369791f3f06218ac375f1d291e91c75d00d25b9cfc16b"
DTM="012e1a15618ad1b0d5cf65cd19c2140d63f7b6c4e7e36689a3c560bfe67ba8cb"
CLASS="b20f4bd072c5c485f4eb7b76ccc5516dde21ab7aba9e9fc522d29e9c56ce00fb"
DSM="e858c8e84e8146de06adb03ba6dbb1217d7f47aef79a493a2643e40a6071f96e"
DELTA64="4ff161d34e81e110985989997c84aa627158df1089e6debb4d1aae253ee7ca50"
DELTA32="aa344a80ad6d55daf92c1898944c46b19bfbbd503ce6e82b5e4a7b78d9768244"
W,H=2241,4641
TX,TY=14,29
TILE,POSTS=160,161
MAX_SHARD=600*1024
THRESHOLDS={5:.5,7:.5,12:.5,17:.5,18:.5,19:.5,6:2.}
EXPECTED_TRIANGLES={5:334582,7:953729,12:320950,17:208065,18:509383,19:104287,6:27994}
EXPECTED_POSTS={5:187432,7:493950,12:241286,17:128424,18:322604,19:68921,6:19049}
def need(ok,message):
 if not ok:raise RuntimeError(message)
def sha(b):return hashlib.sha256(b).hexdigest()
def digest(p):
 h=hashlib.sha256()
 with p.open("rb") as f:
  for b in iter(lambda:f.read(1<<20),b""):h.update(b)
 return h.hexdigest()
def dump(p,v):p.write_text(json.dumps(v,indent=2,sort_keys=True,allow_nan=False)+"\n")
def raster(path,meta,gt,encoding):
 need(path.stat().st_size==meta["bytes"] and digest(path)==meta["file_sha256"],"exact actual measured raster bytes "+path.name)
 d=gdal.Open(str(path),gdal.GA_ReadOnly)
 need((d.RasterXSize,d.RasterYSize)==(W,H) and tuple(d.GetGeoTransform())==tuple(gt) and d.GetRasterBand(1).GetNoDataValue()==-9999.,"exact source raster extent/affine/nodata")
 h=hashlib.sha256()
 for j in range(0,H,64):
  a=d.ReadAsArray(0,j,W,min(64,H-j)).astype(encoding,copy=False)
  need(np.isfinite(a).all() and (a!=-9999.).all(),"exact all measured source values")
  h.update(a.tobytes(order="C"))
 need(h.hexdigest()==meta["raw_sha256"],"exact source raster value SHA")
 return d
def chunk(shards,q,expected):
 b=shards[q["shard"]][q["offset"]:q["offset"]+q["compressed_bytes"]]
 need(len(b)==q["compressed_bytes"] and sha(b)==q["compressed_sha256"],"exact compressed original parent lattice chunk")
 a=zlib.decompress(b)
 need(len(a)==expected==q["raw_bytes"] and sha(a)==q["raw_sha256"],"exact uncompressed original parent lattice chunk")
 return a
def tri_counts(c,z):
 result={}
 for code,threshold in THRESHOLDS.items():
  m=(c==code)&(z>=threshold)
  a,b,cc,d=m[:-1,:-1],m[:-1,1:],m[1:,:-1],m[1:,1:]
  # Exact original DTM diagonal; sheet eligibility only, no mesh produced.
  result[str(code)]={"eligible_first_triangle":int((a&b&cc).sum()),"eligible_second_triangle":int((b&d&cc).sum())}
 return result
def main():
 ap=argparse.ArgumentParser();ap.add_argument("pack",type=pathlib.Path);ap.add_argument("dsm",type=pathlib.Path);ap.add_argument("out",type=pathlib.Path);a=ap.parse_args()
 pack=a.pack.resolve();dsm=a.dsm.resolve();out=a.out.resolve()
 need(pack.is_dir() and dsm.is_dir() and not out.exists() and pack not in out.parents and dsm not in out.parents,"fresh independent output only")
 need(shutil.disk_usage(out.parent).free>=80*1024*1024,"bounded output storage")
 need(digest(pack/"manifest.json")==PACK and digest(dsm/"actual-dsm-source-report.json")==REPORT,"exact reviewed parent pack and measured DSM report")
 m=json.loads((pack/"manifest.json").read_bytes());r=json.loads((dsm/"actual-dsm-source-report.json").read_bytes())
 g=m["native_grid"];gt=g["source_pixel_edge_geotransform"]
 need(g["posts"]==[W,H] and g["tiles"]==[TX,TY] and g["global_half_open"]==[11478,12829,13719,17470] and g["height_unique_grid_sha256"]==DTM and g["landcover_unique_grid_sha256"]==CLASS,"exact source lattice and parent evidence")
 need(r["source_pack_sha256"]==PACK and r["exact_dtm_grid_sha256"]==DTM and r["exact_class_grid_sha256"]==CLASS and r["native_posts"]==[W,H] and r["source_pixel_edge_geotransform"]==gt,"same original DSM/DTM lattice")
 cv=r["coverage"];need(cv["both_valid"]==cv["valid_DSM"]==cv["valid_DTM"]==W*H and cv["DSM_missing"]==0 and cv["negative_delta"]==13488 and cv["no_fill_or_resample"],"all source posts owned/measured, signed samples retained")
 ov=r["actual_overlap_checks"];need(len(ov)==11 and sum(v["both_valid"] for v in ov)==0 and sum(v["posts"] for v in ov)==56176 and all(v["both_valid_bitwise_mismatch"]==0 for v in ov),"source halo scope: unique owner coverage, no both-valid duplicates")
 need(r["outputs"]["source_dsm"]["raw_sha256"]==DSM and r["outputs"]["signed_surface_minus_terrain"]["raw_sha256"]==DELTA64,"exact raw source DSM and signed F64 delta")
 d=raster(dsm/"sligo-native-dsm-minus-dtm.tif",r["outputs"]["signed_surface_minus_terrain"],gt,"<f8")
 s=raster(dsm/"sligo-native-dsm.tif",r["outputs"]["source_dsm"],gt,"<f4")
 pclass=m["class_raster_geotiff"];cp=pack/pclass["file"]
 need(cp.stat().st_size==pclass["bytes"] and digest(cp)==pclass["sha256"],"exact original class GeoTIFF")
 c=gdal.Open(str(cp),gdal.GA_ReadOnly)
 need((c.RasterXSize,c.RasterYSize)==(W,H) and tuple(c.GetGeoTransform())==tuple(gt),"exact measured class lattice")
 h=hashlib.sha256()
 for j in range(0,H,64):
  v=c.ReadAsArray(0,j,W,min(64,H-j)).astype("u1",copy=False)
  need(np.all((v>=1)&(v<=22)),"all original categorical classes retained");h.update(v.tobytes(order="C"))
 need(h.hexdigest()==CLASS,"exact complete parent landcover SHA")
 shards=[]
 for i,q in enumerate(m["shards"]):
  need(q["file"]==f"sligo-native-{i:03d}.bin","ordered exact parent shards")
  b=(pack/q["file"]).read_bytes();need(len(b)==q["bytes"] and sha(b)==q["sha256"],"exact parent shard SHA");shards.append(b)
 need(len(shards)==31 and len(m["tiles"])==406,"exact parent source tile count")
 out.mkdir();records=[];outputs=[];buf=bytearray();total=0
 global_z=np.empty((H,W),dtype="<f4");global_c=np.empty((H,W),dtype="u1")
 seen=np.zeros((H,W),dtype="u1")
 totals={str(k):0 for k in THRESHOLDS}
 try:
  for idx,t in enumerate(m["tiles"]):
   tx,ty=t["tx"],t["ty"];need(idx==ty*TX+tx,"ordered actual source tile")
   x,y=tx*TILE,ty*TILE
   d64=d.ReadAsArray(x,y,POSTS,POSTS).astype("<f8",copy=False)
   z=d64.astype("<f4")
   need(np.array_equal(z.astype("<f8"),d64),"lossless F64 -> F32 exact numeric signed value")
   height=np.frombuffer(chunk(shards,t["height"],POSTS*POSTS*4),"<f4").reshape(POSTS,POSTS)
   cls=np.frombuffer(chunk(shards,t["landcover"],POSTS*POSTS),"u1").reshape(POSTS,POSTS)
   need(np.array_equal(cls,c.ReadAsArray(x,y,POSTS,POSTS)),"original class tile and source categorical raster identical")
   original=s.ReadAsArray(x,y,POSTS,POSTS).astype("<f4",copy=False)
   recovered=(height.astype("<f8")+z.astype("<f8")).astype("<f4")
   need(np.array_equal(recovered.view("<u4"),original.view("<u4")),"exact original DSM recovered from DTM + signed atlas")
   sl=(slice(y,y+POSTS),slice(x,x+POSTS));known=seen[sl]>0
   need(np.array_equal(global_z[sl][known].view("<u4"),z[known].view("<u4")) and np.array_equal(global_c[sl][known],cls[known]),"exact repeated measured endpoint delta and classes")
   global_z[sl]=z;global_c[sl]=cls;seen[sl]+=1
   counts=tri_counts(cls,z)
   for k,v in counts.items():totals[k]+=v["eligible_first_triangle"]+v["eligible_second_triangle"]
   raw=z.tobytes(order="C");comp=zlib.compress(raw,9)
   need(len(raw)==103684 and len(comp)<=74989,"bounded exact source chunk")
   if buf and len(buf)+len(comp)>MAX_SHARD:
    name=f"sligo-elevated-native-{len(outputs):03d}.bin";(out/name).write_bytes(buf);outputs.append({"file":name,"bytes":len(buf),"sha256":sha(buf)});buf.clear()
   rec={"tx":tx,"ty":ty,"signed_delta":{"shard":len(outputs),"offset":len(buf),"compressed_bytes":len(comp),"compressed_sha256":sha(comp),"raw_bytes":len(raw),"raw_sha256":sha(raw)},"parent_dtm_raw_sha256":t["height"]["raw_sha256"],"parent_landcover_raw_sha256":t["landcover"]["raw_sha256"],"original_dsm_raw_sha256":sha(original.tobytes(order="C")),"visual_only_source_sheet_eligible_triangles":counts}
   records.append(rec);buf.extend(comp);total+=len(comp)
  if buf:
   name=f"sligo-elevated-native-{len(outputs):03d}.bin";(out/name).write_bytes(buf);outputs.append({"file":name,"bytes":len(buf),"sha256":sha(buf)})
  need(len(records)==406 and seen.min()==1 and int(seen.sum())==10523926 and int((seen.astype(np.int64)-1).sum())==123445,"all unique and repeated original endpoints")
  need(sha(global_z.tobytes(order="C"))==DELTA32 and sha(global_c.tobytes(order="C"))==CLASS and int((global_z<0).sum())==13488 and float(global_z.min())==-1.25 and float(global_z.max())==31.777000427246094,"entire unique signed original delta and all class IDs")
  post_counts={str(k):int(((global_c==k)&(global_z>=threshold)).sum()) for k,threshold in THRESHOLDS.items()}
  need(post_counts=={str(k):v for k,v in EXPECTED_POSTS.items()} and totals=={str(k):v for k,v in EXPECTED_TRIANGLES.items()},"predeclared observed sheet eligibility counts exact")
  need(total==11571421 and len(outputs)<=24 and max(q["bytes"] for q in outputs)<=MAX_SHARD,"actual bounded exact compressed atlas bytes")
  persisted=[(out/q["file"]).read_bytes() for q in outputs]
  for q,persist in zip(outputs,persisted):need(len(persist)==q["bytes"] and sha(persist)==q["sha256"],"exact persisted atlas shard")
  for rec in records:
   x,y=rec["tx"]*TILE,rec["ty"]*TILE
   raw=chunk(persisted,rec["signed_delta"],103684)
   need(raw==global_z[y:y+POSTS,x:x+POSTS].tobytes(order="C"),"actual persisted atlas source tile roundtrip")
  result={"schema":"irish_sligo_same_survey_signed_elevated_atlas_v1","recordless_native_source_only":True,"no_gameplay_topology_collision_or_render_claim":True,"source_pack_manifest_sha256":PACK,"source_dsm_report_sha256":REPORT,"source_dtm_unique_f32_sha256":DTM,"source_original_dsm_unique_f32_sha256":DSM,"source_original_signed_delta_f64_sha256":DELTA64,"signed_delta_unique_f32_sha256":DELTA32,"source_landcover_unique_u8_sha256":CLASS,"source_class_codes":m["landcover"]["class_codes"],"source_native_grid":{"posts":[W,H],"tiles":[TX,TY],"post_spacing_m":g["post_spacing_m"],"native_global_half_open":g["global_half_open"],"pixel_edge_geotransform":gt,"world_mapping":g["world_mapping"],"unique_posts":W*H,"all_tile_posts_with_repeated_endpoints":int(seen.sum()),"repeated_endpoint_posts_verified_bitwise":123445,"all_signed_f32_exact_value":True,"all_original_DSM_tile_posts_reconstructed_bitwise":True,"negative_values_retained":13488,"minimum_signed_delta_m":float(global_z.min()),"maximum_signed_delta_m":float(global_z.max()),"no_nodata_fill_or_resampling":True},"original_owner_scope":{"original_source_overlap_candidate_posts":56176,"both_valid_overlap_posts":0,"unique_core_owner_all_posts":W*H,"source_owner_rows":r["selected_owner_rows"]},"visual_only_eligibility":{"same_exact_class_all_three_source_triangle_vertices":True,"minimum_observed_signed_delta_by_original_code_m":{str(k):v for k,v in THRESHOLDS.items()},"eligible_unique_posts_by_class":post_counts,"eligible_triangle_counts_by_class":totals,"meaning":"measured elevated surface sheet candidate only; canopy/roof-like source context, not individual tree, roof footprint, vertical wall, surface species or physical body. Other classes and all original signed values retained without classification."},"shards":outputs,"tiles":records,"total_compressed_shard_bytes":total,"compression":"RFC1950 zlib DEFLATE signed little-endian F32 row-major 161×161 native source posts, lossless","attribution":m["attribution"],"capture_date":r["capture_date"]}
  dump(out/"manifest.json",result)
  print("SLIGO_ELEVATED_ATLAS_RESULT",len(outputs),total,digest(out/"manifest.json"),result["source_native_grid"],flush=True)
 except BaseException as e:
  dump(out/"failure.json",{"failure":str(e),"completed_tiles":len(records)});raise
if __name__=="__main__":main()
