#!/usr/bin/env python3
"""Visual-only surrounding Copernicus GLO30. Real LV95 metres, no repeat/exaggeration."""
import hashlib,json,pathlib,sys
from osgeo import gdal
import numpy as np
ROOT=pathlib.Path(__file__).resolve().parents[1]
cache=pathlib.Path(sys.argv[1]); assets=ROOT/'assets/elevation/swiss'
items=[('davos-glo30.tif','N46_00_E009_00','6a7eccb6d198f01a1fdfcca0e1cef837ef294456fb7243ec4d0966e089b1e7fc'),('davos-glo30-east.tif','N46_00_E010_00','d24d707f394668ef429b28b22d1afc51f7ac5047293de177e46d9dc186c6b448')]
for file,tile,sha in items:
 assert hashlib.sha256((cache/file).read_bytes()).hexdigest()==sha, file
vrt=gdal.BuildVRT(str(cache/'glo30-adjacent.vrt'),[str(cache/f) for f,_,_ in items])
e0,n1=2765760,1206240; step=160; dim=193;e1=e0+(dim-1)*step;n0=n1-(dim-1)*step
out=gdal.Warp(str(cache/'swiss_scenic_posts.tif'),vrt,dstSRS='EPSG:2056',outputBounds=(e0-step/2,n0-step/2,e1+step/2,n1+step/2),width=dim,height=dim,resampleAlg=gdal.GRA_Bilinear,dstNodata=-9999,format='GTiff')
z=out.ReadAsArray().astype('<f4');assert z.shape==(dim,dim) and np.isfinite(z).all() and (z>-9999).all()
raw=cache/'swiss_scenic_posts.f32';z.tofile(raw)
manifest={'source':'Copernicus GLO-30 WorldDEM, surface model, visual-only surrounding geography','license':'https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf','notice':'Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.','source_cog':[{'url':f'https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_{tile}_DEM/Copernicus_DSM_COG_10_{tile}_DEM.tif','sha256':sha} for _,tile,sha in items], 'grid_lv95_bounds':[e0,n0,e1,n1],'sample_spacing_m':step,'sample_dimensions':[dim,dim],'origin_m':[-15200,-15520],'absolute_datum_m':1000,'minimum_maximum_m':[float(z.min()),float(z.max())], 'raw_sha256':hashlib.sha256(raw.read_bytes()).hexdigest(),'seam':'Visual ring only outside SwissALTI3D interior. Survey boundary exactly retained; local GLO/LN02 datum difference blended over 640m outside edge. No physical collision, boundary remains actual playable map.'}
(assets/'swiss_scenic_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');print(json.dumps(manifest,indent=2))
