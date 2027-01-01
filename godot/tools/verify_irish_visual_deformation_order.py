#!/usr/bin/env python3
"""Actual visual order stability separate from original solver raw identity."""
import argparse,json,pathlib
from verify_irish_carton_solver_queue import parse,same_authoritative,normalized_trace
from verify_tire_deformation_input_forensic import read,diff
def need(ok,msg):
 if not ok:raise ValueError(msg)
def main():
 a=argparse.ArgumentParser();a.add_argument("root",type=pathlib.Path);a.add_argument("--output",type=pathlib.Path);a=a.parse_args()
 cases={};errors=[];strict=[];pairs={}
 for arm,twin,fps in [('positive','a',30),('positive','b',30),('positive','a',120),('positive','b',120),('stock','a',120),('negative','a',120)]:
  key=(arm,twin,fps)
  try:
   base=a.root/arm
   q=parse(base,'positive',twin,fps,-25);receipt=q['q']['actual_visual_deformation_order']
   need(receipt=={'actual_arm':arm,'actual_runtime':arm=='positive','actual_cli':None if arm=='stock' else arm=='positive'},'actual exact runtime visual owner and explicit flag')
   p=base/'positive'/twin/'positive'/f'fps{fps}'/'auto'/'h-25'/'irish-tire-deformation-raw.jsonl'
   cases[key]=(q,read(p))
  except Exception as e:errors.append(str(key)+': '+str(e))
 positive=[(('positive','a',f),('positive','b',f)) for f in (30,120)]+[(('positive',t,30),('positive',t,120)) for t in ('a','b')]
 fallback=[(('stock','a',120),('negative','a',120))]
 crossing=[(('positive','a',120),('stock','a',120)),(('positive','a',120),('negative','a',120))]
 for left,right in positive+fallback+crossing:
  key=str((left,right))
  try:
   x,xraw=cases[left];y,yraw=cases[right]
   need(same_authoritative(x,y),'actual physical trajectory, camera owner, score, selected direct source changed')
   d=diff(xraw,yraw)
   need(d['complete_callback_count_exact'] and d['actual_raw_multisets_different']==0 and d['actual_derived_multisets_different']==0,'actual original finite source and valid derived input multisets differ')
   fullcanonical=normalized_trace(x['trace'])==normalized_trace(y['trace'])
   actual_visual=[z for z in d['actual_differing_rows'] if z['actual_outputs']]
   if (left,right) in positive:need(fullcanonical and not actual_visual,'actual stable visual contact output and full canonical game trace not exact')
   originalraw=x['raw']==y['raw'];frag=x['frag']==y['frag']
   if not fullcanonical or not originalraw or not frag or not d['raw_identity_strict']:strict.append(key)
   pairs[key]={'actual_authoritative_exact':True,'actual_source_input_multisets_exact':True,'actual_complete_canonical_exact':fullcanonical,'actual_visual_outputs_exact':not actual_visual,'actual_original_carton_raw_exact':originalraw,'actual_original_fragment_raw_exact':frag,'actual_raw_deformation_order_exact':d['raw_identity_strict'],'actual_raw_order_diagnostic':d}
  except Exception as e:errors.append(key+': '+str(e))
 out={'actual_visual_canonical_sort_qualified':not errors and len(cases)==6 and len(pairs)==7,'actual_original_strict_raw_canonical_exact':not errors and not strict,'actual_pairs':pairs,'errors':errors,'strict_errors':strict,'public_release_eligible':False}
 s=json.dumps(out,indent=2,allow_nan=False);print(s)
 if a.output:a.output.write_text(s+'\n')
 return int(not out['actual_original_strict_raw_canonical_exact'])
if __name__=='__main__':raise SystemExit(main())
