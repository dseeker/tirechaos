#!/usr/bin/env python3
"""Select genuine, readable physical shock windows only; scout is not pixels."""
import argparse,hashlib,json,math,pathlib
p=argparse.ArgumentParser();p.add_argument('scout',type=pathlib.Path);a=p.parse_args();d=a.scout
q=json.loads((d/'scout.json').read_text()); assert q['source_commit']=='440c9b90f74aeed8bd1e540b7c3cb5632999c4ed' and q['headless_route_only'] and not q['public_media_eligible'] and not q['editorial_accepted'] and not q['errors']
assert q['initial']['no_direct_body_mutation'] and q['initial']['power']==9 and q['initial']['aim']==0 and q['initial']['offset']==0 and q['initial']['body_count']==q['initial']['joint_count']==7
raw=d/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256'];trace=[json.loads(line) for line in raw.read_text().splitlines()];assert trace[0]['event']=='session_start' and trace[0]['data']['display_driver']=='headless' and trace[0]['data']['physics_hz']==120
launch=next(x for x in trace if x['event']=='advanced_launch');rig=next(x for x in trace if x['event']=='derby_dummy');result=next(x for x in trace if x['event']=='advanced_result');assert rig['data']['bodies']==rig['data']['joints']==7 and launch['data']['power']==9 and launch['data']['aim']==0
r=q['rows'];camera=['skate','formation-drone','close-follow'].index(q['camera']);assert all(x['source_camera_choice']==camera and x['time_scale']==1 and len(x['bodies'])==7 for x in r)
assert q['actual_result']['spins']>=3 and q['actual_result']['points']==q['actual_result']['spins']*100+(100 if q['actual_result']['success'] and not q['actual_result']['safety_stop'] else 0)
readable=lambda x:x['whole_tire'] and x['tire_static_line_clear'] and .13<=x['tire_height_ratio']<=.80 and x['camera_clearance']>.15
bvis=lambda b:b['full_readable'] and b['static_line_clear']
def dummy_readable(x):
 b={b['id']:b for b in x['bodies']};return x['aperture_side_alignment']>=.48 and bvis(b['Head']) and bvis(b['Torso']) and sum(bvis(y) for k,y in b.items() if k.startswith(('Arm','Leg')))>=2
candidates=[];shocks=[x for x in trace if x['event']=='derby_shock' and x['data']['normal_speed']>2]
for e in shocks:
 near=min(range(len(r)),key=lambda i:abs(r[i]['physics_tick']-e['physics_tick']));lo=near-45;hi=lo+150
 if lo<0 or hi>len(r):continue
 w=r[lo:hi];b=near-lo
 if any(w[i+1]['physics_tick']-w[i]['physics_tick']!=4 for i in range(149)):continue
 if not all(not y['frozen'] and math.dist(y['pose'][0],x['tire_pose'][0])<3 for x in w for y in x['bodies']):continue
 pre={y['id']:y['relative_to_tire'] for y in w[b-6]['bodies']};articulation=max(math.dist(y['relative_to_tire'],pre[y['id']]) for x in w[b:b+36] for y in x['bodies'] if y['id'].startswith(('Arm','Leg')))
 a0=sum(readable(x) and dummy_readable(x) for x in w[:b]);a1=sum(readable(x) and dummy_readable(x) for x in w[b-5:b+36]);a2=sum(readable(x) and dummy_readable(x) for x in w[b+36:]);whole=sum(readable(x) for x in w);speed=max(math.sqrt(sum(v*v for v in x['velocity'])) for x in w)
 if whole>=113 and a0>=10 and a1>=12 and a2>=10 and articulation>=.05 and speed>=5 and w[-1]['distance_m']-w[0]['distance_m']>=10:
  candidates.append({'event_seq':e['seq'],'event_physics_tick':e['physics_tick'],'event_normal_speed':e['data']['normal_speed'],'first_physics_tick':w[0]['physics_tick'],'last_physics_tick':w[-1]['physics_tick'],'window_frames':150,'whole_clear_frames':whole,'readable_dummy_before':a0,'readable_dummy_impact':a1,'readable_dummy_after':a2,'peak_limb_relative_displacement_m':articulation,'max_speed_mps':speed,'post_motion_m':w[-1]['distance_m']-w[0]['distance_m']})
report={'source_commit':q['source_commit'],'camera':q['camera'],'actual_scanned_rows':len(r),'actual_shocks':len(shocks),'candidate_windows':candidates,'headless_physical_geometry_only':True,'technical_native':False,'editorial_accepted':False,'actual_result':q['actual_result']};(d/'independent-scout-result.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));raise SystemExit(0 if candidates else 3)
