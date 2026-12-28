#!/usr/bin/env python3
import argparse,json,pathlib,struct
p=argparse.ArgumentParser();p.add_argument('--review',type=pathlib.Path,required=True);p.add_argument('--native',action='store_true');p.add_argument('--ground-contact',action='store_true');a=p.parse_args()
def result(arm):
 pre='OPEN GRASS RESULT '
 return [json.loads(l[len(pre):]) for l in (a.review/arm/'run.log').read_text().splitlines() if l.startswith(pre)][-1]
old,new=(result(n) for n in ('baseline','candidate'))
assert old['fails']==new['fails']==0
if a.ground_contact:
 assert old['candidate'] and new['candidate'] and not old['contact_bridge'] and new['contact_bridge']
 assert not old['source']['ground_contact_active'] and new['source']['ground_contact_active']
 assert new['source']['ground_contact_shader'] in ('res://shaders/regional_landcover.gdshader','res://shaders/irish_mapped_landcover.gdshader')
 assert old['source']['trail']['stamps']==new['source']['trail']['stamps'] and old['source']['trail']['contacts']==new['source']['trail']['contacts']
 assert old['source']['trail']['pixels']==new['source']['trail']['pixels'] and old['source']['trail']['active_observation_tick']==new['source']['trail']['active_observation_tick']
 assert old['rgba_atlas_sha256']==new['rgba_atlas_sha256'] and old['page_index_sha256']==new['page_index_sha256']
 assert old['source']['trail']['last']['active_observation_tick']==new['source']['trail']['last']['active_observation_tick']
 pause=new['mark'].get('pause_clock_witness');assert pause and pause['global_frames']>=64 and pause['tire_pose_unchanged']

else:assert not old['candidate'] and new['candidate']
for k in ('stage','route','tire_id','spec_width_m','mass_kg','trace','contact_ticks','no_contact_ticks'):
 assert old[k]==new[k],(k,old[k],new[k])
assert new['source']['upstream']=='b68e4cc9bc8465e8f5e96a14c892b2fa7aeeb094'
assert new['source']['trail']['cell_m']==.03125 and new['source']['trail']['stamps']>0
assert new['unexpected_stamps']==0 and new['source']['trail']['airborne_writes']==0
assert new['mark']['page_present'] and new['mark']['mid_amount']<new['mark']['stored']
assert old['mark']['point']==new['mark']['point'] and old['mark']['tick']==new['mark']['tick']
assert new['source']['trail']['last']['width_m']>0 and new['source']['trail']['last']['center_delta_m']>0
if a.native:
 assert new['diagnostic_camera']==old['diagnostic_camera'] and new['diagnostic_camera']
 assert new['mark']['native_texture_amount']>.075
 assert new['support_error_m']<.002 and new['roots_checked']>30
 assert new['common_near_added']==new['common_near_removed']==new['common_near_lod_changed']==0
 assert any(s['actual_skate'] for s in new['samples'])
 for arm in ('baseline','candidate'):
  imgs=list((a.review/arm/'frames').glob('*.png'));assert len(imgs)>=5
  for f in imgs:assert struct.unpack('>II',f.read_bytes()[16:24])==(1280,720)
pressure_visual={}
if a.native and a.ground_contact:
 from PIL import Image,ImageChops
 import math
 for k in ('ground_witness_pose','ground_witness_tire','ground_witness_uv','ground_witness_loaded_edge_uv','ground_witness_time','ground_witness_amount'):
  assert old['mark'][k]==new['mark'][k],(k,old['mark'][k],new['mark'][k])
 im_on=Image.open(a.review/'candidate/frames/05-ground-pressure-on.png').convert('RGB')
 im_off=Image.open(a.review/'candidate/frames/06-ground-pressure-off.png').convert('RGB')
 assert im_on.size==im_off.size==(1280,720)
 w,h=im_on.size;u,v=new['mark']['ground_witness_uv'];edges=new['mark']['ground_witness_loaded_edge_uv']
 pixwidth=math.dist((edges[0][0]*w,edges[0][1]*h),(edges[1][0]*w,edges[1][1]*h))
 # Inspect the actual projected contact point, not an arbitrary screen crop.
 radius=max(12,min(220,math.ceil(pixwidth*.65)));cx,cy=round(u*w),round(v*h)
 rect=(max(0,cx-radius),max(0,cy-radius),min(w,cx+radius+1),min(h,cy+radius+1))
 pixels=list(ImageChops.difference(im_on.crop(rect),im_off.crop(rect)).getdata());changed=sum(max(rgb)>=4 for rgb in pixels)
 assert changed>=8,('No visible same physical state contact-material difference at actual projected contact',changed,rect,pixwidth)
 pressure_visual={'changed_contact_crop_pixels':changed,'crop_pixel_count':len(pixels),'crop_rect':rect,'projected_loaded_width_px':pixwidth,'mean_abs_rgb_delta':sum(sum(rgb) for rgb in pixels)/(3*len(pixels))}
report={"stage":new['stage'],"tire_id":new['tire_id'],"width_m":new['spec_width_m'],"mass_kg":new['mass_kg'],"exact_physics":True,"native":a.native,"source":new['source'],"mark":new['mark'],"roots_checked":new['roots_checked'],"support_error_m":new['support_error_m'],"common_added":new['common_near_added'],"common_removed":new['common_near_removed'],"common_lod_changed":new['common_near_lod_changed']}
if pressure_visual:report['pressure_visual']=pressure_visual
if a.ground_contact:report['rgba_atlas_sha256']=new['rgba_atlas_sha256'];report['page_index_sha256']=new['page_index_sha256'];report['pause_clock_witness']=new['mark']['pause_clock_witness']
(a.review/'ab-report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
