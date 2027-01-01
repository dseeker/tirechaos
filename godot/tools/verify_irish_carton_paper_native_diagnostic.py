#!/usr/bin/env python3
"""Independent small actual native visual smoke; not whole-map or physical GPU acceptance."""
import hashlib,json,math,sys
from pathlib import Path
from PIL import Image
raw,arm,profile=Path(sys.argv[1]),sys.argv[2],json.loads(Path(sys.argv[3]).read_text())
d=raw/'capture'; errors=[]
def ck(ok,m):
    if not ok:errors.append(m)
def sha(x):return hashlib.sha256(x.read_bytes()).hexdigest()
def finite(x):return isinstance(x,list) and len(x)==3 and all(math.isfinite(v) for v in x)
summary={}
try:
    v=json.loads((d/'report.json').read_text())
    ck(v['source']==profile['source'] and v['arm']==arm and (d/'native.exit').read_text().strip()=='0','actual exact native arm and zero exit')
    ck(v['failures']==0 and v['checks']>0 and v['save_unchanged'] and not v['editorial_accepted'] and not v['whole_map_accepted'] and not v['physical_gpu_claim'],'actual fixture gates, save unchanged, no editorial/map/GPU claim')
    ck(v['renderer']=='forward_plus' and v['driver']=='vulkan' and any(x in v['adapter'].lower() for x in ('llvmpipe','lavapipe')) and v['taa'] and v['msaa']==1 and v['scale']==1 and v['engine']['major']==4 and v['engine']['minor']==8,'actual full-quality native software Vulkan')
    ck(v['source_profile']=='res://scripts/irish_regional_terrain.gd','actual ordinary regional Irish terrain not mapped pilot')
    ck(v['actual_flags'][:len(profile['flags'])]==profile['flags'] and (d/'flags.txt').read_text().splitlines()==profile['flags'],'actual immutable editorial flags exactly')
    f=v['feature_state'];ck(len(f)==profile['registry_count']==119,'complete exact 119-definition registry')
    for key,want in profile['bindings'].items():
        q=f.get(key,{});ck(q.get('runtime_effective') is want and q.get('cli_locked') is (key not in profile['unlocked_keys']) and q.get('saved') is False,'actual requested runtime binding '+key)
    a=v['actual_source_receipt'];ck(a['early_district'] and a['broad_saddles'] and a['broad_source'] and a['broad_posts']==9312 and not a['near_source'],'actual new early and broad terrain source, old near source off')
    
    ck(not a['early_energy'] and a['layered_skyline'] and a['layered_posts']==233*227 and a['layered_sha']=='0b50a4df4ccda1042d3acd63b95399e51d8480a77437775efd96687bdeb10a64' and len(a['skyline_mesh_vertices'])==4 and min(a['skyline_mesh_vertices'])>0 and not a['macro'] and not a['exterior_habitat'],'actual corrected layered skyline, V2-equivalent early terrain, unqualified exterior/macro off')
    ck(a['neutral_film'] and a['natural_film'] and abs(a['agx_white']-15)<.01 and abs(a['agx_contrast']-1.32)<.01 and a['turf_shader'] and not a['relief'],'actual neutral film and bound turf shader; unqualified relief off')
    ck(a['bank_bound'] and len(a['bank_stats'])>0 and len(a['height_probe_stats'])==2 and all(x['fallback_queries']==0 for x in a['height_probe_stats'].values()),'actual bound bank eligibility and exact field height cache')
    centers={x['id']:x for x in a['early_centers']};ck(set(centers)=={'west_crest','east_meadow_hollow','east_upper_shoulder','central_field_hollow'} and centers['west_crest']['delta_m']>4 and centers['east_meadow_hollow']['delta_m']< -4 and centers['east_upper_shoulder']['delta_m']>4,'actual source crest/hollow/shoulder terrain contributes before any image')
    ck(a['carton_adapter'] and a['carton_actual_pbr_panels']>0 and a['carton_bad_source_material']==0 and a['authentic_farm_props_art'],'actual bound native photographic carton material and genuine cosmetic source props')
    fauna=a['opening_fauna'];ck(fauna.get('source_ok') and fauna.get('actual_flower_roots',0)>0 and fauna.get('actual_pollinators',0)>0 and fauna.get('actual_scenic_corvids',0)>0 and fauna.get('physics_or_score_writes')==0,'actual source opening flora and animated fauna, no physics writes')
    names={'ready':['00-actual-ready'],'natural-first':['01-natural-rolling','02-actual-first-impact','03-actual-post-impact'],'ground-pond':['04-ground-grass','05-near-pond-dry-bank'],'early-fields':['06-early-west-crest','07-early-east-hollow'],'far-horizon':['08-east-far-flank','09-lower-west-horizon']}[arm]
    fx_arm=profile.get('fx_arm','');ck(v.get('fx_arm','')==fx_arm,'actual separate FX arm identity')
    if fx_arm:names=['00-fx-actual-ready','01-natural-rolling','02-actual-first-impact','03-actual-mid-impact','04-actual-post-impact']
    rows=v['rows'];ck([q['name'] for q in rows]==names,'exact predeclared small native view subset')
    ck(rows==[json.loads(x) for x in (d/'views.partial.jsonl').read_text().splitlines() if x],'all durable native original receipts')
    hashes=[]
    for q in rows:
        p=d/q['path'];ck(p.parent==d and p.name==q['name']+'.png' and sha(p)==q['sha256'],'exact individual native PNG SHA '+q['name'])
        with Image.open(p) as im:im.load();ck(im.size==(1280,720) and im.format=='PNG' and any(b-a>25 for a,b in im.convert('RGB').getextrema()),'full original native pixels '+q['name'])
        hashes.append(q['sha256'])
        ck(finite(q['tire']) and finite(q['view_eye']) and all(finite(x) for x in q['view_basis']),'finite true camera and tire '+q['name'])
        ck(q['eye_clearance_m']>.15 and q['terrain']['opw_active'],'actual camera above source terrain '+q['name'])
        isins=arm in ('ground-pond','early-fields','far-horizon')
        ck(q['inspection_only']==isins,'actual inspection labels '+q['name'])
        if isins:ck(q['score']==0 and q['hits']=={} and q['state']=='READY' and not q['launch_controls_visible'],'inspection never changed physical run '+q['name'])
        else:ck(q['fixed_proxy'] and not q['canonical_current'] and q['hud'].endswith('/cinematic_hud_art.gd'),'actual new game camera and HUD '+q['name'])
    ck(len(set(hashes))==len(hashes),'actual distinct PNG originals')
    trace=[json.loads(line) for line in (d/'actual.jsonl').read_text().splitlines() if line.strip()]
    launches=[e for e in trace if e['event']=='launch']
    if arm=='ready':
        ck(not launches and rows[0]['state']=='READY' and rows[0]['launch_controls_visible'] and rows[0]['hits']=={},'actual ordinary READY no launch')
        rig=rows[0]['director'].get('skate',{})
        ck(rig.get('ready_primed') and abs(rig.get('ready_ordinary_nominal_standoff_m',0)-1.85)<.02,'actual intimate READY physical standoff')
    elif arm=='natural-first':
        ck(len(launches)==1 and launches[0]['data']['speed']==12 and abs(launches[0]['data']['aim'])<1e-8,'one real authoritative default launch')
        feedback=[e for e in trace if e['event']=='first_career_impact_feedback']
        ck(len(feedback)>=1 and feedback[0]['data']['direct'] and feedback[0]['data']['new_scored_hit'] and feedback[0]['physics_tick']-launches[0]['physics_tick']<=300,'actual first solver-credited contact within 2.5s')
        hit_index=2 if fx_arm else 1
        ck(rows[hit_index]['hits'] and rows[hit_index]['score']>0 and rows[-1]['path_m']>1 and all(r['state']=='RUNNING' for r in (rows[1:] if fx_arm else rows)),'actual contact and post-contact motion from same natural run')
        summary['actual_first_contact']=feedback[0] if feedback else None
        if fx_arm:
            enabled=not fx_arm.startswith('legacy')
            paper=fx_arm=='paper-positive'
            ck(v['qa_visual_seed_treatment'] and '--qa-seed-visual-only' in v['actual_flags'] and v['seed_violations']==0,'actual explicit QA-only visual seed treatment')
            seed=v['seed_records'];ck(len(seed)>=4 and all(s['treated'] and not s['was_emitting'] and not s['original_fixed'] and s['actual_fixed'] and s['assigned_seed']==s['actual_seed'] and s['owner'] in ('res://scripts/tire_terrain_fx.gd','res://scripts/impact_spectacle.gd') for s in seed),'actual seed writes only known pre-emission visual particle owners')
            ck(rows[0]['state']=='READY' and rows[0]['score']==0 and rows[0]['hits']=={},'actual unmodified READY before separate seed diagnostic route')
            ck(all(r['actual_fx']['atlas'] is enabled and r['actual_fx']['shard_tier'] is enabled and r['actual_fx']['paper_enabled'] is paper for r in rows),'actual effect runtime masters and narrowly scoped paper flag')
            bursts=[b for r in rows[hit_index:] for b in r['actual_fx']['impact']]
            ck(bool(bursts) and all(b['legacy_air'] is (not enabled) and b['chip']['texture_only'] is enabled and b['air_shader'].endswith('/impact_air_ring.gdshader' if enabled else '/impact_air_ring_legacy.gdshader') and all(x['fixed'] for x in b['emitter_seeds']) for b in bursts),'actual ring shader, source chips and pre-emission QA fixed seeds')
            medium=[q for r in rows[hit_index:] for q in r['actual_fx']['medium']]
            sheets=[q for r in rows[hit_index:] for q in r['actual_fx']['paper']]
            if paper:
                ck(not medium and bool(sheets) and all(q['kind']=='actual_carton_paper' and q['mesh_type']=='ArrayMesh bent closed irregular paper' and q['physical_colliders']==0 and q['visual_only'] and q['count']>=8 and .026<=q['max_extent_m']<=.093 and q['board_thickness_m']==.0026 and q['texture']=='res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg' and q['normal_texture']=='res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg' and q['roughness_texture']=='res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg' and q['actual_contact']==feedback[0]['data']['contact'] for q in sheets),'actual source cardboard PBR, real contact origin, no generic wood medium shards or physical changes')
                ck(any(q['actual_visible']>=3 and q['actual_fluttering']>=2 and q['projected_piece_bbox_px2_max']>=6 and q['projected_piece_bbox_px2_sum']>=20 for q in sheets),'actual visible fluttering source paper, projected silhouette witness (not editorial pixel acceptance)')
            elif enabled:
                ck(bool(medium) and not sheets and all(q['mesh_type']=='ArrayMesh closed jagged solid' and q['physical_colliders']==0 and q['visual_only'] and q['material']=='weathered wood splinter' for q in medium),'actual unchanged existing textured stock/negative wood medium source')
            else:ck(not medium and not sheets,'actual legacy stock/negative no medium or paper')
            summary['fx_bursts']=bursts;summary['fx_medium']=medium;summary['paper']=sheets;summary['seed_records']=seed
    else:
        ck(not launches and all(r['tire']==rows[0]['tire'] for r in rows),'actual camera-only geographic inspections')
    summary.update({'images':len(rows),'source_receipt':a,'qa_seed_treatment_only':True,'prior_production_raw_gate':'RED; unchanged'})
except Exception as exc:errors.append(type(exc).__name__+': '+str(exc))
out={'source':profile['source'],'arm':arm,'errors':errors,'summary':summary,'editorial_status':'HOLD; actual human visual critique and production raw gate separate','public_release':False}
(raw/'independent.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps({'arm':arm,'errors':errors,'images':summary.get('images',0)},indent=2));sys.exit(bool(errors))
