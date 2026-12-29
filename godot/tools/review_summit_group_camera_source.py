#!/usr/bin/env python3
"""Read-only numerical review of actual natural source scout; no projected camera or renderer changes."""
import argparse,hashlib,json,math,pathlib,statistics
p=argparse.ArgumentParser();p.add_argument('scout',type=pathlib.Path);p.add_argument('--out',type=pathlib.Path,required=True)
a=p.parse_args();q=json.loads(a.scout.read_text());assert q['source_commit']=='440c9b90f74aeed8bd1e540b7c3cb5632999c4ed' and q['actual_natural_result']
# Prospective explicit user C selection at first sample after source front
# advances +9m. No hit/target/score lookup participates in selection.
row=next(r for r in q['rows'] if r['front']>=9)
def centroid(g):return [sum(t['position'][i] for t in g)/len(g) for i in range(3)]
actors=[t for t in row['all_active_moving'] if t['speed_mps']>=8]
candidates=[]
for t in actors:
    g=[x for x in actors if math.dist(t['position'],x['position'])<=16]
    if len(g)<3:continue
    center=centroid(g)
    if not row['front']-110<=center[0]<=row['front']+40:continue
    median=statistics.median(x['speed_mps'] for x in g)
    candidates.append((len(g)*median,len(g),median,t['id'],g,center))
best=max(candidates,key=lambda g:g[:4]);members={t['id'] for t in best[4]}
samples=[]
for r in q['rows']:
    if not row['elapsed']<=r['elapsed']<=row['elapsed']+5:continue
    g=[x for x in r['all_active_moving'] if x['id'] in members];c=centroid(g)
    samples.append({'tick':r['tick'],'elapsed':r['elapsed'],'members':len(g),'centroid':c,'radius_m':max(math.dist(x['position'],c) for x in g),'max_speed_mps':max(x['speed_mps'] for x in g)})
# Separate after-the-fact evaluation against actual source physical events.
actual=[]
for e in q['events']:
    if e['event']!='target_hit' or not e['data'].get('direct') or e['data']['speed']<20:continue
    if not any(x['event'] in ['crate_fractured','barrel_burst'] and x['data']['target']==e['data']['target'] and abs(x['physics_tick']-e['physics_tick'])<=2 for x in q['events']):continue
    if not samples[0]['tick']<=e['physics_tick']<=samples[-1]['tick']:continue
    near=min(samples,key=lambda s:abs(s['tick']-e['physics_tick']))
    actual.append({'actual_hit':e,'nearest_group_sample':near,'hit_distance_from_group_centroid_m':math.dist(e['data']['position'],near['centroid'])})
result={'source_commit':q['source_commit'],'actual_scout_sha256':hashlib.sha256(a.scout.read_bytes()).hexdigest(),'offline_only':True,'native_rendered':False,'camera_runtime_implemented':False,'editorial_accepted':False,'selection_definition':'Manual C at first sampled natural front >=9m; local moving groups 16m, min3, median speed*count, center within -110/+40m source front; no target or hit selection','selection_tick':row['tick'],'selection_elapsed':row['elapsed'],'actual_source_front':row['front'],'selected_member_ids':sorted(members),'initial_centroid':best[-1],'initial_median_speed_mps':best[2],'sampled_peak_member_speed_mps':max(x['max_speed_mps'] for x in samples),'actual_after_selection_hits':actual,'group_samples':samples}
a.out.write_text(json.dumps(result,indent=2)+'\n');print({k:v for k,v in result.items() if k!='group_samples'})
