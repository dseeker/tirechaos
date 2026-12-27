#!/usr/bin/env python3
"""Package genuine Tajogaite 2024 survey for the optional native game preview.
Requires GDAL + NumPy. Original DSM and PNOA2024 WMS JPEG inputs are pinned.
No void filling, synthetic terrain, vertical exaggeration, or photo redraw.
"""
import argparse, hashlib, json, pathlib, zlib
from osgeo import gdal
import numpy as np
DS_URL="https://opentopography.s3.sdsc.edu/dataspace/OTDS.022026.4083.6/raster/Tajogaite_cone_2024_07_DSM_20cm.tif"
ORTHO_URL="https://www.ign.es/wms/pnoa-historico?SERVICE=WMS&VERSION=1.1.1&REQUEST=GetMap&LAYERS=PNOA2024&STYLES=&SRS=EPSG:4083&BBOX=218900.634,3168160.28,220077.704,3169091.611&WIDTH=3924&HEIGHT=3104&FORMAT=image/jpeg"
SOURCE_SHA="8d96fb8d9eeaba259081aca8da329fee622aba5debed0a727176d3ef1e9915f9"
PHOTO_SHA="912741c8c52661bf58138f81722b14b669755a148b8d03f62307fb5f089f9b9a"
def sha(b):return hashlib.sha256(b).hexdigest()
def file_sha(p):
 with open(p,"rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def main():
 ap=argparse.ArgumentParser();ap.add_argument("source");ap.add_argument("ortho");ap.add_argument("dest");args=ap.parse_args()
 src=pathlib.Path(args.source); photograph=pathlib.Path(args.ortho); out=pathlib.Path(args.dest);out.mkdir(parents=True,exist_ok=True)
 assert file_sha(src)==SOURCE_SHA and file_sha(photograph)==PHOTO_SHA
 gdal.UseExceptions()
 ds=gdal.Open(str(src));assert ds.GetGeoTransform()[1]>0 and ds.GetGeoTransform()[5]<0
 # Resample measured heights to exact 1-metre-spaced world posts. Pixel
 # centers are 218900.5 + col, 3169091.5 - row. Void flags remain void.
 grid=gdal.Warp("", ds,format="MEM", outputBounds=(218900,3168159,220078,3169092),xRes=1,yRes=1,resampleAlg="bilinear",dstNodata=-9999.,outputType=gdal.GDT_Float32)
 a=np.asarray(grid.ReadAsArray(),dtype="<f4")
 assert a.shape==(933,1178) and np.isfinite(a).all()
 ok=a!=-9999.; assert np.all((a[ok]>700)&(a[ok]<1100))
 # Rotated northing/easting basis: +x west, +z north, both metre units.
 # Full playable rectangle 5x3 cells of 160 m; border margins measured.
 playable=a[230:711,190:991]
 assert playable.shape==(481,801) and np.all(playable!=-9999.)
 eligible=np.asarray(ok,dtype=np.uint8)
 chunks=[];data_bytes=a.tobytes()
 for i,first in enumerate(range(0,a.shape[0],96)):
  raw=a[first:first+96].tobytes(); packed=zlib.compress(raw,9)
  filename=f"survey_{i:02d}.bin"; (out/filename).write_bytes(packed)
  chunks.append(dict(file=filename,first_row=first,rows=min(96,a.shape[0]-first),raw_bytes=len(raw),compressed_sha256=sha(packed),raw_sha256=sha(raw)))
 # Exact WMS JPEG bytes, not a resampled/generated game screenshot.
 photo=photograph.read_bytes(); (out/"pnoa2024.bin").write_bytes(photo)
 m=dict(schema=1,identity="Tajogaite cone, Cumbre Vieja, La Palma, Spain — July 2024 historical surface, fictional game heat",
 source=dict(dataset="OTDS.022026.4083.6",doi="10.5069/G9M61HHW",url=DS_URL,sha256=SOURCE_SHA,license="CC BY 4.0",citation="Civico, R., Ortega-Ramos, V., Ricci, T. (2026). Tajogaite cone (La Palma, Spain) SfM DSM - July 2024. Distributed by OpenTopography.",survey_date="2024-07-18",horizontal_crs="EPSG:4083",vertical_datum="EGM08-REDNAP Canarias",original_pixel_metres=ds.GetGeoTransform()[1],original_shape=[ds.RasterXSize,ds.RasterYSize],source_geotransform=list(ds.GetGeoTransform())),
 photo=dict(provider="IGN España / PNOA 2024 / Sistema Cartográfico Nacional",service_url=ORTHO_URL,sha256=PHOTO_SHA,license="CC BY 4.0",year=2024,exact_capture_day="not established; do not claim matched-flight",native_resolution_m=.2,requested_gsd_m=.30,size=[3924,3104],bbox_epsg4083=[218900.634,3168160.28,220077.704,3169091.611]),
 width=a.shape[1],height=a.shape[0],sample_spacing_m=1.,grid_easting_northing_first_center=[218900.5,3169091.5],origin_grid_col_row=[848,470],world_origin_easting_northing=[219748.5,3168621.5],world_axes="east = origin_easting - world_x; north = origin_northing + world_z",resampling="GDAL bilinear from original 20.0114 cm measured DSM to exact 1 m centers; no void fill; no smoothing beyond resample",nodata=-9999.,raw_sha256=sha(data_bytes),valid_posts=int(ok.sum()),nodata_posts=int((~ok).sum()),
 physical_bounds_world=[-142,658,-240,240],physical_posts=int(playable.size),physical_spacing_m=1.,height_datum_offset_m=700.,physical_min_max_m=[float(playable.min()),float(playable.max())],launch_source_m=float(a[470,860]),chunks=chunks,authored_hazards_not_survey=True)
 (out/"manifest.json").write_text(json.dumps(m,indent=2)+"\n")
 print(json.dumps({k:m[k] for k in ["width","height","valid_posts","nodata_posts","physical_posts","physical_min_max_m","launch_source_m","raw_sha256"]},indent=2))
 print("chunk bytes",[(x["file"],(out/x["file"]).stat().st_size) for x in chunks])
if __name__=="__main__":main()
