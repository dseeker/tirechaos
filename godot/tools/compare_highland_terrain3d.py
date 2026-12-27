#!/usr/bin/env python3
"""Compare actual unchanged physics and native matched scene screenshots; never rate photorealism mechanically."""
import argparse,json,pathlib,hashlib
from collections import Counter
p=argparse.ArgumentParser();p.add_argument('--arms',type=pathlib.Path,required=True);p.add_argument('--out',type=pathlib.Path,required=True);a=p.parse_args()
def path(arm,file):return a.arms/('highland-terrain3d-'+arm)/file
def rows(arm,file,marker):
 return [json.loads(l.split(marker,1)[1]) for l in path(arm,file).read_text().splitlines() if marker in l and l.split(marker,1)[1].startswith('{')]
def timed_contacts(trace):return Counter(json.dumps(x,sort_keys=True,separators=(',',':')) for x in trace['contact_history'])
arms=('baseline','candidate')
t=[rows(arm,'headless-1.log','HIGHLAND PLAYABLE CAREER ')[0] for arm in arms]
trace=[rows(arm,'headless-1.log','HIGHLAND CAREER TRACE ')[0] for arm in arms]
assert t[0]==t[1],t
assert t[0]['physics_frames']==8424 and abs(t[0]['path_m']-642.651789253141)<1e-6 and t[0]['score']==3133 and not t[0]['actual_source_tree_contacts']
assert trace[0]['trajectory']==trace[1]['trajectory'] and timed_contacts(trace[0])==timed_contacts(trace[1])
natural=[rows(arm,f,'HIGHLAND TREE NATURAL RESULT ')[0] for arm in arms for f in ('natural-headless.log','render.log')]
for n in natural:
 assert n['ok'] and n['actual_contact'] and n['solver_hit']['evidence_ns']>0
 for k in ('id','source_tree_root','start','initial','tire_end','path_m','score','solver_hit','actual_contact_signals'):assert n[k]==natural[0][k],(k,n[k],natural[0][k])
frames=[rows(arm,'render.log','HIGHLAND SOURCE TREE FRAME ') for arm in arms]
assert frames[0]==frames[1] and len(frames[0])==3
views=[rows(arm,'region-render.log','HIGHLAND SOURCE SCAN NATIVE ') for arm in arms]
assert len(views[0])==len(views[1])==5
for before,after in zip(*views):
 for k in ('name','eye','look','fov','renderer'):assert before[k]==after[k],(k,before[k],after[k])
 clean=lambda v:{k:q for k,q in v.items() if k not in ('status','decode_verify_ms')}
 assert clean(before['physical_source'])==clean(after['physical_source'])
 assert before['source_ecotones'] is True and after['source_ecotones'] is True
 assert before['renderer']=='forward_plus' and before['result']==after['result']==0
 assert before['material']==after['material']=='res://shaders/highland_regional_scan.gdshader'
 assert before['exterior_material']==after['exterior_material']=='res://shaders/highland_regional_scan_exterior.gdshader'
 b=path('baseline',before['name']+'.png');c=path('candidate',after['name']+'.png')
 assert b.is_file() and c.is_file()
 native_views=[rows(arm,'region-render.log','HIGHLAND TERRAIN3D NATIVE VIEW ') for arm in arms]
 assert len(native_views[0])==len(native_views[1])==5
 for bv,cv in zip(*native_views):
  assert bv['name']==cv['name'] and not bv['clipmap']['enabled'] and cv['clipmap']['enabled']
  assert cv['clipmap']['collision_mode']==0 and cv['clipmap']['regions']==100 and cv['clipmap']['source_post_parity_max_m']<=.025
  assert cv['clipmap']['eligible_source_tiles']==69 and cv['clipmap']['retained_source_tiers']=={'2':58,'4':55,'8':14} and cv['clipmap']['native_max_lod_spacing_m']==8.0
result={'exact_prior_legal_terminal':t[0],'exact_timed_contacts':len(trace[0]['contact_history']),'actual_natural_source_hit':natural[0],'exact_matched_source_views':views,'native_backend_views':native_views,'native_software_not_hardware':True,'visual_quality_requires_human_review':True}
a.out.write_text(json.dumps(result,indent=2));print('PASS exact historical career path, actual source trunk contact, and five actual matching source view pairs with actual plugin backend telemetry.')
