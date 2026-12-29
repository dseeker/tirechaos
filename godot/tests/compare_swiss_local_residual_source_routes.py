import json,pathlib,sys
p=pathlib.Path(sys.argv[1]); arms=('stock','positive','negative'); r={a:json.loads((p/a/'report.json').read_text()) for a in arms}; st=r['stock']; keys=('actual_shader','source_support','initial_geometry','final_geometry','source_target_placements','initial_position','actual_rows','actual_row_sha256','events','score_events','actual_local_source_ticks','actual_positive_terrain_manifolds','actual_profile_unchanged')
for a in arms:
 q=r[a];assert q['arm']==a and q['failures']==0 and q['checks']==st['checks'] and not q['actual_native_positive_claim'] and not q['natural_terminal_claim']
 for k in keys:assert q[k]==st[k],(a,k)
assert len(st['actual_rows'])==600 and st['actual_local_source_ticks']>=60 and st['actual_positive_terrain_manifolds']>0
print(json.dumps({'actual_source_fallback_only':True,'exact_three_arm_canonical_rows_and_geometry':True,'row_count_each':600,'checks_each':st['checks'],'actual_local_source_ticks':st['actual_local_source_ticks'],'actual_positive_terrain_manifolds':st['actual_positive_terrain_manifolds'],'row_sha256':st['actual_row_sha256'],'source_target_placements':st['source_target_placements'],'source_support':st['source_support'],'native_positive_claim':False,'natural_terminal_claim':False},indent=2))
