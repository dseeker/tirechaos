"""A/B source-only ground test. Identical real surveyed route and physical SUV.
Inherit the full strict unaltered framebuffer, source and camera assertions.
"""
import argparse,json,statistics
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
from validate_swiss_last_light_authentic_suv_motion import check,read,source_witness,norm
ap=argparse.ArgumentParser();ap.add_argument('baseline');ap.add_argument('candidate');ap.add_argument('--out',required=True);a=ap.parse_args()
x,y=read(a.baseline),read(a.candidate)
check(x['candidate'] and y['candidate'],'authentic SUV scan art present in both arms')
check('--swiss-last-light-ground-cover' not in x['args'] and '--swiss-last-light-ground-cover' in y['args'],'only candidate changes ground material and source turf')
check(x['material_shader'].endswith('road_terrain.gdshader') and y['material_shader'].endswith('road_ground_pbr.gdshader'),'actual production material arms')
check(x['lighting']==y['lighting'] and x['physical_tire']==y['physical_tire'],'exact same physical light/environment and actual tire body')
wa,wb=source_witness(a.baseline),source_witness(a.candidate)
for key in ['source_sha','layout_sha','tree_site_signature','road_tree_count','existing_physical_cylinders','non_tree_target_count','raw_dtm_triangles']:check(wa[key]==wb[key],'matched actual source physics '+key)
for key in ['source_sha','survey_sha256','asset_manifest_sha256','actual_road_layout_sha','meadow_manifest_sha','dense_hero_sha','grazing_hdr_sha','shared_source_forest_sites','start_xz_m','staged_start_site_index','heading_deg','requested_legal_power_mps','tire_id']:check(x[key]==y[key],'matched '+key)
max_delta=0.;metrics=[]
for i,j in zip(x['frames'],y['frames']):
    check(i['physics_tick']==j['physics_tick'] and abs(i['simulation_s']-j['simulation_s'])<.001,'same real physical ticks')
    check(norm(i['tire'],j['tire'])<.001 and norm(i['velocity'],j['velocity'])<.001,'same physical trajectory')
    check(norm(i['camera']['position'],j['camera']['position'])<.001 and norm(i['camera']['focus'],j['camera']['focus'])<.001,'same exact camera pose')
    check(i['actual_surface_contact']==j['actual_surface_contact'] and i['score']==j['score'] and i['hits']==j['hits'],'same gameplay events')
    s=j['art']['source_turf'];check(not i['art']['source_turf'] and s['ready'] and s['source_variants']==6 and s['instances']>300 and s['road_role_instances']==0 and s['physical_colliders']==0 and s['max_height_m']<=.105001,'actual dense short source turf candidate only')
    max_delta=max(max_delta,norm(i['tire'],j['tire']))
check(max(j['art']['source_turf_frustum_sample_count'] for j in y['frames'])>20,'actual source turf sampled in real moving camera frustum')
for idx in (0,8,16,20,23):
    with Image.open(Path(a.baseline)/x['frames'][idx]['name']) as im1, Image.open(Path(a.candidate)/y['frames'][idx]['name']) as im2:
        l,r=im1.convert('RGB'),im2.convert('RGB');box=(0,450,1280,720);diff=ImageChops.difference(l,r)
        metrics.append({'frame':idx,'full_frame_rgb_delta':ImageStat.Stat(diff).mean,'ground_band_rgb_delta':ImageStat.Stat(diff.crop(box)).mean,'ground_band_luma_range_baseline':l.crop(box).convert('L').getextrema(),'ground_band_luma_range_candidate':r.crop(box).convert('L').getextrema()})
check(any(sum(f['ground_band_rgb_delta'])>3 for f in metrics),'actual ground frames visually changed')
Path(a.out).write_text(json.dumps({'matched_actual_physical_path_max_delta_m':max_delta,'shared_source_tree_signature':wa['tree_site_signature'],'shared_source_collider_count':wa['existing_physical_cylinders'],'frames':metrics,'source_turf_peak':max(j['art']['source_turf']['instances'] for j in y['frames']),'source_turf_peak_triangles':max(j['art']['source_turf']['triangles'] for j in y['frames']),'source_turf_frustum_sample_peak':max(j['art']['source_turf_frustum_sample_count'] for j in y['frames']),'baseline_path_m':x['frames'][-1]['path_m'],'candidate_path_m':y['frames'][-1]['path_m'],'actual_contact_frames':y['actual_contact_frames'],'software_renderer_only':True,'visual_acceptance':'human review required'},indent=2))
