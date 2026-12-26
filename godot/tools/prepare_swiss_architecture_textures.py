#!/usr/bin/env python3
"""Exact official Poly Haven CC0 1K JPG PBR maps, advertised checksum verified."""
import hashlib,json,urllib.request
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
root=Path(__file__).resolve().parents[1]
dst=root/"assets/terrain/alpine_architecture"
dst.mkdir(parents=True,exist_ok=True)
assets={"slate":"roof_slates_03","terracotta":"roof_tiles","plaster":"white_plaster_rough_01","stone":"stone_wall"}
manifest={"license":"CC0","license_url":"https://polyhaven.com/license","source_assets":{},"textures":[]}
def req(url):
 return urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"TireChaosDevelopment/1.0 CC0 asset retrieval"}),timeout=45).read()
def get(item):
 role,asset,channel,source=item
 data=req(source["url"])
 assert len(data)==source["size"] and hashlib.md5(data).hexdigest()==source["md5"], "Source byte mismatch"
 filename=f"{role}_{channel}.jpg"
 (dst/filename).write_bytes(data)
 return {"path":filename,"asset":asset,"map":channel,"url":source["url"],"bytes":len(data),"md5":source["md5"],"sha256":hashlib.sha256(data).hexdigest(),"resolution":"1k"}
jobs=[]
for role,asset in assets.items():
 files=json.loads(req("https://api.polyhaven.com/files/"+asset))
 manifest["source_assets"][role]={"asset":asset,"page":"https://polyhaven.com/a/"+asset}
 for channel,key in [("albedo","Diffuse"),("normal","nor_gl"),("roughness","Rough")]:
  jobs.append((role,asset,channel,files[key]["1k"]["jpg"]))
assert sum(j[3]["size"] for j in jobs)<12_000_000
with ThreadPoolExecutor(max_workers=3) as pool:
 manifest["textures"]=list(pool.map(get,jobs))
(dst/"SOURCES.json").write_text(json.dumps(manifest,indent=2)+"\n")
print("Official CC0 1K maps",len(jobs),"bytes",sum(x["bytes"] for x in manifest["textures"]))
