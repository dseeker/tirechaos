#!/usr/bin/env python3
"""Build selective true surveyed elongated field boundary cores over real 0.5m DTM.
Exclude unclassified full-cell elevated lumps; preserve exact DSM only at measured narrow cores,
with a bounded one-meter shoulder and exact existing 2m seams. No object/species classification.
"""
import argparse, hashlib, json, struct, zlib
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi
from PIL import Image
DTMS={'430000_598000':'8eb3d845e538036f63ff380c361e9688dd0fdc366d2e38b508f21e9cdf0d3d65','431000_597000':'8f39b021822a760766ab153331482c2be73268cfa0f7d345a1d7459de9c4e852','431000_598000':'f11b3efd48965445dc3ff9f5817bdd5af836d14abf3c41eb3b592f55fc0bde7e','431000_599000':'edc12fc416658c959be7ca4881ca7ad63a8b1ea967916c541c0ef412f274264f'}
DSMS={'430000_598000':'067407f44f75e262a16e49f5a098068599dd1f8c5902c236fcfd5d2a2731dac3','431000_597000':'ccca10c29a49881d3dbc9af5e58c0b8940ed148c9a3277653781319184746105','431000_598000':'68ea2499b58ad7a46a0c3cd3a3be852980bbfa93198cdc089aab3d0d4519250a','431000_599000':'0075042c28ca1d29627ead33488c5292017a18e889ac5abe3cce8f3e68ddcb54'}
OLD_FINE={(37,21),(37,22),(38,21),(38,22),(39,22),(40,22),(40,23),(41,22),(41,23),(42,23),(43,23),(44,23)}
OLD_AUDIT_SHA='50329aaffcea0b694a25e936add57657bf56d06d313335de7b6fc8399aaf8490'
HEIGHT=42.395573
ORIGIN=(-1230,-1470)
PHYSICAL=(-230,-70,90,250)

def sha(f): return hashlib.sha256(Path(f).read_bytes()).hexdigest()
def raw_tile(path,key,digest):
 assert sha(path)==digest
 im=Image.open(path);e,n=map(int,key.split('_'))
 assert im.size==(2000,2000) and im.mode=='F' and im.tag_v2[33550]==(.5,.5,0.) and im.tag_v2[33922][3:5]==(float(e),float(n+1000))
 return np.asarray(im).copy()
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def norm(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def distance(cell,center=False):
 j,i=cell;x=ORIGIN[0]+i*40;z=ORIGIN[1]+j*40
 if center:return float(np.hypot(max(PHYSICAL[0]-x-20,x+20-PHYSICAL[2],0),max(PHYSICAL[1]-z-20,z+20-PHYSICAL[3],0)))
 return float(np.hypot(max(PHYSICAL[0]-x-40,x-PHYSICAL[2],0),max(PHYSICAL[1]-z-40,z-PHYSICAL[3],0)))
def selection(dtm_dir,dsm_dir,old_cells):
 dtm=np.full((6000,4000),-9999.,np.float32);dsm=dtm.copy();component_sources={}
 for key in DTMS:
  d=raw_tile(dtm_dir/(key+'.tif'),key,DTMS[key]);s=raw_tile(dsm_dir/(key+'.tif'),key,DSMS[key]);e,north=map(int,key.split('_'));xo=(e-430000)*2;yo=(600000-north-1000)*2
  dtm[yo:yo+2000,xo:xo+2000]=d;dsm[yo:yo+2000,xo:xo+2000]=s
  component_sources[key]={'actual_original_dtm_sha256':DTMS[key],'actual_original_dsm_sha256':DSMS[key]}
  del d,s
 # Label COMPLETE raised connected components over all four co-registered
 # survey tiles. Tall pixels are deliberately included in the labels; cutting
 # them out first would make artificial narrow fragments of a building/tree.
 valid=(dtm>-9999.)&(dsm>-9999.);residual=dsm-dtm
 raised=valid&(residual>=.4);lab,n=ndi.label(raised,np.ones((3,3)));del raised
 tall=valid&(residual>3.)
 grid=np.arange(-4,5);gx,gy=np.meshgrid(grid,grid);disk=(gx*gx+gy*gy)<=16
 tall_neighbors=ndi.binary_dilation(tall,structure=disk);incomplete=ndi.binary_dilation(~valid,structure=np.ones((3,3)))
 keep=np.zeros(n+1,bool);reject={'actual_complete_components':n,'actual_tall_connected_or_near_rejected':0,'actual_incomplete_source_rejected':0,'actual_non_linear_or_broad_rejected':0}
 for i,obj in enumerate(ndi.find_objects(lab),1):
  if obj is None or max(o.stop-o.start for o in obj)<16:continue
  component=lab[obj]==i;y,x=np.nonzero(component)
  if len(x)<20:continue
  # Reject entire complete components touching tall elevated mass or missing
  # source instead of slicing them into visually invented sharp ridges.
  if tall_neighbors[obj][component].any():reject['actual_tall_connected_or_near_rejected']+=1;continue
  if incomplete[obj][component].any():reject['actual_incomplete_source_rejected']+=1;continue
  vals=np.linalg.eigvalsh(np.cov(np.vstack([x,y])*.5));depth=ndi.distance_transform_edt(np.pad(component,1),sampling=.5)[1:-1,1:-1][component]
  if not (vals[1]>=5 and vals[0]<vals[1]/4 and len(x)*.25>=5 and np.quantile(depth,.95)<=1.85 and float(depth.max())<=2.25):reject['actual_non_linear_or_broad_rejected']+=1;continue
  keep[i]=True
 line=keep[lab];reject['actual_accepted_complete_narrow_components']=int(keep.sum());reject['actual_accepted_complete_component_source_posts']=int(line.sum())
 component_sources['complete_four_tile_classification']=reject
 del valid,residual,lab,tall,tall_neighbors,incomplete,keep
 scores={cell:int(line[cell[0]*80:(cell[0]+1)*80,cell[1]*80:(cell[1]+1)*80].sum()) for cell in old_cells}
 # Source valid cell including the half-meter post interpolation footprint.
 def valid(c):
  j,i=c;sl=np.s_[j*80-1:(j+1)*80+1,i*80-1:(i+1)*80+1];return (dtm[sl]>-9999.).all() and (dsm[sl]>-9999.).all()
 raw_select={c for c in old_cells-OLD_FINE if scores[c]>=16 and distance(c,True)<500 and distance(c)>=40 and valid(c)}
 # Preserve real longitudinal continuity where an elongated source component
 # actually crosses a neighboring old cell edge. No synthetic extensions.
 continuations=set()
 for j,i in sorted(raw_select):
  for dj,di in [(0,-1),(0,1),(-1,0),(1,0)]:
   c=(j+dj,i+di)
   if c not in old_cells or c in OLD_FINE or c in raw_select or scores[c]<4 or distance(c,True)>=525 or distance(c)<40 or not valid(c):continue
   if di:
    x=(i+(di>0))*80;y=slice(j*80,(j+1)*80);a=line[y,x-1];b=line[y,x]
   else:
    y=(j+(dj>0))*80;x=slice(i*80,(i+1)*80);a=line[y-1,x];b=line[y,x]
   if (a&b).any():continuations.add(c)
 assert len(raw_select)>=20 and len(continuations)<=30
 cells=sorted(raw_select|continuations)
 return cells,raw_select,continuations,scores,dtm,dsm,line,component_sources

def build(dtm_dir,dsm_dir,old_file,out):
 out.mkdir(exist_ok=True,parents=True);assert sha(old_file)==OLD_AUDIT_SHA
 p=np.load(old_file);old_cells={tuple(map(int,c)) for c in p['cells']};assert len(old_cells)==493 and OLD_FINE<=old_cells
 cells,primary,cont,scores,dtm,dsm,line,sources=selection(dtm_dir,dsm_dir,old_cells); C=set(cells);assert not C&OLD_FINE
 j0,i0=np.min(cells,axis=0);j1,i1=np.max(cells,axis=0)+1
 xx,zz=np.meshgrid(np.arange(i0*80,i1*80+1)*.5,np.arange(j0*80,j1*80+1)*.5)
 # Exact same existing parent 2m triangles, no overlapping material geometry.
 u=xx/2;v=zz/2;i=u.astype(np.int32);j=v.astype(np.int32);u-=i;v-=j;h=p['final'].astype(np.float64)
 a=h[j,i];b=h[j,i+1];c=h[j+1,i];d=h[j+1,i+1];base=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
 del i,j,u,v,a,b,c,d,h
 selected=np.zeros(base.shape,bool);edge=selected.copy();source=base.copy();bare=base.copy();component=np.zeros(base.shape,bool)
 for jj,ii in cells:
  a=(jj-j0)*80;b=(ii-i0)*80;sl=np.s_[a:a+81,b:b+81];selected[sl]=True
  y=jj*80-1;x=ii*80-1
  def posts(z):
   q=np.stack([z[y:y+81,x:x+81],z[y:y+81,x+1:x+82],z[y+1:y+82,x:x+81],z[y+1:y+82,x+1:x+82]],axis=-1).astype(np.float64);assert (q>-9999.).all();return q.mean(-1)-HEIGHT
  source[sl]=posts(dsm);bare[sl]=posts(dtm)
  component[sl]=line[y:y+81,x:x+81]|line[y:y+81,x+1:x+82]|line[y+1:y+82,x:x+81]|line[y+1:y+82,x+1:x+82]
  if (jj,ii-1) not in C:edge[a:a+81,b]=True
  if (jj,ii+1) not in C:edge[a:a+81,b+80]=True
  if (jj-1,ii) not in C:edge[a,b:b+81]=True
  if (jj+1,ii) not in C:edge[a+80,b:b+81]=True
 del dtm,dsm,line,xx,zz
 # Every old 12-cell border is treated as an unchanged 2m edge; its existing
 # 3m transition already matched this exact edge. New neighbors preserve it.
 dist=ndi.distance_transform_edt(~edge,sampling=.5);weight=smooth(dist/3.)*selected;del dist
 delta=source-bare
 core=component&selected&(delta>=.15)&(delta<=3.0)
 support_distance=ndi.distance_transform_edt(~core,sampling=.5)
 feature_weight=smooth(1.-support_distance/1.)*selected
 # Every support core and one-meter shoulder is separated by >=2m from
 # tall mass. Continuous positive measured height only, no hard slicing.
 assert float(delta[feature_weight>0].max())<=3.00001
 delta=np.maximum(delta,0.);del support_distance
 target=bare+delta*feature_weight
 final=base+(target-base)*weight;pure=selected&(weight==1)
 exact_core=pure&(feature_weight==1);exact_bare=pure&(feature_weight==0)
 assert (final[edge]==base[edge]).all() and np.max(np.abs(final[exact_core]-source[exact_core]))<1e-8 and np.max(np.abs(final[exact_bare]-bare[exact_bare]))<1e-8
 dz,dx=np.gradient(final,.5,.5);n=norm(np.stack((-dx,np.ones_like(dx),-dz),-1));del dz,dx
 dz,dx=np.gradient(base,.5,.5);bn=norm(np.stack((-dx,np.ones_like(dx),-dz),-1));del dz,dx
 n=norm(bn+(n-bn)*weight[...,None]);del bn
 pack=np.empty(base.shape,np.dtype([('h','<f4'),('n','<i2',(3,))]));pack['h']=final;pack['n']=np.round(n*32767).astype('<i2');del n
 raw=bytearray(struct.pack('<4sIIII',b'IDBE',len(cells),6561,len(cells)*12800,1))
 for jj,ii in cells:
  a=(jj-j0)*80;b=(ii-i0)*80;raw+=struct.pack('<ii',ii+725,jj+465);raw+=pack[a:a+81,b:b+81].tobytes()
 f=out/'scenic_complete_boundaries.bin';f.write_bytes(zlib.compress(raw,6));clear=min(map(distance,cells));assert clear>=40
 m={'license':'Contains Irish Public Sector Data (Office of Public Works) licensed CC BY 4.0','source_capture':'2021-08-27 to 2021-11-24','crs':'EPSG:2157 OSGM15','actual_source_inputs':sources,'existing_relief_audit_sha256':OLD_AUDIT_SHA,'actual_primary_cells':len(primary),'actual_continuity_cells':len(cont),'actual_total_cells':len(cells),'actual_unchanged_old_fine_cells':len(OLD_FINE),'actual_true_half_m_triangles':len(cells)*12800,'actual_retired_parent_2m_triangles':len(cells)*800,'actual_new_net_triangles':len(cells)*12000,'actual_unique_selected_posts':int(selected.sum()),'actual_pure_source_posts':int(pure.sum()),'actual_pure_DSM_core_posts':int(exact_core.sum()),'actual_pure_DTM_posts':int(exact_bare.sum()),'actual_bounded_feature_shoulder_posts':int((pure&~exact_core&~exact_bare).sum()),'actual_unclassified_elevated_posts_excluded':int((pure&(delta>=.4)&(feature_weight==0)).sum()),'actual_authored_3m_transition_posts':int((selected&~pure).sum()),'actual_raised_over_dtm_posts_ge_0_4m':int((pure&(delta*feature_weight>=.4)).sum()),'actual_raised_over_dtm_posts_ge_0_6m':int((pure&(delta*feature_weight>=.6)).sum()),'actual_residual_p50_p95_p99_max_m':np.percentile(delta[pure],[50,95,99,100]).tolist(),'actual_min_clearance_m':clear,'actual_physical_colliders':0,'actual_edge_f32_error_m':float(np.max(np.abs(pack['h'][edge].astype(np.float64)-base[edge]))),'actual_pure_DSM_core_f32_error_m':float(np.max(np.abs(pack['h'][exact_core].astype(np.float64)-source[exact_core]))),'actual_pure_DTM_f32_error_m':float(np.max(np.abs(pack['h'][exact_bare].astype(np.float64)-bare[exact_bare]))),'raw_bytes':len(raw),'raw_sha256':hashlib.sha256(raw).hexdigest(),'compressed_bytes':f.stat().st_size,'compressed_sha256':sha(f),'source_grid_cells_j_i':cells,'actual_per_cell_measured_raised_component_posts':{str(c):scores[c] for c in cells},'scope':'Actual source DTM with complete source-connected narrow elongated measured DSM cores, true tall-neighbor exclusion and bounded one-meter shoulder; unclassified elevated masses excluded without hard clipping. No object/species labels. Prior 12 fine cells unchanged; same-owner 2m replaced, no collision reach. 3m transition at external parent edges only.'}
 (out/'scenic-complete-boundaries-manifest.json').write_text(json.dumps(m,indent=2)+'\n');print(json.dumps({k:v for k,v in m.items() if not isinstance(v,(dict,list))},indent=2));np.savez_compressed(out/'actual-complete-boundary-audit.npz',i0=i0,j0=j0,selected=selected,edge=edge,weight=weight,actual_dsm=source,actual_dtm=bare,feature_weight=feature_weight,exact_core=exact_core,exact_bare=exact_bare,final=pack['h'],cells=cells)
if __name__=='__main__':
 ap=argparse.ArgumentParser();ap.add_argument('--dtm',type=Path,required=True);ap.add_argument('--dsm',type=Path,required=True);ap.add_argument('--old',type=Path,required=True);ap.add_argument('--out',type=Path,required=True);a=ap.parse_args();build(a.dtm,a.dsm,a.old,a.out)
