#!/usr/bin/env python3
"""Extract genuine UV-linked CC0 glacier surface crops. Exact measured triangles,
one original source UV chart per crop; decoded source JPEG crop (PNG lossless)
and affine UV remap. No new geometry, no synthetic closure, no source PBR maps.
Source geometry normals are independently area-weighted (OBJ has no vn)."""
import argparse,json,hashlib,struct,pathlib,numpy as np,io
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from PIL import Image
P=argparse.ArgumentParser();P.add_argument("root",type=pathlib.Path);a=P.parse_args();root=a.root;out=root/"terrain-fragments";out.mkdir(exist_ok=True)
manifest=json.loads((root/"SOURCE-MANIFEST.json").read_text())
for q in manifest["files"]:
 p=root/q["local_filename"];assert hashlib.sha256(p.read_bytes()).hexdigest()==q["sha256"]
assert manifest["license"]["rightsIdentifier"]=="CC0-1.0"
v=np.load(root/"vertices.npy",mmap_mode="r");uv=np.load(root/"uv.npy",mmap_mode="r");f=np.load(root/"faces.npy",mmap_mode="r");ft=np.load(root/"face_uv.npy",mmap_mode="r");n=np.load(root/"derived_normals.npy",mmap_mode="r")
assert v.shape==(931935,6) and uv.shape==(931300,2) and f.shape==ft.shape==(1846955,3) and n.shape==(931935,3)
# Source image is explicitly known to be 16K actual and already SHA checked.
# Do not disable PIL's decompression guard globally; use bounded known size.
Image.MAX_IMAGE_PIXELS=268435456
src=Image.open(root/"Heuglinbreen_Spring_2020_Model.jpg");assert src.size==(16384,16384) and src.mode=="RGB";src.load();W,H=src.size
variants=[("low-stretch-westwall-267431",267431,80.),("low-stretch-crevassefield-1711846",1711846,55.)]
metrics=np.load(root/"triangle_quality_metrics.npy",mmap_mode="r");cent=np.load(root/"face_centroids.npy",mmap_mode="r");assert metrics.shape==(1846955,5) and cent.shape==(1846955,3)
meta={"source_doi":"https://doi.org/10.18710/KLISS5","source_license":"CC0-1.0","credit":"Richard Hann; NTNU / DataverseNO; Heuglinbreen Spring2020 (representative Svalbard, not Mt Everest)","source_obj_sha256":"35ec6902c761b7afe2445cc0f89731deab1232b481594083a93b0f4411bb5fd0","source_atlas_sha256":"bb4e94e016032bdc3590de779706b5e30ee5052bff6412701713673950c1f537","source_vertices":len(v),"source_uv_count":len(uv),"source_faces":len(f),"source_normals":0,"source_atlas_size":[W,H],"scope":"Actual source photographed UV diffuse mapped measured continuous open terrain regions at original metric scale, screened low UV stretch; representative Svalbard, no Everest geographic mapping, no source PBR or replacement collision claim.","variants":[]}
for name,seed,rad in variants:
 center=cent[seed-1,:3];sel=np.linalg.norm(v[:,:2]-center[:2],axis=1)<=rad
 seed_vertex=int(f[seed-1,0])
 face_ids=np.flatnonzero(sel[f].all(1));faces=f[face_ids];ids=np.unique(faces)
 e=np.vstack([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]);loc=np.searchsorted(ids,e);g=coo_matrix((np.ones(len(e)),(loc[:,0],loc[:,1])),shape=(len(ids),len(ids))).tocsr()
 k,l=connected_components(g,directed=False);assert seed_vertex in ids
 ids=ids[l==l[np.searchsorted(ids,seed_vertex)]];face_ids=face_ids[np.isin(faces,ids).all(1)];faces=f[face_ids];uvfaces=ft[face_ids];uf=np.unique(uvfaces)
 # Actual selected faces all form a single genuine UV chart; source pixels
 # cropped directly from official JPEG, with original source padding.
 ue=np.vstack([uvfaces[:,[0,1]],uvfaces[:,[1,2]],uvfaces[:,[2,0]]]);uloc=np.searchsorted(uf,ue);ug=coo_matrix((np.ones(len(ue)),(uloc[:,0],uloc[:,1])),shape=(len(uf),len(uf))).tocsr();kk,ll=connected_components(ug,directed=False);assert kk==1
 lo=uv[uf].min(0);hi=uv[uf].max(0)
 left=max(0,int(np.floor(float(lo[0])*W))-8);right=min(W,int(np.ceil(float(hi[0])*W))+8)
 top=max(0,int(np.floor((1-float(hi[1]))*H))-8);bottom=min(H,int(np.ceil((1-float(lo[1]))*H))+8)
 crop=src.crop((left,top,right,bottom));cw,ch=crop.size;assert cw<=1280 and ch<=1280
 texture=io.BytesIO();crop.save(texture,"PNG",compress_level=8);png=texture.getvalue();(out/(name+"-source-diffuse.png")).write_bytes(png)
 # A distinct original vertex+UV pair creates actual seam vertex only.
 pairs=np.stack((faces,uvfaces),axis=-1).reshape(-1,2);uniq,inv=np.unique(pairs,axis=0,return_inverse=True)
 # Preserve original source decimal coordinates/UVs independently for the
 # exact retained IDs; source array selection was only for spatial screening.
 vids=set(uniq[:,0].tolist());uids=set(uniq[:,1].tolist());rawv={};rawu={};vi=ui=0
 with (root/"Heuglinbreen_Spring_2020_Model.obj").open() as source:
  for line0 in source:
   if line0.startswith("v "):
    if vi in vids:rawv[vi]=[float(x) for x in line0.split()[1:4]]
    vi+=1
   elif line0.startswith("vt "):
    if ui in uids:rawu[ui]=[float(x) for x in line0.split()[1:3]]
    ui+=1
 assert len(rawv)==len(vids) and len(rawu)==len(uids)
 original=np.array([rawv[i] for i in uniq[:,0]],np.float64);normal=n[uniq[:,0]].astype(np.float64);sourceuv=np.array([rawu[i] for i in uniq[:,1]],np.float64)
 rot=lambda x:np.stack((x[:,0],x[:,2],-x[:,1]),axis=1)
 source_center=(original.min(0)+original.max(0))/2;pos=rot(original-source_center);factor=1.0;pos=pos.astype("<f4")
 norm=rot(normal);norm/=np.linalg.norm(norm,axis=1)[:,None];norm=norm.astype("<f4")
 localuv=np.stack(((sourceuv[:,0]*W-left)/cw,((1-sourceuv[:,1])*H-top)/ch),axis=1).astype("<f4")
 assert (localuv>=0).all() and (localuv<=1).all()
 idx=inv.astype("<u4")
 # Actual geometric boundary and closedness, not a closed loose body.
 edges=np.sort(np.vstack([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]),axis=1);_,cnt=np.unique(edges,axis=0,return_counts=True)
 boundary=int(np.sum(cnt==1));nonmanifold=int(np.sum(cnt>2));assert boundary>0
 # Verify affine crop mapping reconstructs source UV subpixel-exact.
 remap=np.stack(((localuv[:,0]*cw+left)/W,1-(localuv[:,1]*ch+top)/H),axis=1)
 maxerr=float(np.max(np.abs(remap-sourceuv)));assert maxerr<1e-6
 mm=metrics[face_ids];area=mm[:,0];quality=(mm[:,1]>=2)&(mm[:,2]<=4)&(mm[:,3]<=10)&(mm[:,0]>1e-7);steep=mm[:,4]<.75
 good=float(area[quality].sum()/area.sum());steep_good=float(area[steep&quality].sum()/area[steep].sum());assert good>.95 and steep_good>.90
 quality_summary={"good_source_face_area_fraction":good,"steep_source_area_fraction":float(area[steep].sum()/area.sum()),"steep_good_area_fraction":steep_good,"uv_anisotropy_p90":float(np.percentile(mm[:,2],90)),"source_px_per_m_p10":float(np.percentile(mm[:,1],10)),"face_aspect_p90":float(np.percentile(mm[:,3],90))}
 arrays=[pos,norm,localuv,idx];data=b"";views=[];access=[]
 for j,s in enumerate(arrays):
  offset=len(data);block=s.tobytes();data+=block;views.append({"buffer":0,"byteOffset":offset,"byteLength":len(block),"target":34962 if j<3 else 34963})
  q={"bufferView":j,"componentType":5126 if j<3 else 5125,"count":len(s),"type":("VEC3" if j<2 else ("VEC2" if j==2 else "SCALAR"))}
  if j==0:q.update(min=s.min(0).tolist(),max=s.max(0).tolist())
  if j==3:q.update(min=[int(s.min())],max=[int(s.max())])
  access.append(q)
 offset=len(data);data+=png;views.append({"buffer":0,"byteOffset":offset,"byteLength":len(png)})
 extras={"source_doi":meta["source_doi"],"source_license":meta["source_license"],"source_credit":meta["credit"],"source_seed_face_1_based":seed,"source_crop_radius_m":rad,"source_center":source_center.tolist(),"uniform_normalization_factor":factor,"source_metric_scale_retained":True,"quality_screen":quality_summary,"source_texture_rect_pixels":[left,top,right,bottom],"source_uv_chart_count":kk,"source_uv_mapping_max_residual":maxerr,"source_normals_derived":True,"open_surface_not_solid":True,"no_source_pbr_maps":True}
 gltf={"asset":{"version":"2.0","generator":"Tire Chaos exact source UV-linked open glacier fragment extractor","extras":extras},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0,"name":name}],"meshes":[{"primitives":[{"attributes":{"POSITION":0,"NORMAL":1,"TEXCOORD_0":2},"indices":3,"material":0}]}],"materials":[{"name":"Actual source photographed diffuse, authored rough opaque surface","pbrMetallicRoughness":{"baseColorTexture":{"index":0},"baseColorFactor":[1,1,1,1],"metallicFactor":0,"roughnessFactor":.85},"doubleSided":True}],"images":[{"bufferView":4,"mimeType":"image/png","name":name+" actual decoded source crop"}],"samplers":[{"magFilter":9729,"minFilter":9987,"wrapS":33071,"wrapT":33071}],"textures":[{"source":0,"sampler":0}],"buffers":[{"byteLength":len(data)}],"bufferViews":views,"accessors":access}
 j=json.dumps(gltf,separators=(",",":")).encode();j+=b" "*((-len(j))%4);data+=b"\x00"*((-len(data))%4)
 glb=struct.pack("<4sII",b"glTF",2,12+8+len(j)+8+len(data))+struct.pack("<I4s",len(j),b"JSON")+j+struct.pack("<I4s",len(data),b"BIN\x00")+data
 dest=out/(name+".glb");dest.write_bytes(glb)
 lineage={"source_face_ids_1_based":(face_ids+1).tolist(),"source_vertex_uv_ids_1_based":(uniq+1).tolist()}
 line=out/(name+".lineage.json");line.write_text(json.dumps(lineage,separators=(",",":"))+"\n")
 row={**extras,"vertices":int(len(uniq)),"faces":int(len(faces)),"open_boundary_edges":boundary,"nonmanifold_edges":nonmanifold,"source_dimensions_m":np.ptp(original,axis=0).tolist(),"game_dimensions_m":np.ptp(pos,axis=0).tolist(),"max_game_radius_m":float(np.linalg.norm(pos,axis=1).max()),"actual_texture_size":[cw,ch],"texture_sha256":hashlib.sha256(png).hexdigest(),"glb_bytes":len(glb),"glb_sha256":hashlib.sha256(glb).hexdigest(),"lineage_sha256":hashlib.sha256(line.read_bytes()).hexdigest()}
 meta["variants"].append(row);print(json.dumps(row,indent=2),flush=True)
(out/"FRAGMENT-MANIFEST.json").write_text(json.dumps(meta,indent=2)+"\n")
