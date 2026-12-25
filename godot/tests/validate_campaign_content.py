#!/usr/bin/env python3
"""Check campaign power-up and skill JSONL against actual emitted outcomes."""
import argparse
import collections
import json
import math

p=argparse.ArgumentParser()
p.add_argument("trace")
p.add_argument("--feature-probe",action="store_true")
a=p.parse_args()
rows=[json.loads(line) for line in open(a.trace,encoding="utf-8") if line.strip()]
assert rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end"
counts=collections.Counter()
power_seen=set()
stage_stock=set()
stage_gates=set()
ramp_contact=set()
ricochet={}
ghost={}
slows={}
stage=None
for row in rows:
    e,d,trial=row["event"],row["data"],row["trial"]
    counts[e]+=1
    if e=="stage_loaded":
        stage=d["biome"]
        stage_stock=set()
        stage_gates=set()
    elif e=="powerup_used":
        key="SIZE MUTATOR" if d["power"].startswith("SIZE MUTATOR") else d["power"]
        assert key not in stage_stock and trial not in power_seen
        stage_stock.add(key)
        power_seen.add(trial)
        assert d["stock_left"]==0 and d["stage_uses"]==len(stage_stock)
    elif e=="cluster_launch":
        assert trial in power_seen and d["count"]==3 and d["companions"]==2
    elif e=="size_mutator":
        assert trial in power_seen and d["scale"] in [0.62,1.65] and d["mass_kg"]>0 and d["radius"]>0 and d["width"]>0
    elif e=="power_time_slow_enter":
        assert trial in power_seen and d["duration_real_s"]==5 and d["factor"]==0.35
        slows[trial]=True
    elif e=="power_time_slow_exit":
        assert trial in slows
        assert 0<d["duration_real_s"]<=5.00001
        if d.get("reason")!="run_ended":assert abs(d["duration_real_s"]-5)<1e-4
        del slows[trial]
    elif e=="magnet_force":
        assert trial in power_seen and 0.7<=d["distance"]<=11 and d["mass_kg"]>0
        assert math.isclose(math.sqrt(sum(v*v for v in d["force"])),d["force_n"],rel_tol=1e-5)
    elif e=="ghost_pass":
        assert trial in power_seen and trial not in ghost
        ghost[trial]=d["body"]
        assert d["remaining"]==0
    elif e=="ghost_restored":
        assert ghost[trial]==d["body"]
        del ghost[trial]
    elif e=="score" and trial in ghost:
        assert d["target"]!=ghost[trial],"phased target scored during ghost"
    elif e=="trick_gate":
        assert d["id"] not in stage_gates and d["clearance_m"]>=0 and d["speed_mps"]>3
        stage_gates.add(d["id"])
    elif e=="ramp_contact":
        ramp_contact.add(trial)
    elif e=="trick_ramp":
        assert trial in ramp_contact and d["clearance_m"]>0.7 and d["speed_mps"]>3
    elif e=="ricochet_armed":
        assert d["angle_deg"]>=20
        ricochet[trial]=True
    elif e=="trick_ricochet":
        assert ricochet.get(trial) and 0<=d["seconds_after_wall"]<=2.5
        del ricochet[trial]
    elif e=="release_timing":
        assert 0<=d["phase"]<=1 and d["perfect"]==(d["error"]<=0.075)
    elif e=="mission_result":
        expected=[d["target_hits"]>=3 and d["powerups"]==0,d["tricks"]>=1,d["jumps"]>=2,not d["lava_exposed"] and d["distance"]>=65,d["skips"]>=2,d["speed_kmh"]>=80 and d["distance"]>=95][stage]
        assert d["complete"]==expected
if a.feature_probe:
    for event in ["cluster_launch","cluster_contact","size_mutator","power_time_slow_enter","power_time_slow_exit","magnet_force","ghost_pass","ghost_restored","trick_gate","trick_ramp","trick_ricochet","release_timing","mission_result"]:
        assert counts[event]>0,event
print(json.dumps(counts,indent=2))
print("All power-up capacity, physics event, timing, ghost, skill and mission invariants passed.")
