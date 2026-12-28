#!/usr/bin/env python3
"""No automatic aesthetic acceptance. Frozen true pose/shape/source/PNG gates."""
import argparse,hashlib,json,pathlib,re,struct,statistics,sys
from PIL import Image,ImageChops
p=argparse.ArgumentParser();p.add_argument('evidence');a=p.parse_args();root=pathlib.Path(a.evidence)
EXPECTED={('crag','baseline'),('crag','crag'),('material','baseline'),('material','photo'),('material','surface')};r={};images={}
crag_names=['01-northeast-crag','02-west-ridge','03-south-sharp-slope','04-southwestern-talus','05-southern-steep-cut'];mater_names=['01-summit-east-valley','02-southwest-rock-snowline','03-bergwinkel-valley','04-north-forest-valley','05-near-ground-contact']
crag_keys=[[9,5],[1,9],[7,12],[3,14],[3,15]]
sha=lambda x:hashlib.sha256(x).hexdigest();report={'native_software_actual':True,'visual_acceptance':False,'comparisons':[],'geometry_and_physical_witnesses':False}
for suite,arm in sorted(EXPECTED):
 d=root/(suite+'-'+arm);q=json.load(open(d/'report.json'));r[suite,arm]=q
 assert q['suite']==suite and q['arm']==arm and q['actual_native_inspection_only'] and q['no_launch_no_score'] and q['renderer']=='forward_plus' and q['render_driver']=='vulkan' and q['draw_frames_each']==16 and any(k in q['adapter'].lower() for k in ('llvmpipe','lavapipe'))
 assert len(q['rows'])==5 and [x['name'] for x in q['rows']]==(crag_names if suite=='crag' else mater_names)
 assert q['coarse_all_tiles']['triangles']==(455680 if arm=='crag' else 311296) and q['coarse_all_tiles']['stride_counts']==({'2':48,'4':208} if arm=='crag' else {'4':256})
 assert q['material']['photo_active']==(arm=='photo') and q['material']['surface_active']==(arm=='surface') and q['material']['shader']==('res://shaders/swiss_geospatial_detail.gdshader' if arm=='surface' else 'res://shaders/swiss_geospatial.gdshader')
 if arm=='photo':assert q['material']['actual_bound_textures']['swiss_photo_macro']['sha256']=='3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67'
 if arm=='surface':assert sum(k.startswith(('swiss_weathered','swiss_layered')) for k in q['material']['actual_bound_textures'])==5
 assert not re.search(r'(?im)shader (?:compilation|compile|parser|parse) (?:failed|error)|shader error|error:.*(?:invalid shader|shader compilation|shader parser|compiling shader|shader_rd\.cpp)',(d/'godot.log').read_text(errors='replace'))
 for i,v in enumerate(q['rows']):
  b=(d/(v['name']+'.png')).read_bytes();assert b[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',b[16:24])==(960,540) and (v['width'],v['height'])==(960,540) and sha(b)==v['sha256'];im=Image.open(d/(v['name']+'.png')).convert('RGB');images[suite,arm,v['name']]=im
  t=v['terrain_tile_witness'];assert t['actual_runtime_max_post_error_m']<.0001 and t['unmodified_source_max_post_error_m']<.0001 and v['photo_source_reference']['not_albedo']
  if suite=='crag':assert t['key']==crag_keys[i] and t['visible'] and not t['physical_near'] and t['authored_pond_modified_emitted_vertices']==0 and t['stride']==(2 if arm=='crag' else 4) and v['physical_collision']==q['initial_collision'] and v['fine_keys']==q['initial_fine_keys']
# The exact same camera, physical source, material or LOD unaffected controls.
pose_keys=('name','source_xz_m','ground_world','terrain_altitude_m','eye_world','target_world','camera_forward','physical_vertical_fov_deg','physical_focal_mm','focus_m','frustum_near','frustum_far','manual_ev100','width','height','photo_source_reference','physical_collision','fine_keys')
for suite,arm in [('crag','crag'),('material','photo'),('material','surface')]:
 base=r[suite,'baseline'];cand=r[suite,arm]
 assert all(base[k]==cand[k] for k in ('environment','source_hashes','initial_collision','initial_fine_keys'))
 if suite=='crag':assert base['material']==cand['material'] and base['coarse_all_tiles']['sha256']!=cand['coarse_all_tiles']['sha256']
 else:assert base['coarse_all_tiles']==cand['coarse_all_tiles']
 for x,y in zip(base['rows'],cand['rows']):
  assert all(x[k]==y[k] for k in pose_keys),(suite,arm,x['name'])
  if suite=='crag':assert x['terrain_tile_witness']['geometry_sha256']!=y['terrain_tile_witness']['geometry_sha256'] and y['terrain_tile_witness']['triangles']>x['terrain_tile_witness']['triangles']
  else:assert x['terrain_tile_witness']==y['terrain_tile_witness']
  # Prior focus target is screen center. Fixed broad focus crop, not semantic mask.
  # Report real numeric changes without tuning thresholds to output. A full ID
  # geometry buffer is absent; visual review of target itself remains mandatory.
  im0=images[suite,'baseline',x['name']];im1=images[suite,arm,x['name']];d=ImageChops.difference(im0,im1);v=list(d.getdata());c=list(d.crop((320,160,640,380)).getdata());change=lambda z:sum(max(p)>=8 for p in z)/len(z)
  report['comparisons'].append({'suite':suite,'arm':arm,'name':x['name'],'baseline_sha256':x['sha256'],'candidate_sha256':y['sha256'],'full_fraction_ge8':change(v),'fixed_center_fraction_ge8':change(c),'different':x['sha256']!=y['sha256']})
report['geometry_and_physical_witnesses']=True
# Each independent treatment must produce actual changed framebuffer pixels on
# at least one source-relevant view, otherwise no native visual-effect proof.
# Full and ROI deltas reported; no unjustified aesthetic/semantic acceptance.
report['independent_native_effect']={arm:any(v['different'] and v['fixed_center_fraction_ge8']>0 for v in report['comparisons'] if v['arm']==arm) for arm in ('crag','photo','surface')}
report['hold_reason']='Numeric framebuffer evidence is not photorealism. Human review of source-matched region, native physical GPU, and separate genuine legal career route suite are mandatory. No default/public promotion.'
(root/'swiss-independent-review.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));sys.exit(0 if all(report['independent_native_effect'].values()) else 1)
