#!/usr/bin/env python3
"""Strict actual Artist cascade goals/records and published rollback parity."""
from pathlib import Path
import argparse
import hashlib
import json


def require(path: Path, summary: str) -> str:
    text=path.read_text()
    if 'SCRIPT ERROR' in text or 'FAIL ' in text or summary not in text:raise ValueError(f'actual test failed: {path}')
    return text


def normal_results(path: Path) -> list[str]:
    text=require(path,'ADVANCED TRIALS QA 189 assertions, 0 failures')
    rows=[line for line in text.splitlines() if line.startswith('RESULT ')]
    if len(rows)!=41:raise ValueError(f'expected original 41 AdvancedTrials real result rows: {path}')
    return rows


def extract(text,prefix):return [json.loads(l[len(prefix):]) for l in text.splitlines() if l.startswith(prefix)]


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for key in ('published-advanced','off-advanced','negative-advanced','active-review','off-baseline','negative-baseline','active-record','off-record','negative-record'):
        p.add_argument('--'+key,type=Path,required=True)
    p.add_argument('--active-record-before-sha256',required=True)
    a=p.parse_args()
    normal=[normal_results(x) for x in (a.published_advanced,a.off_advanced,a.negative_advanced)]
    if not normal[0]==normal[1]==normal[2]:raise ValueError('published/default/negative actual AdvancedTrials result lines differ')
    if a.off_record.read_bytes()!=a.negative_record.read_bytes():raise ValueError('normal score/time record differs with negative override')
    record=hashlib.sha256(a.active_record.read_bytes()).hexdigest()
    if record!=a.active_record_before_sha256:raise ValueError('active optional goal progression changed prior normal record')
    texts=[require(a.active_review,'ARTIST GOALS REVIEW 169 assertions, 0 failures'),require(a.off_baseline,'ARTIST GOAL BASELINE 42 assertions, 0 failures'),require(a.negative_baseline,'ARTIST GOAL BASELINE 42 assertions, 0 failures')]
    common=[[s for s in t.splitlines() if s.startswith('ARTIST_LAYOUT_COMMON ')] for t in texts]
    if any(len(x)!=5 for x in common) or not common[0]==common[1]==common[2]:raise ValueError('actual physical course or real props changed')
    baseline=[[s for s in t.splitlines() if s.startswith('ARTIST_REVIEW_ACTUAL ')] for t in texts[1:]]
    if any(len(x)!=5 for x in baseline) or baseline[0]!=baseline[1]:raise ValueError('historical default/negative actual zero-contact progression differs')
    active=extract(texts[0],'ARTIST_REVIEW_ACTUAL ')
    successes=[x for x in active if x['result']['goal_met']]
    misses=[x for x in active if not x['result']['goal_met']]
    if len(active)!=18 or len(successes)!=5 or len(misses)!=13 or [x['stage'] for x in successes]!=[1,2,3,4,5]:raise ValueError('actual five qualifying physical routes and 13 zero/partial goals not witnessed')
    for x in active:
        r=x['result'];qualifies=r['objects']>=r['goal_objects'] and r['chain_depth']>=r['goal_depth'] and r['objects']>r['direct']
        if r['goal_met']!=qualifies or r['success']!=qualifies or not r['recordless'] or not x['body_finite']:raise ValueError('qualification does not agree with real measured chain/recordless state')
    if sum(x['result']['points'] for x in active)!=active[-1]['result']['score'] or not any(x['result']['points']>0 for x in misses):raise ValueError('genuine partial points not conserved')
    print(json.dumps({'result':'GREEN','published_default_negative_results_sha256':hashlib.sha256('\n'.join(normal[0]).encode()).hexdigest(),'default_negative_record_sha256':hashlib.sha256(a.off_record.read_bytes()).hexdigest(),'active_prior_record_sha256':record,'common_physical_layout_sha256':hashlib.sha256('\n'.join(common[0]).encode()).hexdigest(),'baseline_zero_rows_sha256':hashlib.sha256('\n'.join(baseline[0]).encode()).hexdigest(),'actual_18_launch_results':active},indent=2))

if __name__=='__main__':main()
