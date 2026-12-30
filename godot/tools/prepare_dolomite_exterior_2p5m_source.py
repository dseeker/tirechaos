#!/usr/bin/env python3
"""Regenerate exact Float32 regional 2.5m source patches; no network.
Requires GDAL and NumPy. Original source GeoTIFFs in the source archive.
"""
import argparse,pathlib,json,hashlib,zlib,math
from osgeo import gdal,osr
P=argparse.ArgumentParser();P.add_argument("--archive",type=pathlib.Path,required=True);P.add_argument("--out",type=pathlib.Path,required=True);A=P.parse_args();p=A.archive;d=A.out;d.mkdir(parents=True,exist_ok=True)
acq=json.loads((p/"actual-acquisition.json").read_text());proof=json.loads((p/"actual-source-relief-proof.json").read_text())
E=697539.5000008999;N=5154144.999878633;rows=[]
assert hashlib.sha256((p/"describe-coverage.xml").read_bytes()).hexdigest()==proof["actual_describe_coverage_sha256"]
for q in acq:
 name=q["name"];f=p/(name+".tif");assert hashlib.sha256(f.read_bytes()).hexdigest()==q["sha256"]
 ds=gdal.Open(str(f));b=ds.GetRasterBand(1);a=b.ReadAsArray().astype("<f4");t=ds.GetGeoTransform();crs=osr.SpatialReference(wkt=ds.GetProjection())
 assert a.shape==(256,256) and crs.GetAuthorityCode(None)=="25832" and t[1]==2.5 and t[5]==-2.5 and (a!=-9999).all()
 raw=a.tobytes();packed=zlib.compress(raw,9);out=d/(name+"_f32.deflate.bin");out.write_bytes(packed)
 x0=t[0]+1.25-E;z0=N-(t[3]-1.25);x1=x0+255*2.5;z1=z0+255*2.5
 rect=[math.ceil(x0/40)*40,math.ceil(z0/40)*40,math.floor(x1/40)*40,math.floor(z1/40)*40]
 rows.append({"name":name,"source_tiff_sha256":q["sha256"],"source_tiff_bytes":q["bytes"],"official_url":q["url"],"horizontal_crs":"EPSG:25832","actual_source_geotransform":list(t),"source_world_center_origin_xz":[x0,z0],"dimensions":[256,256],"spacing_m":2.5,"aligned_visual_patch_bounds_xz":rect,"valid_pixels":65536,"raw_float32_bytes":len(raw),"raw_sha256":hashlib.sha256(raw).hexdigest(),"packed_file":out.name,"packed_bytes":len(packed),"packed_sha256":hashlib.sha256(packed).hexdigest(),"actual_source_absolute_height_range_m":[float(a.min()),float(a.max())]})
m={"schema":1,"source":"Provincia Autonoma di Bolzano / Autonome Provinz Bozen official public 2.5m DTM","license":"CC0 1.0","license_url":"https://creativecommons.org/publicdomain/zero/1.0/","official_metadata":proof["official_metadata"],"official_describe_coverage_sha256":proof["actual_describe_coverage_sha256"],"source_vertical_claim":proof["source_vertical_claim"],"source_epoch":proof["source_epoch"],"source_credit":"Provincia Autonoma di Bolzano / Autonome Provinz Bozen, official DTM 2.5m historical LiDAR terrain","world_anchor_e_n":[E,N],"datum_offset_m":900.0,"source_storage":"original numeric absolute elevation, little-endian Float32 deflate level9, no resample, no vertical shift","scope":"three actual source raster patches; later visual-only exterior pilot, no physical terrain or runtime in archive","patches":rows}
(d/"manifest.json").write_text(json.dumps(m,indent=2,sort_keys=True)+"\n")
print(hashlib.sha256((d/"manifest.json").read_bytes()).hexdigest())
