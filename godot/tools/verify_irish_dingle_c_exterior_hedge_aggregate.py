#!/usr/bin/env python3
"""Actual coherent C exterior hedge optional native source; no gameplay/editorial/production acceptance."""
import json,sys,hashlib,copy
from pathlib import Path
from PIL import Image,ImageChops,ImageDraw
root,out=map(Path,sys.argv[1:]);arms=('stock','positive','negative')
errors=[];summary={};rows={};reports={};raws={}
SOURCE='154232166abb80f10057504b4f420ac636b247a7'
VIEWS=['00-actual-c-ready','01-north-field-edge-hedge','02-south-field-edge-hedge','03-south-valley-hedge-network','04-north-hill-patchwork']
def ck(ok,m):
    if not ok:errors.append(m)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def compare_png(a,b,mask):
    with Image.open(a) as aa,Image.open(b) as bb,Image.open(mask) as mm:
        aa=aa.convert('RGB');bb=bb.convert('RGB');mm=mm.convert('L')
        if aa.size!=bb.size or aa.size!=mm.size:return {'same':False,'shape_mismatch':True}
        pixels=list(ImageChops.difference(aa,bb).getdata());source=list(mm.getdata())
        strong=sum(max(x)>18 for x in pixels)
        inside=sum(max(x)>18 and m==255 for x,m in zip(pixels,source))
        outside=strong-inside
        return {'same':sha(a)==sha(b),'different_pixels':sum(max(x)>0 for x in pixels),'strong_pixels':strong,'strong_inside_source_projection':inside,'strong_outside_source_projection':outside,'strong_inside_fraction':inside/max(1,strong),'source_projection_pixels':sum(m==255 for m in source),'source_projection_fraction':sum(m==255 for m in source)/len(source),'max_channel':max(max(x) for x in pixels)}
def stable_terrain(q):
    # Explicit native pointer ownership is verified in fixture: ray collider
    # == actual terrain stream collider. Auto-generated Godot node labels
    # are not stable source identity; preserve them verbatim in raw/diagnostic.
    t=copy.deepcopy(q);r=t['ray'];assert r['found'] and r['actual_terrain_owner'];r.pop('collider');return t
def stable_material(q):
    m=copy.deepcopy(q);m['receipt'].pop('build_usec',None);return m
def stable_lighting(q):
    m=copy.deepcopy(q);m.pop('fog_density');m.pop('fog_only_active');return m
def geometry(q):return [{k:v for k,v in m.items() if k!='shader'} for m in q]
for arm in arms:
    try:
        p=root/('held-irish-dingle-c-exterior-hedge-'+arm+'-raw');raws[arm]=p;d=p/'capture'
        rows[arm]=[json.loads(line) for line in (d/'views.partial.jsonl').read_text().splitlines() if line.strip()]
        ck(all(sha(d/x['path'])==x['sha256'] and sha(d/x['actual_hedge_mask']['mask_path'])==x['actual_hedge_mask']['mask_sha'] for x in rows[arm]),'all actual original native PNG and exact source projection masks SHA '+arm)
        q=json.loads((p/'independent.json').read_text());v=json.loads((d/'report.json').read_text());reports[arm]=v
        ck(q['errors']==[] and q['source']==SOURCE and q['arm']==arm and v['source']==SOURCE and v['arm']==arm and [r['name'] for r in rows[arm]]==VIEWS and v['rows']==rows[arm] and v['landscape_inspection_only'] and not v['gameplay_cue_claim'],'complete individual actual landscape source gates '+arm)
    except Exception as e:errors.append(arm+' '+type(e).__name__+': '+str(e))
summary['actual_available_images']={k:len(v) for k,v in rows.items()}
summary['actual_source_receipts']={k:v['actual_source_receipt'] for k,v in reports.items()}
comparisons={};auto_names={};shared=('world_has_actual_c','loaded','active','source_height_sha','source_class_sha','source_apron_sha','actual_source_array_digests','native_height_posts','native_class_bytes','native_apron_posts','fine_spacing_m','coarse_spacing_m','dense_geometry','source_min','source_max','actual_apron_vertices','authored_pond_active','actual_physical_target_count','actual_props','actual_animals','actual_wildlife','physical_faces')
for arm in ('positive','negative'):
    if 'stock' not in rows or arm not in rows:continue
    values={};auto_names[arm]={}
    try:
        a=reports['stock'];b=reports[arm]
        ck(all(a['actual_source_receipt'][k]==b['actual_source_receipt'][k] for k in shared) and stable_material(a['actual_source_receipt']['actual_material'])==stable_material(b['actual_source_receipt']['actual_material']),'exact actual whole physical source arrays and geometry, original C material/atlas and inventory counters '+arm)
        la=a['actual_source_receipt']['actual_lighting'];lb=b['actual_source_receipt']['actual_lighting'];ck(la==lb,'exact actual common clear fog density, existing sun basis/diameter/lux/temperature, sky direction, physical exposure, HDR/IBL, fog color/energy, volumetrics and shadow quality '+arm)
        ck(lb['fog_only_active'] and abs(lb['fog_density']-.00024)<1e-8,'actual verified common fog density all arms; independent material-only contrast '+arm)
        ga=a['actual_source_receipt']['visual_terrain'];gb=b['actual_source_receipt']['visual_terrain']
        ck(ga==gb,'exact all actual original rendered source vertex/normal/index/UV arrays, textures, materials and ring receipts on 100 meshes '+arm)
        ck(a['initial_inventory']==b['initial_inventory'] and a['inspection_inventory']==b['inspection_inventory'] and a['final_inventory']==b['final_inventory'],'exact actual physical source actor inventories '+arm)
        ck(a['actual_geographic_lookouts']==b['actual_geographic_lookouts'],'exact actual first source visual mesh intersection and geographic target identity '+arm)
        for qa,qb in zip(rows['stock'],rows[arm]):
            ck(qa['name']==qb['name'],'matched original source view '+arm)
            ck(all(qa[k]==qb[k] for k in ('tire','tire_velocity','tire_angular','tire_freeze','path_m','game_time','score','hits','view_eye','view_basis','view_focus','fov','camera_far','physical_faces','director','lens','current_name')) and stable_terrain(qa['terrain'])==stable_terrain(qb['terrain']),'exact actual physical source owner/numeric terrain and camera pose '+arm+' '+qa['name'])
            auto_names[arm][qa['name']]=[qa['terrain']['ray']['collider'],qb['terrain']['ray']['collider']]
            ck(qa['actual_hedge_mask']==qb['actual_hedge_mask'],'exact actual source-geographic projection support and mask bytes '+arm+' '+qa['name'])
            v=compare_png(raws['stock']/'capture'/qa['path'],raws[arm]/'capture'/qb['path'],raws['stock']/'capture'/qa['actual_hedge_mask']['mask_path'])
            v['stock_renderer_stats']=qa['actual_renderer_stats'];v['comparison_renderer_stats']=qb['actual_renderer_stats'];values[qa['name']]=v
        if arm=='negative':
            ck(len(values)==5 and all(v['same'] and v['different_pixels']==0 for v in values.values()),'strict stock/negative original PNG byte and pixel identity; no waiver')
            ck(a['actual_hedge_geometry']==b['actual_hedge_geometry'] and not b['actual_hedge_geometry']['active'],'exact absent stock and explicit-negative native canopy geometry')
        else:
            ck(len(values)==5 and b['actual_hedge_geometry']['active'] and not a['actual_hedge_geometry']['active'],'actual optional source-only native exterior foliage')
            ck(all(values[name]['strong_inside_source_projection']>100 and values[name]['strong_inside_fraction']>=.70 and values[name]['source_projection_fraction']<.55 for name in VIEWS[1:3]),'two real near source hedge lookouts show >100 strong changed pixels each, localized to projected exact source and not broad image change')
            ck(any(values[name]['strong_inside_source_projection']>40 and values[name]['strong_inside_fraction']>=.70 and values[name]['source_projection_fraction']<.55 for name in VIEWS[3:]),'at least one farther actual geographic source view shows >40 localized strong pixels')
            ck(any(values[name]['comparison_renderer_stats']['primitives']>values[name]['stock_renderer_stats']['primitives'] and values[name]['comparison_renderer_stats']['objects']>values[name]['stock_renderer_stats']['objects'] for name in VIEWS[1:]),'actual independent native raster frame has changed scene submission counters (not GPU performance)')
    except Exception as e:errors.append(arm+' cross-arm '+type(e).__name__+': '+str(e))
    comparisons[arm]=values
summary['actual_hedge_geometry']={k:v['actual_hedge_geometry'] for k,v in reports.items()};summary['comparisons']=comparisons;summary['actual_auto_generated_collider_names']=auto_names
out.mkdir(parents=True,exist_ok=True)
report={'source':SOURCE,'errors':errors,'summary':summary,'landscape_inspection_only':True,'gameplay_cue_claim':False,'exterior_hedge_native_source':'held independent true source canopy under verified clear air; actual physical/runtime and raster locality checked; no gameplay, photoreal or GPU claim','editorial_status':'HOLD; actual visual critique required, no hardware or public release claim','public_release':False}
(out/'dingle-c-exterior-hedge-aggregate.json').write_text(json.dumps(report,indent=2)+'\n')
board=Image.new('RGB',(960,50+len(VIEWS)*205),'#181c20');draw=ImageDraw.Draw(board)
for c,arm in enumerate(arms):
    draw.text((c*320+7,10),arm.upper()+' / actual native',fill='white')
    for j,name in enumerate(VIEWS):
        y=36+j*205;draw.text((c*320+7,y),name,fill='white')
        path=raws.get(arm,Path('/no-artifact'))/'capture'/(name+'.png')
        if path.is_file():
            with Image.open(path) as im:board.paste(im.convert('RGB').resize((320,180)),(c*320,y+19))
board.save(out/'actual-c-exterior-hedge-matched-board.png')
print(json.dumps({'errors':errors,'images':summary['actual_available_images'],'comparisons':comparisons},indent=2));sys.exit(bool(errors))
