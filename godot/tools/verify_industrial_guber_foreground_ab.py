#!/usr/bin/env python3
import argparse,json,pathlib,struct,re,math
def records(path,prefix):
 return [json.loads(l[len(prefix):]) for l in path.read_text().splitlines() if l.startswith(prefix+"{")]
def pose(txt):
 return [[float(v) for v in group.split(', ')] for group in re.findall(r'\(([^()]+)\)',txt)]
def delta(a,b):
 if a==b:return 0.,0.
 x,y=pose(a),pose(b);assert len(x)==len(y)==4
 metres=math.dist(x[3],y[3])
 # Conservative maximum camera-axis angle; use normalized dot.
 degrees=max(math.degrees(math.acos(max(-1.,min(1.,sum(u*v for u,v in zip(i,j))/(math.sqrt(sum(u*u for u in i))*math.sqrt(sum(v*v for v in j))))))) for i,j in zip(x[:3],y[:3]))
 return metres,degrees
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
 fixed0,fixed1=(records(a.review/n/'run.log','INDUSTRIAL GUBER FOREGROUND FRAME ') for n in ('baseline','candidate'))
 assert fixed0==fixed1 and len(fixed0)==5
 c0,c1=(records(a.review/n/'run.log','INDUSTRIAL GUBER FRAME ') for n in ('baseline','candidate'))
 assert len(c0)==len(c1)==6
 max_camera_m=max_camera_deg=0.
 for x,y in zip(c0,c1):
  assert {k:v for k,v in x.items() if k!='camera'}=={k:v for k,v in y.items() if k!='camera'}
  if x['diagnostic']:assert x['camera']==y['camera']
  else:
   metres,degrees=delta(x['camera'],y['camera']);max_camera_m=max(max_camera_m,metres);max_camera_deg=max(max_camera_deg,degrees)
 assert max_camera_m<=.08 and max_camera_deg<=.60,(max_camera_m,max_camera_deg)
 for arm in ('baseline','candidate'):
  images=list((a.review/arm/'frames').glob('*.png'));assert len(images)>=11
  for image in images:assert struct.unpack('>II',image.read_bytes()[16:24])==(1280,720)
else:assert s0['headless_cpu_scheduled_canopies']==5716
report={"exact_physics":True,"exact_default":True,"exact_alternate":True,"exact_source":True,"native":a.native,"source":s1,"foreground":f1,"default":{k:v for k,v in new['first'].items() if k!='trace'},"alternate":{k:v for k,v in new['alternate'].items() if k!='trace'}}
if a.native:report.update({"fixed_camera_exact":True,"natural_camera_max_m":max_camera_m,"natural_camera_max_deg":max_camera_deg})
(a.review/'foreground-ab-report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
