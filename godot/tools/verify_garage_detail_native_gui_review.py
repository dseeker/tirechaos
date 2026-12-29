#!/usr/bin/env python3
"""Independent actual native Garage Detail raster/geometry gate; no quality score."""
import argparse, hashlib, json, math, pathlib
from PIL import Image, ImageChops
p=argparse.ArgumentParser();p.add_argument('capture');p.add_argument('--arm',choices=['central','fallback'],required=True);a=p.parse_args();d=pathlib.Path(a.capture)
r=json.loads((d/'report.json').read_text()); assert r['renderer']=='forward_plus' and r['driver']=='vulkan' and r['actual_native_window'] is True and r['fixed_yaw_diagnostic'] is True and r['failures']==0 and r['arm']==a.arm
assert len(r['rows'])==3 and [x['label'] for x in r['rows']]==['01-true-scale','02-detail','03-restored']
assert r['adapter'] and r['engine']['major']==4 and r['engine']['minor']==8
images=[];metrics=[]
def rgb(meta):
 f=d/meta['path'];data=f.read_bytes();assert hashlib.sha256(data).hexdigest()==meta['sha256']
 with Image.open(f) as im: im.verify()
 with Image.open(f) as im:
  assert im.size==tuple(meta['size']);im.load();return im.convert('RGB')
def count_maxdiff(x,y,t=12):
 return sum(max(q)>t for q in ImageChops.difference(x,y).getdata())
for row in r['rows']:
 full,studio,bg,restored=[rgb(row[k]) for k in ['full','studio','background','restored']]
 assert full.size==(960,540)==tuple(row['root_window_size']) and tuple(row['logical_content_scale_size'])==(1600,900)
 assert studio.size==bg.size==restored.size==tuple(row['studio_viewport_size'])
 bbox=row['projected_tire_bbox_studio'];x,y=bbox['position'];w,h=bbox['size'];crop=(math.floor(x),math.floor(y),math.ceil(x+w),math.ceil(y+h))
 assert 0<=crop[0]<crop[2]<=studio.width and 0<=crop[1]<crop[3]<=studio.height
 # Intrinsic viewport projection is measured directly; never treat logical
 # screen coordinates as PNG pixels or infer the scale from an output crop.
 s,b,t=[im.crop(crop) for im in [studio,bg,restored]]
 changed=count_maxdiff(s,b); repeat=count_maxdiff(t,b); drift=count_maxdiff(s,t)
 visible=min(changed,repeat);assert visible>0 and drift<=max(20,visible*.1), (row['label'],visible,drift)
 metrics.append({'label':row['label'],'intrinsic_studio_size':studio.size,'projected_tire_roi':crop,'visible_silhouette_witness_px':visible,'repeat_drift_px':drift,'visible_fraction_of_studio':visible/(studio.width*studio.height),'threshold':12})
 images.append(full)
a0,a1,a2=r['rows'];m0,m1,m2=metrics
for row in r['rows']:
 assert row['item']=='child_bike' and row['design']==0 and row['fitting']==0 and row['model_scale']==[1,1,1] and row['camera_fov']==46
assert not a0['detail'] and a1['detail'] and not a2['detail'];assert a0['camera_position']==a2['camera_position'] and a1['camera_position']!=a0['camera_position']
assert a0['model_rotation']==a1['model_rotation']==a2['model_rotation'];assert a0['projected_tire_bbox_studio']==a2['projected_tire_bbox_studio']
assert 'DETAIL VIEW / NOT SCALE COMPARABLE' in a1['size_label'] and all('TRUE SCALE / FIXED EYE' in q['size_label'] for q in [a0,a2]);assert m1['visible_silhouette_witness_px']>=8*m0['visible_silhouette_witness_px'] and m1['visible_fraction_of_studio']>=.04
assert abs(m0['visible_silhouette_witness_px']-m2['visible_silhouette_witness_px'])<=max(20,m0['visible_silhouette_witness_px']*.1)
giant=r['giant']; giant_full=rgb(giant['full']); giant_studio=rgb(giant['studio'])
assert giant_full.size==(960,540) and giant['item']!='child_bike' and giant['model_scale']==[1,1,1] and giant['camera_position']==a0['camera_position'] and giant['camera_fov']==a0['camera_fov'] and giant['camera_forward'][1]>0>a0['camera_forward'][1] and giant['mesh_size'][1]>5*a0['mesh_size'][1] and 'TRUE SCALE / FIXED EYE' in giant['size_label'] and not giant['detail']
images.append(giant_full);atlas=Image.new('RGB',(960*2,540*2)); [atlas.paste(im,(i%2*960,i//2*540)) for i,im in enumerate(images)];atlas.save(d/'actual-full-gui-comparison.png')
result={'arm':a.arm,'renderer':r['renderer'],'driver':r['driver'],'adapter':r['adapter'],'technical_pass':True,'visual_acceptance':False,'metrics':metrics,'detail_to_true_visible_ratio':m1['visible_silhouette_witness_px']/m0['visible_silhouette_witness_px'],'true_scale_child_to_giant_height_ratio':giant['mesh_size'][1]/a0['mesh_size'][1],'board_sha256':hashlib.sha256((d/'actual-full-gui-comparison.png').read_bytes()).hexdigest()};(d/'actual-native-gui-verification.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
