#!/usr/bin/env python3
"""Independent short actual default native first-cue raster; never qualifies 10s route."""
from __future__ import annotations
import hashlib,json,math,pathlib,re,sys
from PIL import Image
root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; errors=[]; evidence={}
def check(ok,label):
    if not ok: errors.append(label)
try:
    d=root/"native"; q=json.loads((d/"route.json").read_text())
    check(q["revision"]==rev and q["native"] and q["expected_target"]=="" and q["failures"]==0 and q["save_before"]=="absent","actual fresh untouched default native route identity")
    check((d/"native.exit").read_text().strip()=="0","actual native process exit")
    log=(d/"native.log").read_text(errors="replace")
    check(not re.search(r"SCRIPT ERROR:|Shader compilation failed|shader error|Parse Error:|Compile Error:|^FAIL ",log,re.M|re.I),"native actual runtime/shader log")
    b=q["ready"];check(b["state"]=="READY" and b["biome"]==0 and b["selected"]=="child_bike" and b["career_mode"]==0 and not b["practice"] and not b["exploration"] and b["manual"]==0 and b["frozen"] and b["score"]==b["hits"]==0 and b["feedback_requested"],"actual untouched ordinary default launch context")
    check(not b["clock_requested"] and not b["afternoon"] and b["handheld"] and b["standoff"] and abs(b["ordinary_mount_m"]-2.35)<.0001,"actual explicit stock clock/cloud-rich sky and grounded 2.35m mount")
    check(abs(b["speed"]-12)<1e-5 and abs(b["power_slider"]-12)<1e-5 and abs(b["aim"])<1e-5 and abs(b["aim_slider"])<1e-5,"actual untouched 12m/s default launch")
    rows=[json.loads(line) for line in (d/"actual.jsonl").read_text().splitlines() if line.strip()]
    events=[r for r in rows if r["event"]!="sample"]
    launches=[r for r in events if r["event"]=="launch"]
    check(len(launches)==1,"one real legal launch")
    launch=launches[0];tick=launch["physics_tick"]
    check(launch["data"]["career_tire_id"]=="child_bike" and launch["data"]["career_mode"]==launch["data"]["stage"]==0 and abs(launch["data"]["speed"]-12)<1e-5 and abs(launch["data"]["aim"])<1e-5,"actual launch trace default child")
    hits=[r for r in events if r["event"]=="career_hit" and r["seq"]>launch["seq"]]
    first=hits[0]; target=first["data"]["target"]; speed=first["data"]["speed_mps"]
    check(0<=first["physics_tick"]-tick<=300 and q["first_tick"]<=300 and 0<=q["first_time"]<=2.5 and q["first_observation"]["hits"]==[target] and q["first_observation"]["score"]>0,"actual early first naturally scored target; not hardcoded")
    qualified=[]
    for h in hits:
        if h["physics_tick"]-tick>1200:continue
        if h["data"]["evidence_type"]!="solver_manifold":continue
        same=[r for r in events if r["event"] in ("career_light_carton_impact","career_moving_prop_impact") and r["physics_tick"]==h["physics_tick"] and r["data"].get("target")==h["data"]["target"] and r["data"].get("direct") and r["data"].get("evidence_type")=="solver_manifold"]
        if same: qualified.append(h["data"]["target"])
    # Separate rapid first-cue scope: preserve actual qualified target list;
    # prior full 10-second/2-hit test remains RED and is not waived.
    check(q.get("scope")=="rapid actual first-cue only; not 10-second route qualification","explicit rapid cue scope only")
    direct=next(r for r in events if r["event"] in ("career_light_carton_impact","career_moving_prop_impact") and r["data"].get("target")==target and r["data"].get("direct") and r["physics_tick"]==first["physics_tick"])
    data=direct["data"]; impulse=data.get("impact_impulse_ns",data.get("impulse_ns"));energy=data.get("relative_energy_j",data.get("relative_energy_estimate_j"))
    check(data["evidence_type"]=="solver_manifold" and impulse>=.07 and energy>=.15 and speed>=1.8 and impulse/data["source_mass_kg"]>=.45,"actual direct meaningful solver contact")
    score=next(r for r in events if r["event"]=="score" and r["data"].get("target")==target and r["data"].get("direct") and r["physics_tick"]==direct["physics_tick"])
    fx=next(r for r in events if r["event"]=="impact_spectacle" and r["physics_tick"]==direct["physics_tick"] and r["data"].get("impulse_ns")==impulse)
    check(score["data"]["points"]>0 and fx["data"]["visual_only"] and fx["data"]["dust"]>0 and fx["data"]["chips"]>0 and fx["data"]["streaks"]>0,"same actual scored direct contact and existing material cue")
    fs=[r for r in events if r["event"]=="first_career_impact_feedback"];check(len(fs)==1,"exactly one genuine first-career cue")
    f=fs[0];fd=f["data"]
    check(fd["target"]==target and fd["evidence_type"]==data["evidence_type"] and fd["direct"] and fd["new_scored_hit"] and fd["impulse_ns"]==impulse and fd["relative_energy_j"]==energy and fd["relative_speed_mps"]==speed and f["physics_tick"]==direct["physics_tick"] and fd["presentation_only"] and fd["uses_existing_material_particle_path"] and fd["existing_material_audio_boost_limit_db"]==2.5 and fx["data"]["first_career_feedback"],"actual first feedback belongs to same solver contact and material")
    enter=next(r for r in events if r["event"]=="impact_cinematic_enter" and r["data"].get("first_career_contact"))
    ex=next(r for r in events if r["event"]=="impact_cinematic_exit" and r["seq"]>enter["seq"])
    check(enter["data"]["id"]==target and abs(enter["data"]["duration_real_s"]-1.65)<1e-5 and ex["data"]["reason"]=="complete" and abs(ex["data"]["elapsed_real_s"]-1.65)<.03,"short actual cinematic completes")
    active=[r for r in q["rows"] if r["first_sequence"] and r["cinematic_id"]==target]
    check(len(active)>=4 and len({r["camera"] for r in active})>=4 and .50<=min(r["desired_factor"] for r in active)<=.54,"actual dynamic close camera and bounded slow motion")
    framed=[r for r in active if r["framing"].get("whole_tire_clear")]
    check(len(framed)>=.8*len(active) and any(r["target_visible"] and r["paired"] for r in active),"actual whole-tire and paired logical camera")
    check(not any(r["handoff"].get("strategy")=="polar_unresolved" for r in active),"actual handoff no unresolved physical obstruction")
    native=q["native_frames"]; seen=set(); accepted=[]; phases=[]
    for frame in native:
        p=d/frame["file"]; raw=p.read_bytes()
        check(hashlib.sha256(raw).hexdigest()==frame["sha256"],frame["file"]+" exact original PNG")
        with Image.open(p) as im:
            im.load();check(im.format=="PNG" and im.size==(1280,720),frame["file"]+" decoded full native pixels")
            check(any(hi-lo>25 for lo,hi in im.convert("RGB").getextrema()),frame["file"]+" actual nonblank native raster")
        check(frame["renderer"]=="forward_plus" and frame["driver"]=="vulkan" and re.search("llvmpipe|lavapipe",frame["adapter"],re.I) and frame["taa"] and frame["msaa"]==1 and frame["scale"]==1 and frame["draw_calls"]>0 and frame["primitives"]>0 and frame["draw"] not in seen,frame["file"]+" actual original full native draw receipt")
        seen.add(frame["draw"]); a=frame["actual"]
        if a["first_sequence"] and a["cinematic_id"]==target:
            phases.append(a["elapsed"])
            bound=a["framing"].get("bounds_uv",[])
            with Image.open(p) as im:
                rgb=im.convert("RGB")
                if len(bound)==4 and a["framing"].get("whole_tire_clear"):
                    box=(max(0,int(bound[0]*1280)),max(0,int(bound[1]*720)),min(1280,math.ceil(bound[2]*1280)),min(720,math.ceil(bound[3]*720)))
                    tire_pixels=sum(max(px)<75 and max(px)-min(px)<35 for px in rgb.crop(box).getdata())
                    accepted.append({"frame":frame["file"],"camera":a["camera"],"tire_height_uv":bound[3]-bound[1],"actual_dark_tire_pixels":tire_pixels,"visible":frame["visual"]})
    check(len(native)>=4 and any(f["label"]=="before-contact" and f["actual"]["tick"]<q["first_tick"] for f in native),"actual original pre-hit rolling native frame")
    check(len(accepted)>=3 and len({a["camera"] for a in accepted})>=3 and sum(a["tire_height_uv"]>=.13 and a["actual_dark_tire_pixels"]>=200 for a in accepted)>=2,"actual dynamic near whole tire native raster")
    check(any(a["visible"]["actual_impact_nodes"]>0 and a["visible"]["actual_visible_particle_emitters"]>0 and a["visible"]["actual_chip_meshes"] and a["visible"]["actual_framed_fragments"]>0 for a in accepted),"actual material emitter and real physical fragments inside native view")
    check(any(a["visible"]["audio_events"]>0 and a["visible"]["actual_audio_playing"]>0 for a in accepted),"actual existing source audio voice active, Dummy playback only")
    check(phases and min(phases)<.25 and any(.25<=x<=1.05 for x in phases) and max(phases)>1.05,"actual sampled early, middle, late short cinematic phase")
    ret=[f["actual"] for f in native if f["label"]=="auto-return"]
    check(ret and ret[0]["manual"]==0 and not ret[0]["cinematic_active"] and abs(ret[0]["factor"]-1)<.001 and ret[0]["distance"]>q["first_observation"]["distance"]+.15,"actual first return to 1x and continued movement")
    end=q["rows"][-1]
    check(not end["cinematic_active"] and end["manual"]==0 and abs(end["factor"]-1)<.001,"actual automatic first-cue return; short scope ends here")
    cue_solver_ticks=ex["physics_tick"]-enter["physics_tick"]
    check(cue_solver_ticks>=30,"actual at least .25 solver seconds of motion inside first cue; software cadence cannot masquerade as continuous play")
    evidence={"target":target,"first_solver_tick":first["physics_tick"]-tick,"qualified_actual_targets":qualified,"launch":launch["data"],"direct":data,"score":score["data"],"first_cinematic":fd,"phase_samples":phases,"cue_solver_ticks":cue_solver_ticks,"cue_solver_seconds":cue_solver_ticks/120,"scope":"rapid first cue only; independent full 10-second release gate remains RED","native_frames":native,"near_whole_tire_frames":accepted,"end":end}
except Exception as exc:
    errors.append("missing/malformed actual route evidence "+repr(exc))
result={"source":rev,"actual_native_technical_pass":not errors,"physical_user_gpu_proven":False,"editorial_accepted":False,"evidence":evidence,"errors":errors}
(root/"independent-review.json").write_text(json.dumps(result,indent=2,allow_nan=False)+"\n")
print("ACTUAL NATIVE RAPID IRISH FIRST CUE", "GREEN" if not errors else "RED")
for e in errors:print(e)
sys.exit(1 if errors else 0)
