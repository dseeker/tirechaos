#!/usr/bin/env python3
"""Lossless embed of an official published 2m overview. Raw retained, exceptional repair separate."""
import argparse,hashlib,json,pathlib,zlib
from osgeo import gdal
import numpy as np
p=argparse.ArgumentParser();p.add_argument('buffered_tiff');p.add_argument('original_tiff');p.add_argument('output');a=p.parse_args()
gdal.UseExceptions()
src=gdal.Open(a.buffered_tiff); raw=src.ReadAsArray().astype('<f4')
original=gdal.Open(a.original_tiff).ReadAsArray().astype('<f4')
assert raw.shape==(2002,2002) and np.array_equal(raw[1:-1,1:-1],original)
assert np.all(np.isfinite(raw)) and np.min(raw)>-9999
assert src.GetGeoTransform()==(258797.82,2.,0.,2150002.33,0.,-2.)
# Local source anomaly confirmed by exact original 0.5m posts; no regional smoothing.
r,c=1353,686
window=raw[r-5:r+6,c-5:c+6]
yy,xx=np.mgrid[-5:6,-5:6]; ring=np.maximum(np.abs(xx),np.abs(yy))>=4
plane=np.linalg.lstsq(np.stack([np.ones(ring.sum()),xx[ring],yy[ring]],axis=1),window[ring],rcond=None)[0]
pred=plane[0]+plane[1]*xx+plane[2]*yy
mask=(window-pred<-10)&(np.maximum(np.abs(xx),np.abs(yy))<=3)
repairs=[]
for dr,dc in zip(*np.where(mask)):
 i=(r-5+int(dr))*raw.shape[1]+c-5+int(dc)
 repairs.append({'index':i,'row':r-5+int(dr),'column':c-5+int(dc),'raw_m':float(raw.flat[i]),'replacement_m':float(np.float32(pred[dr,dc]))})
assert len(repairs)>0 and len(repairs)<20
assert {r['index'] for r in repairs}.__contains__(r*2002+c)
out=pathlib.Path(a.output);out.mkdir(parents=True,exist_ok=True)
encoded=zlib.compress(raw.tobytes(),9); (out/'summit_float32.bin').write_bytes(encoded)
sha=lambda b:hashlib.sha256(b).hexdigest()
manifest={'source_doi':'10.5069/G9M32SV1','source_url':'https://opentopography.s3.sdsc.edu/raster/HI18_KilaueaJL/HI18_KilaueaJL_be/20180711_kilauea_summit_dtm_filled.tif','survey_epoch':'2018-07-08 to 2018-07-12, v2','source_crs':'EPSG:6635 NAD83(PA11) UTM5N; vertical NAVD88 EPSG:5703','license':'CC BY 4.0 (federal catalog), with OpenTopography mandatory citation','source_resolution_m':0.5,'embedded_overview_resolution_m':2,'width':2002,'height':2002,'geotransform':list(src.GetGeoTransform()),'world_origin_easting_northing':[259412.82,2147899.33],'first_post_world_xz':[-614,-2102],'playable_minimum':[-612,-2100],'playable_maximum':[3388,1900],'datum_offset_m':500.0,'original_tiff_sha256':sha(pathlib.Path(a.original_tiff).read_bytes()),'buffered_tiff_sha256':sha(pathlib.Path(a.buffered_tiff).read_bytes()),'original_float32_le_sha256':sha(raw.tobytes()),'compressed_sha256':sha(encoded),'raw_range_m':[float(raw.min()),float(raw.max())],'correction_method':'One source anomaly confirmed with native 0.5m: local least-squares plane from stable outer ring; mask only posts >10m below local plane, max radius6m. No other changes. Raw float32 remains intact. Authored physical approximation, not survey replacement.','exceptional_repairs':repairs,'authored_hazards_not_survey':True}
(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps({'posts':raw.size,'bytes':len(encoded),'repairs':repairs,'ring_fit_rms':float(np.sqrt(np.mean((window[ring]-pred[ring])**2)))}))
