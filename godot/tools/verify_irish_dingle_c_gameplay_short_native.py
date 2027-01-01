#!/usr/bin/env python3
"""Verify untouched actual native C game frames are genuine source camera moments."""
import sys,json,hashlib
from pathlib import Path
from PIL import Image,ImageStat
root=Path(sys.argv[1]); profile=json.loads(Path(sys.argv[2]).read_text());source=profile["source"]; heading=int(sys.argv[3]); scope=profile["short_native"]; require_second=bool(scope["require_second"][str(heading)])
errors=[]; checks={}
def ck(n,v):
    checks[n]=bool(v)
    if not v:errors.append(n)
def digest(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
try:
    raw=json.loads((root/'native-capture-report.json').read_text())
    route=[json.loads(s.removeprefix('DINGLE_C_CAMERA_IMPACT_ROUTE ')) for s in (root/'native.log').read_text().splitlines() if s.startswith('DINGLE_C_CAMERA_IMPACT_ROUTE ')]
    r=route[0] if len(route)==1 else {}
    events=[json.loads(s) for s in (root/'trace.jsonl').read_text().splitlines() if s]
    frames=raw.get('actual_frames',[]); frame={x['key']:x for x in frames}
    expected=['00-ready','01-release','02-rolling','03-impact-pair-early','04-impact-pair-mid','05-impact-handoff','06-return']+(['07-second-contact'] if require_second or '07-second-contact' in frame else [])
    ck('exact source, legal heading, actual software Vulkan and untouched gameplay',raw.get('source')==source and raw.get('heading')==heading and r.get('source_sha')==source and r.get('heading')==heading and raw.get('renderer')=='forward_plus' and raw.get('driver')=='vulkan' and str(raw.get('display','')).lower()=='x11' and any(x in raw.get('adapter','').lower() for x in ('llvmpipe','lavapipe')) and raw.get('actual_gameplay_only') and not raw.get('editorial_accepted') and not raw.get('physical_gpu_claim'))
    ck('exact bounded complete short native lifecycle, never full-route qualification',(root/'native.exit').read_text().strip()=='0' and scope['rig_ticks']==600 and raw.get('capture_scope')=='bounded_short_native' and raw.get('planned_rig_ticks')==raw.get('actual_rig_ticks')==600 and r.get('capture_scope')=='bounded_short_native' and r.get('planned_rig_ticks')==600 and raw.get('full_route_claim') is False and r.get('full_route_claim') is False and raw.get('short_require_second')==require_second and r['final']['actual_observed_steps']==600 and len(r['actual_rows'])==601 and r['final']['state']=='RUNNING' and events[-1]['event']=='session_end')
    ck('exact native original current source observability',len(route)==1 and r.get('failures')==0 and set(frame)==set(expected) and len(frames)==len(frame) and raw['draw_requests']==len(frames))
    ck('exact pinned complete source flag list and no subsequent feature overrides',raw.get('flags',[])[:len(profile['flags'])]==profile['flags'] and all(x.startswith(('--native-capture-dir=','--native-expected-material-shader=','--native-expected-atlas-sha=','--native-short-require-second','--c-camera-arm=','--c-camera-fps=','--c-camera-heading=','--c-camera-source=','--trace=','--trace-stride=')) for x in raw.get('flags',[])[len(profile['flags']):]))
    ck('original full native resolution/optics settings',raw['actual_render_scale']==scope['render_scale']==1.0 and raw['actual_taa']==scope['taa'] and raw['actual_msaa']==scope['msaa'] and all((x['actual_width'],x['actual_height'])==tuple(scope['resolution'])==(1280,720) for x in frames))
    ck('all positive source art flags supplied',all('--irish-actual-dingle-c-'+s+'-review' in raw['flags'] for s in ('habitat','low-flora','living-fauna','material')) and '--irish-actual-dingle-c-launch-crest' in raw['flags'] and '--irish-actual-dingle-tire-damping-review' in raw['flags'] and '--irish-dingle-c-fixed-camera-review' in raw['flags'] and '--no-irish-actual-dingle-c-authored-ponds' in raw['flags'])
    mat=raw['actual_material']; receipt=mat.get('receipt',{}); h=raw['actual_habitat_ready']
    ck('actual same licensed source RGBAF texture and six complete PBR bindings',mat.get('bound') and mat.get('same_habitat_owner') and mat.get('source_ok') and mat.get('shader')==scope['expected_material_shader']==raw['expected_material_shader'] and mat.get('actual_atlas_sha')==scope['expected_atlas_sha']==raw['expected_atlas_sha'] and mat.get('actual_atlas_size')==[721,1178] and mat.get('actual_atlas_float') and mat.get('actual_atlas_bytes')==13589408 and mat.get('actual_atlas_sha')==receipt.get('atlas_sha') and len(mat.get('actual_pbr_maps',[]))==6 and all(len(t)==3 and all(t) for t in mat['actual_pbr_maps']))
    ck('actual source physical provenance and no invented water',receipt.get('native_posts')==346801 and receipt.get('source_support_cells')==302112 and receipt.get('physical_grass_support_cells')==249082 and receipt.get('field_valid')==15576 and receipt.get('macro_valid')==9949 and receipt.get('water_recipe_triangles')==0 and r['source_receipt']['height_sha']=='5cad70471c6d1da4d924805bfae7027d83ce077fecb9d624241742b257f77440')
    ck('actual low geometry observer and native animated source',h['source']['source_polygon_count']==491 and h['low_flora']['actual_roots']>0 and h['low_flora']['actual_triangles']>0 and h['low_flora']['actual_tread_observer_bound'] and h['low_flora']['actual_new_colliders']==0 and h['scenic_fauna']['actual_scenic_corvids']>0 and h['scenic_fauna']['actual_pollinators']>0 and h['scenic_fauna']['new_physical_fauna']==0 and h['scenic_fauna']['physics_or_score_writes']==0)
    by=lambda ev:[x for x in events if x['event']==ev]
    launch=by('launch'); first=by('first_career_impact_feedback'); enters=by('impact_cinematic_enter'); exits=by('impact_cinematic_exit')
    ck('actual unique legal launch and physical credited first source event',len(launch)==len(first)==1 and first[0]['data']['target'].startswith('B0-DINGLE-PROP-') and first[0]['data']['direct'] and first[0]['data']['new_scored_hit'] and first[0]['data']['impulse_ns']>0)
    if len(launch)==len(first)==1 and enters and exits and all(k in frame for k in expected):
        l=launch[0]['physics_tick']; f=first[0]['physics_tick']; x=exits[0]['physics_tick']; tid=first[0]['data']['target']
        a,b,c,d,e,g,k=[frame[n] for n in ('00-ready','01-release','02-rolling','03-impact-pair-early','04-impact-pair-mid','05-impact-handoff','06-return')]
        ck('original READY frozen and actual legal release then rolling pre-hit',a['state']=='READY' and a['actual_frozen'] and a['actual_score']==0 and not a['actual_ledger'] and a['actual_physics_frame']<=l and b['state']==c['state']=='RUNNING' and not b['actual_frozen'] and l<=b['actual_physics_frame']<c['actual_physics_frame']<f and not c['actual_cue_active'])
        ck('actual first and mid native frame both pair source target and actual physical tire',all(y['actual_cue_active'] and f<=y['actual_physics_frame']<x and tid in y['actual_ledger'] and y['actual_impact_geometry']['actual_pair_required'] and y['actual_impact_geometry']['actual_pair_target_full'] and y['actual_impact_geometry']['physical_cylinder_framed'] and len(y['actual_impact_geometry']['actual_pair_target_bounds_points'])>=8 for y in (d,e)) and d['actual_elapsed']<e['actual_elapsed'])
        ck('actual deliberate handoff and real camera return',g['actual_cue_active'] and g['actual_impact_geometry']['actual_pair_active'] and not g['actual_impact_geometry']['actual_pair_required'] and bool(g['actual_impact_geometry']['actual_pair_handoff_reason']) and not k['actual_cue_active'] and k['actual_first_used'] and k['actual_physics_frame']>=x and k['actual_shot']==8 and k['actual_geometry']['physical_cylinder_framed'])
        if '07-second-contact' in frame:ck('actual second score target native frame',len(frame['07-second-contact']['actual_ledger'])>=2 and len(r['final']['ledger'])>=2 and frame['07-second-contact']['actual_physics_frame']>k['actual_physics_frame'])
    else:ck('actual complete native event timeline',False)
    image_hashes=[]
    for row in frames:
        p=root/row['file']
        good=p.is_file() and p.name==row['key']+'.png'
        if good:
            im=Image.open(p).convert('RGB'); sh=digest(p); image_hashes.append(sh)
            good=sh==row['sha256'] and im.size==(1280,720) and all(v>3 for v in ImageStat.Stat(im).stddev) and row['actual_fixed_proxy_current'] and not row['actual_owner_current']
        ck('actual original PNG '+row['key'],good)
    ck('unique actual physical frame images',len(image_hashes)==len(set(image_hashes))==len(expected))
    result={'source':source,'heading':heading,'checks':checks,'errors':errors,'score':r.get('final',{}).get('score'),'actual_frames':len(frames),'actual_material_atlas_sha':mat.get('actual_atlas_sha'),'native_renderer':raw.get('adapter'),'capture_scope':'bounded_short_native','actual_rig_ticks':raw.get('actual_rig_ticks'),'full_route_claim':False,'editorial_accepted':False,'public_release':False}
    (root/'native-independent.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2))
except Exception as exc:
    errors.append(type(exc).__name__+': '+str(exc))
    result={'source':source,'heading':heading,'checks':checks,'errors':errors,'capture_scope':'bounded_short_native','full_route_claim':False,'editorial_accepted':False,'public_release':False}
    (root/'native-independent.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2))
raise SystemExit(bool(errors))
