#!/usr/bin/env python3
"""Actual coherent Dingle C landscape source inspection, never gameplay cue acceptance."""
import json,hashlib,math,sys,copy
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
    v=json.loads((d/'report.json').read_text());positive=True;art_positive=True;relief_positive=arm=='positive';fog_positive=True
    ck(v['source']==profile['source'] and v['arm']==arm and (d/'native.exit').read_text().strip()=='0','actual exact native arm and zero exit')
    ck(v['checks']>0 and v['failures']==0 and v['save_unchanged'] and v['landscape_inspection_only'] and not v['gameplay_cue_claim'] and not v['editorial_accepted'] and not v['whole_map_accepted'] and not v['physical_gpu_claim'],'actual fixture gates and no gameplay/editorial/hardware claims')
    ck(v['renderer']=='forward_plus' and v['driver']=='vulkan' and any(x in v['adapter'].lower() for x in ('llvmpipe','lavapipe')) and v['taa'] and v['msaa']==1 and v['scale']==1 and v['engine']['major']==4 and v['engine']['minor']==8,'actual full-quality software Vulkan native renderer')
    ck(v['actual_flags'][:len(profile['flags'])]==profile['flags'] and (d/'flags.txt').read_text().splitlines()==profile['flags'],'actual immutable C profile flags')
    f=v['feature_state'];ck(len(f)==profile['registry_count']==137,'actual complete137-definition registry')
    for key,want in profile['bindings'].items():
        q=f.get(key,{});ck(q.get('runtime_effective') is want and q.get('cli_locked') is (key not in profile['unlocked_keys']) and q.get('saved') is False,'actual requested runtime binding '+key)
    a=v['actual_source_receipt']
    ck(v['source_profile']=='res://scripts/irish_dingle_coherent_terrain.gd' and a['world_has_actual_c'] and a['loaded'] and a['active'] and not a['authored_pond_active'],'actual ordinary coherent C terrain, authored pond OFF')
    ck((a['source_height_sha'],a['source_class_sha'],a['source_apron_sha'])==(HEIGHT,CLASS,APRON) and a['native_height_posts']==346801 and a['native_class_bytes']==693602 and a['native_apron_posts']==140250 and a['fine_spacing_m']==2 and a['coarse_spacing_m']==8 and not a['dense_geometry'] and a['source_min']==[-160,-480] and a['source_max']==[1280,480],'actual exact georeferenced source arrays/bounds and 2m native geometry')
    ck(len(a['actual_apron_vertices'])==4 and min(a['actual_apron_vertices'])>0,'actual four rendered source apron meshes')
    ck((a['actual_props'],a['actual_animals'],a['actual_physical_target_count'],a['actual_wildlife'])==(113,56,169,56),'actual original C target inventory only')
    ck(abs(v['initial_tire'][0]+10)<.001 and abs(v['initial_tire'][2]+210)<.001,'actual ordinary new crest source seat')
    g=a['visual_terrain'];ck(g['normal_active'] and g['vista_active'] and len(g['aprons'])==4 and len(g['rings'])==96,'actual baseline native source normal and wider vista ON every arm')
    ck(a['actual_source_array_digests']==[HEIGHT,CLASS,APRON],'actual in-memory complete terrain source arrays before scene inspection')
    r=g['actual_ring_receipt'];ck((g['actual_ring_nodes'],g['actual_ring_vertices'],g['actual_ring_triangles'],g['actual_ring_collision_objects'])==(96,269126,509784,0) and (r['mesh_tiles'],r['vertices'],r['triangles'],r['colliders'])==(96,269126,509784,0) and r['source_height_sha']=='6f7f09b5fa3feb6ebbcee0549d410dea15f1ef6f7729d6610de15442c13ea66e' and r['source_water_sha']=='57727d9fd531132b850c1da45e1b33b0742635aa71f0ba3e15be30625fe96780','actual same complete geographic source ring meshes and zero exterior collider')
    for part in ('aprons','rings'):
        ck(len({m['name'] for m in g[part]})==len(g[part]) and all(m['vertices']>0 and m['faces']>0 and all(len(m[k])==64 for k in ('vertex_sha','normal_sha','uv_sha','index_sha')) for m in g[part]),'all actual full rendered source mesh arrays '+part)
    shader='res://shaders/irish_dingle_c_apron_art.gdshader'
    ck(g['all_aprons_same_material'] and g['all_rings_same_material'] and g['all_exterior_shared_material'] is True,'actual already qualified shared exterior source material on all arms')
    ck(all(m['shader']==(shader if art_positive else 'res://shaders/irish_dingle_c_surface_material.gdshader') for m in g['aprons']) and all(m['shader']==(shader if art_positive else 'res://shaders/irish_dingle_wide_vista.gdshader') for m in g['rings']),'actual selected shader on every rendered old apron and wide ring')
    tx=g['actual_texture_receipt'];ck(tx['actual_wbm_bytes']==263169 and tx['actual_wbm_size']==[513,513] and tx['actual_wbm_sha']=='e6f7accbaf46def45d78e0ce2e25ee59d9054874cd41f3d4bf6a41e5a603d0f8','actual exact row-major official WBM texture bound all arms')
    art=g['actual_art_receipt']
    if art_positive:
        ck(tx['actual_atlas_bytes']==10725712 and tx['actual_atlas_size']==[1493,1796] and tx['actual_atlas_rgba8'] and tx['actual_wbm_enabled'] and tx['actual_atlas_sha']=='420e91b7aa2bff6e1a21b6e7ff26349e9059b4101ed9eadcdf81b338acea9598','actual exact native bound source class/OID and relative macro combined atlas')
        ck(art['source']=='actual_dingle_c_verified_local_apron' and art['source_class_oid_sha']=='da2354a09687e8f10ea7610b647f52a0252869d96ec7ef2b0a4e363642d930cc' and art['source_macro_sha']=='a20c1718b6d7d78d07c9fa47e6cafe8bc2da421f5da02551d95449c494a2a733' and art['source_apron_sha']==APRON and art['source_water_sha']==r['source_water_sha'] and art['source_posts']==2235021 and art['macro_posts']==89401 and art['physical_edits']==0 and art['water_or_traction_writes']==0 and art['source_exterior_only'] and art['shared_actual_ring_material'] and art['actual_shader']==shader and art['actual_physical_shader']==('res://shaders/irish_dingle_c_grass_relief.gdshader' if relief_positive else 'res://shaders/irish_dingle_c_surface_material.gdshader'),'actual optional source receipt and unchanged physical original shader')
    else:ck(art=={} and 'actual_atlas_bytes' not in tx,'stock/explicit negative no geographic art allocation')
    light=a['actual_lighting'];ck(light['physical_units'] and light['source_sky']=='res://assets/skies/sunflowers_puresky.hdr' and light['source_lux']==72000 and light['source_temperature']==5550 and light['shadow_enabled'],'actual original current native physical lighting')
    ck(light['exposure_f']==9 and light['exposure_iso']==125 and abs(light['exposure_shutter']-197.530868530273)<.0001 and abs(light['source_angular_distance']-.860000014305115)<1e-6 and light['source_sky_rotation']==[0,0,0] and all(abs(x-y)<1e-6 for x,y in zip(light['source_sun_direction'],[-.42917862534523,.683273792266846,.590713679790497])),'actual current native f9/ISO125/shutter and exact original stock solar angle/direction, no source sun calibration applied')
    ck(light['fog_only_active'] is fog_positive and abs(light['fog_density']-(.00024 if fog_positive else .00062))<1e-8,'actual verified common fog density all arms; independent material-only contrast')
    daylight=light['source_clear_air_receipt'];ck(daylight['fog_only'] and not daylight['source_solar_direction_applied'] and not daylight['source_solar_diameter_applied'] and not daylight['observed_dingle_weather'] and daylight['source_sha256']=='430861cb722951c1eeff3b3c5762e7e73a610fcffc4186b5d828c5e7557fe1b4','actual verified source solar data diagnostic only; not measured Dingle weather')
    look=v['actual_geographic_lookouts'];ck(set(look)=={'geographic-local-apron-lookout','geographic-coast-lookout','geographic-open-water-lookout'},'all three explicit labeled geographic inspection camera receipts')
    l=look['geographic-local-apron-lookout'];w=look['geographic-coast-lookout']
    ck(l['intended_source_xz']==[1405,895] and l['target_error_m']<=2 and l['source_class']==22 and l['source_oid']==1511975 and l['source_macro_alpha']==255 and l['first_actual_mesh']['node'].startswith('ScenicApron_'),'actual first rendered native mesh intersection with certified local grass source')
    ck(w['intended_source_xz']==[160,1536] and w['target_error_m']<=2 and w['wbm_class']==1 and w['first_actual_mesh']['node'].startswith('ActualDingleVista_') and w['first_actual_mesh']['point'][1]>=2.0,'actual first mesh intersection with original ambiguous ocean-source category, high shore mineral fallback retained')
    offshore=look['geographic-open-water-lookout'];hit=offshore['first_actual_mesh'];ck(offshore['intended_source_xz']==[960,1984] and offshore['target_error_m']<=2 and offshore['wbm_class']==1 and offshore['source_ocean_5x5_count']==25 and offshore['source_raw_height_min']==offshore['source_raw_height_max']==0 and hit['node'].startswith('ActualDingleVista_') and abs(hit['point'][1]+.23397779956)<.005 and hit['actual_triangle_y_span_m']<1e-5 and hit['actual_triangle_up_normal_y']>.99999,'actual true flat offshore visual source: 25 official ocean source posts/raw h0 and first actual rendered native flat source triangle; no physical water/depth claim')
    def faces(q):return bool(q) and len({tuple(x['position']) for x in q})==len(q) and all(x['face_vertices']>0 and x['face_vertices']%3==0 and len(x['face_sha'])==64 for x in q)
    ck(faces(a['physical_faces']),'actual physical concave face source hashes')
    inv=v['initial_inventory'];ck(len(inv)==169 and len(set(x['id'] for x in inv))==169 and all(x['source_placement'] and x['id'].startswith('B0-DINGLE-') and x['source_polygon']>0 and x['mass']>0 and not x['broken'] for x in inv),'actual source-positioned physical actors, no inherited legacy IDs')
    ck(all(x['skeletal'] for x in inv if x['id'].startswith('B0-DINGLE-FAUNA-')) and all(x['body_freeze'] for x in inv if x['id'].startswith('B0-DINGLE-PROP-')),'actual source licensed skeletal animals and frozen physical props before launch')
    ck(v['inspection_inventory']==v['final_inventory'] and v['initial_tire']==v['final_tire'],'actual inspection-only physical inventory and tire unchanged')
    habitat(a['actual_habitat'],positive,'initial')
    m=a['actual_material']
    if positive:
        t=m['receipt']
        ck(m['bound'] and m['source_ok'] and m['same_habitat_owner'] and m['actual_shader']==('res://shaders/irish_dingle_c_grass_relief.gdshader' if relief_positive else 'res://shaders/irish_dingle_c_surface_material.gdshader') and t.get('grass_relief_active',False) is relief_positive and not t.get('dirt_pbr_active',False),'actual C shader bound to exact shared source habitat')
        ck(m['actual_atlas_size']==[721,1178] and m['actual_atlas_rgba_float'] and m['actual_atlas_bytes']==13589408 and m['actual_atlas_sha']==t['atlas_sha'],'actual bound native float source atlas exact raw bytes')
        ck(t['source_name']=='actual_dingle_c' and t['height_sha']==HEIGHT and t['class_sha']==CLASS and t['native_posts']==346801 and t['source_support_cells']==302112 and t['physical_grass_support_cells']==249082 and t['field_posts']==21901 and t['field_valid']==15576 and t['macro_valid']==9949 and t['water_recipe_triangles']==0 and t['actual_stream_recipe_triangles']==0 and t['actual_new_colliders']==0 and t['physics_or_score_writes']==0,'actual source reflectance, no authored water, no physical edits')
        ck(m['actual_pbr_maps']==[[base+'_albedo.jpg',base+'_normal.jpg',orm] for base,orm in zip(BASES,ORM)],'actual six complete metric PBR source sets')
        if relief_positive:
            h=m['actual_height_maps']
            ck(len(h)==2 and h[0]['path']=='res://assets/irish_turf_relief/grass005_height.jpg' and h[0]['size']==[1024,1024] and h[0]['actual_mips']>0 and h[1]['path']=='res://assets/irish_turf_relief/grass001_height.jpg' and h[1]['size']==[2048,2048] and h[1]['actual_mips']>0 and m['actual_dirt_uniform'] is False,'actual exact two source height textures with native mips and no DIRT override')
        else:ck('actual_height_maps' not in m and 'actual_dirt_uniform' not in m,'exact original OFF material has no newly bound height textures')
    else:ck(not m['bound'] and m['actual_shader']!='res://shaders/irish_dingle_c_surface_material.gdshader','actual source material explicitly OFF')
    names=['00-actual-c-ready','01-near-improved-grass','02-midfield-valley','03-mapped-wet-grassland','04-far-flank-crest','05-geographic-local-apron-lookout','06-geographic-coast-lookout','07-geographic-open-water-lookout','08-near-mapped-hedge-ground','09-near-mapped-way-ground','10-near-mapped-channel-mud','11-near-mapped-dry-heath','12-mid-mapped-hedge-ground','13-near-improved-grass-relief','14-near-wet-grass-protected-control','15-near-amenity-grass-relief','16-near-dry-grass-relief','17-distant-dry-grass-no-relief','18-grass-dolly-01','19-grass-dolly-02','20-grass-dolly-03','21-grass-dolly-04']
    rows=v['rows'];ck([q['name'] for q in rows]==names,'exact original eight C views and fourteen specific source-ground inspection views')
    ck(rows==[json.loads(x) for x in (d/'views.partial.jsonl').read_text().splitlines() if x],'all durable original view receipts')
    hashes=[]
    for i,q in enumerate(rows):
        p=d/q['path'];ck(p.parent==d and p.name==q['name']+'.png' and sha(p)==q['sha256'],'exact actual PNG '+q['name'])
        with Image.open(p) as im:im.load();ck(im.size==(1280,720) and im.format=='PNG' and any(b-a>25 for a,b in im.convert('RGB').getextrema()),'actual original nonblank raster '+q['name'])
        hashes.append(q['sha256'])
        if i<7:
            prior=profile['prior_fog_native_view_receipts'][i];stable=copy.deepcopy(q['terrain']);stable['ray'].pop('collider')
            ck(profile['prior_fog_native_run']==53198983951 and profile['prior_fog_native_positive_raw_sha256']=='9ec99a5aba35f6bd1eac318fea809503a2b07d165e1816887fe4dee01d63fb46' and all(q[k]==prior[k] for k in ('name','view_eye','view_basis','view_focus','fov','camera_far','tire','physical_faces')) and stable==prior['terrain'],'exact prior verified fog native pose and stable actual source numeric terrain/physical faces '+q['name'])
        ck(finite(q['tire']) and finite(q['view_eye']) and all(finite(x) for x in q['view_basis']) and q['actual_camera_current'] and q['eye_clearance_m']>.15,'actual physical camera clear above source '+q['name'])
        ck(q['tire']==v['initial_tire'] and q['tire_freeze'] and q['state']=='READY' and q['score']==0 and q['hits']=={} and q['path_m']==0,'actual untouched career READY '+q['name'])
        ck(q['inspection_only']==(i>0) and q['launch_controls_visible']==(i==0),'actual READY versus labeled geography '+q['name'])
        t=q['terrain'];ck(t['actual_physical_surface']==('DIRT' if 8<=i<=12 else 'GRASS') and t['actual_water_site']<0 and abs(t['world_height_m']-t['source_height_m'])<.001 and abs(t['source_collision_height_m']-t['source_height_m'])<.001,'actual source grass physical height and no authored water '+q['name'])
        if i>0:ck(t['actual_source_class']==[12,12,22,12,12,12,12,11,21,16,9,11,12,22,1,8,12,12,12,12,12][i-1] and t['ray']['found'] and t['ray']['actual_terrain_owner'] and t['ray']['height_error_m']<=.025,'actual physical native source triangle and class '+q['name'])
        ck(faces(q['physical_faces']),'actual physical mesh source after region sync '+q['name'])
        ck(q['camera_far']>10000,'actual common scoped real-wide source far camera '+q['name'])
        if i<8:habitat(q['actual_habitat'],positive,q['name'])
    ck(len(set(hashes))==22,'actual distinct original source views')
    patches=v['actual_ground_patches'];ck(set(patches)=={x[3:] for x in names[8:]},'exact new physical source patch receipts')
    for name,expected in zip(names[8:],[11,21,16,9,11,12,22,1,8,12,12,12,12,12]):
        q=patches[name[3:]];hits=q['actual_center_and_four_corners']
        mapping=q['actual_camera_pixel_mapping']
        ck(mapping['actual_logical_size']==[1600,900] and mapping['actual_raster_size']==[1280,720] and mapping['actual_logical_origin']==[0,0] and mapping['actual_center_logical']==[800,450] and mapping['actual_center_round_trip_error_px']<=.1 and mapping['actual_center_basis_direction_error']<=.0001,'actual Camera3D PNG-to-logical center basis and projection round-trip '+name)
        ck([x['logical_pixel'] for x in hits]==[[800,450],[750,400],[850,400],[750,500],[850,500]] and all(x['actual_round_trip_error_px']<=.1 for x in hits),'exact actual PNG corner to viewport logical pixel and ray round-trip '+name)
        ck(q['accepted'] and q['expected_class']==expected and len(hits)==5 and [x['pixel'] for x in hits]==[[640,360],[600,320],[680,320],[600,400],[680,400]],'five literal actual projected native source rays '+name)
        ck(all(x['actual_source_class']==expected and x['actual_physical_surface']==('GRASS' if expected in (1,8,12,22) else 'DIRT') and x['actual_water_site']<0 and x['actual_hit']['actual_physical_c_material'] for x in hits),'exact actual native physical C owner, mapped class, no water recipe '+name)
        near=name.endswith('-grass-relief') or 'grass-dolly-' in name
        ck(q['expect_relief_scope'] is near and all((x['actual_shader_scope_weight']>.2 and x['actual_source_oid']>0 and .15<x['actual_visual_view_cos']<.995) if near else x['actual_shader_scope_weight']==0 for x in hits),'exact actual native interpolated view-normal and same-owner source relief scope '+name)
    trace=[json.loads(line) for line in (d/'actual.jsonl').read_text().splitlines() if line.strip()]
    ck(not any(e['event'] in ('launch','career_hit','score','first_career_impact_feedback','impact_cinematic_enter') for e in trace),'no gameplay launch, hit, score or cinematic claim')
    layout=[e['data'] for e in trace if e['event']=='irish_actual_dingle_targets']
    rings=[e['data'] for e in trace if e['event']=='route_ring_layout']
    ck(len(layout)==1 and layout[0]['prior_target_count']==0 and layout[0]['prior_wildlife_count']==0 and len(layout[0]['actual_props'])==113 and len(layout[0]['actual_animals'])==56 and not layout[0]['rejected'] and layout[0]['actual_target_count']==169,'actual source placement trace and no legacy targets')
    ck(len(rings)==1 and rings[0]['actual_dingle_c'] and rings[0]['ground']==3 and rings[0]['air']==0 and not rings[0]['ramp'],'actual C ground-only source rings, no artificial old ramp')
    summary={'images':len(rows),'source_receipt':a}
except Exception as exc:errors.append(type(exc).__name__+': '+str(exc))
out={'source':profile['source'],'arm':arm,'errors':errors,'summary':summary,'editorial_status':'HOLD; actual software native only, no gameplay impact or full map acceptance','public_release':False}
(raw/'independent.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps({'arm':arm,'errors':errors,'images':summary.get('images',0)},indent=2));sys.exit(bool(errors))
