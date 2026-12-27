import json,sys,pathlib,math,re
kind,root=sys.argv[1:]; root=pathlib.Path(root)
name='contact' if kind=='close' else 'cruise'
a,b=[json.loads((root/x/(name+'.json')).read_text()) for x in ('baseline','candidate')]
def vec(s):return [float(x) for x in re.findall(r'[-+]?[0-9.]+(?:e[-+]?\d+)?',s,re.I)]
def material(x,y):
 for k in ('mass','inertia','collision_size'): assert x[k]==y[k],k
 assert len(x['meshes'])==len(y['meshes'])==7
 for m,n in zip(x['meshes'],y['meshes']):
  assert m['position']==n['position'] and max(abs(i-j) for i,j in zip(vec(m['size']),vec(n['size'])))<1e-5
  assert m['kind']=='BoxMesh' and not m['shader']
  assert n['kind']=='ArrayMesh' and n['shader'] and n['maps']==[True]*4
if kind=='close':
 material(a['before'],b['before'])
 assert a['body_position']==b['body_position']
 assert a['impact']['target']==b['impact']['target']
 assert a['impact']['impact_impulse_ns']==b['impact']['impact_impulse_ns']>0
 assert a['score']==b['score']
 for k in ('fragment_mass_kg','fragment_momentum_error_ns','fragment_release_energy_j','body_post_energy_j','tire_spin_before','tire_spin'): assert a['impact'][k]==b['impact'][k],k
else:
 assert len(a['rows'])==len(b['rows'])==120 and a['rows']==b['rows']
 for k in a['targets']:
  x,y=a['targets'][k],b['targets'][k]
  assert x['body_position']==y['body_position'] and x['projected']==y['projected']
  material(x['material'],y['material'])
(root/'physical-parity.json').write_text(json.dumps({'actual_same_physics':True,'baseline':a,'candidate':b},indent=2))
print('PASS exact actual physical/pose parity; four candidate source textures in all seven visuals')
