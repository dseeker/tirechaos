#!/usr/bin/env python3
"""Real 2m swisstopo survey pilot detail, not invented 10m upsampling.

Generate spatial chunks of zlib-compressed centimetre signed residuals to
existing exact 10m triangulated Swiss DTM. Source is verified native2m COG,
resampled to exact world2m posts. Runtime feathering applies only at adaptive
physical microtile seams and separately authored tarn exclusion zones.
Use `--all` to derive complete 10.24km extent instead of current 42-tile pilot.
"""
from pathlib import Path
import concurrent.futures, hashlib, json, os, sys, time, urllib.request, zlib
from osgeo import gdal
import numpy as np
gdal.UseExceptions()
ROOT=Path(__file__).resolve().parents[1]; OUT=ROOT/'assets/elevation/swiss'; DEST=OUT/'detail'
CACHE=Path(sys.argv[1]).resolve(); BASE=Path(sys.argv[2]).resolve(); TILE_DIR=CACHE/'tiles'; TILE_DIR.mkdir(parents=True,exist_ok=True); DEST.mkdir(exist_ok=True)
manifest=json.loads((OUT/'swiss_manifest.json').read_text());source=json.loads((OUT/'swissalti3d_2023_sources.json').read_text())
raw=BASE.read_bytes();assert hashlib.sha256(raw).hexdigest()==manifest['raw_post_sha256'];base=np.frombuffer(raw,dtype='<f4').reshape(1025,1025)
keys=[(x,z) for z in range(16) for x in range(16)] if '--all' in sys.argv else [(x,z) for z in range(6,12) for x in range(4,11)]
needed=set()
for x,z in keys:
    e=2776000+x*640;n=1196000-z*640
    for a in range((e-2)//1000,(e+642)//1000+1):
        for b in range((n-642)//1000,(n+2)//1000+1):needed.add((a,b))
tiles=[t for t in source if tuple(t['tile']) in needed]; assert len(tiles)==len(needed)
def fetch(t):
    p=TILE_DIR/(t['item_id']+'.tif');expected=t['stac_multihash'].lower()[4:]
    if not p.exists() or hashlib.sha256(p.read_bytes()).hexdigest()!=expected:
        for attempt in range(3):
            try:
                request=urllib.request.Request(t['url'],headers={'User-Agent':'Tire Chaos Swiss terrain survey derivative (swisstopo attribution)'})
                with urllib.request.urlopen(request,timeout=60) as f:raw=f.read()
                assert hashlib.sha256(raw).hexdigest()==expected; p.write_bytes(raw);break
            except Exception:
                if attempt==2:raise
                time.sleep(2**attempt)
    s=gdal.Open(str(p));gt=s.GetGeoTransform();assert s.RasterXSize==500 and s.RasterYSize==500 and gt[1]==2 and gt[5]==-2
    return p
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:inputs=list(ex.map(fetch,tiles))
print('Verified official native2m COGs',len(inputs),sum(p.stat().st_size for p in inputs),flush=True)
vrt=gdal.BuildVRT(str(CACHE/'national-detail.vrt'),[str(p) for p in inputs]); chunks=[]; max_residual=0.; byte_total=0
for x,z in keys:
    e=2776000+x*640;n=1196000-z*640
    raster=gdal.Warp('',vrt,format='MEM',outputBounds=[e-1,n-641,e+641,n+1],xRes=2,yRes=2,resampleAlg=gdal.GRA_Bilinear,dstSRS='EPSG:2056',outputType=gdal.GDT_Float32,dstNodata=-9999)
    actual=raster.ReadAsArray().astype('<f4');assert actual.shape==(321,321) and (actual>500).all() and np.isfinite(actual).all() and raster.GetGeoTransform()==(e-1,2.,0.,n+1,0.,-2.)
    gx=x*320+np.arange(321);gz=z*320+np.arange(321);ix=np.minimum(gx//5,1023);iz=np.minimum(gz//5,1023);u=(gx-ix*5)[None,:]/5.;v=(gz-iz*5)[:,None]/5.
    a=base[iz[:,None],ix[None,:]];b=base[iz[:,None],ix[None,:]+1];c=base[iz[:,None]+1,ix[None,:]];d=base[iz[:,None]+1,ix[None,:]+1]
    interp=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
    residual=np.rint((actual-interp)*100.);assert residual.min()>=-32768 and residual.max()<=32767
    decoded=interp+residual/100.;error=float(np.max(np.abs(decoded-actual)));assert error<=.00501
    data=residual.astype('<i2').tobytes();packed=zlib.compress(data,9);name=f'detail_{x:02}_{z:02}.bin';(DEST/name).write_bytes(packed);byte_total+=len(packed);max_residual=max(max_residual,float(np.abs(residual).max()/100))
    chunks.append({'key':[x,z],'file':name,'packed_sha256':hashlib.sha256(packed).hexdigest(),'raw_sha256':hashlib.sha256(data).hexdigest(),'packed_bytes':len(packed),'source_min_max_m':[float(actual.min()),float(actual.max())],'residual_min_max_cm':[int(residual.min()),int(residual.max())],'quantization_max_error_m':error})
    print(name,len(packed),'max source distance',float(np.abs(residual).max()/100),flush=True)
result={'source':'Federal Office of Topography swisstopo / © swisstopo, SwissALTI3D 2023 native2m COG','source_manifest_sha256':hashlib.sha256((OUT/'swissalti3d_2023_sources.json').read_bytes()).hexdigest(),'base_10m_raw_sha256':manifest['raw_post_sha256'],'source_spacing_m':2,'derived_post_spacing_m':2,'tile_extent_m':640,'tile_posts':[321,321],'packing':'signed little-endian cm residual to exact 10m triangle, zlib DEFLATE','source_tile_ids':[t['item_id'] for t in tiles],'coverage':'42 pilot terrain tiles x4..10,z6..11 (true summit, original ridge and primary upper route); fallback 10m elsewhere' if len(keys)<256 else 'all256 physical map tiles','chunk_count':len(keys),'packed_bytes':byte_total,'maximum_actual_residual_m':max_residual,'chunks':chunks};(DEST/'manifest.json').write_text(json.dumps(result,indent=2)+'\n');print(result['coverage'],result['chunk_count'],result['packed_bytes'],result['maximum_actual_residual_m'])
