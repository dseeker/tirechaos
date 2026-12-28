#!/usr/bin/env python3
"""Compare actual Godot pair-source probes; no image or physics simulation."""
import json
import pathlib
import sys
root=pathlib.Path(sys.argv[1])
def load(name):
    lines=(root/f'{name}-probe.log').read_text().splitlines()
    assert not any('SCRIPT ERROR' in l or 'SHADER ERROR' in l or 'ERROR:' in l for l in lines),name
    rows=json.loads(next(l[len('PAIRS EXACT '):] for l in lines if l.startswith('PAIRS EXACT ')))
    assert len(rows)==15 and len({x['id'] for x in rows})==15,name
    return {x['id']:x for x in rows}
base=load('baseline'); allon=load('all'); neg=load('all-negative')
assert base==neg
pairs={'bike':{'child_bike','adult_bike'},'industrial':{'forklift','skid_steer'},'loader-suv':{'suv','quarry_loader'},'farm':{'wheelbarrow','tractor'},'giant':{'monster_truck','mining_truck','ultra_mining_truck'}}
active_union=set().union(*pairs.values())
assert len(active_union)==11
for g,ids in pairs.items():
    alone=load(g); minus=load('no-'+g); ref=load('reference-'+('loader' if g=='loader-suv' else g))
    assert alone==ref,(g,'historical independent source comparison')
    for id in base:
        assert alone[id]==(allon[id] if id in ids else base[id]),(g,id,'alone')
        assert minus[id]==(base[id] if id in ids else allon[id]),(g,id,'negative')
    print(g,'exact independent branch equality; independent negative restores only',sorted(ids))
for id in base:
    old,new=base[id],allon[id]
    assert old['physical_spec']==new['physical_spec'] and old['retained_photo']==new['retained_photo']
    changed=id in active_union
    assert (old['vertex']!=new['vertex'])==changed and (old['normal']!=new['normal'])==changed and (old['tread']!=new['tread'])==changed,id
    print(id,'source exact' if changed else 'untouched')
print('PASS all 15 × 13 flags and all five independent source references; full explicit negatives exact baseline')

def fitting_read(name):
    lines=(root/f'{name}-all_source_fitting_positions_probe.log').read_text().splitlines()
    assert not any('SCRIPT ERROR' in l or 'SHADER ERROR' in l or 'ERROR:' in l for l in lines)
    assert any(l.startswith('ALL SOURCE FITTING BATCH 30 batched visual resources 4180 instances, 0 failures') for l in lines)
    return {r['id']:r for r in json.loads(next(l[len('ALL SOURCE FITTING POSITIONS '):] for l in lines if l.startswith('ALL SOURCE FITTING POSITIONS ')))}
a,b,c=map(fitting_read,['baseline','all','all-negative'])
assert len(a)==15 and a==c
for id in a:
    assert all(a[id][k]==b[id][k] for k in ('radius','bead','width'))
    if id not in active_union:assert a[id]==b[id]
print('PASS exact explicit negative restoration of all 30 fitting-position resources')

