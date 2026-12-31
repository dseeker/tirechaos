#!/usr/bin/env python3
"""Extract exact native Copernicus DTM/GLO30 DSM posts for the Dingle backdrop."""
from pathlib import Path
import argparse, base64, gzip, hashlib, json
from osgeo import gdal
import numpy as np
TILE="Copernicus_DSM_COG_10_N52_00_W011_00_DEM"
URL=f"https://copernicus-dem-30m.s3.amazonaws.com/{TILE}/{TILE}.tif"
SOURCE_SHA="7437dfedda4c3d1cfa39f628316daba2449bff69781fe2fe3cdf122ee209e3ec"
CROP=(1617,2892,151,157)
LAT=52.175; LON=-10.295
METRES_LAT=111270.6758715427; METRES_LON=68409.89003473327
ATTRIBUTION="produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved"
DISCLAIMER="The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30."
def sha(b):return hashlib.sha256(b).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument("--source",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args()
 raw=a.source.read_bytes();assert sha(raw)==SOURCE_SHA
 gdal.UseExceptions();ds=gdal.Open(str(a.source));gt=ds.GetGeoTransform();assert ds.GetSpatialRef().GetAuthorityCode(None)=="4326"
 assert ds.RasterXSize==2400 and ds.RasterYSize==3600
 x,y,w,h=CROP;band=ds.GetRasterBand(1);assert gdal.GetDataTypeName(band.DataType)=="Float32"
 v=band.ReadAsArray(x,y,w,h).astype("<f4");assert v.shape==(h,w) and np.all(np.isfinite(v)) and np.all(v>0)
 original=v.tobytes(order="C");packed=gzip.compress(original,compresslevel=9,mtime=0);assert gzip.decompress(packed)==original
 # First pixel center, not georeferenced upper-left corner.
 lon0=gt[0]+(x+.5)*gt[1];lat0=gt[3]+(y+.5)*gt[5]
 a.out.mkdir(parents=True,exist_ok=True)
 out=a.out/"dingle_apron.tres"
 out.write_text('[gd_resource type="Resource" format=3]\n\n[resource]\n'
    +f'metadata/width = {w}\nmetadata/height = {h}\nmetadata/raw_sha256 = "{sha(original)}"\n'
    +f'metadata/gzip_float32_le = "{base64.b64encode(packed).decode()}"\n',encoding="utf-8")
 manifest={"schema":1,"dataset":"Copernicus WorldDEM-30 GLO-30 public 2021 release, edited DSM (not bare earth DTM)","license_url":"https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf","attribution":ATTRIBUTION,"disclaimer":DISCLAIMER,"source_url":URL,"source_sha256":SOURCE_SHA,"source_bytes":len(raw),"source_geotransform":list(gt),"source_projection_epsg":4326,"source_vertical_reference":"EGM2008 geoid heights, metre","source_dtype":"Float32","source_raster_size":[2400,3600],"source_nodata":band.GetNoDataValue(),"crop_source_xywh":[x,y,w,h],"crop_top_left_pixel_center_lon_lat":[lon0,lat0],"crop_native_posts":int(v.size),"crop_missing":0,"crop_min_max_m":[float(v.min()),float(v.max())],"raw_float32_le_sha256":sha(original),"gzip_sha256":sha(packed),"resource_sha256":sha(out.read_bytes()),"source_center_lat_lon":[LAT,LON],"local_enu_metres_per_degree_lat_lon":[METRES_LAT,METRES_LON],"game_world_center_xz":[560,0],"game_world_x_positive":"south","game_world_z_positive":"east","native_local_spacing_m":[METRES_LON*gt[1],-METRES_LAT*gt[5]],"visual_only":True,"vertical_gain":0.55,"vertical_offset_m":8.0,"horizontal_scale":"1:1 local affine WGS84 tangent-plane approximation; no upsampled posts treated as original data"}
 (a.out/"SOURCE-MANIFEST.json").write_text(json.dumps(manifest,indent=2,sort_keys=True)+"\n",encoding="utf-8")
 print(json.dumps(manifest,indent=2,sort_keys=True))
if __name__=="__main__":main()
