#!/usr/bin/env python3
"""Verify the independently audited original-source native package before staging runtime files."""
import argparse, hashlib, json, pathlib, shutil, tarfile, tempfile, zlib
SHA = "0150d1dfa931a46711bc48b752bf3b60c6e7ec5067cb4256909cbb7c7876331b"
MANIFEST = "d9154cb1a1843bd44583467ec99f18381e924637de037fa0cbd11f3dad4193c5"
PHOTO = "67f2fca564cc319059d46c20530df2cde075fb97f94a4c9d343bd956419ecbf0"
def sha(b): return hashlib.sha256(b).hexdigest()
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("archive",type=pathlib.Path)
    ap.add_argument("--godot",type=pathlib.Path,default=pathlib.Path(__file__).resolve().parents[1])
    ap.add_argument("--verify-only",action="store_true")
    args=ap.parse_args()
    if sha(args.archive.read_bytes())!=SHA: raise ValueError("archive checksum mismatch")
    with tarfile.open(args.archive,"r:gz") as t:
        def get(name):
            m=t.getmember("clip-source/"+name)
            if not m.isfile(): raise ValueError("not a regular member: "+name)
            f=t.extractfile(m)
            if f is None: raise ValueError("missing member: "+name)
            return f.read()
        files={"REGISTERED-MESH.json":get("REGISTERED-MESH.json")}
        if sha(files["REGISTERED-MESH.json"])!=MANIFEST: raise ValueError("manifest checksum mismatch")
        manifest=json.loads(files["REGISTERED-MESH.json"])
        files["original-photo.jpg"]=get("original-photo.jpg")
        if sha(files["original-photo.jpg"])!=PHOTO: raise ValueError("photo checksum mismatch")
        for label in ("near","far"):
            row=manifest["lods"][label];name=label+".gltf"
            files[name]=get(name)
            if sha(files[name])!=row["gltf_sha256"]: raise ValueError(name)
            for b in row["buffers"]:
                name=b["uri"];files[name]=get(name)
                if len(files[name])!=b["bytes"] or sha(files[name])!=b["sha256"]: raise ValueError(name)
        for label in ("surface_query","collar"):
            row=manifest[label]["geometry"];name=row["name"];files[name]=get(name)
            raw=zlib.decompress(files[name])
            if sha(files[name])!=row["sha256"] or len(raw)!=row["raw_bytes"] or sha(raw)!=row["raw_sha256"]: raise ValueError(name)
    if not args.verify_only:
        destination=args.godot/"assets/elevation/dolomite_montanaia/registered_mesh"
        destination.mkdir(parents=True,exist_ok=True)
        with tempfile.TemporaryDirectory(dir=destination) as tmp:
            for name,data in files.items(): (pathlib.Path(tmp)/name).write_bytes(data)
            for name in files: shutil.move(str(pathlib.Path(tmp)/name),destination/name)
    print(json.dumps({"verified":True,"installed":not args.verify_only,"files":sorted(files),"bytes":sum(map(len,files.values())),"manifest":MANIFEST}))
if __name__=="__main__": main()
