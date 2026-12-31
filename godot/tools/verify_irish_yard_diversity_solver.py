#!/usr/bin/env python3
"""Read only actual isolated source prop/tire witnesses; no live game claims."""
import json,math,pathlib,sys
RECIPES={"farm_lath":(.24,"wood"),"empty_pail":(.26,"plastic"),"orchard_apple":(.16,"fruit"),"loose_field_pebble":(.14,"stone"),"football":(.43,"rubber"),"enamel_cup":(.118,"metal"),"paper_cup":(.028,"paper"),"watering_can":(.31,"plastic")}
TIRES=("child_bike","adult_bike")
SPEEDS={"low":4.,"mid":7.65817308425903,"default":12.}
SOURCE={"football":"197004e8c00474b71d26884ceaa13270c40f46dc3cd82044b5b274fe5e3219cd","enamel_cup":"08ad451126aaf39bc0bba59491cb05042b1220b62e6ab38086a9db0f4f7d9a6b","paper_cup":"642b6211892964d3a1091386811fc34055e49ca0fab8a3d2808bb3724838605b","watering_can":"b48f87b1b321d6b18cd237b8680a4078da82bf6e03644dc100ae412061446a6e","loose_field_pebble":"9bf52d54498c4bd8fa7d2726f909cf31b09f8b5d0a8de81aad43b19bd36fd082"}
def need(ok,label):
    if not ok:raise ValueError(label)
def read(p,recipe,tire,speed):
    q=json.loads(p.read_text());rows=q["rows"];contacts=q["contacts"]
    need(q["isolated_not_gameplay"] and q["recipe"]==recipe and q["tire_id"]==tire and q["speed_label"]==speed and q["failures"]==0,"actual independent source/tire/speed receipt")
    mass,role=RECIPES[recipe]
    need(math.isclose(q["actual_mass_kg"],mass,abs_tol=1e-5) and q["material_role"]==role and math.isclose(q["initial_speed_mps"],SPEEDS[speed],abs_tol=1e-8),"actual source mass/material and authored speed")
    if recipe in SOURCE:need(q["source_hash"]==SOURCE[recipe],"exact licensed asset source")
    need(q["actual_actor_class"]=="res://scripts/tire_deformable_body.gd" and math.isclose(q["actual_deformation_radius"],q["actual_tire_radius"],abs_tol=1e-8) and all(v>0 for v in q["actual_tire_inertia"]),"actual source tire body, radius, inertia")
    need(len(rows)==1200 and all(r["step"]==i+1 for i,r in enumerate(rows)) and all(a["frame"]<b["frame"] for a,b in zip(rows,rows[1:])),"1200 genuine authoritative solver samples")
    need(all(math.isfinite(z) for r in rows for k in ("prop_pos","prop_v","prop_spin","actor_pos","actor_v","actor_spin") for z in r[k]),"actual finite scene")
    movement=max(math.dist(r["prop_pos"],q["actual_prop_start"]) for r in rows)
    need(math.isclose(movement,q["max_prop_movement_m"],abs_tol=1e-5),"independent actual maximum prop movement")
    first=q["actual_first_hit_step"];direct=0<first<=1200 and bool(contacts) and rows[-1]["actual_prop_contacts"]>0
    projection=0.;forward=0.;witness=False
    if direct:
        c=contacts[0];delta=[a-b for a,b in zip(c["body_after"],c["body_before"])];incoming=c["incoming"];norm=math.sqrt(sum(v*v for v in incoming))
        if norm>.001:projection=sum(x*y/norm for x,y in zip(delta,incoming))
        forward=max([0.]+[r["actor_pos"][0]-q["actual_actor_at_hit"][0] for r in rows if first<=r["step"]<=first+120])
        witness=c["direct"] and c["actor_id"]==q["actor_id"] and c["evidence_type"]=="solver_manifold" and c["impulse_ns"]>=.045 and c["signed_gap_m"]<=.0005 and c["shape"]>=0 and c["other_shape"]>=0 and projection>.01
    need(math.isclose(projection,q["actual_forward_prop_delta_mps"],abs_tol=1e-5) and math.isclose(forward,q["actual_tire_forward_first120_after_hit_m"],abs_tol=1e-5),"independent actual momentum and continued roll")
    qualified=direct and witness and q["actual_intact_displacement"] and q["actual_continued"]
    need(q["actual_direct_contact"]==direct and q["actual_direct_signed_witness"]==witness and q["actual_qualified"]==qualified,"actual source strict witness and qualification readback")
    if qualified:need(movement>.02 and forward>.5 and math.dist(rows[-1]["actor_pos"],q["actual_actor_start"])>.5,"actual intact displacement and continued roll threshold")
    return {"qualified":qualified,"first_step":first,"actual_impulse_ns":contacts[0]["impulse_ns"] if direct else None,"forward_prop_delta_mps":projection,"prop_movement_m":movement,"tire_forward_after_m":forward,"source_material":role}
def main():
    root=pathlib.Path(sys.argv[1]);reports={};errors=[]
    for recipe in RECIPES:
        for tire in TIRES:
            for speed in SPEEDS:
                key=f"{recipe}/{tire}/{speed}"
                try:reports[key]=read(root/key/"irish-yielding-prop-witness.json",recipe,tire,speed)
                except Exception as e:errors.append(key+": "+str(e))
    qualified=[]
    for recipe in RECIPES:
        if all(reports.get(f"{recipe}/{tire}/{speed}",{}).get("qualified") for tire in TIRES for speed in ("mid","default")):qualified.append(recipe)
    existing=("empty_pail","enamel_cup","watering_can")
    result={"actual_48_isolated_cases_valid":not errors and len(reports)==48,"already_qualified_controls_pass_stronger_matrix":all(r in qualified for r in existing),"new_source_candidates_for_later_natural_route_test":[r for r in qualified if r not in existing],"qualified_material_roles":sorted({RECIPES[r][1] for r in qualified}),"recipes":reports,"errors":errors,"live_world_activation_eligible":False}
    print(json.dumps(result,indent=2,allow_nan=False))
    return 0 if result["actual_48_isolated_cases_valid"] and result["already_qualified_controls_pass_stronger_matrix"] else 1
if __name__=="__main__":sys.exit(main())
