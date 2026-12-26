"""True source-gray gravel sparse review against exact independently green R4."""
import argparse,json,hashlib
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
from validate_swiss_last_light_authentic_suv_motion import check,norm
from validate_swiss_last_light_ground_r4 import read as read_r4
from validate_swiss_last_light_ground_r3 import indices,linear
from validate_swiss_last_light_ground_r2 import read as read_r2
PREFIX='res://assets/swiss_last_light_ground/gravel_floor_02/'
BINDINGS={'gravel_color':'diff.jpg','gravel_normal':'nor_gl.jpg','gravel_arm':'arm.jpg','full_gravel_color':'diff.jpg','full_gravel_normal':'nor_gl.jpg','full_gravel_arm':'arm.jpg','full_gravel_height':'disp.png','full_gravel_roughness':'rough.jpg'}
def read(p):
 p=Path(p);d,w=read_r4(p);check(d['neutral_gravel_requested'] and '--swiss-last-light-neutral-gravel' in d['args'],'actual separate native neutral gravel opt-in')
 q=(p/'neutral-gravel-qa.log').read_text();check('SWISS SOURCE R5 NEUTRAL GRAVEL QA' in q and 'FAIL ' not in q,'actual native gray road source fixture passed')
 m=json.loads((p/'neutral-gravel-source-pinned.json').read_text());pol=json.loads((p/'neutral-gravel-import-policy.json').read_text());check(m['asset']=='gravel_floor_02' and m['license']=='CC0 1.0' and m['provider_dimensions_m']==[2.,2.] and len(pol)==5,'exact original 2m native CC0 source data/import proof')
 for name,file in BINDINGS.items():check(d['actual_ground_texture_bindings'][name]==PREFIX+file,'actual rendered stage original source binding '+name)
 check('forrest_ground_03' in d['actual_ground_texture_bindings']['full_forest_color'] and 'leafy_grass' in d['actual_ground_texture_bindings']['full_grass_color'],'prior original forest and grass bindings unchanged')
 return d,w

def compare(candidate,baseline,r2,cinema,before,r31,out):
 a,wa=read_r4(baseline);b,wb=read(candidate);x,_=read_r2(r2);y=json.loads((Path(cinema)/'last-light-moving-review.json').read_text());z=json.loads((Path(before)/'last-light-moving-review.json').read_text());v=json.loads((Path(r31)/'last-light-moving-review.json').read_text())
 check(a['lighting']==b['lighting']==x['lighting']==y['lighting'] and a['physical_tire']==b['physical_tire']==x['physical_tire']==y['physical_tire'] and a['material_shader']==b['material_shader']==x['material_shader'],'exact prior road shader, lighting, body and optics')
 for key in ['source_sha','layout_sha','tree_site_signature','road_tree_count','existing_physical_cylinders','non_tree_target_count','raw_dtm_triangles']:check(wa[key]==wb[key],'identical actual source physics '+key)
 max_delta=0.;metrics=[]
 for old,new,approved in zip(a['physical_ticks'],b['physical_ticks'],y['frames']):
  check(old['physics_tick']==new['physics_tick'] and abs(old['simulation_s']-new['simulation_s'])<.001,'same actual physics ticks')
  for key in ['tire','velocity','angular_velocity']:check(norm(old[key],new[key])<.001,'same real body motion '+key)
  for key in ['position','focus']:check(norm(old['camera'][key],new['camera'][key])<.001 and norm(new['camera'][key],approved['camera'][key])<.001,'same real camera '+key)
  check(norm(new['tire'],approved['tire'])<.001 and old['actual_surface_contact']==new['actual_surface_contact']==approved['actual_surface_contact'] and old['score']==new['score']==approved['score'] and old['hits']==new['hits']==approved['hits'],'same legal physical route/feedback events')
  for key in ['source_mask_sha','visual_mask_sha','measured_cover_enabled','source_revision','physical_colliders','road_role_instances']:check(old['art']['source_turf'][key]==new['art']['source_turf'][key],'same exact R4 source cover '+key)
  max_delta=max(max_delta,norm(old['tire'],new['tire']))
 for idx,old,new,previous,six,prior in zip(indices,a['frames'],b['frames'],x['frames'],z['frames'],v['frames']):
  check(new['draws']==old['draws'] and new['primitives']==old['primitives'],'material-only review exact previous native draw/primitive witness '+str(idx))
  check(new['draws']<previous['draws']*.91 and new['primitives']<=previous['primitives']*1.05 and new['primitives']<six['primitives'] and new['draws']<=six['draws']*1.03 and new['draws']<=prior['draws']*1.03 and new['primitives']<=prior['primitives']*1.01,'preserve all earlier native budget gates '+str(idx))
  with Image.open(Path(baseline)/old['name']) as u,Image.open(Path(candidate)/new['name']) as n:
   u=u.convert('RGB');n=n.convert('RGB');box=(45,430,480,680);diff=ImageChops.difference(u,n);left=ImageStat.Stat(u.crop(box)).median;right=ImageStat.Stat(n.crop(box)).median;lr=[linear(q) for q in left];rr=[linear(q) for q in right]
   metrics.append({'frame':idx,'road_roi_rgb_delta':ImageStat.Stat(diff.crop(box)).mean,'road_roi_median_srgb_before':left,'road_roi_median_srgb_after':right,'road_roi_linear_G_R_before':lr[1]/max(.001,lr[0]),'road_roi_linear_G_R_after':rr[1]/max(.001,rr[0]),'road_roi_linear_B_G_before':lr[2]/max(.001,lr[1]),'road_roi_linear_B_G_after':rr[2]/max(.001,rr[1]),'draws_before':old['draws'],'draws_after':new['draws'],'primitives_before':old['primitives'],'primitives_after':new['primitives']})
 check(all(m['road_roi_linear_G_R_after']>m['road_roi_linear_G_R_before'] and m['road_roi_linear_B_G_after']>m['road_roi_linear_B_G_before'] for m in metrics),'actual source road is neutralized by genuine new original gray source, not grading')
 Path(out).write_text(json.dumps({'actual_path_delta_m':max_delta,'path_m':b['physical_ticks'][-1]['path_m'],'contacts':b['actual_contact_frames'],'source_colliders':wb['existing_physical_cylinders'],'frames':metrics,'visual_acceptance':'human review required; no hardware FPS or in-situ albedo claim'},indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('candidate');p.add_argument('--baseline');p.add_argument('--r2');p.add_argument('--cinema');p.add_argument('--before-lod');p.add_argument('--r31');p.add_argument('--out',default='r5-metrics.json');a=p.parse_args()
 if a.baseline:compare(a.candidate,a.baseline,a.r2,a.cinema,a.before_lod,a.r31,a.out)
 else:read(a.candidate)
 print('Actual source ground R5 neutral gravel sparse frame proof passed.')
