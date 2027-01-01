#!/usr/bin/env python3
"""Build a narrow understorey from two intact source01 leaf islands/root.
No crossed photograph cards. Existing original mesh faces, UV0 and tangent
signs are retained; only rigid yaw, uniform scale, and tiny root offsets.
Input is the already pinned CC0-derived exact short-pasture source GLB.
"""
import argparse, base64, hashlib, json, math, pathlib, struct
import numpy as np
P=argparse.ArgumentParser()
P.add_argument("input")
P.add_argument("--output")
a=P.parse_args()
raw=pathlib.Path(a.input).read_bytes()
sha=lambda b:hashlib.sha256(b).hexdigest()
assert sha(raw)=="9a36f2ff8a1f67e3940f0bce6fe97a2bae7721b0e3c04f3163ea75fb5e4060ed"
n=struct.unpack_from("<I",raw,12)[0]
src=json.loads(raw[20:20+n]);data=raw[28+n:]
def acc(i):
 x=src["accessors"][i]; v=src["bufferViews"][x["bufferView"]]; off=v.get("byteOffset",0)+x.get("byteOffset",0)
 typ={5126:"<f4",5125:"<u4",5123:"<u2"}[x["componentType"]];dim={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[x["type"]]
 dt=np.dtype(typ);stride=v.get("byteStride",dim*dt.itemsize)
 return np.ndarray((x["count"],dim),dtype=dt,buffer=data,offset=off,strides=(stride,dt.itemsize)).copy()
model={"asset":{"version":"2.0","generator":"Tire Chaos exact source narrow double-leaf understorey"},"scene":0,"scenes":[{"nodes":[]}],"nodes":[],"meshes":[],"buffers":[{}],"bufferViews":[],"accessors":[]}
buffer=bytearray();manifest=[]
def add(arr,target,kind,ctype):
 idx=len(model["bufferViews"]);buf=arr.tobytes();off=len(buffer)
 buffer.extend(buf);buffer.extend(b"\0"*((-len(buffer))%4))
 model["bufferViews"].append({"buffer":0,"byteOffset":off,"byteLength":len(buf),"target":target})
 a={"bufferView":idx,"componentType":ctype,"count":int(len(arr)),"type":kind}
 if target==34962 and kind=="VEC3":a["min"]=arr.min(0).tolist();a["max"]=arr.max(0).tolist()
 model["accessors"].append(a);return len(model["accessors"])-1
pairs=[(3,0),(3,1),(3,2),(1,3),(2,3)]
for vi,(one,two) in enumerate(pairs):
 attrs={k:[] for k in ["POSITION","NORMAL","TANGENT","TEXCOORD_0","TEXCOORD_1"]};idx=[];vertex_count=0;rows=[]
 for li,leaf in enumerate((one,two)):
  mesh=src["meshes"][leaf];assert mesh["name"]==f"ActualNarrowLeaf_{leaf}"
  primitive=mesh["primitives"][0];original={k:acc(v) for k,v in primitive["attributes"].items()};faces=acc(primitive["indices"])
  # Preserve source units, shape and every original face/UV0. Only small
  # relative yaw/root offset and unit-preserving relative height.
  angle=(0.23+vi*.21) if li==0 else (2.18+vi*.37)
  rot=np.array([[math.cos(angle),0,-math.sin(angle)],[0,1,0],[math.sin(angle),0,math.cos(angle)]],dtype=np.float64)
  scale=1.0 if li==0 else (.86+.025*vi)
  offset=np.array([-.05 if li==0 else .06,0,.025 if li==0 else -.035])
  p=(original["POSITION"]@rot.T*scale+offset).astype("<f4")
  n=(original["NORMAL"]@rot.T).astype("<f4")
  tan=original["TANGENT"].copy();tan[:,:3]=(tan[:,:3]@rot.T).astype("<f4")
  uv=original["TEXCOORD_0"].copy();uv2=original["TEXCOORD_1"].copy();uv2[:,1]=p[:,1]
  assert np.array_equal(uv,original["TEXCOORD_0"])
  for k,v in zip(attrs,[p,n,tan,uv,uv2]):attrs[k].append(v)
  idx.append((faces.astype("<u2")+vertex_count).astype("<u2"));vertex_count+=len(p)
  rows.append({"source_variant":mesh["name"],"triangles":len(faces)//3,"vertex_count":len(p),"source_uv0_sha256":sha(uv.tobytes()),"source_local_faces_sha256":sha(faces.tobytes()),"yaw_radians":angle,"uniform_scale":scale,"root_offset_template_units":offset.tolist()})
 glattrs={k:add(np.concatenate(v).astype("<f4"),34962,"VEC2" if k.startswith("TEXCOORD") else "VEC4" if k=="TANGENT" else "VEC3",5126) for k,v in attrs.items()}
 item_idx=add(np.concatenate(idx),34963,"SCALAR",5123)
 name=f"ActualUnderstoreyPair_{vi}"
 model["meshes"].append({"name":name,"primitives":[{"attributes":glattrs,"indices":item_idx,"mode":4}]})
 model["nodes"].append({"mesh":vi,"name":name});model["scenes"][0]["nodes"].append(vi)
 manifest.append({"variant":name,"actual_source_triangles":sum(x["triangles"] for x in rows),"source_islands":rows,"generated_cross_cards":0})
model["buffers"][0]["byteLength"]=len(buffer)
js=json.dumps(model,separators=(",",":")).encode();js+=b" "*((-len(js))%4)
blob=struct.pack("<III",0x46546c67,2,12+8+len(js)+8+len(buffer))+struct.pack("<II",len(js),0x4e4f534a)+js+struct.pack("<II",len(buffer),0x004e4942)+buffer
info={"source":"Exact held derived Poly Haven grass_medium_01 source islands from actual_short_pasture_species.glb; original CC0 source UV0 and faces preserved","license":"CC0","upstream":"https://polyhaven.com/a/grass_medium_01","exact_input_sha256":sha(raw),"output_sha256":sha(blob),"output_bytes":len(blob),"variants":manifest,"note":"Two intact original normalized source leaf islands per actual root; relative yaw, uniform scale, tiny root offsets and corresponding height UV2. No generated cross cards. Runtime actual root ranks, density, pressure and source masks unchanged."}
if a.output:
 out=pathlib.Path(a.output);out.mkdir(parents=True,exist_ok=True)
 (out/"actual_understorey_leaf_pairs.glb").write_bytes(blob)
 (out/"SOURCES.json").write_text(json.dumps(info,indent=2)+"\n")
else:
 print(json.dumps({"base64":base64.b64encode(blob).decode(),"manifest":info}))
