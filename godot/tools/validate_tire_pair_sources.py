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
pairs={'bike':{'child_bike','adult_bike'},'industrial':{'forklift','skid_steer'},'loader-suv':{'suv','quarry_loader'},'farm':{'wheelbarrow','tractor'}}
active_union=set().union(*pairs.values())
assert len(active_union)==8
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
print('PASS all 15 × 11 flags and all four independent source references; full explicit negatives exact baseline')

