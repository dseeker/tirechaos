#!/usr/bin/env python3
"""Independent fail-closed comparator: no renderer/image aesthetic claims."""
import argparse
import hashlib
import json
from pathlib import Path

ARMS=('stock','positive','negative')
RAW='71cf85021849c249ea7c242b2d63729ccbc419eb1bc777c643271883e1bdd86a'
COUNTS={'snow':398272,'bare':11619,'other':744,'unknown':180726}
HISTORICAL=Path(__file__).parent/'source_evidence/everest_sentinel_prior_actual_route_prefix.json'
HISTORY_SHA='16dccc1ef3a7a7b8ea3578a7c8e5cea89ee5d767a9c71219eafa90457ce0d371'
ENV_KEYS={'arm','source_mask_binding','pass','checks'}

def digest(value):
    return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':'),allow_nan=False).encode()).hexdigest()

def compare(root,prior):
    failures=[]
    def check(value,label):
        if not value: failures.append(label)
    reports={arm:json.loads((root/arm/'report.json').read_text()) for arm in ARMS}
    check(prior['prior_full_report_sha256']==HISTORY_SHA,'historical exact source hash')
    check(prior['prior_original_gate']['pass']==12 and prior['prior_original_gate']['checks']==13 and prior['prior_original_gate']['terminal']=='','historical full cap remains RED')
    baseline=reports['stock']
    for arm,q in reports.items():
        check(q['arm']==arm and q['pass']==q['checks'] and q['checks']>=20,arm+' actual all source/route checks')
        check(q['source_mask_binding']=={'actual_active':arm=='positive','actual_texture_dimensions':[769,769] if arm=='positive' else [],'actual_dummy_rgb_sha256':RAW if arm=='positive' else ''},arm+' exact runtime binding/dummy readback')
        check(q['source_counts']==COUNTS,arm+' source class counts')
        p=q['source_policy'];g=p['groups']
        check(sum(c['count'] for c in g.values())==66049 and g['unknown']['changed']==g['other']['changed']==0 and g['snow']['changed']>0 and g['bare']['changed']>0 and p['source_steep_snow_preserved']>0 and p['physical_source_weights_untouched'] is True,arm+' source policy exact conservative guard')
        check(q['actual_legal_exploration_only'] and q['no_terminal_claim'] and q['bounded_ticks']==600 and q['actual_state_at_budget']=='RUNNING' and q['observed_terminal']=='',arm+' actual moving no terminal claim')
        check(q['hit_tick']==59 and q['hit']['data']['id']=='EVEREST-TARGET-0427' and q['hit']['data']['normal_impulse_ns']==627.834228515625 and q['hit']['data']['speed_mps']==10.435258865356445,arm+' prior genuine hit witness')
        check(q['target_travel']>.10 and q['after_ticks']==480 and q['path_after_hit']>1 and q['save_before']==q['save_after'],arm+' actual contact continuation and read-only')
        expected=sorted(set(range(0,600,30))|{q['hit_tick']})
        check([r['tick'] for r in q['rows']]==expected,arm+' exact fixed-budget full witness rows')
        for k in prior.keys()-{'prior_full_report_sha256','prior_original_gate','note'}:
            check(q.get(k)==prior[k],arm+' actual history exact '+k)
        check({k:v for k,v in q.items() if k not in ENV_KEYS}=={k:v for k,v in baseline.items() if k not in ENV_KEYS},arm+' all actual physical/source fields exact same host')
    return {'pass':not failures,'failures':failures,'historical_full_report_sha256':HISTORY_SHA,'historical_full_route_remains_red':True,'arms':{a:{'checks':q['checks'],'witness_rows':len(q['rows']),'exact_canonical_physical_source_sha256':digest({k:v for k,v in q.items() if k not in ENV_KEYS}),'actual_hit_tick':q['hit_tick'],'actual_source_binding':q['source_mask_binding']} for a,q in reports.items()},'terminal_or_native_draw_claim':False}

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('raw',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    result=compare(a.raw,json.loads(HISTORICAL.read_text()));raw=json.dumps(result,sort_keys=True,indent=2)+'\n'
    if a.out:a.out.write_text(raw)
    print(raw,end='');raise SystemExit(0 if result['pass'] else 1)
