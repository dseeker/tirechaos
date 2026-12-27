#!/usr/bin/env python3
import hashlib,sys
from pathlib import Path
root=Path(sys.argv[1] if len(sys.argv)>1 else "godot");pack=root/"source-packs/irish_dingle_regional_chroma_v1";out=root/"assets/elevation/irish_dingle_native"
sha=lambda x:hashlib.sha256(x).hexdigest()
raw=b"".join((pack/p).read_bytes() for p in ['photo.part00', 'photo.part01', 'photo.part02', 'photo.part03', 'photo.part04', 'photo.part05', 'photo.part06']);assert sha(raw)=="c84d8bca4619398249fc04ca65fe45316f84b0f159c6f9b6f8a765afd1d51762"
manifest=(pack/"observed-regional-chroma-manifest.json").read_bytes();assert sha(manifest)=="457802cbf62c7c97ff14f682c1e709f285880898e13e43a0bfbdd28bd204aa21"
for name,data in [("observed_regional_chroma.png.source-bytes",raw),("observed-regional-chroma-manifest.json",manifest)]:
 p=out/name
 if p.exists() and sha(p.read_bytes())!=sha(data):raise ValueError("modified local source; refusing overwrite: "+str(p))
 if not p.exists():p.write_bytes(data)
print("STAGED ACTUAL REGIONAL SOURCE",sha(raw),len(raw))
