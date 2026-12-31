#!/usr/bin/env python3
"""Independent actual skill-ramp geometry and low-tire natural route diagnostic."""
from __future__ import annotations
import argparse,json,pathlib,subprocess,sys
def need(ok,msg):
    if not ok:raise ValueError(msg)
def read_one(path,prefix):
    hits=[json.loads(l.split(prefix,1)[1]) for l in path.read_text(errors="replace").splitlines() if l.startswith(prefix)]
    need(len(hits)==1,"one actual driver receipt")
    return hits[0]
def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path);p.add_argument("--require-improvement",action="store_true");a=p.parse_args()
    errors=[];geo={};routes={};raw={}
    for arm in ("stock","positive","negative"):
        try:
            b=a.root/arm;expected=arm=="positive"
            need((b/"geometry"/"exit").read_text().strip()=="0","actual READY geometry exit")
            g=read_one(b/"geometry"/"run.log","IRISH_RAMP_SHOULDER_READY ")
            need(g["arm"]==arm and g["expected"] is expected and g["failures"]==0 and len(g["rings"])==8,"actual identity and original ring count")
            if expected:
                r=g["receipt"];need(r["actual_triangles"]>0 and r["physical_face_sha256"]==r["visual_face_sha256"] and r["actual_min_top_normal_y"]>=.78 and r["actual_lip_gap_m"]<=.02 and r["actual_ray_attempts"]>=6 and r["actual_ray_attempts"]==r["actual_ray_matches"] and r["body_shape_count"]==2,"actual matched visual/collision seated shoulder and real surface rays")
                fp=r["actual_footprint"];need(fp["actual_target_shapes_examined"]>0 and fp["actual_animal_shapes_examined"]>0 and not fp["missing_actual_shape_geometry"] and not fp["possible_vertical_target_overlap"] and not fp["actual_ring_plane_disc_overlap"],"actual conservative physical shoulder footprint clear of target/animal solid AABBs and ring discs")
            else:need(not g["receipt"],"stock negative original central-only ramp")
            geo[arm]=g
            verifier=pathlib.Path(__file__).with_name("verify_irish_extended_natural_run.py")
            completed=subprocess.run([sys.executable,str(verifier),str(b/"routes"),"--arms","positive","--powers","default"],capture_output=True,text=True)
            result=json.loads(completed.stdout)
            need(completed.returncode==0 and result["actual_mechanics_valid"] and not result["errors"] and len(result["routes"])==3,"actual complete low-tire longer route mechanics")
            for h in (-25,0,25):
                d=b/"routes"/"positive"/"default"/f"h{h}"
                receipt=read_one(d/"run.log","IRISH_EXTENDED_ROUTE ")
                need(receipt["ramp_arm"]==arm and receipt["actual_shoulder"] is expected and receipt["chosen_power_mps"]==12,"actual real ramp arm and untouched low tire")
                raw[(arm,h)]=receipt
                trace=[json.loads(l) for l in (d/"trace.jsonl").read_text().splitlines() if l.strip()]
                begin=next(r["physics_tick"] for r in trace if r["event"]=="launch")
                out=next(r for r in result["routes"] if r["heading"]==h)
                out["actual_skill_ramp_contacts"]=[{"time_s":(r["physics_tick"]-begin)/120,**r["data"]} for r in trace if r["event"]=="contact" and r["data"].get("body")=="SkillJumpRamp"]
                out["actual_ramp_awards"]=[r["data"] for r in trace if r["event"]=="trick_ramp"]
            routes[arm]=result
        except Exception as e:errors.append(f"{arm}: {e}")
    central_equal=False;negative_motion=False
    try:
        central_equal=geo["stock"]["central"]==geo["positive"]["central"]==geo["negative"]["central"] and geo["stock"]["rings"]==geo["positive"]["rings"]==geo["negative"]["rings"]
        need(central_equal,"original exact central physical geometry and all ring centres changed")
        # Original prop keeps actual physical identity and resources across all
        # arms; only its authored ground seat changes under positive geometry.
        stock_carton=geo["stock"]["original_carton"]
        positive_carton=geo["positive"]["original_carton"]
        negative_carton=geo["negative"]["original_carton"]
        need(stock_carton==negative_carton,"stock/explicit negative original carton identity/seat disparity")
        need(stock_carton["id"]=="B0-SITE-05" and all(stock_carton[k]==positive_carton[k] for k in ("id","body","kind","mass","recipe","dimensions","shape_points","body_local_transform")),"relocated original carton physical identity/recipe changed")
        movement=positive_carton["reseat"]
        need(movement["moved"] and movement["id"]==stock_carton["id"] and movement["original"]==stock_carton["position"] and movement["new"]==positive_carton["position"] and abs(positive_carton["seat_offset_m"]-stock_carton["seat_offset_m"])<.001,"actual single authored carton relocation/seat receipt mismatch")
        negative_motion=all(all(raw[("stock",h)][k]==raw[("negative",h)][k] for k in ("observations","ledger","score","state","start_position","save_before","save_after")) for h in (-25,0,25))
        need(negative_motion,"stock/explicit negative actual sampled motion and save disparity")
    except Exception as e:errors.append("parity: "+str(e))
    compare={}
    if "stock" in routes and "positive" in routes:
        before={x["heading"]:x for x in routes["stock"]["routes"]};after={x["heading"]:x for x in routes["positive"]["routes"]}
        for h in (-25,0,25):
            x,y=before[h],after[h]
            compare[str(h)]={"path_before":x["actual_path_m"],"path_after":y["actual_path_m"],"max_x_before":x["max_x_m"],"max_x_after":y["max_x_m"],"seconds_before":x["duration_solver_s"],"seconds_after":y["duration_solver_s"],"actual_skill_ramp_contacts_before":x["actual_skill_ramp_contacts"],"actual_skill_ramp_contacts_after":y["actual_skill_ramp_contacts"],"actual_ramp_awards_before":x["actual_ramp_awards"],"actual_ramp_awards_after":y["actual_ramp_awards"]}
    plus=compare.get("25",{})
    positive_beyond=sum(r["max_x_m"]>=34 for r in routes.get("positive",{}).get("routes",[]))
    improved=bool(plus and plus["max_x_after"]>=34 and plus["seconds_after"]>=plus["seconds_before"]+5 and positive_beyond==3)
    result={"actual_geometry_and_mechanics_valid":not errors and len(geo)==3 and len(routes)==3,"actual_central_shape_ring_plan_exact":central_equal,"actual_stock_negative_motion_exact":negative_motion,
            "actual_oblique_ramp_continuation_improved":improved,"actual_positive_routes_beyond_x34":positive_beyond,
            "actual_positive_roller_coaster":routes.get("positive",{}).get("actual_roller_coaster_with_clean_speed_response_observed",False),
            "actual_positive_water_entries":sum(len(r["actual_water_entry_events"]) for r in routes.get("positive",{}).get("routes",[])),
            "geometry":geo,"routes":routes,"comparisons":compare,"errors":errors,"public_release_eligible":False}
    out=json.dumps(result,indent=2,allow_nan=False);print(out)
    if a.output:a.output.write_text(out+"\n")
    return 0 if result["actual_geometry_and_mechanics_valid"] and (not a.require_improvement or improved) else 1
if __name__=="__main__":sys.exit(main())
