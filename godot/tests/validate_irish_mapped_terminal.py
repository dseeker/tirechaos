#!/usr/bin/env python3
"""Independent validator of a real clean mapped Irish single release trace."""
import argparse,json,math,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
from test_web import validate_terminal
def only(rows,event):
    matches=[r for r in rows if r["event"]==event]
    assert len(matches)==1, f"{event}: expected one actual event, got {len(matches)}"
    return matches[0]
def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("trace",type=Path);parser.add_argument("--require-sleeping",action="store_true",help="additional native Jolt sleep requirement for a known sleeping route");args=parser.parse_args()
    rows=[json.loads(line) for line in args.trace.read_text().splitlines() if line.strip()]
    assert rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end","incomplete actual trace"
    assert all(r["seq"]==i for i,r in enumerate(rows,1)),"noncontiguous event sequence"
    assert rows[0]["data"]["physics_hz"]==120
    loadout=only(rows,"career_launch_loadout");launch=only(rows,"launch");finish=only(rows,"run_complete")
    result=only(rows,"career_attempt_result");countdown=only(rows,"career_auto_countdown")
    assert loadout["seq"]<launch["seq"]<finish["seq"]<result["seq"]<countdown["seq"]
    l=launch["data"];setup=loadout["data"];term=finish["data"];motion=term["final_motion"];r=result["data"]
    assert l["stage"]==0 and l["career_mode"]==0 and l["career_tire_id"]=="child_bike"
    assert not l["career_ability_id"] and setup["stage_score"]==setup["stage_hit_count"]==0
    assert abs(setup["tire_mass_kg"]-.36)<1e-5 and abs(l["speed"]-13.)<.02
    assert abs(math.degrees(l["aim"])+90.-207.734516)<.15
    print("PASS clean normal career, legal authored default mapped heading and 360g tire")
    samples=[x["data"] for x in rows if x["event"]=="sample" and launch["seq"]<x["seq"]<finish["seq"]]
    assert samples and samples[-1]["time"]>=180 and term["path_length"]>=120
    assert all(math.isfinite(v) for s in samples for v in s["position"]+s["velocity"])
    assert term["path_length"]>=term["distance"] and term["distance"]>=122
    assert term["reason"]=="RUN COMPLETE" and motion["regional_map"] and not motion["outside_map"]
    assert motion["map_boundary_policy"]=="regional_absolute_floor"
    assert motion["physical_bounds"]==[-2642.,238.,-270.,2610.]
    x,y,z=motion["position"]
    assert -2642<=x<=238 and -270<=z<=2610 and y>=-35 and math.isfinite(motion["ground_y"])
    # Match the deliberate RunRestDetector physical contract: genuine
    # supported low-drift rest can occur before Jolt marks an awake body
    # sleeping. Keep the stronger terminal speed/rim cap and independently
    # corroborate the actual final 1.8+ s sampled pose envelope.
    assert motion["supported"] and motion["rest_seconds"]>=2.
    assert type(motion["sleeping"]) is bool
    if args.require_sleeping:assert motion["sleeping"]
    assert motion["linear_mps"]<=.05 and motion["rim_mps"]<=.05 and motion["rest_drift_m"]<=.08001
    tail=[s for s in samples if s["time"]>=samples[-1]["time"]-2.0+.1-1e-6]
    assert len(tail)>=19 and tail[-1]["time"]-tail[0]["time"]>=1.8-1e-6
    assert max(math.dist(s["position"],motion["position"]) for s in tail)<=.08001
    assert max(math.dist(s["velocity"],(0.,0.,0.)) for s in tail)<=.18
    assert math.dist(tail[-1]["position"],motion["position"])<=.01801
    # Child-bike actual carcass radius on this gentle in-bounds route.
    assert abs(y-motion["ground_y"]-.2075)<=.025
    print("PASS actual terrain support and sustained low displacement/velocity, native sleeping =",motion["sleeping"])
    active={"physical_bounds":[-2642.,238.,-270.,2610.],"regional_map":True,"map_boundary_policy":"regional_absolute_floor","biome":0}
    validate_terminal({"run_id":finish["trial"],"data":term},{"run_id":countdown["trial"],"data":countdown["data"]},active)
    print("PASS continuous long real path and supported in-bounds terminal, no forced finish")
    contacts=[x for x in rows if x["event"]=="career_hit" and launch["seq"]<x["seq"]<finish["seq"]]
    targets={x["data"]["target"] for x in contacts}
    assert len(contacts)==len(targets)>=2
    for i,contact in enumerate(contacts,1):
        d=contact["data"]
        assert d["unique_hits"]==i and d["hit_goal"]==3 and d["evidence_type"]=="solver_manifold"
        assert math.isfinite(d["evidence_ns"]) and d["evidence_ns"]>0
    assert r["hits"]==len(targets) and r["hit_goal"]==3 and set(r["challenge_metrics"]["hit_ids"])==targets
    print("PASS actual unique physical contacts agree with earned hit ledger")
    assert motion["distance_bonus_cap_m"]==122.
    assert motion["score_distance_m"]==min(term["distance"],122.)
    assert term["bonus"]==int(motion["score_distance_m"]*2)
    assert r["score"]==term["stage_score"]==countdown["data"]["score"]
    assert r["passed"]==(r["score"]>=1100 and r["hits"]>=3)
    assert countdown["data"]["passed"]==r["passed"] and countdown["data"]["hits"]==r["hits"]
    if not r["passed"]:assert not r["tires"] and not r["abilities"] and r["stars"]==0
    print("PASS intact score cap and career clearance gate; recorded actual pass =",r["passed"])
    print("IRISH MAPPED TERMINAL",json.dumps({"time_s":samples[-1]["time"],"path_m":term["path_length"],"score":r["score"],"hits":r["hits"],"passed":r["passed"],"rest":motion},sort_keys=True))
    return 0
if __name__=="__main__":raise SystemExit(main())
