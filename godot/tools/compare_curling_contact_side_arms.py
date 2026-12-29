#!/usr/bin/env python3
"""Exact physical/source result parity; former strict gate stays RED off."""
import argparse,hashlib,json,pathlib
p=argparse.ArgumentParser();p.add_argument('root',type=pathlib.Path);p.add_argument('--current-stock',required=True,type=pathlib.Path);a=p.parse_args()
q={v:json.loads((a.root/v/'route-proof/scout.json').read_text()) for v in ('stock','positive','negative')};reports={v:json.loads((a.root/v/'route-proof/independent-scout-result.json').read_text()) for v in q}
assert not reports['stock']['candidate_windows'] and reports['positive']['candidate_windows'] and not reports['negative']['candidate_windows']
# Preserve all actual simulation columns; camera projection, camera state and
# camera-only event/instance metadata intentionally excluded, not body data.
def physics(rows):
 return [{**{k:x[k] for k in ('physics_tick','source_state','first_displacement_m','stone_separation_m','shot_clock','scores','time_scale')},**{s:{k:x[s][k] for k in ('id','pose','velocity','angular','speed_mps','frozen','visible')} for s in ('first','second')}} for x in rows]
p0=physics(q['stock']['rows']);assert p0==physics(q['positive']['rows'])==physics(q['negative']['rows'])
old=json.loads(a.current_stock.read_text());assert old['source_commit']=='440c9b90f74aeed8bd1e540b7c3cb5632999c4ed' and old['camera']=='skate'
assert physics(old['rows'])==p0[:-1] and q['stock']['rows'][-1]['source_state']==2
for x in q.values():
 assert x['actual_first_result']==old['actual_first_result'] and x['actual_second_result']==old['actual_second_result'] and x['actual_second_body_entered']==old['actual_second_body_entered']
assert q['stock']['rows']==q['negative']['rows']
# The only intended trace difference is manual camera-selection information.
# Retain exact physical event names, data, trial, and physics tick; exclude
# monotonic wall-time and sequence counters shifted solely by camera events.
def physical_trace(path):
 return [{k:e[k] for k in ('event','trial','physics_tick','data')} for e in map(json.loads,path.read_text().splitlines()) if e['event']!='camera_manual']
t0=physical_trace(a.root/'stock/route-proof/runtime.jsonl')
assert t0==physical_trace(a.root/'positive/route-proof/runtime.jsonl')==physical_trace(a.root/'negative/route-proof/runtime.jsonl')==physical_trace(a.current_stock.parent/'runtime.jsonl')
report={'source_commit':q['positive']['source_commit'],'actual_physics_rows_exact_each':len(p0),'old_current_stock_rolling_rows_exact':len(p0)-1,'actual_natural_result_frame_observed':True,'actual_stock_negative_full_camera_rows_equal':True,'actual_non_camera_source_trace_events_exact':len(t0),'actual_physics_sha256':hashlib.sha256(json.dumps(p0,sort_keys=True,separators=(',',':')).encode()).hexdigest(),'positive_actual_windows':reports['positive']['candidate_windows'],'technical_native':False,'editorial_accepted':False,'public_media_eligible':False};print(json.dumps(report,indent=2));(a.root/'independent-parity.json').write_text(json.dumps(report,indent=2)+'\n')
