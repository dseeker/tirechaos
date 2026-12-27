#!/usr/bin/env python3
import argparse,json,pathlib,struct

def records(path,prefix):return [json.loads(l[len(prefix):]) for l in path.read_text().splitlines() if l.startswith(prefix)]
def main():
 p=argparse.ArgumentParser();p.add_argument('--review',type=pathlib.Path,required=True);p.add_argument('--native',action='store_true');a=p.parse_args()
 old,new=(records(a.review/n/'run.log','INDUSTRIAL GUBER RESULT ')[-1] for n in ('baseline','candidate'))
 assert not old['candidate'] and new['candidate'] and old['fails']==new['fails']==0
 for k in ('physics','first','alternate'):assert old[k]==new[k],f'actual tutorial {k} changed'
 assert old['physics']['targets']==89 and old['physics']['statics']==112
 assert old['first']['reason']=='physical_rest' and old['alternate']['reason']=='out_of_bounds'
 actual=records(a.review/'candidate'/'run.log','INDUSTRIAL GUBER ACTUAL SOURCE ')[-1]
 assert actual['actual_samples']==6 and actual['stats']['verified_source'] and actual['stats']['near_triangles']==322720 and actual['stats']['outer_triangles']==175900
 if a.native:
  assert actual['actual_native_readback_canopies']==5716 and actual['headless_cpu_scheduled_canopies']==0
  for n in ('baseline','candidate'):
   f=a.review/n/'frames';imgs=list(f.glob('*.png'));assert len(imgs)>=5,(n,imgs)
   for img in imgs:
    raw=img.read_bytes();assert struct.unpack('>II',raw[16:24])==(1280,720),img
  oldc,newc=(records(a.review/n/'run.log','INDUSTRIAL GUBER FRAME ') for n in ('baseline','candidate'))
  a0=next(r for r in oldc if r['diagnostic']);b0=next(r for r in newc if r['diagnostic']);assert a0==b0,(a0,b0)
 else:assert actual['headless_cpu_scheduled_canopies']==5716 and actual['actual_native_readback_canopies']==0
 report={'physics_signature_exact':True,'ordinary_default_full_trace_exact':True,'ordinary_alternate_full_trace_exact':True,'physical_signature':old['physics'],'default':{k:v for k,v in old['first'].items() if k!='trace'},'alternate':{k:v for k,v in old['alternate'].items() if k!='trace'},'source':actual,'native':a.native}
 print('INDUSTRIAL GUBER EXACT A/B',json.dumps(report,indent=2));(a.review/'ab-report.json').write_text(json.dumps(report,indent=2))
if __name__=='__main__':main()
