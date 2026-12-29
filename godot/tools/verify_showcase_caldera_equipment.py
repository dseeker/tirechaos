#!/usr/bin/env python3
"""Independent real source collision, finite response and raw native evidence."""
import argparse,hashlib,json,pathlib,math
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('take',type=pathlib.Path);p.add_argument('--route-only',action='store_true');p.add_argument('--source',required=True)
a=p.parse_args();d=a.take;q=json.loads((d/('route-proof.json' if a.route_only else 'capture.json')).read_text())
assert q['source_commit']==a.source and q['availability']=='unpublished_candidate' and not q['public_media_eligible'] and not q['editorial_accepted']
assert q['staged'] and q['actual_target']['id']=='B3-EXP-00-02' and q['actual_target']['catalog']=='field_generator'
assert abs(q['actual_target']['source_mass_kg']-105)<.1 and q['staged_witness']['no_camera_pose_write'] and q['staged_witness']['no_target_write']
assert abs(math.sqrt(sum(x*x for x in q['initial_velocity']))-110/3.6)<.001
assert q['camera_type']=='skate' and q['diagnostics']['headless_route_only']==a.route_only and not q['diagnostics']['errors']
r=q['frames'];assert len(r)==150 and all(x['index']==i for i,x in enumerate(r))
lo,hi=r[0]['physics_tick'],r[-1]['physics_tick']
raw=d/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256']
t=[json.loads(line) for line in raw.read_text().splitlines()];assert t[0]['event']=='session_start' and t[0]['data']['physics_hz']==120
e=q['event'];hit=next(x for x in t if x['seq']==e['seq'] and x['physics_tick']==e['physics_tick'] and x['event']==e['name'])
assert hit==next(x for x in t if x['event']=='career_hit') and lo<=hit['physics_tick']<=hi
assert hit['data']['target']=='B3-EXP-00-02' and hit['data']['speed_mps']>=25 and hit['data']['evidence_type']=='approach_momentum'
assert any(x['target']=='B3-EXP-00-02' and x['actual_source']=='RigidBody3D.body_entered' and abs(x['physics_tick']-hit['physics_tick'])<=2 for x in q['actual_direct_body_entered'])
release=next(x for x in t if x['event']=='regional_prop_release' and x['data']['target']=='B3-EXP-00-02')
finite=next(x for x in t if x['event']=='career_finite_prop_impact' and x['data']['target']=='B3-EXP-00-02')
assert abs(release['data']['authored_kg']-105)<.1 and abs(release['data']['released_kg']-105)<.1 and abs(finite['data']['fragment_mass_kg']-105)<.1
assert finite['data']['momentum_error_ns']<.02 and finite['data']['post_translation_j']<=finite['data']['initial_translation_j']+.01
assert int(release['data']['pieces'])==len(q['actual_fragments']) and all(s['resident_below_terrain_frames']==s['unresident_below_terrain_frames']==0 for s in q['actual_fragments'].values())
assert sum(s['max_displacement_m']>=.5 for s in q['actual_fragments'].values())>=3
obs=[x['observation'] for x in r]
assert sum(x['source_camera']=='SKATE CAM' and x['camera_ground_clearance_m']>.3 and r[i]['time_scale']==1.0 for i,x in enumerate(obs))>=145
assert sum(x['full'] and x['line_clear'] for x in obs)>=113 and sum(.09<=x['height_ratio']<=.85 for x in obs)>=90
assert sum(not x['target_broken'] and x['target_height_px']>=12 and x['full'] for x in obs)>=3
assert sum(sum(f['visible_moving'] for f in x['actual_fragments'])>=3 for x in obs)>=8
if not a.route_only:
    assert q['technical_gate_passed'] is True and q['renderer']=='forward_plus' and q['driver']=='vulkan'
    assert t[0]['data']['renderer']=='forward_plus' and t[0]['data']['display_driver']!='headless'
    assert q['actual_sun']['lux']>0 and any(x['actual_source_chip_atlas'] for x in obs)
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
output={'technical_pass':True,'native_rendered':not a.route_only,'editorial_accepted':False,'actual_source_collision':hit,'actual_catalogue_release':release,'actual_finite_mass_response':finite,'explicit_contact_evidence':'Actual named body_entered; source approach momentum and finite response approximation, not measured solver impulse'}
(d/'independent-verification.json').write_text(json.dumps(output,indent=2)+'\n');print(json.dumps(output,indent=2))
