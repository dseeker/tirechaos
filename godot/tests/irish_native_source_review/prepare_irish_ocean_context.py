#!/usr/bin/env python3
"""Actual paired Copernicus classified ocean / DSM, extended native visual context."""
import argparse,hashlib,json,subprocess
from pathlib import Path
from osgeo import gdal
import numpy as np
from PIL import Image
BASE="https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N52_00_W011_00_DEM/"
DSM_URL=BASE+"Copernicus_DSM_COG_10_N52_00_W011_00_DEM.tif"
WBM_URL=BASE+"AUXFILES/Copernicus_DSM_COG_10_N52_00_W011_00_WBM.tif"
DSM_SHA="7437dfedda4c3d1cfa39f628316daba2449bff69781fe2fe3cdf122ee209e3ec"
WBM_SHA="a8d4910dd8cdf6e096d947ba402a82782e7626fc7f2a82ff1da681067b90fdf7"
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def fetch(u,p,d):
 if not p.exists() or sha(p)!=d:subprocess.run(["curl","-fsSL","--retry","2","--max-time","120",u,"-o",str(p)],check=True)
 assert sha(p)==d,(p,sha(p),d)
def main():
 gdal.UseExceptions()
 ap=argparse.ArgumentParser();ap.add_argument("--cache",type=Path,required=True);ap.add_argument("--out",type=Path,required=True);a=ap.parse_args();a.cache.mkdir(parents=True,exist_ok=True)
 orig=json.loads((a.out/"manifest.json").read_text())
 assert orig["far_dims"]==[376,326] and orig["far_origin_xz"]==[-6230.,-8470.] and orig["far_step_m"]==40
 assert orig["coarse_source_sha256"]==DSM_SHA
 dsm=a.cache/"copernicus.tif";wbm=a.cache/"N52W011_WBM.tif";fetch(DSM_URL,dsm,DSM_SHA);fetch(WBM_URL,wbm,WBM_SHA)
 # Grid aligned exactly to original 40m far samples (old far array replaced
 # into identical indices at runtime, unchanged local near/collider data).
 x0,x1,z0,z1=-30230.,6770.,-20070.,12130.;step=40.;e,n=orig["anchor_e_n_m"];ox,oz=orig["far_origin_xz"]
 bounds=[e+x0-step/2,n-z1-step/2,e+x1+step/2,n-z0+step/2]
 dm=gdal.Warp("",str(dsm),format="MEM",dstSRS="EPSG:2157",outputBounds=bounds,xRes=step,yRes=step,resampleAlg="bilinear",dstNodata=-9999).ReadAsArray()
 cls=gdal.Warp("",str(wbm),format="MEM",dstSRS="EPSG:2157",outputBounds=bounds,xRes=step,yRes=step,resampleAlg="near",dstNodata=255).ReadAsArray()
 assert dm.shape==cls.shape==(806,926)
 support=(cls<=3)&(dm>-9999)&np.isfinite(dm)
 sea=(cls==1)&support;lake=(cls==2)&support
 off=float(orig["coarse_observed_offset_m"]);anchor=float(orig["anchor_y_m"]);sea_level=-off-anchor
 # Explicit unsupported placeholder only; visual shaders discard unknown
 # samples. The actual original far vertices override extended DSM in overlap.
 h=np.where(support,np.maximum(dm-off,-2.)-anchor,sea_level).astype("<f4")
 h.tofile(a.out/"ocean_context_dsm.bin")
 mask=np.stack((sea,support,lake),axis=2).astype(np.uint8)*255
 Image.fromarray(mask).save(a.out/"ocean_source_mask.png")
 x=np.linspace(x0,x1,dm.shape[1]);z=np.linspace(z0,z1,dm.shape[0]);xx,zz=np.meshgrid(x,z);rad=np.hypot(xx,zz);ang=np.arctan2(-zz,-xx);cone=(rad<=28000)&(ang>=-.12)&(ang<=1.26)
 assert np.all(support[cone]),"Actual NW camera cone contains unsupported geography"
 report={"source_urls":[DSM_URL,WBM_URL],"source_sha256":[DSM_SHA,WBM_SHA],"source_resolution":"WGS84 1 arcsecond N-S, 1.5 arcsecond E-W (~30m), not 40m underlying source detail","source_license":"Copernicus WorldDEM-30; required attribution below","source_attribution":"Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.","origin_xz":[x0,z0],"end_xz":[x1,z1],"dimensions":list(dm.shape),"step_m":step,"original_far_offset_xy":[int((ox-x0)/step),int((oz-z0)/step)],"support_samples":int(support.sum()),"unknown_samples":int((~support).sum()),"ocean_samples":int(sea.sum()),"land_samples":int(((cls==0)&support).sum()),"lake_samples":int(lake.sum()),"nw_camera_cone_samples":int(cone.sum()),"nw_camera_cone_unknown":int((cone&~support).sum()),"scene_mean_sea_level_m":sea_level,"sea_convention":"Existing observed local DSM-DTM offset applied to source zero ocean datum; not a tide or official datum conversion.","authored_surface":"Curvature and moderate spectral wave slope rendering are artistic physically motivated visual approximations, not measured waves or bathymetry. Actual near mesh/collider is untouched.","actual_extended_dsm_sha256":sha(a.out/"ocean_context_dsm.bin"),"actual_classified_mask_sha256":sha(a.out/"ocean_source_mask.png")}
 (a.out/"ocean-context-manifest.json").write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
if __name__=="__main__":main()
