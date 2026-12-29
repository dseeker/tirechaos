#!/usr/bin/env python3
"""Independent native image/clock/real-event verifier. Not editorial review."""
import argparse, hashlib, json, math, re, sys
from pathlib import Path
from PIL import Image

def need(ok, what):
    if not ok: raise ValueError(what)

def sha(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        while block:=f.read(1024*1024): h.update(block)
    return h.hexdigest()

def safe_file(base,name):
    need(type(name) is str and re.fullmatch(r'[A-Za-z0-9_./-]+',name) and not Path(name).is_absolute(),'unsafe filename')
    raw=base/name; p=raw.resolve(); need(p.is_relative_to(base.resolve()) and p.is_file() and not raw.is_symlink(),'missing or escaped raw file')
    return p

def validate(path,tag,source,device):
    d=json.loads(path.read_text()); base=path.parent
    need(d.get('format')==1 and d.get('source_commit')==source and d.get('release_tag')==tag,'wrong exact release identity')
    need(d.get('technical_gate_passed') is True and d.get('editorial_accepted') is False,'native gate red or illicit editorial self-acceptance')
    need(d.get('renderer')=='forward_plus' and d.get('driver')=='vulkan' and d.get('adapter'),'actual native renderer missing')
    if device=='software':need(re.search(r'llvmpipe|lavapipe',d['adapter'],re.I),'actual software adapter missing')
    need(d.get('engine','').startswith('4.8') and d.get('fps')==30 and d.get('frame_size')==[1280,720],'wrong engine/native frame schedule')
    take=d.get('expected_class');need(take in ('everest-impact','scenery-motion','everest-vista'),'unsupported take class')
    need(d.get('availability')=='released' and d.get('staged') is (take in ('everest-impact','everest-vista')) and len(d.get('initial_pose',[]))==4 and len(d.get('initial_velocity',[]))==3,'actual staged/natural initial witness missing')
    for key in ('quality','scene','world','tire','camera'):need(type(d.get(key)) is str and d[key],f'missing actual setting {key}')
    need(type(d.get('seed')) is int and '--v04-world-preview' in d.get('flags',[]) and '--baseline-world-preview' not in d['flags'],'wrong source release settings')
    fs=d['frames']; need(len(fs)==150,'incomplete frame sequence'); unique=set(); prev=None
    for i,r in enumerate(fs):
        need(r.get('index')==i and type(r.get('physics_tick')) is int and type(r.get('process_frame')) is int,'missing exact frame/tick IDs')
        if prev is not None:need(r['physics_tick']-prev['physics_tick']==4 and r['process_frame']-prev['process_frame']==1,'not actual 4-tick consecutive frame cadence')
        prev=r
        p=safe_file(base,r['path']);need(p.name==f'frame_{i:04d}.png' and sha(p)==r['sha256'],'raw frame byte hash mismatch')
        with Image.open(p) as im:need(im.format=='PNG' and im.size==(1280,720),'wrong raw PNG size');im.verify()
        with Image.open(p) as im:im.load()
        unique.add(r['sha256']);need(r.get('draw_calls',0)>0 and r.get('primitives',0)>0 and r.get('actual_framebuffer')==[1280,720],'missing actual native draw evidence')
        need(len(r.get('camera_pose',[]))==4 and all(len(v)==3 and all(type(x) in (int,float) and math.isfinite(x) for x in v) for v in r['camera_pose']),'invalid actual camera pose')
    need(len(unique)>=147,'substantial duplicate raw images')
    diag=d.get('diagnostics',{}); need(diag.get('headless_route_only') is False and not diag.get('errors'),'headless or rejected native result')
    c=diag.get('actual_capture_clock',{}); rows=c.get('frame_rows',[]);warm=c.get('warmup_rows',[])
    need(c.get('actual_physics_ticks')==600 and abs(c.get('actual_unscaled_total',0)-5)<.002 and c.get('warmup_consecutive',0)>=3 and len(rows)==150 and 4<=len(warm)<=12,'actual 5s/600 tick clock witness missing')
    prev=warm[-1]; elapsed=0.0
    for a,b in zip(rows,fs):
        need(a.get('accepted') is True and a.get('valid_process') is True and a['physics_tick']==a['post_physics_tick']==b['physics_tick'] and a['process_frame']==a['post_process_frame']==b['process_frame'],'clock/frame postdraw mismatch')
        need(a['process_frame']-prev['process_frame']==1 and a['physics_tick']-prev['physics_tick']==4 and a['physics_advance']==4 and a['process_advance']==1,'clock IDs/advances inconsistent')
        need(abs(a['actual_unscaled_delta']-1/30)<.002 and abs(a['actual_scaled_delta']-a['actual_unscaled_delta']*a['actual_step_scale'])<1e-8 and abs(a['actual_step_scale']-prev['actual_time_scale_after'])<1e-8,'clock scale/delta mismatch')
        need(abs(a['actual_time_scale_after']-b['time_scale'])<1e-8,'actual time-scale mismatch');elapsed+=a['actual_unscaled_delta'];prev=a
    need(abs(elapsed-5)<.002,'measured actual raw sequence is not 5 seconds')
    tr=d['trace']; trace=safe_file(base,tr['path']);need(sha(trace)==tr['sha256'],'real trace hash mismatch')
    events=[json.loads(line) for line in trace.read_text().splitlines() if line.strip()]
    need(events and all(x['seq']==i+1 for i,x in enumerate(events)),'invalid actual trace sequence')
    session=events[0];need(session['event']=='session_start' and session['data']['renderer']=='forward_plus' and session['data']['engine']==d['engine'] and session['data']['physics_hz']==120,'real native session mismatch')
    q=d['event']; matches=[x for x in events if x['seq']==q['seq'] and x['physics_tick']==q['physics_tick'] and x['event']==q['name']]
    need(len(matches)==1 and fs[0]['physics_tick']<=q['physics_tick']<=fs[-1]['physics_tick'] and matches[0]['data'],'qualified event absent from actual native take window')
    e=matches[0]['data']; take=d['expected_class']
    if take=='everest-impact':need(q['name']=='physical_target_hit' and e.get('id')=='EVEREST-TARGET-1474' and e.get('source')=='tire' and e.get('speed_mps',0)>=25 and e.get('normal_impulse_ns',0)>0,'not actual named high-speed solver impact')
    else:
        velocity=e.get('velocity');speed=math.sqrt(sum(x*x for x in velocity)) if isinstance(velocity,list) and len(velocity)==3 else e.get('speed',0)
        need(q['name']=='sample' and speed>=(20 if take=='everest-vista' else 8),'not actual high-speed movement sample')
        if take=='everest-vista':
            witness=d['staged_vista_witness']; director=e['director']
            need(d['world']=='everest' and d['camera_type']=='wide' and director['camera']=='CLIFF REVEAL' and director['clearance_m']>22 and witness['camera_written'] is False and witness['target_written'] is False and witness['initial_clearance_m']>22,'staged genuine automatic vista source witness missing')
            drop=fs[0]['observation']['position'][1]-min(r['observation']['position'][1] for r in fs)
            air=sum(r['observation']['actual_tire_clearance_m']>22 and r['observation']['velocity'][1]<-10 for r in fs)
            need(drop>20 and air>=34 and abs(drop-witness['actual_vertical_drop_m'])<1e-5 and air==witness['actual_airborne_frames'],'actual staged airborne body evidence missing')
        need(fs[-1]['observation']['actual_path_m']-d['capture_start_path_m']>12 and len(d.get('capture_start_pose',[]))==4,'actual natural mid-route distance witness missing')
    full=sum(x['observation']['full_frame'] and x['observation']['line_clear'] for x in fs)
    close=sum((.12 if take=='everest-impact' else (.018 if d.get('camera_type')=='wide' else .08))<=x['observation']['height_ratio']<=.9 for x in fs)
    pairs=sum(x['observation']['full_frame'] and x['observation']['line_clear'] and x['observation'].get('target',{}).get('visible_projected',False) and abs(x['physics_tick']-q['physics_tick'])<=72 for x in fs)
    need(full>=113 and (close>=75 and pairs>=5 if take=='everest-impact' else close>=90),'actual whole-tire/target framing gates not met')
    camera_type=d.get('camera_type');need(camera_type in ('formation-drone','skate','impact-orbit','wide'),'actual selected camera type missing')
    keys=('sun_flare','distortion','chromatic_aberration','depth_of_field','film_noise','lens_dirt')
    effects=d.get('lens_effects',{});need(set(effects)==set(keys),'actual lens-effect set incomplete')
    for key in keys:
        per=[r['lens_effects'][key] for r in fs]
        active=[i for i,x in enumerate(per) if x.get('active') is True]; aggregate=effects[key]
        first=per[active[0]] if active else per[0]
        need(aggregate.get('active')==bool(active) and aggregate.get('active_frames')==len(active) and aggregate.get('actual_active_frame_indices')==active and aggregate.get('first_active_frame')==(active[0] if active else -1),'actual per-frame lens aggregate mismatch')
        need(aggregate.get('implemented')==any(x.get('implemented') is True for x in per) and aggregate.get('source')==first.get('source') and aggregate.get('value')==first.get('value'),'actual lens source/value mismatch')
        need(aggregate.get('raster_visibility_review_required') is True,'lens readback falsely declares raster acceptance')
    need(effects['film_noise']['active'],'native film grade/grain shader branch absent')
    if camera_type in ('formation-drone','skate'):
        expected=1 if camera_type=='formation-drone' else 3;name='FORMATION DRONE' if expected==1 else 'SKATE CAM'
        need(sum((r['observation'].get('camera_view',expected)==expected if take=='everest-impact' else True) and r['observation']['camera_actual']==name for r in fs)>=135,'actual requested camera view mismatch')
        if camera_type=='skate':need(effects['distortion']['active'] and effects['chromatic_aberration']['active'],'actual skate lens uniforms absent')
    elif camera_type=='wide':
        need(take in ('scenery-motion','everest-vista') and not effects['depth_of_field']['active'],'wide requires actual scenery and deep-focus lens')
        geography=d['world'] in ('swiss','everest'); wanted='CLIFF REVEAL' if geography else ('OVERHEAD' if d['world']=='industrial' else 'DRONE')
        need(bool(d.get('wide_auto_vista'))==geography and sum(r['observation']['camera_actual']==wanted for r in fs)>=(34 if geography else 135),'actual wide source view not witnessed')
    else:
        orbit=[r for r in fs if r['observation']['impact_active']]
        need(108<=len(orbit)<=125 and min(r['time_scale'] for r in orbit)<=.35 and abs(fs[-1]['time_scale']-1)<1e-8 and effects['depth_of_field']['active'],'actual released orbit/time/selective optic gate')
    if d.get('lens_sun_required') is True:need(effects['sun_flare']['active'] and effects['lens_dirt']['active'],'actual requested solar/dirt active gate')
    if d.get('solar_route') is True:
        witness=d['solar_route_witness']; geometry=[r['observation']['solar_geometry'] for r in fs]; visible=[g for g in geometry if g.get('visible') is True]
        need(d['world']=='irish' and camera_type=='skate' and take=='scenery-motion' and d['staged'] is False and d['settings']['outdoor_atmosphere']==1 and '--atmosphere-pilot-elevation=14' in d['flags'] and witness['camera_written'] is False and witness['target_written'] is False,'actual legal Irish analytic low-sun source route identity')
        need(len(visible)>=20 and len(visible)==witness['actual_geometric_direct_sun_frames'] and all(g['direct_geometry_clear'] is True and g['on_sensor'] is True and abs(g['solar_elevation_deg']-14)<.3 for g in visible),'actual geometric low-sun source angle/occlusion evidence missing')
        need(effects['sun_flare']['active_frames']>=20 and effects['lens_dirt']['active_frames']>=20,'insufficient actual source solar flare/dirt native witnessed frames')
        gameplay_sun=d['quality_actual']['actual_sun'];native_sun=effects['sun_flare']['value']
        need(gameplay_sun['same_gameplay_world'] is True and gameplay_sun['source_selection']=='actual gameplay runtime LensFX bound world light' and abs(gameplay_sun['lux']-native_sun['sun_lux'])<1e-3 and all(abs(x-y)<1e-5 for x,y in zip(gameplay_sun['direction'],visible[0]['direction'])),'actual gameplay source sunlight identity (not Garage showroom) mismatch')
        for r in fs:
            if r['lens_effects']['sun_flare']['active'] or r['lens_effects']['lens_dirt']['active']:
                uv=r['lens_effects']['actual_uniform_initialized'];need(uv['sun_strength'] is True and uv['sun_uv'] is True and uv['dirt_strength'] is True and uv['reduced_backend'] is True,'actual native shader uniforms uninitialized')
        cmp=d.get('solar_lens_comparison',{})
        need(cmp.get('status') in ('actual_same_pose_source_toggle','unavailable'),'missing actual comparison status')
        if cmp['status']=='actual_same_pose_source_toggle':
            on,off=cmp['on'],cmp['off']; file=safe_file(base,off['path'])
            need(on['path']==fs[-1]['path'] and on['sha256']==fs[-1]['sha256'] and on['lens_effects']==fs[-1]['lens_effects'] and sha(file)==off['sha256'] and off['sha256']!=on['sha256'],'actual unchanged on-frame/off-still bytes mismatch')
            with Image.open(file) as im:need(im.format=='PNG' and im.size==(1280,720),'actual L-off still invalid');im.verify()
            with Image.open(file) as im:im.load()
            need(cmp['same_physical_snapshot'] is True and cmp['before_camera']==cmp['after_camera'] and abs(cmp['before_fov']-cmp['after_fov'])<1e-8 and cmp['editorial_accepted'] is False,'actual same paused scene comparison state missing')
            need(on['lens_effects']['sun_flare']['active'] and on['lens_effects']['lens_dirt']['active'] and not off['lens_effects']['actual_overlay_visible'] and not off['lens_effects']['sun_flare']['active'] and not off['lens_effects']['lens_dirt']['active'] and off['draw_calls']>0 and off['primitives']>0,'actual source L-toggle optics state or draws missing')
            toggles=[x for x in events if x['physics_tick']>=fs[-1]['physics_tick'] and x['event']=='lens_effects']
            need(len(toggles)>=2 and toggles[-2]['data']['enabled'] is False and toggles[-1]['data']['enabled'] is True,'actual released public source L off/on trace missing')

    requested=d.get('requested_visual_settings',{})
    if requested:
        quality=d['quality_actual'];actual=d['settings']
        for k in ('quality','film_look','contact_shadows','outdoor_atmosphere'):need(actual.get(k)==requested[k],'actual released visual setting not retained: '+k)
        if requested.get('contact_shadows') is True:need((take not in ('everest-impact','everest-vista') or quality.get('actual_surveyed_cinema_lighting') is True) and quality.get('actual_sun',{}).get('contact_shadows') is True,'actual native surveyed lighting/contact shadow did not bind')
        if requested.get('outdoor_atmosphere',0)>0:need(quality.get('actual_atmosphere_node') is True and (take not in ('everest-impact','everest-vista') or quality.get('actual_survey_sun_occlusion') is False),'actual atmosphere/solar source state mismatch')
        if requested.get('textured_surface') is True:need(any(r['observation'].get('textured_snow',{}).get('enabled') is True and r['observation']['textured_snow'].get('particle_geometry')=='quad atlas' and r['observation']['textured_snow'].get('visible_powder',0)+r['observation']['textured_snow'].get('visible_grains',0)>0 for r in fs),'actual active textured snow particles missing')
        if requested.get('photogrammetry_detail') is True:
            scan=d['route_witness']['actual_scan_target']
            need(scan.get('asset') in ('rock_09','rock_07','boulder_01') and scan.get('actual_convex_points',0)>=4 and scan.get('actual_mass_kg')==480 and scan.get('visual_mesh_bound') is True and scan.get('triangles',0)>0,'actual source-scanned convex loose rock missing; no sphere fallback')
    return {'pass':True,'source_commit':source,'release_tag':tag,'take':take,'camera_type':camera_type,'lens_effects':effects,'actual_pngs':len(fs),'unique_pngs':len(unique),'actual_ticks':600,'event':q,'full_clear_subject_frames':full,'close_frames':close,'projected_pair_near_impact':pairs,'editorial_accepted':False}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--capture',type=Path,required=True);p.add_argument('--tag',required=True);p.add_argument('--commit',required=True);p.add_argument('--device',choices=['software','current'],required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    try:r=validate(a.capture,a.tag,a.commit,a.device)
    except (OSError,ValueError,TypeError,KeyError,AttributeError,IndexError) as e:r={'pass':False,'error':str(e),'editorial_accepted':False}
    a.out.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r));return 0 if r['pass'] else 1

if __name__=='__main__':sys.exit(main())
