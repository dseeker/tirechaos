#!/usr/bin/env python3
"""Compare independently recorded real physical actors across stock/positive/negative."""
import argparse,hashlib,json,pathlib
p=argparse.ArgumentParser();p.add_argument('root',type=pathlib.Path);a=p.parse_args()
q={k:json.loads((a.root/k/'report.json').read_text()) for k in ('stock','positive','negative')}
s,b,n=(q[k] for k in q)
assert not s['positive'] and b['positive'] and not n['positive']
assert all(x['headless'] and not x['editorial_accepted'] and x['failures']==0 for x in q.values())
assert s['source_candidate_commit']==b['source_candidate_commit']==n['source_candidate_commit']
assert s['camera_switch_physics']==b['camera_switch_physics']==n['camera_switch_physics']
assert len(s['rows'])==len(b['rows'])==len(n['rows'])==150
assert [x['physics'] for x in s['rows']]==[x['physics'] for x in b['rows']]==[x['physics'] for x in n['rows']]
assert s['rows']==n['rows'] # exact ordinary camera view when explicit negative wins
for event in ('actual_direct_hit','actual_crate_destruction'):
    compare=lambda x:{k:v for k,v in x[event].items() if k!='monotonic_usec'}
    assert compare(s)==compare(b)==compare(n)
assert b['metrics']['serials_count']==1 and b['metrics']['formation_stable_frames']>=145 and b['metrics']['three_tire_frames']>=30 and b['metrics']['projected_moving_fragment_frames']>=8 and b['metrics']['actual_hit_group_distance_m']<=10
for k,v in q.items():assert hashlib.sha256((a.root/k/'runtime.jsonl').read_bytes()).hexdigest()==v['trace_sha256']
o={'physical_camera_parity_pass':True,'native_rendered':False,'editorial_accepted':False,'exact_actual_all_active_pose_velocity_target_fragment_score_rows':150,'actual_first_hit':b['actual_direct_hit'],'actual_crate_destruction':b['actual_crate_destruction'],'positive_group_metrics':b['metrics'],'stock_negative_camera_equal':True}
(a.root/'independent-verification.json').write_text(json.dumps(o,indent=2)+'\n');print(json.dumps(o,indent=2))
