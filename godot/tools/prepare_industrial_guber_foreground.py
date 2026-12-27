#!/usr/bin/env python3
"""Download exact original CC0 maps from pinned provider metadata, no recolor."""
import argparse, concurrent.futures, hashlib, json, pathlib, urllib.request, time
p=argparse.ArgumentParser();p.add_argument('--manifest',type=pathlib.Path,required=True);p.add_argument('--out',type=pathlib.Path,required=True);a=p.parse_args()
raw=a.manifest.read_bytes();assert hashlib.sha256(raw).hexdigest()=="a77d215d41298bd89aead1d5302595a5f5b306a246a5eb8210626a2f68e45bf9"
meta=json.loads(raw);a.out.mkdir(parents=True,exist_ok=True)
def get(row):
 dest=a.out/row['file']
 for attempt in range(3):
  try:
   data=urllib.request.urlopen(row['url'],timeout=90).read()
   assert len(data)==row['bytes'] and hashlib.md5(data).hexdigest()==row['provider_md5'] and hashlib.sha256(data).hexdigest()==row['sha256']
   dest.write_bytes(data);return row['file']
  except Exception:
   if attempt==2:raise
   time.sleep(2**attempt)
with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
 for name in pool.map(get,meta['assets']):print('verified original',name,flush=True)
(a.out/a.manifest.name).write_bytes(raw)
