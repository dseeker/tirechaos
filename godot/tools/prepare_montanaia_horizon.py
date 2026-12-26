#!/usr/bin/env python3
"""Actual Copernicus GLO30 exterior, source registered into 50m posts."""
import argparse,hashlib,json,pathlib,zlib
import numpy as np
from osgeo import gdal,osr
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('source',type=pathlib.Path);p.add_argument('output',type=pathlib.Path);args=p.parse_args()
r=args.source;out=args.output
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
url='https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N46_00_E012_00_DEM/Copernicus_DSM_COG_10_N46_00_E012_00_DEM.tif'
expected='46b61212f5850f75b5878ea1e14daaa53d3f734820adcb73f2f4f345c1130f33'
assert sha(r/'N46E012.tif')==expected
gdal.UseExceptions();s=osr.SpatialReference();s.ImportFromEPSG(6708);s.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
E0,N0,E1,N1=294300,5128200,318300,5152200
dem=gdal.Warp('',str(r/'N46E012.tif'),format='MEM',dstSRS=s.ExportToWkt(),outputBounds=(E0-25,N0-25,E1+25,N1+25),xRes=50,yRes=50,resampleAlg='bilinear',dstNodata=-9999,outputType=gdal.GDT_Float32)
h=dem.ReadAsArray().astype('<f4');assert h.shape==(481,481) and np.isfinite(h).all() and (h>-9999).all()
raw=h.tobytes();f=out/'montanaia_horizon_50m.bin';f.write_bytes(zlib.compress(raw,9));assert zlib.decompress(f.read_bytes())==raw
m={'schema':1,'url':url,'source_sha256':expected,'source_bytes':(r/'N46E012.tif').stat().st_size,'source_grid':'Copernicus GLO30 actual DSM 1arc-second source, heights EGM2008','projection':'EPSG:6708','extent_e_n':[E0,N0,E1,N1],'center_e_n':[306300,5140200],'sample_spacing_m':50,'width':481,'source_grid_valid':h.size,'source_elevation_min_max_m':[float(h.min()),float(h.max())],'raw_sha256':hashlib.sha256(raw).hexdigest(),'encoded_sha256':sha(f),'encoded_bytes':f.stat().st_size,'seam':'render-only 200m exterior transition from exact regional DTM to GLO30 DSM, vertical datum residual not a global offset','license':'produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM'}
if (r/'far-ortho.png').exists():
 assert sha(r/"far-ortho.png")=="85b80230c6526b6b306062969afc23d5da1a9d61ee74387b6cc74cf1ab382dd9"
 im=np.asarray(Image.open(r/'far-ortho.png').convert('RGB')).astype(np.float32)/255
 assert im.shape==(1200,1200,3)
 ok=im.max(2)>8/255
 lum=np.maximum(im@np.array([.2126,.7152,.0722],dtype=np.float32),.025)
 chroma=im/lum[:,:,None]
 # Keep broad source hue, attenuate actual shadows; transparent no data.
 c=np.clip((.27+.25*lum[:,:,None])*chroma,.03,.75)
 c=np.where(ok[:,:,None],c,.32)
 rgba=np.concatenate([np.uint8(c*255+.5),np.uint8(ok[:,:,None]*255)],axis=2)
 q=out/'montanaia-horizon-optical.png';Image.fromarray(rgba).save(q,optimize=True)
 m['optical']={'url':'https://irdat-ortofoto.regione.fvg.it/geoserver/ortofoto/ows?service=WMS&version=1.1.1&request=GetMap&layers=trueorto_FVG_1720&styles=raster&srs=EPSG%3A3045&bbox=294300%2C5128200%2C318300%2C5152200&width=1200&height=1200&format=image%2Fpng&transparent=TRUE','source_sha256':sha(r/'far-ortho.png'),'processed_sha256':sha(q),'actual_coverage_fraction':float(ok.mean()),'output_spacing_m':20,'native_gsd_claim':False,'license':'Regione Autonoma Friuli Venezia Giulia / IRDAT – True ortofoto RAFVG 2017–2020; regional open-data default IODL2.0; modified registered source hue and coverage.'}
(out/'montanaia-horizon.json').write_text(json.dumps(m,indent=2)+'\n')
print(json.dumps(m,indent=2))
