#!/usr/bin/env python3
"""Coherent Dingle current crest independent actual terrain visuals A/B/negative; strictly no gameplay or production qualification."""
import json,sys,hashlib
from pathlib import Path
from PIL import Image,ImageChops
root,out=map(Path,sys.argv[1:]);arms=('stock','normal-only','vista-only','negative')
errors=[];summary={};rows={};reports={};raws={}
SOURCE='aa14f728da411cde71fbab088db11c959a5d4334'
def ck(ok,m):
    if not ok:errors.append(m)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def compare_png(a,b):
    with Image.open(a) as aa,Image.open(b) as bb:
        aa=aa.convert('RGB');bb=bb.convert('RGB')
        if aa.size!=bb.size:return {'same':False,'shape_mismatch':True}
        pixels=list(ImageChops.difference(aa,bb).getdata())
        return {'same':sha(a)==sha(b),'different_pixels':sum(max(x)>0 for x in pixels),'strong_pixels':sum(max(x)>18 for x in pixels),'max_channel':max(max(x) for x in pixels)}
for arm in arms:
    try:
        p=root/('held-irish-dingle-c-terrain-visual-'+arm+'-raw');raws[arm]=p;d=p/'capture'
        rows[arm]=[json.loads(line) for line in (d/'views.partial.jsonl').read_text().splitlines() if line.strip()]
        ck(all(sha(d/x['path'])==x['sha256'] for x in rows[arm]),'all available genuine original PNG SHA '+arm)
        q=json.loads((p/'independent.json').read_text());v=json.loads((d/'report.json').read_text());reports[arm]=v
        ck(q['errors']==[] and q['source']==SOURCE and q['arm']==arm and v['source']==SOURCE and v['arm']==arm and len(rows[arm])==5 and v['rows']==rows[arm] and v['landscape_inspection_only'] and not v['gameplay_cue_claim'],'complete individual actual landscape source gates '+arm)
    except Exception as e:errors.append(arm+' '+type(e).__name__+': '+str(e))
summary['actual_available_images']={k:len(v) for k,v in rows.items()}
summary['actual_source_receipts']={k:v['actual_source_receipt'] for k,v in reports.items()}
comparisons={}
shared=('world_has_actual_c','loaded','active','source_height_sha','source_class_sha','source_apron_sha','native_height_posts','native_class_bytes','native_apron_posts','fine_spacing_m','coarse_spacing_m','dense_geometry','source_min','source_max','actual_apron_vertices','authored_pond_active','actual_physical_target_count','actual_props','actual_animals','actual_wildlife','physical_faces')
for arm in ('normal-only','vista-only','negative'):
    if 'stock' not in rows or arm not in rows:continue
    values={}
    if 'stock' in reports and arm in reports:
        a=reports['stock'];b=reports[arm]
        ck(all(a['actual_source_receipt'][k]==b['actual_source_receipt'][k] for k in shared),'exact actual shared source geometry and inventory counters '+arm)
        ga=a['actual_source_receipt']['visual_terrain'];gb=b['actual_source_receipt']['visual_terrain']
        ck([(m['name'],m['vertices'],m['vertex_sha']) for m in ga['aprons']]==[(m['name'],m['vertices'],m['vertex_sha']) for m in gb['aprons']],'exact old source visual apron geometry '+arm)
        na=[m['normal_sha'] for m in ga['aprons']];nb=[m['normal_sha'] for m in gb['aprons']]
        ck((na!=nb) if arm=='normal-only' else (na==nb),'only actual normal owner changes old apron stored render normals '+arm)
        ck(a['initial_inventory']==b['initial_inventory'] and a['inspection_inventory']==b['inspection_inventory'] and a['final_inventory']==b['final_inventory'],'exact actual physical source actor inventories '+arm)
    for a,b in zip(rows['stock'],rows[arm]):
        ck(a['name']==b['name'],'matched original source view '+arm)
        ck(all(a[k]==b[k] for k in ('tire','tire_velocity','tire_angular','tire_freeze','path_m','game_time','score','hits','view_eye','view_basis','view_focus','fov','terrain','physical_faces')),'exact actual physical source and camera pose '+arm+' '+a['name'])
        ck(b['camera_far']>a['camera_far'] if arm=='vista-only' else b['camera_far']==a['camera_far'],'only actual vista changes far camera '+arm+' '+a['name'])
        values[a['name']]=compare_png(raws['stock']/'capture'/a['path'],raws[arm]/'capture'/b['path'])
    comparisons[arm]=values
    if arm=='negative':ck(len(values)==5 and all(v['same'] for v in values.values()),'strict stock/negative original PNG byte identity; no waiver')
    elif arm=='vista-only':ck(len(values)==5 and all(v['strong_pixels']>100 for n,v in values.items() if n!='00-actual-c-ready'),'actual vista near/mid/wet/far raster materially changed; no editorial guarantee')
    else:ck(len(values)==5 and any(v['strong_pixels']>100 for v in values.values()),'actual source normal rendered difference in at least one matching view')
summary['comparisons']=comparisons
out.mkdir(parents=True,exist_ok=True)
report={'source':SOURCE,'errors':errors,'summary':summary,'landscape_inspection_only':True,'gameplay_cue_claim':False,'neutral_exterior_material':'diagnostic fallback; not a photoreal landcover claim','editorial_status':'HOLD; actual visual critique required, no hardware or public release claim','public_release':False}
(out/'dingle-c-terrain-visual-aggregate.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'errors':errors,'images':summary['actual_available_images'],'comparisons':comparisons},indent=2));sys.exit(bool(errors))
