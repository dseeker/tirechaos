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
 def tiles():
  arms={}
  for arm in ARMS:
   p=d/'tiles'/arm;x=load(p/'tile_faces.json');assert x['source_sha']==source and x['arm']==arm and x['broad_active']==(arm=='positive') and x['near_active'] is False
   y={tuple(r['key']):r for r in x['rows']};assert set(y)=={(i,j)for i in range(3)for j in range(6)}
   for k,r in y.items():
    p2=p/r['path'];assert sha(p2)==r['sha256'] and p2.stat().st_size==38400*12 and r['faces']==38400 and r['shape_type']=='ConcavePolygonShape3D' and r['identity_basis'] and r['protected_opening']==(k[0]<2)
    assert r['translation']==[-160+160*k[0],0,-480+160*k[1]]
   arms[arm]=y
  p,n=arms['positive'],arms['negative'];same=[k for k in p if p[k]['sha256']==n[k]['sha256']];assert all(k in same for k in p if k[0]<2) and any(k not in same for k in p if k[0]==2)
  return {'exact_opening_tiles':12,'changed_remote_tiles':[list(k)for k in p if k[0]==2 and k not in same],'all':{arm:list(m.values()) for arm,m in arms.items()}}
 run('actual_opening_tile_shapes',tiles)
 def opening():
  rs=[]
  for heading in OPENING:
   both={}
   for arm in ARMS:
    p=d/'opening'/arm/f'h{heading}';x=line(p/'run.log','IRISH_BROAD_OPENING_TILE_ROUTE'); t=trace(p/'trace.jsonl');assert x['source_sha']==source and x['arm']==arm and x['heading']==heading and x['broad_active']==(arm=='positive') and x['near_active'] is False and x['failures']==0 and x['physics_hz']==120 and x['default_power_mps']==12 and x['save_before']=='absent';assert x['state']=='RUNNING' or not x['x160_reached']
    launch=[q for q in t if q['event']=='launch'];assert len(launch)==1 and launch[0]['data']['speed']==12
    rows={r['step']:r for r in x['observations']};assert rows[0]['position']==x['start_position'];match=0
    for s in t:
     if s['event']!='sample' or s['physics_tick']<=launch[0]['physics_tick']:continue
     step=s['physics_tick']-launch[0]['physics_tick'];assert step in rows;assert rows[step]['position']==s['data']['position'] and rows[step]['velocity']==s['data']['velocity'];match+=1
    assert match>=len(rows)-3
    both[arm]=(x,rows,match,sha(p/'trace.jsonl'))
   xp,rp,mp,hp=both['positive'];xn,rn,mn,hn=both['negative'];common=sorted(set(rp)&set(rn));mismatch=[]
   for step in common:
    p,n=rp[step],rn[step]
    if max(p['position'][0],n['position'][0])>160.:break
    if any(p[k]!=n[k] for k in ['position','velocity','speed_mps','hit_count','score','state','scale','game_s']):mismatch.append({'step':step,'positive':{k:p[k] for k in ['position','velocity','score']},'negative':{k:n[k] for k in ['position','velocity','score']}})
   rs.append({'heading':heading,'prefix_samples':len(common),'mismatches':mismatch[:10],'mismatch_count':len(mismatch),'positive_crossed':xp['x160_reached'],'negative_crossed':xn['x160_reached'],'positive_end':xp['observations'][-1],'negative_end':xn['observations'][-1],'positive_ledger':xp['ledger'],'negative_ledger':xn['ledger'],'trace_matches':[mp,mn],'trace_sha256':[hp,hn]})
  assert all(r['mismatch_count']==0 and r['positive_crossed']==r['negative_crossed'] and r['positive_ledger']==r['negative_ledger'] and r['positive_end']['step']==r['negative_end']['step'] and (r['positive_crossed'] or (r['positive_end']['position']==r['negative_end']['position'] and r['positive_end']['velocity']==r['negative_end']['velocity'])) for r in rs),json.dumps([{k:r[k]for k in ['heading','mismatch_count','mismatches','positive_crossed','negative_crossed']}for r in rs])
  assert any(r['positive_crossed'] for r in rs),'no actual route reached x160; no extension qualification'
  return rs
 run('actual_opening_controller_exact_prefix',opening)
 def routes():
  results=[]
  for site in ROUTES:
   pair=[]
   for arm in ARMS:
    p=d/'routes'/arm/f'site{site}';x=load(p/'broad-route.json');r=line(p/'replay.log','IRISH_BROAD_ACTUAL_ROUTE_REPLAY');t=trace(p/'trace.jsonl');assert x['source_sha']==r['source_sha']==source and x['site']==r['site']==site and x['arm']==r['arm']==arm and x['broad_active']==(arm=='positive') and x['near_active'] is False
    assert x['checks']==r['route_checks']==13 and x['failures']==r['route_failures']==0 and x['seat_exact'] and x['seat_xz_exact'] and x['save_before']==x['save_after']=='absent' and x['finite'] and x['path_m']>=10 and x['max_excursion_m']>=5
    launch=[q for q in t if q['event']=='launch'];pl=[q for q in t if q['event']=='exploration_placement'];assert len(launch)==len(pl)==1 and launch[0]['data']['speed']==x['legal_power_mps'] in (12,13) and launch[0]['data']['aim']==x['aim_deg'] and launch[0]['data']['career_mode']==3 and pl[0]['data']['career_recorded'] is False and pl[0]['data']['position']==x['placement_position']
    obs={q['step']:q for q in x['observations']};match=0
    for s in t:
     if s['event']!='sample' or s['physics_tick']<=launch[0]['physics_tick']:continue
     step=s['physics_tick']-launch[0]['physics_tick'];assert step in obs and obs[step]['position']==s['data']['position'] and obs[step]['velocity']==s['data']['velocity'];match+=1
    assert match>=len(obs)-3 and r['maximum_grade_error']<.025 and len(r['observations'])==len(obs)
    for q in r['observations']:
     o=obs[q['step']];assert q['q']==[o['position'][0],o['position'][2]] and math.isclose(q['speed'],o['horizontal_mps'],abs_tol=.00001)
    data={k:v for k,v in r.items()if k!='observations'};data.update({'start_xz':x['start_position'][::2],'requested_xz':x['requested_xz'],'aim_deg':x['aim_deg'],'power':x['legal_power_mps'],'actual_max_x':max(q['position'][0] for q in obs.values()),'actual_trace_samples':match,'trace_sha256':sha(p/'trace.jsonl'),'route_sha256':sha(p/'broad-route.json'),'replay_sha256':sha(p/'replay.log')});pair.append(data);results.append(data)
   p,n=pair;assert p['start_xz']==n['start_xz'] and p['requested_xz']==n['requested_xz'] and p['aim_deg']==n['aim_deg'] and p['power']==n['power']
  pos={r['site']:r for r in results if r['arm']=='positive'}
  assert sum(r['source_changed_supported']>=10 for r in pos.values())>=3 and any(r['source_creates_uphill_decel']>0 for r in pos.values()) and any(r['stronger_source_downhill_accel']>0 for r in pos.values()),'actual supported broad terrain speed evidence absent'
  assert max(pos[0]['actual_max_x'],pos[3]['actual_max_x'])>288 and max(pos[1]['actual_max_x'],pos[4]['actual_max_x'])>330 and pos[2]['actual_max_x']>458,'actual broad first hill or central hollow traversals absent'
  return results
 run('actual_broad_geographic_routes',routes)
 def native():
  arms={}
  for arm in ARMS:
   p=d/'native'/arm;x=load(p/'views.json');assert x['source_sha']==source and x['arm']==arm and x['broad_active']==(arm=='positive') and x['near_active'] is False and x['renderer']=='forward_plus' and x['display_driver']!='headless' and x['initial_tire']==x['final_tire'] and x['score']==x['hits']==0
   y={r['name']:r for r in x['views']};assert tuple(y)==NATIVE
   for name,r in y.items():
    f=p/r['path'];assert sha(f)==r['sha256'] and f.read_bytes()[:8]==b'\x89PNG\r\n\x1a\n' and r['width']==1280 and r['height']==720 and r['source_active']==(arm=='positive') and r['score']==r['hits']==0 and r['state']=='READY' and r['actual_ground_rays'] and all(q['error_m']<=.003 for q in r['actual_ground_rays'])
    assert r['inspection_only']==(name!='00-actual-ready') and (name=='00-actual-ready' or r['eye_clearance']>=1.5)
   if arm=='positive':assert x['source_receipt']['source_sha256']=='fa4d80fd0acdd8b0db75038909ac3d88e01b69aa3133bf3cbdaf1489aeee3ffa' and x['source_receipt']['field_posts']==9312
   else:assert x['source_receipt']=={}
   arms[arm]=y
  p,n=arms['positive'],arms['negative'];assert all(p[k]['camera_position']==n[k]['camera_position'] and p[k]['camera_basis']==n[k]['camera_basis'] and p[k]['target']==n[k]['target'] and p[k]['fov']==n[k]['fov'] for k in NATIVE if k!='00-actual-ready')
  for k in NATIVE[2:7]:assert abs(p[k]['anchor_source_delta'])>=5 and n[k]['anchor_source_delta']==0 and math.isclose(p[k]['anchor_actual_ground']-n[k]['anchor_actual_ground'],p[k]['anchor_source_delta'],abs_tol=.04)
  return {'matched_static_views':7,'actual_ready_views':2,'distinct_geometry_frame_hashes':sum(p[k]['sha256']!=n[k]['sha256']for k in NATIVE),'visual_acceptance':'separate editorial review required','rows':arms}
 run('actual_native_matched_geography',native)
 result={'strict_pass':all(gates.values()),'source_sha':source,'gates':gates,'errors':errors,'results':results,'editorial_pass':False,'original_first_run_gate':'separate unchanged strict seven-heading verifier required'};raw=json.dumps(result,indent=2,allow_nan=False);print(raw)
 if a.output:a.output.write_text(raw+'\n')
 return 0 if result['strict_pass'] else 1
if __name__=='__main__':sys.exit(main())
