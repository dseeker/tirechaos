#!/usr/bin/env python3
"""Independent raw source event/geometry/native sequence gate, never editorial acceptance."""
import argparse,hashlib,json,pathlib,math
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('take',type=pathlib.Path);p.add_argument('--route-only',action='store_true');p.add_argument('--source',required=True)
a=p.parse_args();d=a.take;q=json.loads((d/('route-proof.json' if a.route_only else 'capture.json')).read_text())
assert q['source_commit']==a.source and q['availability']=='unpublished_candidate' and not q['public_media_eligible'] and not q['editorial_accepted']
assert q['staged'] and q['initial_pose'][0]==[-150.,3646.,-180.] and q['initial_velocity']==[-35.,-15.,0.]
assert q['camera_type']=='formation-drone' and q['staged_witness']['no_camera_pose_write'] and q['staged_witness']['no_target_write']
assert '--persistent-geographic-wide' not in q['flags'] and '--true-scale-everest' in q['flags']
assert q['diagnostics']['headless_route_only']==a.route_only and not q['diagnostics']['errors']
r=q['frames'];assert len(r)==150 and all(x['index']==i for i,x in enumerate(r))
lo,hi=r[0]['physics_tick'],r[-1]['physics_tick']
raw=d/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256']
t=[json.loads(line) for line in raw.read_text().splitlines()];assert t[0]['event']=='session_start' and t[0]['data']['physics_hz']==120
e=q['event'];w=next(x for x in t if x['seq']==e['seq'] and x['physics_tick']==e['physics_tick'] and x['event']==e['name'])
assert lo<=w['physics_tick']<=hi and math.sqrt(sum(v*v for v in w['data']['velocity']))>=27.78 and w['data']['director']['camera']=='FORMATION DRONE'
obs=[x['observation'] for x in r]
assert all(x['source_camera']=='FORMATION DRONE' and x['manual_view']==1 and x['formation_active'] and x['camera_ground_clearance_m']>.3 for x in obs)
assert all(x['time_scale']==1.0 and all(math.isfinite(v) for row in x['camera_pose'] for v in row) for x in r)
assert sum(x['full'] and x['line_clear'] for x in obs)>=113 and sum(.09<=x['height_ratio']<=.8 for x in obs)>=90 and sum(x['camera_side_dot']<=.65 for x in obs)>=45
assert obs[0]['position'][1]-min(x['position'][1] for x in obs)>40 and sum(x['tire_clearance_m']>5 and x['velocity'][1]<-5 for x in obs)>=34 and max(x['speed_mps'] for x in obs)>=27.78
assert obs[-1]['path_m']-obs[0]['path_m']>100
assert sum(any(h['distance_m']<=100 and h['source_collider'] for h in x['terrain_sensor']) for x in obs)>=30
assert sum(any(h['distance_m']<=100 and h['fixed_source_sun_dot']>=.35 for h in x['terrain_sensor']) for x in obs)>=20
contact=[c for c in q['actual_solver_terrain_contact_ticks'] if lo<=c['physics_tick']<=hi and any(m['impulse_ns']>0 and m['actual_terrain'] for m in c['actual_manifolds'])]
assert contact and any(x['tire_clearance_m']>5 and x['velocity'][1]<-5 and r[i]['physics_tick']<contact[0]['physics_tick'] for i,x in enumerate(obs))
if not a.route_only:
    assert q['technical_gate_passed'] is True and q['renderer']=='forward_plus' and q['driver']=='vulkan'
    assert t[0]['data']['renderer']=='forward_plus' and t[0]['data']['display_driver']!='headless'
    assert q['actual_sun']['lux']>0 and q['actual_sun']['fixed_source_direction_alignment']>.99
    assert all(r[i+1]['physics_tick']-r[i]['physics_tick']==4 for i in range(len(r)-1))
    seen=set()
    for i,x in enumerate(r):
        f=d/f'frame_{i:04d}.png';assert x['path']==f.name and x['draw_calls']>0 and x['primitives']>0
        h=hashlib.sha256(f.read_bytes()).hexdigest();assert h==x['sha256'] and h not in seen;seen.add(h)
        with Image.open(f) as im:assert im.format=='PNG' and im.size==(1280,720);im.verify()
        with Image.open(f) as im:im.load()
    c=q['diagnostics']['actual_capture_clock'];assert c['actual_physics_ticks']==600 and abs(c['actual_unscaled_total']-5)<.002
    assert len(c['frame_rows'])==150 and all(x['accepted'] for x in c['frame_rows'])
else:
    assert q['technical_gate_passed'] is False and t[0]['data']['display_driver']=='headless'
output={'technical_pass':True,'native_rendered':not a.route_only,'editorial_accepted':False,'actual_geometry_and_contact_metrics':q['metrics'],'actual_source_first_terrain_contact':contact[0],'actual_source_motion_event':w}
(d/'independent-verification.json').write_text(json.dumps(output,indent=2)+'\n')
print(json.dumps(output,indent=2))
