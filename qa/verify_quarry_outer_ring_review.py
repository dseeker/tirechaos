#!/usr/bin/env python3
"""Strict actual QA comparison; partial visual evidence never becomes acceptance."""
import argparse,hashlib,json,pathlib,statistics,struct,sys
from PIL import Image,ImageDraw
p=argparse.ArgumentParser();p.add_argument('evidence');p.add_argument('reference');a=p.parse_args();root=pathlib.Path(a.evidence);ref=json.load(open(a.reference))
sha=lambda x:hashlib.sha256(x).hexdigest()
def read_log(path,key):
 return json.loads(next(l[len(key)+1:] for l in path.read_text().splitlines() if l.startswith(key+' ')))
def mask_pixels(file,poly):
 im=Image.open(file).convert('RGB');assert im.size==(960,540);m=Image.new('1',im.size);ImageDraw.Draw(m).polygon([tuple(x) for x in poly],fill=1);return [v for v,k in zip(im.getdata(),m.getdata()) if k]
def pale(t):
 r,g,b=t;return 126<=r<=145 and 131<=g<=151 and 135<=b<=156 and 7<=b-r<=15
report={'actual_native_software_only':True,'visual_acceptance':False,'matches':[],'roi_proxy':'pale horizon color proxy only, not semantic depth/lighting/photorealism','roi_gates':[],'source_geometry_and_physics_exact':False}
for arm,want in [('off',False),('on',True)]:
 d=root/arm;src=read_log(d/'source.log','QUARRY_OUTER_SOURCE');ass=read_log(d/'assembly.log','QUARRY_OUTER_ASSEMBLY');route=read_log(d/'launch.log','QUARRY_OUTER_LAUNCH')
 assert src['source_active'] and src['outer_active']==want and src['old_arrays_sha']==ref['prior_actual_old_arrays_sha'] and src['old_faces']==504216 and src['collision_objects']==1
 assert src['new_faces']==(80600 if want else 0) and src['shared']==(1200 if want else 0)
 assert ass.pop('outer_active')==want and ass.pop('outer_faces')==(80600 if want else 0) and ass==ref['prior_actual_assembly']
 assert route.pop('active_outer')==want and route==ref['prior_actual_legal_route'] and len(route['checkpoints'])==29
report['source_geometry_and_physics_exact']=True
raw=[json.load(open(root/arm/'report.json')) for arm in ('off','on')]
assert raw[0]['outer_active'] is False and raw[1]['outer_active'] is True
assert all(x['source_active'] and x['inspection_only'] and x['renderer']=='forward_plus' and x['render_driver']=='vulkan' and x['old_faces']==504216 for x in raw)
assert raw[0]['old_arrays_sha']==raw[1]['old_arrays_sha'] and raw[0]['outer_faces']==0 and raw[1]['outer_faces']==80600
for i,expected in enumerate(ref['camera_poses']):
 lab=expected['label'];dig=[]
 for arm,q in zip(('off','on'),raw):
  assert len(q['views'])==3;v=q['views'][i];assert all(v[k]==expected[k] for k in expected) and v['save_ok']
  png=(root/arm/(lab+'.png')).read_bytes();assert png[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',png[16:24])==(960,540) and sha(png)==v['sha256'];dig.append(sha(png))
  with Image.open(root/arm/(lab+'.png')) as im:im.verify()
 report['matches'].append({'label':lab,'exact_previous_actual_pose':True,'off_sha256':dig[0],'on_sha256':dig[1],'pixels_differ':dig[0]!=dig[1]})
assert any(x['pixels_differ'] for x in report['matches'])
for lab,q in ref['void_proxy_roi'].items():
 x,y=[mask_pixels(root/arm/(lab+'.png'),q['polygon']) for arm in ('off','on')];assert len(x)==len(y)>0
 fx=sum(map(pale,x))/len(x);fy=sum(map(pale,y))/len(y);changed=sum(max(abs(int(a)-int(b)) for a,b in zip(u,v))>=8 for u,v in zip(x,y))/len(x)
 baseline=fx>=q['min_baseline_pale_fraction'];delta=fx-fy;ok=baseline and delta>=q['min_absolute_pale_fraction_drop'] and changed>=q['min_fraction_changed_max_channel_ge8']
 report['roi_gates'].append({'label':lab,'pixels':len(x),'prior_actual_pale_fraction':q['prior_source_on_pale_fraction'],'off_pale_fraction':fx,'on_pale_fraction':fy,'absolute_pale_fraction_drop':delta,'fraction_changed_max_channel_ge8':changed,'baseline_reproduced':baseline,'proxy_improvement':ok})
control=[mask_pixels(root/arm/'ground-launch-yard.png',ref['ground_control_polygon']) for arm in ('off','on')];med=statistics.median(max(abs(int(a)-int(b)) for a,b in zip(x,y)) for x,y in zip(*control));report['ground_control_median_max_channel_delta']=med;report['ground_control_stable']=med<=ref['ground_control_max_median_channel_change'];report['roi_proxy_gate_pass']=all(q['proxy_improvement'] for q in report['roi_gates']) and report['ground_control_stable'];report['hold_reason']='Always held for critical human/agent review and real GPU; transfer far-source cap remains explicitly uncovered. Numeric ROI proxy does not certify semantic gap closure, materials or aesthetics.'
(root/'matched-review.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));sys.exit(0 if report['roi_proxy_gate_pass'] else 1)
