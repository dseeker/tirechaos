#!/usr/bin/env python3
"""Independent actual source wildlife geometry/gait witness; no gameplay score claims."""
from __future__ import annotations
import argparse,json,pathlib,sys
def need(ok,msg):
    if not ok:raise ValueError(msg)
def decode(s):
    def unique(ps):
        d={}
        for k,v in ps:
            if k in d:raise ValueError("duplicate key "+k)
            d[k]=v
        return d
    return json.loads(s,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path);a=p.parse_args()
    reports={};errors=[]
    for arm in ("stock","positive","negative"):
        try:
            root=a.root/arm
            need((root/"exit").read_text().strip()=="0","actual READY driver exit")
            rows=[decode(l.split("IRISH_WILDLIFE_POCKETS_READY ",1)[1]) for l in (root/"run.log").read_text(errors="replace").splitlines() if l.startswith("IRISH_WILDLIFE_POCKETS_READY ")]
            need(len(rows)==1,"one actual READY witness")
            q=rows[0];need(q["arm"]==arm and q["expected"] is (arm=="positive") and q["failures"]==0 and q["actual_elapsed_solver_ticks"]>=1920,"actual independent flag and complete real gait cycle")
            tr=[decode(l) for l in (root/"trace.jsonl").read_text().splitlines() if l.strip()]
            need(tr[0]["event"]=="session_start" and tr[-1]["event"]=="session_end" and all(x["seq"]==i+1 for i,x in enumerate(tr)),"complete actual session trace")
            need(not any(x["event"] in ("launch","career_hit","wildlife_momentum","wildlife_downed") for x in tr),"READY never launches/scores/impacts")
            source=[x["data"] for x in tr if x["event"]=="irish_wildlife_pockets"]
            stage=[x["data"] for x in tr if x["event"]=="stage_loaded"]
            need(len(stage)==1,"actual original stage count receipt")
            original_before=q["original_before"];original_after=q["original_after"]
            need(len(original_before)==len(original_after) and len({x["id"] for x in original_before})==len(original_before) and [x["id"] for x in original_before]==[x["id"] for x in original_after],"actual original stable IDs")
            need(stage[0]["targets"]==len(original_before)+q["added"],"actual target additive stage count")
            need(stage[0]["grazers"]==sum(x["kind"]>=3 for x in original_before)+q["added"],"actual wildlife additive stage count")
            if arm=="positive":
                need(len(source)==1 and source[0]["active"] and not source[0]["missing_actual_shape_geometry"] and source[0]["actual_physical_shapes"]>0,"actual complete physical collider planning receipt")
                sr=source[0]
                need(sr["original_count"]==len(original_before) and sr["original_wildlife_count"]==sum(x["kind"]>=3 for x in original_before) and sr["added"]==q["added"] and sr["actual_final_count"]==stage[0]["targets"] and sr["actual_final_wildlife_count"]==stage[0]["grazers"],"actual exact additive count")
                need(18<=q["added"]<=32 and set(map(int,q["species"]))==set(range(3,9)) and len(q["pockets"])>=8 and set(q["bands"])=={"near","middle","far"} and set(q["sides"])=={"north","south"},"actual broad natural species diversity and both flanks")
                sites={x["id"]:x for x in sr["sites"]};actors=q["actual_actors"]
                need(set(sites)==set(actors) and len(sites)==q["added"],"actual source site and real actor identity")
                for id,actor in actors.items():
                    source_actor=sites[id];proof=source_actor["full_gait"];kind=actor["kind"]
                    need(proof["ok"] and proof["samples"]==49 and proof["grass_samples"]/proof["samples"]>=.58 and proof["min_normal_y"]>=(.91 if kind in (3,5,6,7) else .88) and proof["max_height_error_m"]<=(.14 if kind in (3,5,6,7) else .09) and proof["min_water_distance"]>=1.32,"actual source full gait disk dry support "+id)
                    need(actor["source"]==source_actor["rig"] and abs(actor["physical_mass_kg"]-source_actor["actual_mass_kg"])<.001 and source_actor["actual_collision_layer"]==2 and source_actor["actual_collision_mask"]==12,"actual licensed physical rig/source identity "+id)
                    need(actor["actual_samples"]==160 and actor["actual_pose_count"]>1 and len(actor["clips"])>=2 and .10<actor["max_motion_m"]<actor["max_source_footprint_m"] and actor["actual_shape_overlap_count"]==actor["wet_samples"]==0 and actor["min_water_distance"]>=1.32 and actor["min_ground_normal_y"]>=.85,"actual genuine dry gait and physical shape query clearance "+id)
            else:need(not source and q["added"]==0 and not q["actual_actors"],"stock/explicit negative original-only fallback")
            reports[arm]={"summary":q,"source":source}
        except Exception as e:errors.append(arm+": "+str(e))
    original_equal=False
    try:
        # Exact previous identities, shapes, original initial and actual
        # 16-second final transforms must not be changed by append-only art.
        original_equal=all(reports["stock"]["summary"][k]==reports["negative"]["summary"][k]==reports["positive"]["summary"][k] for k in ("original_before","original_after"))
        need(original_equal,"original physical target or animal identity/geometry/gait changed")
    except Exception as e:errors.append("original parity: "+str(e))
    out={"actual_ready_geometry_and_gait_valid":not errors and len(reports)==3 and original_equal,"original_physical_ids_shapes_and_gait_exact":original_equal,"actual_added_species":reports.get("positive",{}).get("summary",{}).get("species",[]),"actual_added":reports.get("positive",{}).get("summary",{}).get("added",0),"errors":errors,"reports":reports,"actual_gameplay_contact_qualification":False,"public_release_eligible":False}
    s=json.dumps(out,indent=2,allow_nan=False);print(s)
    if a.output:a.output.write_text(s+"\n")
    return 0 if out["actual_ready_geometry_and_gait_valid"] else 1
if __name__=="__main__":sys.exit(main())
