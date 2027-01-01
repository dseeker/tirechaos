#!/usr/bin/env python3
"""Actual extended ordinary career, true source-supported grade response,
matched native camera source evidence. Original first-run verifier separate;
never modifies source, game, save, trace, or frame. No editorial pass."""
import argparse,hashlib,json,math,pathlib,sys
ARMS=('positive','negative')
HEADINGS=(0,-25,25)
CONTACT={'career_light_carton_impact','career_moving_prop_impact','career_finite_prop_impact','wildlife_momentum','scenery_contact','terrain_deflection','irish_yielding_prop_impact'}
VIEWS=('00-actual-ready','01-launch-center','02-launch-left','03-launch-right','04-approach-west-crest','05-approach-east-hollow','06-central-field','07-overview')
def read(p):return json.loads(p.read_text())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def line(p,tag):return json.loads(next(l.split(' ',1)[1]for l in p.read_text().splitlines()if l.startswith(tag+' ')))
def verify_trace(p):
 t=[json.loads(l)for l in p.read_text().splitlines()]
 assert t[0]['event']=='session_start' and t[-1]['event']=='session_end'
 assert all(b['seq']==a['seq']+1 and a['physics_tick']<=b['physics_tick'] for a,b in zip(t,t[1:]))
 assert t[0]['data']['physics_hz']==120 and t[0]['data']['sample_stride']==12
 return t
def extended(root,source):
 rs=[]
 for arm in ARMS:
  for heading in HEADINGS:
   p=root/'extended'/arm/f'h{heading}';x=line(p/'run.log','IRISH_EARLY_ENERGY_EXTENDED_ROUTE');t=verify_trace(p/'trace.jsonl')
   assert (p/'exit').read_text().strip()=='0' and x['failures']==0 and x['source_sha']==source and x['arm']==arm and x['heading']==heading and x['early_active'] and x['energy_active']==(arm=='positive') and x['broad_active'] and not x['near_active'] and x['physics_hz']==120 and x['save_before']=='absent'
   launch=[r for r in t if r['event']=='launch'];assert len(launch)==1 and launch[0]['data']['speed']==12 and math.isclose(math.degrees(launch[0]['data']['aim']),heading,abs_tol=.01)
   tick=launch[0]['physics_tick'];obs={r['step']:r for r in x['observations']};assert obs[0]['position']==x['start_position'];by_tick={r['absolute_physics_tick']:r for r in x['observations']};assert len(by_tick)==len(obs)
   joined=[]
   for ev in t:
    if ev['event']!='sample' or ev['physics_tick']<=tick:continue
    absolute=ev['physics_tick'];assert absolute in by_tick,f'missing exact absolute tick {arm} {heading} {absolute}'
    row=by_tick[absolute];assert row['position']==ev['data']['position'] and row['velocity']==ev['data']['velocity'],f'nonidentical actual state at absolute tick {arm} {heading} {absolute}'
    joined.append(dict(row,actual_trace_score=ev['data']['score']))
   match=len(joined);assert match>=50 and all(math.isfinite(a) for r in obs.values()for a in r['position']+r['velocity'])
   hits=[r for r in t if r['event']=='career_hit'];assert len({r['data']['target'] for r in hits})==len(hits) and {r['data']['target'] for r in hits}==set(x['ledger'])
   for ev in hits:
    h=ev['data'];assert h['evidence_type']=='solver_manifold' and h['evidence_ns']>0 and h['speed_mps']>=1.2
    assert any(q['event'] in CONTACT and abs(q['physics_tick']-ev['physics_tick'])<=1 and q['data'].get('target')==h['target'] and q['data'].get('evidence_type',q['data'].get('contact_evidence'))=='solver_manifold' and q['data'].get('direct') is True for q in t)
   terminal=[r for r in t if r['event']=='run_complete'];award=[]
   if x['state']=='RUNNING':
    assert not terminal and x['save_after']=='absent' and not (p/'actual-career-save.cfg').exists()
   else:
    assert len(terminal)==1
    end=terminal[0];motion=end['data']['final_motion']
    # Preserve real completion semantics. Never treat reaching x160 or score as completion.
    assert end['data']['reason']=='RUN COMPLETE' and motion['supported'] is True and not motion['outside_map'] and motion['rest_seconds']>=2 and motion['rest_drift_m']<=.05 and motion['linear_mps']<=.1
    group={r['event']:r for r in t if r['physics_tick']==end['physics_tick'] and r['event'] in ('mission_result','career_attempt_result','career_auto_countdown')}
    assert set(group)=={'mission_result','career_attempt_result','career_auto_countdown'}
    result=group['career_attempt_result']['data'];mission=group['mission_result']['data'];countdown=group['career_auto_countdown']['data']
    assert result['recorded'] is True and result['hits']==len(hits) and mission['target_hits']==len(hits) and result['score']==x['score']==end['data']['stage_score']==countdown['score'] and countdown['duration_real_s']==3.
    assert result['attempt']['tire_id']=='child_bike' and result['attempt']['mode']==0 and result['attempt']['serial']==1
    assert x['save_after']!='absent' and (p/'actual-career-save.cfg').is_file() and sha(p/'actual-career-save.cfg')==x['save_after']
    award=[result['stars'],result['tires'],result['liveries']]
    if result['tires'] or result['liveries']:assert result['passed'] and result['hits']>=result['hit_goal']
   rows=list(obs.values());physical=[r for r in joined if r['supported'] and r['physical_ground_y'] is not None and r['physical_grade_along_travel'] is not None]
   assert physical and all(abs(r['physical_ground_y']-r['profile_ground_y'])<.03 for r in physical)
   supported_changed=[r for r in physical if abs(r['source_delta'])>.1 and 44<r['position'][0]<160]
   uphill=[];downhill=[]
   for a,b in zip(joined,joined[1:]):
    if a not in supported_changed or b not in supported_changed or a['actual_trace_score']!=b['actual_trace_score'] or b['absolute_physics_tick']-a['absolute_physics_tick']>30:continue
    grade=(a['physical_grade_along_travel']+b['physical_grade_along_travel'])*.5
    ds=b['horizontal_mps']-a['horizontal_mps']
    if grade>.02 and ds<-.02:uphill.append([a['solver_s'],b['solver_s'],a['horizontal_mps'],b['horizontal_mps'],grade])
    if grade<-.02 and ds>.02:downhill.append([a['solver_s'],b['solver_s'],a['horizontal_mps'],b['horizontal_mps'],grade])
   rs.append({'arm':arm,'heading':heading,'duration':rows[-1]['solver_s'],'max_x':max(r['position'][0]for r in rows),'x160_reached':x['x160_reached'],'actual_path_m':rows[-1]['path_m'],'direct_solver_hits':len(hits),'score':x['score'],'terminal':x['state'],'actual_awards':award,'trace_sample_matches':match,'source_supported':len(supported_changed),'energy_supported':sum(abs(r['energy_delta'])>.05 for r in supported_changed),'uphill_decel':len(uphill),'downhill_accel':len(downhill),'example_uphill':uphill[:4],'example_downhill':downhill[:4],'trace_sha256':sha(p/'trace.jsonl')})
 return rs
def native(root,source):
 data={}
 for arm in ARMS:
  p=root/'native'/arm;x=read(p/'views.json');assert (p/'exit').read_text().strip()=='0' and x['source_sha']==source and x['arm']==arm and x['early_active'] and x['energy_active']==(arm=='positive') and x['broad_active'] and not x['near_active'] and x['renderer']=='forward_plus' and x['display_driver']!='headless'
  assert x['score']==x['hits']==0 and x['initial_tire']==x['final_tire'] and x['save_absent']
  vs={r['name']:r for r in x['views']};assert tuple(vs)==VIEWS
  for name,r in vs.items():
   f=p/r['path'];assert sha(f)==r['sha256'] and f.read_bytes()[:8]==b'\x89PNG\r\n\x1a\n' and r['width']==1280 and r['height']==720 and r['state']=='READY' and r['score']==r['hits']==0 and r['inspection_only']==(name!='00-actual-ready')
   if name!='00-actual-ready':assert r['ground_clearance']>=1.5
  rays=x['physical_source_rays'];assert len(rays)==6 and all(abs(r['physical_ground']-r['expected'])<.003 for r in rays)
  if arm=='positive':assert abs(rays[0]['source_delta'])>1 and abs(rays[1]['source_delta'])>.3 and rays[2]['source_delta']==0 and all(r['source_delta']==0 for r in rays[4:])
  else:assert all(r['source_delta']==0 for r in rays)
  data[arm]=(x,vs)
 p,n=data['positive'],data['negative']
 for name in VIEWS:
  vp,vn=p[1][name],n[1][name];assert all(vp[k]==vn[k]for k in ('camera_position','camera_basis','target','fov')),f'actual camera mismatch {name}'
 return {'actual_native_frames':16,'matched_poses':8,'actual_source_rays':12,'changed_frame_hashes':sum(p[1][k]['sha256']!=n[1][k]['sha256']for k in VIEWS),'positive_rays':p[0]['physical_source_rays'],'negative_rays':n[0]['physical_source_rays']}
def main():
 ap=argparse.ArgumentParser();ap.add_argument('root',type=pathlib.Path);ap.add_argument('--source-sha',required=True);ap.add_argument('--output',type=pathlib.Path);a=ap.parse_args();g={};r={};err=[]
 def run(key,fn):
  try:r[key]=fn();g[key]=True
  except Exception as e:g[key]=False;err.append(f'{key}: {type(e).__name__}: {e}')
 run('actual_extended_terminal_trace_and_source_support',lambda:extended(a.root,a.source_sha))
 if g['actual_extended_terminal_trace_and_source_support']:
  pos=[v for v in r['actual_extended_terminal_trace_and_source_support']if v['arm']=='positive']
  g['actual_early_district_motion_variety']=sum(v['source_supported']>=10 for v in pos)>=2 and any(v['uphill_decel']>0 for v in pos) and any(v['downhill_accel']>0 for v in pos)
  g['actual_career_reaches_next_field']=any(v['x160_reached'] for v in pos)
  g['actual_energy_source_supported']=any(v['energy_supported']>=10 for v in pos)
  p0=next(v for v in pos if v['heading']==0);n0=next(v for v in r['actual_extended_terminal_trace_and_source_support'] if v['arm']=='negative' and v['heading']==0)
  g['actual_default_not_shorter_than_v2']=p0['x160_reached'] or (p0['max_x']>=n0['max_x'] and p0['actual_path_m']>=n0['actual_path_m'] and p0['duration']>=n0['duration'])
 # Native editorial proof belongs to the separate integrated visual source; no claim here.
 d={'strict_pass':all(g.values()),'gates':g,'results':r,'errors':err,'editorial_pass':False,'native_inspection':'not run in this isolated route proof','original_first_run_gate':'separate unchanged strict seven-heading verifier','independent_other_release_gates_unwaived':True}
 raw=json.dumps(d,indent=2,allow_nan=False);print(raw)
 if a.output:a.output.write_text(raw+'\n')
 return 0 if d['strict_pass'] else 1
if __name__=='__main__':sys.exit(main())
