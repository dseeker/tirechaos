#!/usr/bin/env python3
"""Strict real Bowling overlap/zero-contact scoring proof and rollback parity."""
from pathlib import Path
import argparse
import hashlib
import json


def require(path: Path, summary: str) -> str:
    text=path.read_text()
    if 'SCRIPT ERROR' in text or 'FAIL ' in text or summary not in text:raise ValueError(f'actual test failed: {path}')
    return text


def normal_results(path: Path) -> list[str]:
    text=require(path,'TIRE TRIALS QA 60 assertions, 0 failures')
    rows=[line for line in text.splitlines() if line.startswith('RESULT ')]
    if len(rows)!=19:raise ValueError(f'expected original 19 actual Bowling/Curling physical results: {path}')
    return rows


def extract(text,prefix):return [json.loads(l[len(prefix):]) for l in text.splitlines() if l.startswith(prefix)]


def fingerprint(row):
    f=row['first_pin_pair']
    return dict(rack=row['rack'],input=row['input'],launch_clock=row['launch_clock'],diameter=row['collider_diameter_m'],gap=row['pin_gap_m'],xmax=row['tire_max_x'],min_pin_x=row['min_pin_x'],direct=row['tire_pin_direct_count'],pair_count=len(row['pin_pin_pairs']),first_pair_elapsed=f.get('elapsed'),first_pair_tire_x=f.get('tire_x'),result=row['result'])


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for key in ('published-trials','off-trials','negative-trials','active-review','off-baseline','negative-baseline','active-record'):
        p.add_argument('--'+key,type=Path,required=True)
    p.add_argument('--active-record-before-sha256',required=True)
    a=p.parse_args()
    normal=[normal_results(x) for x in (a.published_trials,a.off_trials,a.negative_trials)]
    if not normal[0]==normal[1]==normal[2]:raise ValueError('published/default/negative Bowling and Curling physical result lines differ')
    record=hashlib.sha256(a.active_record.read_bytes()).hexdigest()
    if record!=a.active_record_before_sha256:raise ValueError('active experimental run changed prior ordinary record')
    base=[extract(require(path,'BOWLING RACK BASELINE 14 assertions, 0 failures'),'BOWLING_REVIEW_ACTUAL ') for path in (a.off_baseline,a.negative_baseline)]
    if any(len(x)!=2 for x in base) or [fingerprint(x) for x in base[0]]!=[fingerprint(x) for x in base[1]]:raise ValueError('historical same-phase default/negative physical witness differs')
    active_text=require(a.active_review,'BOWLING RACK REVIEW 106 assertions, 0 failures');active=extract(active_text,'BOWLING_REVIEW_ACTUAL ');sweeps=extract(active_text,'BOWLING_SWEEP_ACTUAL ')
    min_rows=[x for x in active if x['label']=='same_phase_minimum']
    if len(min_rows)!=2 or len(sweeps)!=5:raise ValueError('expected two exact same-phase active rows and all five physical sweep samples')
    for old,new in zip(base[0],min_rows):
        if old['rack']!=new['rack'] or any(old[k]!=new[k] for k in ('input','launch_clock','collider_diameter_m','tire_max_x','min_pin_x','tire_pin_direct_count')):raise ValueError('same-phase actual legal input, tire and pin deck coordinate mismatch')
        if not (old['tire_pin_direct_count']==0 and old['tire_max_x']<old['min_pin_x'] and old['pin_gap_m']<old['collider_diameter_m'] and len(old['pin_pin_pairs'])>0 and old['result']['pins']==7 and old['result']['points']==70):raise ValueError('old free-score actual overlap evidence absent')
        if not (new['pin_gap_m']>new['collider_diameter_m'] and new['tire_pin_direct_count']==0 and not new['pin_pin_pairs'] and new['result']['pins']==new['result']['points']==0):raise ValueError('active legal miss no longer correct')
    if any(s['min_gap']<.529 or abs(s['sway_max']-s['authored_amplitude'])>.003 or abs(s['sway_min']+s['authored_amplitude'])>.003 for s in sweeps):raise ValueError('full-cycle correct spacing or original movement amplitude failed')
    strikes=[x for x in active if x['label']=='aligned_moving_rack'];misses=[x for x in active if x['label']=='wrong_side_moving_rack'];spares=[x for x in active if x['label']=='spare_real_second' and x['result']['spare']]
    if len(strikes)!=2 or any(not x['result']['strike'] or x['result']['points']!=300 or not x['tire_pin_direct_count'] for x in strikes) or len(misses)!=2 or any(x['result']['pins'] or x['tire_pin_direct_count'] for x in misses) or not spares:raise ValueError('actual intentional moving-rack strike/spare/miss evidence missing')
    print(json.dumps({'result':'GREEN','published_default_negative_results_sha256':hashlib.sha256('\n'.join(normal[0]).encode()).hexdigest(),'active_prior_record_sha256':record,'same_phase_before':[fingerprint(x) for x in base[0]],'same_phase_after':[fingerprint(x) for x in min_rows],'actual_sweeps':sweeps,'actual_legal_strikes':strikes,'actual_legal_spares':spares,'actual_wrong_side_misses':misses},indent=2))

if __name__=='__main__':main()
