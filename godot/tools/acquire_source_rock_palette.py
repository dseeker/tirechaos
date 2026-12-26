import argparse,hashlib,json,pathlib,urllib.request,urllib.parse,io
import numpy as np
from PIL import Image,ImageDraw
ap=argparse.ArgumentParser();ap.add_argument("--out",required=True,type=pathlib.Path);ap.add_argument("--game",required=True,type=pathlib.Path);a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
headers={"User-Agent":"Tire Chaos open source Godot CC0 small rock palette source verification / https://github.com/dseeker/tirechaos"}
def get(url,limit=55_000_000):
    with urllib.request.urlopen(urllib.request.Request(url,headers=headers),timeout=120) as r:
        raw=r.read(limit+1);assert len(raw)<=limit,"bounded original source package";return raw
def leaves(x):
    if isinstance(x,dict):
        if "url" in x and "md5" in x and "size" in x:yield x
        for v in x.values():yield from leaves(v)
    elif isinstance(x,list):
        for v in x:yield from leaves(v)
def save(row,path):
    raw=path.read_bytes() if path.exists() else get(row["url"]);assert len(raw)==row["size"] and hashlib.md5(raw).hexdigest()==row["md5"];path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(raw)
    d={"path":str(path.relative_to(a.out)),"url":row["url"],"bytes":len(raw),"md5":row["md5"],"sha256":hashlib.sha256(raw).hexdigest()}
    if path.suffix.lower() in (".jpg",".png"):
        im=Image.open(io.BytesIO(raw));d.update(size=list(im.size),mode=im.mode)
    return raw,d
manifest={"license":"CC0 1.0","license_url":"https://polyhaven.com/license","source_note":"Poly Haven source library equivalents, not verified Last Light exact assets; not scanned Glencoe or Swiss site geology.","assets":{}}
for aid in ("rock_moss_set_01","stone_01","rock_face_01"):
    info_url="https://api.polyhaven.com/info/"+aid;file_url="https://api.polyhaven.com/files/"+aid
    info=json.loads(get(info_url));doc=json.loads(get(file_url));rows=list(leaves(doc));name=aid+"_2k.gltf"
    gl=next(r for r in rows if urllib.parse.urlsplit(r["url"]).path.endswith("/"+name))
    root=a.out/"models"/aid;raw,row=save(gl,root/name);g=json.loads(raw)
    required=[b["uri"] for b in g["buffers"]]+[im["uri"] for im in g["images"]]
    records=[row]
    for uri in required:
        n=pathlib.PurePosixPath(uri);assert not n.is_absolute() and ".." not in n.parts
        candidates=[r for r in rows if pathlib.PurePosixPath(urllib.parse.urlsplit(r["url"]).path).name==n.name]
        assert candidates,"Missing exact dependency "+uri
        # Identical basename rows must agree on original metadata regardless of provider mirrors.
        assert len({(r["md5"],r["size"]) for r in candidates})==1
        _,rec=save(candidates[0],root/uri);records.append(rec)
    assert sum(r["bytes"] for r in records)<65_000_000
    gltf_tri=sum(g["accessors"][p["indices"]]["count"]//3 for m in g["meshes"] for p in m["primitives"] if p.get("mode",4)==4)
    images=[r for r in records if "size" in r]
    assert any("diff" in x["path"] for x in images) and any("nor_gl" in x["path"] for x in images) and any("arm" in x["path"] or "_rough_" in x["path"] for x in images)
    assert all(x["size"]==[2048,2048] for x in images)
    manifest["assets"][aid]={"page":"https://polyhaven.com/a/"+aid,"metadata_api":file_url,"info_api":info_url,"authors":info["authors"],"provider_dimensions_mm":info.get("dimensions"),"provider_faces":info.get("faces"),"gltf_triangles_all_original_nodes":gltf_tri,"materials":g["materials"],"nodes":[n.get("name","") for n in g["nodes"]],"files":records}
    print("SOURCE",aid,json.dumps(manifest["assets"][aid]),flush=True)
# Source terrain role placement hypothesis: authentic measured DTM-derived roles, not surveyed geology.
# Avoid legal playable area for visual-only proposed scenery; no game modification.
p=a.game/"assets/elevation/highland_survey_art";h=json.loads((p/"habitat_manifest.json").read_text());m=json.loads((a.game/"assets/elevation/highland_survey/manifest.json").read_text())
assert h["exact_float32_source_sha256"]==m["original_float32_le_sha256"]
for r in h["maps"]:
    assert hashlib.sha256((p/r["file"]).read_bytes()).hexdigest()==r["png_sha256"]
cover=np.asarray(Image.open(p/"habitat_weights.png"),dtype=float)/255.;plant=np.asarray(Image.open(p/"plant_likelihood.png"),dtype=float)/255.;ex=np.asarray(Image.open(p/"geom_exposure.png"),dtype=float)/255.
zz,xx=np.indices(cover.shape[:2]);x=h["source_world_min_xz"][0]+xx*h["source_sample_spacing_m"];z=h["source_world_min_xz"][1]+zz*h["source_sample_spacing_m"]
outside=(x<m["play_min_xz"][0]-35)|(x>m["play_max_xz"][0]+35)|(z<m["play_min_xz"][1]-35)|(z>m["play_max_xz"][1]+35)
role=(cover[:,:,3]>.65)&(plant[:,:,2]>.6)&(ex[:,:,0]<.45)&outside
score=(cover[:,:,3]+plant[:,:,2]+ex[:,:,1])*role;sites=[]
# Six deterministic separated measured-role candidates outside play area; no random placement.
for _ in range(6):
    i,j=np.unravel_index(score.argmax(),score.shape);assert score[i,j]>0
    sites.append({"world_xz_m":[float(x[i,j]),float(z[i,j])],"source_role_pixel_rc":[int(i),int(j)],"exposed_rock_probability":float(cover[i,j,3]),"clast_probability":float(plant[i,j,2]),"cliff_probability":float(ex[i,j,0]),"outside_legal_play_bounds":True,"proposed":"stone_01 at original small scale as slate-like clast analogue; terrain seating and collision require later review"})
    score[(x-x[i,j])**2+(z-z[i,j])**2<125**2]=0
manifest["highland_source_role_proposal"]={"source":h["source_limit"],"source_sha256":h["exact_float32_source_sha256"],"license":m["license"],"source_url":m["source_url"],"source_game_play_bounds": [m["play_min_xz"],m["play_max_xz"]],"sites":sites,"not_actual_photographed_clasts":True}
im=Image.open(p/"habitat_weights.png").convert("RGB");d=ImageDraw.Draw(im)
for k,s in enumerate(sites):
    i,j=s["source_role_pixel_rc"];d.ellipse((j-4,i-4,j+4,i+4),outline="white",width=2);d.text((j+5,i),str(k+1),fill="white")
im.save(a.out/"highland-role-proposal.png")
(a.out/"SOURCES.json").write_text(json.dumps(manifest,indent=2)+"\n")
(a.out/"NOTICE.md").write_text("Original Poly Haven CC0 model packages retained unchanged; https://polyhaven.com/license. Highland source role map and location proposals use Scottish Public Sector LiDAR, Scottish Government / SEPA / Scottish Water and Open Government Licence v3; derived probabilities not surveyed clasts. No game integration; no claim exact Last Light artist model IDs or geological identity.")
print("ROLE",json.dumps(manifest["highland_source_role_proposal"]),flush=True)
