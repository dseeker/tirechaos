#!/usr/bin/env python3
"""Independent actual natural bowling source strike and raw render gate."""
import argparse,hashlib,json,pathlib
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('take',type=pathlib.Path);p.add_argument('--route-only',action='store_true');p.add_argument('--source',required=True)
a=p.parse_args();d=a.take;q=json.loads((d/('route-proof.json' if a.route_only else 'capture.json')).read_text())
assert q['source_commit']==a.source and q['availability']=='unpublished_candidate' and not q['public_media_eligible'] and not q['editorial_accepted']
assert not q['staged'] and q['actual_source_launch']['no_direct_body_mutation'] and q['actual_source_launch']['actual_power']==12 and q['actual_source_launch']['actual_aim']==0 and q['actual_source_launch']['actual_offset']==0 and q['actual_source_launch']['actual_source_rack_count']==10
assert q['camera_type'] in ('skate','formation-drone','close-follow') and q['diagnostics']['headless_route_only']==a.route_only and not q['diagnostics']['errors']
view=('skate','formation-drone','close-follow').index(q['camera_type'])
r=q['frames'];assert len(r)==150 and all(x['index']==i for i,x in enumerate(r))
lo,hi=r[0]['physics_tick'],r[-1]['physics_tick']
raw=d/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256']
t=[json.loads(line) for line in raw.read_text().splitlines()];assert t[0]['event']=='session_start' and t[0]['data']['physics_hz']==120
e=q['event'];hit=next(x for x in t if x['seq']==e['seq'] and x['physics_tick']==e['physics_tick'] and x['event']==e['name'])
assert lo<=hit['physics_tick']<=hi and hit['event']=='rigid_contact'
assert (hit['data']['body'].startswith('Tire_') and hit['data']['other'].startswith('Pin_')) or (hit['data']['other'].startswith('Tire_') and hit['data']['body'].startswith('Pin_'))
assert any(lo<=x['physics_tick']<=hi and x['actual_source']=='RigidBody3D.body_entered' for x in q['actual_direct_body_entered'])
result=next(x for x in t if x['event']=='bowling_result');assert result['data']['strike'] and result['data']['pins']==10
assert len([x for x in t if x['event']=='pin_down'])==10
obs=[x['observation'] for x in r];assert all(x['source_camera_choice']==view for x in obs) and all(x['time_scale']==1 for x in r)
assert sum(sum(p['height_px']>=12 for p in x['actual_pins'])>=6 for x in obs)>=30
assert sum(sum(p['height_px']>=12 for p in x['actual_pins'])>=3 and x['full_tire'] and x['tire_position'][0]<6 for x in obs)>=3
assert sum(sum(p['projected_moving'] for p in x['actual_pins'])>=3 for x in obs)>=12
assert sum(sum(p['projected_moving'] for p in x['actual_pins'])>=5 for x in obs)>=5
assert len({p['id'] for x in obs for p in x['actual_pins'] if p['projected_moving']})>=7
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
    assert not q['technical_gate_passed'] and t[0]['data']['display_driver']=='headless'
o={'technical_pass':True,'native_rendered':not a.route_only,'editorial_accepted':False,'actual_source_contact':hit,'actual_source_strike':result,'metrics':q['metrics']}
(d/'independent-verification.json').write_text(json.dumps(o,indent=2)+'\n');print(json.dumps(o,indent=2))
