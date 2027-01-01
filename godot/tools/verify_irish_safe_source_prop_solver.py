#!/usr/bin/env python3
"""Actual unscaled small orchard and felt-ball solver witness; no live placement."""
import argparse,json,pathlib
SPECS={
 'orchard_pear':{'sha':'cb19e46a27d9de7cf40a7fea9962c7f8186612d8388da640fb9ac6609acb6b9f','mass':.18,'size':(.0653547048568726,.0650127306580544,.127332478761673),'shape':'ConvexPolygonShape3D','vertices':798,'role':'fruit'},
 'tennis_ball':{'sha':'949a65374f00ec5b834b4fce47b299b387b4992c21c5478a4277ec4ff88110b7','mass':.058,'size':(.0664929747581482,.0664929747581482,.0664929747581482),'shape':'SphereShape3D','radius':.0332464873790741,'role':'rubber'}}
def need(ok,msg):
 if not ok:raise ValueError(msg)
def main():
 a=argparse.ArgumentParser();a.add_argument("root",type=pathlib.Path);a.add_argument("--output",type=pathlib.Path);a=a.parse_args()
 errors=[];strict=[];cases={};recipe_qualified={}
 for recipe,s in SPECS.items():
  recipe_cases={};first_shape=None
  for tire in ('child_bike','adult_bike'):
   for speed in ('mid','default'):
    key=f'{recipe}/{tire}/{speed}'
    try:
     path=a.root/recipe/tire/speed;q=json.loads((path/'irish-yielding-prop-witness.json').read_text())
     need(q['isolated_not_gameplay'] and q['recipe']==recipe and q['tire_id']==tire and q['speed_label']==speed and q['actual_safe_source'] and q['failures']==0 and len(q['rows'])==1200,'actual native isolated source receipt')
     need(q['actual_actor_class'].endswith('tire_deformable_body.gd') and q['actual_tire_mass_kg']>0 and q['actual_tire_inertia'][0]>0,'actual tire source')
     p=q['actual_physical'];need(q['source_hash']==s['sha'] and abs(q['actual_mass_kg']-s['mass'])<1e-5 and q['material_role']==s['role'] and p['shape']['class']==s['shape'],'actual exact original source GLB and metric authored body')
     need(all(abs(x-y)<=.003 for x,y in zip(q['actual_size'],s['size'])),'actual unscaled transformed vertex envelope')
     if recipe=='orchard_pear':need(len(p['shape']['points'])==s['vertices'],'exact original transformed convex source vertices')
     else:
      need(abs(p['shape']['radius']-s['radius'])<1e-5,'exact spherical metric source collision radius')
      inertia=(2/3)*p['mass']*p['shape']['radius']**2
      need(all(abs(x-inertia)<1e-8 for x in p['inertia']),'hollow sphere source inertia')
     if first_shape is None:first_shape=p
     else:need(first_shape==p,'actual exact physical recipe across every tire and launch speed')
     keys=('actual_qualified','actual_direct_contact','actual_direct_signed_witness','actual_intact_displacement','actual_continued','actual_forward_prop_delta_mps','max_prop_movement_m','actual_tire_forward_first120_after_hit_m','contacts')
     recipe_cases[f'{tire}/{speed}']={k:q[k] for k in keys}
     if not q['actual_qualified']:strict.append(key+': original exact signed physical evidence and continuation gate RED')
    except Exception as e:errors.append(key+': '+str(e))
  for variant in ('stock','negative'):
   try:need('IRISH_SAFE_SOURCE_RECIPE_BLOCK 2/2' in (a.root/recipe/f'source-block-{variant}.log').read_text(),'ordinary/explicit OFF cannot instantiate')
   except Exception as e:errors.append(recipe+'/'+variant+': '+str(e))
  cases[recipe]=recipe_cases
  recipe_qualified[recipe]=len(recipe_cases)==4 and all(x['actual_qualified'] for x in recipe_cases.values())
 result={'actual_receipts_valid':not errors and all(len(x)==4 for x in cases.values()),'actual_recipes_all_qualified':not errors and not strict and all(recipe_qualified.values()),'actual_recipe_qualification':recipe_qualified,'cases':cases,'errors':errors,'strict_errors':strict,'live_placement_authorized':False}
 s=json.dumps(result,indent=2,allow_nan=False);print(s)
 if a.output:a.output.write_text(s+'\n')
 return int(bool(errors or strict))
if __name__=='__main__':raise SystemExit(main())
