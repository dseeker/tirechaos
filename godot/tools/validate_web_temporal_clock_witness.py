"""Passive actual engine callback record; no surrogate for strict raster gates."""
import math
from validate_web_temporal_review import require

def finite(v):return type(v) in (float,int) and math.isfinite(v)

def validate_clock(raw,launch,contact):
    require(type(raw) is dict and raw.get("actual_read_only") is True and raw.get("solver_bound")==900 and raw.get("process_bound")==900 and raw.get("callback_process_priority")==1000 and raw.get("callback_physics_priority")==1000,"actual explicit read-only callback clock")
    solver=raw["solver_rows"]; process=raw["process_rows"]
    require(type(solver) is list and type(process) is list and len(solver)==900 and 1<=len(process)<=900,"actual bounded launch-local clock witness")
    require([r["tick"] for r in solver]==list(range(1,901)),"actual ordered solver ticks; no missing or resampled")
    for mode,rows in (("solver",solver),("process",process)):
        previous=None
        for row in rows:
            require(type(row) is dict and type(row["cine_active"]) is bool and type(row["cine_trigger"]) is str,"actual cinematic phase")
            require(all(finite(row[k]) for k in ("actual_callback_delta","engine_time_scale","engine_process_delta","engine_physics_delta","cine_elapsed","cine_factor","scene_time","cine_clock_usec")),"actual finite callback deltas and cinematic clock")
            require(row["actual_callback_delta"]>0 and 0<row["engine_time_scale"]<=1 and 0<=row["cine_elapsed"]<=4 and .29<=row["cine_factor"]<=1,"actual callback clock bounds")
            require(all(type(row[k]) is int for k in ("tick","physics_frame","process_frame","score","hits")) and row["physics_frame"]==launch["physics_frame"]+row["tick"],"actual launch-local physics identity")
            require(all(type(row[k]) is list and len(row[k])==3 and all(finite(v) for v in row[k]) for k in ("position","velocity")),"actual body witness")
            now=row["physics_frame"] if mode=="solver" else row["process_frame"]
            require(previous is None or now>previous,"actual chronological callback identity");previous=now
    events=raw["events"]
    require(type(events) is list and 1<=len(events)<=64,"actual bounded event record")
    for name in ("first_hit","first_carton","first_audio"):
        expected=contact[name]
        require(any(all(event.get(k)==expected[k] for k in ("kind","tick","run_id","physics_frame","process_frame","data")) for event in events),"actual first-contact callback event identity")
    return {"actual_callback_clock_verified":True,"solver_rows":len(solver),"process_rows":len(process),"first_hit_tick":contact["first_hit"]["tick"],"actual_time_scale_min":min(r["engine_time_scale"] for r in solver),"actual_time_scale_max":max(r["engine_time_scale"] for r in solver),"diagnostic_only":True}
