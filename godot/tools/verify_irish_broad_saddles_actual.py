#!/usr/bin/env python3
"""Independent actual production shape, ordinary opening controller, geographic
Free Exploration and native original frame verification. No source geometry,
trajectory, score, or image modification. A technical pass is not editorial
approval; original strict seven first-run verifier remains separate."""
import argparse,hashlib,json,math,pathlib,sys
ARMS=('positive','negative')
OPENING=(0,-25,25)
ROUTES=range(7)
NATIVE=('00-actual-ready','01-opening-wide','02-west-first-hill','03-east-first-hill','04-central-meadow-hollow','05-lower-west-shoulder','06-lower-east-basin','07-wide-rolling-catchment')

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def load(p):return json.loads(p.read_text())
def line(p,tag):return json.loads(next(l[len(tag)+1:] for l in p.read_text().splitlines() if l.startswith(tag+' ')))
def trace(p):
 t=[json.loads(l)for l in p.read_text().splitlines()]; assert t[0]['event']=='session_start' and t[-1]['event']=='session_end';assert all(b['seq']==a['seq']+1 and a['physics_tick']<=b['physics_tick'] for a,b in zip(t,t[1:]));assert t[0]['data']['physics_hz']==120 and t[0]['data']['sample_stride']==12;return t

def main():
 ap=argparse.ArgumentParser();ap.add_argument('directory',type=pathlib.Path);ap.add_argument('--source-sha',required=True);ap.add_argument('--output',type=pathlib.Path);a=ap.parse_args();d=a.directory;source=a.source_sha;assert len(source)==40
 errors=[];results={};gates={}
 def run(key,f):
  try:results[key]=f();gates[key]=True
  except Exception as e:errors.append(f'{key}: {type(e).__name__}: {e}');gates[key]=False
 def routes():
  results=[]
  for site in ROUTES:
   pair=[]
   for arm in ARMS:
    p=d/'routes'/arm/f'site{site}';x=load(p/'broad-route.json');r=line(p/'replay.log','IRISH_BROAD_ACTUAL_ROUTE_REPLAY');t=trace(p/'trace.jsonl');assert x['source_sha']==r['source_sha']==source and x['site']==r['site']==site and x['arm']==r['arm']==arm and x['broad_active'] is True and x['saddles_active']==(arm=='positive') and x['near_active'] is False
    assert x['checks']==r['route_checks']==13 and x['failures']==r['route_failures']==0 and x['seat_exact'] and x['seat_xz_exact'] and x['save_before']==x['save_after']=='absent' and x['finite'] and x['path_m']>=10 and x['max_excursion_m']>=5
    launch=[q for q in t if q['event']=='launch'];pl=[q for q in t if q['event']=='exploration_placement'];assert len(launch)==len(pl)==1 and launch[0]['data']['speed']==x['legal_power_mps'] in (12,13) and math.isclose(math.degrees(launch[0]['data']['aim']),x['aim_deg'],abs_tol=.01) and launch[0]['data']['career_mode']==3 and pl[0]['data']['career_recorded'] is False and pl[0]['data']['position']==x['placement_position']
    obs={q['step']:q for q in x['observations']};match=0
    for s in t:
     if s['event']!='sample' or s['physics_tick']<=launch[0]['physics_tick']:continue
     step=s['physics_tick']-launch[0]['physics_tick'];assert step in obs and obs[step]['position']==s['data']['position'] and obs[step]['velocity']==s['data']['velocity'];match+=1
    assert match>=len(obs)-3 and r['maximum_grade_error']<.025 and len(r['observations'])==len(obs)
    for q in r['observations']:
     o=obs[q['step']];assert q['q']==[o['position'][0],o['position'][2]] and math.isclose(q['speed'],o['horizontal_mps'],abs_tol=.00001)
    data={k:v for k,v in r.items()if k!='observations'};data['saddle_changed_supported']=sum(q['matched_grade'] and abs(q['saddle_height_delta'])>.1 for q in r['observations']);data.update({'start_xz':x['start_position'][::2],'requested_xz':x['requested_xz'],'aim_deg':x['aim_deg'],'power':x['legal_power_mps'],'actual_max_x':max(q['position'][0] for q in obs.values()),'actual_trace_samples':match,'trace_sha256':sha(p/'trace.jsonl'),'route_sha256':sha(p/'broad-route.json'),'replay_sha256':sha(p/'replay.log')});pair.append(data);results.append(data)
   p,n=pair;assert p['start_xz']==n['start_xz'] and p['requested_xz']==n['requested_xz'] and p['aim_deg']==n['aim_deg'] and p['power']==n['power']
  return results
 run('actual_geographic_route_and_trace_integrity',routes)
 if gates['actual_geographic_route_and_trace_integrity']:
  rr=results['actual_geographic_route_and_trace_integrity'];pos={r['site']:r for r in rr if r['arm']=='positive'};neg={r['site']:r for r in rr if r['arm']=='negative'}
  gates['actual_supported_broad_terrain_speed']=sum(r['source_changed_supported']>=10 for r in pos.values())>=3 and any(r['source_creates_uphill_decel']>0 for r in pos.values()) and any(r['stronger_source_downhill_accel']>0 for r in pos.values())
  gates['actual_saddle_source_used']=sum(r['saddle_changed_supported']>=10 for r in pos.values())>=2
  gates['actual_west_east_central_traversal_original_strict']=max(pos[0]['actual_max_x'],pos[3]['actual_max_x'])>288 and max(pos[1]['actual_max_x'],pos[4]['actual_max_x'])>330 and pos[2]['actual_max_x']>458
 result={'strict_pass':all(gates.values()),'source_sha':source,'gates':gates,'errors':errors,'results':results,'editorial_pass':False,'original_first_run_gate':'separate unchanged strict seven-heading verifier required'};raw=json.dumps(result,indent=2,allow_nan=False);print(raw)
 if a.output:a.output.write_text(raw+'\n')
 return 0 if result['strict_pass'] else 1
if __name__=='__main__':sys.exit(main())

