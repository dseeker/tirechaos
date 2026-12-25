#!/usr/bin/env python3
"""Measured Schlern visual-coarse-grid error and native-source gradient atlas.
No terrain edits, no invented photogrammetric relief; data derived from all
original 2.5m posts using the exact game mesh triangle diagonal.
"""
import argparse,hashlib,json,zlib
from pathlib import Path
import numpy as np
from PIL import Image
ORIGIN=(-4212.,-4200.); SIZE=3361; S=2.5

def load(p):
 raw=zlib.decompress(p.read_bytes());n=SIZE*SIZE;pred=np.frombuffer(raw[:n*4],'<i4').reshape(SIZE,SIZE);a=(np.cumsum(np.cumsum(pred,axis=0,dtype=np.int64),axis=1,dtype=np.int64)*.01).astype('<f4');ex=np.frombuffer(raw[n*4:],'<u4').reshape(-1,2);a.view('<u4').ravel()[ex[:,0]]=ex[:,1];return a

def exact(a,x,z):
 u=np.clip((x-ORIGIN[0])/S,0,SIZE-1);v=np.clip((z-ORIGIN[1])/S,0,SIZE-1);ix=np.minimum(np.floor(u).astype(int),SIZE-2);iz=np.minimum(np.floor(v).astype(int),SIZE-2);fx=u-ix;fz=v-iz
 return ((a[np.ix_(iz,ix)]*(1-fx)+a[np.ix_(iz,ix+1)]*fx)*(1-fz[:,None])+(a[np.ix_(iz+1,ix)]*(1-fx)+a[np.ix_(iz+1,ix+1)]*fx)*fz[:,None]).astype(np.float32)

def mesh_reconstruct(a,x,z,step):
 grid=np.arange(-2560,2560+step,step,dtype=np.float32);h=exact(a,grid,grid)
 u=(x+2560)/step;v=(z+2560)/step;ix=np.minimum(np.floor(u).astype(int),h.shape[1]-2);iz=np.minimum(np.floor(v).astype(int),h.shape[0]-2);fx=u-ix;fz=v-iz
 aa=h[np.ix_(iz,ix)];bb=h[np.ix_(iz,ix+1)];cc=h[np.ix_(iz+1,ix)];dd=h[np.ix_(iz+1,ix+1)]
 return np.where(fx[None,:]+fz[:,None]<=1,aa+(bb-aa)*fx[None,:]+(cc-aa)*fz[:,None],dd+(cc-dd)*(1-fx[None,:])+(bb-dd)*(1-fz[:,None])).astype(np.float32)

def stats(ar):
 return {'count':int(ar.size),'mae_m':round(float(np.mean(ar)),4),'p95_m':round(float(np.quantile(ar,.95)),4),'p99_m':round(float(np.quantile(ar,.99)),4),'max_m':round(float(ar.max()),4)}

def main():
 p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('out',type=Path);arg=p.parse_args();arg.out.mkdir(parents=True,exist_ok=True)
 a=load(arg.source);source_hash=hashlib.sha256(a.tobytes()).hexdigest();assert source_hash=='f0e04ccfe62e95906a0f6c972e046a04a8847c435a381589518ffc2b25988b28'
 x_all=ORIGIN[0]+np.arange(SIZE,dtype=np.float32)*S;z_all=ORIGIN[1]+np.arange(SIZE,dtype=np.float32)*S
 gz,gx=np.gradient(a,S);slope=np.hypot(gx,gz);angle=np.arctan(slope)*180/np.pi
 selx=np.where((x_all>=-2560)&(x_all<=2560))[0];selz=np.where((z_all>=-2560)&(z_all<=2560))[0];x=x_all[selx];z=z_all[selz];native=a[np.ix_(selz,selx)];steep=angle[np.ix_(selz,selx)]
 bearing=(np.arctan2(x[None,:]+12,-z[:,None])*180/np.pi+22.5+360)%360//45
 results={}
 for step in (16,8,4,2,1):
  m=mesh_reconstruct(a,x,z,step);e=np.abs(m-native);results[str(step)]={'all':stats(e),'steep45':stats(e[steep>=45]),'cliff60':stats(e[steep>=60]),'bearing_cliff60':{str(k*45):stats(e[(steep>=60)&(bearing==k)]) for k in range(8)}}
  print('MEASURED VISUAL TRIANGLE GRID',step,json.dumps(results[str(step)]))
 # Native source directional gradients: uncompressed RGB encodes world
 # geometric normals from original 2.5m central differences. No artificial
 # height, rock fractures or mesh displacement. Texture sampling is visual.
 norm=np.sqrt(gx*gx+gz*gz+1.);normal=np.stack([-gx/norm,1/norm,-gz/norm],axis=-1);encoded=np.uint8(np.rint(np.clip(normal*.5+.5,0,1)*255));Image.fromarray(encoded,'RGB').save(arg.out/'schlern_source_normals.png',compress_level=6)
 # Actual slope visualization and independently measured external facing
 # camera candidate positions; these are geometry inspections, not routes.
 s8=np.uint8(np.clip(angle/90,0,1)*255);Image.fromarray(s8,'L').resize((1024,1024),Image.Resampling.BOX).save(arg.out/'schlern_measured_slope_overview.png')
 manifest={'schema':1,'original_float32_sha256':source_hash,'source_native_spacing_m':2.5,'source_world_post_origin':ORIGIN,'source_post_span_m':8400.0,'source_texture_pixels':[SIZE,SIZE],'normal_encoding':'RGB unsigned normalized [-1,1] world xyz; actual source central differences at 2.5m, no invented high-frequency detail; exact source height unchanged','physical_grid_spacing_m':1,'visual_mesh_error_at_actual_source_posts':results,'playable_cliff_degree_counts':{'45+':int(np.sum(steep>=45)),'60+':int(np.sum(steep>=60)),'75+':int(np.sum(steep>=75))},'normal_asset_sha256':hashlib.sha256((arg.out/'schlern_source_normals.png').read_bytes()).hexdigest(),'limitations':'nadir airborne LiDAR DTM is a single-valued heightfield; vertical/overhanging faces or sub-source detail cannot be recovered. Native source gradient displays measured lighting slope only, not additional geometry. Need denser 3D terrain scan or verified point cloud/photogrammetry for actual overhangs and submeter fractures.'}
 (arg.out/'cliff_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
 print('SOURCE ANGLES',manifest['playable_cliff_degree_counts']);print('NORMAL ASSET BYTES',(arg.out/'schlern_source_normals.png').stat().st_size)
if __name__=='__main__':main()
