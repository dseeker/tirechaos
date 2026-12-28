import json,pathlib,sys
root=pathlib.Path(sys.argv[1]); kind=sys.argv[2]; target={'monster_truck','mining_truck','ultra_mining_truck'}
def read(arm,n):return json.loads((root/arm/n).read_text())
if kind=='studio':
 a,b=[read(x,'actual-shape-physical.json') for x in ('baseline','candidate')]
 assert len(a)==len(b)==15
 for x,y in zip(a,b):
  assert x['id']==y['id']
  for k in ('physical_spec','inertia'):assert x[k]==y[k],(x['id'],k)
  for k in ('radius','width','bead'):assert abs(x[k]-y[k])<.001,(x['id'],k)
  assert x['inner_vertices']>0 and y['inner_vertices']>0
  changed=x['id'] in target
  assert not x['active'] and not x['texture']
  assert y['active']==changed
  assert (x['vertex_hash']!=y['vertex_hash'])==changed
  assert (x['normal_hash']!=y['normal_hash'])==changed
  assert bool(y['texture'])==changed
 for x in ('baseline','candidate'):
  expected={f'{i+1:02d}-{row["id"]}.png' for i,row in enumerate(a)}
  crowns={f'{i+1:02d}-{row["id"]}.png' for i,row in enumerate(a) if row['id'] in target}
  for directory in ('studio','studio/detail','studio/macro','studio/crown'):
   expected_here=crowns if directory.endswith('/crown') else expected
   images=list((root/x/directory).glob('*.png'))
   assert {p.name for p in images}==expected_here,(x,directory)
   assert all(p.stat().st_size>0 for p in images),(x,directory)

elif kind=='world':
 a,b=[read(x,'fixed-world-scale.json') for x in ('baseline','candidate')]
 assert len(a)==len(b)==8
 for x,y in zip(a,b):
  assert x==y,(x['id'],x,y)
  assert abs(x['eye_height_m']-1.68)<.01 and x['distance_horizontal_m']==7.5
  assert x['camera']==x['actual_camera_after_render']
else:
 a,b=[read(x,'actual-game.json') for x in ('baseline','candidate')]
 assert a['id']==b['id'] and a['id'] in target and len(a['rows'])==len(b['rows'])==80
 assert a['actual_legal_launch'] and b['actual_legal_launch']
 assert a['initial']['vertex_count']>0 and b['initial']['vertex_count']>0 and a['initial']['vertex_hash']!=b['initial']['vertex_hash']
 expected_row={'monster_truck':0,'mining_truck':1,'ultra_mining_truck':2}[a['id']]
 for arm in ('baseline','candidate'):
  expected={a['id']+'-ready.png'}|{a['id']+f'-rolling-{i:02d}.png' for i in (20,45,79)}
  assert {p.name for p in (root/arm).glob('*.png')}==expected
  assert all(p.stat().st_size>0 for p in (root/arm).glob('*.png'))
 for x,y in zip([a['initial']]+a['rows'],[b['initial']]+b['rows']):
  for k in ('position','velocity','spin','mass','inertia','camera','score','state','contact_a','contact_b'):assert x[k]==y[k],(a['id'],k,x[k],y[k])
  assert not x['source_enabled'] and y['source_enabled'] and y['source'].endswith(a['id']+'-residual.png')
  assert x['tread_row']==-1 and y['tread_row']==expected_row,(a['id'],x,y)
  assert x['tread_atlas'].endswith('/career_tread.png') and y['tread_atlas'].endswith('/giant_tread.png'),(a['id'],x,y)
 assert a['actual_distance']==b['actual_distance']>0
(root/'actual-physical-parity.json').write_text(json.dumps({'actual_same_physics':True,'kind':kind},indent=2))
print('PASS exact observed visual routing and preserved actual physics',kind)
