#!/usr/bin/env python3
"""Actual combined source tree physics and localized visual root seating review."""
import argparse,json,pathlib,hashlib
from collections import Counter
p=argparse.ArgumentParser();p.add_argument('--arms',type=pathlib.Path,required=True);p.add_argument('--out',type=pathlib.Path,required=True);a=p.parse_args()
def rows(arm,file,marker):
 p=a.arms/('highland-combined-root-'+arm)/file
 return [json.loads(l.split(marker,1)[1]) for l in p.read_text().splitlines() if marker in l and l.split(marker,1)[1].startswith('{')]
def timed_contacts(trace):return Counter(json.dumps(x,sort_keys=True,separators=(',',':')) for x in trace['contact_history'])
all_terminal=[];all_trace=[]
for arm in ('baseline','candidate'):
 for replicate in (1,2):
  all_terminal.append(rows(arm,f'headless-{replicate}.log','HIGHLAND PLAYABLE CAREER ')[0])
  all_trace.append(rows(arm,f'headless-{replicate}.log','HIGHLAND CAREER TRACE ')[0])
assert all(t==all_terminal[0] for t in all_terminal),all_terminal
t=all_terminal[0]
assert t['physics_frames']==8424 and abs(t['path_m']-642.651789253141)<1e-6 and t['score']==3133 and not t['actual_source_tree_contacts']
assert all(r['trajectory']==all_trace[0]['trajectory'] and timed_contacts(r)==timed_contacts(all_trace[0]) and r['final_forest']['activations']==0 for r in all_trace)
natural=[]
for arm in ('baseline','candidate'):
 for file in ('natural-headless.log','render.log'):
  n=rows(arm,file,'HIGHLAND TREE NATURAL RESULT ')[0]
  natural.append(n)
  assert n['ok'] and n['actual_contact'] and n['solver_hit']['evidence_ns']>0 and n['forest']['source_physical_collider_recipes']==388 and n['forest']['peak_source_triangles']<=2100000
for n in natural:
 for k in ('id','source_tree_root','start','initial','tire_end','path_m','score','solver_hit','actual_contact_signals'):assert n[k]==natural[0][k],(k,n[k],natural[0][k])
frames_a=rows('baseline','render.log','HIGHLAND SOURCE TREE FRAME ')
frames_b=rows('candidate','render.log','HIGHLAND SOURCE TREE FRAME ')
assert len(frames_a)==len(frames_b)==3
for x,y in zip(frames_a,frames_b):
 assert x==y,(x,y)
assert frames_a[1]['tire']==frames_a[2]['tire'] and frames_a[1]['velocity']==frames_a[2]['velocity'] and frames_a[1]['time']==frames_a[2]['time']
root_a=rows('baseline','render.log','HIGHLAND ROOT SCENE ALIGNMENT ')[0]
root_b=rows('candidate','render.log','HIGHLAND ROOT SCENE ALIGNMENT ')[0]
for k in ('id','source_model','source_height','actual_same_tree_root','paused_legal_tire','time','velocity','score'):assert root_a[k]==root_b[k],(k,root_a[k],root_b[k])
assert not root_a['candidate'] and root_b['candidate']
assert root_a['source_tree_native_mesh_pose'] and root_b['source_tree_native_mesh_pose']
assert root_a['source_root_visual_gap_m']>1.4 and abs(root_b['source_root_visual_gap_m'])<.01
assert root_a['actual_base_visual_triangles']==984800 and root_b['actual_base_visual_triangles']==1011531
assert root_b['root_relief']['actual_meshes']==25 and root_b['root_relief']['additional_triangles']==26731 and root_b['root_relief']['max_perimeter_error_m']<.0002
for label in ('01-legal-ready','02-actual-source-trunk-impact'):
    assert hashlib.sha256((a.arms/'highland-combined-root-baseline'/(label+'.png')).read_bytes()).digest()==hashlib.sha256((a.arms/'highland-combined-root-candidate'/(label+'.png')).read_bytes()).digest()
assert hashlib.sha256((a.arms/'highland-combined-root-baseline'/'03-source-root-seat-inspection.png').read_bytes()).digest()!=hashlib.sha256((a.arms/'highland-combined-root-candidate'/'03-source-root-seat-inspection.png').read_bytes()).digest()
result={'exact_unchanged_contact_png_bytes':True,'exact_prior_legal_terminal_all_four':True,'exact_same_timed_contact_multisets':True,'actual_prior_terminal':t,'actual_trajectory_samples':len(all_trace[0]['trajectory']),'actual_natural_source_hit_all_four':True,'actual_native_natural':natural[1],'baseline_root_native':root_a,'candidate_root_native':root_b,'exact_matched_native_frames':frames_a,'source_relief_no_physics_changes':True}
a.out.write_text(json.dumps(result,indent=2))
print('PASS exact old career replicate and real source-tree contact; actual native source root gap reduced:',root_a['source_root_visual_gap_m'],'→',root_b['source_root_visual_gap_m'])
