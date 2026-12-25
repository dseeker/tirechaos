#!/usr/bin/env python3
"""Build original measured OS Terrain 50 posts, no interpolation or fill in data."""
import argparse, hashlib, json, zlib
from pathlib import Path
import numpy as np
p=argparse.ArgumentParser()
p.add_argument('source',type=Path)
p.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1])
a=p.parse_args()
out=a.root/'assets/elevation/highland_survey_exterior';out.mkdir(parents=True,exist_ok=True)
manifest=json.loads((a.source/'SOURCES.json').read_text())
grid=np.full((600,600),np.nan,dtype='<f4')
for t in manifest['tiles']:
    asc=a.source/(t['tile']+'.asc')
    assert hashlib.sha256(asc.read_bytes()).hexdigest()==t['asc_sha256']
    h={line.split()[0].lower():float(line.split()[1]) for line in asc.read_text().splitlines()[:5]}
    assert h['nrows']==h['ncols']==200 and h['cellsize']==50
    assert 'EPSG::5701' in (a.source/(t['tile']+'-metadata.xml')).read_text()
    i=int((h['xllcorner']-200000)/50);j=int((770000-h['yllcorner']-10000)/50)
    assert np.isnan(grid[j:j+200,i:i+200]).all()
    grid[j:j+200,i:i+200]=np.loadtxt(asc,skiprows=5,dtype='<f4')
assert np.isfinite(grid).all()
lidar=a.root/'assets/elevation/highland_survey'
lm=json.loads((lidar/'manifest.json').read_text())
raw=zlib.decompress((lidar/'glencoe_lossless.bin').read_bytes())
assert lm['float32_exceptions']==0
l=(np.frombuffer(raw,'<i4').reshape((2981,2981)).cumsum(0,dtype=np.int32).cumsum(1,dtype=np.int32)/100.).astype('<f4')
assert hashlib.sha256(l.tobytes()).hexdigest()==lm['original_float32_le_sha256']
gt=lm['crop_geotransform_pixel_edges'];step=lm['spacing_m'];e0=gt[0]+step*.5;n0=gt[3]-step*.5
# Arc/Info xllcorner/yllcorner specify cell edges; actual measurement
# correspondence confirms +25m sample centers, not ambiguous GML corners.
e,n=np.meshgrid(200025+np.arange(600)*50,769975-np.arange(600)*50)
x=(e-e0)/step;y=(n0-n)/step
good=(x>=0)&(x<2980)&(y>=0)&(y<2980)
x=x[good];y=y[good];ix=x.astype(int);iy=y.astype(int);fx=x-ix;fy=y-iy
v=(l[iy,ix]*(1-fx)+l[iy,ix+1]*fx)*(1-fy)+(l[iy+1,ix]*(1-fx)+l[iy+1,ix+1]*fx)*fy
err=grid[good]-v
# Exact actual original decimal 0.1m values represented as Float32:
q=(grid*10).round().astype('<i2')
assert np.array_equal((q.astype(np.float64)/10).astype('<f4'),grid)
packed=zlib.compress(q.tobytes(),9)
(out/'terrain50_decimetres.bin').write_bytes(packed)
launch_e,launch_n=lm['launch_easting_northing'];launch_x,launch_z=lm['launch_world_xz']
manifest.update({'schema':1,'width':600,'height':600,'spacing_m':50,'source_crs':'EPSG:27700','vertical_crs':'EPSG:5701 Ordnance Datum Newlyn','origin_easting_northing':[200025,769975],'origin_world_xz':[launch_x+200025-launch_e,launch_z+launch_n-769975],'datum_offset_m':lm['datum_offset_m'],'valid_posts':int(grid.size),'height_min_max':list(map(float,[grid.min(),grid.max()])),'all_source_valid':True,'exact_float32_le_sha256':hashlib.sha256(grid.tobytes()).hexdigest(),'compressed_sha256':hashlib.sha256(packed).hexdigest(),'original_decimetre_le_sha256':hashlib.sha256(q.tobytes()).hexdigest(),'matched_lidar_exact_float32_sha256':lm['original_float32_le_sha256'],'overlap_direct_samples':int(len(err)),'os_minus_lidar_mean_m':float(err.mean()),'os_minus_lidar_median_m':float(np.median(err)),'overlap_rmse_m':float(np.sqrt(np.mean(err**2))),'overlap_abs_p95_m':float(np.percentile(abs(err),95)),'source_limit':'OS 50m outer terrain only; no claimed 1m detail, no inferred heights inside the original LiDAR crop, no vertical bias correction. Actual sample-based visual-only interpolation outside exact source rectangle.'})
(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps({k:manifest[k] for k in ['valid_posts','height_min_max','origin_world_xz','overlap_direct_samples','os_minus_lidar_median_m','overlap_rmse_m','overlap_abs_p95_m','exact_float32_le_sha256','compressed_sha256']},indent=2))
