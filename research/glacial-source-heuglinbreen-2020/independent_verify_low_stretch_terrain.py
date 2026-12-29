import numpy as np,pathlib,hashlib,struct,json,io
from PIL import Image
r=pathlib.Path("native-terrain-review/glacial-source-heuglinbreen-2020");source=r/"Heuglinbreen_Spring_2020_Model.obj";v=np.load(r/"vertices.npy",mmap_mode="r");f=np.load(r/"faces.npy",mmap_mode="r")
m=json.loads((r/"terrain-fragments/FRAGMENT-MANIFEST.json").read_text())
assert hashlib.sha256(source.read_bytes()).hexdigest()==m["source_obj_sha256"]
Image.MAX_IMAGE_PIXELS=268435456;src=Image.open(r/"Heuglinbreen_Spring_2020_Model.jpg");assert src.size==(16384,16384);src.load()
targets=[];all_vid=set();all_uid=set();all_fid=set()
for item in m["variants"]:
 seed=item["source_seed_face_1_based"];p=next((r/"terrain-fragments").glob("*"+str(seed)+".glb"));l=json.loads(p.with_suffix(".lineage.json").read_text())
 pairs=np.array(l["source_vertex_uv_ids_1_based"])-1;faceids=np.array(l["source_face_ids_1_based"])-1
 all_vid.update(pairs[:,0].tolist());all_uid.update(pairs[:,1].tolist());all_fid.update(faceids.tolist());targets.append((item,p,pairs,faceids))
raw_v={};raw_uv={};raw_f={};nv=nu=nf=0
for l in source.open():
 if l.startswith("v "):
  if nv in all_vid:raw_v[nv]=[float(x) for x in l.split()[1:]]
  nv+=1
 elif l.startswith("vt "):
  if nu in all_uid:raw_uv[nu]=[float(x) for x in l.split()[1:]]
  nu+=1
 elif l.startswith("f "):
  if nf in all_fid:raw_f[nf]=[[int(y)-1 for y in x.split("/")] for x in l.split()[1:]]
  nf+=1
assert (nv,nu,nf)==(931935,931300,1846955)
result=[]
for x,p,pairs,faceids in targets:
 b=p.read_bytes();assert hashlib.sha256(b).hexdigest()==x["glb_sha256"];jl=struct.unpack_from("<I",b,12)[0];g=json.loads(b[20:20+jl]);binbuf=b[28+jl:];arr=[]
 for j,ac in enumerate(g["accessors"]):
  bv=g["bufferViews"][ac["bufferView"]];z=binbuf[bv["byteOffset"]:bv["byteOffset"]+bv["byteLength"]];q=np.frombuffer(z,dtype="<u4" if j==3 else "<f4");arr.append(q if j==3 else q.reshape(-1,2 if j==2 else 3))
 original=np.array([raw_v[i][:3] for i in pairs[:,0]]);tex=np.array([raw_uv[i] for i in pairs[:,1]]);xyz=original-np.array(x["source_center"]);xyz=xyz[:,[0,2,1]];xyz[:,2]*=-1;xyz*=x["uniform_normalization_factor"]
 exactcorners=np.array([raw_f[i] for i in faceids]);assert np.array_equal(pairs[arr[3].reshape(-1,3)],exactcorners)
 left,top,right,bottom=x["source_texture_rect_pixels"];W,H=src.size;cw,ch=right-left,bottom-top;recovered=np.stack(((arr[2][:,0]*cw+left)/W,1-(arr[2][:,1]*ch+top)/H),axis=1)
 err_pos=float(np.abs(xyz-arr[0]).max());err_uv=float(np.abs(recovered-tex).max());assert err_pos<.00002 and err_uv<.000001
 # Independently recompute from all actual source faces touching this crop
 # (source OBJ has no normals). Use float64 arithmetic and exact stored XYZ.
 selection=np.zeros(len(v),bool);selection[pairs[:,0]]=True;ff=f[selection[f].any(1)]
 aa=v[ff[:,0],:3].astype(np.float64);bb=v[ff[:,1],:3].astype(np.float64);cc=v[ff[:,2],:3].astype(np.float64);cross=np.cross(bb-aa,cc-aa);ids=np.unique(pairs[:,0]);acc=np.zeros((len(ids),3),np.float64)
 for j in range(3):
  valid=selection[ff[:,j]];np.add.at(acc,np.searchsorted(ids,ff[valid,j]),cross[valid])
 nn=acc[np.searchsorted(ids,pairs[:,0])];nn=nn[:,[0,2,1]];nn[:,2]*=-1;nn/=np.linalg.norm(nn,axis=1)[:,None];err_n=float(np.abs(nn-arr[1]).max());assert err_n<.00001
 bv=g["bufferViews"][g["images"][0]["bufferView"]];png=binbuf[bv["byteOffset"]:bv["byteOffset"]+bv["byteLength"]];assert hashlib.sha256(png).hexdigest()==x["texture_sha256"]
 im=np.array(Image.open(io.BytesIO(png)));actual=np.array(src.crop((left,top,right,bottom)));assert np.array_equal(im,actual)
 result.append({"file":p.name,"source_original_face_and_uv_corner_match":True,"actual_faces":len(faceids),"actual_source_position_max_abs_m":err_pos,"actual_uv_original_decimal_max_abs":err_uv,"source_derived_normal_independent_max_abs":err_n,"actual_source_decoded_pixels_byte_exact":True,"texture_size":[cw,ch],"texture_sha256":hashlib.sha256(png).hexdigest()})
 print(json.dumps(result[-1],indent=2),flush=True)
(r/"terrain-fragments"/"INDEPENDENT-SOURCE-VERIFICATION.json").write_text(json.dumps(result,indent=2)+"\n")
