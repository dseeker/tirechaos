#!/usr/bin/env python3
"""Independent actual root118 camera qualification. Keeps raw solver arrival strict and reports semantic parity separately."""
import collections,json,math,statistics,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from verify_fragment_contact_sidecar import verify_rows,decode,ident
from verify_irish_v6_sidestep_combined import geometry_safe,render_rows,read_one,PHYSICAL
SOURCE='aebaea65e87a1c44eff20f2c6733472167ae8e4e'
root=Path(sys.argv[1]); results={}; errors=[]; comparisons=[]
hosted=len(sys.argv)>2 and sys.argv[2] in ('--hosted','--hosted-career')
career_only=hosted and sys.argv[2]=='--hosted-career'
expected_ref='refs/heads/godot/future-irish-root118-career-corrected-20270101' if career_only else 'refs/heads/godot/future-irish-root118-integrated-camera-20270101'
if hosted:
 assert len(sys.argv)==6
 qa_source,qa_tree,run_id=sys.argv[3:]
 profile=json.loads((Path(__file__).resolve().parents[1]/'tests/irish_root118_camera_profile.json').read_text())
 assert profile['source']=='b912cf4b16dd5b492c15ca52ed90c32e73b65992' and len(profile['flags'])==98

def check(ok,label):
 if not ok: raise ValueError(label)

def actual_stale(rows,pos,eye,active,velocity):
 stale=maximum=step_faults=0; max_step=0.
 for a,b in zip(rows,rows[1:]):
  if not(active(a) and active(b)):stale=0;continue
  dist=math.dist(eye(a),eye(b));speed=math.sqrt(sum(v*v for v in velocity(b)));bound=(speed+8.)/120.+.16
  max_step=max(max_step,dist);step_faults+=dist>bound+1e-6
  stale=stale+1 if dist<1e-6 and math.dist(pos(a),pos(b))>.001 else 0;maximum=max(maximum,stale)
 return {'stale_max_ticks':maximum,'step_faults':step_faults,'max_adjacent_step_m':max_step,'motion_safe':maximum<24 and not step_faults}

def raw_audit(path,session='trace'):
 trace=decode(path/(session+'.jsonl')); raw=decode(path/(session+'.fragment-callback-order.jsonl'))
 receipt=verify_rows(trace,raw)
 launch=next((x['physics_tick'] for x in trace if x['event']=='launch'),None)
 def rel(x):
  r=ident(x);r['physics_tick']-=launch or 0;return r
 arr=[rel(r) for r in raw[1:-1]];semantic=collections.Counter(json.dumps(x,sort_keys=True,allow_nan=False) for x in arr)
 return receipt,arr,semantic

def route(path,kind,arm):
 if hosted:
  identity=dict(line.split('=',1) for line in (path/'identity.txt').read_text().splitlines())
  check(identity['held']=='true' and identity['source']==SOURCE and identity['tree']=='9dd05f956621e8841528ee640af3b7f0414542be' and identity['qa']==qa_source and identity['qa_tree']==qa_tree and identity['run']==run_id and identity['case']+'-'+identity['arm']==path.name and identity['arm']==arm and identity['ref']==expected_ref,'exact held route identity')
  extra={'stock':[],'negative':['--no-skate-minimum-oversize-fit-review','--no-skate-short-hero-return-review'],'positive':['--skate-minimum-oversize-fit-review','--skate-short-hero-return-review']}[arm]
  check((path/'flags.txt').read_text().splitlines()==profile['flags'] and (path/'actual-flags.txt').read_text().splitlines()==profile['flags']+extra,'exact common profile and independent camera flags')
  check((path/'import.exit').read_text().strip()=='0' and (path/'parser.exit').read_text().strip()=='0' and all((path/f).stat().st_size==0 for f in ('final-tracked.patch','final-staged.patch')),'actual source import/parser and unchanged tracked source')
 check((path/'exit').read_text().strip()=='0','actual route exit nonzero')
 if kind=='career':
  q=read_one(path/'run.log','IRISH_COMBINED_CAMERA_ROUTE ');check(q['source_sha']==SOURCE and q['actual_integrated_new_camera_arm']==arm,'exact source/arm');check(q['failures']==0 and q['actual_full_source']['valid'],'actual driver or source policy failure')
  ready=q['actual_ready_rows'];rows=q['actual_rows'];render=q['actual_render_audit'];active=[x for x in rows if x['geometry']['actual_handheld']]
  check(all(geometry_safe(x['geometry'],True) for x in ready) and all(geometry_safe(x['geometry'],False) and x['actual_emergency_cuts']==0 for x in active) and all(geometry_safe(x['actual_geometry'],x['state']=='READY') for x in render),'strict actual ready/canonical/render geometry')
  check(len(rows)==q['final']['actual_observed_steps']+1 and q['final']['actual_observed_steps']>0 and active,'complete actual route and handheld evidence')
  safety=actual_stale(rows,lambda x:x['position'],lambda x:x['actual_owner_transform'][3],lambda x:x['geometry']['actual_handheld'],lambda x:x['velocity']);check(safety['motion_safe'],'actual moving camera continuity')
  raw,arr,semantic=raw_audit(path);render_raw=render_rows(path/'trace.camera-render-order.jsonl',ready+rows,True)
  phys=[{k:x[k] for k in PHYSICAL} for x in rows];camera=[(x['actual_owner_transform'],x['actual_owner_lens'],x['actual_owner_shot']) for x in rows];final=q['final'];summary={'checks':q['checks'],'actual_rows':len(rows),'active':len(active),'render_rows':len(render),'score':final['score'],'ledger':final['ledger'],'eye_median':statistics.median(x['geometry']['actual_eye_m'] for x in active),'tire_px_median':statistics.median(x['geometry']['physical_cylinder_height_fraction']*720 for x in active),'raw':raw,'render_raw':render_raw,**safety}
 elif kind=='medium':
  q=json.loads((path/'actual-medium-route.json').read_text());check(q['source']==SOURCE and q['arm']==arm and q['minimum_fit']==(arm=='positive') and q['short_hero']==(arm=='positive'),'exact same source and independent options');check(q['failures']==0 and q['actual_safety_failures']==0,'actual medium strict driver safety');rows=q['rows'];active=[x for x in rows if x.get('active',False)]
  check(len(rows)==1200 and len(active)>=240 and all(x['physical_cylinder_framed'] and x['sphere_envelope_framed'] and x['sphere_clear'] and x['los_clear'] and x['near_min_clearance_m']>=.05 and x['ground_ray_hits']>=1 for x in active),'strict actual 1200 and live camera geometry')
  safety=actual_stale(rows,lambda x:x['tire'],lambda x:x['camera'],lambda x:x.get('active',False),lambda x:x['velocity']);check(safety['motion_safe'],'actual medium moving camera continuity')
  check((q['prewarm_count']>0)==(arm=='positive') and q['actual_return_rows'],'actual water detail camera and natural return present')
  if arm=='positive':check(q['ordinary_eye_faults']==0 and all(x['eye_m']<=.95 and x['previous_was_prewarm'] for x in q['actual_return_rows']),'actual corrected low default short HERO return')
  raw,arr,semantic=raw_audit(path,'trace.session02');keys=('tick','tire','velocity','body_basis','body_angular','score','hits','state','time_scale','shot','manual','actual_water_shot','actual_hit_time','actual_water_entries','actual_water_skips','actual_slow_time');phys=[{k:x[k] for k in keys} for x in rows];camera=[(x['camera'],x['pitch'],x['fov'],x['shot'],x['manual'],x['active'],x['director']) for x in rows];final={k:q[k] for k in ['score','ledger','site','power','state']};summary={'checks':q['checks'],'actual_rows':len(rows),'active':len(active),'score':q['score'],'ledger':q['ledger'],'site':q['site'],'prewarm_count':q['prewarm_count'],'ordinary_eye_faults':q['ordinary_eye_faults'],'return_rows':q['actual_return_rows'],'eye_median':statistics.median(x['actual_eye_m'] for x in active),'tire_px_median':statistics.median(x['physical_cylinder_height_fraction']*720 for x in active),'raw':raw,**safety}
 else:
  q=json.loads((path/'actual-catalog.json').read_text());check(q['source']==SOURCE and q['arm']==arm and q['minimum_fit']==(arm=='positive') and q['failures']==0,'actual catalog exact source/arm/safety');rows=q['rows'];check(len(rows)==15 and len(set(x['id'] for x in rows))==15,'all15 actual tire records');check(all(x['physical_cylinder_framed'] and x['sphere_envelope_framed'] and x['sphere_clear'] and x['los_clear'] and x['near_min_clearance_m']>=.05 and x['ground_ray_hits']>=1 and .55<=x['actual_eye_m']<=.85 for x in rows),'actual full silhouette and fixed physical eye across all15')
  phys=[{k:x[k] for k in ['id','tire','actual_mass','actual_body_radius','physical_cylinder_width_m','physical_cylinder_radius_m']} for x in rows];camera=[(x['camera'],x['pitch'],x['fov'],x['bbox_uv']) for x in rows];final=q['site'];arr=[];semantic=collections.Counter();summary={'checks':q['checks'],'all15':len(rows),'site':q['site'],'eye_range':[min(x['actual_eye_m'] for x in rows),max(x['actual_eye_m'] for x in rows)],'actual_tire_heights_px':{x['id']:x['physical_cylinder_height_fraction']*720 for x in rows}}
 return (phys,camera,final,arr,semantic,summary)

cases={'career-h0':'career','career-h25':'career','route-monster_truck':'medium','route-quarry_loader':'medium','catalog':'catalog'}
if career_only:cases={k:v for k,v in cases.items() if v=='career'}
for case,kind in cases.items():
 for arm in ['stock','negative','positive']:
  p=root/(case+'-'+arm)
  if not p.exists():continue
  try:results[(case,arm)]=route(p,kind,arm)
  except Exception as e:errors.append(f'{case}/{arm}: {e}')
 if (case,'stock') not in results:continue
 a=results[(case,'stock')]
 for arm in ['negative','positive']:
  if (case,arm) not in results:continue
  b=results[(case,arm)];physical=a[0]==b[0] and a[2]==b[2];camera=a[1]==b[1];raw=a[3]==b[3];semantic=a[4]==b[4]
  comparisons.append({'case':case,'arm':arm,'physical_and_final_exact':physical,'camera_exact':camera,'raw_callback_arrival_exact':raw,'raw_callback_semantics_exact':semantic})
  if not physical or not raw or not semantic or (arm=='negative' and not camera):errors.append(f'{case}/{arm}: strict physical/final/raw/negative-camera comparison RED')
expected_count=len(cases)*3
result={'source':SOURCE,'scope':'career-only' if career_only else 'all15','complete':len(results)==expected_count,'strict_green':len(results)==expected_count and not errors,'routes':{f'{k[0]}/{k[1]}':v[-1] for k,v in results.items()},'comparisons':comparisons,'errors':errors,'public_release':False}
print(json.dumps(result,indent=2,allow_nan=False));sys.exit(not result['strict_green'])
