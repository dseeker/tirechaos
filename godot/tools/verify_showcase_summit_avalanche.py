#!/usr/bin/env python3
"""Independent raw route or actual native still sequence gate; not editorial acceptance."""
import argparse,hashlib,json,pathlib,math
from PIL import Image
p=argparse.ArgumentParser()
p.add_argument('take',type=pathlib.Path);p.add_argument('--route-only',action='store_true');p.add_argument('--source',required=True)
a=p.parse_args();d=a.take
q=json.loads((d/('route-proof.json' if a.route_only else 'capture.json')).read_text())
assert q['source_commit']==a.source and q['availability']=='unpublished_candidate' and not q['public_media_eligible'] and not q['editorial_accepted']
assert q['staged'] is False and q['actual_source_launch']['no_direct_body_mutation'] is True and q['actual_source_launch']['source_tire_count']==100
assert q['actual_source_launch']['source_pattern']==1 and q['actual_source_launch']['layout_count']==75 and q['actual_source_launch']['start_x']==-850
assert q['camera_type']=='formation-drone' and q['scene']=='res://scenes/avalanche.tscn' and q['seed']==37419
assert q['flags'] and '--avalanche-summit-run' in q['flags'] and '--dev-all-tires' in q['flags']
assert q['diagnostics']['headless_route_only']==a.route_only and not q['diagnostics']['errors']
r=q['frames'];assert len(r)==150 and all(x['index']==i for i,x in enumerate(r))
lo,hi=r[0]['physics_tick'],r[-1]['physics_tick']
raw=d/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256']
t=[json.loads(line) for line in raw.read_text().splitlines()]
assert len(t)>2 and t[0]['event']=='session_start' and t[0]['data']['physics_hz']==120
assert all(x['seq']==i+1 for i,x in enumerate(t))
assert len([x for x in t if x['event']=='camera_manual' and x['data'].get('view')==1])==1
direct=[x for x in t if x['event']=='target_hit' and x['data'].get('direct') and lo<=x['physics_tick']<=hi]
des=[x for x in t if x['event'] in ['crate_fractured','barrel_burst'] and lo<=x['physics_tick']<=hi]
e=q['event'];hit=next(x for x in direct if x['seq']==e['seq'] and x['physics_tick']==e['physics_tick'] and x['event']==e['name'])
other=e['actual_destruction'];assert other in des and hit['data']['target']==other['data']['target'] and hit['data']['speed']>=20 and abs(hit['physics_tick']-other['physics_tick'])<=2
assert all(x['observation']['source_camera']=='FORMATION DRONE' and x['observation']['manual_view']==1 and x['observation']['formation_active'] and not x['observation']['replaying'] and x['observation']['camera_ground_clearance']>0 and x['time_scale']==1.0 and x['observation']['released']==100 for x in r)
assert all(all(math.isfinite(v) for row in x['camera_pose'] for v in row) for x in r)
multi=sum(len(x['observation']['visible_moving_tires'])>=2 for x in r);three=sum(len(x['observation']['visible_moving_tires'])>=3 for x in r)
fast=sum(x['observation']['subject_speed_mps']>=25 for x in r)
peak=max(y['speed_mps'] for x in r for y in x['observation']['visible_moving_tires'])
frag=sum(bool(x['observation']['fragments_in_frustum']) for x in r)
assert multi>=60 and three>=30 and fast>=15 and peak>=27.78 and frag>=8
assert q['metrics']['actual_terrain_drop_m']>420
if not a.route_only:
    assert q['technical_gate_passed'] is True and q['renderer']=='forward_plus' and q['driver']=='vulkan'
    assert t[0]['data']['renderer']=='forward_plus' and t[0]['data']['display_driver']!='headless'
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
output={'technical_pass':True,'native_rendered':not a.route_only,'editorial_accepted':False,'multi_tire_frames':multi,'three_tire_frames':three,'peak_visible_speed_mps':peak,'fast_subject_frames':fast,'projected_moving_fragment_frames':frag,'event':hit,'actual_destruction':other}
(d/'independent-verification.json').write_text(json.dumps(output,indent=2)+'\n')
print(json.dumps(output,indent=2))
