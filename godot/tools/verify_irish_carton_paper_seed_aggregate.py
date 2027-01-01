#!/usr/bin/env python3
"""Strict seeded QA comparator; never reclassify production raw stock/negative RED."""
import json,sys,hashlib
from pathlib import Path
from PIL import Image,ImageChops
root,out=map(Path,sys.argv[1:]);arms=('legacy-stock','legacy-negative','paper-stock','paper-positive','paper-negative')
errors=[]; summary={}
SOURCE='c1c51eba656ebedc2ddce660a4de3385bc60d96d'
def ck(ok,m):
    if not ok: errors.append(m)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def compare_png(a,b):
    with Image.open(a) as aa,Image.open(b) as bb:
        aa=aa.convert('RGB');bb=bb.convert('RGB')
        if aa.size!=bb.size:return {'same':False,'shape_mismatch':True}
        ds=list(ImageChops.difference(aa,bb).getdata())
        return {'same':sha(a)==sha(b),'different_pixels':sum(max(x)>0 for x in ds),'strong_pixels':sum(max(x)>18 for x in ds),'max_channel':max(max(x) for x in ds)}
physical_events={'launch','career_launch_loadout','career_launch_energy','career_hit','score','career_light_carton_impact','first_career_impact_feedback','impact_metrics','contact','career_challenge_reward','style_bonus','tire_surface_transfer','tire_deformation','tire_track','surface_changed','career_finite_prop_impact','career_moving_prop_impact'}
sample_keys=('combo','distance','position','score','time','velocity')
rows={};physical={};raws={};seed={};reports={};valid={}
for arm in arms:
    try:
        p=root/('held-irish-carton-paper-native-'+arm+'-raw');raws[arm]=p;d=p/'capture'
        raw=[json.loads(line) for line in (d/'actual.jsonl').read_text().splitlines() if line.strip()]
        launch=[x for x in raw if x['event']=='launch'];ck(len(launch)==1,'one actual launch '+arm);tick=launch[0]['physics_tick']
        physical[arm]=[(x['physics_tick']-tick,x['event'],{k:x['data'][k] for k in sample_keys} if x['event']=='sample' else x['data']) for x in raw if x['physics_tick']>=tick and (x['event'] in physical_events or x['event']=='sample')]
        rows[arm]=[json.loads(line) for line in (d/'views.partial.jsonl').read_text().splitlines() if line.strip()]
        ck(all(sha(d/x['path'])==x['sha256'] for x in rows[arm]),'all available source PNG hashes '+arm)
        q=json.loads((p/'independent.json').read_text());v=json.loads((d/'report.json').read_text())
        reports[arm]=q
        valid[arm]=q['errors']==[] and q['source']==SOURCE and v['source']==SOURCE and v['fx_arm']==arm and v['qa_visual_seed_treatment'] and len(rows[arm])==5 and v['rows']==rows[arm]
        ck(valid[arm],'complete individual strict actual seed diagnostic '+arm)
        seed[arm]=[(x['owner'],x['ordinal'],x['assigned_seed'],x['actual_seed'],x['actual_fixed'],x['treated'],x['amount']) for x in v['seed_records']]
    except Exception as e: errors.append(arm+' '+type(e).__name__+': '+str(e))
summary['actual_available_physical_rows']={k:len(v) for k,v in physical.items()}
summary['actual_available_images']={k:len(v) for k,v in rows.items()}
def physical_pair(a,b):
    if a not in physical or b not in physical:return
    common=min(len(physical[a]),len(physical[b]))
    ck(physical[a][:common]==physical[b][:common],'actual common physics prefix '+a+' / '+b)
    ck(physical[a]==physical[b],'complete exact relative-tick physical/score/ledger and sampled trajectory '+a+' / '+b)
    for x,y in zip(rows[a],rows[b]):
        ck(all(x[k]==y[k] for k in ('tire','velocity','angular','path_m','game_time','score','hits','view_eye','view_basis','fov')),'exact physical and camera sample '+a+' / '+b+' '+x['name'])
for arm in arms[1:]:physical_pair(arms[0],arm)
comparisons={}
for a,b in (('legacy-stock','legacy-negative'),('paper-stock','paper-negative'),('paper-stock','paper-positive')):
    if a not in rows or b not in rows:continue
    values={}
    for x,y in zip(rows[a],rows[b]):
        ck(x['name']==y['name'],'matched original phase '+a+' / '+b)
        values[x['name']]=compare_png(raws[a]/'capture'/x['path'],raws[b]/'capture'/y['path'])
    comparisons[a+'__'+b]=values
    if b.endswith('negative'):
        ck(len(values)==5 and all(v['same'] for v in values.values()),'strict seeded QA stock/negative complete original raster '+a+' / '+b)
        ck(a in seed and b in seed and seed[a]==seed[b],'exact assigned deterministic visual seed owner order '+a+' / '+b)
    else:
        ck(len(values)==5 and values['00-fx-actual-ready']['same'] and values['01-natural-rolling']['same'],'paper-positive untouched original pre-contact raster')
        ck(any(v['strong_pixels']>100 for n,v in values.items() if 'impact' in n),'actual positive paper impact raster changed; not editorial acceptance')
summary['comparisons']=comparisons
summary['actual_paper_metrics']=reports.get('paper-positive',{}).get('summary',{}).get('paper',[])
out.mkdir(parents=True,exist_ok=True)
report={'source':SOURCE,'errors':errors,'summary':summary,'diagnostic_only':True,'previous_production_raw_gate':'RED: root112 stock timeout and stochastic stock/negative raster mismatch; unwaived','editorial_status':'HOLD; actual source paper visible silhouette and cinematic review required','public_release':False}
(out/'paper-seed-diagnostic-aggregate.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'errors':errors,'physical_rows':summary['actual_available_physical_rows'],'comparisons':comparisons},indent=2));sys.exit(bool(errors))
