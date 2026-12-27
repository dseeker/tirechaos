#!/usr/bin/env python3
"""Conservative measured source cliff visual mesh. Every vertex is original
class-2 OPW COPC ground observation; no synthetic points/smoothing/closure.
Local tangent-plane Delaunay facets require >=2 vertex votes, sub-meter
3D edge and local normal support. Only old-classified-ocean above-wave
facets are considered no-overlap additive visual candidates; no old cuts.
"""
from pathlib import Path
import argparse,hashlib,json,struct,zlib,time
import numpy as np
from scipy import ndimage as ndi
from scipy.spatial import cKDTree,Delaunay,QhullError
from laspy.copc import CopcReader,Bounds
from PIL import Image
parser=argparse.ArgumentParser();parser.add_argument('--copc',type=Path,required=True);parser.add_argument('--source-root',type=Path,required=True);parser.add_argument('--out',type=Path,required=True);args=parser.parse_args();R=args.out;R.mkdir(parents=True,exist_ok=True);P=args.source_root;RAW=args.copc;SHA='f4f0c73fa9239957cef26e795a8397098d1e1391c31ec56b9b29f17082958f34';assert hashlib.sha256(RAW.read_bytes()).hexdigest()==SHA
OX=431230.;OZ=598530.;HEIGHT=42.395573;SEA=json.loads((P/'ocean-context-manifest.json').read_text())['scene_mean_sea_level_m'];VOX=.38;MAX_EDGE=1.02
bounds=Bounds(np.array([431175.,598000.]),np.array([431390.,598232.]))
with CopcReader.open(RAW) as c:
 h=c.header;assert h.point_count==15575941 and np.array_equal(h.scales,[.01,.01,.01]);pts=c.query(bounds)
meta={'actual_provider_source_url':'https://s3.eu-west-1.amazonaws.com/catalogue.floodinfo.opw/coastal_aerial_lidar_survey_2021_sw_coast/pointcloud/itm/osgm15/431000_598000.copc.laz','actual_provider_source_feature':'floodmaps_coastalsurvey2021southtowestcoast.51','actual_source_sha256':SHA,'actual_source_points':15575941,'actual_crs':'EPSG2157 / ITM OSGM15 per source catalogue and WKT','actual_capture_date':'27 Aug 2021 – 24 Nov 2021','license':'Contains Irish Public Sector Data (Office of Public Works) licensed CC BY 4.0','actual_query_bounds_itm':[431175,598000,431390,598232],'actual_query_points':len(pts),'actual_voxel_max_m':VOX,'actual_max_supported_triangle_edge_m':MAX_EDGE}
cls=np.asarray(pts.classification);ok=~np.asarray(pts.withheld,dtype=bool)&~np.asarray(pts.synthetic,dtype=bool);xx=np.asarray(pts.x)-OX;yy=np.asarray(pts.z)-HEIGHT;zz=OZ-np.asarray(pts.y);water=np.stack([xx[ok&(cls==9)],yy[ok&(cls==9)],zz[ok&(cls==9)]],axis=1);water_tree=cKDTree(water[:,[0,2]])
good=ok&(cls==2)&(yy>=-43.7)&(yy<=-5.);ground=np.stack([xx[good],yy[good],zz[good]],axis=1);del pts,cls,xx,yy,zz,ok
# Identify three largest measured multi-height components, not inferred rock type.
ox=-55.;oz=298.;nx=430;nz=464
ix=np.floor((ground[:,0]-ox)/.5).astype(np.int32);iz=np.floor((ground[:,2]-oz)/.5).astype(np.int32);v=(ix>=0)&(ix<nx)&(iz>=0)&(iz<nz);ground=ground[v];ix=ix[v];iz=iz[v];idx=iz*nx+ix
lo=np.full(nz*nx,np.inf,np.float32);hi=np.full_like(lo,-np.inf);ct=np.zeros(lo.shape,np.int32);np.minimum.at(lo,idx,ground[:,1]);np.maximum.at(hi,idx,ground[:,1]);np.add.at(ct,idx,1)
lo=lo.reshape(nz,nx);hi=hi.reshape(nz,nx);ct=ct.reshape(nz,nx);spread=hi-lo;steep=(ct>=3)&(spread>=.75)&(lo>=-43.5)&(hi<-7.)
lab,n=ndi.label(steep,np.ones((3,3)));counts=np.bincount(lab.ravel());counts[0]=0;ids=np.argsort(counts)[-3:][::-1];assert counts[ids[-1]]>400,counts[ids]
mask_img=np.asarray(Image.open(P/'ocean_source_mask.png').convert('RGB'))
reports=[];allv=[];alln=[];alltri=[];cuttri=[];source_vertices=[]
for bi,cid in enumerate(ids):
 mask=lab==cid;patch=ndi.binary_dilation(mask,iterations=4);g=ground[patch[iz,ix]];s_count=len(g);assert s_count>3000
 # Representative real point nearest voxel center; do not average/move any source coordinate.
 vox=np.floor(g/VOX).astype(np.int32);base=vox.min(0);dims=vox.max(0)-base+1;z=vox-base;keys=(z[:,0].astype(np.int64)*dims[1]+z[:,1])*dims[2]+z[:,2];center=(vox.astype(float)+.5)*VOX;cost=np.square(g-center).sum(1);order=np.lexsort((cost,keys));_,first=np.unique(keys[order],return_index=True);g=g[order[first]];tree=cKDTree(g)
 print('group',bi,'actual steep bins',int(counts[cid]),'raw true class2 vertices',s_count,'representatives',len(g),flush=True)
 dd,nn=tree.query(g,k=18,workers=2);near=dd<=MAX_EDGE
 # PCA using exact neighbors, no vertex displacement. Reject noisy local patches.
 weights=near.astype(np.float64);sw=weights.sum(1);near_pts=g[nn];mean=(near_pts*weights[:,:,None]).sum(1)/sw[:,None];off=(near_pts-mean[:,None,:])*weights[:,:,None];cov=np.einsum('nki,nkj->nij',off,off)/sw[:,None,None];vals,bases=np.linalg.eigh(cov);norm=bases[:,:,0];good=(sw>=6)&(vals[:,1]>.005)&(vals[:,0]<=.30*vals[:,1]);del near_pts,off,cov,bases,vals,weights
 # Orient real surface normal generally upward at upper ledges, outward toward
 # actual classified water where sidewall is steep. Two-sided visual material.
 _,wn=water_tree.query(g[:,[0,2]]);tow=water[wn][:,[0,2]]-g[:,[0,2]];sign=np.where(abs(norm[:,1])>.6,norm[:,1],np.sum(norm[:,[0,2]]*tow,axis=1));norm[sign<0]*=-1.
 vote={};quality={}
 for i in np.flatnonzero(good):
  cand=nn[i,1:][near[i,1:]];cand=cand[good[cand]];delta=g[cand]-g[i];valid=(np.abs(delta@norm[i])<=.27)&(np.abs(norm[cand]@norm[i])>=.55);cand=cand[valid];delta=delta[valid]
  if len(cand)<3:continue
  axis=np.array([0.,1.,0.]) if abs(norm[i,1])<.9 else np.array([1.,0.,0.]);t1=np.cross(norm[i],axis);t1/=np.linalg.norm(t1);t2=np.cross(norm[i],t1);uv=np.column_stack([delta@t1,delta@t2]);uv=np.vstack([np.zeros((1,2)),uv]);mapidx=np.r_[i,cand]
  try:local=Delaunay(uv)
  except QhullError:continue
  for t in local.simplices:
   if 0 not in t:continue
   ids0=mapidx[t];a,b,c=g[ids0];e1=b-a;e2=c-a;n=np.cross(e1,e2);mag=np.linalg.norm(n);edges=np.array([np.linalg.norm(e1),np.linalg.norm(e2),np.linalg.norm(c-b)])
   if mag<.024 or edges.max()>MAX_EDGE or mag/max(edges.max()**2,1e-8)<.14:continue
   n/=mag
   if np.min(np.abs(norm[ids0]@n))<.64:continue
   key=tuple(sorted(map(int,ids0)));vote[key]=vote.get(key,0)+1;quality[key]=mag/max(edges.max()**2,1e-8)
 # At least two local Delaunay votes and no >2 faces sharing actual edges.
 edges={};faces=[]
 for ids0 in sorted((k for k,q in vote.items() if q>=2),key=lambda q:(-vote[q],-quality[q],q)):
  links=[(ids0[0],ids0[1]),(ids0[0],ids0[2]),(ids0[1],ids0[2])]
  if any(edges.get(edge,0)>=2 for edge in links):continue
  for edge in links:edges[edge]=edges.get(edge,0)+1
  a,b,c=g[list(ids0)];n0=np.cross(b-a,c-a);n0/=np.linalg.norm(n0);normal=norm[list(ids0)].mean(0)
  faces.append(ids0 if n0@normal>0. else (ids0[0],ids0[2],ids0[1]))
 faces=np.array(faces,np.int32);real_edges=np.linalg.norm(g[faces]-g[faces[:,[1,2,0]]],axis=2)
 print(' group',bi,'faces',len(faces),'good points',int(good.sum()),'max real edge',real_edges.max(),flush=True)
 # All above-water facets entirely inside current old ocean class are truly
 # missing from the old visual heightfield, not overlaid on existing land.
 q=g[faces];source_x=np.rint((q[:,:,0]+30230)/40).astype(int);source_z=np.rint((q[:,:,2]+20070)/40).astype(int);m=mask_img[source_z,source_x];old_ocean=(m[:,:,0]>128)&(m[:,:,1]>128);new=(old_ocean.all(1))&(q[:,:,1].min(1)>SEA+.025)
 # Prevent triangles spanning a nearest-class seam: also check midpoints and barycenter.
 mids=np.concatenate([(q+q[:,[1,2,0]])*.5,q.mean(1)[:,None,:]],axis=1);mm=mask_img[np.rint((mids[:,:,2]+20070)/40).astype(int),np.rint((mids[:,:,0]+30230)/40).astype(int)];new&=((mm[:,:,0]>128)&(mm[:,:,1]>128)).all(1)
 offset=sum(len(v) for v in allv);allv.append(g);alln.append(norm);alltri.append(faces+offset);cuttri.append(faces[new]+offset)
 area=np.linalg.norm(np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]),axis=1)*.5
 ns=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]);ns=ns/np.linalg.norm(ns,axis=1)[:,None]
 rr={'actual_group_index':bi,'actual_steep_bins':int(counts[cid]),'actual_raw_class2_points':s_count,'actual_selected_representative_points':len(g),'actual_local_planar_points':int(good.sum()),'actual_supported_triangles':len(faces),'actual_no_overlap_old_ocean_triangles':int(new.sum()),'actual_true_surface_area_m2':float(area.sum()),'actual_true_old_ocean_surface_area_m2':float(area[new].sum()),'actual_triangle_edge_max_m':float(real_edges.max()),'actual_triangle_min_vote_count':int(min(vote[tuple(sorted(t))] for t in faces)),'actual_face_normal_y_abs_quantiles':np.quantile(abs(ns[:,1]),[0,.25,.5,.75,1]).tolist(),'actual_no_overlap_normal_y_abs_quantiles':np.quantile(abs(ns[new,1]),[0,.25,.5,.75,1]).tolist() if new.any() else [],'actual_xz_bounds':[[float(g[:,0].min()),float(g[:,2].min())],[float(g[:,0].max()),float(g[:,2].max())]],'actual_y_bounds':[float(g[:,1].min()),float(g[:,1].max())]};reports.append(rr);print(json.dumps(rr),flush=True)
V=np.vstack(allv);N=np.vstack(alln);F=np.vstack(alltri);NO=np.vstack(cuttri);used=np.unique(NO);remap=np.full(len(V),-1,np.int32);remap[used]=np.arange(len(used));V0=V[used];N0=N[used];F0=remap[NO]
meta.update({'actual_source_class':'2 ground only, not claims of rock lithology','actual_class9_water_support_points':len(water),'actual_group_reports':reports,'actual_all_supported_mesh_vertices':len(V),'actual_all_supported_mesh_triangles':len(F),'actual_no_overlap_candidate_vertices':len(V0),'actual_no_overlap_candidate_triangles':len(F0),'scope':'Measured source class2 points only. Exact original 3D coordinates, local measured sub-meter triangle support, no interpolation beyond triangle edges, no synthesized points or hole-filled cliffs. Initial candidate only actual entirely old-classified-ocean visible facets above game mean water; no mask/cut/old seal/collision changes.'})
np.savez_compressed(R/'actual-measured-cliff-audit.npz',all_v=V,all_n=N,all_f=F,subset_v=V0,subset_n=N0,subset_f=F0,water=water)
raw=struct.pack('<4sIII',b'IDC3',len(V0),len(F0),1)+V0.astype('<f4').tobytes()+np.rint(N0*32767.).astype('<i2').tobytes()+F0.astype('<i4').tobytes();packed=zlib.compress(raw,9);(R/'actual_measured_coast_cliff.bin').write_bytes(packed);meta.update({'actual_raw_pack_bytes':len(raw),'actual_raw_pack_sha256':hashlib.sha256(raw).hexdigest(),'actual_pack_sha256':hashlib.sha256(packed).hexdigest(),'actual_packed_bytes':len(packed)})
(R/'actual-measured-cliff-manifest.json').write_text(json.dumps(meta,indent=2)+'\n');print('FINAL',json.dumps(meta),flush=True)
