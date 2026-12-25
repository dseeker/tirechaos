#!/usr/bin/env python3
"""Download exact official CC0 PBR maps. No source modifications."""
import urllib.request,json,hashlib
from pathlib import Path
out=Path(__file__).resolve().parents[1]/"assets/terrain/swiss_village_realist"
out.mkdir(parents=True,exist_ok=True)
headers={"User-Agent":"TireChaos-Godot-Asset-Provenance/1.0"}
def get(url):return urllib.request.urlopen(urllib.request.Request(url,headers=headers),timeout=45).read()
sources={"license":"CC0 1.0","license_url":"https://polyhaven.com/license","assets":[]}
for asset in ["weathered_plank_siding","grassy_cobblestone"]:
 doc=json.loads(get("https://api.polyhaven.com/files/"+asset))
 entry={"asset":asset,"page":"https://polyhaven.com/a/"+asset,"files":[]}
 for role,choices in [("albedo",["Diffuse","diff"]),("normal",["nor_gl"]),("roughness",["Rough","rough"])]:
  key=next(k for k in choices if k in doc)
  file=doc[key]["1k"]["jpg"]
  raw=get(file["url"])
  assert len(raw)==file["size"] and hashlib.md5(raw).hexdigest()==file["md5"],(asset,key)
  p=out/(asset+"_"+role+".jpg");p.write_bytes(raw)
  entry["files"].append({"filename":p.name,"source":file["url"],"bytes":len(raw),"md5":file["md5"],"sha256":hashlib.sha256(raw).hexdigest()})
  print(p.name,len(raw),flush=True)
 sources["assets"].append(entry)
(out/"SOURCES.json").write_text(json.dumps(sources,indent=2)+"\n")
