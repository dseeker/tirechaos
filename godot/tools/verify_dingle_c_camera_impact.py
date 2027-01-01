#!/usr/bin/env python3
"""Independent actual source contact/camera checks. No event or pose synthesis."""
import argparse, json, math
from pathlib import Path

def jsonl(path):
    return [json.loads(s) for s in Path(path).read_text().splitlines() if s]
def route(path):
    rows=[json.loads(s.removeprefix('DINGLE_C_CAMERA_IMPACT_ROUTE ')) for s in Path(path).read_text().splitlines() if s.startswith('DINGLE_C_CAMERA_IMPACT_ROUTE ')]
    if len(rows)!=1: raise ValueError('missing or duplicate actual terminal route')
    return rows[0]

p=argparse.ArgumentParser()
p.add_argument('log')
p.add_argument('trace')
p.add_argument('render')
p.add_argument('fragment')
a=p.parse_args()
r=route(a.log);events=jsonl(a.trace);render=jsonl(a.render);fragment=jsonl(a.fragment)
checks={}
def test(name, ok):checks[name]=bool(ok)
def by(event):return [x for x in events if x['event']==event]
launch=by('launch');first=by('first_career_impact_feedback')
test('actual original driver complete and passed',r['failures']==0 and r['checks']>0)
test('one genuine original legal launch',len(launch)==1 and launch[0]['data']['career_tire_id']=='child_bike' and launch[0]['data']['speed']==12)
test('one genuine original first direct cue',len(first)==1)
if len(launch)==1 and len(first)==1:
    f=first[0];d=f['data'];tid=d['target'];t=f['physics_tick']
    test('actual source direct newly credited C contact',tid.startswith('B0-DINGLE-') and d['direct'] and d['new_scored_hit'] and d['relative_speed_mps']>0 and d['impulse_ns']>0 and d['relative_energy_j']>0 and d['actual_tire_mass_kg']>0)
    test('real opening first impact <=2.5s',0<=(t-launch[0]['physics_tick'])/120<=2.5)
    hit=[x for x in by('career_hit') if x['data']['target']==tid and x['physics_tick']==t]
    source=[x for x in events if x['event'] in ('career_moving_prop_impact','career_light_carton_impact') and x['data']['target']==tid and x['data'].get('direct',False) and x['physics_tick']==t]
    test('exact same actual source solver target/evidence/impulse',len(hit)==1 and any(x['data'].get('evidence_type')==d['evidence_type'] and math.isclose(x['data'].get('impact_impulse_ns',x['data'].get('impulse_ns',-1)),d['impulse_ns'],abs_tol=1e-10,rel_tol=1e-10) for x in source) and hit[0]['data']['evidence_type']==d['evidence_type'])
    enter=[x for x in by('impact_cinematic_enter') if x['data'].get('first_career_contact') and x['data']['id']==tid and x['physics_tick']==t]
    exits=[x for x in by('impact_cinematic_exit') if x['physics_tick']>t]
    test('actual matching timed enter and exit',len(enter)==1 and bool(exits) and math.isclose(enter[0]['data']['duration_real_s'],d['duration_real_s'],abs_tol=1e-6) and math.isclose(exits[0]['data']['elapsed_real_s'],d['duration_real_s'],abs_tol=.02))
    test('original actual ledger contains first target',tid in r['final']['ledger'])
else:
    for name in ('actual source direct newly credited C contact','real opening first impact <=2.5s','exact same actual source solver target/evidence/impulse','actual matching timed enter and exit','original actual ledger contains first target'):test(name,False)
test('actual route observed cue and returned to physical Skate',r['final']['actual_first_cue_seen'] and r['final']['actual_skate_return_seen'] and 190<=r['final']['actual_cue_ticks']<=202)
test('raw original render sidecar actual initial/final lifecycle',bool(render) and render[0]['event'] in ('actual_camera_render_start','session_start') and render[-1]['event'] in ('actual_camera_render_end','session_end'))
raw=[x for x in render if x['event']=='actual_camera_render']
test('raw actual render ordinals contiguous',bool(raw) and [x['render_ordinal'] for x in raw]==list(range(1,len(raw)+1)))
paired=[x for x in raw if x.get('actual_render_close_pair_projection',{}).get('pair_required')]
hand=[x for x in raw if x.get('actual_render_close_pair_projection',{}).get('applicable') and not x['actual_render_close_pair_projection']['pair_required']]
test('actual processed pair/intentional tire handoff both visible',bool(paired) and bool(hand) and all(x['actual_render_close_pair_projection']['whole_pair_clear'] and x['actual_render_close_pair_projection']['whole_target_clear'] and x['actual_render_close_pair_projection']['whole_tire_clear'] and x['actual_render_close_pair_projection']['actual_target_point_count']>0 for x in paired) and all(x['actual_render_close_pair_projection']['whole_tire_clear'] for x in hand))
test('all actual interpolated source camera safety, one current proxy',bool(raw) and all(x['actual_render_current'] and not x['actual_owner_current'] and (not x['actual_render_clearance']['applicable'] or (x['actual_render_clearance']['sphere_clear'] and x['actual_render_clearance']['envelope_clear'])) and not x['actual_render_safety_fallback'] for x in raw))
test('raw fragment arrival sidecar retained',len(fragment)>=2 and fragment[0]['event']=='session_start' and fragment[-1]['event']=='session_end')
print(json.dumps({'checks':checks,'valid':all(checks.values()),'actual_render_rows':len(raw),'actual_paired_render_rows':len(paired),'actual_handoff_render_rows':len(hand),'actual_score':r['final']['score'],'native_pixels':'separate, not qualified by headless receipt'},indent=2))
raise SystemExit(0 if all(checks.values()) else 1)
