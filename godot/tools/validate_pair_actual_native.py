#!/usr/bin/env python3
"""Actual pair-source gameplay and rendered UI proof; no synthetic frames."""
import json,pathlib,sys
root=pathlib.Path(sys.argv[1]);half=sys.argv[2]
ids_by_half={'small':[(0,'child_bike'),(1,'adult_bike'),(2,'wheelbarrow'),(6,'suv')],'heavy':[(7,'forklift'),(8,'skid_steer'),(10,'tractor'),(12,'quarry_loader')]}
pairs={'child_bike':('bike_v1',0),'adult_bike':('bike_v1',1),'wheelbarrow':('farm_v1',0),'tractor':('farm_v1',1),'forklift':('industrial_v1',0),'skid_steer':('industrial_v1',1),'suv':('loader_suv_v1',0),'quarry_loader':('loader_suv_v1',1)}
atlas={'bike_v1':'bike_tread','industrial_v1':'industrial_tread','loader_suv_v1':'loader_suv_tread','farm_v1':'farm_tread'}
wanted=ids_by_half[half]
arms=('baseline','candidate')
def read(p):return json.loads(p.read_text())
def binding(id,arm,m):
    folder,row=pairs[id]; active=arm=='candidate'; observed=active and folder!='farm_v1'
    assert bool(m['source_enabled'])==observed,(id,arm,m)
    assert m['retained_photo'].endswith('/rubber_class_photo_residual.png'),(id,arm,m)
    if active:
        assert m['tread_row']==row and m['tread_atlas'].endswith(f'/{folder}/{atlas[folder]}.png'),(id,arm,m)
        if observed:assert m['source'].endswith(f'/{folder}/{id}-residual.png'),(id,arm,m)
    else:
        assert m['tread_row']==-1 and m['tread_atlas'].endswith('/career_tread.png'),(id,arm,m)
def images(directory,expected):
    actual=list(directory.glob('*.png'))
    assert {p.name for p in actual}==expected,(directory,{p.name for p in actual},expected)
    assert all(p.stat().st_size>10000 and p.read_bytes()[:8]==b'\x89PNG\r\n\x1a\n' for p in actual),directory
if half=='small':
    def probe(name):
        lines=(root/'headless'/f'{name}-probe.log').read_text().splitlines()
        assert not any('SCRIPT ERROR' in l or 'SHADER ERROR' in l or 'ERROR:' in l for l in lines)
        return {r['id']:r for r in json.loads(next(l[len('PAIRS EXACT '):] for l in lines if l.startswith('PAIRS EXACT ')))}
    base=probe('baseline'); allon=probe('all'); neg=probe('all-negative')
    assert len(base)==15 and base==neg
    for folder,g in [('bike_v1','bike'),('industrial_v1','industrial'),('loader_suv_v1','loader-suv'),('farm_v1','farm')]:
        minus=probe('no-'+g)
        for id in base:
            assert minus[id]==(base[id] if pairs.get(id,('',-1))[0]==folder else allon[id]),(folder,id,'negative')
    for id in base:
        assert base[id]['physical_spec']==allon[id]['physical_spec'] and base[id]['retained_photo']==allon[id]['retained_photo']
        for field in ('vertex','normal','tread'):
            assert (base[id][field]!=allon[id][field])==(id in pairs),(id,field)
    print('PASS exact 15-class source and independent negative restoration')
summary={}
for i,id in wanted:
    a,b=[read(root/arm/id/'actual-game.json') for arm in arms]
    assert a['id']==b['id']==id and len(a['rows'])==len(b['rows'])==60
    assert a['actual_legal_launch'] and b['actual_legal_launch'] and a['actual_distance']==b['actual_distance']>.05
    assert a['initial']['physical_spec']==b['initial']['physical_spec']
    assert a['initial']['vertex_hash']!=b['initial']['vertex_hash'] and min(a['initial']['vertex_count'],b['initial']['vertex_count'])>0
    for arm,data in zip(arms,(a,b)):
        nominal=data['initial']['nominal']; spec=data['initial']['physical_spec']
        images(root/arm/id,{id+'-ready.png',id+'-rolling-24.png',id+'-rolling-59.png'})
        for row in [data['initial']]+data['rows']:
            binding(id,arm,row)
            assert all(abs(x-y)<.003 for x,y in zip(row['mesh_size'],nominal)),(id,arm,row['mesh_size'],nominal)
            assert abs(row['mass']-float(spec['mass']))<.0005,(id,arm,row['mass'],spec['mass'])
    for x,y in zip([a['initial']]+a['rows'],[b['initial']]+b['rows']):
        for k in ('position','velocity','spin','mass','inertia','camera','score','state','contact_a','contact_b'):assert x[k]==y[k],(id,k,x[k],y[k])
    summary[id]={'distance':a['actual_distance'],'frames':60,'mass':a['initial']['mass'],'score':a['rows'][-1]['score']}
    print('PASS real source and identical physical trajectory',id,summary[id])
expected={f'{i+1:02d}-{id}.png' for i,id in wanted}
for arm in arms:
    g=root/arm/'garage'
    rows=read(g/'actual-garage.json')
    assert [r['id'] for r in rows]==[id for _,id in wanted]
    images(g,expected)
    for row in rows:binding(row['id'],arm,row)
    for view in ('detail','crown'):images(root/arm/'studio'/view,expected)
def studio(arm):
    l=(root/arm/'studio.log').read_text().splitlines()
    data={r['id']:r for r in [json.loads(x[len('PAIR ACTUAL SOURCE VIEW '):]) for x in l if x.startswith('PAIR ACTUAL SOURCE VIEW ')]}
    assert set(data)=={id for _,id in wanted}
    return data
a,b=map(studio,arms)
for id in a:
    assert a[id]['camera']==b[id]['camera'] and a[id]['camera_size']==b[id]['camera_size']
    assert not a[id]['active'] and bool(b[id]['active'])==(pairs[id][0]!='farm_v1')
    if b[id]['active']:assert b[id]['texture'].endswith(id+'-residual.png')
(root/'actual-physical-parity.json').write_text(json.dumps(summary,indent=2))
print('PASS rendered garage + same stock camera detail/crown',half)
