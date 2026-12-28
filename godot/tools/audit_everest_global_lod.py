#!/usr/bin/env python3
"""All-64-tile actual source-only adaptive mesh feasibility. No renderer/physics.
All source-invalid faces exact old 30m triangulated surface, full stage audit.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from pyproj import Transformer
from pack_everest_relative_review import ARRAY_SHA,SOURCE_SHA,BASE_SHA,MANIFEST_SHA,KEYS,N
from pack_everest_uncertainty_review import native_flags,taper,QUALITY_AUDIT_SHA
G=1537; C=256; COUNT=G*G; STEP=6; TILE_CELLS=32

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def alltri(q,cm):
 for valid,active in [(q[:-1,:-1]&q[:-1,1:]&q[1:,:-1],(cm[:-1,:-1]!=0)|(cm[:-1,1:]!=0)|(cm[1:,:-1]!=0)),(q[:-1,1:]&q[1:,:-1]&q[1:,1:],(cm[:-1,1:]!=0)|(cm[1:,:-1]!=0)|(cm[1:,1:]!=0))]:assert not np.any(~valid&active)
def residual_grid(cm,step):
 # Piecewise linear on the original descending diagonal: same as exact source mesh.
 zz,xx=np.meshgrid(np.arange(G),np.arange(G),indexing='ij');i=np.minimum(xx//step,(G-1)//step-1)*step;j=np.minimum(zz//step,(G-1)//step-1)*step;f=(xx-i)/step;g=(zz-j)/step
 a=cm[j,i].astype(float);b=cm[j,i+step].astype(float);c=cm[j+step,i].astype(float);d=cm[j+step,i+step].astype(float)
 return np.where(f+g<=1,a+(b-a)*f+(c-a)*g,d+(c-d)*(1-f)+(b-d)*(1-g))
def cellreduce(a,op):
 # Include all seven posts per 30m cell (edge vertices deliberately shared).
 result=np.zeros((C,C),dtype=a.dtype) if op=='max' else np.ones((C,C),dtype=a.dtype)
 for dz in range(7):
  for dx in range(7):
   sample=a[dz:dz+C*6:6,dx:dx+C*6:6]
   if op=='max':np.maximum(result,sample,out=result)
   else:result &= sample
 return result
def edge_steps(lod):
 # Neighbor edges always use the finest incident step, all nested 1,3,6.
 top=lod.copy();bottom=lod.copy();left=lod.copy();right=lod.copy()
 top[1:]=np.minimum(lod[1:],lod[:-1]);bottom[:-1]=np.minimum(lod[:-1],lod[1:]);left[:,1:]=np.minimum(lod[:,1:],lod[:,:-1]);right[:,:-1]=np.minimum(lod[:,:-1],lod[:,1:])
 assert np.array_equal(top[1:],bottom[:-1]) and np.array_equal(left[:,1:],right[:,:-1]);return top,right,bottom,left

def triangles_for_cell(cx,cz,s,edge):
 """Integer 5m source keys scaled by3 to allow exact triangle centroids.
 Base triangle perimeter inserted only where crossing an edge to finer neighbor.
 Centroid fan remains on old plane if all residuals zero; no T-junction.
 """
 top,right,bottom,left=edge;O=(cx*6*3,cz*6*3)
 def k(p):return (O[0]+p[0]*3,O[1]+p[1]*3)
 def perimeter(a,b):
  ax,az=a;bx,bz=b;st=s
  if az==bz==0:st=top
  elif ax==bx==6:st=right
  elif az==bz==6:st=bottom
  elif ax==bx==0:st=left
  if st>=s:return [k(a)]
  assert (abs(ax-bx)+abs(az-bz))==s
  n=s//st;return [k((ax+(bx-ax)*i//n,az+(bz-az)*i//n)) for i in range(n)]
 for z in range(0,6,s):
  for x in range(0,6,s):
   a=(x,z);b=(x+s,z);c=(x,z+s);d=(x+s,z+s)
   for tri in ((a,b,c),(b,d,c)):
    poly=perimeter(tri[0],tri[1])+perimeter(tri[1],tri[2])+perimeter(tri[2],tri[0]);assert len(poly)>=3
    if len(poly)==3:yield tuple(poly)
    else:
     center=(O[0]+sum(p[0] for p in tri),O[1]+sum(p[1] for p in tri))
     for i,p in enumerate(poly):yield (center,p,poly[(i+1)%len(poly)])

def expected_boundary(cx,cz,edge):
 top,right,bottom,left=edge;ox=cx*18;oz=cz*18
 seq=[[(ox+i*3,oz) for i in range(0,7,top)],[(ox+18,oz+i*3) for i in range(0,7,right)],[(ox+i*3,oz+18) for i in range(0,7,bottom)],[(ox,oz+i*3) for i in range(0,7,left)]]
 return {tuple(sorted((p[i],p[i+1]))) for p in seq for i in range(len(p)-1)}
def topo_policy(lod,proof=False):
 edges=edge_steps(lod);sides=np.stack(edges);n=6//lod
 # Without stitching, 2n² triangles. Each affected base triangle with k
 # extra boundary points becomes (3+k) fan triangles instead of one.
 # Each external edge contributes (6/neighbor step - 6/own step) new points;
 # plus two triangles per affected base triangle (corner overlap handled below).
 extra=(6//sides-n[None,:,:]);assert np.all(extra>=0)
 affected=np.sum((sides<lod[None,:,:])*n[None,:,:],axis=0)
 # Top and left are on the same first triangle at TL; right and bottom on
 # the same second at BR. In both cases two affected edges share one fan.
 affected-=((sides[0]<lod)&(sides[3]<lod)).astype(int);affected-=((sides[1]<lod)&(sides[2]<lod)).astype(int)
 triangles=2*n*n+extra.sum(0)+2*affected
 # Vertex upper bound per 30m cell including independent edges and centroids;
 # shared vertices lower real payload; per-cell unshared upper bound is safe.
 vertices=(n+1)*(n+1)+extra.sum(0)+affected
 count=int(triangles.sum());vmax=int(vertices.sum())
 report={'cell_counts_30m_15m_5m':[int((lod==s).sum()) for s in (6,3,1)],'triangles':count,'stitch_fan_triangles_over_regular':int((triangles-2*n*n).sum()),'max_unshared_vertex_count':vmax,'mesh_payload_upper_bound_bytes':vmax*40+count*12,'mesh_payload_definition':'40 bytes/vertex position+normal+RGBA float, 12 bytes/triangle uint32 indices; array payload only, not process/GPU measurement'}
 if proof:
  # Exhaustively verify every distinct possible local step combination used
  # across ALL cells. Translation does not alter topology. Shared final edge
  # sequences are independently proven equal above for all 256x256 cells.
  combos,counts=np.unique(np.stack((lod,*edges),axis=-1).reshape(-1,5),axis=0,return_counts=True);observed=0;obs_v=0
  for row,ncells in zip(combos,counts):
   s,*e=map(int,row);ts=list(triangles_for_cell(0,0,s,e));inc={};area=0;vs=set()
   for t in ts:
    assert len(set(t))==3
    a,b,c=t;cross=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);assert cross>0;area+=cross;vs.update(t)
    for i in range(3):key=tuple(sorted((t[i],t[(i+1)%3])));inc[key]=inc.get(key,0)+1
   assert area==2*18*18 and all(i in (1,2) for i in inc.values())
   assert {k for k,v in inc.items() if v==1}==expected_boundary(0,0,e)
   observed+=len(ts)*int(ncells);obs_v+=len(vs)*int(ncells)
  assert observed==count and obs_v==vmax
  # Exact payload with mesh chunk-local vertex reuse; small grid of 64 chunks.
  actual_v=0;actual_t=0;tile_counts={}
  for tz in range(8):
   for tx in range(8):
    unique=set();nt=0
    for z in range(tz*32,(tz+1)*32):
     for x in range(tx*32,(tx+1)*32):
      s=int(lod[z,x]);e=[int(v[z,x]) for v in edges]
      for t in triangles_for_cell(x,z,s,e):unique.update(t);nt+=1
    actual_v+=len(unique);actual_t+=nt;tile_counts[f'{tx},{tz}']={'vertices':len(unique),'triangles':nt}
  assert actual_t==count and actual_v<=vmax
  report.update({'distinct_local_topologies_proven':len(combos),'all_neighbor_edges_match':True,'exact_tile_local_vertex_count':actual_v,'mesh_payload_bytes_with_chunk_vertex_reuse':actual_v*40+actual_t*12,'tile_counts':tile_counts})
 return report

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('relative',type=Path);p.add_argument('source',type=Path);p.add_argument('old_manifest',type=Path);p.add_argument('quality_audit',type=Path);p.add_argument('out',type=Path);p.add_argument('old_resource',type=Path);p.add_argument('quality_pack',type=Path);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 assert sha(a.relative)==ARRAY_SHA and sha(a.source)==SOURCE_SHA and sha(a.old_manifest)==MANIFEST_SHA and sha(a.quality_audit)==QUALITY_AUDIT_SHA and sha(a.old_resource)==BASE_SHA
 m=json.loads(a.old_manifest.read_text());data=np.load(a.relative);base=data['baseline_m'];candidate=data['candidate_m'];q0=data['qualified'];assert base.shape==(G,G);lat,lon=m['center_lat_lon'];mx,mz=m['meters_per_degree_lon_lat'];flags=native_flags(a.source,m);tree=cKDTree(flags);tx=Transformer.from_crs(4326,32645,always_xy=True)
 # Actual global source quality mask, no isolated tile-edge taper. One
 # immutable world grid so adjacent tiles share exactly the same samples.
 q=np.empty_like(q0);cm=np.empty((G,G),dtype='<i2');max_round=0.;x=data['x_m'];z=data['z_m'];edge_affected=0;edge_removed=0
 for start in range(0,G,64):
  stop=min(G,start+64);X,Z=np.meshgrid(x,z[start:stop]);e,n=tx.transform(lon+X/mx,lat-Z/mz);dist=tree.query(np.stack([e.ravel(),n.ravel()],axis=1))[0].reshape(X.shape);q[start:stop]=q0[start:stop]&(dist>12.);raw=(candidate[start:stop].astype(float)-base[start:stop].astype(float))*taper(dist-12.);outer=np.minimum(np.minimum(X-x[0],x[-1]-X),np.minimum(Z-z[0],z[-1]-Z));t=np.clip(outer/30.,0,1);t=t*t*(3-2*t);before=np.rint(raw*100.);raw*=t;quant=np.rint(raw*100.);edge_affected+=int((before!=quant).sum());edge_removed+=int(((before!=0)&(quant==0)).sum());assert np.max(abs(quant))<32767;max_round=max(max_round,float(np.max(abs(raw-quant/100.))));cm[start:stop]=quant.astype('<i2')
 assert not np.any(cm[~q]);assert not np.any(cm[::6,::6]);assert not np.any(cm[0]) and not np.any(cm[-1]) and not np.any(cm[:,0]) and not np.any(cm[:,-1]);alltri(q,cm)
 # Prior isolated tile quality masks must remain identical. Only the prior
 # deliberately artificial internal tile-edge taper is removed. Global
 # source residual within each previous tile's 30m interior is reproduced
 # to at most 1cm, differing only by previous double quantization.
 qp=a.quality_pack/'uncertainty-review-manifest.json';assert sha(qp)=='30f1adc11c99be922cd7f840fecd3d07b1ee06a24e7178aa3552b6843d66c766';prior=json.loads(qp.read_text());prior_checks={}
 for name,(txi,tzi) in KEYS.items():
  pth=a.quality_pack/(name+'.bin');assert sha(pth)==prior['tiles'][name]['sha256'];b=pth.read_bytes();oldq=np.frombuffer(b,dtype='u1',offset=N*N*5,count=N*N).reshape(N,N).astype(bool);oldcm=np.frombuffer(b,dtype='<i2',offset=N*N*2,count=N*N).reshape(N,N);section=np.s_[tzi*192:tzi*192+N,txi*192:txi*192+N];assert np.array_equal(oldq,q[section]);inner=cm[section][6:-6,6:-6];difference=int(np.max(np.abs(inner.astype(int)-oldcm[6:-6,6:-6].astype(int))));assert difference<=1;prior_checks[name]={'strict_valid_identical':True,'interior_max_diff_cm_previous_double_rounding':difference}
 e30=cellreduce(np.abs(cm.astype(float)), 'max');e15=cellreduce(np.abs(cm-residual_grid(cm,3)),'max');fully=cellreduce(q,'all');active=e30>0;mixed=~fully&active
 # Source invalid or partly qualified cells containing real relative detail
 # must stay 5m; no coarse interpolation across unqualified source.
 report={'schema':'tire-chaos-everest-global-lod-feasibility-v1','source_sha256':SOURCE_SHA,'relative_sha256':ARRAY_SHA,'old_manifest_sha256':MANIFEST_SHA,'quality_audit_sha256':QUALITY_AUDIT_SHA,'vertical_datum':'unresolved, relative relief only','tile_layout':'8x8, each960m, one globally shared 5m post grid; no INTERNAL per-tile edge taper; 30m smooth inward taper only on absolute world perimeter','world_perimeter_taper_modified_posts':edge_affected,'world_perimeter_taper_zeroed_posts':edge_removed,'old_resource_sha256':BASE_SHA,'prior_isolated_quality_controls':prior_checks,'source_quality_valid_posts':int(q.sum()),'modified_posts':int((cm!=0).sum()),'max_abs_relative_cm':int(np.max(abs(cm.astype(int)))),'max_quantization_error_m':max_round,'all_source_invalid_triangles_exact_old':True,'all_outer_boundary_exact_old':True,'all_original_30m_posts_exact_old':True,'active_30m_cells':int(active.sum()),'mixed_source_active_30m_cells_force_5m':int(mixed.sum()),'control_30m_faces':2*C*C,'uniform_5m_faces':2*(G-1)**2,'policies':{},'tiles':{}}
 for tz in range(8):
  for txi in range(8):
   sl=np.s_[tz*32:(tz+1)*32,txi*32:(txi+1)*32];report['tiles'][f'{txi},{tz}']={'active_cells':int(active[sl].sum()),'strict_full_cells':int(fully[sl].sum()),'mixed_source_active_cells':int(mixed[sl].sum()),'max_30m_error_m':float(e30[sl].max()/100.),'max_15m_error_m':float(e15[sl].max()/100.)}
 # Static worst-case error envelope. Stitch insertion deviates from chosen
 # coarser triangle plane by at most its own error, so candidate difference
 # <=2x original approximation error; use half budget for level selection.
 # Exact 0 means no measured residual is omitted. Never interpolate invalid.
 for budget_m in [0.,.5,1.,2.,4.,8.]:
  cutoff=budget_m*100/2;lod=np.ones((C,C),dtype=np.int16);lod[(e15<=cutoff)&fully]=3;lod[(e30<=cutoff)&fully]=6;lod[~active]=6;assert np.all(lod[mixed]==1)
  if budget_m==0.:assert np.all(e30[lod==6]==0) and np.all(e15[lod==3]==0)
  e=np.where(lod==6,e30,np.where(lod==3,e15,0.));assert float(e.max()*2/100)<=budget_m+1e-8
  # Full exact topology and per-chunk vertex-reuse proof for 2m policy;
  # every policy has actual triangle/memory bound and all shared edges.
  final=topo_policy(lod,proof=(budget_m==2.));final.update({'conservative_stitched_world_vertical_error_bound_m':float(e.max()*2/100),'mixed_source_active_cells_force_5m':True,'all_invalid_cells_exact_old_fallback':True});report['policies'][str(budget_m)]=final
  if budget_m==2.:
   # Source-only reusable compact pack: signed int16 residual cm + strict
   # uint8 validity per global sample, and per-30m-cell 1/3/6 step byte.
   payload=cm.tobytes()+q.astype('u1').tobytes()+lod.astype('u1').tobytes();pack=a.out/'global-lod-2m.bin';pack.write_bytes(payload);report['pack']={'sha256':sha(pack),'bytes':len(payload),'encoding':'global 1537x1537 int16le cm then uint8 strict valid, followed by 256x256 uint8 step; row-major','static_policy':'2m conservative vertical bound; not actual screen-space LOD'}
 mp=a.out/'global-lod-audit.json';mp.write_text(json.dumps(report,indent=2,sort_keys=True)+'\n');print(json.dumps({k:v for k,v in report.items() if k not in ('tiles','policies')},indent=2));print({k:{x:y for x,y in v.items() if x not in ('tile_counts',)} for k,v in report['policies'].items()});print('manifest SHA256',sha(mp))
if __name__=='__main__':main()
