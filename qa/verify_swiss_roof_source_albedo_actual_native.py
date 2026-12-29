#!/usr/bin/env python3
"""Independent actual native matched source roof/scene verification. No image edits."""
import hashlib,json,pathlib,sys,numpy as np
from PIL import Image
R=pathlib.Path(sys.argv[1]);arms=('stock','positive','negative');qs={a:json.loads((R/a/'report.json').read_text()) for a in arms};S=qs['stock'];P=qs['positive'];N=qs['negative'];H=lambda b:hashlib.sha256(b).hexdigest();names=('01-bergwinkel-valley','02-slate-close','03-terracotta-close')
for a,q in qs.items():
 assert q['suite']=='swiss-roof-source-albedo-actual-native' and q['roof_arm']==a and q['actual_native_inspection_only'] and q['renderer']=='forward_plus' and q['render_driver']=='vulkan' and q['no_launch_no_score'] and q['no_QA_light_or_material_setter'] and not q['art_acceptance']
 assert q['adapter']==S['adapter'] and q['requested_cpu_index']==S['requested_cpu_index'] and q['actual_saved_OFF_profile_sha']==S['actual_saved_OFF_profile_sha']==H((R/'saved/verified-off.cfg').read_bytes())
 assert q['original_environment']==q['active_environment']==S['original_environment'] and q['actual_roof_profiles']['nonroof_hash']==S['actual_roof_profiles']['nonroof_hash']
 for key in ('source_hashes','coarse_all_tiles','initial_collision','initial_fine_keys','material','actual_geometry_source','roof_close_source_witnesses','landmark_source_seat_witness','landmark_actual_view_witnesses'):
  assert q[key]==S[key],(a,key)
 assert len(q['rows'])==3 and len(q['roof_close_source_witnesses'])==2
 for row,sr,name in zip(q['rows'],S['rows'],names):
  assert row['name']==name and row['width']==960 and row['height']==540
  for k in sr:
   if k!='sha256':assert row[k]==sr[k],(a,name,k)
  assert abs(row['manual_ev100']-np.log2(8*8*640))<1e-5
 assert len(q['actual_roof_profiles']['profiles'])==8
 for row,sr in zip(q['actual_roof_profiles']['profiles'],S['actual_roof_profiles']['profiles']):
  for k in ('profile','role','non_color_hash','textures'):assert row[k]==sr[k]
  if a=='positive':assert all(abs(x-[1.,.90,.88,.96][row['profile']])<1e-5 for x in row['source_linear'])
  else:assert row==sr
assert [x['role'] for x in S['roof_close_source_witnesses']]==['slate','terracotta'] and S['actual_geometry_source']['actual_target_count']>0
ims={}
for a,q in qs.items():
 for row in q['rows']:
  fp=R/a/(row['name']+'.png');data=fp.read_bytes();assert H(data)==row['sha256'];im=Image.open(fp);im.load();assert im.size==(960,540);ims[a,row['name']]=np.asarray(im.convert('RGB'),dtype=np.uint8)
for name in names:assert S['rows'][names.index(name)]['sha256']==N['rows'][names.index(name)]['sha256'] and np.array_equal(ims['stock',name],ims['negative',name]),name

def project_inner_triangle(w):
 assert w['source_sun_dot']>.1 and w['area_m2']>2
 points=[]
 for q in w['projected_inner_triangle']:
  assert q['logical_viewport_extent']==[1600.0,900.0] and q['actual_framebuffer_extent']==[960,540]
  xy=np.array(q['unrounded_framebuffer_xy']);assert np.allclose(xy,np.array(q['logical_xy'])*.6,atol=.0002);assert (xy>=0).all() and (xy<[960,540]).all();points.append(xy)
 pts=np.array(points);p0,p1,p2=pts;d=np.cross(p1-p0,p2-p0);assert abs(d)>24
 y,x=np.mgrid[0:540,0:960];v=np.stack([x,y],axis=-1)-p0;s=np.cross(v,p2-p0)/d;t=np.cross(p1-p0,v)/d;mask=(s>=0)&(t>=0)&(s+t<=1);assert mask.sum()>=64
 center=w['projected_centre'];assert center['logical_viewport_extent']==[1600.,900.] and center['actual_framebuffer_extent']==[960,540];cx,cy=center['pixel_xy'];assert mask[cy,cx]
 return mask,pts

def stats(im,mask):
 p=im[mask];lum=p@np.array([.2126,.7152,.0722]);return {'count':int(mask.sum()),'median_rgb8_luminance':float(np.median(lum)),'p95_rgb8_luminance':float(np.percentile(lum,95)),'black_fraction':float(np.mean(lum<8)),'clipped_any_fraction':float(np.mean(np.max(p,axis=1)>=254))}
metrics={}
for name,w in zip(names[1:],S['roof_close_source_witnesses']):
 m,pts=project_inner_triangle(w);v={a:stats(ims[a,name],m) for a in arms};v['source_projected_inner_triangle_pixels']=pts.tolist();v['source_role']=w['role'];v['actual_changed_pixels']=int(np.count_nonzero(np.any(ims['stock',name][m]!=ims['positive',name][m],axis=1)));metrics[name]=v
 # Exposure balanced separately: only source material tint should cause
 # actual improvement on the predeclared roof ROI. Preserve all raw on RED.
 assert v['actual_changed_pixels']>0 and v['positive']['median_rgb8_luminance']>v['stock']['median_rgb8_luminance'] and v['positive']['clipped_any_fraction']<=max(.005,v['stock']['clipped_any_fraction']),name
metrics['wide_actual_changed_pixel_fraction']=float(np.mean(np.any(ims['stock',names[0]]!=ims['positive',names[0]],axis=2)));assert metrics['wide_actual_changed_pixel_fraction']>0
res={'actual_source_native_technical_pass':True,'actual_art_acceptance':False,'actual_same_host_stock_negative_exact':True,'actual_same_source_geometry_footings_and_targets':True,'actual_source_material_only':True,'actual_roof_source_inner_triangle_metrics':metrics,'limitations':'Actual source-projected central triangle pixels, not segmentation; roof occlusion and final scene art require independent visual inspection. Authored Swiss building meshes, existing licensed photographic material maps; not measured local buildings or user GPU proof.'};(R/'actual-independent-roof-source-metrics.json').write_text(json.dumps(res,indent=2)+'\n');print(json.dumps(res,indent=2))
