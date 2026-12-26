"""True sparse R4 measured-cover audit against exact prior approved R3.1 native render."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
from validate_swiss_last_light_authentic_suv_motion import check,norm
from validate_swiss_last_light_ground_r3 import read as read_r3,indices
from validate_swiss_last_light_ground_r2 import read as read_r2
RAW_SHA='595da1b77ade5f095cc10bf0bfcc78f234918adf1441355adbf8ca7fde8db5ec'
ORIGINAL_SHA='ee23af0eec67667873cca1ce626f40028bd9364cf7031f1c92dc6eb91d3385cf'

def read(p):
 p=Path(p);d,w=read_r3(p)
 q=(p/'measured-cover-qa.log').read_text();check('SWISS SOURCE R4 MEASURED COVER QA' in q and 'FAIL ' not in q,'actual full-source measured role native QA passed')
 v=json.loads((p/'measured-cover-source-proof.json').read_text());check(v['exact_same_red_bytes'] and v['exact_same_road_dominant_pixels'] and v['exact_same_per_pixel_total'],'actual measured mask source invariants passed')
 check('--swiss-last-light-measured-cover' in d['args'],'explicit native measured cover flag')
 for t in d['physical_ticks']:
  s=t['art']['source_turf'];check(s['measured_cover_enabled'] and s['visual_mask_sha']==RAW_SHA and s['source_mask_sha']==ORIGINAL_SHA,'exact separate visual and canonical physical roles')
  check(s['instances']<=18500 and s['resident_cells']<=84 and s['physical_colliders']==0 and s['road_role_instances']==0 and s['max_width_m']<=.300001 and s['max_height_m']<=.290001,'bounded source visual-only geometry and original road exclusion')
 return d,w

def compare(candidate,baseline,r2,cinema,before,out):
 a,wa=read_r3(baseline);b,wb=read(candidate);x,_=read_r2(r2);y=json.loads((Path(cinema)/'last-light-moving-review.json').read_text());z=json.loads((Path(before)/'last-light-moving-review.json').read_text())
 check(a['lighting']==b['lighting']==x['lighting']==y['lighting'] and a['physical_tire']==b['physical_tire']==x['physical_tire']==y['physical_tire'] and a['material_shader']==b['material_shader']==x['material_shader'],'exact prior native road light, optics, material and physical body')
 for key in ['source_sha','layout_sha','tree_site_signature','road_tree_count','existing_physical_cylinders','non_tree_target_count','raw_dtm_triangles']:check(wa[key]==wb[key],'identical actual source physics '+key)
 max_delta=0.;metrics=[]
 for old,new,approved in zip(a['physical_ticks'],b['physical_ticks'],y['frames']):
  check(old['physics_tick']==new['physics_tick'] and abs(old['simulation_s']-new['simulation_s'])<.001,'same actual physics ticks')
  for key in ['tire','velocity','angular_velocity']:check(norm(old[key],new[key])<.001,'same real body motion '+key)
  for key in ['position','focus']:check(norm(old['camera'][key],new['camera'][key])<.001 and norm(new['camera'][key],approved['camera'][key])<.001,'same real camera '+key)
  check(norm(new['tire'],approved['tire'])<.001 and old['actual_surface_contact']==new['actual_surface_contact']==approved['actual_surface_contact'] and old['score']==new['score']==approved['score'] and old['hits']==new['hits']==approved['hits'],'same legal physical route/feedback events')
  max_delta=max(max_delta,norm(old['tire'],new['tire']))
 for idx,old,new,previous,six in zip(indices,a['frames'],b['frames'],x['frames'],z['frames']):
  check(new['draws']<previous['draws']*.91 and new['primitives']<=previous['primitives']*1.05 and new['primitives']<six['primitives'] and new['draws']<=six['draws']*1.03,'preserve all prior strict R3 native draw and primitive gates '+str(idx))
  check(new['draws']<=old['draws']*1.03 and new['primitives']<=old['primitives']*1.01,'additional exact R3.1 baseline budget guard '+str(idx))
  with Image.open(Path(baseline)/old['name']) as u,Image.open(Path(candidate)/new['name']) as v:
   u=u.convert('RGB');v=v.convert('RGB');box=(930,440,1270,700);diff=ImageChops.difference(u,v)
   metrics.append({'frame':idx,'verge_roi_rgb_delta':ImageStat.Stat(diff.crop(box)).mean,'verge_roi_median_srgb_before':ImageStat.Stat(u.crop(box)).median,'verge_roi_median_srgb_after':ImageStat.Stat(v.crop(box)).median,'draws_before':old['draws'],'draws_after':new['draws'],'primitives_before':old['primitives'],'primitives_after':new['primitives'],'strict_r2_primitives':previous['primitives']})
 check(any(sum(m['verge_roi_rgb_delta'])>3 for m in metrics),'actual source art visibly differs; human acceptance still required')
 Path(out).write_text(json.dumps({'actual_path_delta_m':max_delta,'path_m':b['physical_ticks'][-1]['path_m'],'contacts':b['actual_contact_frames'],'source_colliders':wb['existing_physical_cylinders'],'source_turf_peak':max(t['art']['source_turf']['instances'] for t in b['physical_ticks']),'source_turf_main_build_peak_ms':max(t['art']['source_turf']['main_build_slice_peak_ms'] for t in b['physical_ticks']),'frames':metrics,'visual_acceptance':'human review required; no hardware FPS or surveyed ground-cover claim'},indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('candidate');p.add_argument('--baseline');p.add_argument('--r2');p.add_argument('--cinema');p.add_argument('--before-lod');p.add_argument('--out',default='r4-metrics.json');a=p.parse_args()
 if a.baseline:compare(a.candidate,a.baseline,a.r2,a.cinema,a.before_lod,a.out)
 else:read(a.candidate)
 print('Actual source ground R4 measured cover sparse frame proof passed.')
