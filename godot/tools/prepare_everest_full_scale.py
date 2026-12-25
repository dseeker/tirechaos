#!/usr/bin/env python3
"""Mosaic exact Copernicus GLO-30 source cells; resample a local 1:1-metre
Everest frame. No horizontal compression, vertical exaggeration, or synthetic
relief. Input EPSG:4326 COGs (2021 public release), output 30m local tangent
plane. Uses numpy, scipy and Pillow; original tiles not redistributed.
"""
from pathlib import Path
import hashlib, json, sys
import numpy as np
from scipy.ndimage import map_coordinates
from PIL import Image

source = Path(sys.argv[1])
root = Path(__file__).resolve().parents[1]
out = root/'assets/elevation/everest'
out.mkdir(parents=True,exist_ok=True)
# User-requested actual Everest summit anchor, local east/south axes.
lat, lon = 27.988, 86.925
# At the anchor, WGS84 radii of curvature convert local degrees to metres.
# Small-area tangent approximation (<8 km footprint), not a survey projection.
a, e2 = 6378137., 0.00669437999014
phi = np.deg2rad(lat)
N = a/np.sqrt(1-e2*np.sin(phi)**2)
M = a*(1-e2)/(1-e2*np.sin(phi)**2)**1.5
m_per_lon = N*np.cos(phi)*np.pi/180
m_per_lat = M*np.pi/180
sources=[]; arrays=[]
for tile,north in [('N28_E086',29.),('N27_E086',28.)]:
    p=source/f'{tile}.tif'
    with Image.open(p) as im:
        raw=np.asarray(im,dtype=np.float32)
        origin=im.tag_v2[33922]; step=im.tag_v2[33550]
        geokeys=im.tag_v2[34735]
        assert any(tuple(geokeys[i:i+4])==(1025,0,1,2) for i in range(4,len(geokeys),4)), "expected RasterPixelIsPoint"
    assert raw.shape==(3600,3600) and origin[3:5]==(86.,north)
    assert np.allclose(step[:2],[1/3600,1/3600])
    arrays.append(raw)
    key=f'Copernicus_DSM_COG_10_N{tile[1:3]}_00_E086_00_DEM'
    sources.append({'source_url':f'https://copernicus-dem-30m.s3.amazonaws.com/{key}/{key}.tif',
                    'sha256':hashlib.sha256(p.read_bytes()).hexdigest()})
raw=np.vstack(arrays)
xs=np.arange(-3840.,3841.,30.); zs=np.arange(-1920.,5761.,30.)
x,z=np.meshgrid(xs,zs)
row=(29-(lat-z/m_per_lat))*3600
col=((lon+x/m_per_lon)-86)*3600
assert row.min()>=0 and row.max()<raw.shape[0]-1 and col.min()>=0 and col.max()<raw.shape[1]-1
# AWS COG removed duplicate south/east row/column, not shifted origin.
# RasterPixelIsPoint: tie point index zero is the first pixel center.
# Bilinear resampling of source height posts only; no filter or exaggerated y.
h=map_coordinates(raw,[row,col],order=1)
assert np.isfinite(h).all()
iz,ix=np.unravel_index(h.argmax(),h.shape)
resource=out/'everest_dem_30m.tres'
resource.write_text('[gd_resource type="Resource" load_steps=2 format=3]\n\n'
 '[ext_resource type="Script" path="res://scripts/everest/everest_elevation.gd" id="1"]\n\n'
 '[resource]\nscript = ExtResource("1")\nabsolute_datum_m = 5000.0\norigin_m = Vector2(-3840,-1920)\nspacing_m = 30.0\n'
 f'dimensions = Vector2i({len(xs)},{len(zs)})\nsummit_cell = Vector2i({ix},{iz})\ncenter_lat_lon = Vector2({lat},{lon})\n'
 'elevation_m = PackedFloat32Array('+', '.join(f'{v:.2f}' for v in h.ravel())+')\n')
manifest={'source_dataset':'Copernicus GLO-30 public 2021 release','source_tiles':sources,'access_date':'2026-12-25',
 'coordinate_system':'WGS84 local tangent approximation at summit, east X, south Z, Y source altitude - 5000m',
 'vertical_source_datum':'EGM2008 geoid heights; no vertical exaggeration', 'source_pixel_registration':'RasterPixelIsPoint; no half-pixel offset','center_lat_lon':[lat,lon],
 'meters_per_degree_lon_lat':[float(m_per_lon),float(m_per_lat)],'origin_m':[float(xs[0]),float(zs[0])],
 'dimensions':[len(xs),len(zs)],'spacing_m':30.,'extent_m':[float(xs[-1]-xs[0]),float(zs[-1]-zs[0])],
 'absolute_elevation_min_max_m':[float(h.min()),float(h.max())],
 'summit_cell':[int(ix),int(iz)],'summit_east_south_m':[float(xs[ix]),float(zs[iz])],
 'summit_source_lat_lon':[float(lat-zs[iz]/m_per_lat),float(lon+xs[ix]/m_per_lon)],
 'derived_resource_sha256':hashlib.sha256(resource.read_bytes()).hexdigest()}
(out/'everest_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps(manifest,indent=2))
