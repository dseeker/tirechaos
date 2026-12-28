#!/usr/bin/env python3
"""Strict actual thermal material-only matched gate; never accepts aesthetics."""
import argparse,hashlib,json,pathlib,re,statistics,struct,sys
from PIL import Image,ImageChops
p=argparse.ArgumentParser();p.add_argument('evidence');p.add_argument('reference');a=p.parse_args();r=pathlib.Path(a.evidence);ref=json.load(open(a.reference));rows={};im={};names=['01-wide-crater-ready','02-legal-moving-heat','03-legal-sustained-heat'];report={'native_software_actual':True,'visual_acceptance':False,'comparisons':[],'actual_source_legal_contact_exact':False}
selected=(r/'vulkan-selected.txt').read_text();selection=re.search(r'(?m)^GPU_INDEX=(\d+)$',selected);assert selection
vulkan=(r/'vulkan-selected-device.log').read_text();actual_gpu=None
for m in re.finditer(r'(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)',vulkan):
 if m.group(1)==selection.group(1):
  block=m.group(2);assert re.search(r'deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b',block)
  name=re.search(r'(?m)^\s*deviceName\s*=\s*(.+?)\s*$',block);assert name;actual_gpu=name.group(1).strip();break
assert actual_gpu and any(x in actual_gpu.lower() for x in ('llvmpipe','lavapipe'))
report['actual_cpu_gpu_index']=int(selection.group(1));report['actual_cpu_gpu_name']=actual_gpu
for arm in ('baseline','positive'):
 d=r/arm;q=json.load(open(d/'report.json'));rows[arm]=q
 assert q['arm']==arm and q['renderer']=='forward_plus' and q['driver']=='vulkan' and any(x in q['adapter'].lower() for x in ('llvmpipe','lavapipe')) and q['draw_frames_each']==12 and q['adapter'].strip().lower()==actual_gpu.lower()
 assert q['actual_legal_contact_only'] and q['thermal_material_actual']==(arm=='positive') and not q['shared_particle_mode'] and q['original_source_field']==ref['source_field_sha256']
 assert [v['label'] for v in q['rows']]==names and len(q['rows'])==3
 log=(d/'godot.log').read_text(errors='replace');assert actual_gpu.lower() in log.lower(),(arm,'actual selected adapter not in renderer log');assert not re.search(r'(?im)script error:|shader (?:compilation|compile|parser|parse) (?:failed|error)|shader error|error:.*(?:invalid shader|shader compilation|shader parser|compiling shader|shader_rd\.cpp)',log),arm
 for i,v in enumerate(q['rows']):
  b=(d/(v['label']+'.png')).read_bytes();assert b[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',b[16:24])==(960,540) and (v['width'],v['height'])==(960,540) and hashlib.sha256(b).hexdigest()==v['sha256'];
  with Image.open(d/(v['label']+'.png')) as png:png.verify()
  with Image.open(d/(v['label']+'.png')) as png:png.load();im[arm,v['label']]=png.convert('RGB')
  if i:
   assert v['solver']==ref['contact_rows'][i-1],(arm,i,'native solver does not match exact pre-existing legal headless witness')
   assert v['solver']['actual_terrain_contact'] and v['solver']['state']=='RUNNING' and v['solver']['source_sdf']<-.5
   for c in ('positive_skin','opaque_crust_control','dry_control'):assert v['source_roi_counts'][c]>=5
   assert len(v['source_roi'])==sum(v['source_roi_counts'].values())
   for s in v['source_roi']:
    if s['class'].endswith('control'):assert s['new_model_luma']==0 and (s['old_model_luma']==0 if s['class']=='opaque_crust_control' else s['source_sdf']>2.5)
    else:assert s['class']=='positive_skin' and s['source_sdf']<-.5 and s['new_model_luma']>s['old_model_luma']*2+100
report['actual_source_legal_contact_exact']=True
luma=lambda v:.2126*v[0]+.7152*v[1]+.0722*v[2]
for i,(x,y) in enumerate(zip(rows['baseline']['rows'],rows['positive']['rows'])):
 assert {k:v for k,v in x.items() if k!='sha256'}=={k:v for k,v in y.items() if k!='sha256'},x['label']
 base=im['baseline',x['label']];pos=im['positive',x['label']];diff=ImageChops.difference(base,pos);whole=sum(max(c)>=8 for c in diff.getdata())/(960*540);entry={'label':x['label'],'same_exact_pose_physical_source_clock_and_roi':True,'baseline_sha256':x['sha256'],'candidate_sha256':y['sha256'],'whole_fraction_ge8':whole,'controls':[]}
 if i:
  for cls in ('positive_skin','dry_control','opaque_crust_control'):
   p=[s for s in x['source_roi'] if s['class']==cls];pairs=[(base.getpixel(tuple(s['pixel'])),pos.getpixel(tuple(s['pixel']))) for s in p];delta=[max(abs(int(a)-int(b)) for a,b in zip(u,v)) for u,v in pairs];gain=[luma(v)-luma(u) for u,v in pairs];vis=sum(d>=8 and g>=5 for d,g in zip(delta,gain))/len(delta);median=statistics.median(delta)
   # Positive source must show material change, and dry/opaque control remains
   # very stable; glow spill can invalidate the strict image-control criterion.
   passed=vis>=.30 if cls=='positive_skin' else median<=3
   entry['controls'].append({'class':cls,'n':len(p),'fraction_changed_ge8_luma_gain_ge5':vis,'median_channel_change':median,'median_display_luma_gain':statistics.median(gain),'pass':passed})
  entry['effect_gate_pass']=all(c['pass'] for c in entry['controls'])
 else:entry['effect_gate_pass']=whole>0
 report['comparisons'].append(entry)
report['strict_effect_gate_pass']=all(e['effect_gate_pass'] for e in report['comparisons']);report['hold_reason']='Always held for actual human visual and physical GPU. Source-ray samples verify actual Jolt ground and existing CPU field; image controls may fail because of postprocessing/transparent plume, not proof of material leakage. No default, no particles, no direct dynamic lava lighting or geography claim.'
(r/'thermal-matched-review.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));sys.exit(0 if report['strict_effect_gate_pass'] else 1)
