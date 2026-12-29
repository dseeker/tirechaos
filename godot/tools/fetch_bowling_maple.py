#!/usr/bin/env python3
"""Material source-only: exact CC0 original maps, not a lane scan or render proof."""
from __future__ import annotations
import hashlib
import json
from pathlib import Path
import tempfile
import urllib.request

ROOT=Path(__file__).resolve().parents[1]/"assets"/"bowling_maple"
EXPECTED={
 "white_maple_veneer_diff_2k.jpg":(1768512,"3a4572664bea18b46c801d04ff82f2b2","45ee4e8def749bdb41401f98277313b632e52c901d9deb62ca32578347063105"),
 "white_maple_veneer_nor_gl_2k.jpg":(1288607,"a61302105f0631a55b5bf13b68ac7599","c70d14bdb6a0953ab4a9f23af16c07324f94c597e30d058c7cd33d14d2d4fb59"),
 "white_maple_veneer_rough_2k.jpg":(2958169,"7f25e842a72ddcf8658a0913ffcab7d4","1184ebdeb279f7450852d5a5ce648bc96a045470acfa98aa3001dd38b65cfb51"),
}
BASE="https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_maple_veneer/"
LIMIT=6_100_000

def verify(raw:bytes,record:tuple[int,str,str])->bool:
 size,md5,sha=record
 return len(raw)==size and hashlib.md5(raw).hexdigest()==md5 and hashlib.sha256(raw).hexdigest()==sha and raw[:2]==b"\xff\xd8"

def main()->None:
 manifest=json.loads((ROOT/"SOURCES.json").read_text())
 assert manifest["source"]=="https://polyhaven.com/a/white_maple_veneer" and manifest["license"]=="CC0"
 assert manifest["dimensions_mm"]==[1000,1000]
 assert set(manifest["maps"])==set(EXPECTED)
 assert sum(x[0] for x in EXPECTED.values())==manifest["bytes"]<=LIMIT
 for name,record in EXPECTED.items():
  item=manifest["maps"][name]
  if (item["size"],item["md5"],item["sha256"])!=record or item["url"]!=BASE+name:raise ValueError("unapproved manifest change "+name)
  path=ROOT/name
  if path.exists() and not verify(path.read_bytes(),record):raise ValueError("refusing to overwrite different bytes "+name)
 for name,record in EXPECTED.items():
  path=ROOT/name
  if path.exists():continue
  req=urllib.request.Request(BASE+name,headers={"User-Agent":"Tire Chaos open source asset source verification (github.com/dseeker/tirechaos)"})
  with urllib.request.urlopen(req,timeout=60) as response:
   if not response.url.startswith(BASE):raise ValueError("unexpected source redirect")
   raw=response.read(record[0]+1)
  if not verify(raw,record):raise ValueError("exact original bytes mismatch "+name)
  with tempfile.NamedTemporaryFile(dir=ROOT,prefix=".source-",delete=False) as f:
   f.write(raw);tmp=Path(f.name)
  try:
   if path.exists():raise FileExistsError(path)
   # Hard link is exclusive: never overwrite a file created concurrently.
   import os
   os.link(tmp,path)
  finally:tmp.unlink(missing_ok=True)
 for name,record in EXPECTED.items():
  if not verify((ROOT/name).read_bytes(),record):raise ValueError("read-back mismatch "+name)
 print("Verified 3 original CC0 maps, 6015288 bytes; Godot import and native visual review still required.")

if __name__=="__main__":main()
