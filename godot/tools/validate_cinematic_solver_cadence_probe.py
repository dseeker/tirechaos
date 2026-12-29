"""Actual isolated physics fixture comparator; not a game route/quality gate."""
import argparse,hashlib,json,math
from pathlib import Path
FPS=(30,60,120)
MODES=("display-write","physics-write","presentation-1x")
STEPS=720

def need(ok,label):
    if not ok:raise ValueError(label)

def actual(data,mode):
    need(data["actual_fixture_only"] is True and data["mode"]==mode and data["physics_hz"]==120,"actual isolated fixture identity")
    version=data["version"]
    need((version["major"],version["minor"],version["patch"],version["status"],version["build"],version["hash"])==(4,8,0,"stable","official","6b1d9928daae3867beddb1110a99468b4b09cf34"),"actual exact engine")
    rows=data["input_rows"]; body=data["body_rows"]; process=data["process_rows"]
    need(len(rows)==STEPS and [r["tick"] for r in rows]==list(range(STEPS)),"actual ordered physics callbacks")
    need(len(body)>=STEPS-1 and len(body)<=STEPS and [r["tick"] for r in body] in (list(range(STEPS)),list(range(1,STEPS))),"actual ordered solver body callbacks; initial engine warmup may precede fixture anchor")
    need(len(process)>0,"actual process cadence")
    for r in rows:
        need(math.isfinite(r["actual_callback_delta"]) and r["actual_callback_delta"]>0,"actual callback delta")
        need(.29<=r["desired_factor"]<=1 and .29<=r["reported_scale_before"]<=1 and .29<=r["reported_scale_after"]<=1,"observed scale bounds")
    for r in body:
        need(math.isfinite(r["actual_step"]) and r["actual_step"]>0,"actual direct solver step")
        need(all(math.isfinite(v) for v in r["body"]["origin"]+r["velocity"]+r["angular_velocity"]),"actual finite physical state")
    return rows,{r["tick"]:r for r in body},process

def physical(row):
    return {k:row[k] for k in ("body","velocity","angular_velocity","contacts","actual_step")}

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--root",type=Path,required=True);p.add_argument("--out",type=Path,required=True)
    a=p.parse_args();results={}
    for mode in MODES:
        data={fps:actual(json.loads((a.root/f"{mode}-{fps}.json").read_text()),mode) for fps in FPS}
        base=data[120];out={}
        for fps,(rows,body,process) in data.items():
            shared=sorted(set(base[1])&set(body))
            need(shared in (list(range(STEPS)),list(range(1,STEPS))),"all exact shared solver ticks, no best-match alignment")
            changed=[tick for tick in shared if physical(base[1][tick])!=physical(body[tick])]
            cached=[];group={}
            for r in rows:group.setdefault(r["process_frame"],[]).append(r)
            for batch in group.values():
                if len(batch)>1 and len({r["actual_callback_delta"] for r in batch})==1 and len({r["reported_scale_after"] for r in batch})>1:
                    cached.append([r["tick"] for r in batch])
            out[str(fps)]={"actual_solver_ticks":len(shared),"actual_different_physical_ticks":len(changed),"first_different_tick":changed[0] if changed else None,"actual_cached_scale_batches":cached,"actual_process_callbacks":len(process),"physical_sha256":hashlib.sha256(json.dumps([physical(body[t]) for t in shared],separators=(",",":"),sort_keys=True).encode()).hexdigest()}
        results[mode]=out
    ok=all(row["actual_different_physical_ticks"]==0 for row in results["presentation-1x"].values())
    cache=any(row["actual_cached_scale_batches"] for fps,row in results["physics-write"].items() if fps!="120")
    physics_divergence=any(row["actual_different_physical_ticks"]>0 for row in results["physics-write"].values())
    display_divergence=any(row["actual_different_physical_ticks"]>0 for row in results["display-write"].values())
    answer={"actual_fixture_only":True,"actual_gameplay_qualified":False,"actual_camera_slowmotion_qualified":False,"actual_presentation_one_x_solver_control_exact":ok,"actual_engine_batch_cache_exercised":cache,"actual_physics_write_cadence_diverged":physics_divergence,"actual_display_write_cadence_diverged":display_divergence,"results":results}
    a.out.write_text(json.dumps(answer,indent=2)+"\n")
    raise SystemExit(0 if ok and cache and physics_divergence and display_divergence else 1)

if __name__=="__main__":main()
