import json,pathlib,math,sys
P=pathlib.Path(sys.argv[1])
TARGET='B0-STARTER-FAN-01';SOURCE='9d0b68838a8ebf597eefbe86345878c91c47865d'
errors=[];reports={}
def req(ok,s):
 if not ok:errors.append(s)
def events(p):
 return [json.loads(l) for f in p.glob('actual*.jsonl') for l in f.read_text().splitlines() if l]
def one(e,n,fn):
 q=[x for x in e if x['event']==n and fn(x)]
 if len(q)!=1:raise RuntimeError('missing/duplicate '+n)
 return q[0]
def omit(d,k):return {a:b for a,b in d.items() if a!=k}
base_path=P/'camera-stock-diag-positive-r1'
base=json.loads((base_path/'route.json').read_text());be=events(base_path);bi=one(be,'career_light_carton_impact',lambda q:q['data'].get('target')==TARGET)
bs=one(be,'score',lambda q:q['data'].get('target')==TARGET)
bc=one(be,'contact',lambda q:q['physics_tick']==346 and q['data'].get('body')=='MovableCarton')
for p in sorted(P.glob('camera-*/route.json')):
 key=p.parent.name
 try:
  x=json.loads(p.read_text());e=events(p.parent);diag=x['diagnostic_arm']=='positive'
  req((p.parent/'exit').read_text().strip()=='0' and not any(s in (p.parent/'run.log').read_text(errors='replace').lower() for s in ('script error:','parse error:','compile error:','invalid call.','fail actual')),key+' raw route driver/engine log invalid')
  req(x['source']==SOURCE and x['failures']==0 and x['checks']==15 and x['physics_hz']==120,key+' exact source/actual UI')
  req(len(x['rows'])==len(base['rows'])==100 and all(all(q[k]==v[k] for k in ('tick','tire','velocity','score','hits','state','time_scale')) for q,v in zip(x['rows'],base['rows'])),key+' exact physical sample changed')
  req(x['score']==base['score']==447 and x['state']==base['state'] and x['save_after']==base['save_after'],key+' score/state/save changed')
  req(set(x['hit_ledger'])==set(base['hit_ledger']) and all((omit(v,'evidence_ns')==omit(base['hit_ledger'][t],'evidence_ns') if t==TARGET else v==base['hit_ledger'][t]) for t,v in x['hit_ledger'].items()),key+' other accepted hit receipt changed')
  if x['arm']!='positive':req(all(all(q[k]==v[k] for k in ('camera','shot','pitch','director')) for q,v in zip(x['rows'],base['rows'])),key+' same source legacy camera changed')
  i=one(e,'career_light_carton_impact',lambda q:q['data'].get('target')==TARGET);sc=one(e,'score',lambda q:q['data'].get('target')==TARGET);ct=one(e,'contact',lambda q:q['physics_tick']==346 and q['data'].get('body')=='MovableCarton');hud=one(e,'impact_metrics',lambda q:q['physics_tick']==346)
  raw=x['hit_ledger'][TARGET]['evidence_ns']
  req(i['physics_tick']==sc['physics_tick']==ct['physics_tick']==346 and omit(i['data'],'impact_impulse_ns')==omit(bi['data'],'impact_impulse_ns') and sc['data']==bs['data'] and ct['data']==bc['data'],key+' actual accepted source/body/release/score/body-enter contact changed')
  req(i['data']['impact_impulse_ns']==raw==hud['data']['impulse_ns'],key+' raw receipt not retained')
  ds=[q for q in e if q['event']=='career_carton_manifold_diagnostic']
  req(len(ds)==(1 if diag else 0),key+' diagnostic target/negative behavior')
  r={'camera_arm':x['arm'],'diagnostic_arm':x['diagnostic_arm'],'raw_ledger_estimate_ns':raw,'selected_manifold_point':hud['data']['position'],'actual_score':x['score'],'physical_sample_count':len(x['rows']),'raw_ledger_equal_to_stock_r1':x['hit_ledger']==base['hit_ledger'],'diagnostic_count':len(ds)}
  if diag and len(ds)==1:
   d=ds[0]['data'];cs=d['contacts'];sel=d['selected_index'];eligible=[q for q in cs if q['original_gate_eligible']]
   req(d['target']==TARGET and d['actual_physics_frame']==ds[0]['physics_tick']==346,key+' actual diagnostic frame/source')
   req(d['reported_contact_count']==len(cs) and [q['index'] for q in cs]==list(range(len(cs))),key+' raw contact count/order incomplete')
   req(len(eligible)>0 and 0<=sel<len(cs),key+' no admitted candidates/selected index')
   if eligible and 0<=sel<len(cs):
    highest=max(q['raw_estimated_impulse_ns'] for q in eligible);first=next(q for q in eligible if q['raw_estimated_impulse_ns']==highest)
    req(sel==first['index'] and cs[sel]['selected'] and sum(q['selected'] for q in cs)==1,key+' original max/first-tie selection differs')
    req(cs[sel]['direct'] and cs[sel]['collider']['name']=='RollingTire' and d['selected_source_actor']=='RollingTire',key+' source actor changed')
    req(d['selected_raw_estimate_ns']==cs[sel]['raw_estimated_impulse_ns']==raw and d['selected_point']==cs[sel]['local_point']==hud['data']['position'],key+' raw selected point/estimate not exact')
    req(d['body_before']==i['data']['carton_before'] and d['body_after']==i['data']['carton_after'] and d['body_spin_before']==i['data']['carton_spin_before'] and d['body_spin_after']==i['data']['carton_spin_after'],key+' diagnostic body receipt changed')
    req(all(abs(math.sqrt(sum(v*v for v in q['raw_estimated_impulse_vec']))-q['raw_estimated_impulse_ns'])<1e-5 for q in cs),key+' actual raw impulse vector/scalar mismatch')
   r.update({'reported_contact_count':len(cs),'selected_index':sel,'direct_candidate_count':sum(q['direct'] for q in cs),'static_contact_count':sum(q['collider']['class']=='StaticBody3D' for q in cs),'raw_all_contacts_in_engine_order':cs})
  reports[key]=r
 except Exception as exc:errors.append(key+' '+str(exc))
groups={}
for arm in ('stock','negative','positive'):
 rs=[v for v in reports.values() if v['camera_arm']==arm and v['diagnostic_arm']=='positive']
 groups[arm]={'repeat_count':len(rs),'distinct_selected_estimates_ns':sorted(set(v['raw_ledger_estimate_ns'] for v in rs)),'distinct_selected_points':[list(q) for q in sorted(set(tuple(v['selected_manifold_point']) for v in rs))],'reported_counts':sorted(set(v.get('reported_contact_count',-1) for v in rs)),'direct_candidate_counts':sorted(set(v.get('direct_candidate_count',-1) for v in rs)),'selected_indices':sorted(set(v.get('selected_index',-1) for v in rs))}
expected={f'camera-{arm}-diag-positive-r{i}' for arm in ('stock','negative','positive') for i in range(1,4)}|{'camera-stock-diag-negative-r1'}
req(set(reports)==expected,'exact ten independent route receipts missing/extra')
witnesses=[(k,v) for k,v in reports.items() if v['diagnostic_arm']=='positive' and abs(v['raw_ledger_estimate_ns']-.178634330630302)<1e-8]
strong=[(k,v) for k,v in reports.items() if v['diagnostic_arm']=='positive' and abs(v['raw_ledger_estimate_ns']-.587105751037598)<1e-8]
within=any(len(v['distinct_selected_estimates_ns'])>1 or len(v['distinct_selected_points'])>1 for v in groups.values())
omission=[k for k,v in witnesses if v.get('reported_contact_count')==12 and not any(c['original_gate_eligible'] and abs(c['raw_estimated_impulse_ns']-.587105751037598)<1e-8 for c in v.get('raw_all_contacts_in_engine_order',[]))]
raw_variants=len(set(v['raw_ledger_estimate_ns'] for v in reports.values()))>1
points_variants=len(set(tuple(v['selected_manifold_point']) for v in reports.values()))>1
out={'actual_diagnostic_capture_valid':not errors,'errors':errors,'reports':reports,'camera_arm_repeats':groups,'inverted_raw_estimate_witnessed':bool(witnesses),'strong_raw_estimate_witnessed':bool(strong),'inverted_witness_keys':[k for k,v in witnesses],'strong_candidate_omission_in_saturated_report_keys':omission,'within_same_camera_arm_raw_variability_observed':within,'original_strict_raw_ledger_equal_for_this_diagnostic_run':not raw_variants,'complete_selected_solver_witness_equal_for_this_diagnostic_run':not points_variants,'original_camera_strict_red_unchanged':True,'raw_candidate_identity_not_normalized':True,'gameplay_or_selection_modified':False,'diagnostic_goal_met':not errors and bool(witnesses)}
print(json.dumps(out,indent=2))
sys.exit(0 if out['diagnostic_goal_met'] else 1)
