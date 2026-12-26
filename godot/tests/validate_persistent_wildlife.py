#!/usr/bin/env python3
"""Validate emitted real career staged collision/persistence evidence."""
import argparse,collections,json,math
from pathlib import Path

def norm(x):return math.sqrt(sum(v*v for v in x))
def sub(a,b):return [x-y for x,y in zip(a,b)]
def add(a,b):return [x+y for x,y in zip(a,b)]
def scale(a,k):return [x*k for x in a]
def verify(path):
 rows=[json.loads(line) for line in Path(path).read_text().splitlines() if line.strip()]
 assert rows[0]['event']=='session_start' and rows[-1]['event']=='session_end'
 hits=[e['data'] for e in rows if e['event']=='wildlife_momentum']; assert len(hits)>=2,hits
 downs=[e['data'] for e in rows if e['event']=='wildlife_downed'];assert len(downs)>=2,downs
 contacts=[e for e in rows if e['event']=='wildlife_inert_contact'];assert contacts, 'no actual repeated tire/inert body contact'
 for d in hits:
  assert d['contact_evidence']=='solver_manifold' and d['solver_impulse_ns']>0,d
  assert d['momentum_error']<.02 and d['ragdoll_momentum_error']<.03,d
  assert norm(sub(add(scale(d['tire_before'],d['tire_mass']),scale(d['animal_before'],d['animal_mass'])),add(scale(d['tire_after'],d['tire_mass']),scale(d['animal_after'],d['animal_mass']))))<.025,d
  assert d['local_impulse_energy_j']<=d['internal_energy_budget_j']+.001 and d['energy_after_j']<=d['energy_before_j']+.01,d
 for d in downs:assert d['collision_layer']==2 and d['physical_shapes']>=8 and d['mass_kg']>0 and d['score_already_awarded'],d
 cross_run=0
 for e in contacts:
  d=e['data'];assert d['target'] and d['animal_mass']>0,d
  assert any(r['event']=='wildlife_downed' and r['data']['target']==d['target'] and r['seq']<e['seq'] for r in rows),d
  same_after=[r for r in rows if r['event']=='score' and r['seq']>e['seq'] and r['trial']==e['trial'] and r['data'].get('target')==d['target']];assert not same_after,same_after
  previous=[r for r in rows if r['event']=='wildlife_downed' and r['seq']<e['seq'] and r['data']['target']==d['target']]
  if previous[-1]['trial']!=e['trial']:cross_run+=1
 assert cross_run>0,'no same-map inert contact in a subsequent throw'
 print(json.dumps({'actual_coupled_hits':len(hits),'persistent_compounds':len(downs),'actual_inert_contacts':len(contacts),'solver_impulses_ns':[d['solver_impulse_ns'] for d in hits],'masses_kg':[d['animal_mass'] for d in hits]},indent=2)); print('PASS wildlife momentum, physical downed bodies and same-target no-repeat contacts')
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('trace');verify(p.parse_args().trace)
