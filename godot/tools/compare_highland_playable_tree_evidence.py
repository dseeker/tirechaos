#!/usr/bin/env python3
"""Compare actual immutable source-tree witness logs, preserving contact event
multiplicity, exact recorded time/position/velocity and actual terminal.
Same-physics-tick body_entered callback order is not a physical distinction.
No relaxed contact evidence or trajectory tolerance.
"""
import argparse,json,pathlib
from collections import Counter
p=argparse.ArgumentParser()
p.add_argument('--arms',type=pathlib.Path,required=True)
p.add_argument('--out',type=pathlib.Path,required=True)
a=p.parse_args()
def rows(arm,file,marker):
 p=a.arms/('highland-playable-trees-'+arm)/file
 return [json.loads(l.split(marker,1)[1]) for l in p.read_text().splitlines() if marker in l and l.split(marker,1)[1].startswith('{')]
def timed_contacts(trace):
 # Each exact serialized event including time, body, position and velocity
 # is counted. Only callback order among equal-timestamp events is ignored.
 return Counter(json.dumps(x,sort_keys=True,separators=(',',':')) for x in trace['contact_history'])
baseline=rows('baseline','headless-1.log','HIGHLAND PLAYABLE CAREER ')[0]
candidate=rows('candidate','headless-1.log','HIGHLAND PLAYABLE CAREER ')[0]
trace_a=rows('baseline','headless-1.log','HIGHLAND CAREER TRACE ')[0]
trace_b=rows('candidate','headless-1.log','HIGHLAND CAREER TRACE ')[0]
for arm,terminal,trace in [('baseline',baseline,trace_a),('candidate',candidate,trace_b)]:
 assert rows(arm,'headless-2.log','HIGHLAND PLAYABLE CAREER ')[0]==terminal,(arm,'replicate terminal differed')
 replicate=rows(arm,'headless-2.log','HIGHLAND CAREER TRACE ')[0]
 assert replicate['trajectory']==trace['trajectory'],(arm,'replicate actual physical trajectory differed')
 assert timed_contacts(replicate)==timed_contacts(trace),(arm,'replicate actual timed contact event multiset differed')
assert baseline['state']==candidate['state']=='RESULTS'
assert baseline['physics_frames']==8424 and abs(baseline['path_m']-642.651789253141)<1e-6 and baseline['score']==3133
for k in ('target','tire','aim','power'):assert baseline[k]==candidate[k]
equality={k:v for k,v in baseline.items() if k!='candidate'}=={k:v for k,v in candidate.items() if k!='candidate'}
first_diff=None
for x,y in zip(trace_a['trajectory'],trace_b['trajectory']):
 if {k:v for k,v in x.items() if k!='resident_source_bodies'}!={k:v for k,v in y.items() if k!='resident_source_bodies'}:
  first_diff=(x,y);break
if not equality or first_diff:
 source_hits=[c for c in candidate['actual_source_tree_contacts'] if c['delta_impulse_ns']>0]
 assert source_hits,('unexplained trajectory change without actual tree solver contact',first_diff)
 if first_diff:assert min(c['time'] for c in source_hits)*120<=first_diff[1]['frame']+1,('divergence preceded actual source hit',first_diff,source_hits[0])
else:
 assert len(trace_a['trajectory'])==len(trace_b['trajectory']) and timed_contacts(trace_a)==timed_contacts(trace_b)
 assert trace_b['final_forest']['activations']==0 and trace_b['final_forest']['actual_live_collision_bodies']==0
native=rows('candidate','render.log','HIGHLAND TREE NATURAL RESULT ')[0]
headless=rows('candidate','natural-headless.log','HIGHLAND TREE NATURAL RESULT ')[0]
frames=rows('candidate','render.log','HIGHLAND SOURCE TREE FRAME ')
alignment=rows('candidate','render.log','HIGHLAND TREE ALIGNMENT ')[0]
assert native['ok'] and headless['ok'] and native['id']==headless['id'] and native['actual_contact'] and native['solver_hit']['evidence_ns']>0
for k in ('source_tree_root','start','initial','tire_end','path_m','score','solver_hit','actual_contact_signals'):assert native[k]==headless[k],(k,native[k],headless[k])
assert alignment['native_near_original_source_lod'] and alignment['actual_native_multimesh_transform'] and alignment['jolt_actual_trunk_ray'] and alignment['all_resident_shapes_match_source_pose']
assert len(frames)==2 and frames[0]['tire']!=frames[1]['tire'] and frames[0]['camera']==frames[1]['camera'] and frames[1]['renderer']=='forward_plus'
assert native['forest']['source_physical_collider_recipes']==native['forest']['actual_playable_physical_tree_proxies']==388 and native['forest']['actual_live_collision_bodies']>0 and native['forest']['peak_source_triangles']<=2100000
a.out.write_text(json.dumps({'original_career_terminal_equal':equality,'actual_same_arm_replicates':True,'exact_timed_contact_event_multiset':timed_contacts(trace_a)==timed_contacts(trace_b),'actual_same_arm_contact_event_multiset':True,'exact_timed_contact_count':len(trace_a['contact_history']),'first_trajectory_difference':first_diff,'baseline_trace':trace_a,'candidate_trace':trace_b,'baseline':baseline,'candidate':candidate,'actual_natural_native':native,'actual_natural_headless':headless,'native_alignment':alignment,'native_frames':frames},indent=2))
print('PASS all four actual career trajectory/terminal/timed contacts and native/headless identical source tree solver evidence')
