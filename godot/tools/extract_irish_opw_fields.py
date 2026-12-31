#!/usr/bin/env python3
"""Reproduce the exact complete OPW LiDAR field crops; no NoData interpolation."""
import argparse, base64, gzip, hashlib, json
from pathlib import Path
import urllib.request
import numpy as np
from osgeo import gdal

BASE = "https://s3.eu-west-1.amazonaws.com/catalogue.floodinfo.opw/1868_nfdtm_deliverables/"
# Name, survey folder, original tile, exact SHA256, x/y/w/h source pixels,
# 1:1 lower world X/Z of pixel-center rectangle, source transpose, vertical gain.
SOURCES = [
 ("suir_a","2007_04_suir","213000_119000","c6f9bf42a95b128faed47f35aecf42eb80bf7a3bf61ca9d15bb349f59369c30f", (335,92,140,140), (128,-220),False,0.90),
 ("suir_b","2007_04_suir","244000_116000","15e5540fa6092dd80d869ac242a08462329a8247b41e399bfb8cffe6f805f13d", (55,297,240,180), (326,-220),False,0.75),
 ("suir_c","2007_04_suir","245000_116000","4f4fc35e1fe6267156b9fd44d66f8d91a08fe73ab7798dfa019e4fb8f4231f0d", (170,175,180,240), (188,-10),True,0.90),
 ("west_e","2007_02_west","122000_258000","be1effd0da535f8e93d484a95a3b1f894b8eb77e87f247eb61b58aa1d20f4977", (9,323,100,100), (160,70),False,0.85),
 ("donegal_f","2008_06_donegal","228000_394000","a2a1ed5e2f1ba9d81e7d060fc9b40e5303f382a3b6c545d1abf59a9cad85bb2b", (229,130,100,180), (500,58),True,1.00),
]
LICENSE = "Contains Irish Public Sector Data (Office of Public Works) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence."
PORTAL = "https://www.floodinfo.ie/open-spatial-data-portal/aerial-survey-imagery-data-finder/"
WFS = "https://www.floodinfo.ie/geoserver/wfs?service=WFS&version=1.0.0&request=GetFeature&typeName=geoset:floodmaps_nationalfloodplaindtmproject&outputFormat=application/json"
def sha(data): return hashlib.sha256(data).hexdigest()
def main():
 parser=argparse.ArgumentParser()
 parser.add_argument("--out",type=Path,required=True)
 parser.add_argument("--raw-dir",type=Path)
 args=parser.parse_args()
 args.out.mkdir(parents=True,exist_ok=True)
 if args.raw_dir: args.raw_dir.mkdir(parents=True,exist_ok=True)
 manifest={"schema":1,"license":"CC BY 4.0","attribution":LICENSE,"source_catalog":PORTAL,"source_feature_index":WFS,"dataset":"National Floodplain DTM (NFDTM) Project 2006-2010; bare earth, ING EPSG:29903 & OSGM02 vertical datum, metres","native_pixel_spacing_m":2,"note":"All source cells complete. Actual cropped raw elevations encoded losslessly in integer centimeters, no synthesized NoData; game is a geographically inspired 1:1 horizontal composite, with fitted-plane removal and restrained vertical adaptation. No claim these sites are Sligo or entire terrain real survey.","patches":[]}
 for name,folder,tile,expected,crop,origin,transpose,gain in SOURCES:
  url=BASE+folder+"/dtm/ing/osgm02/2000/"+tile+".tif"
  local=args.raw_dir/(name+"_"+tile+".tif") if args.raw_dir else None
  raw=local.read_bytes() if local and local.exists() else urllib.request.urlopen(url,timeout=60).read()
  assert sha(raw)==expected,(name,sha(raw))
  if local and not local.exists():local.write_bytes(raw)
  path="/vsimem/"+name+".tif"
  gdal.FileFromMemBuffer(path,raw)
  ds=gdal.Open(path);assert ds is not None
  gt=ds.GetGeoTransform();assert gt[1:3]==(2.,0.) and gt[4:]==(0.,-2.)
  assert ds.GetSpatialRef().GetAuthorityCode(None)=="29903"
  band=ds.GetRasterBand(1);nd=band.GetNoDataValue();assert nd==-9999 and gdal.GetDataTypeName(band.DataType)=="Float64"
  x,y,w,h=crop; a=band.ReadAsArray(x,y,w,h).astype(np.float64)
  assert a.shape==(h,w) and np.all(np.isfinite(a)&(a!=nd))
  cm=np.rint(a*100).astype(np.int32);assert np.max(np.abs(a*100-cm))<1e-8
  cm_min=int(cm.min()); encoded=(cm-cm_min).astype("<u2")
  assert np.array_equal(encoded.astype(np.int32)+cm_min,cm)
  payload=encoded.tobytes(order="C"); encoded_sha=sha(payload)
  packed=gzip.compress(payload,compresslevel=9,mtime=0)
  assert gzip.decompress(packed)==payload
  xx,yy=np.meshgrid(np.arange(w)*2.,np.arange(h)*2.)
  X=np.column_stack([np.ones(a.size),xx.ravel(),yy.ravel()])
  plane=np.linalg.lstsq(X,a.ravel(),rcond=None)[0].tolist()
  out=args.out/(name+".tres")
  out.write_text('[gd_resource type="Resource" format=3]\n\n[resource]\n'
    +f'metadata/width = {w}\nmetadata/height = {h}\nmetadata/cm_origin = {cm_min}\n'
    +f'metadata/raw_sha256 = "{encoded_sha}"\n'
    +f'metadata/plane = Vector3({plane[0]:.14f}, {plane[1]:.14f}, {plane[2]:.14f})\n'
    +f'metadata/gzip_cm_le = "{base64.b64encode(packed).decode()}"\n',encoding="utf-8")
  manifest["patches"].append({"name":name,"source_url":url,"source_sha256":expected,"source_bytes":len(raw),"source_raster_size":[ds.RasterXSize,ds.RasterYSize],"source_geotransform":list(gt),"source_projection_epsg":29903,"source_vertical_reference":"OSGM02","source_units":"metres","source_dtype":"Float64","source_nodata":nd,"crop_x_y_w_h":list(crop),"crop_valid":int(a.size),"crop_missing":0,"crop_pixel_centers_bounds_W_N_E_S":[gt[0]+x*2+1,gt[3]-y*2-1,gt[0]+(x+w-1)*2+1,gt[3]-(y+h-1)*2-1],"elevation_min_max_m":[float(a.min()),float(a.max())],"source_row_major_cm_offset_origin":cm_min,"raw_cm_le_sha256":encoded_sha,"payload_gzip_sha256":sha(packed),"resource_sha256":sha(out.read_bytes()),"resource_bytes":out.stat().st_size,"detrend_plane_m":plane,"world_origin_x_z":list(origin),"transpose":transpose,"vertical_gain":gain})
  ds=None;band=None;gdal.Unlink(path)
 (args.out/"SOURCE-MANIFEST.json").write_text(json.dumps(manifest,indent=2,sort_keys=True)+"\n",encoding="utf-8")
 print(json.dumps(manifest,indent=2,sort_keys=True))
if __name__=="__main__":main()
