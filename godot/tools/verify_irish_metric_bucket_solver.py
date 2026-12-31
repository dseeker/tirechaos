#!/usr/bin/env python3
"""Actual unscaled metric steel bucket source; no live placement permission."""
import argparse,json,pathlib
def main():
 a=argparse.ArgumentParser();a.add_argument("root",type=pathlib.Path);a.add_argument("--output",type=pathlib.Path);a=a.parse_args()
 errors=[];strict=[];cases={}
 first_shape=None
 def require(x,m):
  if not x:raise ValueError(m)
 for tire in ('child_bike','adult_bike'):
  for speed in ('mid','default'):
   key=f'{tire}/{speed}'
   try:
    root=a.root/tire/speed;q=json.loads((root/'irish-yielding-prop-witness.json').read_text())
    require(q['isolated_not_gameplay'] and q['recipe']=='galvanized_bucket' and q['tire_id']==tire and q['speed_label']==speed and q['actual_bucket'] and not q['actual_art'] and q['failures']==0 and len(q['rows'])==1200,'actual native isolated source receipt')
    require(q['actual_actor_class'].endswith('tire_deformable_body.gd') and q['actual_tire_mass_kg']>0 and q['actual_tire_inertia'][0]>0,'actual tire source')
    p=q['actual_physical'];require(q['source_hash']=='e2309672a42604e1b45bd4c9827ec58738dad4bbd706821d60032531f246343a' and abs(q['actual_mass_kg']-.95)<1e-5 and q['material_role']=='metal' and p['shape']['class']=='ConvexPolygonShape3D','actual exact original source GLB and metric authored body')
    require(len(p['shape']['points'])==3285 and all(abs(x-y)<=.003 for x,y in zip(q['actual_size'],(.343196600675583,.332560628652573,.298402369022369))),'exact actual 3285 original transformed vertices (not angle-inflated AABB)')
    if first_shape is None:first_shape=p
    else:require(first_shape==p,'actual exact bucket physical recipe across every tire and launch speed')
    keys=('actual_qualified','actual_direct_contact','actual_direct_signed_witness','actual_intact_displacement','actual_continued','actual_forward_prop_delta_mps','max_prop_movement_m','actual_tire_forward_first120_after_hit_m','contacts')
    cases[key]={k:q[k] for k in keys}
    if not q['actual_qualified']:strict.append(key+': original exact signed physical evidence and continuation gate RED')
   except Exception as e:errors.append(key+': '+str(e))
 for variant in ('stock','negative'):
  try:require('IRISH_AUTHENTIC_RECIPE_BLOCK 2/2' in (a.root/f'bucket-block-{variant}.log').read_text(),'ordinary/explicit OFF cannot instantiate')
  except Exception as e:errors.append(variant+': '+str(e))
 result={'actual_receipts_valid':not errors and len(cases)==4,'actual_bucket_solver_qualified':not errors and not strict and len(cases)==4,'cases':cases,'errors':errors,'strict_errors':strict,'live_placement_authorized':False}
 s=json.dumps(result,indent=2,allow_nan=False);print(s)
 if a.output:a.output.write_text(s+'\n')
 return int(bool(errors or strict))
if __name__=='__main__':raise SystemExit(main())
