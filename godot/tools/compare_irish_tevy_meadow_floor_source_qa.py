#!/usr/bin/env python3
"""Independent actual startup/classifier/material source comparator, no render claim."""
import argparse,json,math
from pathlib import Path
PREFIX='ACTUAL CLASSIFIER MATERIAL SOURCE ONLY '
ARMS=('stock','positive','negative')
TEVY='res://assets/tevy_meadow_ground_v1/'
def metric(v,w):return len(v)==len(w) and all(math.isclose(x,y,rel_tol=0,abs_tol=1e-6) for x,y in zip(v,w))
def main():
 p=argparse.ArgumentParser();p.add_argument('--root',required=True,type=Path);p.add_argument('--out',required=True,type=Path);a=p.parse_args();rows={};fail=[];n=0
 def check(ok,msg):
  nonlocal n;n+=1
  if not ok:fail.append(msg)
 for arm in ARMS:
  path=a.root/(arm+'.log');lines=[s[len(PREFIX):] for s in path.read_text().splitlines() if s.startswith(PREFIX)]
  if len(lines)!=1:raise SystemExit(f'{arm}: exact actual source witness absent')
  d=json.loads(lines[0]);rows[arm]=d;check(d['scope']=='no game/physics/render/Web execution' and d['fails']==0 and d['requested']==(arm=='positive'),arm+' actual fixture scope/request/failure state')
  check([s['stage'] for s in d['stages']]==[0,1],arm+' actual Irish and Highland source stages')
 base=rows['stock'];neg=rows['negative'];pos=rows['positive']
 check(base==neg,'stock and explicit negative complete actual source witness exact')
 for b,q in zip(base['stages'],pos['stages']):
  for k in ('stage','weight_sha256','size','sample_points'):check(b[k]==q[k],f'stage{b["stage"]} exact complete classifier and actual sample physical source {k}')
  for view in ('native_material_source_only','compat_material_source_only'):
   x,y=b[view],q[view];stage=b['stage'];check(x['shader']==y['shader'],f'stage{stage} {view} original shader path')
   if stage!=0:check(x==y,'Highland exact material witness unaffected '+view);continue
   check(metric(x['metric'],[1.35,2.0,2.0,1.0]) and metric(y['metric'],[2.0,2.0,2.0,1.0]),view+' only class-zero 2 m metric (float32 serialization tolerance)')
   check(not x['typed_native_orm'] and y['typed_native_orm']==view.startswith('native'),view+' native typed full ORM only')
   changed={'color_0':TEVY+'color_srgb.png'}
   if view.startswith('native'):changed.update(normal_0=TEVY+'normal_gl.png',orm_0=TEVY+'orm.png')
   for k,v in x['source_types'].items():
    if k in changed:check(y['source_types'][k]=={'path':changed[k],'size':[1024,1024]},view+' actual selected '+k)
    else:check(v==y['source_types'][k],view+' exact unchanged '+k)
   check(set(x['source_types'])==set(y['source_types']),view+' no unrelated map binding')
 result={'scope':'actual startup and real classifier/material assembly only; no actual native framebuffer, Web, game solver or art claim','checks':n,'fails':fail,'passed':not fail};a.out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2));return int(bool(fail))
if __name__=='__main__':raise SystemExit(main())
