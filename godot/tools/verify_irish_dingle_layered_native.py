#!/usr/bin/env python3
"""Independent actual production scene native source + original default route.
No synthesized images or editorial approval."""
import argparse,hashlib,json,math,pathlib,sys,importlib.util
VIEWS=('00-actual-ready','01-launch-center','02-launch-open-left','03-launch-right-ridge','04-midfield-center','05-lower-center','06-lower-left','07-wide-layered-landscape')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 ap=argparse.ArgumentParser();ap.add_argument('directory',type=pathlib.Path);ap.add_argument('--source-sha',required=True);ap.add_argument('--output',type=pathlib.Path);a=ap.parse_args();d=a.directory;errors=[];results={};gates={}
 def run(key,f):
  try:results[key]=f();gates[key]=True
  except Exception as e:errors.append(f'{key}: {type(e).__name__}: {e}');gates[key]=False
 def native():
  data={}
  for arm in ('positive','negative'):
   p=d/'native'/arm; x=json.load(open(p/'views.json'));assert x['source_sha']==a.source_sha and x['arm']==arm and x['renderer']=='forward_plus' and x['display_driver']!='headless' and x['layered_active']==(arm=='positive') and x['broad_active'] is True and x['near_active'] is False
   assert x['initial_tire']==x['final_tire'] and x['score']==x['hits']==0 and x['save_absent'] is True
   m=x['mesh'];assert len(m['actual_strips'])==4 and m['exact_edge']==304 and m['total_core_vertices']==(52456 if arm=='positive' else 25704) and m['distal_actual_source']==(40528 if arm=='positive' else 0)
   assert all(r['height_error']<=.00005 and r['normal_error']<=.0002 and r['source_error']<=.00005 for r in m['actual_strips'])
   assert m['bounds']==([-2784,-3104,6688,6208]if arm=='positive'else[-1760,-2080,4640,4160]);assert x['source_posts']==(52891 if arm=='positive'else 0) and x['raw_source_sha256']==('0b50a4df4ccda1042d3acd63b95399e51d8480a77437775efd96687bdeb10a64' if arm=='positive'else '')
   assert x['physical_shapes'] and all(r['identity_basis'] and r['faces']>0 for r in x['physical_shapes']);assert x['landcover_actual']['physical_grid_posts']==1426
   vs={r['name']:r for r in x['views']};assert tuple(vs)==VIEWS
   for name,r in vs.items():
    f=p/r['path'];assert sha(f)==r['sha256'] and f.read_bytes()[:8]==b'\x89PNG\r\n\x1a\n' and r['width']==1280 and r['height']==720 and r['state']=='READY' and r['score']==r['hits']==0 and r['inspection_only']==(name!='00-actual-ready') and math.isclose(r['far_m'],x['expected_camera_far_m'],abs_tol=.001)
    if name!='00-actual-ready':assert r['ground_clearance']>=1.5
   x['views_by_name']=vs;data[arm]=x
  p,n=data['positive'],data['negative'];assert p['physical_shapes']==n['physical_shapes'],'actual physical ConcavePolygon shape bytes changed';assert p['landcover_actual']['physical_grid_sha256']==n['landcover_actual']['physical_grid_sha256'],'actual physical base atlas source block changed'
  assert p['expected_camera_far_m']>n['expected_camera_far_m'];assert p['initial_tire']==n['initial_tire']
  for name in VIEWS:
   va,vb=p['views_by_name'][name],n['views_by_name'][name];assert va['camera_position']==vb['camera_position'] and va['camera_basis']==vb['camera_basis'] and va['target']==vb['target'] and va['fov']==vb['fov'],f'nonmatched actual camera pose {name}'
  return {'actual_native_frames':16,'matched_poses':8,'actual_physical_shapes_exact':len(p['physical_shapes']),'actual_physical_base_grid_exact':1426,'changed_frame_hashes':sum(p['views_by_name'][k]['sha256']!=n['views_by_name'][k]['sha256'] for k in VIEWS),'actual_camera_far':[n['expected_camera_far_m'],p['expected_camera_far_m']],'positive':p,'negative':n,'editorial_pass':False}
 run('actual_native_source_mesh_physical_and_same_pose',native)
 def route():
  spec=importlib.util.spec_from_file_location('original_first_run_verifier',pathlib.Path(__file__).with_name('verify_irish_first_run.py'));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
  reports={};raw={}
  for arm in ('positive','negative'):
   p=d/'route'/arm/'h0';r=mod.read_arm(d/'route'/arm,0);assert r['duration_solver_s']==10 and len(r['physical_hit_ids'])>=2 and r['physical_hit_times_s'][0]<=2.5 and r['max_heading_change_deg']>=8 and r['first_cinematic']['actual_cue'] and r['first_cinematic']['actual_same_tick_material_fx'] and r['first_cinematic']['paired_samples']>=3 and r['first_cinematic']['completed_return']
   x=json.loads(next(l.split(' ',1)[1]for l in (p/'run.log').read_text().splitlines()if l.startswith('IRISH_FIRST_RUN_ROUTE ')));raw[arm]=x;reports[arm]=r
  p,n=raw['positive'],raw['negative'];assert len(p['observations'])==len(n['observations']) and p['ledger']==n['ledger'] and p['score']==n['score'] and p['save_after']==n['save_after']=='absent';assert all(all(x[k]==y[k]for k in ['step','position','velocity','speed_mps','score','hit_count','state','game_s','scale'])for x,y in zip(p['observations'],n['observations']))
  return {'actual_solver_samples_exact':len(p['observations']),'positive':reports['positive'],'negative':reports['negative'],'actual_ledger_exact':True}
 run('actual_default_route_independent_of_visual_skyline',route)
 result={'strict_pass':all(gates.values()),'source_sha':a.source_sha,'gates':gates,'errors':errors,'results':results,'editorial_pass':False};raw=json.dumps(result,indent=2,allow_nan=False);print(raw)
 if a.output:a.output.write_text(raw+'\n')
 return 0 if result['strict_pass'] else 1
if __name__=='__main__':sys.exit(main())

