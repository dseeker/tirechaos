
import argparse, hashlib, json, math, statistics
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

def check(ok, label):
    if not ok: raise AssertionError(label)
def norm(a,b=None):
    if b is None: b=[0]*len(a)
    return math.sqrt(sum((x-y)**2 for x,y in zip(a,b)))
def source_witness(p):
    marker='ROAD SHARED SOURCE WITNESS '
    rows=[l.split(marker,1)[1] for l in (Path(p)/'source-qa.log').read_text().splitlines() if marker in l]
    check(len(rows)==1,'actual source physics witness')
    w=json.loads(rows[0]); check(w['raw_dtm_triangles']==204800 and w['legacy_tree_in_region']==0 and w['existing_physical_cylinders']>100 and w['min_road_edge_clearance_m']>.65,'actual identical terrain and existing source collider clearance')
    return w

def read(p, frames_expected=24):
    p=Path(p)
    w=source_witness(p)
    d=json.loads((p/'last-light-moving-review.json').read_text())
    check(d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['software'] and d['physical_units'], 'actual software Forward+ Vulkan')
    check(d['actual_legal_launch'] and d['actual_free_explore_no_record'] and d['final_state']=='RUNNING','legal actual read-only exploration')
    check(d['survey_sha256']=='2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c','exact DTM')
    check(d['asset_manifest_sha256']=='028b989246e5b29f28d41adc2b407fef5304d0b20ec64f0e754adb326399c619','exact licensed assets')
    check(d['actual_source_detail']['last_light_source_slice_resident'] and d['actual_source_detail']['last_light_road_mode'] and d['actual_source_detail']['last_light_source_slice_triangles']==204800,'real surveyed road source resident')
    check(d['meadow_manifest_sha']=='bd7dd7798a4050ab446f97a9c0fe3eb9656690d20ac42721ef31ff3999178a5d' and d['dense_hero_sha']=='ddfe5ad36295641dc1aff9499325668a0f8ededf475ea8dd14848f42043693f5' and d['grazing_hdr_sha']=='9ac3609a3b1381c1c5f0775abf65835ac4215739b5860c60883cf0b215132dfd','exact approved native source vegetation/lighting assets')
    check(d['shared_source_forest_sites']>100 and d['actual_road_layout_sha']=='0fb41610bbcd2ee24f82c51ad37e43a17d74c792879b3e142d4c87ce876ff4bb','shared photographed tree and collateral source')
    check(abs(d['camera_focal_mm']-40)<.001 and abs(d['camera_aperture']-8)<.001 and abs(d['camera_ev100']-12.64385619)<.001 and abs(d['base_ev100']-d['camera_ev100'])<.001 and d['camera_shutter_denominator']==100 and d['camera_iso']==100 and not d['camera_auto_exposure'] and d['active_camera']=='LastLightCaptureOnlyCamera','actual fixed physical review camera from scene start')
    check(abs(d['physical_exposure_normalization_expected']-1/(8*8*100*1.2))<1e-8 and d['camera_resource_rid']!=d['world_camera_resource_rid'],'distinct active camera overriding equally metered world resource')
    check(d['road_art_both_arms'] and d['actual_scan_requested']==d['candidate'] and d['actual_scan_enabled']==d['candidate'],'actual candidate-only native source tire shader flag')
    check(len(d['actual_scan_texture_paths'])==(3 if d['candidate'] else 0),'actual scanned texture paths, default baseline')
    check(d['physical_tire']['shape']=='CylinderShape3D' and abs(d['physical_tire']['radius_m']-.4025)<.0001 and abs(d['physical_tire']['width_m']-.272)<.0001 and abs(d['physical_tire']['mass_kg']-19.05)<.0001,'identical actual physical SUV cylinder and mass')
    check(not d['artificial_motion_blur'] and not d['frame_interpolation'],'raw actual frames')
    f=d['frames']; check(len(f)==frames_expected and d['capture_fps']==24 and d['actual_contact_frames']>0,'actual frames and physical contacts')
    check(d['road_composition'] and d['staged_start_site_index']==-1,'explicit legal surveyed road site')
    offsets=[i['road_centerline_offset_m'] for i in f]
    check(offsets[0]<1 and statistics.median(offsets)<1.6 and all(o<r['road_half_width_m']+.65 for o,r in zip(offsets,f)),'actual tire stays near photographed gravel road without steering')
    gaps=[i['estimated_physical_surface_gap_m'] for i in f]
    check(all(math.isfinite(g) for g in gaps) and -.18<statistics.median(gaps)<.25,'actual physical tire close to surveyed ground')
    check(norm(f[-1]['tire'],f[0]['tire'])>=(frames_expected/24)*6 and max(norm(i['angular_velocity']) for i in f)>5,'actual moving spinning tire')
    check(max(i['speed_mps'] for i in f)>=10,'kinetic speed')
    for n,r in enumerate(f):
        path=p/r['name']
        check(r['name']==f'frame{n:04d}.png' and hashlib.sha256(path.read_bytes()).hexdigest()==r['sha256'],'unaltered actual frame bytes')
        with Image.open(path) as im: check(im.size==(1280,720),'720p')
        check(r['camera']['terrain_clear'] and r['camera']['envelope']['full'] and r['camera']['camera_side']==1 and r['camera']['eye_ground_clearance_m']>=.39 and r['draws']>0 and r['primitives']>0,'full actual tire envelope and real draw')
        if n: check(abs(r['simulation_s']-f[n-1]['simulation_s']-1/24)<.018,'actual fixed simulation cadence')
    v=json.loads((p/'video.json').read_text())['streams'][0]
    check(v['width']==1280 and v['height']==720 and v['r_frame_rate']=='24/1' and int(v['nb_frames'])==frames_expected and abs(float(v['duration'])-frames_expected/24)<.03,'genuine 720p encode')
    check(d['source_art_active_max']>0 and d['source_art_in_frustum_max']>0,'both arms share actual source road foliage')
    if d['road_art_both_arms']:
        check(d['lighting']['sky'].endswith('qwantani_late_afternoon_puresky_1k.hdr') and abs(d['lighting']['sun_lux']-49965.085)<4 and d['source_art_in_frustum_max']>0,'actual photographed side-key and visible source art')
        check(not any(r['art'].get('reduced_failed_tree_lods_used',False) for r in f),'no rejected reduced trees')
    return d

def compare(a,b,out,frames_expected=24,prior=None):
    x,y=read(a,frames_expected),read(b,frames_expected)
    check(not x['candidate'] and y['candidate'],'default tire baseline / authentic scan candidate separation')
    check(x['lighting']==y['lighting'] and x['physical_tire']==y['physical_tire'],'exact same physical light/environment and actual tire body')
    old=json.loads((Path(prior)/'last-light-moving-review.json').read_text()) if prior else None
    wa,wb=source_witness(a),source_witness(b)
    for key in ['source_sha','layout_sha','tree_site_signature','road_tree_count','existing_physical_cylinders','non_tree_target_count','raw_dtm_triangles']:
        check(wa[key]==wb[key],'matched actual source physics '+key)
    for key in ['source_sha','survey_sha256','asset_manifest_sha256','actual_road_layout_sha','meadow_manifest_sha','dense_hero_sha','grazing_hdr_sha','shared_source_forest_sites','start_xz_m','staged_start_site_index','heading_deg','requested_legal_power_mps','tire_id']:
        check(x[key]==y[key],'matched '+key)
    differences=[]
    for i,j in zip(x['frames'],y['frames']):
        if old is not None:
            o=old['frames'][i['index']];check(norm(i['tire'],o['tire'])<.001 and norm(j['tire'],o['tire'])<.001 and abs(i['simulation_s']-o['simulation_s'])<.0001,'same prior actual legal road motion despite visual tire swap')
        check(i['physics_tick']==j['physics_tick'] and abs(i['simulation_s']-j['simulation_s'])<.001,'same real physical ticks')
        check(norm(i['tire'],j['tire'])<.08 and norm(i['velocity'],j['velocity'])<.15,'same physical trajectory')
        check(norm(i['camera']['position'],j['camera']['position'])<.1 and norm(i['camera']['focus'],j['camera']['focus'])<.1,'same camera pose')
        check(i['actual_surface_contact']==j['actual_surface_contact'] and i['score']==j['score'] and i['hits']==j['hits'],'same gameplay events')
        differences.append(norm(i['tire'],j['tire']))
    frames=[]
    for index in [0,frames_expected//3,2*frames_expected//3,frames_expected-1]:
        name=f'frame{index:04d}.png'
        with Image.open(Path(a)/name) as im1, Image.open(Path(b)/name) as im2:
            l,r=im1.convert('RGB'),im2.convert('RGB')
            bounds=x['frames'][index]['camera']['envelope']['bounds_uv']; box=(round(bounds[0]*1280),round(bounds[1]*720),round(bounds[2]*1280),round(bounds[3]*720))
            diff=ImageChops.difference(l,r)
            frames.append({'frame':index,'mean_rgb_difference':ImageStat.Stat(diff).mean,'tire_roi_mean_rgb_difference':ImageStat.Stat(diff.crop(box)).mean,'baseline_luminance':ImageStat.Stat(l.convert('L')).mean[0],'candidate_luminance':ImageStat.Stat(r.convert('L')).mean[0],'baseline_tire_roi_luminance':ImageStat.Stat(l.crop(box).convert('L')).mean[0],'candidate_tire_roi_luminance':ImageStat.Stat(r.crop(box).convert('L')).mean[0]})
    check(any(sum(k['tire_roi_mean_rgb_difference'])>3 for k in frames),'visually distinct actual tire region')
    Path(out).write_text(json.dumps({'matched_actual_physical_path_max_delta_m':max(differences),'shared_source_tree_signature':wa['tree_site_signature'],'shared_source_collider_count':wa['existing_physical_cylinders'],'frames':frames,'candidate_source_art_in_frustum_max':y['source_art_in_frustum_max'],'candidate_path_m':y['frames'][-1]['path_m'],'baseline_path_m':x['frames'][-1]['path_m'],'candidate_road_offset_median':statistics.median(r['road_centerline_offset_m'] for r in y['frames']),'candidate_estimated_ground_gap_median':statistics.median(r['estimated_physical_surface_gap_m'] for r in y['frames']),'candidate_contact_frames':y['actual_contact_frames'],'software_renderer_only':True,'visual_acceptance':'human review required'},indent=2))

def luminance_metrics(im, view):
    rgb=im.convert('RGB'); lum=rgb.convert('L'); hist=lum.histogram(); total=sum(hist)
    def quant(h,p):
        n=sum(h); acc=0
        for i,k in enumerate(h):
            acc+=k
            if acc>=n*p:return i
        return 255
    l,t,r,b=view['envelope']['bounds_uv']; box=(round(l*1280),round(t*720),round(r*1280),round(b*720))
    h=rgb.histogram()
    return {'median':quant(hist,.5),'p95':quant(hist,.95),'p99':quant(hist,.99),'black_fraction':sum(hist[:10])/total,'rgb_clip_fraction':(sum(h[250:256])+sum(h[506:512])+sum(h[762:768]))/(total*3),'tire_roi_median':quant(lum.crop(box).histogram(),.5)}
if __name__=='__main__':
    from validate_swiss_last_light_authentic_suv_motion import read as read_ev11
    p=argparse.ArgumentParser();p.add_argument('capture');p.add_argument('prior');p.add_argument('--out',default='fixed-exposure-metrics.json');a=p.parse_args()
    x=read_ev11(a.prior,24);y=read(a.capture,24)
    check(x['candidate'] and y['candidate'] and x['actual_scan_enabled'] and y['actual_scan_enabled'],'authentic SUV scan enabled in both')
    for key in ['survey_sha256','asset_manifest_sha256','actual_road_layout_sha','meadow_manifest_sha','dense_hero_sha','grazing_hdr_sha','start_xz_m','heading_deg','requested_legal_power_mps','tire_id','physical_tire','lighting','actual_scan_texture_paths','shared_source_forest_sites']:
        check(x[key]==y[key],'unchanged actual physical source '+key)
    check(abs(x['camera_ev100']+1-y['camera_ev100'])<.001,'one real photographic stop, independent processes')
    deltas=[]
    for i,j in zip(x['frames'],y['frames']):
        check(i['physics_tick']==j['physics_tick'] and abs(i['simulation_s']-j['simulation_s'])<.0001,'identical actual simulation cadence')
        check(norm(i['tire'],j['tire'])<.001 and norm(i['velocity'],j['velocity'])<.001 and norm(i['angular_velocity'],j['angular_velocity'])<.001,'same actual motion')
        check(norm(i['camera']['position'],j['camera']['position'])<.001 and norm(i['camera']['focus'],j['camera']['focus'])<.001,'same actual camera path and gaze')
        check(i['actual_surface_contact']==j['actual_surface_contact'] and i['score']==j['score'] and i['hits']==j['hits'],'same actual physical contact/score events')
        deltas.append(norm(i['tire'],j['tire']))
    rows=[]
    for i in [0,8,16,20,23]:
        name=f'frame{i:04d}.png'
        with Image.open(Path(a.prior)/name) as im1, Image.open(Path(a.capture)/name) as im2:
            old,new=luminance_metrics(im1,x['frames'][i]['camera']),luminance_metrics(im2,y['frames'][i]['camera'])
        check(new['median']<old['median'] and new['median']>24 and new['rgb_clip_fraction']<.01 and new['black_fraction']<.30,'independent physical exposure response without broad black/clipping')
        rows.append({'frame':i,'ev11_64':old,'ev12_64':new})
    Path(a.out).write_text(json.dumps({'actual_same_source_tire_camera_body_motion':True,'actual_path_max_delta_m':max(deltas),'source_sun_unchanged':True,'independent_fixed_physical_camera_EV':True,'frames':rows,'software_renderer_only':True,'visual_acceptance':'human review required'},indent=2))
    print('Independent actual one-stop physical exposure comparison matched motion and camera.')
