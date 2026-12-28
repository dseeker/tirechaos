#!/usr/bin/env python3
"""Strict actual eight-stage Ring landing progression and rollback physics/records."""
from pathlib import Path
import argparse,hashlib,json

def require(p, summary):
    s=p.read_text()
    if 'SCRIPT ERROR' in s or 'FAIL ' in s or summary not in s:raise ValueError(f'actual test failed: {p}')
    return s

def lines(p,summary,prefix,count):
    s=require(p,summary);r=[x for x in s.splitlines() if x.startswith(prefix)]
    if len(r)!=count:raise ValueError(f'actual result coverage incorrect: {p}')
    return r

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for key in ('published-advanced','off-advanced','negative-advanced','published-manual','active-manual','off-manual','negative-manual','active-review','off-minimum','negative-minimum','active-record','off-record','negative-record'):
        p.add_argument('--'+key,type=Path,required=True)
    a=p.parse_args()
    adv=[lines(x,'ADVANCED TRIALS QA 189 assertions, 0 failures','RESULT ',41) for x in (a.published_advanced,a.off_advanced,a.negative_advanced)]
    if not adv[0]==adv[1]==adv[2]:raise ValueError('published/default/negative actual AdvancedTrials results differ')
    man=[lines(x,'MANUAL RING QA 18/18','RING ACTUAL STAGE ',8) for x in (a.published_manual,a.active_manual,a.off_manual,a.negative_manual)]
    if not man[0]==man[1]==man[2]==man[3]:raise ValueError('actual published/all feature arms manual Ring results differ')
    mrows=[json.loads(x.split(' result=',1)[1]) for x in man[0]]
    if not all(r['landed'] and r['combo']==i+1 and r['points']==(i+1)*100 for i,r in enumerate(mrows)) or mrows[-1]['score']!=3600:raise ValueError('uninterrupted real combo scoring incorrect')
    if a.off_record.read_bytes()!=a.negative_record.read_bytes():raise ValueError('ordinary score/time record differs under negative')
    if a.active_record.read_bytes()!=b'[sentinel]\nscore=123\n':raise ValueError('active optional mode changed prior record')
    baseline=[lines(x,'RING BASELINE minimum miss eight-stage old progression failures 0','RING_BASELINE_ACTUAL ',8) for x in (a.off_minimum,a.negative_minimum)]
    if baseline[0]!=baseline[1]:raise ValueError('legacy finite-time real miss behavior changed under negative')
    legacy=[json.loads(x.split(' ',1)[1]) for x in baseline[0]]
    if any(r['result']['landed'] or r['result']['points'] or r['button']!='CONTINUE ▶' for r in legacy):raise ValueError('old finite attempt behavior no longer preserved')
    active=[json.loads(x.split(' ',1)[1]) for x in lines(a.active_review,'RING LANDING GOAL QA 142 assertions, 0 failures','RING_GOAL_ACTUAL ',16)]
    missed=[r for r in active if r['label']=='untouched_minimum'];land=[r for r in active if r['label']=='deliberate_timed']
    if [r['stage'] for r in missed]!=list(range(1,9)) or [r['stage'] for r in land]!=list(range(1,9)):raise ValueError('all 8 minimum misses and real landings not witnessed')
    if any(r['result']['landed'] or r['result']['points']!=0 or r['button']!='RETRY TOSS' or r['input']!=[2.,0.,20.] for r in missed):raise ValueError('actual minimum misses did not retry')
    if any(not r['result']['landed'] or r['result']['points']!=100 or r['result']['combo']!=1 or r['button']!='CONTINUE ▶' or r['actual_ring_hold']<=.28 or r['result']['distance']>r['result']['target_radius'] or r['result']['flatness']<=.88 for r in land):raise ValueError('real timed physical pole landings or original scoring wrong')
    if active[-1]['result']['score']!=800 or not all(0.<r['result']['duration_s']<12.1 for r in active):raise ValueError('natural finite duration or earned score wrong')
    sha=lambda b:hashlib.sha256(b).hexdigest()
    print(json.dumps({'result':'GREEN','published_default_negative_advanced_result_sha256':sha('\n'.join(adv[0]).encode()),'published_all_arms_manual_result_sha256':sha('\n'.join(man[0]).encode()),'default_negative_record_sha256':sha(a.off_record.read_bytes()),'active_prior_record_sha256':sha(a.active_record.read_bytes()),'baseline_original_miss_rows_sha256':sha('\n'.join(baseline[0]).encode()),'active_actual_results':active},indent=2))
if __name__=='__main__':main()
