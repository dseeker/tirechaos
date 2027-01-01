#!/usr/bin/env python3
"""Actual coherent C optional geographic material; no gameplay, editorial or production acceptance."""
import json,sys,hashlib,copy
from pathlib import Path
from PIL import Image,ImageChops,ImageDraw
root,out=map(Path,sys.argv[1:]);arms=('stock','positive','negative')
errors=[];summary={};rows={};reports={};raws={}
SOURCE='2dae582b717b25b7850a9bd3719bcb05c7e3b85f'
VIEWS=['00-actual-c-ready','01-near-improved-grass','02-midfield-valley','03-mapped-wet-grassland','04-far-flank-crest','05-geographic-local-apron-lookout','06-geographic-coast-lookout','07-geographic-open-water-lookout','08-near-mapped-hedge-ground','09-near-mapped-way-ground','10-near-mapped-channel-mud','11-near-mapped-dry-heath','12-mid-mapped-hedge-ground','13-near-grass-protected-control','14-near-wet-grass-protected-control']
def ck(ok,m):
    if not ok:errors.append(m)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def compare_png(a,b):
    with Image.open(a) as aa,Image.open(b) as bb:
        aa=aa.convert('RGB');bb=bb.convert('RGB')
        if aa.size!=bb.size:return {'same':False,'shape_mismatch':True}
        diff=ImageChops.difference(aa,bb);pixels=list(diff.getdata());cx,cy=aa.width//2,aa.height//2
        core=list(diff.crop((cx-40,cy-40,cx+40,cy+40)).getdata())
        horizon=list(diff.crop((0,180,aa.width,360)).getdata())
        def contrast(im,box):
            v=sorted(im.convert('L').crop(box).getdata());return {'p10':v[len(v)//10],'p90':v[len(v)*9//10],'span':v[len(v)*9//10]-v[len(v)//10]}
        win=(cx-40,cy-40,cx+40,cy+40);band=(0,180,aa.width,360)
        return {'same':sha(a)==sha(b),'different_pixels':sum(max(x)>0 for x in pixels),'strong_pixels':sum(max(x)>18 for x in pixels),'max_channel':max(max(x) for x in pixels),'center_80px_strong_pixels':sum(max(x)>18 for x in core),'center_80px_different_pixels':sum(max(x)>0 for x in core),'horizon_y180_360_strong_pixels':sum(max(x)>18 for x in horizon),'stock_center_luma':contrast(aa,win),'comparison_center_luma':contrast(bb,win),'stock_horizon_luma':contrast(aa,band),'comparison_horizon_luma':contrast(bb,band)}
def stable_terrain(q):
    # Explicit native pointer ownership is verified in fixture: ray collider
    # == actual terrain stream collider. Auto-generated Godot node labels
    # are not stable source identity; preserve them verbatim in raw/diagnostic.
    t=copy.deepcopy(q);r=t['ray'];assert r['found'] and r['actual_terrain_owner'];r.pop('collider');return t
def stable_material(q):
    m=copy.deepcopy(q);m['receipt'].pop('build_usec',None);m['receipt'].pop('dirt_pbr_active',None);m.pop('actual_shader');return m
def stable_patches(q):
    p=copy.deepcopy(q)
    for row in p.values():
        for h in row['actual_center_and_four_corners']:h['actual_hit'].pop('node')
    return p
def stable_exterior(q):
    v=copy.deepcopy(q);v['actual_art_receipt'].pop('actual_physical_shader');return v
def stable_lighting(q):
    m=copy.deepcopy(q);m.pop('fog_density');m.pop('fog_only_active');return m
def geometry(q):return [{k:v for k,v in m.items() if k!='shader'} for m in q]
for arm in arms:
    try:
        p=root/('held-irish-dingle-c-dirt-channel-diagnostic-'+arm+'-raw');raws[arm]=p;d=p/'capture'
        rows[arm]=[json.loads(line) for line in (d/'views.partial.jsonl').read_text().splitlines() if line.strip()]
        ck(all(sha(d/x['path'])==x['sha256'] for x in rows[arm]),'all available genuine original PNG SHA '+arm)
        q=json.loads((p/'independent.json').read_text());v=json.loads((d/'report.json').read_text());reports[arm]=v
        ck(q['errors']==[] and q['source']==SOURCE and q['arm']==arm and v['source']==SOURCE and v['arm']==arm and [r['name'] for r in rows[arm]]==VIEWS and v['rows']==rows[arm] and v['landscape_inspection_only'] and not v['gameplay_cue_claim'],'complete individual actual landscape source gates '+arm)
    except Exception as e:errors.append(arm+' '+type(e).__name__+': '+str(e))
summary['actual_available_images']={k:len(v) for k,v in rows.items()}
summary['actual_source_receipts']={k:v['actual_source_receipt'] for k,v in reports.items()}
comparisons={};diagnostic_comparisons={};auto_names={};shared=('world_has_actual_c','loaded','active','source_height_sha','source_class_sha','source_apron_sha','actual_source_array_digests','native_height_posts','native_class_bytes','native_apron_posts','fine_spacing_m','coarse_spacing_m','dense_geometry','source_min','source_max','actual_apron_vertices','authored_pond_active','actual_physical_target_count','actual_props','actual_animals','actual_wildlife','physical_faces')
for arm in ('positive','negative'):
    if 'stock' not in rows or arm not in rows:continue
    values={};auto_names[arm]={}
    try:
        a=reports['stock'];b=reports[arm]
        ck(all(a['actual_source_receipt'][k]==b['actual_source_receipt'][k] for k in shared) and stable_material(a['actual_source_receipt']['actual_material'])==stable_material(b['actual_source_receipt']['actual_material']),'exact actual whole physical source arrays and geometry, original C material/atlas and inventory counters '+arm)
        la=a['actual_source_receipt']['actual_lighting'];lb=b['actual_source_receipt']['actual_lighting'];ck(la==lb,'exact actual common clear fog density, existing sun basis/diameter/lux/temperature, sky direction, physical exposure, HDR/IBL, fog color/energy, volumetrics and shadow quality '+arm)
        ck(lb['fog_only_active'] and abs(lb['fog_density']-.00024)<1e-8,'actual verified common fog density all arms; independent material-only contrast '+arm)
        ga=a['actual_source_receipt']['visual_terrain'];gb=b['actual_source_receipt']['visual_terrain']
        ck(all(geometry(ga[k])==geometry(gb[k]) for k in ('aprons','rings')) and ga['actual_ring_receipt']==gb['actual_ring_receipt'] and stable_exterior(ga)==stable_exterior(gb),'exact exterior source material, textures and all 100 actual rendered mesh arrays '+arm)
        ck(a['initial_inventory']==b['initial_inventory'] and a['inspection_inventory']==b['inspection_inventory'] and a['final_inventory']==b['final_inventory'],'exact actual physical source actor inventories '+arm)
        ck(a['actual_geographic_lookouts']==b['actual_geographic_lookouts'] and stable_patches(a['actual_ground_patches'])==stable_patches(b['actual_ground_patches']),'exact actual first terrain mesh intersection, five native source center/corner rays per patch and geographic target identity '+arm)
        for qa,qb in zip(rows['stock'],rows[arm]):
            ck(qa['name']==qb['name'],'matched original source view '+arm)
            ck(all(qa[k]==qb[k] for k in ('tire','tire_velocity','tire_angular','tire_freeze','path_m','game_time','score','hits','view_eye','view_basis','view_focus','fov','camera_far','physical_faces')) and stable_terrain(qa['terrain'])==stable_terrain(qb['terrain']),'exact actual physical source owner/numeric terrain and camera pose '+arm+' '+qa['name'])
            auto_names[arm][qa['name']]=[qa['terrain']['ray']['collider'],qb['terrain']['ray']['collider']]
            values[qa['name']]=compare_png(raws['stock']/'capture'/qa['path'],raws[arm]/'capture'/qb['path'])
        if arm=='negative':ck(len(values)==15 and all(v['same'] and v['different_pixels']==0 for v in values.values()),'strict stock/negative original PNG byte and pixel identity; no waiver')
        else:
            ck(len(values)==15 and all(values[name]['strong_pixels']>100 and values[name]['center_80px_strong_pixels']>100 for name in VIEWS[8:13]),'actual independent ground class11/21/16/9 and mid11 native source patch center >100 strong changed pixels each')
            ck(all(values[name]['center_80px_different_pixels']==0 for name in VIEWS[13:]),'actual dry and mapped wet grass control center exact pixels; no source grass tint or detail downgrade')
            ck(values['04-far-flank-crest']['strong_pixels']>100,'actual original far crest visible material contrast, independent of close source patches')
    except Exception as e:errors.append(arm+' cross-arm '+type(e).__name__+': '+str(e))
    try:
        a=reports['stock'];b=reports[arm]
        da=a['actual_material_diagnostic'];db=b['actual_material_diagnostic']
        diag={}
        for label in sorted(da):
            aa,bb=da[label],db[label]
            ck(all(aa[k]==bb[k] for k in ('actual_pose','actual_basis','actual_fov','actual_same_prior_pose','actual_physical_faces')),'actual diagnostic corresponding source pose and physical geometry '+arm+' '+label)
            ck(stable_patches({label:aa['actual_ground_patch']})==stable_patches({label:bb['actual_ground_patch']}),'actual diagnostic source pixel mapping and class footprint '+arm+' '+label)
            sa,sb=aa['source_channels'],bb['source_channels']
            ck(all(sa[k]==sb[k] for k in ('actual_source_maps','actual_same_source_bindings','actual_diagnostic_environment','actual_source_viewport')) and sorted(sa['actual_cloned_source_meshes'],key=lambda x:x['vertex_sha'])==sorted(sb['actual_cloned_source_meshes'],key=lambda x:x['vertex_sha']),'actual exact isolated source textures, geometry and environment '+arm+' '+label)
            diag[label]={}
            for channel in ('albedo','normal','roughness','ao'):
                r=compare_png(raws['stock']/'capture'/sa['channels'][channel]['path'],raws[arm]/'capture'/sb['channels'][channel]['path']);diag[label][channel]=r
                if arm=='negative':ck(r['same'] and r['different_pixels']==0,'strict original stock/negative encoded source channel PNG '+label+' '+channel)
                elif label in ('near-grass-protected-control','near-wet-grass-protected-control'):ck(r['center_80px_different_pixels']==0,'actual source-only protected grass channel exact center '+label+' '+channel)
            if arm=='positive' and label=='near-mapped-hedge-ground':
                ck(diag[label]['albedo']['center_80px_strong_pixels']>100 and diag[label]['normal']['center_80px_strong_pixels']>100,'actual meaningful mapped DIRT direct source albedo and normal center difference')
        la=da['near-grass-protected-control']['same_native_lit_ssil_isolation'];lb=db['near-grass-protected-control']['same_native_lit_ssil_isolation'];diag['lit_ssil']={}
        for state in ('on','off','restored'):
            ck(la[state]['actual_lighting']==lb[state]['actual_lighting'],'actual matched diagnostic SSIL state and unchanged other lighting '+arm+' '+state)
            x=compare_png(raws['stock']/'capture'/la[state]['image']['path'],raws[arm]/'capture'/lb[state]['image']['path']);diag['lit_ssil'][state]=x
            if arm=='negative':ck(x['same'] and x['different_pixels']==0,'strict original stock/negative fully lit diagnostic PNG '+state)
        if arm=='positive':
            src=diag['near-grass-protected-control'];src_exact=all(x['center_80px_different_pixels']==0 for x in src.values())
            li=diag['lit_ssil'];on=li['on']['center_80px_different_pixels'];off=li['off']['center_80px_different_pixels'];restored=li['restored']['center_80px_different_pixels']
            diag['interpretation']={'all_four_encoded_source_channels_exact':src_exact,'on_diff':on,'off_diff':off,'restored_diff':restored,'observed_ssil_dependent_pattern':src_exact and on>0 and off==0 and restored>0,'not_automatic_original_raster_acceptance':True}
            ck(on==0 and restored==0,'independent repeat strict fully lit positive grass centers; previous official RED and current original gate retained')
        diagnostic_comparisons[arm]=diag
    except Exception as e:errors.append(arm+' diagnostic '+type(e).__name__+': '+str(e))
    comparisons[arm]=values
summary['comparisons']=comparisons;summary['source_channel_and_ssil_diagnostics']=diagnostic_comparisons;summary['actual_auto_generated_collider_names']=auto_names
out.mkdir(parents=True,exist_ok=True)
report={'source':SOURCE,'errors':errors,'summary':summary,'landscape_inspection_only':True,'gameplay_cue_claim':False,'physical_dirt_material_diagnostic':'actual isolated encoded source-channel and QA-only SSIL toggling; original strict fully lit RGB maintained; not production G-buffer or automatic pass','editorial_status':'HOLD; actual visual critique required, no hardware or public release claim','public_release':False}
(out/'dingle-c-dirt-channel-diagnostic-aggregate.json').write_text(json.dumps(report,indent=2)+'\n')
board=Image.new('RGB',(960,50+len(VIEWS)*205),'#181c20');draw=ImageDraw.Draw(board)
for c,arm in enumerate(arms):
    draw.text((c*320+7,10),arm.upper()+' / actual native',fill='white')
    for j,name in enumerate(VIEWS):
        y=36+j*205;draw.text((c*320+7,y),name,fill='white')
        path=raws.get(arm,Path('/no-artifact'))/'capture'/(name+'.png')
        if path.is_file():
            with Image.open(path) as im:board.paste(im.convert('RGB').resize((320,180)),(c*320,y+19))
board.save(out/'actual-c-dirt-channel-diagnostic-matched-board.png')
print(json.dumps({'errors':errors,'images':summary['actual_available_images'],'comparisons':comparisons},indent=2));sys.exit(bool(errors))
