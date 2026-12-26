#!/usr/bin/env python3
"""Stage independently verified optional expanded Montanaia runtime data; no network."""
import argparse,pathlib,zipfile,hashlib,json,zlib,shutil,tempfile
PACKAGE_SHA="1321989d3e6f818b672fa4d25c3beae3c402bd1a546227fac7a45f513c22bd79"
MANIFEST_SHA="ed0900e748f27651b0a322f626a54b1b67e9b37a5f3b250c741bf5f63d065f8a"
PHOTO_SHA="67f2fca564cc319059d46c20530df2cde075fb97f94a4c9d343bd956419ecbf0"
def sha(b):return hashlib.sha256(b).hexdigest()
def main():
 ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("archive",type=pathlib.Path);ap.add_argument("--godot",type=pathlib.Path,default=pathlib.Path(__file__).resolve().parents[1]);ap.add_argument("--verify-only",action="store_true");a=ap.parse_args()
 if sha(a.archive.read_bytes())!=PACKAGE_SHA:raise ValueError("archive checksum mismatch")
 with zipfile.ZipFile(a.archive) as z:
  def get(n):return z.read("rotated-clip/"+n)
  files={"REGISTERED-MESH.json":get("REGISTERED-MESH.json")}
  if sha(files["REGISTERED-MESH.json"])!=MANIFEST_SHA:raise ValueError("manifest checksum mismatch")
  m=json.loads(files["REGISTERED-MESH.json"]);files["original-photo.jpg"]=get("original-photo.jpg")
  if sha(files["original-photo.jpg"])!=PHOTO_SHA:raise ValueError("photo checksum mismatch")
  for label in ("near","far"):
   row=m["lods"][label];n=label+".gltf";files[n]=get(n)
   if sha(files[n])!=row["gltf_sha256"]:raise ValueError(n)
   for b in row["buffers"]:
    n=b["uri"];files[n]=get(n)
    if len(files[n])!=b["bytes"] or sha(files[n])!=b["sha256"]:raise ValueError(n)
  for row in (m["surface_query"]["geometry"],m["surface_query"]["coverage_mask"],m["collar"]["geometry"]):
   n=row["name"];files[n]=get(n);raw=zlib.decompress(files[n])
   if sha(files[n])!=row["sha256"] or len(raw)!=row["raw_bytes"] or sha(raw)!=row["raw_sha256"]:raise ValueError(n)
 if not a.verify_only:
  dst=a.godot/"assets/elevation/dolomite_montanaia/registered_mesh_expanded";dst.mkdir(parents=True,exist_ok=True)
  with tempfile.TemporaryDirectory(dir=dst) as tmp:
   for n,b in files.items():(pathlib.Path(tmp)/n).write_bytes(b)
   for n in files:shutil.move(str(pathlib.Path(tmp)/n),dst/n)
 print(json.dumps({"verified":True,"installed":not a.verify_only,"manifest":MANIFEST_SHA,"files":sorted(files),"bytes":sum(map(len,files.values()))}))
if __name__=="__main__":main()
