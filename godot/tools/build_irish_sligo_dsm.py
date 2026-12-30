#!/usr/bin/env python3
"""Read six already-preserved official 2017 GSI DSM ZIP members losslessly.
No network, no source modification, no giant TIFF extraction, no resample,
no synthetic building/tree geometry. The exact DTM and class lattice are
independently reconstructed from previously verified source receipts.
Requires /usr/bin/python3 GDAL/NumPy. Fresh output dir only.
"""
import argparse,hashlib,importlib.util,json,math,os,pathlib,shutil,sys,zipfile,zlib
import numpy as np
from osgeo import gdal,osr
gdal.UseExceptions()
sys.dont_write_bytecode=True
DTM_SCRIPT_SHA="29f7cb1b9397cb8252f8883c62540d2475500dec2a0a9442ae6667cbf0468475"
PACK_SCRIPT_SHA="21398f10ed2c78e5c884ee71a4e94ee7770cece84bd52e9d3b30678d835c33ed"
PACK_SHA="b155ead3d175a2033d6327279b8e38acf4b7418c5279e89734d16df9769abf15"
DTM_SHA="012e1a15618ad1b0d5cf65cd19c2140d63f7b6c4e7e36689a3c560bfe67ba8cb"
CLASS_SHA="b20f4bd072c5c485f4eb7b76ccc5516dde21ab7aba9e9fc522d29e9c56ce00fb"
HEADER_SHA="e27da98ff38591e8f379be98a9c4bebc2d43b9773ab1953f404043190c34e247"
NODATA=-9999.
OWNERS={
 "P_578812":("f3bfef8f",5328152),
 "P_578814":("23fc439a",11050626),
 "P_578816":("168c4043",12979614),
 "P_580812":("c32b55b2",12102142),
 "P_580814":("d1eb40fe",12222795),
 "P_580816":("687e5ac1",12639443)
}
def digest(path):
 h=hashlib.sha256()
 with path.open("rb") as f:
  for b in iter(lambda:f.read(1<<20),b""):h.update(b)
 return h.hexdigest()
def sha(b):return hashlib.sha256(b).hexdigest()
def need(ok,message):
 if not ok:raise RuntimeError(message)
def load_module(name,path,pin):
 need(digest(path)==pin,"exact reviewed helper "+str(path))
 spec=importlib.util.spec_from_file_location(name,path);mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod
def dump(path,obj):path.write_text(json.dumps(obj,sort_keys=True,indent=2,allow_nan=False)+"\n")
def valid(a):return np.isfinite(a)&(a!=NODATA)
def summary(a):
 v=valid(a);b=a[v]
 return {"posts":int(a.size),"valid":int(v.sum()),"nodata":int((~v).sum()),"min_m":float(b.min()) if b.size else None,"max_m":float(b.max()) if b.size else None}
def extract(source,owner,archive_dir,out,s):
 name=source["name"];archive=archive_dir/(name+".zip")
 need(digest(archive)==owner["archive_sha256"] and archive.stat().st_size==source["length"],"exact preserved original official ZIP "+name)
 core,crop=s.crop_window(source["source_bounds_itm"]);c0,r0,c1,r1=crop
 width,height=c1-c0,r1-r0
 member=f"{name}/DSM/{name}.tif"
 crc_expect,compressed=OWNERS[name]
 output=out/(name+"-dsm-crop.f32")
 sha_all=hashlib.sha256();crc=0;written=0
 with zipfile.ZipFile(archive) as z:
  need(len(z.namelist())==len(set(z.namelist())),"unique official ZIP member names")
  info=z.getinfo(member)
  need(info.file_size==s.RAW and info.compress_size==compressed and info.CRC==int(crc_expect,16) and info.compress_type==zipfile.ZIP_DEFLATED and info.flag_bits==0,"exact official DSM member metadata "+name)
  licenses=[]
  for q in source["entries"]:
   if not q["member"].endswith(".txt"):continue
   zi=z.getinfo(q["member"]);b=z.read(zi)
   need(zi.CRC==int(q["crc32"],16) and zlib.crc32(b)&0xffffffff==zi.CRC and len(b)==q["uncompressed_bytes"],"exact official attribution "+name)
   licenses.append({"member":q["member"],"sha256":sha(b),"bytes":len(b)})
  with z.open(info) as f,output.open("xb") as o:
   header=f.read(s.START);meta=s.tiff_header(header)
   need(meta["header_sha256"]==HEADER_SHA,"exact DSM and DTM original header, CRS, affine "+name)
   sha_all.update(header);crc=zlib.crc32(header,crc);pos=len(header)
   lo=s.START+r0*s.STRIP+c0*4;hi=s.START+(r1-1)*s.STRIP+c1*4
   while pos<s.RAW:
    b=f.read(min(1<<20,s.RAW-pos))
    need(0<len(b)<=1<<20,"complete actual source DSM stream")
    end=pos+len(b);sha_all.update(b);crc=zlib.crc32(b,crc)
    if end>lo and pos<hi:
     top=max(r0,(max(pos,lo)-s.START)//s.STRIP)
     bottom=min(r1-1,(min(end,hi)-1-s.START)//s.STRIP)
     for row in range(top,bottom+1):
      a=max(pos,s.START+row*s.STRIP+c0*4);v=min(end,s.START+row*s.STRIP+c1*4)
      if a<v:o.write(b[a-pos:v-pos]);written+=v-a
    pos=end
   need(f.read(1)==b"" and pos==s.RAW and crc&0xffffffff==info.CRC,"full uncompressed official DSM CRC/size "+name)
 need(written==width*height*4 and output.stat().st_size==written and written<17_000_000,"lossless bounded source crop")
 a=np.memmap(output,dtype="<f4",mode="r",shape=(height,width))
 need(np.isfinite(a).all(),"source DSM contains nonfinite samples other than explicit nodata")
 rec={"source":name,"archive_sha256":owner["archive_sha256"],"official_url":source["url"],"capture_date":source["capture_date"],"archive_last_modified":source["last_modified"],"source_owner":source["owner"],"licences":licenses,"source_product":"DSM exact sibling of original DTM","actual_tiff":meta,"source_original_tiff_full_bytes":pos,"source_original_tiff_full_sha256":sha_all.hexdigest(),"source_original_tiff_crc32":crc_expect,"source_original_tiff_compressed_bytes":compressed,"source_core_global_indices":list(core),"source_crop_global_indices":list(crop),"source_crop_dimensions":[width,height],"crop_raw_file":output.name,"crop_raw_bytes":written,"crop_raw_sha256":digest(output),"crop_stats":summary(a)}
 dump(out/(name+"-dsm-receipt.json"),rec)
 print(name,"full DSM CRC/SHA and native source crop",rec["crop_stats"],flush=True)
 return rec,a
def overlap(records):
 rows=[]
 for i,(r,a) in enumerate(records):
  ac0,ar0,ac1,ar1=r["source_crop_global_indices"]
  for q,b in records[i+1:]:
   bc0,br0,bc1,br1=q["source_crop_global_indices"]
   c0,r0,c1,r1=max(ac0,bc0),max(ar0,br0),min(ac1,bc1),min(ar1,br1)
   if c0>=c1 or r0>=r1:continue
   av=a[r0-ar0:r1-ar0,c0-ac0:c1-ac0];bv=b[r0-br0:r1-br0,c0-bc0:c1-bc0]
   va,vb=valid(av),valid(bv);both=va&vb
   unequal=both&(av.view("<u4")!=bv.view("<u4"))
   rows.append({"a":r["source"],"b":q["source"],"global_half_open":[c0,r0,c1,r1],"posts":int(av.size),"both_valid":int(both.sum()),"a_only_valid":int((va&~vb).sum()),"b_only_valid":int((vb&~va).sum()),"both_nodata":int((~va&~vb).sum()),"both_valid_bitwise_mismatch":int(unequal.sum()),"max_absolute_difference_m":float(np.max(np.abs(av[both]-bv[both]))) if both.any() else None})
 return rows
def write_tiff(path,a,gt,nodata,gtype):
 ds=gdal.GetDriverByName("GTiff").Create(str(path),a.shape[1],a.shape[0],1,gtype,options=["COMPRESS=DEFLATE","PREDICTOR=3","TILED=YES"])
 ds.SetGeoTransform(gt);srs=osr.SpatialReference();srs.ImportFromEPSG(2157);ds.SetProjection(srs.ExportToWkt())
 band=ds.GetRasterBand(1);band.SetNoDataValue(nodata);band.WriteArray(a);band.FlushCache();ds.FlushCache();band=None;ds=None
 ds=gdal.Open(str(path),gdal.GA_ReadOnly)
 need(tuple(ds.GetGeoTransform())==tuple(gt) and ds.GetRasterBand(1).GetNoDataValue()==nodata and ds.RasterXSize==a.shape[1] and ds.RasterYSize==a.shape[0],"derived raster exact affine/dimensions")
 srs=osr.SpatialReference(wkt=ds.GetProjection());need(srs.GetAuthorityCode(None)=="2157","derived raster exact EPSG")
 h=hashlib.sha256()
 for j in range(0,a.shape[0],64):
  b=ds.GetRasterBand(1).ReadAsArray(0,j,a.shape[1],min(64,a.shape[0]-j)).astype(a.dtype,copy=False)
  h.update(b.tobytes(order="C"))
 ds=None
 need(h.hexdigest()==sha(a.tobytes(order="C")),"derived raster bit-exact round trip")
 return {"file":path.name,"bytes":path.stat().st_size,"file_sha256":digest(path),"raw_sha256":h.hexdigest(),"encoding":str(a.dtype),"nodata":nodata}
def main():
 ap=argparse.ArgumentParser();ap.add_argument("source",type=pathlib.Path);ap.add_argument("pack",type=pathlib.Path);ap.add_argument("out",type=pathlib.Path);args=ap.parse_args()
 base=args.source.resolve();pack=args.pack.resolve();out=args.out.resolve()
 need(base.is_dir() and pack.is_dir() and not out.exists() and out not in [base,pack] and base not in out.parents and pack not in out.parents,"fresh independent output only")
 need(shutil.disk_usage(out.parent).free>=300*1024*1024,"bounded output storage")
 need(digest(pack/"manifest.json")==PACK_SHA,"exact source lattice pack manifest")
 p=json.loads((pack/"manifest.json").read_bytes());owners={q["source"]:q for q in p["selected_source_core_owners"]}
 need(set(owners)==set(OWNERS),"exact six original selected core owners")
 s=load_module("pinned_stream_dtm",base/"stream_sligo_dtm.py",DTM_SCRIPT_SHA)
 b=load_module("pinned_build_dtm",base/"build_irish_sligo_native_pack.py",PACK_SCRIPT_SHA)
 for rel,pin in b.PIN.items():need(digest(base/rel)==pin,"exact original source receipt "+rel)
 need(p["native_grid"]["global_half_open"]==[11478,12829,13719,17470] and p["native_grid"]["posts"]==[2241,4641],"exact selected native lattice")
 dtm,dtm_used,dtm_receipt=b.load_height(base)
 need(sha(dtm.tobytes(order="C"))==DTM_SHA and dtm_used==p["selected_source_core_owners"],"same exact original terrain source and owners")
 class_data=p["class_raster_geotiff"];class_path=pack/class_data["file"]
 need(digest(class_path)==class_data["sha256"] and class_path.stat().st_size==class_data["bytes"],"exact official landcover categorical raster")
 ds=gdal.Open(str(class_path),gdal.GA_ReadOnly);gt=tuple(ds.GetGeoTransform())
 need(gt==tuple(p["native_grid"]["source_pixel_edge_geotransform"]),"class raster source affine")
 classes=ds.ReadAsArray().astype("u1",copy=False);ds=None
 need(classes.shape==dtm.shape and sha(classes.tobytes(order="C"))==CLASS_SHA and np.all((classes>=1)&(classes<=22)),"exact complete official categories")
 out.mkdir();records=[]
 try:
  sources={q["name"]:q for q in s.SOURCE}
  for name in sorted(owners):records.append(extract(sources[name],owners[name],base/"official-zips",out,s))
  overlaps=overlap(records);dump(out/"actual-dsm-overlaps.json",overlaps)
  need(len(overlaps)==11 and all(q["both_valid_bitwise_mismatch"]==0 for q in overlaps),"actual DSM overlapping valid source samples differ; refuse automatic combination")
  C0,R0,C1,R1=p["native_grid"]["global_half_open"]
  dsm=np.full(dtm.shape,NODATA,dtype="<f4");ownership=np.zeros(dtm.shape,dtype="u1")
  selected=[]
  for rec,a in records:
   owner=owners[rec["source"]];x0,y0,x1,y1=owner["selected_global_indices_half_open"];ac0,ar0,ac1,ar1=rec["source_crop_global_indices"]
   need(ac0<=x0<x1<=ac1 and ar0<=y0<y1<=ar1,"source owner exact measured subset")
   sl=(slice(y0-R0,y1-R0),slice(x0-C0,x1-C0));part=a[y0-ar0:y1-ar0,x0-ac0:x1-ac0]
   need(not ownership[sl].any(),"unique original owner per post");ownership[sl]=1;dsm[sl]=part
   selected.append({"owner":rec["source"],"global_half_open":[x0,y0,x1,y1],"raw_dsm_sha256":sha(part.tobytes(order="C")),"stats":summary(part)})
  need(ownership.all() and dtm.shape==dsm.shape and valid(dtm).all(),"same all original selected owner positions, without fill")
  good=valid(dsm)&valid(dtm)
  delta=np.full(dtm.shape,NODATA,dtype="<f8")
  # Preserve true signed difference; no nodata propagation as a real value,
  # no zero clamp, interpolation, feature identification or guessed height.
  delta[good]=dsm[good].astype(np.float64)-dtm[good].astype(np.float64)
  stats={}
  for k in range(1,23):
   mask=classes==k;v=good&mask;x=delta[v]
   stats[str(k)]={"name":p["landcover"]["class_codes"][str(k)],"post_count":int(mask.sum()),"both_measured":int(v.sum()),"missing_dsm":int((mask&~good).sum()),"negative_delta_posts":int((x<0).sum()),"zero_delta_posts":int((x==0).sum()),"positive_half_m_posts":int((x>=.5).sum()),"positive_2m_posts":int((x>=2).sum()),"positive_5m_posts":int((x>=5).sum()),"positive_10m_posts":int((x>=10).sum()),"min_m":float(x.min()) if x.size else None,"max_m":float(x.max()) if x.size else None,"quantiles_m":[float(y) for y in np.quantile(x,[.1,.5,.9,.99])] if x.size else None}
  outputs={"source_dsm":write_tiff(out/"sligo-native-dsm.tif",dsm,gt,NODATA,gdal.GDT_Float32),"signed_surface_minus_terrain":write_tiff(out/"sligo-native-dsm-minus-dtm.tif",delta,gt,NODATA,gdal.GDT_Float64)}
  report={"schema":"irish_sligo_same_survey_dsm_dtm_v1","source_only_not_topology_or_gameplay":True,"epsg":2157,"capture_date":"Oct 2017 DSM and DTM; circa 2018 landcover","source_pack_sha256":PACK_SHA,"exact_dtm_grid_sha256":DTM_SHA,"exact_class_grid_sha256":CLASS_SHA,"source_pixel_edge_geotransform":list(gt),"native_global_half_open":[C0,R0,C1,R1],"native_posts":[dsm.shape[1],dsm.shape[0]],"selected_owner_rows":selected,"actual_source_receipts":[r for r,a in records],"actual_overlap_checks":overlaps,"coverage":{"original_owner_posts":int(ownership.sum()),"valid_DTM":int(valid(dtm).sum()),"valid_DSM":int(valid(dsm).sum()),"both_valid":int(good.sum()),"DSM_missing":int((~good).sum()),"no_fill_or_resample":True,"negative_delta":int((delta[good]<0).sum()),"signed_difference_exact_float64":True},"class_observed_surface_deltas":stats,"outputs":outputs,"licence":s.SOURCE_CREDIT,"interpretation":"DSM includes canopy, roofs, other objects and acquisition artifacts. NLC class area is not an individual tree/building footprint or species. Signed differences retained without clamp. No inferred topology or physics bodies."}
  dump(out/"actual-dsm-source-report.json",report)
  need(sum(p.stat().st_size for p in out.iterdir() if p.is_file())<200_000_000,"bounded total persisted output")
  print("SLIGO_DSM_SOURCE_RESULT",report["coverage"],outputs,flush=True)
 except BaseException as e:
  dump(out/"failure.json",{"failure":str(e),"completed_owners":[r["source"] for r,a in records]});raise
if __name__=="__main__":main()
