"""Real native three-appearance same-pose contact/track review."""
import argparse,hashlib,json,math
from pathlib import Path
from PIL import Image
import numpy as np
ap=argparse.ArgumentParser();ap.add_argument('capture');ap.add_argument('--prior-contact',required=True);ap.add_argument('--out',required=True);a=ap.parse_args();p=Path(a.capture)
d=json.loads((p/'last-light-moving-review.json').read_text());old=json.loads((Path(a.prior_contact)/'last-light-moving-review.json').read_text())
assert d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['software'] and d['physical_units']
assert d['actual_legal_launch'] and d['actual_free_explore_no_record'] and d['actual_scan_enabled'] and d['final_contact_capture'] and d['settled_pair']
assert math.dist(d['start_xz_m'],[3618.6,893.0])<.001 and abs(d['heading_deg']-313.3)<.001 and d['requested_legal_power_mps']==14.0
assert d['survey_sha256']=='2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c'
assert d['actual_source_detail']['last_light_source_slice_triangles']==204800
assert len(d['physical_ticks'])==36 and d['sparse_indices']==[19,23,30,35] and d['actual_contact_frames']>0
assert d['physical_ticks'][-1]['path_m']>10 and d['final_state']=='RUNNING' and not d['artificial_motion_blur'] and not d['frame_interpolation']
prior_delta=0.
for n,t in enumerate(d['physical_ticks']):
 assert t['index']==n and t['physics_tick']==(n+1)*5 and t['camera']['terrain_clear'] and t['camera']['envelope']['full']
 if n<len(old['physical_ticks']):prior_delta=max(prior_delta,math.dist(t['tire'],old['physical_ticks'][n]['tire']))
 fx=t['source_ground_contact_fx'];track=t['source_ground_track']
 assert fx['visual_only'] and fx['physical_colliders']==0 and fx['airborne_emissions']==0 and fx['live_particles']<=72 and fx['actual_particle_shader'].endswith('swiss_source_contact_dust_wisp.gdshader')
 assert track['visual_only'] and track['physical_colliders']==0 and track['bridged_airborne_gaps']==0 and track['max_visual_batches']==8 and track['batches']<=8 and track['max_visual_stamps']==256
 assert track['actual_track_shader'].endswith('swiss_last_light_road_ground_pbr.gdshader') and 'gravel_floor_02' in track['source_gravel_binding'] and 'forrest_ground_03' in track['source_forest_binding'] and 'leafy_grass' in track['source_grass_binding']
 if track['last_new']:assert fx['last_actual_contact'] and fx['last_positive_impulse_ns']>0
 assert track['integrated_source_compaction'] and track['raster_geometry_count']==0 and track['raster_atlas_bytes']==524288 and track['raster_texel_m']==.03125 and track['resident_stamps']<=256
 if track['stamps']>0:assert abs(track['tread_width_min_m']-d['width_m'])<1e-6 and abs(track['tread_width_max_m']-d['width_m'])<1e-6 and track['max_visual_seat_offset_m']<=.0101
def image(path,sha):
 assert hashlib.sha256(path.read_bytes()).hexdigest()==sha
 with Image.open(path) as im:assert im.size==(1280,720);return np.array(im.convert('RGB')).astype(np.int16)
metrics=[]
for f,w in zip(d['frames'],d['source_readiness_witnesses']):
 b=f['same_pose_contact'];fx=f['source_ground_contact_fx'];track=f['source_ground_track']
 assert b['same_body_camera_tick_score'] and b['same_source_seats']==w['source_positions_sha'] and w['source_settled'] and w['actual_body_unchanged']
 assert b['actual_particles']==fx['live_particles'] and b['actual_stamps']==track['stamps']
 assert b['legacy_shader'].endswith('snow_contact_powder.gdshader') and b['wisp_shader'].endswith('swiss_source_contact_dust_wisp.gdshader')
 assert b['legacy_draws']==b['wisp_draws'] and b['legacy_primitives']==b['wisp_primitives'],'refined dust exact existing billboard draw/geometry count'
 assert f['draws']==b['wisp_draws'] and f['primitives']==b['wisp_primitives'],'integrated source compaction adds no draw or geometry'
 oldfx=image(p/b['legacy_name'],b['legacy_sha256']);newfx=image(p/b['wisp_name'],b['wisp_sha256']);withtrack=image(p/f['name'],f['sha256'])
 bounds=f['camera']['envelope']['bounds_uv'];x0=max(0,int((bounds[0]-.30)*1280));y0=max(0,int((bounds[1]-.12)*720));x1=min(1280,int((bounds[2]+.35)*1280));y1=min(720,int((bounds[3]+.28)*720))
 dustdiff=np.max(np.abs(oldfx-newfx),axis=2)[y0:y1,x0:x1];trackdiff=np.max(np.abs(newfx-withtrack),axis=2)[y0:y1,x0:x1]
 metrics.append({'frame':f['index'],'actual_solver_contact':f['actual_surface_contact'],'positive_source_impulse_ns':fx['last_positive_impulse_ns'],'actual_particles':fx['live_particles'],'actual_track_stamps':track['stamps'],'continuous_stamps':track['continuous_stamps'],'tread_width_m':track['tread_width_max_m'],'dust_local_pixels_gt8':int((dustdiff>8).sum()),'track_local_pixels_gt3':int((trackdiff>3).sum()),'dust_local_mean_max_RGB_delta':float(dustdiff.mean()),'track_local_mean_max_RGB_delta':float(trackdiff.mean()),'same_dust_draws':b['wisp_draws'],'same_dust_primitives':b['wisp_primitives'],'track_extra_draws':f['draws']-b['wisp_draws'],'track_extra_primitives':f['primitives']-b['wisp_primitives']})
assert any(m['actual_solver_contact'] and m['positive_source_impulse_ns']>0 and m['actual_particles']>0 and m['dust_local_pixels_gt8']>=20 for m in metrics),'actual source contact visually refined by genuine rendered new wisps'
assert any(m['actual_track_stamps']>0 and m['continuous_stamps']>0 and m['track_local_pixels_gt3']>=20 for m in metrics),'actual true-width mapped tread marks visible in native screenshot'
Path(a.out).write_text(json.dumps({'actual_source_native_path_m':d['physical_ticks'][-1]['path_m'],'prior_native_route_max_position_delta_m':prior_delta,'prior_native_route_comparison_is_diagnostic_not_same_pose':True,'actual_source_frames':metrics,'source_fx':d['physical_ticks'][-1]['source_ground_contact_fx'],'source_track':d['physical_ticks'][-1]['source_ground_track'],'visual_acceptance':'human review required; no hardware GPU/FPS, physical terrain indentation, or in-situ dust reflectance claim'},indent=2))
print('Actual same-pose three-appearance native source contact and tread screenshot proof passed.')
