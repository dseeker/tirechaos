#!/usr/bin/env python3
"""Actual unthinned curated Poly Haven CC0 meadow source geometry.
Official source glTF variants intentionally retained as authored; no generated
blades, artificial colors, silhouette-thinning, or synthetic vegetation.
"""
import argparse,copy,hashlib,io,json,pathlib,urllib.request
from PIL import Image
import acquire_swiss_last_light_assets as shared

HERE=pathlib.Path(__file__).parent
PINS=json.loads((HERE/"swiss_last_light_meadow_sources.json").read_text())
shared.pinned=PINS
shared.audit={"license":"https://polyhaven.com/license — CC0; real source-library equivalent models, no exact Last Light asset ID or surveyed species claim","sources":{},"models":{},"derivatives":{}}
GRASS=["grass_medium_01","grass_medium_02"]
PLANTS=GRASS+["fern_02","weed_plant_02"]
def save(p,b):
    p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b)
def source_plant(asset,out):
    d=PINS[asset];dst=out/asset;dst.mkdir(parents=True,exist_ok=True)
    raw=shared.get(d["files"]["gltf"],asset+"/gltf");g=json.loads(raw)
    for name,row in d["includes"].items():save(dst/name,shared.get(row,asset+"/"+name))
    ar=shared.get(d["files"]["alpha"],asset+"/original_alpha")
    alpha=Image.open(io.BytesIO(ar)).convert("L")
    for mat in g["materials"]:
        pbr=mat["pbrMetallicRoughness"]
        idx=g["textures"][pbr["baseColorTexture"]["index"]]["source"]
        im=g["images"][idx];original=dst/im["uri"];color=Image.open(original).convert("RGB")
        assert color.size==alpha.size and min(alpha.getextrema())<30 and max(alpha.getextrema())>220,(asset,color.size,alpha.size,alpha.getextrema())
        rgba=color.convert("RGBA");rgba.putalpha(alpha)
        derived=original.with_name(asset+"_diff_alpha_2k.png");rgba.save(derived,compress_level=6)
        shared.audit["derivatives"][str(derived.relative_to(out))]={"method":"Exact original source RGB with exact original source alpha; no generated color/alpha, no geometry change","original_rgb_sha256":shared.digest(original.read_bytes()),"original_alpha_sha256":shared.digest(ar),"dimensions":list(rgba.size),"alpha_extrema":alpha.getextrema()}
        im["uri"]=str(derived.relative_to(dst));im["mimeType"]="image/png"
        original.unlink()
        mat["alphaMode"]="MASK";mat["alphaCutoff"]=.38 if asset in GRASS else .5
        mat["doubleSided"]=True
        pbr["metallicFactor"]=0.0
        if pbr.get("metallicRoughnessTexture"):mat["occlusionTexture"]=copy.deepcopy(pbr["metallicRoughnessTexture"])
    name=dst/(asset+"_full.gltf");save(name,json.dumps(g,separators=(",",":")).encode())
    rows=[]
    for node in g["nodes"]:
        if "mesh" not in node:continue
        row=shared.mesh_summary(g,g["meshes"][node["mesh"]],node["name"])
        row["original_display_translation"]=node.get("translation",[0,0,0]);rows.append(row)
    shared.audit["models"][str(name.relative_to(out))]={"source":asset,"geometry":"Original official provider full authored glTF BIN and all individual source mesh variants, no vertex/face/UV changes. JSON corrected direct alpha material binding only.","nodes":rows,"actual_triangles":sum(x["triangles"] for x in rows)}
    print("MEADOW FULL SOURCE",asset,json.dumps(rows),flush=True)
def source_fir(out):
    asset="fir_sapling_medium";d=PINS[asset];folder=out/asset;folder.mkdir(parents=True,exist_ok=True)
    doc=json.loads(shared.get(d["files"]["gltf"],asset+"/gltf"))
    lo,hi,total=d["range"];meta=d["includes"][doc["buffers"][0]["uri"]]
    req=urllib.request.Request(meta["url"],headers={"User-Agent":"TireChaosAssetReview/1.0 (native Swiss meadow source)","Range":f"bytes={lo}-{hi}"})
    with urllib.request.urlopen(req,timeout=120) as res:
        assert res.status==206 and res.headers.get("Content-Range")==f"bytes {lo}-{hi}/{total}"
        assert int(res.headers["Content-Length"])==hi-lo+1;raw=res.read(hi-lo+2)
    assert len(raw)==hi-lo+1 and total==meta["size"]
    shared.audit["sources"][asset+"/selected_C_range"]={"url":meta["url"],"range":[lo,hi,total],"bytes":len(raw),"sha256":shared.digest(raw),"published_whole_md5":meta["md5"],"whole_md5_verified":False,"note":"Exact complete selected authored C variant source bufferViews, HTTP206 verified, no other full package downloaded. Pin observed SHA for future reproduction."}
    d["files"]["twig_alpha"]=d["files"]["alpha"]
    root=shared.tree_materials(asset,doc,2,folder)
    g=shared.subset_tree(asset,2,raw,lo,doc,root,folder,"fir_sapling_medium_c_full")
    row=shared.audit["models"][str(g.relative_to(out))]
    assert row["source"]["triangles"]==427645==row["output"]["triangles"] and row["source"]["bounds"]==row["output"]["bounds"]
    print("MEADOW FULL FIR SOURCE",json.dumps(row),flush=True)
def main():
    a=argparse.ArgumentParser();a.add_argument("--out",type=pathlib.Path,required=True);p=a.parse_args();out=p.out.resolve();out.mkdir(parents=True,exist_ok=True);shared.outdir=out
    for asset in PLANTS:source_plant(asset,out)
    source_fir(out)
    shared.audit["catalog"]={k:v["info"] for k,v in PINS.items()}
    shared.audit["files"]={str(p.relative_to(out)):{"bytes":p.stat().st_size,"sha256":shared.digest(p.read_bytes())} for p in sorted(out.rglob("*")) if p.is_file()}
    shared.audit["total_asset_bytes"]=sum(x["bytes"] for x in shared.audit["files"].values())
    assert shared.audit["total_asset_bytes"]<85000000,shared.audit["total_asset_bytes"]
    (out/"SOURCES.json").write_text(json.dumps(shared.audit,indent=2))
    print("MEADOW SOURCE ACQUISITION OK",json.dumps({"bytes":shared.audit["total_asset_bytes"],"models":len(shared.audit["models"])}),flush=True)
if __name__=="__main__":main()
