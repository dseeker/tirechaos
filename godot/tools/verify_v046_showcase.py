#!/usr/bin/env python3
"""Independent actual exact v046 mapped carton route/native raw qualification. No editorial pass."""
import argparse,hashlib,json,math,re,sys
from pathlib import Path
from PIL import Image
SOURCE='7ef186d38c6960791298cf261cbce48453a2468e'
TAG='v0.4.6-preview'
def need(ok,msg):
    if not ok: raise ValueError(msg)
def sha(f): return hashlib.sha256(f.read_bytes()).hexdigest()
def file(base,name):
    need(type(name) is str and re.fullmatch(r'[A-Za-z0-9_./-]+',name) and not Path(name).is_absolute(),'unsafe file')
    p=base/name;need(p.resolve().is_relative_to(base.resolve()) and p.is_file() and not p.is_symlink(),'file missing/escaped');return p
def validate(path,route,device,candidate):
    d=json.loads(path.read_text());base=path.parent
    need(d['source_commit']==SOURCE and d['release_tag']==TAG and d['format']==1 and d['expected_class']=='mapped-carton-impact' and d['world']=='Irish mapped foothills' and d['camera_type']=='skate' and d['tire']=='suv' and d['staged'] is True,'exact candidate source identity/staged physical class missing')
    need(d['editorial_accepted'] is False and d['diagnostics']['headless_route_only'] is route and not d['diagnostics']['errors'] and d['technical_gate_passed'] is (not route) and d['availability']==('candidate' if route or candidate else 'released') and d['public_release_tag_verified'] is (not route and not candidate) and d['public_media_eligible'] is (not route and not candidate),'actual technical/source route state failed')
    required=['--v04-world-preview','--capture-mode','--irish-mapped-foothills','--real-carton-material','--surface-fx-textured','--material-shard-tier','--stable-regional-ground-stream','--trace-stride=1']
    need(all(x in d['flags'] for x in required) and '--baseline-world-preview' not in d['flags'],'actual source profile missing')
    need(len(d['initial_pose'])==4 and len(d['initial_velocity'])==3 and math.sqrt(sum(x*x for x in d['initial_velocity']))>=30.5,'declared staged tire initial speed missing')
    target=d['actual_target'];name=target['id'];need(target['actual_source_light_carton'] and abs(target['actual_target_mass_kg']-.18)<1e-4 and target['source_world']=='res://scripts/irish_mapped_terrain.gd' and target['source_sweep_first_named'] and .02<target['source_sweep_safe']<=target['source_sweep_unsafe']<1,'actual first named source carton preflight')
    fs=d['frames'];need(len(fs)==150 and all(x['index']==i for i,x in enumerate(fs)) and all(b['physics_tick']>a['physics_tick'] for a,b in zip(fs,fs[1:])),'actual 150-frame route cadence missing')
    tr=d['trace'];raw=file(base,tr['path']);need(sha(raw)==tr['sha256'],'trace bytes mismatch');events=[json.loads(line) for line in raw.read_text().splitlines() if line.strip()]
    need(events[0]['event']=='session_start' and all(x['seq']==i+1 for i,x in enumerate(events)),'actual source trace sequence')
    q=d['event'];hits=[x for x in events if x['event']=='career_hit'];need(hits and hits[0]['seq']==q['seq'] and hits[0]['physics_tick']==q['physics_tick'] and q['name']=='career_hit' and fs[0]['physics_tick']<=q['physics_tick']<=fs[-1]['physics_tick'],'actual first solver contact outside captured span')
    h=hits[0]['data'];need(h['target']==name and h['speed_mps']>=25 and h['evidence_ns']>0 and h['evidence_type'] in ('solver_manifold','solver_body_delta'),'actual first named high-speed solver evidence')
    activated=[x for x in events if x['event']=='regional_carton_active' and x['data'].get('target')==name and x['physics_tick']<=q['physics_tick']]
    release=[x for x in events if x['event']=='career_light_carton_impact' and x['data'].get('target')==name and x['data']['direct'] and abs(x['physics_tick']-q['physics_tick'])<=4]
    need(activated and len(release)==1,'actual source proximity activation and named direct release missing')
    p=release[0]['data'];need(abs(p['fragment_mass_kg']-.18)<1e-4 and abs(p['fragment_momentum_error_ns'])<.01 and p['body_mass_kg']>0 and p['impact_impulse_ns']>0,'actual source physical panel mass/momentum')
    fragments=d['actual_fragments'];need(len(fragments)==6 and abs(sum(f['mass_kg'] for f in fragments.values())-.18)<1e-4,'six actual causal panels and real mass')
    qualifying=0
    for k,m in fragments.items():
        obs=[a for r in fs for a in r['observation']['actual_fragments'] if a['id']==k]
        need(obs and obs[0]['position']==m['first_position'] and obs[0]['velocity']==m['first_velocity'],'same actual fragment first pose')
        peakd=max(math.dist(a['position'],m['first_position']) for a in obs);peaks=max(math.sqrt(sum(x*x for x in a['velocity'])) for a in obs)
        seen=sum(a['visible_projected'] for a in obs);px=max(a['height_px'] for a in obs)
        resident_below=sum(a['actual_collision_tile_resident'] and a['actual_ground_clearance_m']< -1 for a in obs);unresident_below=sum(not a['actual_collision_tile_resident'] and a['actual_ground_clearance_m']< -1 for a in obs);visible_below=sum(a['visible_projected'] and a['actual_ground_clearance_m']< -1 for a in obs)
        need(abs(peakd-m['max_displacement_m'])<1e-4 and abs(peaks-m['max_speed_mps'])<1e-4 and seen==m['visible_frames'] and abs(px-m['height_px_peak'])<1e-4 and resident_below==m['resident_below_terrain_frames'] and unresident_below==m['unresident_below_terrain_frames'] and visible_below==m['visible_below_terrain_frames'] and px<=720,'fragment aggregate source per-frame clipped projection/residency mismatch')
        need(resident_below<=1 and visible_below==0,'actual panel fell through resident/source-visible terrain, not marketing')
        qualifying+=peakd>=.4 and peaks>=2 and seen>=3 and px>=4
    need(qualifying>=3,'actual ≥3 displaced visible named carton fragments')
    full=sum(r['observation']['full_frame'] and r['observation']['line_clear'] for r in fs);close=sum(.10<=r['observation']['height_ratio']<=.9 for r in fs);safe=sum(r['observation']['camera_clearance_m']>.25 and r['time_scale']==1 for r in fs);skate=sum(r['observation']['camera_actual']=='SKATE CAM' for r in fs)
    pair=sum(r['observation']['target_initial_projected'] and r['observation']['target_initial_height_px']>=7 and r['observation']['full_frame'] and abs(r['physics_tick']-q['physics_tick'])<=28 for r in fs)
    need(full>=113 and close>=90 and safe>=135 and skate>=135 and pair>=5,'actual logical source close-manual-Skate pair/framing gate')
    if route:
        need(not any('path' in r for r in fs) and all(not x['active'] for x in d['lens_effects'].values()),'headless cannot claim pixel or optical source frame')
        return {'pass':True,'headless_route_only':True,'editorial_accepted':False,'target':name,'speed_mps':h['speed_mps'],'impulse_ns':h['evidence_ns'],'qualifying_actual_panels':qualifying,'actual_projected_pair_frames':pair}
    need(d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['adapter'] and (device!='software' or re.search(r'llvmpipe|lavapipe',d['adapter'],re.I)) and d['frame_size']==[1280,720] and d['fps']==30,'actual native renderer and output dimensions')
    quality=d['quality_actual'];need(d['settings']['quality']==3 and d['settings']['film_look'] is True and d['settings']['contact_shadows'] is True and quality['profile']==3 and quality['actual_sun']['contact_shadows'] is True and quality['actual_sun']['lux']>10000,'actual source game light/Ultra settings')
    for key in ('surface_fx_textured','material_shard_tier','real_carton_material','stable_regional_ground_stream'):need(quality['actual_experimental_state'][key]['runtime_effective'] is True,'source runtime positive feature absent: '+key)
    need(target['actual_carton_source_art'] is True and set(target['source_maps'])=={'paper_color','paper_normal','paper_roughness','print_ink'} and all(x.startswith('res://assets/carton_source/') for x in target['source_maps'].values()),'actual source cardboard albedo/normal/roughness/ink maps missing')
    fx=[x['data']['actual_bound_chip_mesh'] for x in events if x['event']=='impact_spectacle' and 'actual_bound_chip_mesh' in x['data'] and abs(x['physics_tick']-release[0]['physics_tick'])<=4]
    need(any(x.get('texture_only') is True and x.get('visual_only') is True and x.get('shadow_casting') is False and x.get('source_atlas') and x.get('sprite_shader') for x in fx),'actual source textured atlas impact chips missing')
    seen_hash=set()
    for i,r in enumerate(fs):
        p=file(base,r['path']);need(p.name==f'frame_{i:04d}.png' and sha(p)==r['sha256'] and r['draw_calls']>0 and r['primitives']>0,'actual raw PNG data mismatch')
        with Image.open(p) as im:need(im.format=='PNG' and im.size==(1280,720),'actual raw PNG size');im.verify()
        with Image.open(p) as im:im.load()
        seen_hash.add(r['sha256'])
    need(len(seen_hash)>=147 and all(b['physics_tick']-a['physics_tick']==4 and b['process_frame']-a['process_frame']==1 for a,b in zip(fs,fs[1:])),'actual new native consecutive clock/unique frame gate')
    clock=d['diagnostics']['actual_capture_clock'];need(clock['actual_physics_ticks']==600 and abs(clock['actual_unscaled_total']-5)<.002 and len(clock['frame_rows'])==150 and all(x['accepted'] for x in clock['frame_rows']) and clock['warmup_consecutive']>=3,'actual independent native 600 tick clock')
    for r,c in zip(fs,clock['frame_rows']):need(r['physics_tick']==c['post_physics_tick'] and r['process_frame']==c['post_process_frame'] and r['time_scale']==c['actual_time_scale_after'],'actual draw/frame clock mismatch')
    for k in ('distortion','chromatic_aberration','film_noise'):
        x=d['lens_effects'][k];actual=[i for i,r in enumerate(fs) if r['lens_effects'][k]['active']];need(actual and len(actual)==x['active_frames'] and actual==x['actual_active_frame_indices'],'actual source native lens effect missing: '+k)
    return {'pass':True,'headless_route_only':False,'source_commit':SOURCE,'release_tag':TAG,'target':name,'speed_mps':h['speed_mps'],'impulse_ns':h['evidence_ns'],'qualified_actual_panels':qualifying,'native_pngs':len(fs),'actual_projected_pair_frames':pair,'editorial_accepted':False}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--capture',type=Path,required=True);p.add_argument('--route-proof',action='store_true');p.add_argument('--candidate-review',action='store_true');p.add_argument('--device',choices=['software','current'],default='software');p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    try:r=validate(a.capture,a.route_proof,a.device,a.candidate_review)
    except (OSError,ValueError,TypeError,KeyError,AttributeError,IndexError) as e:r={'pass':False,'error':str(e),'editorial_accepted':False}
    a.out.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r));return 0 if r['pass'] else 1
if __name__=='__main__':sys.exit(main())
