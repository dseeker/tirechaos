#!/usr/bin/env python3
"""Reproduce the exact scenic mesh from the pinned bounded source sample proof.
The raw 1.419 GB GeoTIFF is not bundled. Provenance includes every selected
compressed source tile and requested byte-range SHA-256, so independent raw
verification can retrieve those ranges from the original public URL.
"""
import base64,collections,hashlib,json,math,struct,zlib
from pathlib import Path
import argparse
ROOT=Path(__file__).resolve().parents[1]/"assets/elevation/tajogaite_survey"
def sha(data):return hashlib.sha256(data).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--source-dir",type=Path,default=ROOT);p.add_argument("--write",action="store_true");args=p.parse_args()
 root=args.source_dir;manifest=json.loads((root/"halo2022-manifest.json").read_text())
 packed=(root/"halo2022-range-provenance.bin").read_bytes()
 assert sha(packed)==manifest["source_provenance_deflate_sha256"]
 raw=zlib.decompress(packed);assert sha(raw)==manifest["source_provenance_raw_sha256"] and len(raw)==manifest["source_provenance_raw_bytes"]
 prov=json.loads(raw);samples={tuple(v["source_index"]):v for v in prov["actual_sample_vertices"]};screen=base64.b64decode(prov["directory_uniform_screen_bits_base64"])
 assert len(samples)==manifest["grid_sample_vertices"] and prov["directory_uniform_screen_shape"]==[152,288]
 core=manifest["core_rectangle_excluded_world_xz"];mesh=[];stats=collections.Counter();used=set()
 def suspicious(x,y):
  idx=y*288+x;return bool(screen[idx>>3]&(1<<(idx&7)))
 for cell in prov["cells"]:
  corners=[tuple(q) for q in cell["corners"]];pts=[samples[q] for q in corners]
  xs=[q["world_xz"][0] for q in pts];zs=[q["world_xz"][1] for q in pts]
  keys={tuple(q) for tri in cell["triangles"] for q in tri}
  if max(xs)>=core[0] and min(xs)<=core[2] and max(zs)>=core[1] and min(zs)<=core[3]:
   assert cell["decision"]=="excluded-2024-envelope";stats["excluded_2024_envelope_cells"]+=1;continue
  if not all(samples[q]["valid_full_tile"] for q in keys):
   assert cell["decision"]=="excluded-measured-void-or-partial";stats["excluded_measured_void_or_partial_cells"]+=1;continue
  a=min(x for x,y in corners);b=max(x for x,y in corners);c=min(y for x,y in corners);e=max(y for x,y in corners)
  if any(suspicious(x,y) for y in range(c,e+1) for x in range(a,b+1)):
   assert cell["decision"]=="excluded-suspicious-uniform-tile";stats["excluded_suspicious_uniform_tile_cells"]+=1;continue
  assert cell["decision"]=="kept"
  for tri in cell["triangles"]:
   for key in map(tuple,tri):
    point=samples[key];x,z=point["world_xz"];y=point["world_y"]
    assert math.isfinite(y) and point["valid_posts"]==128*128
    mesh.extend([x,y,z]);used.add(key)
   stats["mesh_triangles"]+=1;stats["triangles_"+cell["kind"]]+=1
  stats["kept_cells"]+=1
 assert dict(stats)==manifest["cell_stats"] and len(used)==manifest["used_measured_vertices"]
 actual=struct.pack("<%df"%len(mesh),*mesh);assert sha(actual)==manifest["mesh_raw_sha256"]
 compressed=zlib.compress(actual,9);assert sha(compressed)==manifest["mesh_deflate_sha256"]
 assert sha((root/"halo2022-pnoa.bin").read_bytes())==manifest["photo"]["sha256"]
 if args.write:(root/"halo2022-mesh.bin").write_bytes(compressed)
 else:assert (root/"halo2022-mesh.bin").read_bytes()==compressed
 print(f"Verified {stats['mesh_triangles']} exact measured source triangles, {len(used)} vertices, {len(samples)} grid samples and native-only photo: {sha(actual)}")
if __name__=="__main__":main()
