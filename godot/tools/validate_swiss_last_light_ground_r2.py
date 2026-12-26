"""Actual sparse native frames and full actual physics witness; no retimed video."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
from validate_swiss_last_light_authentic_suv_motion import check,source_witness,norm
indices=[8,20,23]
def read(p):
 p=Path(p);w=source_witness(p);d=json.loads((p/'last-light-moving-review.json').read_text())
 check(d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['software'] and d['physical_units'],'actual native software Forward+ Vulkan')
 check(d['actual_legal_launch'] and d['actual_free_explore_no_record'] and d['final_state']=='RUNNING','actual legal read-only Explore run')
 check(d['actual_scan_requested'] and d['actual_scan_enabled'] and d['physical_tire']['shape']=='CylinderShape3D' and abs(d['physical_tire']['radius_m']-.4025)<.0001 and abs(d['physical_tire']['width_m']-.272)<.0001 and abs(d['physical_tire']['mass_kg']-19.05)<.0001,'identical actual SUV physical spec and source visual')
 check(d['road_art_both_arms'] and d['road_composition'] and norm(d['start_xz_m'],[3618.6,893.0])<.001 and abs(d['heading_deg']-313.3)<.001 and d['requested_legal_power_mps']==14,'same actual legal source route')
 check(d['survey_sha256']=='2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c' and d['actual_source_detail']['last_light_source_slice_triangles']==204800,'exact actual physical road terrain')
 check(d['cinema_reference_sha']=='acb006ae0c1d161f3a16e814be1ef422a42652dd' and d['exact_track_camera_sha256']=='e3145951b1451d9e383a4f18854f7a9c735e67d83cd10c0ca8d64a2090ad13ee','exact cinema approved camera tracking source')
 check(abs(d['camera_ev100']-12.64385619)<.001 and abs(d['base_ev100']-d['camera_ev100'])<.001 and d['camera_shutter_denominator']==100 and d['camera_iso']==100 and d['camera_aperture']==8 and d['camera_focal_mm']==40 and not d['camera_auto_exposure'],'fixed approved exposure and optics')
 check(d['sparse_indices']==indices and len(d['frames'])==3 and len(d['physical_ticks'])==24 and not d['artificial_motion_blur'] and not d['frame_interpolation'],'three actual frames and 24 actual physical ticks')
 check(d['actual_contact_frames']>0 and d['physical_ticks'][-1]['path_m']>10 and max(norm(t['angular_velocity']) for t in d['physical_ticks'])>5,'actual physical motion and contacts')
 for n,t in enumerate(d['physical_ticks']):
  check(t['index']==n and t['camera']['terrain_clear'] and t['camera']['envelope']['full'] and t['camera']['camera_side']==1 and t['camera']['eye_ground_clearance_m']>=.39,'actual camera physical pose and full envelope')
  if n:check(abs(t['simulation_s']-d['physical_ticks'][n-1]['simulation_s']-1/24)<.018,'actual fixed simulation cadence')
  if d['ground_candidate']:
   s=t['art']['source_turf'];check(s['ready'] and s['source_variants']==9 and s['instances']>3000 and s['medium_source_instances']>100 and s['physical_colliders']==0 and s['road_role_instances']==0 and s['max_height_m']<=.290001,'actual source terrain role medium and tiny geometry active')
  else:check(not t['art']['source_turf'],'baseline source turf absent')
 for i,f in zip(indices,d['frames']):
  check(f['index']==i and f['name']==f'frame{i:04d}.png' and hashlib.sha256((p/f['name']).read_bytes()).hexdigest()==f['sha256'],'actual unchanged captured frame bytes')
  check(f['draws']>0 and f['primitives']>0,'actual native draw witness')
  with Image.open(p/f['name']) as im:check(im.size==(1280,720),'actual 720p')
 if d['ground_candidate']:
  check(d['candidate_forest_profile']['source_turf']['up_to_date'] and max(t['art']['source_turf_frustum_sample_count'] for t in d['physical_ticks'])>20,'actual prewarmed native source field and camera-visible foliage')
  check('SWISS SOURCE GROUND COVER QA' in (p/'ground-qa.log').read_text(),'actual new worker fixture passed')
 return d,w

def linear(v):
 x=v/255;return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4

def compare(a,b,out,prior):
 x,wa=read(a);y,wb=read(b);old=json.loads((Path(prior)/'last-light-moving-review.json').read_text())
 check(not x['ground_candidate'] and y['ground_candidate'] and x['lighting']==y['lighting']==old['lighting'] and x['physical_tire']==y['physical_tire']==old['physical_tire'],'exact candidate art only, prior approved camera and light')
 for key in ['source_sha','layout_sha','tree_site_signature','road_tree_count','existing_physical_cylinders','non_tree_target_count','raw_dtm_triangles']:check(wa[key]==wb[key],'identical actual source physics '+key)
 max_delta=0.;prior_delta=0.;metrics=[]
 for i,j,o in zip(x['physical_ticks'],y['physical_ticks'],old['frames']):
  check(i['physics_tick']==j['physics_tick'] and abs(i['simulation_s']-j['simulation_s'])<.001,'same actual physics ticks')
  check(norm(i['tire'],j['tire'])<.001 and norm(i['velocity'],j['velocity'])<.001,'same actual physical trajectory')
  check(norm(i['camera']['position'],j['camera']['position'])<.001 and norm(i['camera']['focus'],j['camera']['focus'])<.001,'same actual camera pose')
  check(norm(j['tire'],o['tire'])<.001 and norm(j['camera']['position'],o['camera']['position'])<.001 and norm(j['camera']['focus'],o['camera']['focus'])<.001,'exact prior approved cinema physical camera/body route')
  check(i['actual_surface_contact']==j['actual_surface_contact']==o['actual_surface_contact'] and i['score']==j['score']==o['score'] and i['hits']==j['hits']==o['hits'],'same real gameplay events')
  max_delta=max(max_delta,norm(i['tire'],j['tire']));prior_delta=max(prior_delta,norm(j['tire'],o['tire']))
 for idx,f,g in zip(indices,x['frames'],y['frames']):
  with Image.open(Path(a)/f['name']) as u,Image.open(Path(b)/g['name']) as v:
   u=u.convert('RGB');v=v.convert('RGB');diff=ImageChops.difference(u,v);box=(1050,480,1270,680)
   left=ImageStat.Stat(u.crop(box)).median;right=ImageStat.Stat(v.crop(box)).median;lr=[linear(q) for q in left];rr=[linear(q) for q in right]
   metrics.append({'frame':idx,'ground_band_rgb_delta':ImageStat.Stat(diff.crop((0,450,1280,720))).mean,'verge_roi_median_srgb_baseline':left,'verge_roi_median_srgb_candidate':right,'verge_roi_G_R_baseline':lr[1]/max(.001,lr[0]),'verge_roi_G_R_candidate':rr[1]/max(.001,rr[0]),'verge_roi_B_G_baseline':lr[2]/max(.001,lr[1]),'verge_roi_B_G_candidate':rr[2]/max(.001,rr[1]),'draw_calls_baseline':f['draws'],'draw_calls_candidate':g['draws'],'primitives_baseline':f['primitives'],'primitives_candidate':g['primitives']})
 check(any(sum(m['ground_band_rgb_delta'])>3 for m in metrics),'actual source ground visual change')
 Path(out).write_text(json.dumps({'actual_path_delta_m':max_delta,'prior_approved_path_delta_m':prior_delta,'path_m':y['physical_ticks'][-1]['path_m'],'contacts':y['actual_contact_frames'],'source_colliders':wb['existing_physical_cylinders'],'source_turf_peak':max(t['art']['source_turf']['instances'] for t in y['physical_ticks']),'source_turf_medium_peak':max(t['art']['source_turf']['medium_source_instances'] for t in y['physical_ticks']),'source_turf_main_build_peak_ms':max(t['art']['source_turf']['main_build_slice_peak_ms'] for t in y['physical_ticks']),'source_turf_reused_rows':max(t['art']['source_turf']['cached_rows_reused'] for t in y['physical_ticks']),'frames':metrics,'source_aerial_grass_G_R':1.4679,'genuine_source_leaf_G_R':1.4663114193,'visual_acceptance':'human review required; no hardware FPS claim'},indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('baseline');p.add_argument('candidate',nargs='?');p.add_argument('--prior');p.add_argument('--out',default='ground-metrics.json');a=p.parse_args()
 if a.candidate:compare(a.baseline,a.candidate,a.out,a.prior)
 else:read(a.baseline)
 print('Actual source ground R2 sparse frame proof passed.')
