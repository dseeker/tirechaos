#!/usr/bin/env python3
"""Build a scenic-only true 2m mesh pack from exact verified OPW .5m DTM.
Cut only complete supported existing coarse 40m land cells outside the
original 320m physical domain and 40m visual collar. Boundary vertices
match original coarse triangles, interior measured source unchanged.
"""
import argparse,json,hashlib,struct,zlib
from pathlib import Path
from osgeo import gdal
from scipy.ndimage import distance_transform_edt
import numpy as np
from PIL import Image
DTMS={"430000_598000":"8eb3d845e538036f63ff380c361e9688dd0fdc366d2e38b508f21e9cdf0d3d65","431000_597000":"8f39b021822a760766ab153331482c2be73268cfa0f7d345a1d7459de9c4e852","431000_598000":"f11b3efd48965445dc3ff9f5817bdd5af836d14abf3c41eb3b592f55fc0bde7e","431000_599000":"edc12fc416658c959be7ca4881ca7ad63a8b1ea967916c541c0ef412f274264f"}
HEIGHT=42.395573
ORIGIN=(-1230,-1470)
PHYSICAL=(-230,-70,90,250)
COLLAR=(-270,-110,130,290)
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def smooth(x):
 x=np.clip(x,0,1);return x*x*(3-2*x)
def normalize(x):
 return x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-12)
def build(dtm,source,out):
 out.mkdir(parents=True,exist_ok=True)
 # exact source area 2x3 km: pixel centers .25m from tile corner
 mos=np.full((6000,4000),-9999.,np.float32)
 for key,digest in DTMS.items():
  p=dtm/(key+".tif");assert sha(p)==digest
  d=gdal.Open(str(p));z=d.ReadAsArray(); e,n=map(int,key.split("_"));assert z.shape==(2000,2000) and list(d.GetGeoTransform())==[float(e),.5,0.,float(n+1000),0.,-.5]
  x=(e-430000)*2;y=(600000-n-1000)*2
  mos[y:y+2000,x:x+2000]=z
 valid=mos>-9999.
 old_info=json.loads((source/"ocean-context-manifest.json").read_text())
 assert sha(source/"ocean_context_dsm.bin")==old_info["actual_extended_dsm_sha256"]
 assert sha(source/"far.bin")=="4837a31d4606a89979f70785ce71d5f7f08ec939d8799d51876d219f107859e2"
 assert sha(source/"ocean_source_mask.png")==old_info["actual_classified_mask_sha256"]
 old=np.fromfile(source/"ocean_context_dsm.bin",dtype="<f4").reshape(old_info["dimensions"]).copy()
 old_far=np.fromfile(source/"far.bin",dtype="<f4").reshape(376,326);ox,oz=old_info["original_far_offset_xy"]
 old[oz:oz+376,ox:ox+326]=old_far
 mask=np.asarray(Image.open(source/"ocean_source_mask.png").convert("RGB"))
 ci0=int((ORIGIN[0]-old_info["origin_xz"][0])/40);cj0=int((ORIGIN[1]-old_info["origin_xz"][1])/40)
 C=np.zeros((75,50),bool)
 reject={"collar_or_physical":0,"incomplete_actual_source":0,"old_classified_nonland":0}
 for j in range(75):
  for i in range(50):
   x=ORIGIN[0]+i*40;z=ORIGIN[1]+j*40
   if x<COLLAR[2] and x+40>COLLAR[0] and z<COLLAR[3] and z+40>COLLAR[1]:
    reject["collar_or_physical"]+=1;continue
   # Source sample vertices at 0.5m center offset require one real source
   # pixel outside each cell; reject every partial/no-data cell.
   if i==0 or j==0 or i==49 or j==74 or not valid[j*80-1:(j+1)*80+1,i*80-1:(i+1)*80+1].all():
    reject["incomplete_actual_source"]+=1;continue
   q=mask[cj0+j:cj0+j+2,ci0+i:ci0+i+2]
   if not ((q[:,:,1]>=128)&(q[:,:,0]<128)&(q[:,:,2]<128)).all():
    reject["old_classified_nonland"]+=1;continue
   C[j,i]=True
 cells=np.argwhere(C)
 assert len(cells)>250
 # Unique 2m lattice, original old triangle interpolation exact.
 xx,zz=np.meshgrid(np.arange(1001)*2.,np.arange(1501)*2.)
 fx=xx/40+ci0;fz=zz/40+cj0;i=np.floor(fx).astype(np.int32);j=np.floor(fz).astype(np.int32);u=fx-i;v=fz-j
 def interp(a):
  A=a[j,i];B=a[j,i+1];C0=a[j+1,i];D=a[j+1,i+1]
  if a.ndim==3:
   x=u[:,:,None];y=v[:,:,None]
   return np.where((u+v<=1)[:,:,None],A+(B-A)*x+(C0-A)*y,D+(C0-D)*(1-x)+(B-D)*(1-y))
  return np.where(u+v<=1,A+(B-A)*u+(C0-A)*v,D+(C0-D)*(1-u)+(B-D)*(1-v))
 base=interp(old.astype(np.float64))
 # Bilinear interpolation of four real pixel-center samples around the exact
 # 2m vertex, preserving 0.5m survey source units and anchor.
 yi=np.clip((zz*2).astype(np.int32)-1,0,5998);xi=np.clip((xx*2).astype(np.int32)-1,0,3998)
 near=(mos[yi,xi].astype(np.float64)+mos[yi,xi+1]+mos[yi+1,xi]+mos[yi+1,xi+1])*.25-HEIGHT
 # Do not invent tall 6m transition cliffs where a coarse boundary is too
 # far from actual source. Deterministically erode entire selected cells
 # until every newly exposed old-edge 6m corridor has <=2.5m actual
 # cross-survey residual. All rejected cells retain original coarse owner.
 diff=np.abs(near-base);before_seam=int(C.sum());passes=0
 while True:
  unsafe=[]
  for j0,i0 in np.argwhere(C):
   a=j0*20;b=i0*20
   if ((not C[j0,i0-1] and np.max(diff[a:a+21,b:b+4])>2.5) or
       (not C[j0,i0+1] and np.max(diff[a:a+21,b+17:b+21])>2.5) or
       (not C[j0-1,i0] and np.max(diff[a:a+4,b:b+21])>2.5) or
       (not C[j0+1,i0] and np.max(diff[a+17:a+21,b:b+21])>2.5)):unsafe.append((j0,i0))
  if not unsafe:break
  for j0,i0 in unsafe:C[j0,i0]=False
  passes+=1
 cells=np.argwhere(C);reject["unsafe_old_edge_relief_transition"]=before_seam-len(cells)
 assert len(cells)>250
 source_nodes=np.zeros(base.shape,bool);boundary=np.zeros(base.shape,bool)
 for j0,i0 in cells:
  a=j0*20;b=i0*20;source_nodes[a:a+21,b:b+21]=True
  if not C[j0,i0-1]:boundary[a:a+21,b]=True
  if not C[j0,i0+1]:boundary[a:a+21,b+20]=True
  if not C[j0-1,i0]:boundary[a,b:b+21]=True
  if not C[j0+1,i0]:boundary[a+20,b:b+21]=True
 wt=smooth(distance_transform_edt(~boundary,sampling=2.)/6.)
 wt*=source_nodes
 final=base+(near-base)*wt
 assert np.max(np.abs(final[boundary]-base[boundary]))==0.
 assert np.max(np.abs(final[(wt==1)&source_nodes]-near[(wt==1)&source_nodes]))<1e-10
 assert np.all(near[source_nodes]>-100)
 max_blend_residual=float(np.max(diff[(wt<1)&source_nodes]));assert max_blend_residual<=2.5
 dz,dx=np.gradient(final,2.,2.)
 N=normalize(np.stack((-dx,np.ones_like(dx),-dz),axis=-1))
 # Match old exact interpolated coarse vertex normals along shared edge.
 oldDX=(np.pad(old,((0,0),(1,1)),mode="edge")[:,2:]-np.pad(old,((0,0),(1,1)),mode="edge")[:,:-2])/80
 oldDZ=(np.pad(old,((1,1),(0,0)),mode="edge")[2:,:]-np.pad(old,((1,1),(0,0)),mode="edge")[:-2,:])/80
 orig_norm=normalize(np.stack((-oldDX,np.ones_like(oldDX),-oldDZ),axis=-1))
 norm0=normalize(interp(orig_norm.astype(np.float64)))
 blended=normalize(norm0+(N-norm0)*wt[:,:,None])
 norm_error=float(np.max(np.linalg.norm(blended[boundary]-norm0[boundary],axis=-1)))
 assert norm_error<1e-8
 # All cells use same unique lattice, so shared height/normal identity is
 # bit exact by construction. Check independent arrays in stored format.
 dt=np.dtype([("height","<f4"),("normal","<i2",(3,))],align=False);pts=np.empty(final.shape,dt);pts["height"]=final;pts["normal"]=np.round(blended.clip(-1,1)*32767).astype("<i2")
 raw=bytearray(struct.pack("<4sIIII",b"IDF2",len(cells),441,len(cells)*800,1))
 edge_count=0;max_stored_edge_error=float(np.max(np.abs(pts["height"][boundary].astype(np.float64)-base[boundary])))
 for j0,i0 in cells:
  a=j0*20;b=i0*20;raw+=struct.pack("<ii",int(i0+ci0),int(j0+cj0));raw+=pts[a:a+21,b:b+21].tobytes()
  if C[j0,i0+1]:edge_count+=21
  if C[j0+1,i0]:edge_count+=21
 # Known physical domain wholly excluded, old visual collar buffer >=40.
 dx0=np.maximum(np.maximum(PHYSICAL[0]-(ORIGIN[0]+cells[:,1]*40+40),(ORIGIN[0]+cells[:,1]*40)-PHYSICAL[2]),0)
 dz0=np.maximum(np.maximum(PHYSICAL[1]-(ORIGIN[1]+cells[:,0]*40+40),(ORIGIN[1]+cells[:,0]*40)-PHYSICAL[3]),0)
 min_distance=float(np.min(np.hypot(dx0,dz0)));assert min_distance>=40
 pack=out/"scenic_source_relief.bin";pack.write_bytes(zlib.compress(raw,6))
 info={"license":"Contains Irish Public Sector Data (Office of Public Works) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.","old_coarse_attribution":old_info["source_attribution"],"source_capture":"2021-08-27 to 2021-11-24","crs":"EPSG:2157 OSGM15","original_05m_dtm_sha256":DTMS,"original_old_context_sha256":old_info["actual_extended_dsm_sha256"],"original_old_far_sha256":"4837a31d4606a95979f70785ce71d5f7f08ec939d8799d51876d219f107859e2","original_old_land_mask_sha256":old_info["actual_classified_mask_sha256"],"world_source_origin_xz":ORIGIN,"source_grid_size":[1001,1501],"actual_selected_40m_cells":len(cells),"actual_replaced_area_m2":int(len(cells)*1600),"actual_old_triangles_removed":len(cells)*2,"actual_new_2m_triangles":len(cells)*800,"actual_unique_selected_nodes":int(source_nodes.sum()),"actual_pure_source_nodes":int(((wt==1)&source_nodes).sum()),"actual_authored_edge_blend_nodes":int(((wt<1)&source_nodes).sum()),"actual_boundary_nodes":int(boundary.sum()),"actual_exact_shared_source_edge_posts":edge_count,"actual_old_outer_height_float32_max_error_m":max_stored_edge_error,"actual_old_outer_unquantized_normal_error":norm_error,"actual_quantized_normal_max_error":float(np.max(np.linalg.norm(pts["normal"][source_nodes]/32767.-blended[source_nodes],axis=-1))),"actual_old_edge_width_m":6.,"actual_max_source_old_residual_in_authored_blend_m":max_blend_residual,"actual_unsafe_edge_guard_passes":passes,"actual_min_distance_to_physical_domain_m":min_distance,"physical_domain_xz":PHYSICAL,"original_collar_xz":COLLAR,"actual_source_relief_diff_m_p50_p90_p99_max":np.quantile(np.abs(near-base)[(wt==1)&source_nodes],[.5,.9,.99,1.]).tolist(),"rejected_coarse_cells":reject,"actual_pure_source_interior_max_height_error_m":float(np.max(np.abs(pts["height"][(wt==1)&source_nodes].astype(np.float64)-near[(wt==1)&source_nodes]))),"raw_sha256":hashlib.sha256(raw).hexdigest(),"raw_bytes":len(raw),"compressed_sha256":sha(pack),"compressed_bytes":pack.stat().st_size,"codec":"zlib, IDF2 header (5x32bit), per-cell two old grid indices and 441 packed height f32 plus normalized i16x3","scope":"Distant scenery only, explicit 40m or greater buffer outside actual physical 320m source and existing collar; no collision or score changes. Exact real source geometry inside measured cells, separately authored 6m local boundary loft to unchanged coarse geometry. Patch ownership only selected 40m land cells; no overlay."}
 (out/"scenic-relief-manifest.json").write_text(json.dumps(info,indent=2)+"\n")
 np.savez_compressed(out/"actual-relief-audit.npz",base=base.astype(np.float32),source=near.astype(np.float32),final=pts["height"],selected=source_nodes,boundary=boundary,weight=wt.astype(np.float32),cells=cells)
 print(json.dumps(info,indent=2))
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--dtm",required=True,type=Path);p.add_argument("--source",required=True,type=Path);p.add_argument("--out",required=True,type=Path);a=p.parse_args();build(a.dtm,a.source,a.out)
