#!/usr/bin/env python3
"""Independent exact two-stone physical contact and readable window selector."""
import argparse,hashlib,json,math,pathlib
p=argparse.ArgumentParser();p.add_argument('scout',type=pathlib.Path);a=p.parse_args();d=a.scout
q=json.loads((d/'scout.json').read_text());assert q['source_commit']=='5d2bd918f4270afb64f2c724adaf7b6d992b057f' and q['headless_route_only'] and not q['public_media_eligible'] and not q['editorial_accepted'] and not q['errors']
i=q['initial'];assert i['no_direct_body_mutation'] and i['actual_first_power']==6.5 and i['actual_second_power']==8 and i['aim']==i['offset']==0 and i['actual_stones']==2
raw=d/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256'];trace=[json.loads(line) for line in raw.read_text().splitlines()];assert trace[0]['event']=='session_start' and trace[0]['data']['display_driver']=='headless' and trace[0]['data']['physics_hz']==120
launches=[x for x in trace if x['event']=='launch'];results=[x for x in trace if x['event']=='curling_result'];assert len(launches)==len(results)==2 and launches[0]['data']['player']==0 and launches[0]['data']['power']==6.5 and launches[1]['data']['player']==1 and launches[1]['data']['power']==8
assert launches[0]['physics_tick']<results[0]['physics_tick']<launches[1]['physics_tick']<results[1]['physics_tick']
assert q['actual_first_result']['in_play'] and q['actual_second_result']['stones']==2
first=q['actual_second_result']['positions'][0];assert first['owner']==0 and math.dist(first['position'],i['first_end'])>.25
# Independent score readback using actual source scoring rings, not score/UI writes.
# Exact ring thresholds and scores are source constants in tire_trials.gd.
rings=[(.43,100),(.95,50),(1.65,20),(2.4,10)];points=[0,0]
for x in q['actual_second_result']['positions']:
 if x['in_play']:
  dist=math.hypot(x['position'][0]-8,x['position'][2]);points[x['owner']]+=next((score for radius,score in rings if dist<=radius),0)
assert points==q['actual_second_result']['scores']
r=q['rows'];arm=q['review_arm'];assert arm in ('stock','positive','negative') and q['actual_contact_side_requested']==(arm=='positive');camera=3 if arm=='positive' else 0;assert all(x['source_camera_choice']==camera and x['time_scale']==1 and x['first']['id']=='Tire_01' and x['second']['id']=='Tire_02' for x in r)
actual_hits=[e for e in trace if e['event']=='rigid_contact' and {e['data']['body'],e['data']['other']}=={'Tire_01','Tire_02'} and launches[1]['physics_tick']<e['physics_tick']<results[1]['physics_tick']]
def pair(x):
 return x['camera_height_m']>.12 and all(s['full'] and s['visible'] and not s['frozen'] and s['static_clear_rays']==2 and .065<=s['width_ratio']<=.80 and s['height_ratio']>=.025 for s in (x['first'],x['second']))
def foreground(x):return max(x['first']['width_ratio'],x['second']['width_ratio'])>=.14 and pair(x)
candidates=[]
for e in actual_hits:
 if not any(abs(x['physics_tick']-e['physics_tick'])<=1 and x['actual_source']=='RigidBody3D.body_entered' for x in q['actual_second_body_entered']):continue
 near=min(range(len(r)),key=lambda j:abs(r[j]['physics_tick']-e['physics_tick']))
 # 150 genuine contiguous 30Hz samples, contact 0.8--2 seconds into take.
 for before in (24,30,36,45,54,60):
  lo=near-before;hi=lo+150
  if lo<0 or hi>len(r):continue
  w=r[lo:hi]
  if any(w[j+1]['physics_tick']-w[j]['physics_tick']!=4 for j in range(149)):continue
  pre=sum(pair(x) and x['second']['speed_mps']>1 and x['first_displacement_m']<.10 for x in w[:before]);hit=sum(pair(x) for x in w[before-5:before+12]);post=sum(pair(x) and x['first']['speed_mps']>.2 and x['first_displacement_m']>.10 for x in w[before:]);fg=sum(foreground(x) for x in w[before-12:before+25]);whole=sum(pair(x) for x in w);displacement=max(x['first_displacement_m'] for x in w[before:]);peak=max(x['first']['speed_mps'] for x in w[before:]);contact_gap=min(x['stone_separation_m'] for x in w[before-2:before+4]);
  if pre>=12 and hit>=12 and post>=15 and fg>=12 and whole>=70 and displacement>.25 and peak>.5 and contact_gap<=i['radius']*2+.10:
   candidates.append({'event_seq':e['seq'],'event_physics_tick':e['physics_tick'],'event_relative_speed':e['data']['relative_speed'],'first_physics_tick':w[0]['physics_tick'],'last_physics_tick':w[-1]['physics_tick'],'window_frames':150,'precontact_pair_frames':pre,'impact_pair_frames':hit,'post_displaced_pair_frames':post,'foreground_contact_frames':fg,'whole_readable_pair_frames':whole,'actual_first_displacement_m':displacement,'actual_first_peak_speed_mps':peak,'actual_contact_gap_m':contact_gap})
assert r[-1]['source_state']==2 and all(x['source_state']==1 for x in r[:-1]) # actual natural state transition only
if arm=='positive':
 assert any(x['actual_contact_side_initialized'] and x['actual_contact_pair_latched'] for x in r)
else:
 assert not any(x['actual_contact_side_initialized'] or x['actual_contact_pair_latched'] for x in r)
report={'source_commit':q['source_commit'],'review_arm':arm,'camera':q['camera'],'actual_scanned_rows':len(r),'actual_contacts':len(actual_hits),'candidate_windows':candidates,'headless_physical_geometry_only':True,'technical_native':False,'editorial_accepted':False,'actual_first_result':q['actual_first_result'],'actual_second_result':q['actual_second_result']};(d/'independent-scout-result.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));raise SystemExit(0 if (bool(candidates) if arm=='positive' else not candidates) else 3)
