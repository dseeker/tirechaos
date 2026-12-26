#!/usr/bin/env python3
"""Exact dense Fir01 B source only. Reuse earlier verified CC0 texture bytes.
No source variant A/C repeat downloads; one bounded HTTP206 range. 
"""
import argparse,copy,hashlib,json,pathlib,urllib.request
import acquire_swiss_last_light_assets as src
AGENT="TireChaosAssetReview/1.0 (native Swiss dense fir source)"
RANGE=(288300420,445212267,478462204)
def main():
    ap=argparse.ArgumentParser();ap.add_argument("--prior",type=pathlib.Path,required=True);ap.add_argument("--out",type=pathlib.Path,required=True);a=ap.parse_args()
    prior=a.prior.resolve();out=a.out.resolve();folder=out/"fir_tree_01"
    src.outdir=out
    d=json.loads((prior/"SOURCES.json").read_text())
    # Existing verified actual source texture assets from first acquisition.
    for p in (folder/"textures").rglob("*"):
        if p.is_file():
            rel=p.relative_to(out).as_posix()
            assert rel in d["files"] and src.digest(p.read_bytes())==d["files"][rel]["sha256"],rel
    meta=src.pinned["fir_tree_01"]
    doc=json.loads(src.get(meta["files"]["gltf"],"fir_tree_01/gltf"))
    bmeta=meta["includes"][doc["buffers"][0]["uri"]]
    lo,hi,total=RANGE;assert total==bmeta["size"]
    req=urllib.request.Request(bmeta["url"],headers={"User-Agent":AGENT,"Range":f"bytes={lo}-{hi}"})
    with urllib.request.urlopen(req,timeout=120) as res:
        assert res.status==206 and res.headers.get("Content-Range")==f"bytes {lo}-{hi}/{total}"
        assert int(res.headers["Content-Length"])==hi-lo+1
        raw=res.read(hi-lo+2)
    assert len(raw)==hi-lo+1
    proof={"url":bmeta["url"],"range":[lo,hi,total],"bytes":len(raw),"sha256":src.digest(raw),"published_whole_md5":bmeta["md5"],"whole_md5_verified":False,"note":"Exact selected B source bufferViews, HTTP206 verified. Whole original package not downloaded or verified. This is first actual selected B observation; pin its measured SHA for any future repro."}
    src.audit["sources"]["fir_tree_01/selected_B_range"]=proof
    print("SOURCE DENSE FIR B RANGE",json.dumps(proof),flush=True)
    # Copy the exact already-corrected C source material mappings for bark,
    # dead branches and twig. B's actual trunk uses the same source maps
    # already bound to dead branches as documented by official package.
    c=json.loads((folder/"fir_tree_01_c_full.gltf").read_text())
    old_by_name={m["name"]:m for m in c["materials"]}
    mats=[];remap={}
    for p in doc["meshes"][1]["primitives"]:
        idx=p["material"];original=doc["materials"][idx];name=original["name"]
        if idx in remap:continue
        if name in old_by_name:m=copy.deepcopy(old_by_name[name])
        else:
            assert name=="fir_tree_01_trunk_b"
            m=copy.deepcopy(original);maps=old_by_name["fir_tree_01_dead_branches"]
            m["normalTexture"]["index"]=maps["normalTexture"]["index"]
            for k in ["baseColorTexture","metallicRoughnessTexture"]:m["pbrMetallicRoughness"][k]["index"]=maps["pbrMetallicRoughness"][k]["index"]
            m["occlusionTexture"]=copy.deepcopy(m["pbrMetallicRoughness"]["metallicRoughnessTexture"])
        mats.append(m);remap[idx]=len(mats)-1
    root={"materials":mats,"textures":c["textures"],"images":c["images"],"samplers":c["samplers"],"material_map":remap,"extensionsUsed":c.get("extensionsUsed",[])}
    g=src.subset_tree("fir_tree_01",1,raw,lo,doc,root,folder,"fir_tree_01_b_source_full")
    row=src.audit["models"][str(g.relative_to(out))]
    assert row["output"]["triangles"]==2300624 and row["source"]["bounds"]==row["output"]["bounds"]
    result={"method":"Exact full original dense Fir B source mesh (all twig islands) with corrected direct original source alpha maps. Only transient glTF; runtime Godot compressed actual mesh proof separate.","first_source_manifest_sha256":src.digest((prior/"SOURCES.json").read_bytes()),"source":src.audit,"shared_texture_hashes":{str(p.relative_to(out)):src.digest(p.read_bytes()) for p in (folder/"textures").rglob("*") if p.is_file()},"transient_gltf_sha256":src.digest(g.read_bytes()),"transient_bin_sha256":src.digest(g.with_suffix(".bin").read_bytes())}
    (out/"DENSE-FIR-SOURCE.json").write_text(json.dumps(result,indent=2))
    print("DENSE FIR B FULL EXACT",json.dumps(row),flush=True)
if __name__=="__main__":main()
