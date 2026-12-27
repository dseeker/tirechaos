#!/usr/bin/env python3
"""Direct actual OPW .5m DSM replacement of selected already-surveyed Dingle
2m distant land cells. Off reachable domain. No inferred object/stone geometry.
Only genuine elevated linear field features visible in co-registered ortho.
"""
import argparse,hashlib,json,struct,zlib
from pathlib import Path
from PIL import Image
import numpy as np
from scipy.ndimage import distance_transform_edt
DSM='067407f44f75e262a16e49f5a098068599dd1f8c5902c236fcfd5d2a2731dac3'
DTM='8eb3d845e538036f63ff380c361e9688dd0fdc366d2e38b508f21e9cdf0d3d65'
# Actual measured raised feature corridors identified in source ortho + DSM.
# Full 40m source cells include every adjacent terrain feature unchanged.
CELLS=[(37,21),(37,22),(38,21),(38,22),(39,22),(40,22),(40,23),(41,22),(41,23),(42,23),(43,23),(44,23)]
def sha(x):return hashlib.sha256(Path(x).read_bytes()).hexdigest()
def read(path,digest):
 assert sha(path)==digest
 a=Image.open(path);assert a.size==(2000,2000) and a.mode=='F' and a.tag_v2[33550]==(.5,.5,0.) and a.tag_v2[33922][3:5]==(430000.,599000.)
 return np.asarray(a).copy()
def smooth(a):a=np.clip(a,0,1);return a*a*(3-2*a)
def norm(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def build(dsm,dtm,old,out):
 out.mkdir(exist_ok=True,parents=True);ds=read(dsm,DSM);dt=read(dtm,DTM)
 p=np.load(old);source_cells=set(map(tuple,p['cells']));assert set(CELLS)<=source_cells
 # bounding region in the exact source's world grid. one global fine lattice
 # ensures shared cell heights/normals bit identical, no stacked surfaces.
 j0,i0=np.min(CELLS,axis=0);j1,i1=np.max(CELLS,axis=0)+1
 xx,zz=np.meshgrid(np.arange(i0*80,i1*80+1)*.5,np.arange(j0*80,j1*80+1)*.5)
 # triangle-linear existing actual 2m relief, exact along every edge.
 u=xx/2;v=zz/2;i=u.astype(int);j=v.astype(int);u-=i;v-=j;h=p['final'].astype(np.float64)
 a=h[j,i];b=h[j,i+1];c=h[j+1,i];d=h[j+1,i+1]
 base=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
 # Actual raw sample centers at .25m, exact 4 post interpolation, anchor.
 y=(zz*2).astype(int)-2000-1;x=(xx*2).astype(int)-1
 def posts(a):
  q=np.stack([a[y,x],a[y+1,x],a[y,x+1],a[y+1,x+1]],axis=-1).astype(np.float64)
  return q.mean(-1)-42.395573,(q>-9999.).all(-1)
 near,ok=posts(ds);bare,ok2=posts(dt)
 selected=np.zeros(base.shape,bool);edge=selected.copy();cellset=set(CELLS)
 for jj,ii in CELLS:
  a=(jj-j0)*80;b=(ii-i0)*80;selected[a:a+81,b:b+81]=True
  if (jj,ii-1) not in cellset:edge[a:a+81,b]=True
  if (jj,ii+1) not in cellset:edge[a:a+81,b+80]=True
  if (jj-1,ii) not in cellset:edge[a,b:b+81]=True
  if (jj+1,ii) not in cellset:edge[a+80,b:b+81]=True
 assert (ok[selected]&ok2[selected]).all();assert (near[selected]>-100).all()
 weight=smooth(distance_transform_edt(~edge,sampling=.5)/3.)*selected
 final=base+(near-base)*weight
 assert (final[edge]==base[edge]).all()
 residual=near-bare
 pure=selected&(weight==1)
 assert np.max(np.abs(final[pure]-near[pure]))<1e-8
 # Expected geometric normal; do not stylize raised source features.
 dz,dx=np.gradient(final,.5,.5);n=norm(np.stack((-dx,np.ones_like(dx),-dz),-1));dz,dx=np.gradient(base,.5,.5);nb=norm(np.stack((-dx,np.ones_like(dx),-dz),-1));n=norm(nb+(n-nb)*weight[...,None]);
 pack=np.empty(base.shape,np.dtype([('h','<f4'),('n','<i2',(3,))]));pack['h']=final;pack['n']=np.round(n*32767).astype('<i2')
 raw=bytearray(struct.pack('<4sIIII',b'IDF5',len(CELLS),6561,len(CELLS)*12800,1))
 for jj,ii in CELLS:
  a=(jj-j0)*80;b=(ii-i0)*80;raw+=struct.pack('<ii',ii+725,jj+465);raw+=pack[a:a+81,b:b+81].tobytes()
 assert np.max(np.abs(final[edge]-base[edge]))==0
 # min distance of every new fine cell from actual 320m physical domain.
 clear=[]
 for jj,ii in CELLS:
  x=-1230+ii*40;z=-1470+jj*40
  clear.append(np.hypot(max(-230-x-40,x-90,0),max(-70-z-40,z-250,0)))
 assert min(clear)>=40
 f=out/'scenic_surface_dsm.bin';f.write_bytes(zlib.compress(raw,6))
 m={'license':'Contains Irish Public Sector Data (Office of Public Works) licensed under CC BY 4.0','source_capture':'2021-08-27 to 2021-11-24','crs':'EPSG:2157 OSGM15','source_original_dsm_sha256':DSM,'source_original_dtm_sha256':DTM,'existing_relief_audit_sha256':sha(old),'actual_cells':len(CELLS),'actual_same_source_2m_faces_replaced':len(CELLS)*800,'actual_true_half_m_faces':len(CELLS)*12800,'actual_unique_selected_posts':int(selected.sum()),'actual_pure_dsm_posts':int(pure.sum()),'actual_authored_3m_transition_posts':int((selected&~pure).sum()),'actual_raised_over_dtm_posts_ge_0_3m':int((pure&(residual>=.3)).sum()),'actual_raised_over_dtm_posts_ge_0_6m':int((pure&(residual>=.6)).sum()),'actual_residual_p50_p95_p99_max_m':np.percentile(residual[pure],[50,95,99,100]).tolist(),'actual_min_clearance_m':float(min(clear)),'actual_physical_colliders':0,'actual_edge_f32_error_m':float(np.max(np.abs(pack['h'][edge].astype(np.float64)-base[edge]))),'actual_pure_dsm_f32_error_m':float(np.max(np.abs(pack['h'][pure].astype(np.float64)-near[pure]))),'raw_bytes':len(raw),'raw_sha256':hashlib.sha256(raw).hexdigest(),'compressed_bytes':f.stat().st_size,'compressed_sha256':sha(f),'source_grid_cells_j_i':CELLS,'scope':'Actual raised surface geometry, not classified wall/vegetation or object scan. Visual only in source-supported remote area beyond physical domain. Replaces same-owner true 2m faces, not an overlay.'}
 (out/'scenic-surface-dsm-manifest.json').write_text(json.dumps(m,indent=2)+'\n');print(json.dumps(m,indent=2));np.savez_compressed(out/'actual-dsm-audit.npz',base=base,actual_dsm=near,actual_dtm=bare,final=pack['h'],selected=selected,edge=edge,weight=weight,cells=CELLS)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--dsm',type=Path,required=True);p.add_argument('--dtm',type=Path,required=True);p.add_argument('--old',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();build(a.dsm,a.dtm,a.old,a.out)
