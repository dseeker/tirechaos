#!/usr/bin/env python3
"""Root112 A/B/C actual first-hit FX. Preserve raw raster RED even for stochastic legacy CPU particles."""
import json,sys,hashlib
from pathlib import Path
from PIL import Image,ImageChops
root,out=map(Path,sys.argv[1:]); arms=('stock','positive','negative')
errors=[]; summary={}
def ck(ok,m):
    if not ok: errors.append(m)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def compare_png(a,b):
    with Image.open(a) as aa,Image.open(b) as bb:
        aa=aa.convert('RGB');bb=bb.convert('RGB')
        if aa.size!=bb.size:return {'same':False,'shape_mismatch':True}
        d=ImageChops.difference(aa,bb)
        ds=list(d.getdata())
        return {'same':sha(a)==sha(b),'different_pixels':sum(max(x)>0 for x in ds),'strong_pixels':sum(max(x)>18 for x in ds),'max_channel':max(max(x) for x in ds)}
physical_events={'launch','career_launch_loadout','career_launch_energy','career_hit','score','career_light_carton_impact','first_career_impact_feedback','impact_metrics','contact','career_challenge_reward','style_bonus','tire_surface_transfer','tire_deformation','tire_track','surface_changed','career_finite_prop_impact','career_moving_prop_impact'}
sample_keys=('combo','distance','position','score','time','velocity')
rows={}; physical={}; raws={}
try:
    for arm in arms:
        p=root/('held-irish-v7-root112-fx-native-'+arm+'-raw'); raws[arm]=p
        q=json.loads((p/'independent.json').read_text());v=json.loads((p/'capture/report.json').read_text())
        ck(q['errors']==[] and q['arm']=='natural-first' and v['fx_arm']==arm,'individual strict actual arm '+arm)
        ck(q['source']=='b912cf4b16dd5b492c15ca52ed90c32e73b65992' and q['source']==v['source'],'same exact source '+arm)
        t=[json.loads(line) for line in (p/'capture/actual.jsonl').read_text().splitlines() if line.strip()]
        launch=[x for x in t if x['event']=='launch']; ck(len(launch)==1,'one launch '+arm)
        tick=launch[0]['physics_tick']
        physical[arm]=[(x['physics_tick']-tick,x['event'],{k:x['data'][k] for k in sample_keys} if x['event']=='sample' else x['data']) for x in t if x['physics_tick']>=tick and (x['event'] in physical_events or x['event']=='sample')]
        rows[arm]=v['rows']
        ck(len(rows[arm])==4 and all(sha(p/'capture'/x['path'])==x['sha256'] for x in rows[arm]),'all four genuine source PNG hashes '+arm)
    ck(physical['stock']==physical['positive']==physical['negative'],'exact relative-tick physical/score/ledger and sampled trajectory rows across all three FX arms')
    for other in ('positive','negative'):
        ck([[(r[k]) for k in ('tire','velocity','angular','path_m','game_time','score','hits')] for r in rows['stock']]==[[(r[k]) for k in ('tire','velocity','angular','path_m','game_time','score','hits')] for r in rows[other]],'exact actual frame physical state '+other)
    comparisons={}
    for arm in ('positive','negative'):
        d={}
        for a,b in zip(rows['stock'],rows[arm]):
            ck(a['name']==b['name'],'same exact capture phase')
            d[a['name']]=compare_png(raws['stock']/'capture'/a['path'],raws[arm]/'capture'/b['path'])
        comparisons[arm]=d
    ck(all(q['same'] for q in comparisons['negative'].values()),'strict stock/negative original pixels, including post-hit stochastic legacy particles (no waiver)')
    ck(comparisons['positive']['00-fx-actual-ready']['same'],'positive unchanged prelaunch visual')
    ck(any(q['strong_pixels']>100 for n,q in comparisons['positive'].items() if 'impact' in n),'actual positive impact raster changed')
    summary={'physical_rows':{k:len(v) for k,v in physical.items()},'comparisons':comparisons,'actual_fx_bursts':{k:[r['actual_fx'] for r in v] for k,v in rows.items()}}
except Exception as e: errors.append(type(e).__name__+': '+str(e))
out.mkdir(parents=True,exist_ok=True)
report={'source':'b912cf4b16dd5b492c15ca52ed90c32e73b65992','errors':errors,'summary':summary,'editorial_status':'HOLD; inspect actual originals for impact readability and appropriate scale','public_release':False}
(out/'fx-aggregate.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'errors':errors,'physical_rows':summary.get('physical_rows'),'comparisons':summary.get('comparisons')},indent=2));sys.exit(bool(errors))
