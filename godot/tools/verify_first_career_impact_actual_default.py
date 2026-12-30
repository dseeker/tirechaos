#!/usr/bin/env python3
"""Actual default first-career direct contact and presentation proof, fail closed."""
import hashlib
import json
import math
import pathlib
import sys
from PIL import Image

root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; expected=sys.argv[3]
errors=[];reports={};trace_receipts={}
def check(ok,label):
    if not ok:errors.append(label)

def load_arm(name,mode):
    d=root/name
    q=json.loads((d/"route.json").read_text())
    rows=[json.loads(line) for line in (d/"actual.jsonl").read_text().splitlines() if line.strip()]
    events=[r for r in rows if r["event"]!="sample"]
    ready=q["ready"]
    check(q["revision"]==rev and q["arm"]==mode and q["expected_target"]==expected and q["failures"]==0 and q["checks"]>0,f"{name} exact complete actual route")
    check(ready["state"]=="READY" and ready["biome"]==0 and ready["selected"]=="child_bike" and ready["career_mode"]==0 and not ready["practice"] and not ready["exploration"] and ready["manual"]==0 and ready["slow_enabled"] and not ready["reduce_motion"] and ready["frozen"] and ready["read_only"] and ready["score"]==ready["hits"]==0,f"{name} actual untouched ordinary default launch context")
    check(ready["feedback_requested"]==(mode=="first"),f"{name} actual optional source flag")
    check(q["first_tick"]<=300 and 0<=q["first_time"]<=2.5 and q["first_observation"]["hits"]==[expected] and q["first_observation"]["score"]>0,f"{name} actual first default scored contact before 2.5 simulated seconds")
    launch=next(r for r in events if r["event"]=="launch")
    hit=next(r for r in events if r["event"]=="career_hit" and r["seq"]>launch["seq"])
    check(hit["data"]["target"]==expected and 0<=hit["physics_tick"]-launch["physics_tick"]<=302,f"{name} first actual scored target and genuine solver tick")
    direct=next(r for r in events if r["event"] in ("career_light_carton_impact","career_moving_prop_impact") and r["data"].get("target")==expected and r["data"].get("direct"))
    data=direct["data"]
    impulse=data.get("impact_impulse_ns",data.get("impulse_ns"));energy=data.get("relative_energy_j",data.get("relative_energy_estimate_j"));speed=hit["data"]["speed_mps"]
    check(data["evidence_type"] in ("solver_manifold","solver_body_delta") and impulse>=.07 and energy>=.15 and speed>=1.8 and impulse/data["source_mass_kg"]>=.45 and direct["physics_tick"]==hit["physics_tick"],f"{name} actual genuine direct meaningful source contact")
    score=next(r for r in events if r["event"]=="score" and r["data"].get("target")==expected and r["data"].get("direct"))
    fx=next(r for r in events if r["event"]=="impact_spectacle" and r["physics_tick"]==direct["physics_tick"] and r["data"].get("impulse_ns")==impulse)
    check(score["physics_tick"]==direct["physics_tick"] and score["data"]["points"]>0 and fx["data"]["visual_only"] and fx["data"]["dust"]>0 and fx["data"]["chips"]>0 and fx["data"]["streaks"]>0,f"{name} same actual scored direct contact and genuine existing material particle burst")
    first=[r for r in events if r["event"]=="first_career_impact_feedback"]
    if mode=="first":
        check(len(first)==1,f"{name} exactly one actual first feedback")
        f=first[0];fd=f["data"]
        check(fd["target"]==expected and fd["evidence_type"]==data["evidence_type"] and fd["direct"] and fd["new_scored_hit"] and fd["impulse_ns"]==impulse and fd["relative_energy_j"]==energy and fd["relative_speed_mps"]==speed and f["physics_tick"]==direct["physics_tick"] and fd["presentation_only"] and fd["uses_existing_material_particle_path"] and fd["existing_material_audio_boost_limit_db"]==2.5 and fx["data"]["first_career_feedback"],f"{name} feedback belongs to same actual source contact and existing material cue")
        enter=next(r for r in events if r["event"]=="impact_cinematic_enter" and r["data"].get("first_career_contact"))
        exit=next(r for r in events if r["event"]=="impact_cinematic_exit" and r["seq"]>enter["seq"])
        check(enter["data"]["id"]==expected and abs(enter["data"]["duration_real_s"]-1.65)<1e-5 and exit["data"]["reason"]=="complete" and abs(exit["data"]["elapsed_real_s"]-1.65)<.03,f"{name} short actual cinematic completes")
        active=[r for r in q["rows"] if r["first_sequence"] and r["cinematic_id"]==expected]
        check(len(active)>=4 and len({r["camera"] for r in active})>=4 and min(r["desired_factor"] for r in active)<=.54 and min(r["desired_factor"] for r in active)>=.50,f"{name} actual dynamic close camera and bounded short slow motion")
        framed=[r for r in active if r["framing"].get("whole_tire_clear")]
        check(len(framed)>=.8*len(active) and any(r["target_visible"] and r["paired"] for r in active),f"{name} actual whole-tire and paired target logical camera")
        check(not any(r["handoff"].get("strategy")=="polar_unresolved" for r in active),f"{name} actual camera handoff no unresolved physical obstruction")
    else:
        check(not first and not fx["data"].get("first_career_feedback",False),f"{name} stock/explicit negative no special cue")
    tail=q["rows"][-1]
    check(tail["manual"]==0 and not tail["cinematic_active"] and abs(tail["factor"]-1.)<.001 and tail["distance"]>q["first_observation"]["distance"]+.15,f"{name} actual return to rolling 1x and continued movement")
    receipt={"launch":launch["data"],"hit":hit["data"],"direct":data,"score":score["data"],"material_fx":fx["data"],"first_contact_tick":hit["physics_tick"]-launch["physics_tick"]}
    return q,receipt

for a in ("stock","first","negative"):
    try:reports[a],trace_receipts[a]=load_arm(a,a)
    except Exception as exc:errors.append(f"{a}: {exc}")
if len(reports)==3:
    base=reports["stock"];b=trace_receipts["stock"]
    for a in ("first","negative"):
        q=reports[a];r=trace_receipts[a]
        check(q["ready"] | {"feedback_requested":False}==base["ready"],f"{a} default actual launch settings identical")
        check(r["launch"]==b["launch"] and r["hit"]==b["hit"] and r["direct"]==b["direct"] and r["score"]==b["score"] and r["first_contact_tick"]==b["first_contact_tick"],f"{a} exact original launch/direct solver/score event")
        stop=min(base["first_tick"],q["first_tick"])-1
        def pre(x):
            return [{k:y[k] for k in ("tick","time","position","linear","angular","distance","score","hits")} for y in x["rows"] if y["tick"]<stop]
        check(pre(base)==pre(q),f"{a} exact pre-contact actual physics path")
else:errors.append("all three actual default source arms required")

if (root/"first-native").is_dir():
    try:
        q,r=load_arm("first-native","first"); native=q["native_frames"]; seen=set(); active=[]
        check(q["native"] and len(native)>=4 and r["direct"]==trace_receipts["first"]["direct"] and r["score"]==trace_receipts["first"]["score"],"native genuine same exact source direct hit")
        for frame in native:
            p=root/"first-native"/frame["file"];raw=p.read_bytes()
            assert hashlib.sha256(raw).hexdigest()==frame["sha256"]
            with Image.open(p) as im:assert im.format=="PNG" and im.size==(1280,720);im.verify()
            check(frame["renderer"]=="forward_plus" and frame["driver"]=="vulkan" and frame["taa"] and frame["msaa"]==1 and frame["scale"]==1 and frame["draw_calls"]>0 and frame["primitives"]>0 and frame["draw"] not in seen,"actual full native frame receipt")
            seen.add(frame["draw"]); a=frame["actual"]
            if a["first_sequence"]:
                bound=a["framing"].get("bounds_uv",[])
                with Image.open(p) as im:
                    rgb=im.convert("RGB")
                    if len(bound)==4 and a["framing"].get("whole_tire_clear"):
                        box=(max(0,int(bound[0]*1280)),max(0,int(bound[1]*720)),min(1280,math.ceil(bound[2]*1280)),min(720,math.ceil(bound[3]*720)))
                        tire_pixels=sum(max(px)<75 and max(px)-min(px)<35 for px in rgb.crop(box).getdata())
                        active.append({"frame":frame["file"],"camera":a["camera"],"tire_height_uv":bound[3]-bound[1],"actual_dark_tire_pixels":tire_pixels,"visible":frame["visual"]})
        check(any(f["actual"]["tick"]<q["first_tick"] for f in native),"actual original pre-hit native frame")
        check(len(active)>=3 and len({a["camera"] for a in active})>=3 and sum(a["tire_height_uv"]>=.13 and a["actual_dark_tire_pixels"]>=200 for a in active)>=2,"actual dynamic near whole tire native raster")
        check(any(a["visible"]["actual_impact_nodes"]>0 and a["visible"]["actual_visible_particle_emitters"]>0 and a["visible"]["actual_chip_meshes"] and a["visible"]["actual_framed_fragments"]>0 for a in active),"actual same-target material emitter/physical fragments inside real native view; editorial pixel review still required")
        check(any(a["visible"]["audio_events"]>0 and a["visible"]["actual_audio_playing"]>0 for a in active),"actual existing material audio voice active, Dummy driver playback only")
        phases=[f["actual"]["elapsed"] for f in native if f["actual"]["first_sequence"]]
        check(phases and min(phases)<.25 and max(phases)>1.05,"actual sampled early, middle and late short cinematic phase, not only immediate contact")
    except Exception as exc:errors.append(f"native {exc}")
result={"source":rev,"target":expected,"actual_source_pass":not errors,"native_present":(root/"first-native").is_dir(),"editorial_accepted":False,"receipts":trace_receipts,"errors":errors}
(root/"independent-review.json").write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result))
assert not errors,errors
