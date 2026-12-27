"""Deterministic, paused cosmetic cell readiness matched native source review.
The earlier immutable async R5 exact-draw failure remains archived; this
fresh pair uses identical runtime code except the source gravel flag.
"""
import argparse,json,hashlib
from pathlib import Path
from PIL import Image,ImageStat,ImageChops
from validate_swiss_last_light_authentic_suv_motion import check,norm,source_witness
from validate_swiss_last_light_ground_r4 import read as read_r4
from validate_swiss_last_light_ground_r5 import compare as original_compare,read as read_r5
from validate_swiss_last_light_ground_r3 import indices

def doc(p):return json.loads((Path(p)/'last-light-moving-review.json').read_text())
def ready(d):
 check(d['settled_pair'] and len(d['source_readiness_witnesses'])==len(d['frames']),'actual review-only source residency settled every sparse frame')
 for f,w in zip(d['frames'],d['source_readiness_witnesses']):
  check(w['index']==f['index'] and w['actual_physics_tick']==f['physics_tick'] and w['actual_body_unchanged'] and w['source_settled'] and len(w['source_positions_sha'])==64,'actual source residency barrier preserved exact physical frame')
def main(a):
 b,wb=read_r4(a.baseline);c,wc=read_r5(a.candidate);p=doc(a.previous_r4)
 check(not b['neutral_gravel_requested'] and '--swiss-last-light-neutral-gravel' not in b['args'],'actual fresh baseline original R4 gravel binding')
 check('gravel_road' in b['actual_ground_texture_bindings']['full_gravel_color'],'actual original R4 source material')
 check(b['source_sha']==c['source_sha'],'same exact candidate code, only explicit actual source map selection differs')
 ready(b);ready(c)
 for x,y,z in zip(b['frames'],c['frames'],p['frames']):
  for key in ['active_cells','active_batches','instances','triangles','near_instances','source_revision']:
   check(x['art']['source_turf'][key]==y['art']['source_turf'][key],'exact settled live visual source geometry '+key)
  check(y['draws']==x['draws'] and y['primitives']==x['primitives'],'strict exact paired native draw/primitive equality')
  check(y['draws']<=z['draws']*1.03 and y['primitives']<=z['primitives']*1.01,'preserve prior immutable R4 budget')
 for x,y in zip(b['source_readiness_witnesses'],c['source_readiness_witnesses']):
  check(x['source_positions_sha']==y['source_positions_sha'],'exact settled source seats in both real renders')
 # Prior strict R2,R3,R3.1 budgets and identical route/camera/source remain.
 original_compare(a.candidate,a.baseline,a.r2,a.cinema,a.before_lod,a.r31,a.out)
 d=doc(a.contact);ready(d);w=source_witness(Path(a.contact))
 check(d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['software'] and d['physical_units'] and d['contact_capture'] and d['neutral_gravel_requested'] and '--swiss-last-light-contact-fx' in d['args'],'genuine opt-in native source dust captured')
 check(d['source_sha']==c['source_sha'] and d['physical_tire']==c['physical_tire'] and d['lighting']==c['lighting'] and d['actual_ground_texture_bindings']==c['actual_ground_texture_bindings'],'same exact source, tire, optics, and material')
 for key in ['source_sha','layout_sha','tree_site_signature','road_tree_count','existing_physical_cylinders','non_tree_target_count','raw_dtm_triangles']:check(w[key]==wc[key],'source physics retained '+key)
 check(d['sparse_indices']==[8,19,20,22,23] and len(d['physical_ticks'])==len(c['physical_ticks'])==24,'all actual 24 samples + five raw contact screenshots')
 for j,k in zip(d['physical_ticks'],c['physical_ticks']):
  check(j['physics_tick']==k['physics_tick'] and abs(j['simulation_s']-k['simulation_s'])<.001,'same actual physics cadence')
  for key in ['tire','velocity','angular_velocity']:check(norm(j[key],k[key])<.001,'actual identical trajectory '+key)
  for key in ['position','focus']:check(norm(j['camera'][key],k['camera'][key])<.001,'actual identical camera '+key)
  check(j['actual_surface_contact']==k['actual_surface_contact'] and j['score']==k['score'] and j['hits']==k['hits'],'same actual physical contact/score/hits')
  fx=j['source_ground_contact_fx'];check(fx['visual_only'] and fx['physical_colliders']==0 and fx['airborne_emissions']==0 and fx['live_particles']<=72 and fx['source_mask_sha']==k['art']['source_turf']['source_mask_sha'],'bounded genuine contact source visual-only')
  if fx['last_emitted']>0:check(fx['last_actual_contact'] and fx['last_positive_impulse_ns']>0,'every new puff from actual positive solver contact')
 check(d['physical_ticks'][-1]['source_ground_contact_fx']['emitted']>0 and d['physical_ticks'][-1]['source_ground_contact_fx']['gravel_contact_ticks']>0,'actual source gravel dust produced')
 qlog=(Path(a.contact)/'contact-fx-qa.log').read_text()
 check('SWISS SOURCE CONTACT FX QA' in qlog and 'FAIL ' not in qlog,'actual ordinary headless contact-only emission proof')
 metrics=[]
 for f in d['frames']:
  fpath=Path(a.contact)/f['name'];check(hashlib.sha256(fpath.read_bytes()).hexdigest()==f['sha256'],'exact native raw framebuffer hash')
  with Image.open(fpath) as im:check(im.size==(1280,720),'actual native 720p')
  fx=f['source_ground_contact_fx']
  if f['index'] in indices:
   base=next(x for x in c['frames'] if x['index']==f['index'])
   # one extra soft billboard draw, 2 primal tris per visible particle.
   # Actual native compositor passes can count a few more; retain hard cap.
   check(f['draws']<=base['draws']+3 and f['primitives']<=base['primitives']+1000,'bounded actual native FX renderer delta')
   with Image.open(fpath) as after,Image.open(Path(a.candidate)/base['name']) as before:
    bounds=f['camera']['envelope']['bounds_uv'];box=(max(0,int((bounds[0]-.20)*1280)),max(0,int((bounds[1]-.12)*720)),min(1280,int((bounds[2]+.20)*1280)),min(720,int((bounds[3]+.25)*720)))
    delta=ImageStat.Stat(ImageChops.difference(after.convert('RGB'),before.convert('RGB')).crop(box)).mean
    metrics.append({'frame':f['index'],'actual_contact':f['actual_surface_contact'],'fx_last_contact':fx['last_actual_contact'],'positive_impulse_ns':fx['last_positive_impulse_ns'],'live':fx['live_particles'],'new':fx['last_emitted'],'role':fx['last_role'],'local_rgb_delta':delta,'draw_delta':f['draws']-base['draws'],'primitive_delta':f['primitives']-base['primitives']})
 check(any(f['actual_surface_contact'] and f['source_ground_contact_fx']['visible_instances']>0 for f in d['frames']),'actual visible source dust while tire solver is in contact')
 check(any(m['live']>0 and sum(m['local_rgb_delta'])>.02 for m in metrics),'actual visible framebuffer difference in tire vicinity')
 Path(a.contact_out).write_text(json.dumps({'actual_source_contact_metrics':metrics,'source_fx':d['physical_ticks'][-1]['source_ground_contact_fx'],'native_body_path_m':d['physical_ticks'][-1]['path_m'],'visual_acceptance':'human review required; no hardware FPS or in-situ dust reflectance claim'},indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser()
 for k in ['baseline','candidate','contact','previous-r4','r2','cinema','before-lod','r31','out','contact-out']:p.add_argument('--'+k,required=True)
 main(p.parse_args())
 print('Actual source ground R5 fresh paired material and real source solver contact FX passed.')
