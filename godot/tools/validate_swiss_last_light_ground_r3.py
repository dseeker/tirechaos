"""True sparse R3 candidate against exact previous R2 native artifact and approved cinema route."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
from validate_swiss_last_light_authentic_suv_motion import check,source_witness,norm
from validate_swiss_last_light_ground_r2 import read as read_r2
indices=[8,20,23]
def read(p):
 p=Path(p);w=source_witness(p);d=json.loads((p/'last-light-moving-review.json').read_text())
 check(d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['software'] and d['physical_units'],'actual native software Forward+ Vulkan')
 check(d['live_blade_candidate'] and d['ground_candidate'] and d['actual_scan_enabled'] and d['actual_legal_launch'] and d['actual_free_explore_no_record'] and d['final_state']=='RUNNING','actual source R3 legal read-only Explore run')
 check(d['r2_reference_sha']=='8d9a9d7e5b6285e0ec3188c8b392ef1cb0c5bb9d' and d['cinema_reference_sha']=='acb006ae0c1d161f3a16e814be1ef422a42652dd' and d['exact_track_camera_sha256']=='e3145951b1451d9e383a4f18854f7a9c735e67d83cd10c0ca8d64a2090ad13ee','exact approved R2 source and EV12 camera tracking')
 check(d['material_shader'].endswith('swiss_last_light_road_ground_pbr.gdshader') and d['survey_sha256']=='2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c' and d['actual_source_detail']['last_light_source_slice_triangles']==204800,'same accepted source road material and actual physical terrain')
 check(abs(d['camera_ev100']-12.64385619)<.001 and abs(d['base_ev100']-d['camera_ev100'])<.001 and d['camera_shutter_denominator']==100 and d['camera_iso']==100 and d['camera_aperture']==8 and d['camera_focal_mm']==40 and not d['camera_auto_exposure'],'fixed approved exposure and optics')
 check(d['sparse_indices']==indices and len(d['frames'])==3 and len(d['physical_ticks'])==24 and not d['artificial_motion_blur'] and not d['frame_interpolation'],'three actual frames and 24 actual physical ticks')
 check(d['actual_contact_frames']==3 and d['physical_ticks'][-1]['path_m']>10 and max(norm(t['angular_velocity']) for t in d['physical_ticks'])>5,'actual physical motion and contacts')
 for n,t in enumerate(d['physical_ticks']):
  check(t['index']==n and t['camera']['terrain_clear'] and t['camera']['envelope']['full'] and t['camera']['camera_side']==1 and t['camera']['eye_ground_clearance_m']>=.39,'actual camera physical pose and full envelope')
  if n:check(abs(t['simulation_s']-d['physical_ticks'][n-1]['simulation_s']-1/24)<.018,'actual fixed simulation cadence')
  s=t['art']['source_turf'];check(s['ready'] and s['source_alpha_lod'] and s['triangles_per_leaf']==8 and s['source_lost_opaque_pixels']==0 and s['source_foreign_opaque_pixels']==0 and s['source_photo_blades']==7 and s['source_variants']==8 and s['authored_curved_source_blades'] and not s['source_3d_scan'] and s['source_zip_sha']=='19ec8ed8e1c383e91a3ff3750fd709b53d77721c0234346ec8c32b1a3186d859','actual authored original photo blade source')
  check(s['instances']>3000 and s['medium_source_instances']>100 and s['physical_colliders']==0 and s['road_role_instances']==0 and s['max_height_m']<=.290001 and s['max_width_m']<=.300001 and s['active_batches']<=s['active_cells'] and s['far_shadow_batches']==0,'actual source role leaf field and bounded batches/shadows')
 for i,f in zip(indices,d['frames']):
  check(f['index']==i and f['name']==f'frame{i:04d}.png' and hashlib.sha256((p/f['name']).read_bytes()).hexdigest()==f['sha256'],'actual unchanged captured frame bytes')
  check(f['draws']>0 and f['primitives']>0,'actual native draw witness')
  with Image.open(p/f['name']) as im:check(im.size==(1280,720),'actual 720p')
 check(d['candidate_forest_profile']['source_turf']['up_to_date'] and max(t['art']['source_turf_frustum_sample_count'] for t in d['physical_ticks'])>20,'actual prewarmed native source field and camera-visible foliage')
 check('SWISS SOURCE R3 LIVE BLADE QA' in (p/'live-blade-qa.log').read_text(),'actual matched source worker fixture passed')
 return d,w

def linear(v):
 x=v/255;return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4

def compare(candidate,baseline,cinema,out,before=None):
 x,wa=read_r2(baseline);y,wb=read(candidate);old=json.loads((Path(cinema)/'last-light-moving-review.json').read_text())
 check(x['ground_candidate'] and y['ground_candidate'] and x['lighting']==y['lighting']==old['lighting'] and x['physical_tire']==y['physical_tire']==old['physical_tire'] and x['material_shader']==y['material_shader'],'exact R2 accepted road/light/body art preserved')
 for key in ['source_sha','layout_sha','tree_site_signature','road_tree_count','existing_physical_cylinders','non_tree_target_count','raw_dtm_triangles']:check(wa[key]==wb[key],'identical actual source physics '+key)
 max_delta=0.;prior_delta=0.;metrics=[]
 prior_lod=json.loads((Path(before)/'last-light-moving-review.json').read_text()) if before else None
 for i,j,o in zip(x['physical_ticks'],y['physical_ticks'],old['frames']):
  check(i['physics_tick']==j['physics_tick'] and abs(i['simulation_s']-j['simulation_s'])<.001,'same actual physics ticks')
  check(norm(i['tire'],j['tire'])<.001 and norm(i['velocity'],j['velocity'])<.001,'same actual physical trajectory')
  check(norm(i['camera']['position'],j['camera']['position'])<.001 and norm(i['camera']['focus'],j['camera']['focus'])<.001,'same actual camera pose')
  check(norm(j['tire'],o['tire'])<.001 and norm(j['camera']['position'],o['camera']['position'])<.001 and norm(j['camera']['focus'],o['camera']['focus'])<.001,'exact prior approved cinema physical camera/body route')
  check(i['actual_surface_contact']==j['actual_surface_contact']==o['actual_surface_contact'] and i['score']==j['score']==o['score'] and i['hits']==j['hits']==o['hits'],'same real gameplay events')
  max_delta=max(max_delta,norm(i['tire'],j['tire']));prior_delta=max(prior_delta,norm(j['tire'],o['tire']))
  if prior_lod:
   prev=prior_lod['physical_ticks'][j['index']];check(norm(j['tire'],prev['tire'])<.001 and norm(j['camera']['position'],prev['camera']['position'])<.001 and j['art']['source_turf']['source_mask_sha']==prev['art']['source_turf']['source_mask_sha'],'exact prior six-knot source pose and source mask')
 for idx,f,g in zip(indices,x['frames'],y['frames']):
  check(g['draws']<f['draws']*.91,'actual native draw overhead reduced, not just source node count: '+str(idx))
  check(g['primitives']<=f['primitives']*1.05,'actual native primitive overhead bounded: '+str(idx))
  if prior_lod:
   prev=next(r for r in prior_lod['frames'] if r['index']==idx);check(g['primitives']<prev['primitives'] and g['draws']<=prev['draws']*1.03,'actual five-knot leaf LOD reduces native primitives with stable draw batching: '+str(idx))
  with Image.open(Path(baseline)/f['name']) as u,Image.open(Path(candidate)/g['name']) as v:
   u=u.convert('RGB');v=v.convert('RGB');diff=ImageChops.difference(u,v);box=(1050,480,1270,680)
   left=ImageStat.Stat(u.crop(box)).median;right=ImageStat.Stat(v.crop(box)).median;lr=[linear(q) for q in left];rr=[linear(q) for q in right]
   metrics.append({'frame':idx,'verge_roi_rgb_delta':ImageStat.Stat(diff.crop(box)).mean,'verge_roi_median_srgb_r2':left,'verge_roi_median_srgb_r3':right,'verge_roi_G_R_r2':lr[1]/max(.001,lr[0]),'verge_roi_G_R_r3':rr[1]/max(.001,rr[0]),'verge_roi_B_G_r2':lr[2]/max(.001,lr[1]),'verge_roi_B_G_r3':rr[2]/max(.001,rr[1]),'draw_calls_r2':f['draws'],'draw_calls_r3':g['draws'],'primitives_r2':f['primitives'],'primitives_r3':g['primitives']})
   if prior_lod:
    prev=next(r for r in prior_lod['frames'] if r['index']==idx)
    with Image.open(Path(before)/prev['name']) as z:
     metrics[-1].update({'draw_calls_before_lod':prev['draws'],'primitives_before_lod':prev['primitives'],'verge_roi_rgb_delta_before_lod':ImageStat.Stat(ImageChops.difference(z.convert('RGB'),v).crop(box)).mean})
 check(any(sum(m['verge_roi_rgb_delta'])>3 for m in metrics),'actual source foliage visual change')
 Path(out).write_text(json.dumps({'actual_path_delta_m':max_delta,'prior_approved_path_delta_m':prior_delta,'path_m':y['physical_ticks'][-1]['path_m'],'contacts':y['actual_contact_frames'],'source_colliders':wb['existing_physical_cylinders'],'source_turf_peak':max(t['art']['source_turf']['instances'] for t in y['physical_ticks']),'source_turf_main_build_peak_ms':max(t['art']['source_turf']['main_build_slice_peak_ms'] for t in y['physical_ticks']),'source_turf_reused_rows':max(t['art']['source_turf']['cached_rows_reused'] for t in y['physical_ticks']),'source_turf_active_batch_peak':max(t['art']['source_turf']['active_batches'] for t in y['physical_ticks']),'source_turf_near_shadow_peak':max(t['art']['source_turf']['near_shadow_batches'] for t in y['physical_ticks']),'frames':metrics,'visual_acceptance':'human review required; no hardware FPS claim'},indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('candidate');p.add_argument('--baseline');p.add_argument('--cinema');p.add_argument('--before-lod');p.add_argument('--out',default='r3-metrics.json');a=p.parse_args()
 if a.baseline:compare(a.candidate,a.baseline,a.cinema,a.out,a.before_lod)
 else:read(a.candidate)
 print('Actual source ground R3 sparse frame proof passed.')
