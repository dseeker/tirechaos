#!/usr/bin/env python3
"""Convert licensed Copernicus GLO-30 COG tiles into local game-scale fields.
The GeoTIFFs are not committed; run using Python + numpy/scipy/Pillow.
Source CRS EPSG:4326; local east/north azimuth uses small-area equirectangular
metres, adequate for this reference adaptation (not survey/navigation use).
"""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from PIL import Image

# lat, lon, azimuth of downhill +X, real horizontal metres per game metre
SITES = {
    'wicklow': (53.13, -6.2365, 135., 8., 'N53_00_W007_00'),
    'alpine': (45.93, 7.70, 270., 7., 'N45_00_E007_00'),
    'himalaya': (27.90, 86.84, 135., 7., 'N27_00_E086_00'),
}
root = Path(__file__).resolve().parents[1]
out = root/'assets/elevation'
source = Path(sys.argv[1])
xs = np.arange(-960, 993, 4.)
zs = np.arange(-704, 705, 4.)
x, z = np.meshgrid(xs,zs)
manifest = {}
for name, (lat, lon, azimuth, scale, tile) in SITES.items():
    path = source/f'{name}.tif'
    with Image.open(path) as im:
        raw = np.asarray(im, dtype=np.float32)
        origin = im.tag_v2[33922]
        step = im.tag_v2[33550]
    az = np.deg2rad(azimuth)
    east = scale*(x*np.sin(az)+z*np.cos(az))
    north = scale*(x*np.cos(az)-z*np.sin(az))
    col = ((lon+east/(111320*np.cos(np.deg2rad(lat))))-origin[3])/step[0]-.5
    row = (origin[4]-(lat+north/111320))/step[1]-.5
    assert col.min()>=0 and col.max()<raw.shape[1]-1 and row.min()>=0 and row.max()<raw.shape[0]-1, name
    # Mild prefilter avoids high-frequency DSM canopy/building speckle and
    # resampling aliasing, retaining naturally eroded ridge/valley geometry.
    raw = gaussian_filter(raw, sigma=0.85)
    field = map_coordinates(raw,[row,col],order=1)
    assert np.isfinite(field).all()
    values = ', '.join(f'{v:.2f}' for v in field.ravel())
    filename = out/f'{name}_reference.tres'
    filename.write_text('[gd_resource type="Resource" load_steps=2 format=3]\n\n'
        '[ext_resource type="Script" path="res://scripts/terrain_elevation_field.gd" id="1"]\n\n'
        '[resource]\nscript = ExtResource("1")\norigin = Vector2(-960, -704)\nspacing = 4.0\n'
        f'dimensions = Vector2i({len(xs)}, {len(zs)})\nsource_name = "Copernicus GLO-30 {tile} ({name})"\n'
        f'elevation = PackedFloat32Array({values})\n')
    key=f'Copernicus_DSM_COG_10_{tile}_DEM'
    manifest[name]={'source_url': f'https://copernicus-dem-30m.s3.amazonaws.com/{key}/{key}.tif',
        'source_sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
        'derived_sha256': hashlib.sha256(filename.read_bytes()).hexdigest(),
        'center_lat_lon': [lat,lon], 'downhill_azimuth_deg':azimuth, 'horizontal_source_m_per_game_m':scale,
        'source_elevation_min_max_m': [float(field.min()),float(field.max())]}
    print(name,field.shape,field.min(),field.max(),filename.stat().st_size)
(out/'reference-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
