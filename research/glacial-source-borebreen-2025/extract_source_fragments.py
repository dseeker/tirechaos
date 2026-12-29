#!/usr/bin/env python3
"""Extract exact source ice surface fragments from a CC0 measured Borebreen OBJ.
No new geometry, no UV invention, no source texture projection. Closed bodies
are not claimed; open cut boundaries are retained. glTF vertex colors are
linearized from measured source 8-bit RGB. PBR roughness is authored only.
"""
import argparse,json,hashlib,struct,pathlib,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
P=argparse.ArgumentParser();P.add_argument("source",type=pathlib.Path);P.add_argument("out",type=pathlib.Path);a=P.parse_args()
raw=a.source.read_bytes();assert hashlib.sha256(raw).hexdigest()=="f573c7eb8a0f9c9aedf59cd6b10628db749a393dafce6ba870708230ed6636cd"
vs=[];ns=[];fs=[];uv=0
for l in raw.decode().splitlines():
 if l.startswith("v "):vs.append(tuple(map(float,l.split()[1:])))
 elif l.startswith("vn "):ns.append(tuple(map(float,l.split()[1:])))
 elif l.startswith("vt "):uv+=1
 elif l.startswith("f "):
  refs=[x.split("/") for x in l.split()[1:]];assert len(refs)==3 and all(len(x)==3 and x[1]=="" and x[0]==x[2] for x in refs)
  fs.append([int(x[0])-1 for x in refs])
v=np.array(vs);n=np.array(ns);f=np.array(fs)
assert v.shape==(169267,6) and n.shape==(169267,3) and f.shape==(337780,3) and uv==0
a.out.mkdir(parents=True,exist_ok=True)
variants=[("serac-ridge-117318",117318,38.),("cliff-fracture-85474",85474,28.)]
manifest={"source":"https://doi.org/10.18710/ZAJLVT","source_sha256":hashlib.sha256(raw).hexdigest(),"license":"CC0-1.0","credit":"Richard Hann, Wojciech Gajek, Danni Pearce, William Harcourt; NTNU / DataverseNO; Borebreen Svalbard, 2025","actual_source_vertices":len(v),"actual_source_faces":len(f),"actual_source_uv":0,"scope":"Representative rescaled open surface fragment from genuine non-Everest source. No fabricated backing, atlas registration, source PBR or runtime claim.","variants":[]}
for name,seed,rad in variants:
 center=v[seed-1,:3];sel=np.linalg.norm(v[:,:2]-center[:2],axis=1)<=rad
 initial=f[sel[f].all(1)];ids=np.unique(initial);edges=np.vstack([initial[:,[0,1]],initial[:,[1,2]],initial[:,[2,0]]]);loc=np.searchsorted(ids,edges)
 graph=coo_matrix((np.ones(len(edges)),(loc[:,0],loc[:,1])),shape=(len(ids),len(ids))).tocsr()
 k,labels=connected_components(graph,directed=False);assert seed-1 in ids
 chosen_ids=ids[labels==labels[np.searchsorted(ids,seed-1)]]
 faces=initial[np.isin(initial,chosen_ids).all(1)];idx=np.searchsorted(chosen_ids,faces).astype("<u4")
 original=v[chosen_ids,:3];color=v[chosen_ids,3:6];normals=n[chosen_ids]
 # Proper rotation from source Z-up to game Y-up, +X preserved.
 rot=lambda x:np.stack((x[:,0],x[:,2],-x[:,1]),axis=1)
 source_center=(original.min(0)+original.max(0))/2;pos=rot(original-source_center)
 factor=1.7365972995758057/np.linalg.norm(pos,axis=1).max();pos=(pos*factor).astype("<f4")
 norm=rot(normals);norm/=np.linalg.norm(norm,axis=1)[:,None];norm=norm.astype("<f4")
 srgb=np.clip(color,0,1);srgb=np.round(srgb*255).astype(np.uint8)/255.
 clr=np.where(srgb<=.04045,srgb/12.92,((srgb+.055)/1.055)**2.4).astype("<f4")
 edges=np.sort(np.vstack([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]),axis=1);_,cnt=np.unique(edges,axis=0,return_counts=True)
 boundary=int(np.sum(cnt==1));nonmanifold=int(np.sum(cnt>2))
 assert len(faces)<=1500 and len(chosen_ids)>100 and boundary>0 and nonmanifold==0
 arrays=[pos,norm,clr,idx.reshape(-1)]
 data=b"";views=[];access=[]
 for j,s in enumerate(arrays):
  offset=len(data);block=s.tobytes();data+=block;views.append({"buffer":0,"byteOffset":offset,"byteLength":len(block),"target":34962 if j<3 else 34963})
  q={"bufferView":j,"componentType":5126 if j<3 else 5125,"count":len(s),"type":"VEC3" if j<3 else "SCALAR"}
  if j==0:q.update(min=s.min(0).tolist(),max=s.max(0).tolist())
  if j==3:q.update(min=[int(s.min())],max=[int(s.max())])
  access.append(q)
 extras={"source_doi":manifest["source"],"source_license":manifest["license"],"source_credit":manifest["credit"],"source_seed_vertex_1_based":seed,"source_crop_radius_m":rad,"source_center":source_center.tolist(),"uniform_normalization_factor":factor,"source_vertex_color_linearized":True,"open_surface_not_solid":True,"no_uv_no_atlas_attachment":True}
 gltf={"asset":{"version":"2.0","generator":"Tire Chaos measured source fragment extractor","extras":extras},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0,"name":name}],"meshes":[{"primitives":[{"attributes":{"POSITION":0,"NORMAL":1,"COLOR_0":2},"indices":3,"material":0}]}],"materials":[{"name":"Source vertex colour — authored rough opaque surface","pbrMetallicRoughness":{"baseColorFactor":[1,1,1,1],"metallicFactor":0,"roughnessFactor":.85},"doubleSided":True}],"buffers":[{"byteLength":len(data)}],"bufferViews":views,"accessors":access}
 j=json.dumps(gltf,separators=(",",":")).encode();j+=b" "*((-len(j))%4);data+=b"\x00"*((-len(data))%4)
 glb=struct.pack("<4sII",b"glTF",2,12+8+len(j)+8+len(data))+struct.pack("<I4s",len(j),b"JSON")+j+struct.pack("<I4s",len(data),b"BIN\x00")+data
 dest=a.out/(name+".glb");dest.write_bytes(glb)
 # Exact original row IDs and face triples enable independent verification.
 lineage={"vertex_ids_1_based":(chosen_ids+1).tolist(),"face_vertex_ids_1_based":(faces+1).tolist()}
 line=a.out/(name+".lineage.json");line.write_text(json.dumps(lineage,separators=(",",":"))+"\n")
 row={**extras,"vertices":len(chosen_ids),"faces":len(faces),"open_boundary_edges":boundary,"nonmanifold_edges":nonmanifold,"source_dimensions_m":np.ptp(original,axis=0).tolist(),"game_dimensions_m":np.ptp(pos,axis=0).tolist(),"max_game_radius_m":float(np.linalg.norm(pos,axis=1).max()),"glb_bytes":len(glb),"glb_sha256":hashlib.sha256(glb).hexdigest(),"lineage_sha256":hashlib.sha256(line.read_bytes()).hexdigest(),"source_rgb_mean":srgb.mean(0).tolist()}
 manifest["variants"].append(row);print(json.dumps(row,indent=2))
(a.out/"FRAGMENT-MANIFEST.json").write_text(json.dumps(manifest,indent=2)+"\n")
