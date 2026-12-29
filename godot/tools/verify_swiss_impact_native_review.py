#!/usr/bin/env python3
"""Independent review-only native Swiss sampled-raster/route gate. No trailer certification."""
import argparse, hashlib, json, math, pathlib, sys
from PIL import Image

BASE="a03888ca39db3a1d408dfcca55c02ece1f3dced8"
RUNTIME="d82f016b9de4d5e1127008d3eede3cdbfd34ca6c"
TARGET="SWISS-TARGET-7615"
EFFECTS={"sun_flare","chromatic_aberration","distortion","depth_of_field","film_noise","lens_dirt"}

def unique(pairs):
    out={}
    for k,v in pairs:
        if k in out: raise ValueError(f"duplicate JSON key {k}")
        out[k]=v
    return out

def read(path):
    return json.loads(path.read_text(),object_pairs_hook=unique)

def must(val,msg):
    if not val: raise ValueError(msg)

def dot(x,y):return sum(a*b for a,b in zip(x,y))
def cross(x,y):return [x[1]*y[2]-x[2]*y[1],x[2]*y[0]-x[0]*y[2],x[0]*y[1]-x[1]*y[0]]
def vec3(v):return isinstance(v,list) and len(v)==3 and all(isinstance(n,(float,int)) and not isinstance(n,bool) and math.isfinite(n) for n in v)
def pose(v):
    must(isinstance(v,list) and len(v)==4 and all(vec3(a) for a in v),"bad actual transform")
    x,y,z=v[1:]
    must(all(abs(dot(b,b)-1)<.01 for b in (x,y,z)) and max(abs(dot(x,y)),abs(dot(y,z)),abs(dot(x,z)))<.01 and dot(cross(x,y),z)>.99,"invalid actual orientation basis")

def arm(path,positive):
    must((path/"exit-code.txt").read_text().strip()=="0","actual native process did not exit cleanly")
    log=(path/"console.log").read_text()
    must(not any(e in log for e in ("SCRIPT ERROR:","Parse Error:","Failed to load script")),"actual runtime script error")
    d=read(path/"native-review.json")
    must(d["review_only"] is True and d["promo_eligible"] is False and d["editorial_accepted"] is False,"review-only flags")
    must(d["release_baseline"]==BASE and d["review_runtime"]==RUNTIME and d["positive"] is positive,"source/arm identity")
    must(d["renderer"]=="forward_plus" and d["driver"]=="vulkan" and d["adapter"] and d["engine"].startswith("4.8"),"actual native renderer")
    must(d["frame_size"]==[1280,720],"native frame size")
    q=d["settings_actual"]; v=d["viewport_actual"]
    must(q["quality"]==d["requested_quality"] in (2,3) and q["film_look"] is True and q["contact_shadows"] is True and q["lens_strength"]==1. and q["reduce_motion"] is False,"actual user settings")
    must(v["taa"] is True and v["msaa"]==(2 if q["quality"]==3 else 1) and abs(v["scale"]-(1.15 if q["quality"]==3 else 1.))<.001,"actual viewport")
    must(d["native_technical_pass"] is True and d["failures"]==0 and not d["errors"],"native script gate failed")
    witness=d["actual_route"]; hit=witness["first_hit"]["data"]
    must(witness["id"]==TARGET and witness["credit_count"]==1 and witness["score"]==witness["score_events_sum"] and hit["base_points"]==440 and hit["normal_impulse_ns"]>0 and witness["state"]=="RUNNING" and abs(witness["final_time_scale"]-1)<1e-6,"actual route/score/time")
    trace=[]
    for f in sorted(path.glob("actual*.jsonl")):
        trace.extend(json.loads(l,object_pairs_hook=unique) for l in f.read_text().splitlines() if l.strip())
    events=[r for r in trace if r["event"]=="physical_target_hit" and r["data"].get("id")==TARGET]
    must(len(events)==1 and events[0]["data"]==hit,"actual LabTrace unique solver match")
    rows=d["frames"]
    must(12<=len(rows)<=36 and rows[0]["phase"]=="ready" and rows[-1]["phase"]=="handoff","before/moving/after native rows")
    hashes=set(); prior=None; active=[]; gaps=[]; after=[]
    for i,r in enumerate(rows):
        must(r["index"]==i and r["path"]==f"native_{i:03}.png","native row path/index")
        f=path/r["path"]; digest=hashlib.sha256(f.read_bytes()).hexdigest()
        must(digest==r["sha256"] and digest not in hashes,"native unique true decoded raster hash")
        hashes.add(digest)
        with Image.open(f) as im:must(im.format=="PNG" and im.size==(1280,720),"actual PNG");im.verify()
        with Image.open(f) as im:im.load()
        must(r["draw_calls"]>0 and r["primitives"]>0 and isinstance(r["drawn_usec"],int) and r["readback_usec"]>=0,"actual drawn frame identity/readback")
        pose(r["camera_pose"]);pose(r["tire_pose"])
        must(vec3(r["tire_velocity"]) and 5<r["camera_fov"]<150,"actual camera/tire sample")
        if prior is not None:
            must(r["drawn_usec"]>prior["drawn_usec"] and r["process_frame"]>prior["process_frame"] and r["physics_tick"]>=prior["physics_tick"],"native actual monotonically distinct draws")
            if prior["phase"]!="ready":gaps.append((r["drawn_usec"]-prior["drawn_usec"])/1e6)
        prior=r
        if r["after_hit_sec"] is not None:after.append(r["after_hit_sec"])
        o=r["lens_effects"]
        must(EFFECTS<=set(o),"actual optics observer")
        for k in EFFECTS:
            e=o[k];must(isinstance(e["active"],bool) and isinstance(e["implemented"],bool) and e["source"] and (not e["active"] or e["implemented"]),"actual optics evidence")
        initialized=o.get("actual_uniform_initialized",{})
        required_uniforms={"sun_flare":("sun_strength","sun_uv"),"distortion":("distortion",),"chromatic_aberration":("strength",),"film_noise":("film_grade_strength","reduced_backend"),"lens_dirt":("dirt_strength","reduced_backend","sun_strength","sun_uv")}
        for effect,keys in required_uniforms.items():
            if o[effect]["active"]:must(all(initialized.get(k) is True for k in keys),"uninitialized native uniform claimed active: "+effect)
        if o["sun_flare"]["active"]:
            f=o["sun_flare"]["value"];must(f["uniform"]>.0002 and f["clear_fraction"]>0 and f["actual_probe_count"]>0 and all(0<=a<=1 for a in f["uv"]),"no invented actual sunny lens flare")
        if o["lens_dirt"]["active"]:must(o["sun_flare"]["active"],"dirt without actual solar incident")
        if o["depth_of_field"]["active"]:
            f=o["depth_of_field"]["value"];must(not f["deep"] and f["focal_mm"]>=45 and f["aperture_f"]<=4.2 and f["focus_distance_m"]>0,"actual physical selective focus condition")
        if r["orbit_active"]:
            must(r["actual_contact_id"]==TARGET,"actual claimed orbit source")
            active.append(r)
    must(all(any(r["lens_effects"][k]["active"] for r in rows) for k in ("distortion","chromatic_aberration","film_noise")),"actual requested film/action optics never active")
    must(gaps and max(gaps)<=.85 and after and min(after)<=.6,"no sparse frame alias mistaken for cinematic capture")
    motion=0.
    if active:
        # Measure actual camera offset from the same real moving tire.
        a=[active[0]["camera_pose"][0][j]-active[0]["tire_pose"][0][j] for j in range(3)]
        motion=max(math.dist(a,[r["camera_pose"][0][j]-r["tire_pose"][0][j] for j in range(3)]) for r in active)
    if positive:
        must(witness["orbit_complete"] and 3.35<=witness["native_wall_seconds"]<=4.65 and witness["max_elapsed_real"]>=3.9 and witness["min_time_factor"]<=.35 and witness["relative_angle_rad"]>.8 and witness["max_angle_step_rad"]<math.radians(30) and witness["relative_motion_m"]>1.,"native actual unscaled wall orbit/movement")
        must(len(active)>=10 and active[0]["orbit_elapsed_real"]<=.5 and active[-1]["orbit_elapsed_real"]>=3.3 and motion>1.,"real drawn moving coverage across orbit")
        must(sum(bool(r["tire_framed"] and r["target_framed"]) for r in active)/len(active)>=.8,"real drawn paired subject")
        must(any(r["lens_effects"]["depth_of_field"]["active"] for r in active),"actual selective lens active")
        must(rows[-1]["tire_framed"] and not rows[-1]["orbit_active"] and abs(rows[-1]["time_scale"]-1)<1e-6,"native actual handoff raster")
        enter=[r for r in trace if r["event"]=="impact_cinematic_enter"]
        leave=[r for r in trace if r["event"]=="impact_cinematic_exit"]
        must(len(enter)==len(leave)==1 and enter[0]["data"]["id"]==TARGET and leave[0]["data"]["reason"]=="complete_or_manual","native actual paired lifecycle trace")
        trace_wall=(leave[0]["monotonic_usec"]-enter[0]["monotonic_usec"])/1e6
        must(3.35<=trace_wall<=4.65 and abs(trace_wall-witness["native_wall_seconds"])<.2,"actual trace wall-clock agrees with independent observation")
    else:
        must(not active and not witness["orbit_seen"] and max(after)>=3.8 and not any(r["event"]=="impact_cinematic_enter" for r in trace),"stock native wall window no orbit")
        trace_wall=None
    return {"actual_route":witness,"actual_contact_data":hit,"actual_native_draws":len(rows),"orbit_draws":len(active),"largest_draw_gap_seconds":max(gaps),"relative_drawn_motion_m":motion,"trace_wall_seconds":trace_wall,"lens_active_not_visual_claim":d["lens_effects"],"actual_settings":q,"actual_viewport":v,"backend":d["adapter"]}

def diagnostic(path,positive):
    """Retain independently decoded authentic rows even on a failed technical/process gate."""
    out={"positive":positive,"manifest_present":False,"actual_pngs_valid":0,"actual_distinct_pngs":0,
         "native_technical_pass":False,"visual_acceptance":False,"errors":[]}
    if not path.is_dir():
        out["errors"].append("arm never started")
        return out
    exit_file=path/"exit-code.txt"
    out["process_exit_code"]=exit_file.read_text().strip() if exit_file.is_file() else None
    log=path/"console.log"
    if log.is_file():
        s=log.read_text(errors="replace")
        out["runtime_script_error_lines"]=sum("SCRIPT ERROR:" in line for line in s.splitlines())
    f=path/"native-review.json"
    if not f.is_file():
        for p in sorted(path.glob("native_*.png")):
            try:
                with Image.open(p) as im:must(im.format=="PNG" and im.size==(1280,720),"partial actual PNG");im.load()
                out["actual_pngs_valid"]+=1
            except Exception as e:out["errors"].append(p.name+": "+str(e))
        out["errors"].append("no complete native manifest; partial stills unqualified")
        return out
    try:
        d=read(f);out["manifest_present"]=True
        out["reported_native_technical_pass"]=d.get("native_technical_pass") is True
        out["device"]={k:d.get(k) for k in ("renderer","driver","adapter","engine")}
        out["actual_settings"]=d.get("settings_actual");out["actual_viewport"]=d.get("viewport_actual")
        must(d.get("release_baseline")==BASE and d.get("review_runtime")==RUNTIME and d.get("positive") is positive,"source/arm identity")
        hashes=set();seen_times=[];actual_rows=[];active_lens_counts={k:0 for k in EFFECTS}
        for i,r in enumerate(d.get("frames",[])):
            try:
                must(r["index"]==i and r["path"]==f"native_{i:03}.png","actual frame index/path")
                p=path/r["path"]; digest=hashlib.sha256(p.read_bytes()).hexdigest()
                must(digest==r["sha256"],"actual PNG hash")
                with Image.open(p) as im:must(im.format=="PNG" and im.size==(1280,720),"actual PNG dimensions");im.verify()
                with Image.open(p) as im:im.load()
                must(r["draw_calls"]>0 and r["primitives"]>0,"actual nonzero native draw")
                pose(r["camera_pose"]);pose(r["tire_pose"])
                must(isinstance(r["drawn_usec"],int) and (not seen_times or r["drawn_usec"]>seen_times[-1]),"actual wall-clock monotonic")
                actual_rows.append({"index":i,"wall_usec":r["drawn_usec"],"physics_tick":r["physics_tick"],
                                    "camera_fov":r["camera_fov"],"draw_calls":r["draw_calls"],"primitive_count":r["primitives"],
                                    "after_hit_sec":r["after_hit_sec"],"orbit_active":r["orbit_active"]})
                seen_times.append(r["drawn_usec"]);out["actual_pngs_valid"]+=1;hashes.add(digest)
                for k in EFFECTS:
                    o=r.get("lens_effects",{}).get(k,{})
                    if o.get("active") is True and o.get("implemented") is True and o.get("source"):active_lens_counts[k]+=1
            except Exception as e:out["errors"].append(f"row {i}: {e}")
        out["actual_distinct_pngs"]=len(hashes)
        out["actual_draw_rows"]=actual_rows
        out["actual_lens_active_counts_not_visual_claim"]=active_lens_counts
        out["reported_largest_running_gap_sec"]=d.get("largest_running_gap_sec")
        out["actual_route"]=d.get("actual_route")
        trace=[]
        for t in sorted(path.glob("actual*.jsonl")):
            trace.extend(json.loads(l,object_pairs_hook=unique) for l in t.read_text().splitlines() if l.strip())
        out["actual_solver_target_trace"]=[r for r in trace if r["event"]=="physical_target_hit" and r["data"].get("id")==TARGET]
        if out.get("actual_route") and out["actual_solver_target_trace"]:
            out["unique_solver_trace_matches"]=len(out["actual_solver_target_trace"])==1 and out["actual_solver_target_trace"][0]["data"]==out["actual_route"]["first_hit"]["data"]
    except Exception as e:out["errors"].append(str(e))
    return out

def main(argv=None):
    p=argparse.ArgumentParser();p.add_argument("--root",type=pathlib.Path,required=True);a=p.parse_args(argv)
    out={"headless_proof_reference":"52556391256","native_technical_pass":False,"editorial_accepted":False,"public_showcase_eligible":False,"raster_review_still_required":True,"arms":{},"diagnostics":{},"errors":[]}
    for name in ("stock","positive"):
        out["diagnostics"][name]=diagnostic(a.root/name,name=="positive")
        try:out["arms"][name]=arm(a.root/name,name=="positive")
        except Exception as e:out["errors"].append(name+": "+str(e))
    try:
        s=out["arms"]["stock"];q=out["arms"]["positive"]
        must(s["actual_contact_data"]==q["actual_contact_data"],"actual first physical event not exactly matched across native A/B")
        must(s["actual_settings"]==q["actual_settings"] and s["actual_viewport"]==q["actual_viewport"] and s["backend"]==q["backend"],"native comparison settings/device mismatch")
    except Exception as e:out["errors"].append("cross-arm parity: "+str(e))
    out["native_technical_pass"]=not out["errors"]
    (a.root/"native-comparison-verification.json").write_text(json.dumps(out,indent=2,allow_nan=False)+"\n")
    for e in out["errors"]:print("FAIL",e)
    print("SWISS NATIVE REVIEW TECHNICAL",out["native_technical_pass"],"editorial pending")
    return int(not out["native_technical_pass"])

if __name__=="__main__":sys.exit(main())
