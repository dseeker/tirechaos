#!/usr/bin/env python3
"""Actual CC0 source 2K PBR textures, exact official provider MD5/size."""
import hashlib,json,urllib.request
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
out=Path(__file__).resolve().parents[1]/"assets/terrain/highland_survey"
out.mkdir(parents=True,exist_ok=True)
assets={"mossy_rock":"mossy_rock","wet_mud":"brown_mud_rocks_01"}
def get(url):
 return urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"TireChaosDevelopment/1.0 CC0 asset retrieval"}),timeout=60).read()
manifest={"license":"CC0","license_url":"https://polyhaven.com/license","source_assets":{},"textures":[]}
jobs=[]
for role,asset in assets.items():
 files=json.loads(get("https://api.polyhaven.com/files/"+asset))
 info=json.loads(get("https://api.polyhaven.com/info/"+asset))
 manifest["source_assets"][role]={"asset":asset,"page":"https://polyhaven.com/a/"+asset,"authors":info["authors"],"dimensions_mm":info["dimensions"],"source_info_url":"https://api.polyhaven.com/info/"+asset}
 for channel,key in [("albedo","Diffuse"),("normal","nor_gl"),("orm","arm")]:jobs.append((role,asset,channel,files[key]["2k"]["jpg"]))
assert sum(j[3]["size"] for j in jobs)<23_000_000
def download(job):
 role,asset,channel,src=job
 name=f"{role}_{channel}.jpg";p=out/name
 data=get(src["url"])
 assert len(data)==src["size"] and hashlib.md5(data).hexdigest()==src["md5"],"official source checksum mismatch"
 p.write_bytes(data)
 return {"path":name,"asset":asset,"role":channel,"url":src["url"],"bytes":len(data),"md5":src["md5"],"sha256":hashlib.sha256(data).hexdigest(),"resolution":"2k"}
with ThreadPoolExecutor(max_workers=2) as pool:manifest["textures"]=list(pool.map(download,jobs))
(out/"SOURCES.json").write_text(json.dumps(manifest,indent=2)+"\n")
print("Official 2K CC0 source maps",len(jobs),"bytes",sum(x["bytes"] for x in manifest["textures"]))
