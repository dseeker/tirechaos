#!/usr/bin/env python3
"""Actual opening seam/body/first-contact forensic comparison. No source mutation."""
from __future__ import annotations
import argparse,json,math,pathlib,sys
def need(ok,msg):
    if not ok:raise ValueError(msg)
def finite(*x):return all(isinstance(v,(int,float)) and math.isfinite(v) for v in x)
def near(a,b,t=.0002):return finite(a,b) and abs(a-b)<=t
def horiz(v):return math.hypot(v[0],v[2])
def read(root,arm):
    p=root/arm
    need((p/"exit").read_text().strip()=="0","actual driver rc")
    log=(p/"run.log").read_text(errors="replace")
    need(not any(x in log for x in ("SCRIPT ERROR:","Parse Error:","Invalid access to property","Invalid call.")),"actual runtime script error")
    raw=[json.loads(line.split("IRISH_STARTER_FORENSIC ",1)[1]) for line in log.splitlines() if line.startswith("IRISH_STARTER_FORENSIC ")]
    need(len(raw)==1,"one actual forensic receipt");d=raw[0]
    rolling=arm in ("rolling","both");flat=arm in ("flat","both")
    need(d["arm"]==arm and d["actual_rolling"] is rolling and d["actual_flat"] is flat and d["failures"]==0,"actual startup policy and geometry checks")
    t=[json.loads(l) for l in (p/"trace.jsonl").read_text().splitlines() if l.strip()]
    need(t and t[0]["event"]=="session_start" and t[-1]["event"]=="session_end" and all(x["seq"]==i+1 for i,x in enumerate(t)),"actual full trace boundaries")
    launch=[x for x in t if x["event"]=="launch"]
    need(len(launch)==1 and launch[0]["data"]["stage"]==0 and launch[0]["data"]["career_mode"]==0 and launch[0]["data"]["career_tire_id"]=="child_bike" and near(launch[0]["data"]["speed"],12) and near(launch[0]["data"]["aim"],0),"one actual ordinary starter launch")
    first=[x for x in t if x["event"]=="career_light_carton_impact" and x["data"]["direct"] and x["data"]["evidence_type"]=="solver_manifold"]
    need(first,"actual first direct manifold carton within observation")
    e=first[0];f=e["data"];need(f["target"]=="B0-STARTER-02" and f["source_actor"]=="RollingTire","unchanged actual first scored target")
    matches=[x for x in t if x["event"]=="career_hit" and x["data"]["target"]==f["target"] and x["physics_tick"]==e["physics_tick"]]
    need(len(matches)==1 and matches[0]["data"]["evidence_type"]=="solver_manifold" and f["target"] in d["ledger"],"actual same-tick genuine scored manifold")
    need(f["impact_impulse_ns"]>=.055 and f["relative_energy_j"]>=.055 and f["relative_speed_mps"]>=1.2,"original physical seam evidence")
    expected_mass=.08 if flat else .18
    need(near(f["body_mass_kg"],expected_mass) and near(f["fragment_mass_kg"],expected_mass) and f["fragment_momentum_error_ns"]<.00002 and abs(f["fragment_release_energy_j"]-f["body_post_energy_j"])<.00002,"actual shape mass, fragment momentum and energy conservation")
    if flat:need(f["carton_physical_recipe"]=="starter_flat_pack" and all(near(x,y) for x,y in zip(f["carton_dimensions_m"],(.44,.07,.68))),"actual flat impact uses lower physical shape")
    else:need("carton_physical_recipe" not in f,"stock source trace unchanged")
    samples=d["actual_samples"];need(len(samples)==145 and [x["step"] for x in samples]==list(range(145)),"actual per-solver-tick natural first 1.2s")
    d["first"]={"elapsed_s":(e["physics_tick"]-launch[0]["physics_tick"])/120,"target":f["target"],"incoming":f["tire_before"],"post":f["tire_after"],"horizontal_retention":horiz(f["tire_after"])/horiz(f["tire_before"]),"upward_ratio":max(0,f["tire_after"][1])/horiz(f["tire_before"]),"impulse_ns":f["impact_impulse_ns"],"body_mass_kg":f["body_mass_kg"],"fragment_mass_kg":f["fragment_mass_kg"],"fragment_momentum_error_ns":f["fragment_momentum_error_ns"],"energy_difference_j":f["fragment_release_energy_j"]-f["body_post_energy_j"]}
    d["direct_state_available_samples"]=sum(x["direct_state_available"] for x in samples)
    d["actual_first_ground_contacts"]=[{"step":x["step"],"p":x["p"],"v":x["v"],"contacts":[c for c in x["contacts"] if c["role"]=="terrain"]} for x in samples if any(c["role"]=="terrain" for c in x["contacts"])][:6]
    return d
def position_window(rows):return {x["id"]:x for x in rows if x["target_transform"][3][0]<=32.}
def compare(a,b):
    # Shape resources are compared in actual scene child order; whole-face
    # hashes may differ due geometry elsewhere in a tile even when opening
    # faces and nearby target transforms are exact.
    ar=a["tiles"]["rows"];br=b["tiles"]["rows"]
    local_eq=a["tiles"]["all_opening_ordered_world_face_sha256"]==b["tiles"]["all_opening_ordered_world_face_sha256"] and a["tiles"]["all_opening_faces"]==b["tiles"]["all_opening_faces"]
    per=[]
    for x,y in zip(ar,br):
        per.append({"same_scene_index":x["shape_scene_index"]==y["shape_scene_index"],"same_transform":x["transform"]==y["transform"],"a_faces":x["faces"],"b_faces":y["faces"],"whole_shape_equal":x["whole_shape_local_face_sha256"]==y["whole_shape_local_face_sha256"],"opening_subset_equal":x["opening_ordered_world_face_sha256"]==y["opening_ordered_world_face_sha256"],"opening_faces":x["opening_face_count"],"world_bounds_a":x["world_bounds"],"world_bounds_b":y["world_bounds"]})
    x,y=position_window(a["targets"]),position_window(b["targets"])
    only=sorted(set(x)^set(y));common=sorted(set(x)&set(y))
    changed=[k for k in common if x[k]["target_transform"]!=y[k]["target_transform"]]
    changed_bodies=[k for k in common if {i:v for i,v in x[k].items() if i!="target_scene_order"}!={i:v for i,v in y[k].items() if i!="target_scene_order"}]
    changed_order=[k for k in common if x[k]["target_scene_order"]!=y[k]["target_scene_order"]]
    ray_differences=[{"a":u,"b":v} for u,v in zip(a["fixed_rays"],b["fixed_rays"]) if u!=v]
    motion_diff=None
    for p,q in zip(a["actual_samples"],b["actual_samples"]):
        if any(p[k]!=q[k] for k in ("p","v","w","actual_terrain_support")):
            motion_diff={"step":p["step"],"a":p,"b":q};break
    return {"opening_ordered_physical_face_parity":local_eq,"shape_count_a":len(ar),"shape_count_b":len(br),"per_actual_shape":per,
        "early_target_count_a":len(x),"early_target_count_b":len(y),"early_target_id_difference":only,"early_target_transform_difference":changed,"early_actual_body_difference":changed_bodies,"early_target_scene_order_difference":changed_order,
        "fixed_ray_differences":ray_differences,"first_actual_motion_divergence":motion_diff,"a_first_ground_contacts":a["actual_first_ground_contacts"],"b_first_ground_contacts":b["actual_first_ground_contacts"],"a_first_hit":a["first"],"b_first_hit":b["first"]}
def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);p.add_argument("--arms",nargs="+",choices=("stock","rolling","flat","both","negative"),default=["stock","rolling","flat","both","negative"]);p.add_argument("--output",type=pathlib.Path);p.add_argument("--require-improvement",action="store_true");a=p.parse_args()
    rows={};errors=[];comp={}
    for arm in a.arms:
        try:rows[arm]=read(a.root,arm)
        except Exception as e:errors.append(f"{arm}: {e}")
    for x,y,label in [("stock","rolling","rolling_only"),("stock","flat","flat_only"),("rolling","both","flat_when_rolling"),("flat","both","rolling_when_flat"),("stock","negative","explicit_negative")]:
        if x in rows and y in rows:comp[label]=compare(rows[x],rows[y])
    if "explicit_negative" in comp:
        n=comp["explicit_negative"];need_negative=n["opening_ordered_physical_face_parity"] and not n["early_target_id_difference"] and not n["early_actual_body_difference"] and n["first_actual_motion_divergence"] is None
        if not need_negative:errors.append("explicit stock/negative actual physical parity differs")
    improvement={}
    for label in ("flat_only","flat_when_rolling"):
        if label not in comp:continue
        c=comp[label];base,after=c["a_first_hit"],c["b_first_hit"]
        improvement[label]={"horizontal_retention_before":base["horizontal_retention"],"horizontal_retention_after":after["horizontal_retention"],"upward_ratio_before":base["upward_ratio"],"upward_ratio_after":after["upward_ratio"],
            "measured_lower_vertical_rebound":after["upward_ratio"]<base["upward_ratio"],"measured_better_horizontal_retention":after["horizontal_retention"]>base["horizontal_retention"],"acceptable_absolute_first_contact":after["horizontal_retention"]>=.60 and after["upward_ratio"]<=.40}
    # This gate pertains only to the initial contact, not a long route. It
    # does not force the flat variant to beat an already-good stock contact;
    # rolling comparison must genuinely improve and meet absolute bounds.
    q=improvement.get("flat_when_rolling",{})
    improved=bool(q and q["measured_lower_vertical_rebound"] and q["measured_better_horizontal_retention"] and q["acceptable_absolute_first_contact"])
    result={"actual_forensic_mechanics_valid":not errors and len(rows)==len(a.arms),"actual_rolling_flat_first_contact_improvement":improved,"absolute_initial_contact_improvement":improvement,
        "comparison":comp,"per_arm":{"%s"%k:{"first":v["first"],"direct_state_available_samples":v["direct_state_available_samples"],"target_count":len(v["targets"]),"checks":v["checks"]} for k,v in rows.items()},"errors":errors,
        "scope":"Actual read-only opening triangles, bodies, fixed rays, and one real 1.2-second launch. Whole compound shape order/BVH is not directly observable; do not claim cause from a correlation. Long-route qualification separate."}
    body=json.dumps(result,indent=2,allow_nan=False);print(body)
    if a.output:a.output.write_text(body+"\n")
    return 0 if result["actual_forensic_mechanics_valid"] and (not a.require_improvement or improved) else 1
if __name__=="__main__":sys.exit(main())
