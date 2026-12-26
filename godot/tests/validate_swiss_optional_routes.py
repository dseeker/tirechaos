#!/usr/bin/env python3
"""Independent actual Swiss optional route trace: two long routes and legitimate short rest."""
import json
import math
import sys
from pathlib import Path

EXPECTED=[("TRUE SUMMIT 2841m",225.0),("SOUTHWEST RIDGE",120.0),("SOUTHWEST RIDGE",135.0)]
rows=[json.loads(line) for line in Path(sys.argv[1]).read_text().splitlines() if line.strip()]
assert rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end"
assert all(r["seq"]==i for i,r in enumerate(rows,1))
launches=[r for r in rows if r["event"]=="launch"]
assert len(launches)==3
results=[]
def finite_vec(p):
    assert isinstance(p,list) and len(p)==3 and all(math.isfinite(x) for x in p)
    return p
for i,launch in enumerate(launches):
    d=launch["data"];trial=launch["trial"]
    assert (d["release_site"],d["heading"])==EXPECTED[i] and d["id"]=="suv" and abs(d["speed_mps"]-14)<.001
    assert 18.9<d["mass_kg"]<19.2
    assert trial not in [r["trial"] for r in results]
    p0=finite_vec(d["release_position"]);previous=p0
    score=0;hits=set();sample_count=0;sampled_path=0.;last_path=0.;terminal=None;result=None
    for row in rows:
        if row["trial"]!=trial or row["seq"]<launch["seq"]:continue
        event,data=row["event"],row["data"]
        if event=="physical_target_hit":
            assert terminal is None and data["id"] not in hits and data["normal_impulse_ns"]>0
            hits.add(data["id"]);score+=data["base_points"];assert score==data["score"]
        elif event=="ledger_reward":
            assert terminal is None and data["points"]>0
            score+=data["points"];assert score==data["score"]
        elif event=="sample":
            assert terminal is None
            p=finite_vec(data["position"]);finite_vec(data["velocity"])
            assert data["active_terrain_tiles"]<=14
            assert data["path_m"]>=last_path
            last_path=data["path_m"];sampled_path+=math.dist(previous,p);previous=p;sample_count+=1
        elif event=="run_complete":
            assert terminal is None and data["reason"]=="RUN COMPLETE"
            assert data["score"]==score and data["hits"]==len(hits)
            terminal=data
            motion=data["final_motion"];p1=finite_vec(motion["position"])
            sampled_path+=math.dist(previous,p1)
            assert motion["rest_seconds"]>=2 and motion["rest_drift_m"]<=.08
            assert motion["linear_mps"]<=.18 and motion["rim_mps"]<=.18
            assert motion["supported"] or motion["sleeping"]
            assert data["path_m"]>=sampled_path-.05 and data["path_m"]>=last_path
            assert sample_count>100 and len(hits)>0
        elif event=="career_attempt_result":
            assert terminal is not None and result is None
            result=data
            assert data["score"]==score and data["hits"]==len(hits)
            assert data["attempt"]["stage"]==4 and data["attempt"]["tire_id"]=="suv"
    assert terminal is not None and result is not None
    true_path=terminal["path_m"];end=finite_vec(terminal["final_motion"]["position"]);drop=p0[1]-end[1]
    long_pass=true_path>500 and drop>100 and result["passed"] is True and result["stars"]>=1 and score>=3400 and len(hits)>=result["hit_goal"]
    short_rest=100<true_path<500 and drop>20 and result["passed"] is False and (score<3400 or len(hits)<result["hit_goal"])
    if i==0:assert true_path>500 and drop>100
    results.append({"trial":trial,"heading":d["heading"],"path_m":true_path,"sampled_geometric_path_m":sampled_path,
                    "drop_m":drop,"hits":len(hits),"score":score,"career_pass":result["passed"],"long_pass":long_pass,"short_rest":short_rest,"end":end,
                    "physical_rest":terminal["final_motion"]})
assert (results[1]["long_pass"] and results[2]["short_rest"]) or (results[2]["long_pass"] and results[1]["short_rest"])
assert math.dist([results[0]["end"][0],results[0]["end"][2]],[results[1]["end"][0],results[1]["end"][2]])>500
assert math.dist([results[1]["end"][0],results[1]["end"][2]],[results[2]["end"][0],results[2]["end"][2]])>100
print(json.dumps(results,indent=2))
print("Verified independent Swiss optional route score, sample path, authentic physical rest and distinct route/career outcome invariants.")
