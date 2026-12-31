#!/usr/bin/env python3
"""Independent, fail-closed regression gate for Irish starter; no synthetic hits.

Input directory contains separate fresh profiles named h-45,h-25,h-10,h0,h10,h25,h45;
actual Godot driver logs + trace.jsonl. Stock/negative arms may be supplied separately.
This verifies solver/event evidence, not visual/photo quality or physical GPU.
"""
from __future__ import annotations
import argparse,hashlib,json,math,pathlib,sys
HEADINGS=(-45,-25,-10,0,10,25,45)
PHYSICAL_TYPES={'solver_manifold'}
# Current exact code's scored contacts are corroborated by the actual runtime type;
# approach-energy or non-contact score events may be recorded but are never a hit.
CONTACT_EVENTS={'career_light_carton_impact','career_moving_prop_impact','career_finite_prop_impact','wildlife_momentum','scenery_contact','terrain_deflection','irish_yielding_prop_impact'}

def read_arm(root,heading):
    p=root/f'h{heading}'
    def require(ok,label):
        if not ok: raise ValueError(f'{p.name} {label}')
    require((p/'exit').read_text().strip()=='0','actual driver failed')
    log=(p/'run.log').read_text(errors='replace')
    require(not any(x in log for x in ('SCRIPT ERROR:','Parse Error:','Invalid call.','Invalid access to property','ERROR: Method/function failed')),'runtime error')
    rows=[json.loads(line.split('IRISH_FIRST_RUN_ROUTE ',1)[1]) for line in log.splitlines() if line.startswith('IRISH_FIRST_RUN_ROUTE ')]
    require(len(rows)==1,'missing or duplicate actual driver summary')
    record=rows[0]; require(record['heading']==heading and record['failures']==0,'driver identity/checks')
    require(record['save_before']=='absent','not isolated profile')
    require(math.isclose(record['default_power_mps'],12,abs_tol=1e-4),'default power was changed')
    trace=[json.loads(line) for line in (p/'trace.jsonl').read_text().splitlines() if line.strip()]
    require(trace and trace[0]['event']=='session_start' and trace[-1]['event']=='session_end','missing actual trace boundary')
    require(all(x['seq']==i+1 for i,x in enumerate(trace)),'trace sequence gap')
    require(all(a['physics_tick']<=b['physics_tick'] for a,b in zip(trace,trace[1:])),'clock reversed')
    launches=[x for x in trace if x['event']=='launch'];require(len(launches)==1,'not one actual launch')
    launch=launches[0];d=launch['data'];hz=record['physics_hz'];tick=launch['physics_tick']
    require(hz==120 and trace[0]['data']['physics_hz']==hz,'wrong physics rate')
    require(d['stage']==0 and d['career_mode']==0 and d['career_tire_id']=='child_bike','wrong stage/mode/tire')
    require(math.isclose(d['speed'],12,abs_tol=1e-4) and math.isclose(math.degrees(d['aim']),heading,abs_tol=.01),'actual launch differs')
    real_window=[x for x in trace if tick<=x['physics_tick']<=tick+10*hz+1]
    hits=[x for x in real_window if x['event']=='career_hit']; ids=[x['data']['target'] for x in hits]
    require(len(ids)==len(set(ids)) and set(ids)==set(record['ledger']),'hit ledger mismatch/duplicates')
    physical=[]
    for x in hits:
        h=x['data']; require(h['evidence_ns']>0 and h['speed_mps']>=1.2,'bad hit measurement')
        if h['evidence_type'] in PHYSICAL_TYPES:
            # Independently corroborate the credited hit with a real same-target
            # direct physical contact event, not an approach estimate.
            witnesses=[w for w in real_window if w['event'] in CONTACT_EVENTS and abs(w['physics_tick']-x['physics_tick'])<=1 and w['data'].get('target')==h['target'] and w['data'].get('evidence_type',w['data'].get('contact_evidence'))=='solver_manifold' and w['data'].get('direct',False) is True]
            require(bool(witnesses),f'no exact solver contact witness for {h["target"]}')
            physical.append(x)
        # No inflation: only known solver-confirmed evidence counts toward gate.
    observations=record['observations'];require(observations[0]['step']==0,'missing launch geometry')
    require(all(b['step']>a['step'] and b['game_s']>=a['game_s'] for a,b in zip(observations,observations[1:])),'bad solver sample order')
    require(all(math.isfinite(z) for o in observations for z in o['position']+o['velocity']),'nonfinite observation')
    start=record['start_position'];require(math.dist(start,observations[0]['position'])<.001,'launch relocation')
    valid=[o for o in observations if o['solver_s']>=.5 and math.hypot(o['velocity'][0],o['velocity'][2])>=2.0]
    def angle(o):return math.degrees(math.atan2(o['velocity'][2],o['velocity'][0]))
    def turn(o):return abs((angle(o)-heading+180)%360-180)
    maxturn=max(map(turn,valid),default=0)
    speeds=[o['speed_mps'] for o in valid]
    speed_changes=max((abs(a['speed_mps']-b['speed_mps']) for a,b in zip(observations,observations[1:])),default=0)
    cinematics=[x for x in real_window if x['event']=='impact_cinematic_enter']
    first_cinematic=None
    material_fx=[x for x in real_window if x['event']=='impact_spectacle' and x['data'].get('visual_only') is True]
    for x in cinematics:
        ident=x['data'].get('id');t=x['physics_tick']
        if not x['data'].get('first_career_contact') or not any(abs(t-h['physics_tick'])<=1 and ident==h['data']['target'] for h in physical):continue
        cue=[q for q in real_window if q['event']=='first_career_impact_feedback' and q['physics_tick']==t and q['data'].get('target')==ident and q['data'].get('direct') is True and q['data'].get('new_scored_hit') is True]
        fx=[q for q in material_fx if q['physics_tick']==t and q['data'].get('first_career_feedback') is True]
        samples=[q['data'] for q in real_window if q['event']=='impact_cinematic_sample' and q['data'].get('id')==ident and q['data'].get('first_career_contact')]
        exits=[q['data'] for q in real_window if q['event']=='impact_cinematic_exit' and q['physics_tick']>t and q['data'].get('reason')=='complete']
        camera_span=max((math.dist(a['position'],b['position']) for a in samples for b in samples),default=0)
        has_return=bool(exits) and math.isclose(exits[0]['elapsed_real_s'],x['data']['duration_real_s'],abs_tol=.03)
        first_cinematic={'time_s':(t-tick)/hz,'duration_real_s':x['data'].get('duration_real_s'),'id':ident,'actual_cue':bool(cue),'actual_same_tick_material_fx':bool(fx),'camera_span_m':camera_span,'paired_samples':sum(q.get('both_framed',False) and q.get('paired',False) for q in samples),'completed_return':has_return};break
    layout_rows=[x['data'] for x in trace if x['event']=='irish_starter_playfield']
    require(len(layout_rows)<=1,'multiple dynamic playfield builds')
    layout=layout_rows[0] if layout_rows else None
    if layout:
        require(layout.get('placement_static') is True,'not authored static placement')
    layout_sha=hashlib.sha256(json.dumps(layout,sort_keys=True,separators=(',',':'),allow_nan=False).encode()).hexdigest() if layout else None
    return {'heading':heading,'duration_solver_s':observations[-1]['solver_s'],'duration_game_s':observations[-1]['game_s'],'state':record['state'],'all_hit_ids':ids,'physical_hit_ids':[x['data']['target'] for x in physical],'physical_hit_times_s':[(x['physics_tick']-tick)/hz for x in physical],'contact_events':{k:sum(x['event']==k for x in real_window) for k in sorted(CONTACT_EVENTS)},'max_heading_change_deg':maxturn,'speed_span_mps':max(speeds,default=0)-min(speeds,default=0),'max_sample_speed_change_mps':speed_changes,'end_position':observations[-1]['position'],'start_position':start,'score':record['score'],'first_cinematic':first_cinematic,'material_fx_count':len(material_fx),'save_after':record['save_after'],'layout_sha256':layout_sha,'layout_count':len(layout.get('accepted',[]))+len(layout.get('fan_accepted',[])) if layout else 0}

def main():
    ap=argparse.ArgumentParser();ap.add_argument('directory',type=pathlib.Path);ap.add_argument('--diagnostic',action='store_true');ap.add_argument('--output',type=pathlib.Path);args=ap.parse_args()
    reports=[];errors=[]
    for h in HEADINGS:
        try:reports.append(read_arm(args.directory,h))
        except (ValueError,KeyError,OSError,json.JSONDecodeError) as e:errors.append(str(e))
    gate={}
    if len(reports)==7:
        default=next(r for r in reports if r['heading']==0)
        gate={
            'default_first_contact_by_2_5s':bool(default['physical_hit_times_s']) and default['physical_hit_times_s'][0]<=2.5,
            'default_two_unique_solver_hits_by_10s':len(default['physical_hit_ids'])>=2,
            'four_of_seven_first_contact_by_4s':sum(bool(r['physical_hit_times_s']) and r['physical_hit_times_s'][0]<=4 for r in reports)>=4,
            'three_of_seven_two_solver_hits':sum(len(r['physical_hit_ids'])>=2 for r in reports)>=3,
            'real_route_variation_default_and_others':default['max_heading_change_deg']>=8 and sum(r['max_heading_change_deg']>=12 for r in reports)>=3,
            'not_hard_walled':sum(r['duration_solver_s']>=6 for r in reports)>=5,
            'default_speed_changes':default['speed_span_mps']>=2 and default['max_sample_speed_change_mps']>=.75,
            'default_real_hit_cinematic_and_material_fx':default['first_cinematic'] is not None and default['first_cinematic']['actual_cue'] and default['first_cinematic']['actual_same_tick_material_fx'] and default['first_cinematic']['paired_samples']>=3 and default['first_cinematic']['camera_span_m']>=.5 and default['first_cinematic']['completed_return'],
            'same_static_layout_all_aims':default['layout_sha256'] is not None and len({r['layout_sha256'] for r in reports})==1 and default['layout_count']>=28,
            'branching_endpoints':max(math.hypot(a['end_position'][0]-b['end_position'][0],a['end_position'][2]-b['end_position'][2]) for a in reports for b in reports)>=15,
        }
    result={'strict_pass':not errors and bool(gate) and all(gate.values()),'diagnostic_only':args.diagnostic,'errors':errors,'gates':gate,'routes':reports}
    data=json.dumps(result,indent=2,allow_nan=False);print(data)
    if args.output:args.output.write_text(data+'\n')
    return 0 if args.diagnostic or result['strict_pass'] else 1
if __name__=='__main__':sys.exit(main())
