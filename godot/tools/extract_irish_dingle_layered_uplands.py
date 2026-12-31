#!/usr/bin/env python3
"""Exact native all-land Copernicus Dingle source crop for surrounding uplift."""
from pathlib import Path
import argparse,base64,gzip,hashlib,json
from osgeo import gdal
import numpy as np
TILE='Copernicus_DSM_COG_10_N52_00_W011_00_DEM'
URL=f'https://copernicus-dem-30m.s3.amazonaws.com/{TILE}/{TILE}.tif'
SOURCE_SHA='7437dfedda4c3d1cfa39f628316daba2449bff69781fe2fe3cdf122ee209e3ec'
CROP=(1720,2787,233,227);CENTER=(1836,2900)
METRES_LAT=111270.6758715427;METRES_LON=68409.89003473327
AXIS_ROTATION_DEG=180;EXTRA=2624
ATTRIBUTION='produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved'
DISCLAIMER='The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.'
def sha(b):return hashlib.sha256(b).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();raw=a.source.read_bytes();assert sha(raw)==SOURCE_SHA
 gdal.UseExceptions();ds=gdal.Open(str(a.source));gt=ds.GetGeoTransform();assert ds.GetSpatialRef().GetAuthorityCode(None)=='4326' and (ds.RasterXSize,ds.RasterYSize)==(2400,3600);band=ds.GetRasterBand(1);assert gdal.GetDataTypeName(band.DataType)=='Float32'
 x,y,w,h=CROP;v=band.ReadAsArray(x,y,w,h).astype('<f4');mask=band.GetMaskBand().ReadAsArray(x,y,w,h);assert v.shape==(h,w) and np.all(np.isfinite(v)) and np.all(v>0) and np.all(mask>0)
 center=CENTER[0]-x,CENTER[1]-y;assert center==(116,113);peak=tuple(int(i) for i in np.unravel_index(v.argmax(),v.shape));edge=min(peak[0],peak[1],h-1-peak[0],w-1-peak[1]);assert edge>=30
 b=v.tobytes(order='C');packed=gzip.compress(b,compresslevel=9,mtime=0);assert gzip.decompress(packed)==b
 lon0=gt[0]+(x+.5)*gt[1];lat0=gt[3]+(y+.5)*gt[5];center_lon=gt[0]+(CENTER[0]+.5)*gt[1];center_lat=gt[3]+(CENTER[1]+.5)*gt[5]
 a.out.mkdir(parents=True,exist_ok=True);out=a.out/'dingle_layered_uplands.tres'
 out.write_text('[gd_resource type="Resource" format=3]\n\n[resource]\n'+f'metadata/width = {w}\nmetadata/height = {h}\nmetadata/raw_sha256 = "{sha(b)}"\nmetadata/gzip_float32_le = "{base64.b64encode(packed).decode()}"\n',encoding='utf-8')
 manifest={'schema':1,'dataset':'Copernicus WorldDEM-30 GLO-30 public 2021 release, edited DSM (not bare earth DTM)','license_url':'https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf','attribution':ATTRIBUTION,'disclaimer':DISCLAIMER,'source_url':URL,'source_sha256':SOURCE_SHA,'source_bytes':len(raw),'source_geotransform':list(gt),'source_projection_epsg':4326,'source_vertical_reference':'EGM2008 geoid heights, metre','source_dtype':'Float32','source_raster_size':[2400,3600],'source_nodata':band.GetNoDataValue(),'crop_source_xywh':[x,y,w,h],'crop_top_left_pixel_center_lon_lat':[lon0,lat0],'crop_native_posts':int(v.size),'crop_missing':0,'crop_mask_valid':int(np.count_nonzero(mask)),'crop_min_max_m':[float(v.min()),float(v.max())],'raw_float32_le_sha256':sha(b),'gzip_sha256':sha(packed),'resource_sha256':sha(out.read_bytes()),'source_center_lat_lon':[center_lat,center_lon],'source_center_pixel':list(CENTER),'source_center_crop_pixel':list(center),'source_peak_crop_yx':list(peak),'source_peak_edge_posts':edge,'local_enu_metres_per_degree_lat_lon':[METRES_LAT,METRES_LON],'game_world_center_xz':[560,0],'game_world_source_axes_rotation_deg':AXIS_ROTATION_DEG,'native_local_spacing_m':[METRES_LON*gt[1],-METRES_LAT*gt[5]],'visual_only':True,'vertical_gain':.55,'vertical_offset_m':8.,'horizontal_scale':'1:1 local affine WGS84 tangent-plane approximation with 180 degree geographic orientation; no upsampled posts treated as original data','outer_extra_m':EXTRA,'visual_rect_m':[6688,6208]}
 (a.out/'SOURCE-MANIFEST.json').write_text(json.dumps(manifest,indent=2,sort_keys=True)+'\n',encoding='utf-8');print(json.dumps(manifest,indent=2,sort_keys=True))
if __name__=='__main__':main()
