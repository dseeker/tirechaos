#!/usr/bin/env python3
"""Read actual tire manifold arrival and compare exact input multisets; never rewrite source or relax strict gates."""
import argparse,collections,json,pathlib
def read(p):
 a=[json.loads(x) for x in p.read_text().splitlines()]
 assert a[0]['event']=='session_start' and a[-1]['event']=='session_end' and a[-1]['actual_record_count']==len(a)-2
 r=a[1:-1]
 assert all(x['ordinal']==i+1 and x['event']=='actual_tire_deformation_callback' for i,x in enumerate(r))
 assert all(x['actual_solver_contact_count']>=len(x['raw_finite'])>=len(x['used']) for x in r)
 return r
def bag(rows):return collections.Counter(json.dumps(x,sort_keys=True,separators=(',',':'),allow_nan=False) for x in rows)
def diff(a,b):
 # Relative launch provided through each actual canonical trace (different absolute engine indexes permitted).
 def canonical(x):
  return {k:v for k,v in x.items() if k not in ('ordinal','process_frame','engine_tick')}
 def raw_no_index(x):
  return [{k:v for k,v in row.items() if k!='original_index'} for row in x['raw_finite']]
 pairs=[]; raw_order=0; raw_set=0; used_order=0; used_set=0
 for l,r in zip(a,b):
  if l['active_step']!=r['active_step']:raise ValueError('active solver index mismatch')
  rr=raw_no_index(l);ss=raw_no_index(r)
  ro=rr==ss;rs=bag(rr)==bag(ss);uo=l['used']==r['used'];us=bag(l['used'])==bag(r['used'])
  raw_order+=not ro;raw_set+=not rs;used_order+=not uo;used_set+=not us
  z=[k for k in canonical(l) if canonical(l)[k]!=canonical(r)[k]]
  track=[k for k in z if k.startswith('actual_deformation_')]
  if track or not rs or not us:
   pairs.append({'active_step':l['active_step'],'actual_engine_ticks':[l['engine_tick'],r['engine_tick']],'raw_order_exact':ro,'raw_multiset_exact':rs,'derived_order_exact':uo,'derived_multiset_exact':us,'changed_fields':z,'actual_outputs':{k:[l[k],r[k]] for k in track},'actual_derived_input':[l['used'],r['used']]})
 return {'count':[len(a),len(b)],'complete_callback_count_exact':len(a)==len(b),'actual_raw_arrival_different':raw_order,'actual_raw_multisets_different':raw_set,'actual_derived_arrival_different':used_order,'actual_derived_multisets_different':used_set,'actual_differing_rows':pairs,'raw_identity_strict':len(a)==len(b) and raw_order==0}
def main():
 p=argparse.ArgumentParser();p.add_argument('left',type=pathlib.Path);p.add_argument('right',type=pathlib.Path);p.add_argument('--output',type=pathlib.Path);a=p.parse_args()
 result=diff(read(a.left),read(a.right));txt=json.dumps(result,indent=2,allow_nan=False);print(txt)
 if a.output:a.output.write_text(txt+'\n')
 return int(not result['raw_identity_strict'])
if __name__=='__main__':raise SystemExit(main())
