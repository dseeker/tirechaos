#!/usr/bin/env python3
"""Exterior-only GLO-30 derivative: actual 120m samples, no physical terrain edits."""
import hashlib, json, sys, zlib
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates
root = Path(__file__).resolve().parents[1]
out = root / 'assets/elevation/everest'
inner = json.loads((out/'everest_manifest.json').read_text())
src = Path(sys.argv[1])
sources = []
tiles = []
for north in (28,27):
    row = []
    for east in (86,87):
        p = src/f'N{north}_E{east:03d}.tif'
        key = f'Copernicus_DSM_COG_10_N{north}_00_E{east:03d}_00_DEM'
        digest = hashlib.sha256(p.read_bytes()).hexdigest()
        if east==86:
            assert digest in [r['sha256'] for r in inner['source_tiles']], 'inner source mismatch'
        with Image.open(p) as im:
            assert im.size==(3600,3600) and im.tag_v2[33922][3:5]==(east,north+1)
            assert np.allclose(im.tag_v2[33550][:2],[1/3600,1/3600])
            tags=im.tag_v2[34735]
            assert any(tuple(tags[i:i+4])==(1025,0,1,2) for i in range(4,len(tags),4))
            row.append(np.asarray(im,dtype=np.float32))
        sources.append({'source_url':f'https://copernicus-dem-30m.s3.amazonaws.com/{key}/{key}.tif','sha256':digest})
    tiles.append(np.hstack(row))
raw=np.vstack(tiles)
lat,lon=inner['center_lat_lon']; mlon,mlat=inner['meters_per_degree_lon_lat']
xs=np.arange(-20640,20641,120); zs=np.arange(-18720,22561,120)
x,z=np.meshgrid(xs,zs)
r=(29-(lat-z/mlat))*3600; c=((lon+x/mlon)-86)*3600
assert r.min()>=0 and r.max()<raw.shape[0]-1 and c.min()>=0 and c.max()<raw.shape[1]-1
h=map_coordinates(raw,[r,c],order=1)
assert np.isfinite(h).all() and h.min()>1000 and h.max()<10000
q=np.rint(h/.2).astype('<u2'); binary=q.tobytes()
packed=zlib.compress(binary,9)
(out/'everest_scenic_120m.bin').write_bytes(packed)
manifest={'source_dataset':inner['source_dataset'],'source_tiles':sources,'access_date':'2026-12-26','source_pixel_registration':inner['source_pixel_registration'],'coordinate_system':inner['coordinate_system'],'vertical_source_datum':inner['vertical_source_datum'],'center_lat_lon':[lat,lon],'meters_per_degree_lon_lat':[mlon,mlat],'origin_m':[int(xs[0]),int(zs[0])],'dimensions':[len(xs),len(zs)],'spacing_m':120,'sample_unit_m':.2,'absolute_elevation_min_max_m':[float(h.min()),float(h.max())],'max_quantization_error_m':float(np.max(np.abs(q.astype(np.float64)*.2-h))), 'encoding':'zlib little endian uint16, row-major','inner_bounds_m':[-3840,3840,-1920,5760],'exterior_min_margin_m':16800,'raw_sha256':hashlib.sha256(binary).hexdigest(),'packed_sha256':hashlib.sha256(packed).hexdigest(),'inner_reference_sha256':inner['derived_resource_sha256'],'limits':'Scenic only; inner boundary uses exact original 30m mesh posts. Local tangent approximation extended over a 41.28km square; not navigation-grade. No geological, photographic, or collision detail inferred.'}
(out/'everest_scenic_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps(manifest,indent=2))
