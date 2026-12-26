#!/usr/bin/env python3
"""Verify the earlier archived actual satellite source, recreate exact binary RGBA data."""
import argparse,pathlib,tempfile,tarfile,hashlib,json,shutil,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/elevation/everest/sentinel'
m=json.loads((OUT/'everest-sentinel-art.json').read_text())
p=argparse.ArgumentParser(description=__doc__);p.add_argument('archive',type=pathlib.Path);p.add_argument('--exterior-archive',type=pathlib.Path);a=p.parse_args()
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(a.archive)==m['source_archive_sha256'],'source archive SHA mismatch'
with tempfile.TemporaryDirectory(prefix='everest-sentinel-') as d:
 d=pathlib.Path(d);raw=d/'raw';raw.mkdir();target=d/'output';target.mkdir()
 with tarfile.open(a.archive) as source:
  for member in source.getmembers():
   if not member.isfile():continue
   name=pathlib.PurePosixPath(member.name).name
   with source.extractfile(member) as f,(raw/name).open('wb') as out:shutil.copyfileobj(f,out)
 subprocess.run([sys.executable,str(ROOT/'tools/prepare_everest_sentinel_art.py'),str(raw),str(target)],check=True)
 for name,entry in m['encoded_rgba8'].items():assert sha(target/entry['file'])==entry['encoded_sha256'],name
 for name,expected in m['output_sha256'].items():assert sha(target/name)==expected,name
 for name,entry in m['encoded_rgba8'].items():shutil.copyfile(target/entry['file'],OUT/entry['file'])
if a.exterior_archive:
 ex=json.loads((OUT/'everest-exterior.json').read_text())
 assert sha(a.exterior_archive)=='06ba4304858292f7383d545ede435103a24b4d05b2a5e62e7758353a5fe10fcd'
 with tempfile.TemporaryDirectory(prefix='everest-exterior-') as d:
  d=pathlib.Path(d);raw=d/'raw';raw.mkdir();target=d/'output';target.mkdir()
  with tarfile.open(a.exterior_archive) as source:
   for member in source.getmembers():
    if not member.isfile():continue
    name=pathlib.PurePosixPath(member.name).name
    with source.extractfile(member) as f,(raw/name).open('wb') as out:shutil.copyfileobj(f,out)
  for row in ex['sources']:assert sha(raw/row['crop_file'])==row['crop_sha256']
  subprocess.run([sys.executable,str(ROOT/'tools/prepare_everest_exterior.py'),str(raw),str(target)],check=True)
  assert sha(target/'everest-exterior-60m.bin')==ex['compressed_sha256']
  shutil.copyfile(target/'everest-exterior-60m.bin',OUT/'everest-exterior-60m.bin')
print('PASS exact registered Sentinel source files staged')
