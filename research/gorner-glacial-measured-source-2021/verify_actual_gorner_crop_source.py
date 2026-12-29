#!/usr/bin/env python3
"""Independent actual source crop byte/geometry evidence; no synthetic maps."""
from pathlib import Path
import numpy as np,hashlib,json
from osgeo import gdal
R=Path(__file__).resolve().parent
m=json.loads((R/'ACQUIRED-SOURCE-MANIFEST.json').read_text())
for name,q in m['files'].items():
 p=R/name;assert p.stat().st_size==q['actual_bytes'] and hashlib.sha256(p.read_bytes()).hexdigest()==q['sha256']
source=gdal.Open(str(R/'swisssurface3d-raster_2021_2628-1090_0.5_2056_5728.tif'))
assert source.GetGeoTransform()==(2628000.0,.5,0.,1091000.0,0.,-.5) and source.RasterXSize==source.RasterYSize==2000
actual=source.ReadAsArray(100,100,400,400);assert actual.dtype==np.float32 and actual.shape==(400,400) and (actual!=-9999.).all() and np.isfinite(actual).all()
retained=np.load(R/'actual-gorner-2021-DSM-200m.npy');assert np.array_equal(actual,retained) and actual.tobytes()==retained.tobytes()
for yr in (2020,2023):
 image=gdal.Open(str(R/f'swissimage-dop10_{yr}_2628-1090_2_2056.tif'))
 assert image.RasterXSize==image.RasterYSize==500 and image.GetGeoTransform()==(2628000.,2.,0.,1091000.,0.,-2.)
 a=image.ReadAsArray(25,25,100,100);assert a.shape==(3,100,100) and a.dtype==np.uint8
 print(yr,'actual optical source crop RGB SHA',hashlib.sha256(a.tobytes()).hexdigest())
print('actual DSM source crop bytes',len(actual.tobytes()),hashlib.sha256(actual.tobytes()).hexdigest(),'source preserved exact')
