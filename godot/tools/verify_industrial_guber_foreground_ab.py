#!/usr/bin/env python3
import argparse,json,pathlib,struct
from verify_industrial_guber_ab import records
p=argparse.ArgumentParser();p.add_argument('--review',type=pathlib.Path,required=True);p.add_argument('--native',action='store_true');a=p.parse_args()
old,new=(records(a.review/n/'run.log','INDUSTRIAL GUBER RESULT ')[-1] for n in ('baseline','candidate'))
assert old['candidate'] and new['candidate'] and old['fails']==new['fails']==0
for key in ('physics','first','alternate'):assert old[key]==new[key],key
assert old['physics']['statics']==112 and old['physics']['targets']==89
assert old['first']['reason']=='physical_rest' and old['alternate']['reason']=='out_of_bounds'
s0,s1=(records(a.review/n/'run.log','INDUSTRIAL GUBER ACTUAL SOURCE ')[-1] for n in ('baseline','candidate'))
assert s0==s1
f0,f1=(records(a.review/n/'run.log','INDUSTRIAL GUBER FOREGROUND ')[-1] for n in ('baseline','candidate'))
assert not f0['active'] and f1['active'] and f1['panels']==22 and f1['textures']==12
if a.native:
 assert s0['actual_native_readback_canopies']==5716
 for prefix in ('INDUSTRIAL GUBER FOREGROUND FRAME ','INDUSTRIAL GUBER FRAME '):
  c0,c1=(records(a.review/n/'run.log',prefix) for n in ('baseline','candidate'));assert c0==c1,(prefix,c0,c1)
  assert len(c0)>=5
 for arm in ('baseline','candidate'):
  images=list((a.review/arm/'frames').glob('*.png'));assert len(images)>=11
  for image in images:assert struct.unpack('>II',image.read_bytes()[16:24])==(1280,720)
else:assert s0['headless_cpu_scheduled_canopies']==5716
report={"exact_physics":True,"exact_default":True,"exact_alternate":True,"exact_source":True,"native":a.native,"source":s1,"foreground":f1,"default":{k:v for k,v in new['first'].items() if k!='trace'},"alternate":{k:v for k,v in new['alternate'].items() if k!='trace'}}
(a.review/'foreground-ab-report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
