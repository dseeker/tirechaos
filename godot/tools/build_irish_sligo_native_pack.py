#!/usr/bin/env python3
"""Lossless bounded pack of exact official GSI Sligo DTM + NLC 2018 polygons.
Run /usr/bin/python3 with GDAL/OGR and NumPy. No external fetch.
Inputs are exact reviewed source receipts/crops, not derived synthetic data.
"""
import argparse,collections,hashlib,json,pathlib,shutil,zlib
import numpy as np
from osgeo import gdal,ogr,osr
gdal.UseExceptions();ogr.UseExceptions()
ROOTS={"P_576812","P_576814","P_576816","P_578812","P_578814","P_578816","P_580812","P_580814","P_580816"}
PIN={
 "actual-source-wide-screen.json": "71e7e2bc4378bd4961bcd8bbebc03bbb819e091552af12921de4b3b04d08e288",
 "actual-fan-v1.json": "cf4d734a523f11919fec53ade7104995f600a13673a60a50cfd8ab2cca197181",
 "official-archive-sha256.txt": "ce8c522fe5d60da184d3506d07a9b75592b9555c073baea121f2f2f424d99b5f",
 "exact-crops-v1/source_receipts.json": "3d2668ef0b1be89390ed7f4f7ae203dc775930df6d6c317d2935e0a9a0ef4f34",
 "exact-crops-v1/overlap_actual_source.json": "557d06ddb7b3598f66a115b4a46c3413a1b2f77bfba3e2b48c41d3aaec6560e9",
 "landcover-map-official/manifest.json": "bdb87e9df261e25960732b4edf77e7712e506ba068ed6c884032069c70e58d6e",
 "landcover-map-official/official-item.json": "3f32eb1c7b2169862ce109a0750bb947d3e8317432cd3db070e866dd20c5d781",
 "landcover-map-official/official-object-ids.json": "596b96596222593fa700e9f2a1360c26185dc264a198c0e12a06e4119b4b213f"
}
OX,OY=568201.9239329593,830829.475584358
SX,SY=.9999891098139183,1.0000114147635402
C0,R0=7798,12829
TILE=160;RECT=(23,0,36,28)
TX,TY=14,29;W,H=TX*TILE+1,TY*TILE+1
COL0,ROW0=C0+RECT[0]*TILE,R0+RECT[1]*TILE
COL1,ROW1=COL0+W,ROW0+H
LAUNCH_COL,LAUNCH_ROW=740,2940
NODATA=-9999.
MAX_SHARD=600*1024
def sha(data):return hashlib.sha256(data).hexdigest()
def digest(path):
 h=hashlib.sha256()
 with path.open("rb") as f:
  for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
 return h.hexdigest()
def jread(path):return json.loads(path.read_bytes())
def require(ok,msg):
 if not ok:raise RuntimeError(msg)
def geo_center(c,r):return (OX+(c+.5)*SX,OY-(r+.5)*SY)
def load_height(base):
 src=base/"exact-crops-v1";j=jread(src/"source_receipts.json")
 require(j["projection"]=="EPSG:2157" and j["all_source_height_pixels_lossless_crop"] is True,"exact source receipt")
 require({q["official"]["name"] for q in j["source_receipts"]}==ROOTS,"exact all nine source crops")
 txt=(src/"overlap_actual_source.json").read_text()
 if txt.endswith("\\n"):txt=txt[:-2]
 over=json.loads(txt);require(len(over)==20 and all(x["both_valid_bitwise_mismatch"]==0 for x in over),"exact original overlap proof")
 a=np.full((H,W),NODATA,dtype="<f4");cover=np.zeros((H,W),dtype="u1")
 used=[]
 for r in j["source_receipts"]:
  q=r["derived_source_crop_tiff"];p=src/q["file"]
  require(digest(p)==q["sha256"] and q["no_resampling"] is True,"exact source crop "+p.name)
  for licence in r["licenses"]:require(digest(src/licence["file"])==licence["sha256"],"exact source licence")
  ds=gdal.Open(str(p),gdal.GA_ReadOnly)
  require(tuple(ds.GetGeoTransform())==tuple(r["crop_geotransform"]) and ds.GetRasterBand(1).GetNoDataValue()==NODATA,"exact source transform")
  c0,r0,c1,r1=r["source_core_global_indices"];ac0,ar0,ac1,ar1=r["source_crop_global_indices"]
  require(ds.RasterXSize==ac1-ac0 and ds.RasterYSize==ar1-ar0,"source crop dimensions")
  x0,y0=max(c0,COL0),max(r0,ROW0);x1,y1=min(c1,COL1),min(r1,ROW1)
  if x0>=x1 or y0>=y1:ds=None;continue
  z=ds.GetRasterBand(1).ReadAsArray(x0-ac0,y0-ar0,x1-x0,y1-y0).astype("<f4",copy=False);ds=None
  require(z.shape==(y1-y0,x1-x0) and np.isfinite(z).all() and (z!=NODATA).all(),"finite exact selected source slice")
  sl=(slice(y0-ROW0,y1-ROW0),slice(x0-COL0,x1-COL0))
  require(not cover[sl].any(),"unique core ownership only")
  a[sl]=z;cover[sl]=1
  used.append({"source":r["official"]["name"],"crop":q["file"],"crop_sha256":q["sha256"],"archive_sha256":r["archive_sha256"],"selected_global_indices_half_open":[x0,y0,x1,y1],"selected_raw_f32_sha256":sha(z.tobytes(order="C"))})
 require(cover.all() and np.isfinite(a).all() and (a!=NODATA).all(),"all selected native posts present, no nodata or fill")
 return a,used,j
def load_landcover(base):
 src=base/"landcover-map-official";j=jread(src/"manifest.json");meta=jread(src/"official-item.json")
 require(j["source_features"]==1635 and j["source_item"]=="3f3cec799db545a684f1361ab433ab5e" and j["source_item_sha256"]==PIN["landcover-map-official/official-item.json"],"exact official NLC identity")
 require(j["query_itm_bounds"]==[579680,813359,581921,818000] and "creativecommons.org/licenses/by/4.0" in meta["licenseInfo"],"source query and licence")
 expected=set(jread(src/"official-object-ids.json")["objectIds"])
 require(len(expected)==1635,"exact complete official object IDs")
 require({q["name"] for q in j["batch"]}=={p.name for p in src.glob("batch-*.json")},"exact complete official batches")
 features=[];ids=set();counts=collections.Counter()
 for q in j["batch"]:
  p=src/q["name"];require(p.stat().st_size==q["bytes"] and digest(p)==q["sha256"],"exact polygon response "+p.name)
  raw=jread(p);require(raw["geometryType"]=="esriGeometryPolygon","exact official polygon response")
  ds=ogr.Open(str(p));require(ds is not None and ds.GetDriver().GetName()=="ESRIJSON","actual native OGR Esri ring decoding")
  layer=ds.GetLayer();require(layer.GetSpatialRef().GetAuthorityCode(None)=="2157" and layer.GetFeatureCount()==len(raw["features"]),"exact CRS and per-batch feature count")
  raw_by_id={f["attributes"]["OBJECTID"]:f for f in raw["features"]}
  for f in layer:
   oid=f.GetField("OBJECTID");name=f.GetField("LEVEL_2_VALUE");g=f.GetGeometryRef()
   require(oid not in ids and oid in expected and raw_by_id[oid]["attributes"]["LEVEL_2_VALUE"]==name and isinstance(name,str) and name,"exact source polygon identity/class")
   require(g is not None and not g.IsEmpty() and g.IsValid() and g.GetGeometryName() in ("POLYGON","MULTIPOLYGON"),"valid official polygon, no repair")
   ids.add(oid);counts[name]+=1;features.append((oid,name,g.Clone()))
  ds=None
 require(ids==expected and len(counts)==22,"all actual 1635 official polygons / 22 observed classes")
 names=sorted(counts);code={name:i+1 for i,name in enumerate(names)}
 mem=ogr.GetDriverByName("Memory").CreateDataSource("landcover")
 srs=osr.SpatialReference();srs.ImportFromEPSG(2157);srs.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
 layer=mem.CreateLayer("actual",srs,ogr.wkbUnknown)
 layer.CreateField(ogr.FieldDefn("cid",ogr.OFTInteger))
 for oid,name,g in sorted(features,key=lambda x:x[0]):
  f=ogr.Feature(layer.GetLayerDefn());f.SetField("cid",code[name]);f.SetGeometry(g)
  require(layer.CreateFeature(f)==0,"actual polygon input to rasterizer")
 gt=(OX+COL0*SX,SX,0.,OY-ROW0*SY,0.,-SY)
 raster=gdal.GetDriverByName("MEM").Create("",W,H,1,gdal.GDT_Byte)
 raster.SetGeoTransform(gt);raster.SetProjection(srs.ExportToWkt())
 band=raster.GetRasterBand(1);bits=np.zeros((H,W),dtype="<u4")
 # Independent per-class point-centre membership. No arbitrary painter's
 # order when official polygons overlap across distinct classes.
 for name in names:
  c=code[name];band.Fill(0)
  layer.SetAttributeFilter(f"cid = {c}")
  require(layer.GetFeatureCount()==counts[name],"source class count")
  require(gdal.RasterizeLayer(raster,[1],layer,burn_values=[1])==0,"actual polygon-centre rasterization")
  mask=band.ReadAsArray()
  require(mask.shape==(H,W) and np.all((mask==0)|(mask==1)),"actual binary membership mask")
  bits[mask!=0]|=np.uint32(1<<(c-1))
 layer.SetAttributeFilter(None)
 classes=np.zeros((H,W),dtype="u1")
 for name,c in code.items():classes[bits==np.uint32(1<<(c-1))]=c
 # Zero = no official class; 255 = conflicting distinct official classes.
 # Both are explicit unknown, never silently filled or priority-overpainted.
 classes[(bits!=0)&(classes==0)]=255
 stat={str(k):int(v) for k,v in zip(*np.unique(classes,return_counts=True))}
 require(sum(stat.values())==W*H,"full categorical accounting")
 return classes,{"class_codes":{"0":"UNMAPPED_OFFICIAL","255":"CONFLICT_DISTINCT_OFFICIAL_CLASSES",**{str(c):name for name,c in code.items()}},"source_polygon_counts":dict(sorted(counts.items())),"post_counts":stat,"source_features":len(ids),"source_item":j["source_item"],"official_endpoint":j["official_endpoint"],"source_item_url":"https://www.arcgis.com/home/item.html?id="+j["source_item"],"source_attribution":meta["accessInformation"],"licence":"https://creativecommons.org/licenses/by/4.0/","raster_method":"actual OGR ESRIJSON polygons with holes; independent point-centre memberships; unknown/conflict explicit; no fill/resample"},gt,srs.ExportToWkt()
def pack_tiles(out,height,classes):
 tiles=[];shards=[];buffer=bytearray();sid=0
 def flush():
  nonlocal buffer,sid
  if not buffer:return
  name=f"sligo-native-{sid:03d}.bin";raw=bytes(buffer)
  (out/name).write_bytes(raw);shards.append({"file":name,"bytes":len(raw),"sha256":sha(raw)})
  sid+=1;buffer=bytearray()
 def write_chunk(raw):
  nonlocal buffer
  comp=zlib.compress(raw,9)
  require(zlib.decompress(comp)==raw and len(comp)<=MAX_SHARD,"actual lossless zlib stream")
  if len(buffer)+len(comp)>MAX_SHARD:flush()
  info={"shard":sid,"offset":len(buffer),"compressed_bytes":len(comp),"raw_bytes":len(raw),"raw_sha256":sha(raw),"compressed_sha256":sha(comp)}
  buffer.extend(comp);return info
 for ty in range(TY):
  for tx in range(TX):
   sl=(slice(ty*TILE,ty*TILE+TILE+1),slice(tx*TILE,tx*TILE+TILE+1))
   z=np.ascontiguousarray(height[sl],dtype="<f4");c=np.ascontiguousarray(classes[sl],dtype="u1")
   require(z.shape==(161,161) and c.shape==z.shape,"exact native endpoint tile")
   tiles.append({"tx":tx,"ty":ty,"height":write_chunk(z.tobytes(order="C")),"landcover":write_chunk(c.tobytes(order="C"))})
 flush()
 require(len(tiles)==406 and all(s["bytes"]<=MAX_SHARD for s in shards),"bounded exact shard sizes")
 return tiles,shards
def verify_pack(out,tiles,shards,height_sha,class_sha):
 blobs=[]
 for s in shards:
  raw=(out/s["file"]).read_bytes();require(len(raw)==s["bytes"] and sha(raw)==s["sha256"],"actual written shard identity");blobs.append(raw)
 # Check every chunk byte range contiguous, no hidden extra or reused data.
 cursor=[0]*len(blobs)
 z=np.empty((H,W),dtype="<f4");c=np.empty((H,W),dtype="u1");filled=np.zeros((H,W),dtype=bool)
 for row in tiles:
  arrays=[]
  for key,dtype in (("height","<f4"),("landcover","u1")):
   q=row[key];idx=q["shard"];require(q["offset"]==cursor[idx],"exact contiguous shard chunk")
   b=blobs[idx][q["offset"]:q["offset"]+q["compressed_bytes"]];cursor[idx]+=len(b)
   require(len(b)==q["compressed_bytes"] and sha(b)==q["compressed_sha256"],"actual written compressed chunk")
   raw=zlib.decompress(b);require(len(raw)==q["raw_bytes"] and sha(raw)==q["raw_sha256"],"actual written exact lossless raw chunk")
   arrays.append(np.frombuffer(raw,dtype=dtype).reshape((161,161)))
  tx,ty=row["tx"],row["ty"];sl=(slice(ty*TILE,ty*TILE+161),slice(tx*TILE,tx*TILE+161));old=filled[sl]
  require(np.array_equal(z[sl][old].view("<u4"),arrays[0][old].view("<u4")) and np.array_equal(c[sl][old],arrays[1][old]),"actual shared endpoint seams bit-exact")
  z[sl]=arrays[0];c[sl]=arrays[1];filled[sl]=True
 require(cursor==[len(x) for x in blobs] and filled.all(),"all bytes/posts present exactly")
 require(sha(z.tobytes(order="C"))==height_sha and sha(c.tobytes(order="C"))==class_sha,"entire unique grid bit-exact round trip")
def main():
 p=argparse.ArgumentParser();p.add_argument("source",type=pathlib.Path);p.add_argument("--out",type=pathlib.Path);p.add_argument("--audit-only",action="store_true");a=p.parse_args()
 require(a.audit_only!=bool(a.out),"use exactly one of --audit-only or --out")
 for rel,h in PIN.items():require(digest(a.source/rel)==h,"exact reviewed input "+rel)
 screen=jread(a.source/"actual-source-wide-screen.json")
 pick=next(x for x in screen["selected"] if x["easting"]==580420 and x["northing"]==815060)
 rect=pick["best_complete_rectangle_with_three_passing_rays"]
 require(rect["tile_indices_in_core"]==list(RECT) and rect["source_intervals"]==[2240,4640] and rect["bearings"]==[105,120,135] and pick["technical_source_gate"],"exact selected real source fan")
 height,used,receipts=load_height(a.source)
 classes,landcover,gt,wkt=load_landcover(a.source)
 hs,cs=sha(height.tobytes(order="C")),sha(classes.tobytes(order="C"))
 require(hs=="012e1a15618ad1b0d5cf65cd19c2140d63f7b6c4e7e36689a3c560bfe67ba8cb" and cs=="b20f4bd072c5c485f4eb7b76ccc5516dde21ab7aba9e9fc522d29e9c56ce00fb","exact independently audited full native height and landcover grid hashes")
 require("0" not in landcover["post_counts"] and "255" not in landcover["post_counts"],"complete actual official class coverage, no source conflicts")
 launch_itm=geo_center(COL0+LAUNCH_COL,ROW0+LAUNCH_ROW)
 require(round((580420-OX)/SX-.5)==COL0+LAUNCH_COL and round((OY-815060)/SY-.5)==ROW0+LAUNCH_ROW,"actual nearest native source centre")
 launch={"requested_itm":[580420,815060],"native_center_itm":list(launch_itm),"tile_local_post":[LAUNCH_COL,LAUNCH_ROW],"global_source_post":[COL0+LAUNCH_COL,ROW0+LAUNCH_ROW],"world_xz":[-12.,0.],"height_m":float(height[LAUNCH_ROW,LAUNCH_COL]),"landcover_code":int(classes[LAUNCH_ROW,LAUNCH_COL]),"landcover_class":landcover["class_codes"][str(int(classes[LAUNCH_ROW,LAUNCH_COL]))]}
 manifest={"schema":"irish_sligo_gsi_native_v1","recordless_native_only":True,"epsg":2157,"source_capture_date":"Oct 2017 DTM; circa 2018 NLC","native_grid":{"global_half_open":[COL0,ROW0,COL1,ROW1],"posts":[W,H],"intervals":[W-1,H-1],"tile_intervals":TILE,"tiles":[TX,TY],"post_spacing_m":[SX,SY],"source_pixel_edge_geotransform":list(gt),"source_center_bounds_itm":rect["actual_source_pixel_center_bounds_itm"],"world_mapping":"x=-12+(E-E_launch); z=N_launch-N; y=original DTM elevation metres","world_bounds_xz":[-12-LAUNCH_COL*SX,-LAUNCH_ROW*SY,-12+(W-1-LAUNCH_COL)*SX,(H-1-LAUNCH_ROW)*SY],"height_encoding":"little-endian float32 row-major north-to-south west-to-east","landcover_encoding":"uint8 same exact source-post centres","compression":"RFC1950 zlib DEFLATE streams, each tile 161x161 shared endpoints","height_unique_grid_sha256":hs,"landcover_unique_grid_sha256":cs,"posts_total":height.size,"all_finite_no_nodata":True,"min_elevation_m":float(height.min()),"max_elevation_m":float(height.max())},"launch":launch,"real_source_route_bearings":[105,120,135],"source_receipt_pins":PIN,"selected_source_core_owners":used,"landcover":landcover,"attribution":{"dtm":"Contains Irish Public Sector Data (Geological Survey) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence","landcover":"© Tailte Éireann and the Environmental Protection Agency, National Land Cover 2018, CC BY 4.0","licence":"https://creativecommons.org/licenses/by/4.0/","derivation":"lossless native post crop/chunk compression and centre-point categorical rasterization; no extrapolation, invented height, resampling, or source colour photograph claim"},"source_only_not_playable_or_rendered_qualification":True}
 require(height.size==10400481 and len(used)==6 and launch["landcover_class"]=="Improved Grassland" and launch["height_m"]==209.63999938964844,"exact selected data shape and actual launch post")
 print(json.dumps(manifest,indent=2,sort_keys=True,allow_nan=False),flush=True)
 if a.audit_only:return 0
 out=a.out;out.mkdir(parents=True,exist_ok=False)
 # Independent class raster for inspection, not needed by runtime pack.
 ds=gdal.GetDriverByName("GTiff").Create(str(out/"landcover-native-posts.tif"),W,H,1,gdal.GDT_Byte,options=["COMPRESS=DEFLATE","PREDICTOR=2","TILED=YES"])
 ds.SetGeoTransform(gt);ds.SetProjection(wkt);ds.GetRasterBand(1).WriteArray(classes);ds.FlushCache();ds=None
 ds=gdal.Open(str(out/"landcover-native-posts.tif"),gdal.GA_ReadOnly)
 require(tuple(ds.GetGeoTransform())==gt and sha(ds.ReadAsArray().tobytes(order="C"))==cs,"exact class raster readback");ds=None
 tiles,shards=pack_tiles(out,height,classes)
 verify_pack(out,tiles,shards,hs,cs)
 manifest["tiles"]=tiles;manifest["shards"]=shards;manifest["verified_round_trip_shared_endpoints"]=True
 manifest["class_raster_geotiff"]={"file":"landcover-native-posts.tif","sha256":digest(out/"landcover-native-posts.tif"),"bytes":(out/"landcover-native-posts.tif").stat().st_size}
 manifest["total_compressed_shard_bytes"]=sum(s["bytes"] for s in shards)
 # Preserve exact original source attribution receipts in an independently
 # reviewable package; no huge original TIFF/archive copies.
 info=out/"source-receipts";info.mkdir()
 for rel in PIN:
  dst=info/pathlib.Path(rel).name;require(not dst.exists(),"receipt name unique");shutil.copyfile(a.source/rel,dst)
 for r in receipts["source_receipts"]:
  for item in r["licenses"]:
   src=a.source/"exact-crops-v1"/item["file"];shutil.copyfile(src,info/item["file"])
 (out/"ATTRIBUTION.txt").write_text(manifest["attribution"]["dtm"]+"\n"+manifest["attribution"]["landcover"]+"\n"+manifest["attribution"]["licence"]+"\n"+manifest["attribution"]["derivation"]+"\n",encoding="utf-8")
 (out/"manifest.json").write_text(json.dumps(manifest,indent=2,sort_keys=True,allow_nan=False)+"\n",encoding="utf-8")
 print("ACTUAL PACK",len(tiles),"tiles",len(shards),"shards",manifest["total_compressed_shard_bytes"],"bytes; full unique native posts and classes bit-exact",flush=True)
 return 0
if __name__=="__main__":raise SystemExit(main())
