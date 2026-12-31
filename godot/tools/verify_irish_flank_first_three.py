#!/usr/bin/env python3
"""Actual three-route independent comparator. This is not the seven-route overall gate."""
import importlib.util
import pathlib
import json
import math
import sys
root=pathlib.Path(sys.argv[1])
mod_path=pathlib.Path(__file__).with_name("verify_irish_first_run.py")
spec=importlib.util.spec_from_file_location("first_run_actual",mod_path)
first=importlib.util.module_from_spec(spec);spec.loader.exec_module(first)
heads=(-25,0,25)
arms=("stock","positive","negative")
reports={a:{h:first.read_arm(root/a/"routes",h) for h in heads} for a in arms}
def exact_samples(arm,h):
    p=root/arm/"routes"/f"h{h}"
    record=[json.loads(line.split("IRISH_FIRST_RUN_ROUTE ",1)[1]) for line in (p/"run.log").read_text().splitlines() if line.startswith("IRISH_FIRST_RUN_ROUTE ")][0]
    return {"rows":[{k:row[k] for k in ("step","solver_s","game_s","position","velocity","speed_mps","hit_count","score","state","scale")} for row in record["observations"]],"score":record["score"],"ledger":record["ledger"],"save":record["save_after"]}
metrics={}
for h in heads:
    s,p,n=(reports[a][h] for a in arms)
    assert exact_samples("stock",h)==exact_samples("negative",h),(h,"exact ordinary/negative real samples")
    assert s==n,(h,"exact ordinary/negative derived source traces")
    assert s["duration_solver_s"]>=9.9 and p["duration_solver_s"]>=9.9,(h,"both actual routes continue 10s")
    assert len(s["physical_hit_ids"])>=2 and len(p["physical_hit_ids"])>=2,(h,"genuine multiple solver hits")
    assert s["physical_hit_ids"]==p["physical_hit_ids"],(h,"original direct solver target identities")
    assert s["all_hit_ids"]==p["all_hit_ids"] and s["score"]==p["score"],(h,"original actual score and hit identities")
    assert s["save_after"]==p["save_after"],(h,"actual save parity")
    assert all(abs(a-b)<=.05 for a,b in zip(s["physical_hit_times_s"],p["physical_hit_times_s"])),(h,"original genuine physical contact timing")
    assert p["physical_hit_times_s"][0]<=(2.5 if h==0 else 4.0),(h,"early original physical hit")
    assert not any("IrishFlankWoodland_" in k for k in p["all_hit_ids"]),(h,"no early new tree obstacle")
    dist=math.dist(s["end_position"],p["end_position"])
    assert dist<=.5,(h,"unchanged opening route endpoints")
    if h==0:
        assert p["physical_hit_ids"][0]=="B0-STARTER-02" and p["first_cinematic"] is not None and p["material_fx_count"]>0,"same actual default cinematic/material/source hit"
    metrics[str(h)]={"contacts":p["physical_hit_ids"],"times_s":p["physical_hit_times_s"],"score":p["score"],"duration_s":p["duration_solver_s"],"endpoint_delta_m":dist,"exact_positive_samples":exact_samples("stock",h)==exact_samples("positive",h)}
print(json.dumps({"three_route_pass":True,"not_seven_route_qualification":True,"stock_negative_exact":True,"positive_original_contacts_and_score":True,"routes":metrics},indent=2))
