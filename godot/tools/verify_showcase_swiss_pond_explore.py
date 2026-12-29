#!/usr/bin/env python3
"""Independent real legal exploration placement, physical pond traverse and source native frames."""
import argparse,hashlib,json,pathlib
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('take',type=pathlib.Path);p.add_argument('--route-only',action='store_true');p.add_argument('--source',required=True)
a=p.parse_args();d=a.take;q=json.loads((d/('route-proof.json' if a.route_only else 'capture.json')).read_text())
assert q['source_commit']==a.source and q['availability']=='unpublished_candidate' and not q['public_media_eligible'] and not q['editorial_accepted']
assert not q['staged'] and q['actual_source_launch']['no_direct_body_mutation'] and q['actual_source_launch']['actual_public_explore_placement']
assert q['actual_source_pond']['id']==0 and q['actual_source_pond']['normal_y']>=.7431448
assert q['camera_type'] in ('skate','formation-drone') and q['diagnostics']['headless_route_only']==a.route_only and not q['diagnostics']['errors']
view=3 if q['camera_type']=='skate' else 1;name='SKATE CAM' if view==3 else 'FORMATION DRONE'
r=q['frames'];assert len(r)==150 and all(x['index']==i for i,x in enumerate(r));lo,hi=r[0]['physics_tick'],r[-1]['physics_tick']
raw=d/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256']
t=[json.loads(line) for line in raw.read_text().splitlines()];assert t[0]['event']=='session_start' and t[0]['data']['physics_hz']==120
place=next(x for x in t if x['event']=='exploration_placement');launch=next(x for x in t if x['event']=='launch')
assert place['physics_tick']<launch['physics_tick']<lo and not place['data']['career_recorded']
e=q['event'];entry=next(x for x in t if x['seq']==e['seq'] and x['physics_tick']==e['physics_tick'] and x['event']==e['name'])
exit=e['actual_exit'];assert exit in t and entry['event']=='water_entry' and exit['event']=='water_exit' and entry['data']['pond']==exit['data']['pond']==0 and lo<=entry['physics_tick']<exit['physics_tick']<=hi and entry['data']['speed_mps']>=5.5
obs=[x['observation'] for x in r]
assert sum(x['active_water_site']==0 for x in obs)>=5
dry=[x for i,x in enumerate(obs) if r[i]['physics_tick']>=exit['physics_tick'] and x['active_water_site']<0 and x['water_site_at_tire']!=0]
assert len([x for x in dry if x['speed_mps']>2])>=8 and obs[-1]['actual_path_m']-dry[0]['actual_path_m']>3
assert sum(x['manual_view']==view and x['source_camera']==name and x['camera_ground_clearance_m']>.3 and r[i]['time_scale']==1 for i,x in enumerate(obs))>=145
assert sum(x['full'] and x['line_clear'] for x in obs)>=113 and sum(.09<=x['height_ratio']<=.85 for x in obs)>=90 and sum(x['pond_projected_water_surface_points']>=3 for x in obs)>=20
if not a.route_only:
    assert q['technical_gate_passed'] is True and q['renderer']=='forward_plus' and q['driver']=='vulkan'
    assert t[0]['data']['renderer']=='forward_plus' and t[0]['data']['display_driver']!='headless'
    assert sum(any(s['enabled'] and s['actual_water_entry_record'] and s['visible_drops']+s['visible_mist']+s['visible_entry_sheet']>0 for s in x['actual_source_splash']) for x in obs)>=5
    assert sum(x['actual_source_ripple_count']>0 and x['actual_water_shader']=='res://shaders/lake.gdshader' for x in obs)>=10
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
o={'technical_pass':True,'native_rendered':not a.route_only,'editorial_accepted':False,'actual_public_explore_placement':place,'actual_water_entry':entry,'actual_water_exit':exit,'metrics':q['metrics']}
(d/'independent-verification.json').write_text(json.dumps(o,indent=2)+'\n');print(json.dumps(o,indent=2))
