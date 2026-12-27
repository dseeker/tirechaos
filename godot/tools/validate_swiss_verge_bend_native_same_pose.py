"""Actual native shader-only before-after in one physically reached source pose."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
import numpy as np
ap=argparse.ArgumentParser();ap.add_argument('capture');ap.add_argument('--out',required=True);a=ap.parse_args();p=Path(a.capture)
d=json.loads((p/'last-light-moving-review.json').read_text())
assert d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['software'] and d['physical_units']
assert d['actual_legal_launch'] and d['actual_free_explore_no_record'] and d['actual_scan_enabled'] and d['bend_capture'] and d['settled_pair']
assert d['start_xz_m']==[3623.0,900.5] and d['heading_deg']==310.0 and d['requested_legal_power_mps']==5.0
assert d['survey_sha256']=='2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c'
assert d['actual_source_detail']['last_light_source_slice_triangles']==204800
assert len(d['physical_ticks'])==24 and d['sparse_indices']==[0,5,9,13,19,23]
assert d['actual_contact_frames']>0 and d['physical_ticks'][-1]['path_m']>1.0 and d['final_state']=='RUNNING'
assert not d['artificial_motion_blur'] and not d['frame_interpolation']
for n,t in enumerate(d['physical_ticks']):
 assert t['index']==n and t['physics_tick']==(n+1)*5 and t['camera']['terrain_clear'] and t['camera']['envelope']['full']
 fx=t['source_ground_contact_fx'];bend=t['source_blade_contact_bend']
 assert fx['visual_only'] and fx['physical_colliders']==0 and fx['airborne_emissions']==0
 assert bend['visual_only'] and bend['physical_colliders']==0 and bend['no_contact_stamps']==0 and bend['live_marks']<=8 and bend['actual_shader_count']==bend['live_marks']
 if bend['last_new_stamp']:assert fx['last_actual_contact'] and fx['last_positive_impulse_ns']>0 and bend['last_source_role'] in ('GRASS_VERGE','WOODLAND_VERGE')
result=[]
for f,w in zip(d['frames'],d['source_readiness_witnesses']):
 b=f['same_pose_bend_pair'];press=f['source_blade_contact_bend'];fx=f['source_ground_contact_fx']
 assert b['same_body_camera_tick_score'] and b['same_source_seats']==w['source_positions_sha'] and w['source_settled'] and w['actual_body_unchanged']
 assert b['actual_press_count']==press['live_marks']==press['actual_shader_count']
 assert b['before_draws']==f['draws'] and b['before_primitives']==f['primitives'],'same existing source geometry and native draw/primitive counts'
 before=p/b['before_name'];after=p/f['name']
 assert hashlib.sha256(before.read_bytes()).hexdigest()==b['before_sha256'] and hashlib.sha256(after.read_bytes()).hexdigest()==f['sha256']
 with Image.open(before) as u,Image.open(after) as v:
  assert u.size==v.size==(1280,720)
  u=np.array(u.convert('RGB')).astype(np.int16);v=np.array(v.convert('RGB')).astype(np.int16)
  diff=np.max(np.abs(u-v),axis=2)
  mask=np.zeros((720,1280),dtype=bool)
  for root in press['visible_root_uv']:
   x,y=round(root[0]*1280),round(root[1]*720)
   mask[max(0,y-36):min(720,y+7),max(0,x-14):min(1280,x+15)]=True
  ROI=diff[mask] if mask.any() else diff.ravel()
  result.append({'frame':f['index'],'actual_solver_contact':f['actual_surface_contact'],'positive_source_impulse_ns':fx['last_positive_impulse_ns'],'actual_source_role':press['last_source_role'],'actual_source_mark_count':b['actual_press_count'],'actual_affected_roots':press['actual_affected_source_seats'],'visible_root_count':len(press['visible_root_uv']),'recovering_marks':press['recovering_marks'],'same_native_draws':f['draws'],'same_native_primitives':f['primitives'],'local_changed_pixels_gt10':int((ROI>10).sum()),'local_ROI_pixels':int(ROI.size),'local_mean_max_RGB_delta':float(ROI.mean()),'whole_frame_mean_max_RGB_delta':float(diff.mean())})
assert any(m['actual_source_mark_count']==0 and not m['actual_solver_contact'] for m in result),'actual early no-contact control'
assert any(m['actual_solver_contact'] and m['positive_source_impulse_ns']>0 and m['actual_source_mark_count']>0 and m['actual_affected_roots']>0 and m['visible_root_count']>0 and m['local_changed_pixels_gt10']>=20 for m in result),'actual true contact visibly bends existing native source blade silhouettes'
assert any(m['recovering_marks']>0 for m in result),'actual blade recovery represented in later native poses'
Path(a.out).write_text(json.dumps({'native_software_forward_plus':True,'actual_path_m':d['physical_ticks'][-1]['path_m'],'actual_contact_frames':d['actual_contact_frames'],'actual_source_frames':result,'visual_acceptance':'human review required; no hardware GPU/FPS, no physical plant material claim'},indent=2))
print('Actual same-pose native source blade geometry/contact screenshot proof passed.')
