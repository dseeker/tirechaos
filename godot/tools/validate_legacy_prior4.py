#!/usr/bin/env python3
"""Compare actual imported source/mesh/card objects with the exact two heritage commits."""
import json,pathlib,sys
root=pathlib.Path(sys.argv[1])
def load(name):
    lines=(root/f'{name}-probe.log').read_text().splitlines()
    assert not any('SCRIPT ERROR' in l or 'SHADER ERROR' in l or 'ERROR:' in l for l in lines),name
    rows=json.loads(next(l[len('LEGACY SOURCE PROOF '):] for l in lines if l.startswith('LEGACY SOURCE PROOF ')))
    assert len(rows)==15 and len({r['id'] for r in rows})==15
    values={r['id']:r for r in rows}
    assert all(r['card_sizes']==[[294,294]]*3 and all(len(h)==64 for h in r['card_hashes']) for r in rows),name
    return values
base=load('baseline'); released=load('released'); reviewed=load('reviewed-all'); allneg=load('all-negative')
assert base==released==allneg,[(id,[k for k in base[id] if base[id][k]!=released[id][k]]) for id in base if base[id]!=released[id]]
print('PASS exact released 6ec all15 mesh/material selected data and all45 native default card hashes/paths; all9 explicit negatives equal')
prior={'motorcycle':'motorcycle','mini-car':'mini_car','performance-car':'luxury_car','heavy-truck':'heavy_truck'}
priorall=load('prior4-all')
for flag,id in prior.items():
    only=load('only-'+flag); minus=load('no-'+flag)
    for k in base:
        assert only[k]==(priorall[k] if k==id else base[k]),(flag,k,'individual')
        assert minus[k]==(base[k] if k==id else priorall[k]),(flag,k,'negative')
    assert all('/individual_source/' in p for p in priorall[id]['card_paths'])
    assert all('/individual_source/' not in p for p in base[id]['card_paths'])
    assert all(x!=y for x,y in zip(base[id]['card_hashes'],priorall[id]['card_hashes']))
    if id=='motorcycle':
        assert base[id]['vertex']!=priorall[id]['vertex'] and base[id]['normal']!=priorall[id]['normal']
        assert base[id]['selected_row_hash']!=priorall[id]['selected_row_hash']
        assert priorall[id]['tread_path'].endswith('/artec_motorcycle/observed_career_tread.png')
    else:
        for k in ('vertex','normal','selected_row_hash'):assert base[id][k]==priorall[id][k]
    if id=='mini_car':assert priorall[id]['road_row']==0 and priorall[id]['road_hash']
    if id=='luxury_car':assert priorall[id]['road_row']==1 and priorall[id]['road_hash']
    if id=='heavy_truck':assert priorall[id]['truck'] and priorall[id]['truck_hash']
print('PASS four independent native source and 12 exact optional cards, individual negative restores class only')
old_neg=load('legacy-material-negatives')
for id in base:assert old_neg[id]==(priorall[id] if id=='motorcycle' else base[id]),id
print('PASS historical road/truck baseline flags restore the corresponding source/cards')
allnine=load('all-nine')
def semantic(row):return {k:v for k,v in row.items() if k not in ('tread_path','tread_full_hash','card_paths')}
for id in base:
    assert semantic(allnine[id])==semantic(reviewed[id]),(id,[k for k in semantic(allnine[id]) if semantic(allnine[id])[k]!=semantic(reviewed[id])[k]])
    assert allnine[id]['physical_spec']==base[id]['physical_spec']
pairs={'bike':{'child_bike','adult_bike'},'industrial':{'forklift','skid_steer'},'loader-suv':{'suv','quarry_loader'},'farm':{'wheelbarrow','tractor'},'giant':{'monster_truck','mining_truck','ultra_mining_truck'}}
for flag,ids in pairs.items():
    minus=load('all-no-'+flag)
    for id in base:
        assert minus[id]==(priorall[id] if id in ids else allnine[id]),(flag,id)
print('PASS all nine positive options match the prior all15 source, no cross-class effect or physical changes')

