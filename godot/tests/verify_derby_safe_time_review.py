#!/usr/bin/env python3
"""Strict actual safe-time qualification and released default/negative parity."""
from pathlib import Path
import argparse,hashlib,json

def require(p, summary):
    s=p.read_text()
    if 'SCRIPT ERROR' in s or 'FAIL ' in s or summary not in s: raise ValueError(f'actual test did not pass: {p}')
    return s

def rows(p):
    s=require(p,'LONG TRIALS QA 65 assertions, 0 failures')
    lines=[x for x in s.splitlines() if x.startswith('LONG TRIAL RESULT ')]
    if len(lines)!=7 or sum(json.loads(x[x.index('{'):])['success'] for x in lines)!=6:raise ValueError(f'incomplete real long run set: {p}')
    return lines

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for key in ('published-long','off-long','negative-long','active-review','active-record','off-record','negative-record','intent-audit','terrain-minimum-audit'):
        parser.add_argument('--'+key,type=Path,required=True)
    a=parser.parse_args()
    results=[rows(x) for x in (a.published_long,a.off_long,a.negative_long)]
    if not results[0]==results[1]==results[2]:raise ValueError('published/default/negative actual route results differ')
    if a.off_record.read_bytes()!=a.negative_record.read_bytes():raise ValueError('normal record bytes differ')
    if a.active_record.read_bytes()!=b'[sentinel]\nscore=123\n':raise ValueError('active review prior normal record changed')
    audit=require(a.intent_audit,'INTENT_CHECKS 202 failures 0');terrain=require(a.terrain_minimum_audit,'INTENT_CHECKS 10 failures 0')
    old=[json.loads(x.split(' ',1)[1]) for x in audit.splitlines() if x.startswith('TRIAL_SHOT_ACTUAL ')]
    mins=[r for r in old if r['mode']=='dizzy_derby' and r['variant']=='minimum']
    if len(old)!=18 or len(mins)!=3 or not all(r['result']['success'] and r['result']['dizzy']==0 for r in mins):raise ValueError('original actual launch audit incomplete')
    terrain_rows=[json.loads(x.split(' ',1)[1]) for x in terrain.splitlines() if x.startswith('TRIAL_SHOT_ACTUAL ')]
    if len(terrain_rows)!=1 or not terrain_rows[0]['result']['success'] or terrain_rows[0]['result']['course_revision']!=4:raise ValueError('alternate terrain actual min witness missing')
    text=require(a.active_review,'DERBY TIME QA ')
    if 'failures' not in text.splitlines()[-1] or '0 failures' not in text.splitlines()[-1]:raise ValueError('active final summary failed')
    active=[json.loads(x.split(' ',1)[1]) for x in text.splitlines() if x.startswith('DERBY_TIME_ACTUAL ')]
    slow=[r for r in active if r['label']=='untouched_minimum']; deliberate=[r for r in active if r['label']=='deliberate_safe']; high=[r for r in active if r['label']=='over_power']
    if len(active)!=7 or [r['stage'] for r in slow]!=[1,2,3] or [r['stage'] for r in deliberate]!=[1,2,3] or len(high)!=1:raise ValueError('active actual route coverage incomplete')
    for r in slow:
        if not (r['past_deadline_still_running'] and r['result']['success'] and not r['result']['qualified'] and r['result']['duration_s']>r['result']['qualification_target_s'] and r['button']=='RETRY COURSE'):raise ValueError('slow actual finish/retry semantics incorrect')
    for r in deliberate:
        if not (r['result']['success'] and r['result']['qualified'] and r['result']['duration_s']<=r['result']['qualification_target_s'] and r['button']=='CONTINUE ▶'):raise ValueError('actual qualified route failed')
    if not(high[0]['result']['safety_stop'] and not high[0]['result']['success'] and not high[0]['result']['qualified'] and high[0]['button']=='RETRY COURSE'):raise ValueError('actual safety stop/retry failed')
    if not all(r['result']['points']==r['result']['spins']*100+(100 if r['result']['success'] and not r['result']['safety_stop'] else 0) for r in active):raise ValueError('original physical scoring formula no longer preserved')
    sha=lambda b:hashlib.sha256(b).hexdigest()
    print(json.dumps({'result':'GREEN','published_default_negative_results_sha256':sha('\n'.join(results[0]).encode()),'default_negative_record_sha256':sha(a.off_record.read_bytes()),'active_prior_record_sha256':sha(a.active_record.read_bytes()), 'published_intent_audit_sha256':sha(a.intent_audit.read_bytes()),'varied_terrain_minimum_audit_sha256':sha(a.terrain_minimum_audit.read_bytes()),'active_actual_results':active},indent=2))
if __name__=='__main__':main()
