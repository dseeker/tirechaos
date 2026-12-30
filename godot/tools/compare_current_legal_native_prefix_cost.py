#!/usr/bin/env python3
"""Actual stock native startup/prefix profiling. No art or hardware claim."""
import argparse,hashlib,json,math,statistics
from pathlib import Path
PREFIX="0b939c01111576465ee65c2b3e8d5fe0b56c690bc150799029a18062a5d24b6c"
ENGINE={"major":4,"minor":8,"patch":0,"hex":264192,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34","timestamp":0,"string":"4.8-stable (official)"}
REV="18837fd173b2529ee29340345fc80202096f698d"
def read(path):return [json.loads(l) for l in path.read_text().splitlines() if l.strip()]
def verify(folder,headless):
    obs=read(folder/"observations.jsonl");trace=read(folder/"runtime.jsonl")
    def grp(k):return [r["data"] for r in obs if r["kind"]==k]
    setup,=grp("setup"); result,=grp("result")
    assert setup["runtime_revision"]==REV and setup["engine"]==ENGINE and setup["headless"]==headless and setup["diagnostic_only"] and not setup["physical_pose_edited"]
    assert result["checks"]==73 and result["failures"]==0 and not result["art_accepted"]
    rows=grp("tick");prof=grp("tick_profile")
    assert len(rows)==len(prof)==64 and [r["tick"] for r in rows]==[x["actual_game_tick"] for x in prof]==list(range(1,65))
    digest=hashlib.sha256(json.dumps(rows,sort_keys=True,separators=(",",":")).encode()).hexdigest();assert digest==PREFIX,(headless,digest)
    assert all(r["actual_physics_frame"]==p["actual_physics_frame"] and r["actual_process_frame"]==p["actual_process_frame"] for r,p in zip(rows,prof))
    scene,=grp("before_scene");added,=grp("scene_instantiated");ready,=grp("source_ready_profile");launch,=grp("source_launch_profile")
    assert scene["monotonic_usec"]<=added["monotonic_usec"]<=ready["monotonic_usec"]<=launch["monotonic_usec"]<=prof[0]["monotonic_usec"]
    assert all(b["monotonic_usec"]>=a["monotonic_usec"] for a,b in zip(prof,prof[1:]))
    assert trace[0]["event"]=="session_start" and trace[-1]["event"]=="session_end"
    assert len([e for e in trace if e["event"]=="launch"])==1
    pre=grp("actual_pre_draw");post=grp("actual_post_draw")
    frames=result["actual_frames_drawn_delta"]
    assert len(pre)==result["actual_pre_draw_callbacks"] and len(post)==result["actual_post_draw_callbacks"]
    assert result["last"]["actual_engine_frames_drawn"]-scene["actual_engine_frames_drawn"]==frames
    assert len(post)<=len(pre)
    if not headless:
        assert setup["actual_renderer"]=="forward_plus" and setup["actual_driver"]=="vulkan"
        assert any(k in setup["actual_gpu"].lower() for k in ("llvmpipe","lavapipe"))
        assert result["native_viewport_measurement"]
        assert all(not x["actual_render_loop_enabled"] for x in [scene,added,ready,launch]+prof+pre+post+[result["last"]])
        assert all(x["root_taa"] is True and x["root_render_scale"]==1 and x["root_msaa"]==1 for x in [ready,launch]+prof)
        assert frames<=len(pre)<=frames+1
    else:assert not result["native_viewport_measurement"]
    def summary(v):
        assert all(math.isfinite(x) and x>=0 for x in v)
        return {"samples":len(v),"median":statistics.median(v) if v else None,"max":max(v) if v else None}
    matched=[]
    for a,b in zip(pre,post):
        if a["actual_process_frame"]==b["actual_process_frame"] and b["monotonic_usec"]>=a["monotonic_usec"]:matched.append((b["monotonic_usec"]-a["monotonic_usec"])/1000.)
    elapsed=[(b["monotonic_usec"]-a["monotonic_usec"])/1000. for a,b in zip(prof,prof[1:])]
    report={"headless":headless,"actual_gpu":setup["actual_gpu"],"actual_audio_driver":setup["actual_audio_driver"],"actual_64_solver_prefix_sha256":digest,"actual_scene_instantiate_wall_ms":(added["monotonic_usec"]-scene["monotonic_usec"])/1000.,"actual_scene_to_ready_wall_ms":(ready["monotonic_usec"]-scene["monotonic_usec"])/1000.,"actual_scene_to_launch_wall_ms":(launch["monotonic_usec"]-scene["monotonic_usec"])/1000.,"actual_physics_tick_wall_ms":summary(elapsed),"actual_engine_frames_drawn_delta":frames,"actual_pre_draw_callbacks":len(pre),"actual_post_draw_callbacks":len(post),"actual_post_draw_after_launch":sum(x["actual_game_tick"]>=0 for x in post),"actual_post_draw_positive_drawcalls":sum(x["actual_draw_calls"]>0 for x in post),"actual_matched_same_process_callback_wall_ms":summary(matched),"actual_render_setup_cpu_ms":summary([x["actual_setup_cpu_ms"] for x in post]),"actual_root_viewport_cpu_ms":summary([x["actual_viewport_cpu_ms"] for x in post]),"actual_root_viewport_gpu_ms":summary([x["actual_viewport_gpu_ms"] for x in post]),"actual_process_monitor_s":summary([x["actual_process_monitor_s"] for x in prof]),"actual_physics_monitor_s":summary([x["actual_physics_monitor_s"] for x in prof]),"actual_raw_trace_sha256":hashlib.sha256((folder/"runtime.jsonl").read_bytes()).hexdigest(),"actual_raw_observations_sha256":hashlib.sha256((folder/"observations.jsonl").read_bytes()).hexdigest()}
    return rows,report
def main():
    p=argparse.ArgumentParser();p.add_argument("--root",type=Path,required=True); a=p.parse_args()
    try:
        h,hh=verify(a.root/"headless",True);n,nn=verify(a.root/"native",False);assert h==n
        print(json.dumps({"actual_stock_prefix_physics_exact":True,"presentation_requested_disabled_native":True,"actual_render_work_while_disabled_observed":bool(nn["actual_engine_frames_drawn_delta"]),"actual_source_profiling_only":True,"actual_art_acceptance_pending":True,"no_hardware_performance_claim":True,"headless":hh,"native":nn},indent=2))
    except (AssertionError,KeyError,ValueError,OSError,TypeError) as e:
        print(json.dumps({"actual_prefix_qualified":False,"reason":str(e) or type(e).__name__}));return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
