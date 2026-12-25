#!/usr/bin/env python3
"""Lossless Scottish Phase I measured DTM crop conversion, no resampling.
Requires GDAL Python bindings (e.g. /usr/bin/python3 on Debian) and numpy.
The chosen summit shoulder and play bounds are authored game choices; the
entire measured terrain, actual pixel-center spacing and values are kept."""
import argparse, hashlib, json, zlib
from pathlib import Path
import numpy as np
from osgeo import gdal
parser=argparse.ArgumentParser()
parser.add_argument("crop",type=Path)
parser.add_argument("--out",type=Path,default=Path(__file__).resolve().parents[1]/"assets/elevation/highland_survey")
args=parser.parse_args()
gdal.UseExceptions()
sha=lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
crop_sha=sha(args.crop)
assert crop_sha=="8fc3f407c3967207c71958f3e4a1366836a3e2f46acd0974d70faa33e19934da"
ds=gdal.Open(str(args.crop))
gt=ds.GetGeoTransform();band=ds.GetRasterBand(1)
values=band.ReadAsArray().astype("<f4")
assert values.shape==(2981,2981) and np.isfinite(values).all() and (values!=band.GetNoDataValue()).all()
assert ds.GetSpatialRef().GetAuthorityCode(None)=="27700" and abs(gt[1]+gt[5])<1e-10
step=gt[1]
# This genuine high shoulder has a gentle measured 6m local slope; actual
# downhill opportunities in several different directions. No launch cut.
row,col=2006,1664
launch=float(values[row,col]);datum=70.
world_x=-12.0
origin=[world_x-col*step,-row*step]
launch_en=[gt[0]+(col+.5)*gt[1],gt[3]+(row+.5)*gt[5]]
play_min=[-1280.,-1600.];play_max=[960.,640.]
xs=origin[0]+np.arange(values.shape[1])*step;zs=origin[1]+np.arange(values.shape[0])*step
inside=values[np.ix_((zs>=play_min[1])&(zs<=play_max[1]),(xs>=play_min[0])&(xs<=play_max[0]))]
# Independently choose actual lower measured landmark pockets, not route
# rails. Sample all eight bearings; no claim that every one is reachable.
basins=[]
for sector in range(8):
 theta=sector*np.pi/4
 direction=np.array([np.sin(theta),-np.cos(theta)])
 origin_p=np.array([world_x,0.])
 limit=min((play_max[k]-origin_p[k])/direction[k] if direction[k]>1e-9 else (play_min[k]-origin_p[k])/direction[k] if direction[k]<-1e-9 else 1e9 for k in range(2))
 choices=[]
 for t in np.linspace(.59,.87,18):
  for offset in np.linspace(-np.pi/12,np.pi/12,13):
   p=origin_p+np.array([np.sin(theta+offset),-np.cos(theta+offset)])*limit*t
   c=int(round((p[0]-origin[0])/step));r=int(round((p[1]-origin[1])/step))
   if not (4<=r<values.shape[0]-4 and 4<=c<values.shape[1]-4):continue
   p=np.array([xs[c],zs[r]])
   if not np.all(p>=np.array(play_min)+20) or not np.all(p<=np.array(play_max)-20):continue
   height=float(values[r,c])
   grad=np.hypot((float(values[r,c+3])-float(values[r,c-3]))/(6*step),(float(values[r+3,c])-float(values[r-3,c]))/(6*step))
   if height>launch-85 or grad>.72:continue
   choices.append((height+40*grad,r,c,grad,float(np.linalg.norm(p-origin_p))))
 if choices:
  score,r,c,grad,radius=min(choices)
  basins.append({"sector":sector,"world_xz":[float(xs[c]),float(zs[r])],"source_rc":[r,c],"absolute_elevation_m":float(values[r,c]),"radius_m":radius,"gradient6m":grad})
# Integer-predictive residual + exact float exceptions, same fully verified
# source-preserving format concept as the earlier Schlern DTM. Every source
# float is reconstructed bit-for-bit before writing the compressed data.
cm=np.rint(values.astype(np.float64)*100.).astype("<i4")
recon=(cm.astype(np.float64)/100.).astype("<f4")
invalid=np.flatnonzero(recon.ravel().view("<u4")!=values.ravel().view("<u4"))
exc=np.empty(invalid.size,dtype=[("index","<u4"),("value","<f4")])
exc["index"]=invalid;exc["value"]=values.ravel()[invalid]
recon.ravel()[invalid]=exc["value"]
assert np.array_equal(recon.view("<u4"),values.view("<u4"))
pred=cm.copy();pred[1:,1:]=cm[1:,1:]-cm[:-1,1:]-cm[1:,:-1]+cm[:-1,:-1]
pred[0,1:]=cm[0,1:]-cm[0,:-1];pred[1:,0]=cm[1:,0]-cm[:-1,0]
raw=pred.tobytes()+exc.tobytes();packed=zlib.compress(raw,9)
args.out.mkdir(parents=True,exist_ok=True)
data=args.out/"glencoe_lossless.bin";data.write_bytes(packed)
manifest={"schema":1,"source":"Scottish Public Sector LiDAR, Phase I (DTM), Scottish Government / SEPA / Scottish Water; captured March 2011-May 2012","source_url":"https://srsp-open-data.s3.amazonaws.com/lidar/phase-1/dtm/27700/gridded/NN15_1M_DTM_PHASE1.tif","source_sha256":"8a4559a961f3fa2e33d8568a15c58aff2a44c3557f788a4e16478533dceb21c1","source_bytes":123795225,"crop_sha256":crop_sha,"source_crs":"EPSG:27700","license":"Open Government Licence v3","license_url":"https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/","original_srcwin":[3480,2000,2981,2981],"crop_geotransform_pixel_edges":gt,"sample_coordinates":"actual pixel centers; x=E-launchE-12, z=launchN-N; y=original absolute altitude minus datum; no resampling or fill","width":values.shape[1],"height":values.shape[0],"spacing_m":step,"source_world_origin_xz":origin,"source_world_max_xz":[float(xs[-1]),float(zs[-1])],"datum_offset_m":datum,"exact_float32_reconstruction":True,"float32_exceptions":int(invalid.size),"original_float32_le_sha256":hashlib.sha256(values.tobytes()).hexdigest(),"compressed_sha256":sha(data),"valid_posts":int(values.size),"all_source_valid":True,"absolute_source_elevation_range_m":[float(values.min()),float(values.max())],"play_min_xz":play_min,"play_max_xz":play_max,"playable_post_elevation_range_m":[float(inside.min()),float(inside.max())],"launch_rc":[row,col],"launch_easting_northing":launch_en,"launch_world_xz":[world_x,0.],"launch_absolute_elevation_m":launch,"survey_basin_candidates":basins,"source_limit":"Glen Coe vicinity, no verified named summit. Actual measured rectangle only; no source terrain beyond this coverage. Chosen launch and target/landmark locations are game design, not surveyed structures."}
(args.out/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
print(json.dumps({k:manifest[k] for k in ("valid_posts","spacing_m","absolute_source_elevation_range_m","playable_post_elevation_range_m","launch_rc","launch_easting_northing","launch_absolute_elevation_m","float32_exceptions","original_float32_le_sha256","compressed_sha256","survey_basin_candidates")},indent=2))
print("compressed bytes",len(packed))
