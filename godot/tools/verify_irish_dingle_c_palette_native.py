#!/usr/bin/env python3
"""Actual coherent Dingle C landscape source inspection, never gameplay cue acceptance."""
import json,hashlib,math,sys
from pathlib import Path
from PIL import Image
raw,arm,profile=Path(sys.argv[1]),sys.argv[2],json.loads(Path(sys.argv[3]).read_text())
d=raw/'capture';errors=[];summary={}
def ck(ok,m):
    if not ok:errors.append(m)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def finite(x):return isinstance(x,list) and len(x)==3 and all(math.isfinite(v) for v in x)
HEIGHT='5cad70471c6d1da4d924805bfae7027d83ce077fecb9d624241742b257f77440'
CLASS='5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646'
APRON='0a14d05c3910d296d16da4abe84d734612c1b95b54a0ffd47aa107cfcdfb7f4d'
BASES=['res://assets/terrain/short_grass','res://assets/irish_meadow_material/grass001','res://assets/irish_surface/sparse_grass','res://assets/irish_surface/grass_path_3','res://assets/terrain/rock_ground','res://assets/terrain/highland_survey/wet_mud']
ORM=[BASES[0]+'_roughness.jpg',BASES[1]+'_orm.jpg',BASES[2]+'_orm.jpg',BASES[3]+'_orm.jpg',BASES[4]+'_roughness.jpg',BASES[5]+'_orm.jpg']
def habitat(h,positive,view):
    if not positive:
        ck(h.get('source')=={} and h.get('low_flora')=={} and h.get('scenic_fauna')=={},'actual C source art off '+view);return
    s=h['source'];low=h['low_flora'];fauna=h['scenic_fauna']
    ck(s['source_name']=='actual_dingle_c' and s['source_height_sha']==HEIGHT and s['source_class_sha']==CLASS and s['eligible']==9949 and s['masked']==3875 and s['source_valid_polygon_posts']==346797 and s['source_polygon_count']==491 and s['actual_new_colliders']==0 and s['physics_or_score_writes']==0,'actual shared geographic habitat authority '+view)
    ck(low['source_ok'] and low['actual_roots']>0 and low['actual_live_tiles']>0 and low['actual_triangles']>0 and low['actual_triangles']<=low['fixed_triangle_cap'] and low['actual_source_polygon_count']>0 and low['actual_tread_observer_bound'] and low['actual_new_colliders']==0 and low['physics_or_score_writes']==0 and abs(low['max_flexible_height_m']-.18)<1e-5,'actual bounded flexible source roots and real supported-tread observer '+view)
    ck(low['actual_source']['source_macro_sha']==s['source_macro_sha'] and low['actual_source']['source_polygon_sha']==s['source_polygon_sha'],'same actual source habitat owner for low flora '+view)
    ck(fauna['source_ok'] and fauna['actual_scenic_corvids']==6 and fauna['actual_pollinators']==12 and fauna['new_physical_fauna']==0 and fauna['physics_or_score_writes']==0 and fauna['source_identity']['source_polygon_sha']==s['source_polygon_sha'],'actual source scenic fauna with no added physics '+view)
try:
    v=json.loads((d/'report.json').read_text());positive=arm=='positive'
    ck(v['source']==profile['source'] and v['arm']==arm and (d/'native.exit').read_text().strip()=='0','actual exact native arm and zero exit')
    ck(v['checks']>0 and v['failures']==0 and v['save_unchanged'] and v['landscape_inspection_only'] and not v['gameplay_cue_claim'] and not v['editorial_accepted'] and not v['whole_map_accepted'] and not v['physical_gpu_claim'],'actual fixture gates and no gameplay/editorial/hardware claims')
    ck(v['renderer']=='forward_plus' and v['driver']=='vulkan' and any(x in v['adapter'].lower() for x in ('llvmpipe','lavapipe')) and v['taa'] and v['msaa']==1 and v['scale']==1 and v['engine']['major']==4 and v['engine']['minor']==8,'actual full-quality software Vulkan native renderer')
    ck(v['actual_flags'][:len(profile['flags'])]==profile['flags'] and (d/'flags.txt').read_text().splitlines()==profile['flags'],'actual immutable C profile flags')
    f=v['feature_state'];ck(len(f)==profile['registry_count']==128,'actual complete128-definition registry')
    for key,want in profile['bindings'].items():
        q=f.get(key,{});ck(q.get('runtime_effective') is want and q.get('cli_locked') is (key not in profile['unlocked_keys']) and q.get('saved') is False,'actual requested runtime binding '+key)
    a=v['actual_source_receipt']
    ck(v['source_profile']=='res://scripts/irish_dingle_coherent_terrain.gd' and a['world_has_actual_c'] and a['loaded'] and a['active'] and not a['authored_pond_active'],'actual ordinary coherent C terrain, authored pond OFF')
    ck((a['source_height_sha'],a['source_class_sha'],a['source_apron_sha'])==(HEIGHT,CLASS,APRON) and a['native_height_posts']==346801 and a['native_class_bytes']==693602 and a['native_apron_posts']==140250 and a['fine_spacing_m']==2 and a['coarse_spacing_m']==8 and not a['dense_geometry'] and a['source_min']==[-160,-480] and a['source_max']==[1280,480],'actual exact georeferenced source arrays/bounds and 2m native geometry')
    ck(len(a['actual_apron_vertices'])==4 and min(a['actual_apron_vertices'])>0,'actual four rendered source apron meshes')
    ck((a['actual_props'],a['actual_animals'],a['actual_physical_target_count'],a['actual_wildlife'])==(69,47,116,47),'actual original C target inventory only')
    inv=v['initial_inventory'];ck(len(inv)==116 and len(set(x['id'] for x in inv))==116 and all(x['source_placement'] and x['id'].startswith('B0-DINGLE-') and x['source_polygon']>0 and x['mass']>0 and not x['broken'] for x in inv),'actual source-positioned physical actors, no inherited legacy IDs')
    ck(all(x['skeletal'] for x in inv if x['id'].startswith('B0-DINGLE-FAUNA-')) and all(x['body_freeze'] for x in inv if x['id'].startswith('B0-DINGLE-PROP-')),'actual source licensed skeletal animals and frozen physical props before launch')
    ck(v['inspection_inventory']==v['final_inventory'] and v['initial_tire']==v['final_tire'],'actual inspection-only physical inventory and tire unchanged')
    habitat(a['actual_habitat'],True,'initial')
    m=a['actual_material']
    t=m['receipt']
    expected_shader='res://shaders/irish_dingle_c_sward_palette.gdshader' if positive else 'res://shaders/irish_dingle_c_surface_material.gdshader'
    ck(m['bound'] and m['source_ok'] and m['same_habitat_owner'] and m['actual_shader']==expected_shader,'actual C optional material shader and shared source habitat')
    ck(m['actual_atlas_size']==[721,1178] and m['actual_atlas_rgba_float'] and m['actual_atlas_bytes']==13589408 and m['actual_atlas_sha']==t['atlas_sha']=='706ddcd1133960c72b49e5054de80841d1eae8df474be742a4e20332fa36cb18','exact original actual dry source atlas raw bytes all arms')
    ck(t['source_name']=='actual_dingle_c' and t['height_sha']==HEIGHT and t['class_sha']==CLASS and t['native_posts']==346801 and t['source_support_cells']==302112 and t['physical_grass_support_cells']==249082 and t['field_posts']==21901 and t['field_valid']==15576 and t['macro_valid']==9949 and t['water_recipe_triangles']==0 and t['actual_stream_recipe_triangles']==0 and t['actual_new_colliders']==0 and t['physics_or_score_writes']==0,'actual source reflectance, no authored water, no physical edits')
    ck(m['actual_pbr_maps']==[[base+'_albedo.jpg',base+'_normal.jpg',orm] for base,orm in zip(BASES,ORM)],'actual six complete metric PBR source sets')
    if positive:
        ck(m['actual_palette'] and m['actual_sward'] and t['source_palette_active'] and t['photometric_sward_active'] and m['actual_sward_color']=='res://assets/irish_photometric_sward/sward_color_premul_linear.webp' and m['actual_sward_data']=='res://assets/irish_photometric_sward/sward_normal_rough_premul.webp','actual optional source palette and real Foliage008 texture inputs')
    else:ck('actual_palette' not in m and 'actual_sward' not in m and 'source_palette_active' not in t and 'photometric_sward_active' not in t,'stock/negative exact original material source, no new allocation')
    light=a['actual_lighting'];ck(light['physical_units'] and light['source_sky']=='res://assets/skies/sunflowers_puresky.hdr' and light['source_lux']>0 and light['shadow_enabled'],'actual original native physical lighting, no clear-day override')
    names=['00-actual-c-ready','01-near-improved-grass','02-midfield-valley','03-mapped-wet-grassland','04-far-flank-crest','05-close-optical-sward']
    rows=v['rows'];ck([q['name'] for q in rows]==names,'exact predeclared five original C views and fixed close optical source')
    ck(rows==[json.loads(x) for x in (d/'views.partial.jsonl').read_text().splitlines() if x],'all durable original view receipts')
    hashes=[];prior_png_matches={}
    for i,q in enumerate(rows):
        p=d/q['path'];ck(p.parent==d and p.name==q['name']+'.png' and sha(p)==q['sha256'],'exact actual PNG '+q['name'])
        with Image.open(p) as im:im.load();ck(im.size==(1280,720) and im.format=='PNG' and any(b-a>25 for a,b in im.convert('RGB').getextrema()),'actual original nonblank raster '+q['name'])
        hashes.append(q['sha256'])
        if i<5:
            prior=profile['prior_exact_native_pose_receipts'][i]
            ck(all(q[k]==prior[k] for k in ('name','view_eye','view_basis','view_focus','fov','terrain')),'exact previous actual positive native source pose '+q['name'])
            prior_png_matches[q['name']]=q['sha256']==prior['sha256']
        ck(finite(q['tire']) and finite(q['view_eye']) and all(finite(x) for x in q['view_basis']) and q['actual_camera_current'] and q['eye_clearance_m']>.15,'actual physical camera clear above source '+q['name'])
        ck(q['tire']==v['initial_tire'] and q['tire_freeze'] and q['state']=='READY' and q['score']==0 and q['hits']=={} and q['path_m']==0,'actual untouched career READY '+q['name'])
        ck(q['inspection_only']==(i>0) and q['launch_controls_visible']==(i==0),'actual READY versus labeled geography '+q['name'])
        t=q['terrain'];ck(t['actual_physical_surface']=='GRASS' and t['actual_water_site']<0 and abs(t['world_height_m']-t['source_height_m'])<.001 and abs(t['source_collision_height_m']-t['source_height_m'])<.001,'actual source grass physical height and no authored water '+q['name'])
        if i>0:ck(t['actual_source_class']==[12,12,22,12,12][i-1] and t['ray']['found'] and t['ray']['height_error_m']<=.025,'actual physical native source triangle and class '+q['name'])
        habitat(q['actual_habitat'],True,q['name'])
    ck(len(set(hashes))==6,'actual distinct original source views')
    trace=[json.loads(line) for line in (d/'actual.jsonl').read_text().splitlines() if line.strip()]
    ck(not any(e['event'] in ('launch','career_hit','score','first_career_impact_feedback','impact_cinematic_enter') for e in trace),'no gameplay launch, hit, score or cinematic claim')
    layout=[e['data'] for e in trace if e['event']=='irish_actual_dingle_targets']
    rings=[e['data'] for e in trace if e['event']=='route_ring_layout']
    ck(len(layout)==1 and layout[0]['prior_target_count']==0 and layout[0]['prior_wildlife_count']==0 and len(layout[0]['actual_props'])==69 and len(layout[0]['actual_animals'])==47 and not layout[0]['rejected'] and layout[0]['actual_target_count']==116,'actual source placement trace and no legacy targets')
    ck(len(rings)==1 and rings[0]['actual_dingle_c'] and rings[0]['ground']==3 and rings[0]['air']==0 and not rings[0]['ramp'],'actual C ground-only source rings, no artificial old ramp')
    summary={'images':len(rows),'source_receipt':a,'prior_actual_positive_png_byte_matches':prior_png_matches}
except Exception as exc:errors.append(type(exc).__name__+': '+str(exc))
out={'source':profile['source'],'arm':arm,'errors':errors,'summary':summary,'editorial_status':'HOLD; actual software native only, no gameplay impact or full map acceptance','public_release':False}
(raw/'independent.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps({'arm':arm,'errors':errors,'images':summary.get('images',0)},indent=2));sys.exit(bool(errors))
