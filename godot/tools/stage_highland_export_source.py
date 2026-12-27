#!/usr/bin/env python3
"""Package exact already-staged original source bytes for optional native PCK.
No network. No source remapping/resampling. Existing imported GLB scenes remain
unchanged; raw aliases only permit exact provider/decoded provenance checks.
"""
import argparse, hashlib, json
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);a=p.parse_args();root=a.project/'assets'
def sha(data):return hashlib.sha256(data).hexdigest()
def alias(path,expected):
 raw=path.read_bytes();assert sha(raw)==expected,path
 dst=path.with_name(path.name+'.source.bin');dst.write_bytes(raw);assert sha(dst.read_bytes())==expected,dst
 print('portable verified exact source',str(dst.relative_to(root)),len(raw),expected,flush=True)
scan=root/'highland_source_scans';manifest=scan/'SOURCES.json'
assert sha(manifest.read_bytes())=='827253b500357e48a70ef8c87aaf27b3063c2b5dad2ab4a45586f83cf4e79516'
for row in json.loads(manifest.read_text())['files']:
 if row['role']=='macro_scree':continue
 path=scan/row['file'];assert path.parent==scan and path.stat().st_size==row['bytes'];alias(path,row['sha256'])
for folder,manifest_sha in [('highland_playable_forest','77179d39482b93da7e06dc3e2a26bcdf5eecec99251e175186c22c07fb74d088'),('highland_observed_forest','0137c48560b396f0052e76d3b51cd21042b0c0773c3315aa2ff4d2a15f16d954')]:
 base=root/folder;mp=base/'NATIVE-SOURCES.json'
 if not mp.exists():
  if folder=='highland_playable_forest':raise RuntimeError('qualified source playable tree pack not staged')
  continue
 assert sha(mp.read_bytes())==manifest_sha,mp
 data=json.loads(mp.read_text())
 for row in data['files']:
  path=base/row['path'];assert path.resolve().is_relative_to(base.resolve()) and path.stat().st_size==row['decoded_bytes'];alias(path,row['decoded_sha256'])
