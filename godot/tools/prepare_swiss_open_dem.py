#!/usr/bin/env python3
"""Reproduce the surveyed Swiss Parsenn-region game DTM at actual metre scale.

Source: Federal Office of Topography swisstopo (2023 swissALTI3D, 2m native
aperture, LV95 horizontal / LN02 vertical). The immutable tile list records
the STAC-issued SHA256 multihash of each original COG. Neither source COG
files nor protected recordings are redistributed. Only the derived 10m
height posts and source manifest are committed. Use system Python GDAL.
"""
from pathlib import Path
import concurrent.futures, hashlib, json, os, sys, time, urllib.request
from osgeo import gdal
import numpy as np
gdal.UseExceptions()
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/elevation/swiss'
CACHE=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else Path('/tmp/swiss-dem')
TILE_DIR=CACHE/'tiles'
TILE_DIR.mkdir(parents=True,exist_ok=True)
tiles=json.loads((OUT/'swissalti3d_2023_sources.json').read_text())
assert len(tiles)==144 and all(t['year']==2023 for t in tiles)
def fetch(t):
    p=TILE_DIR/(t['item_id']+'.tif')
    expected=t['stac_multihash'].lower()
    assert expected.startswith('1220') and len(expected)==68 and t['gsd']==2.0 and t['proj_epsg']==2056
    if not p.exists() or hashlib.sha256(p.read_bytes()).hexdigest()!=expected[4:]:
        for try_num in range(3):
            try:
                request=urllib.request.Request(t['url'],headers={'User-Agent':'Tire Chaos Swiss terrain research (swisstopo attribution)'})
                with urllib.request.urlopen(request,timeout=60) as f:raw=f.read()
                assert hashlib.sha256(raw).hexdigest()==expected[4:],p
                p.write_bytes(raw)
                break
            except Exception:
                if try_num==2:raise
                time.sleep(2**try_num)
    s=gdal.Open(str(p))
    gt=s.GetGeoTransform()
    assert s.RasterXSize==500 and s.RasterYSize==500 and gt[1]==2 and gt[5]==-2,(p,gt)
    assert abs(gt[0]-t['tile'][0]*1000)<2 and abs(gt[3]-(t['tile'][1]+1)*1000)<2,(p,gt)
    return p
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:inputs=list(ex.map(fetch,tiles))
vrt=gdal.BuildVRT(str(CACHE/'national-vrt.vrt'),[str(p) for p in inputs])
assert vrt is not None
# GDAL raster coordinates reference outer corners; explicitly request half a
# destination pixel beyond the post extent to put output centers at the
# exact metre-grid vertices (NOT shifted half a texel).
bounds=[2776000,1185760,2786240,1196000]
d=10
tif=gdal.Warp(str(CACHE/'swiss_10m_posts.tif'),vrt,format='GTiff',outputBounds=[bounds[0]-d/2,bounds[1]-d/2,bounds[2]+d/2,bounds[3]+d/2],xRes=d,yRes=d,resampleAlg=gdal.GRA_Bilinear,dstSRS='EPSG:2056',outputType=gdal.GDT_Float32,creationOptions=['COMPRESS=DEFLATE'])
a=tif.ReadAsArray().astype('<f4')
gt=tif.GetGeoTransform()
assert a.shape==(1025,1025) and np.isfinite(a).all() and np.min(a)>500
assert gt==(2775995.,10.,0.,1196005.,0.,-10.),gt
posts=CACHE/'swiss_10m_posts.f32'
a.tofile(posts)
manifest={'source':'Federal Office of Topography swisstopo','dataset':'swissALTI3D 2023 release 2m COG','source_terms':'https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices','source_dataset_url':'https://www.swisstopo.admin.ch/en/height-model-swissalti3d','catalog':'https://data.geo.admin.ch/api/stac/v1/collections/ch.swisstopo.swissalti3d','source_tile_manifest':'swissalti3d_2023_sources.json','source_tile_manifest_sha256':hashlib.sha256((OUT/'swissalti3d_2023_sources.json').read_bytes()).hexdigest(),'source_tile_count':len(tiles),'downloaded_source_bytes':sum(p.stat().st_size for p in inputs),'horizontal_source_crs':'EPSG:2056 Swiss LV95','vertical_source_crs':'EPSG:5728 LN02 orthometric metres','raw_post_registration':'exact 10m post centers, bilinear resampled from 2m native source cells, source geography unexaggerated','source_extent_lv95_m':bounds,'anchor_lv95_m':[2780960,1190720],'world_origin_east_south_m':[-4960,-5280],'world_extent_m':[10240,10240],'sample_dimensions':[1025,1025],'sample_spacing_m':10,'absolute_datum_m':1000,'altitude_min_max_m':[float(a.min()),float(a.max())],'launch_altitude_m':float(a[528,496]),'raw_post_sha256':hashlib.sha256(posts.read_bytes()).hexdigest()}
(OUT/'swiss_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps(manifest,indent=2))
