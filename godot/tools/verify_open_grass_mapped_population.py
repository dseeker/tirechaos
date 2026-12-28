#!/usr/bin/env python3
"""Compare independently observed strict mapped population QA logs.

Baseline remains RED; pass means the scoped candidate resolves exactly that
near-residency issue while physical source and pressure bytes are unchanged.
Not a rendered/full-recovery or production qualification gate.
"""
import argparse,json
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('--baseline',required=True,type=Path)
p.add_argument('--candidate',required=True,type=Path)
a=p.parse_args()
def read(path):
 lines=path.read_text().splitlines()
 results=[json.loads(l.split('MAPPED POPULATION RESULT ',1)[1]) for l in lines if l.startswith('MAPPED POPULATION RESULT ')]
 assert len(results)==1, f'{path}: expected one actual result'
 return results[0],{l for l in lines if l.startswith('FAIL ')}
b,bfails=read(a.baseline);c,cfails=read(a.candidate)
assert not b['expected'] and c['expected']
assert b['fails']==6 and bfails=={
 'FAIL actual camera near stream has zero denied cells -1',
 'FAIL actual camera near stream has zero denied cells 35',
 'FAIL actual camera near stream has zero denied cells 95',
 'FAIL actual camera near stream has zero denied cells 170',
 'FAIL actual active run no near committed additions/removals',
 'FAIL actual shared close root cohorts neither appear/disappear'},bfails
assert c['fails']==0 and not cfails,cfails
assert all(x['ecology']['blocked_near']==0 for x in c['samples'])
assert c['near_add_delta']==c['near_remove_delta']==c['common_added']==c['common_removed']==0
assert len(b['trace'])==len(c['trace'])==24 and b['trace']==c['trace']
assert all(b[k]==c[k] for k in ('rgba_atlas_sha256','page_index_sha256','source_classes','raw_contact','route'))
assert c['source']['trail']['contacts']==b['source']['trail']['contacts']>0
assert c['source']['trail']['stamps']==b['source']['trail']['stamps']>0
assert c['source']['trail']['last']['width_m']==b['source']['trail']['last']['width_m']
assert c['source_cell']['key']==b['source_cell']['key']
assert 0<len(c['source_cell']['ids'])<len(b['source_cell']['ids'])
assert set(c['source_cell']['ids']).issubset(b['source_cell']['ids'])
assert c['final_ecology']['peak_total_instances']<=210000 and c['final_ecology']['peak_total_triangles']<=1450000
assert c['trace'][-1]['score']==320 and c['trace'][-1]['hits']==1
print(json.dumps({'scope':'actual local 240 active solver ticks only; no recovery/rendered proof','baseline':'RED, six strict near residency failures','candidate':'PASS scoped actual source','exact_physical_rows':len(c['trace']),'exact_rgba':c['rgba_atlas_sha256'],'exact_index':c['page_index_sha256'],'source_class_manifolds':c['source_classes'],'baseline_source_cell_roots':len(b['source_cell']['ids']),'candidate_source_cell_subset_roots':len(c['source_cell']['ids']),'baseline_near_add':b['near_add_delta'],'candidate_near_add':c['near_add_delta'],'baseline_common_appear':b['common_added'],'candidate_common_appear':c['common_added']},indent=2))
