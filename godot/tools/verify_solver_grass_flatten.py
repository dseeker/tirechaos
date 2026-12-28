"""Verify exact matched formal-source physics and actual stamp-to-manifold alignment."""
import argparse,gzip,hashlib,json,math,pathlib
p=argparse.ArgumentParser();p.add_argument('logs',type=pathlib.Path);a=p.parse_args()
all_rows={};roots={};atlases={}
for run in ('default','positive','negative'):
 lines=gzip.decompress((a.logs/(run+'.txt.gz')).read_bytes()).decode().splitlines()
 all_rows[run]=[x for x in lines if x.startswith('PHYSICAL ')]
 roots[run]=[x.split()[2] for x in lines if x.startswith('ROOT SOURCE ')]
 atlases[run]=[x for x in lines if x.startswith('ATLAS ')]
 assert len(all_rows[run])==108 and len(roots[run])==1
 assert any(x.startswith('SOLVER GRASS FLATTEN QA ') and x.endswith('0 failures') for x in lines)
 assert bool(atlases[run])==(run=='positive')
assert all_rows['default']==all_rows['positive']==all_rows['negative']
assert roots['default']==roots['positive']==roots['negative']==['7d0e2b7efa9b58fa694cb9723a8c6e3f4d8fef8e4c455234fd84ae17e2ce0cf7']
h=hashlib.sha256(('\n'.join(all_rows['default'])+'\n').encode()).hexdigest()
assert h=='5c0c43bbe3927bfae1f8282f0ac74f240e4e30f5630ee1e26547c300f20deccb'
physical={int(s.split(' ',2)[1]):json.loads(s.split(' ',2)[2]) for s in all_rows['positive']}
prev=0;count=0;max_j=0.;max_p=0.;max_slip=0.
for row in atlases['positive']:
 _,i,data=row.split(' ',2);i=int(i);atlas=json.loads(data)['atlas'];stamps=atlas['stamps']
 if stamps>prev:
  assert stamps==prev+1
  # Descent callback consumes preceding actual solver state; the QA
  # witness after physics_frame observes the next integration state.
  m=physical[i-1]['manifolds'];last=atlas['last'];assert m and all(x['class']==1 and x['impulse']>0 for x in m)
  j=sum(x['impulse'] for x in m);point=[sum(x['point'][k]*x['impulse'] for x in m)/j for k in range(3)];slip=sum(x['slip']*x['impulse'] for x in m)/j
  max_j=max(max_j,abs(j-last['impulse_ns']));max_p=max(max_p,math.dist(point,last['point']));max_slip=max(max_slip,abs(slip-last['slip_mps']))
  count+=1
 prev=stamps
assert count==44 and max_j<1e-8 and max_p<.00003 and max_slip<1e-8
print('108 exact physics rows SHA256',h,'root-source SHA256',roots['positive'][0]);print('44 real preceding solver stamp matches, max impulse error',max_j,'point m',max_p,'slip',max_slip)
