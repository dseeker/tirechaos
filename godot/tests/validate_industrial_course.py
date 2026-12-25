#!/usr/bin/env python3
"""Validate extended/compact lab score and genuine run lifecycle."""
import collections
import json
import math
import sys
from pathlib import Path

rows = [json.loads(l) for f in sys.argv[1:] for l in Path(f).read_text().splitlines() if l.strip()]
by_trial = collections.defaultdict(list)
for row in rows:
    by_trial[row['trial']].append(row)
result = []
for trial, group in by_trial.items():
    ready = next((e['data'] for e in group if e['event'] == 'trial_ready'), None)
    if not ready:
        continue
    touched = set()
    scored = set()
    section = {0}
    total = 0
    for e in group:
        k, d = e['event'], e['data']
        if k == 'industrial_target_contact':
            assert ready['course'] == 'industrial' and d['id'] not in touched, d
            if not d['direct']:
                assert d['actor'] in touched, d
            touched.add(d['id'])
        elif k == 'target_scored':
            assert d['id'] not in scored, d
            if ready['course'] == 'industrial':
                assert d['id'] in touched, ('score without actual caused contact', d)
            scored.add(d['id'])
            total += d['points']
        elif k == 'industrial_section':
            section.add(d['section'])
        elif k == 'sample':
            assert len(d['targets']) == ready['targets'], d
            assert all(math.isfinite(x) for x in d['center']), d
        elif k == 'trial_complete':
            assert d['reason'] in {'physical_rest','out_of_bounds'}, d
            if d['reason'] == 'physical_rest':
                assert d['rest_seconds'] >= 1.15 and d['final_speed'] < .35, d
            assert d['score'] == total and d['knocked'] == len(scored), d
            if ready['course'] == 'industrial':
                result.append({'trial':trial,'seconds':round(d['elapsed'],2),'path_m':round(d['path_m'],2),'peak_mps':round(d['peak_speed'],2),'hits':len(scored),'physical_contacts':len(touched),'sections':sorted(section),'reason':d['reason']})
    assert len(scored) <= ready['targets']
assert any(r['sections'] == [0,1,2,3,4] and r['path_m']>=150 and r['seconds']>25 and r['reason']=='physical_rest' for r in result), result
assert any(r['reason']=='out_of_bounds' for r in result)
print(json.dumps({'events':len(rows),'industrial_results':result},indent=2))
