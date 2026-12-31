#!/usr/bin/env python3
"""Independent real isolated art/physics parity; no career placement authorization."""
import argparse,json,pathlib
def read(p):return json.loads(p.read_text())
def norm(q):
 rows=[{k:v for k,v in x.items() if k!='frame'} for x in q['rows']]
 start=q['rows'][0]['frame']
 contacts=[{**{k:v for k,v in x.items() if k not in ('actor_id','frame')},'relative_frame':x['frame']-start,'actual_source_actor':x['actor_id']==q['actor_id']} for x in q['contacts']]
 keys=('actual_physical','actual_mass_kg','actual_size','actual_tire_mass_kg','actual_tire_radius','actual_tire_width','actual_tire_inertia','initial_speed_mps','actual_prop_start','actual_actor_start','actual_first_hit_step','actual_actor_at_hit','actual_direct_contact','actual_direct_signed_witness','actual_intact_displacement','actual_continued','actual_qualified','actual_forward_prop_delta_mps','max_prop_movement_m','actual_tire_forward_first120_after_hit_m')
 return {**{k:q[k] for k in keys},'rows':rows,'contacts':contacts}
def main():
 a=argparse.ArgumentParser();a.add_argument('root',type=pathlib.Path);a.add_argument('--output',type=pathlib.Path);a=a.parse_args()
 errors=[];strict=[];parity={};bucket={}
 def require(ok,message):
  if not ok:raise ValueError(message)
 def actual(arm,recipe,tire,speed):
  p=a.root/arm/recipe/tire/speed/'irish-yielding-prop-witness.json';q=read(p)
  require(q['isolated_not_gameplay'] and q['failures']==0 and q['recipe']==recipe and q['tire_id']==tire and q['speed_label']==speed and len(q['rows'])==1200 and q['actual_actor_class'].endswith('tire_deformable_body.gd'),'actual complete isolated native receipt')
  require(q['actual_art']==(arm=='positive') and q['actual_bucket']==(arm=='bucket'),'exact arm flags')
  return q
 for recipe in ('orchard_apple','empty_pail'):
  for tire in ('child_bike','adult_bike'):
   for speed in ('mid','default'):
    key=f'{recipe}/{tire}/{speed}'
    try:
     st,po,ne=[actual(arm,recipe,tire,speed) for arm in ('stock','positive','negative')]
     require(st['actual_physical']==po['actual_physical']==ne['actual_physical'],'actual exact collision/mass/material/inertia')
     require(st['source_hash']==ne['source_hash'] and st['actual_visuals']==ne['actual_visuals'],'actual stock/explicit negative legacy visual exact')
     if recipe=='orchard_apple':
      require(po['source_hash']=='aba46e316a41a03c82918aae83eea2b537be95d137c81623e0cd22f862530a97','actual exact licensed unit-scale apple source')
     else:
      require(po['actual_visuals']!=st['actual_visuals'],'actual muted original pail art')
     canonical=[norm(x) for x in (st,po,ne)]
     same=all(x==canonical[0] for x in canonical[1:])
     parity[key]={'actual_exact_physical_recipe':True,'actual_all_steps_original_contacts_exact':same,'actual_qualified_original':st['actual_qualified'],'actual_qualified_positive':po['actual_qualified']}
     if not same:strict.append(key+': original exact motion/contact order differs')
    except Exception as e:errors.append(key+': '+str(e))
 for tire in ('child_bike','adult_bike'):
  for speed in ('mid','default'):
   key=f'{tire}/{speed}'
   try:
    q=actual('bucket','galvanized_bucket',tire,speed)
    require(q['source_hash']=='e2309672a42604e1b45bd4c9827ec58738dad4bbd706821d60032531f246343a' and abs(q['actual_mass_kg']-.95)<1e-5 and q['material_role']=='metal' and q['actual_physical']['shape']['class']=='ConvexPolygonShape3D','real exact full metric source mesh and authored .95kg shape')
    require(all(abs(x-y)<=.003 for x,y in zip(q['actual_size'],(.343196600675583,.337296009063721,.298402369022369))),'actual unscaled source side-resting size')
    bucket[key]={k:q[k] for k in ('actual_qualified','actual_direct_contact','actual_direct_signed_witness','actual_intact_displacement','actual_continued','actual_forward_prop_delta_mps','max_prop_movement_m','actual_tire_forward_first120_after_hit_m','contacts')}
    if not q['actual_qualified']:strict.append(key+': real bucket source direct physical qualification RED')
   except Exception as e:errors.append(key+': '+str(e))
 out={'actual_receipts_valid':not errors and len(parity)==8 and len(bucket)==4,'actual_cosmetic_strict_exact':len(parity)==8 and all(x['actual_all_steps_original_contacts_exact'] for x in parity.values()),'actual_bucket_qualified':len(bucket)==4 and all(x['actual_qualified'] for x in bucket.values()),'parity':parity,'bucket':bucket,'errors':errors,'strict_errors':strict,'live_placement_authorized':False}
 s=json.dumps(out,indent=2,allow_nan=False);print(s)
 if a.output:a.output.write_text(s+'\n')
 return int(bool(errors or strict))
if __name__=='__main__':raise SystemExit(main())
