#!/usr/bin/env python3
"""Visual-only OPW source transition collar, original near collider untouched."""
import argparse,hashlib,json
from pathlib import Path
from osgeo import gdal
import numpy as np
from scipy.ndimage import map_coordinates

def main():
 p=argparse.ArgumentParser();p.add_argument('--cache',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();source=json.loads((a.out/'manifest.json').read_text());near=np.fromfile(a.out/'near.bin','<f4').reshape(641,641);far=np.fromfile(a.out/'far.bin','<f4').reshape(source['far_dims']);assert hashlib.sha256((a.out/'near.bin').read_bytes()).hexdigest()==source['near_sha256'];assert hashlib.sha256((a.out/'far.bin').read_bytes()).hexdigest()==source['far_sha256']
 # Coordinates exactly aligned: unchanged surveyed near crop 320m, outer 40m
 # collar. Outer edge lands precisely on existing coarse 40m context grid.
 X,Z=np.meshgrid(np.arange(-270.,130.001,.5),np.arange(-110.,290.001,.5));E=X+431230.;N=598530.-Z;fy,fx=source['far_origin_xz'][1],source['far_origin_xz'][0];u=(X-fx)/40.;v=(Z-fy)/40.;i=np.floor(u).astype(int);j=np.floor(v).astype(int);du=u-i;dv=v-j
 f0=far[j,i];f1=far[j,i+1];f2=far[j+1,i];f3=far[j+1,i+1];coarse=np.where(du+dv<=1,f0+(f1-f0)*du+(f2-f0)*dv,f3+(f2-f3)*(1-du)+(f1-f3)*(1-dv))
 sampled=coarse.copy();valid=np.zeros(X.shape,bool)
 for key,digest in source['dtm_sha256'].items():
  path=a.cache/(key+'.tif');assert hashlib.sha256(path.read_bytes()).hexdigest()==digest;ds=gdal.Open(str(path));q=ds.ReadAsArray();g=ds.GetGeoTransform();inside=(E>=g[0])&(E<=g[0]+1000)&(N<=g[3])&(N>=g[3]-1000);r=map_coordinates(q,[(g[3]-N)/.5-.5,(E-g[0])/.5-.5],order=1,mode='nearest');use=inside&(r>-100.)&(~valid);sampled[use]=r[use]-source['anchor_y_m'];valid|=use
 # Blend ONLY the distant visual transition in the last 12m, not the surveyed
 # 320m collision. Actual survey measurements retained elsewhere; outside
 # valid OPW cell range, independently labeled existing coarse source fallback.
 edge_dist=np.minimum.reduce([X+270.,130.-X,Z+110.,290.-Z]);w=np.clip(edge_dist/12.,0,1);out=(coarse+(sampled-coarse)*w).astype('<f4');out[80:721,80:721]=near
 # Exact original microscopic source border and existing coarse external edge.
 inner=np.concatenate([out[80,80:721]-near[0],out[720,80:721]-near[-1],out[80:721,80]-near[:,0],out[80:721,720]-near[:,-1]])
 outer=np.concatenate([out[0]-coarse[0],out[-1]-coarse[-1],out[:,0]-coarse[:,0],out[:,-1]-coarse[:,-1]])
 ring=np.ones(out.shape,bool);ring[80:721,80:721]=False;assert np.max(np.abs(inner))==0.;assert np.max(np.abs(outer))<.00002
 out.tofile(a.out/'visual_collar.bin');report={'scope':'visual only 40m bounded seam ring, exact unchanged source collision and render near border, no gameplay geometry change','dims':[801,801],'origin_local_xz':[-270.,-110.],'step_m':.5,'width_m':40.,'outer_blend_width_m':12.,'inner_border_max_error_m':float(np.max(np.abs(inner))),'outer_border_coarse_exact_max_error_m':float(np.max(np.abs(outer))),'actual_opw_ring_sample_fraction':float(np.mean(valid[ring])),'fallback':'existing actual coarse source interpolator; visual blend, not surveyed geometry','near_sha256':source['near_sha256'],'far_sha256':source['far_sha256'],'collar_sha256':hashlib.sha256((a.out/'visual_collar.bin').read_bytes()).hexdigest()};(a.out/'collar-manifest.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
if __name__=='__main__':main()
