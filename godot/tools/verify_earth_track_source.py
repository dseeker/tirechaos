"""Verify actual named Irish source class scope and exact authored solver A/B rows."""
import argparse, gzip, hashlib, json, pathlib, zlib
from collections import Counter

p=argparse.ArgumentParser();p.add_argument('logs',type=pathlib.Path);args=p.parse_args()
root=pathlib.Path(__file__).resolve().parents[1]
source=root/'assets/elevation/irish_mapped'
manifest=json.loads((source/'manifest.json').read_text())
raw=(source/'classes.bin').read_bytes(); meta=manifest['files']['classes.bin']
sha=lambda b:hashlib.sha256(b).hexdigest()
assert sha(raw)==meta['sha256']
classes=zlib.decompress(raw);assert len(classes)==2250000 and sha(classes)==meta['raw_sha256']
counts=Counter(classes);old=[12,13,14,15,16,20,21,22];allowed=[20,21]
assert sum(counts.values())==2250000 and all(counts[i]>0 for i in old)
print('RAW SOURCE',meta['raw_sha256'])
print('old DIRT class counts',[(i,manifest['classes'][i-1],counts[i]) for i in old])
print('eligible source cells',sum(counts[i] for i in allowed),'old DIRT source cells',sum(counts[i] for i in old))
rows={}
for run in ('default','positive','negative'):
 lines=gzip.decompress((args.logs/(run+'.txt.gz')).read_bytes()).decode().splitlines();rows[run]=[x for x in lines if x.startswith('PHYSICAL ')]
 assert any(x.startswith('EARTH CONTACT QA ') and x.endswith('0 failures') for x in lines)
 assert len(rows[run])==108
 assert bool([x for x in lines if x.startswith('EARTH ') and not x.startswith('EARTH CONTACT QA ')])==(run=='positive')
assert rows['default']==rows['positive']==rows['negative']
print('exact physical rows',len(rows['default']),'SHA256',sha(('\n'.join(rows['default'])+'\n').encode()))
