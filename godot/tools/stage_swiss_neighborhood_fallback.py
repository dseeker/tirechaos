#!/usr/bin/env python3
"""Stage two actual 2m national fallback chunks from canonical verified archive."""
from pathlib import Path
import argparse,hashlib,json,zipfile,zlib
ARCHIVE="0a1f98ebecd64607df762fb0d5e6d3ea6640f229a47f53ff86df13d4e33c702f"
MANIFEST="2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3"
PREFIX="godot/assets/elevation/swiss/detail_full/"
KEYS=[(13,9),(14,9)]
def sha(b):return hashlib.sha256(b).hexdigest()
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--archive',type=Path,required=True);ap.add_argument('--out',type=Path,required=True);a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 assert sha(a.archive.read_bytes())==ARCHIVE
 with zipfile.ZipFile(a.archive) as z:
  m=z.read(PREFIX+'manifest.json');assert sha(m)==MANIFEST
  manifest=json.loads(m);rows=[]
  assert manifest['complete'] and manifest['chunk_count']==256
  for k in KEYS:
   row=next(r for r in manifest['chunks'] if tuple(r['key'])==k)
   assert row['location']=='full'
   packed=z.read(PREFIX+row['file']);assert sha(packed)==row['packed_sha256']
   raw=zlib.decompress(packed);assert len(raw)==321*321*2 and sha(raw)==row['raw_sha256']
   (a.out/row['file']).write_bytes(packed);rows.append(row)
 output={'archive_sha256':ARCHIVE,'archive_full_manifest_sha256':MANIFEST,'fallback_rows':rows,'source_native_m':2,'origin':'exact existing canonical complete Swiss source archive, not modified'}
 (a.out/'fallback_manifest.json').write_text(json.dumps(output,indent=2)+'\n')
 print(json.dumps(output,indent=2))
if __name__=='__main__':main()
