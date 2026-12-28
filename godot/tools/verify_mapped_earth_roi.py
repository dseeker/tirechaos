"""Verify exact preserved mapped ROI solver witness rows (no render claim)."""
import argparse,gzip,hashlib,json,pathlib
p=argparse.ArgumentParser();p.add_argument('logs',type=pathlib.Path);a=p.parse_args()
rows={}; witness={}
for run in ('default','positive','negative'):
 lines=gzip.decompress((a.logs/(run+'.txt.gz')).read_bytes()).decode().splitlines()
 rows[run]=[x for x in lines if x.startswith('PHYSICAL ')]
 witness[run]=[x for x in lines if x.startswith('MAPPED WITNESS ')]
 assert len(rows[run])==100 and len(witness[run])==1
 assert any(x.startswith('MAPPED EARTH ROI QA ') and x.endswith('0 failures') for x in lines)
 assert bool([x for x in lines if x.startswith('EARTH ')])==(run=='positive')
assert rows['default']==rows['positive']==rows['negative']
assert witness['default']==witness['positive']==witness['negative']
w=json.loads(witness['positive'][0].removeprefix('MAPPED WITNESS '))
assert w['actual_soil_manifolds']==w['actual_ground_manifolds']==6 and w['peak_actual_slip_mps']>11 and w['peak_actual_speed_mps']<10
h=hashlib.sha256(('\n'.join(rows['default'])+'\n').encode()).hexdigest()
assert h=='eb3064a9941690e27a16cba652180c057fb0bfdfe54697199d004607074f3d1f'
print('100 exact physics rows SHA256',h,'actual mapped witness',w)
