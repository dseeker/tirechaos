#!/usr/bin/env python3
"""Bounded, auditable Poly Haven CC0 model acquisition for native Swiss art.
Only this curated source set. Never downloads complete 478MB fir forest pack:
the independently checked 206 range contains all variant-C bufferViews.
Original scans and source geometry; no generated assets.
"""
import argparse, copy, ctypes, ctypes.util, hashlib, io, json, math, pathlib, shutil, struct, subprocess, sys
import urllib.request
import numpy as np
from PIL import Image, ImageOps, ImageDraw
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

AGENT="TireChaosAssetReview/1.0 (native Swiss game asset acquisition)"
BASE=pathlib.Path(__file__).resolve().parents[1]
PIN_FILE=BASE/"tools/swiss_last_light_sources.json"
FIR_RANGE=(445212268,478462203,478462204,"9c21b774c1f6470d393e420c40282bfdc210533224ca1a4b8a4d0b67d7874561")
COMPS={5120:"i1",5121:"u1",5122:"<i2",5123:"<u2",5125:"<u4",5126:"<f4"}
DIMS={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
pinned=json.loads(PIN_FILE.read_text())
audit={"license":"https://polyhaven.com/license — CC0; all actual source models/materials, no exact Last Light individual IDs claimed", "sources":{},"models":{},"derivatives":{}}
def digest(b):return hashlib.sha256(b).hexdigest()
def get(meta, label, range_spec=None):
    req=urllib.request.Request(meta["url"],headers={"User-Agent":AGENT})
    if range_spec:
        lo,hi,total,expected=range_spec;req.add_header("Range",f"bytes={lo}-{hi}")
    with urllib.request.urlopen(req,timeout=120) as res:
        if range_spec:
            assert res.status==206 and res.headers.get("Content-Range")==f"bytes {lo}-{hi}/{total}",(label,res.status,res.headers.get("Content-Range"))
            assert int(res.headers["Content-Length"])==hi-lo+1
            b=res.read(hi-lo+2)
            assert len(b)==hi-lo+1 and digest(b)==expected,label
            proof={"url":meta["url"],"range":[lo,hi,total],"bytes":len(b),"sha256":digest(b),"published_whole_md5":meta["md5"],"whole_md5_verified":False,"note":"All referenced selected C bytes verified against independent exact prior HTTP206 SHA256; omitted other variants, no whole digest claim."}
        else:
            assert int(res.headers.get("Content-Length",meta["size"]))==meta["size"],label
            b=res.read(meta["size"]+1)
            assert len(b)==meta["size"] and hashlib.md5(b).hexdigest()==meta["md5"], label
            proof={"url":meta["url"],"bytes":len(b),"md5_verified":meta["md5"],"sha256":digest(b)}
    audit["sources"][label]=proof
    print("SOURCE",label,len(b),digest(b),flush=True)
    return b
def save(p,b):
    p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b);return str(p)
def tex_source(asset,k,folder):
    m=pinned[asset]["files"][k];name=m["url"].split("/")[-1];return pathlib.Path(save(folder/name,get(m,asset+"/"+k)))
def ext_uri(p,parent):return p.relative_to(parent).as_posix()
def orig_model(asset,out):
    d=pinned[asset];dst=out/asset;dst.mkdir(parents=True,exist_ok=True)
    g=dst/d["files"]["gltf"]["url"].split("/")[-1];data=get(d["files"]["gltf"],asset+"/gltf");save(g,data)
    spec=json.loads(data)
    for name,row in d["includes"].items():save(dst/name,get(row,asset+"/"+name))
    rows=[]
    for node in spec["nodes"]:
        if "mesh" not in node:continue
        rows.append(mesh_summary(spec,spec["meshes"][node["mesh"]],node["name"]))
    audit["models"][str(g.relative_to(out))]={"source":asset,"unchanged_official_gltf":True,"nodes":rows}
    return g
def mesh_summary(doc,mesh,name):
    n=sum(doc["accessors"][p["indices"]]["count"]//3 for p in mesh["primitives"])
    a=[doc["accessors"][p["attributes"]["POSITION"]] for p in mesh["primitives"]]
    return {"node":name,"triangles":n,"bounds":[[min(x["min"][i] for x in a),max(x["max"][i] for x in a)] for i in range(3)]}
def decode(doc,raw,base,idx):
    a=doc["accessors"][idx];v=doc["bufferViews"][a["bufferView"]]
    dt=np.dtype(COMPS[a["componentType"]]);dim=DIMS[a["type"]]
    start=v.get("byteOffset",0)+a.get("byteOffset",0)-base
    assert start>=0 and start+v["byteLength"]<=len(raw)+a.get("byteOffset",0)
    stride=v.get("byteStride",dim*dt.itemsize)
    return np.ndarray((a["count"],dim),dtype=dt,buffer=raw,offset=start,strides=(stride,dt.itemsize))
def retain_complete_islands(indices,pos,target,seed):
    """Select whole connected source islands at real coordinates.
    No invented leaf cards, scaling, triangles, UVs or new topology."""
    faces=indices.reshape(-1,3)
    if len(faces)<=target:return faces,None
    n=len(pos);edges=faces[:,[0,1,1,2,2,0]].reshape(-1,2)
    graph=coo_matrix((np.ones(len(edges),dtype=np.int8),(edges[:,0],edges[:,1])),shape=(n,n)).tocsr()
    nc,lab=connected_components(graph,directed=False,return_labels=True)
    key=lab[faces[:,0]]
    cnt=np.bincount(key,minlength=nc)
    xyz=np.column_stack([np.bincount(key,weights=pos[faces[:,0],j],minlength=nc)/np.maximum(cnt,1) for j in range(3)])
    rng=np.random.default_rng(seed)
    candidates=np.flatnonzero(cnt>0)
    # Spatial stratification: retain at least small complete source islands
    # per occupied .55m crown cell, then sample remaining with fixed seed.
    cells=np.floor(xyz[candidates]/.55).astype(np.int32)
    order=np.lexsort((rng.random(len(candidates)),cells[:,2],cells[:,1],cells[:,0]))
    ordered=candidates[order];sc=cells[order]
    first=np.ones(len(ordered),dtype=bool)
    first[1:]=np.any(sc[1:]!=sc[:-1],axis=1)
    priority=np.concatenate([ordered[first],rng.permutation(ordered[~first])])
    keep=np.zeros(nc,dtype=bool);used=0
    for i in priority:
        if used+cnt[i]<=target:
            keep[i]=True;used+=int(cnt[i])
        if used>=target*.99:break
    chosen=faces[keep[key]]
    assert len(chosen)>min(target*.55,len(faces)*.08),(len(chosen),target,nc)
    print("LOD complete source islands",int(keep.sum()),"of",int((cnt>0).sum()),"triangles",len(chosen),"of",len(faces),flush=True)
    return chosen,{"source_islands":int((cnt>0).sum()),"kept_islands":int(keep.sum()),"source_triangles":len(faces),"kept_triangles":len(chosen)}
def simplify_opaque(indices,pos,ratio):
    # meshoptimizer 0.20, actual original vertices and attributes retained.
    # No generated replacement mesh. The result is a subset/re-indexing
    # of the scanned surface, with a bounded 3% relative error target.
    src=np.ascontiguousarray(indices,dtype=np.uint32)
    xyz=np.ascontiguousarray(pos,dtype=np.float32)
    target=max(120,int(len(src)*ratio)//3*3)
    if target>=len(src):return src.reshape(-1,3),{"source_triangles":len(src)//3,"kept_triangles":len(src)//3,"relative_error":0}
    lib=ctypes.CDLL(ctypes.util.find_library("meshoptimizer") or "libmeshoptimizer.so")
    up=ctypes.POINTER(ctypes.c_uint);fp=ctypes.POINTER(ctypes.c_float)
    f=lib.meshopt_simplify
    f.argtypes=[up,up,ctypes.c_size_t,fp,ctypes.c_size_t,ctypes.c_size_t,ctypes.c_size_t,ctypes.c_float,ctypes.c_uint,fp]
    f.restype=ctypes.c_size_t
    dest=np.empty(len(src),dtype=np.uint32);err=ctypes.c_float()
    n=f(dest.ctypes.data_as(up),src.ctypes.data_as(up),len(src),xyz.ctypes.data_as(fp),len(xyz),12,target,.03,0,ctypes.byref(err))
    assert 0<n<=len(src) and n%3==0 and err.value<=.031
    return dest[:n].reshape(-1,3),{"source_triangles":len(src)//3,"kept_triangles":int(n//3),"relative_error":float(err.value),"target_triangles":target//3}
def subset_tree(asset,variant,raw,base,doc,root,folder,stem,twig_target=None,opaque_ratio=.08):
    selected=doc["meshes"][variant];node=next(x for x in doc["nodes"] if x.get("mesh")==variant)
    dst={"asset":{"version":"2.0","generator":"Tire Chaos exact source glTF subset; original geometry and PBR"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0,"name":stem}],"meshes":[{"name":stem,"primitives":[]}],"buffers":[{"uri":stem+".bin","byteLength":0}],"bufferViews":[],"accessors":[],"materials":copy.deepcopy(root["materials"]),"textures":copy.deepcopy(root["textures"]),"images":copy.deepcopy(root["images"]),"samplers":copy.deepcopy(root.get("samplers",[]))}
    if root.get("extensionsUsed"):dst["extensionsUsed"]=root["extensionsUsed"]
    binary=bytearray();notes=[]
    def add(arr,a,old_v,target):
        while len(binary)%4:binary.append(0)
        offset=len(binary);data=np.ascontiguousarray(arr).tobytes();binary.extend(data)
        vi=len(dst["bufferViews"]);dst["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":len(data),"target":target})
        ac={k:copy.deepcopy(v) for k,v in a.items() if k not in ["bufferView","byteOffset","count","min","max","sparse"]}
        ac.update({"bufferView":vi,"count":len(arr)})
        if "min" in a or "max" in a:
            ac["min"]=np.min(arr,axis=0).tolist();ac["max"]=np.max(arr,axis=0).tolist()
        idx=len(dst["accessors"]);dst["accessors"].append(ac);return idx
    for prim in selected["primitives"]:
        material=doc["materials"][prim["material"]]["name"]
        source_index=decode(doc,raw,base,prim["indices"]).reshape(-1)
        pos=decode(doc,raw,base,prim["attributes"]["POSITION"])
        attrs={k:decode(doc,raw,base,i) for k,i in prim["attributes"].items()}
        if twig_target is not None:
            if "twig" in material:
                faces,note=retain_complete_islands(source_index,pos,twig_target,123742+variant)
            else:faces,note=simplify_opaque(source_index,pos,opaque_ratio)
            unique,rev=np.unique(faces.reshape(-1),return_inverse=True)
            indices=rev.astype(source_index.dtype).reshape(-1,1)
            attrs={k:v[unique] for k,v in attrs.items()}
            notes.append({"material":material,**(note or {})})
        else:indices=source_index.reshape(-1,1)
        q={"mode":prim.get("mode",4),"attributes":{},"material":root["material_map"][prim["material"]]}
        for k,arr in attrs.items():
            ai=prim["attributes"][k]
            q["attributes"][k]=add(arr,doc["accessors"][ai],doc["bufferViews"][doc["accessors"][ai]["bufferView"]],34962)
        ai=prim["indices"]
        q["indices"]=add(indices,doc["accessors"][ai],doc["bufferViews"][doc["accessors"][ai]["bufferView"]],34963)
        dst["meshes"][0]["primitives"].append(q)
    dst["buffers"][0]["byteLength"]=len(binary)
    g=folder/(stem+".gltf");save(g,json.dumps(dst,separators=(",",":")).encode());save(folder/(stem+".bin"),binary)
    a=mesh_summary(dst,dst["meshes"][0],stem)
    audit["models"][str(g.relative_to(outdir))]={"source_asset":asset,"source_node":node["name"],"original_translation_ignored_for_individual_placement":node.get("translation",[0,0,0]),"original_units_metres":True,"source":mesh_summary(doc,selected,node["name"]),"output":a,"geometry":"exact original selected primitive vertices and attributes; optional whole source twig islands and meshoptimizer opaque surface re-indexing","lod_islands":notes}
    return g
def tree_materials(asset,doc,variant,folder):
    # Copy actual source material definitions, including UV texture transforms.
    # Patch official glTF packaging omissions only: separate exact source twig alpha
    # and direct original trunk-C maps; original colors untouched.
    remap={};mats=[];images=[];textures=[];memo={}
    source=pinned[asset]
    texdir=folder/"textures";texdir.mkdir(parents=True,exist_ok=True)
    def use(path):
        path=pathlib.Path(path);uri=ext_uri(path,folder)
        if uri in memo:return memo[uri]
        i=len(images);images.append({"uri":uri,"mimeType":"image/png" if path.suffix==".png" else "image/jpeg"})
        textures.append({"source":i,"sampler":0});memo[uri]=i;return i
    def from_include(idx):
        im=doc["images"][doc["textures"][idx]["source"]]
        uri=im["uri"];path=folder/uri
        if not path.exists():save(path,get(source["includes"][uri],asset+"/"+uri))
        return path
    def rewrite(ref,newidx):ref["index"]=newidx
    alpha_path=None
    for p in doc["meshes"][variant]["primitives"]:
        old=p["material"]
        if old in remap:continue
        m=copy.deepcopy(doc["materials"][old]);name=m["name"];pbr=m.get("pbrMetallicRoughness",{})
        refs=[("normal",m.get("normalTexture")),("diff",pbr.get("baseColorTexture")),("arm",pbr.get("metallicRoughnessTexture"))]
        for kind,ref in refs:
            if not ref:continue
            if asset=="fir_tree_01" and "trunk_c" in name:
                key="trunk_c_"+("nor_gl" if kind=="normal" else kind)
                path=tex_source(asset,key,texdir)
            else:path=from_include(ref["index"])
            if "twig" in name and kind=="diff":
                if alpha_path is None:
                    alpha_path=tex_source(asset,"twig_alpha",texdir)
                color=Image.open(path).convert("RGB");alpha=Image.open(alpha_path).convert("L")
                assert color.size==alpha.size and min(alpha.getextrema())<30 and max(alpha.getextrema())>220,(color.size,alpha.size,alpha.getextrema())
                rgba=color.convert("RGBA");rgba.putalpha(alpha)
                derived=texdir/(asset+"_twig_diff_alpha_2k.png");rgba.save(derived,compress_level=6)
                audit["derivatives"][str(derived.relative_to(outdir))]={"method":"actual unmodified source RGB combined with exact original alpha map; no generated pixels","source_rgb_sha256":digest(path.read_bytes()),"source_alpha_sha256":digest(alpha_path.read_bytes()),"size":list(color.size),"alpha_extrema":alpha.getextrema()}
                path=derived
                m["alphaMode"]="MASK";m["alphaCutoff"]=.45
            rewrite(ref,use(path))
        # Actual source ARM red channel = AO. Retain original PBR maps and bind AO.
        if pbr.get("metallicRoughnessTexture"):
            m["occlusionTexture"]=copy.deepcopy(pbr["metallicRoughnessTexture"])
        pbr["metallicFactor"]=0.0
        m["doubleSided"]=True
        remap[old]=len(mats);mats.append(m)
    # Separate direct alpha/opaque JPG source files are proof but not runtime
    # dependencies; remove originals after recording their SHA; derivatives kept.
    linked={x["uri"] for x in images}
    for path in texdir.glob("*"):
        if ext_uri(path,folder) not in linked:path.unlink()
    return {"materials":mats,"textures":textures,"images":images,"samplers":[{"magFilter":9729,"minFilter":9987,"wrapS":10497,"wrapT":10497}],"material_map":remap,"extensionsUsed":doc.get("extensionsUsed",[])}
def acquire_tree(asset,variant,stem,folder,range_spec=None,target=60000):
    src=pinned[asset];doc=json.loads(get(src["files"]["gltf"],asset+"/gltf"));binname=doc["buffers"][0]["uri"]
    raw=get(src["includes"][binname],asset+"/"+binname,range_spec)
    base=range_spec[0] if range_spec else 0
    folder.mkdir(parents=True,exist_ok=True)
    mats=tree_materials(asset,doc,variant,folder)
    full=subset_tree(asset,variant,raw,base,doc,mats,folder,stem+"_full")
    near=subset_tree(asset,variant,raw,base,doc,mats,folder,stem+"_near",target,.13)
    mid=subset_tree(asset,variant,raw,base,doc,mats,folder,stem+"_mid",max(3500,target//4),.065)
    return full,near,mid
def ground(asset,folder):
    folder.mkdir(parents=True,exist_ok=True)
    for key in ["Diffuse","nor_gl","arm","Displacement"]:
        row=pinned[asset]["files"][key]
        # All original 2K JPEG PBR/height maps, no color preprocessing.
        b=get(row,asset+"/"+key);name={"Diffuse":"albedo","nor_gl":"normal","arm":"arm","Displacement":"height"}[key]+".jpg"
        save(folder/name,b)
def board(preview_dir):
    # Direct actual source photographic material crops (not gameplay).
    order=[("Forest Ground 03",outdir/"forrest_ground_03/albedo.jpg"),("Gravel Road",outdir/"gravel_road/albedo.jpg")]
    canvas=Image.new("RGB",(960,510),(23,29,34));draw=ImageDraw.Draw(canvas);draw.text((18,10),"POLY HAVEN CC0 / exact 2K original source albedo crops, not game screenshots",fill="white")
    for j,(name,p) in enumerate(order):
        im=Image.open(p).convert("RGB");im.thumbnail((456,456));canvas.paste(im,(12+j*480,38));draw.text((14+j*480,494),name,fill="white")
    canvas.save(preview_dir/"direct-ground-source-board.jpg",quality=92)
def main():
    global outdir
    ap=argparse.ArgumentParser();ap.add_argument("--out",type=pathlib.Path,default=BASE/"assets/swiss_last_light");ap.add_argument("--preview",type=pathlib.Path,required=True);args=ap.parse_args();outdir=args.out.resolve();outdir.mkdir(parents=True,exist_ok=True);args.preview.mkdir(parents=True,exist_ok=True)
    acquire_tree("fir_tree_01",2,"fir_tree_01_c",outdir/"fir_tree_01",FIR_RANGE,46000)
    acquire_tree("pine_sapling_small",0,"pine_sapling_small_b",outdir/"pine_sapling_small",None,18000)
    orig_model("rock_face_02",outdir)
    orig_model("rock_moss_set_01",outdir)
    for a in ["forrest_ground_03","gravel_road"]:ground(a,outdir/a)
    audit["catalog"]={k:v["info"] for k,v in pinned.items()}
    audit["files"]={str(p.relative_to(outdir)):{"bytes":p.stat().st_size,"sha256":digest(p.read_bytes())} for p in sorted(outdir.rglob("*")) if p.is_file()}
    audit["total_asset_bytes"]=sum(x["bytes"] for x in audit["files"].values())
    assert audit["total_asset_bytes"]<145_000_000,audit["total_asset_bytes"]
    save(outdir/"SOURCES.json",json.dumps(audit,indent=2).encode())
    board(args.preview)
    print("SWISS SOURCE ASSET ACQUISITION OK",json.dumps({"bytes":audit["total_asset_bytes"],"models":audit["models"]}),flush=True)
if __name__=="__main__":main()
