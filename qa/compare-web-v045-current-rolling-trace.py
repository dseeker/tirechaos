#!/usr/bin/env python3
"""Read-only detailed actual exact public/current default-off trace comparison."""
import argparse
import hashlib
import json
from pathlib import Path

BASE="a03888ca39db3a1d408dfcca55c02ece1f3dced8"
CURRENT="612daaf40c5c8f8d6bd3bc84987c8774beb1795e"
GROUPS={
    "body":("tire","contacts"),
    "camera":("camera",),
    "simulation":("state","tick","run_id","shots","scene_time","time_scale","physics_frame","process_frame","world_life_clock"),
    "route":("distance","total_path","score","impact_count"),
    "shadow":("legacy_shadow",),
    "legacy_physical":("legacy_physical",),
}


def raw(path,source,fixture_sha):
    b=path.read_bytes();r=json.loads(b)
    assert r["source_sha"]==source and r["fixture_sha256"]==fixture_sha
    assert len(r["rows"])==r["frames"] and [x["index"] for x in r["rows"]]==list(range(len(r["rows"])))
    return r,hashlib.sha256(b).hexdigest()


def first_different(a,b,fields):
    for i,(x,y) in enumerate(zip(a,b)):
        changed=[k for k in fields if x[k]!=y[k]]
        if changed:
            return {"index":i,"baseline_tick":x["tick"],"current_tick":y["tick"],"fields":changed,
                    "baseline":{k:x[k] for k in changed},"current":{k:y[k] for k in changed}}
    if len(a)!=len(b):return {"index":min(len(a),len(b)),"different_lengths":[len(a),len(b)]}
    return None


def main():
    p=argparse.ArgumentParser()
    p.add_argument("--baseline",required=True,type=Path);p.add_argument("--current",required=True,type=Path)
    p.add_argument("--fixture",required=True,type=Path);p.add_argument("--out",required=True,type=Path)
    a=p.parse_args();fixture_sha=hashlib.sha256(a.fixture.read_bytes()).hexdigest()
    stock,stock_sha=raw(a.baseline,BASE,fixture_sha);current,current_sha=raw(a.current,CURRENT,fixture_sha)
    setup_fields=sorted((set(stock["setup"])|set(current["setup"]))-{"has_optional_shape_property","targets"})
    setup_differences=[k for k in setup_fields if stock["setup"].get(k)!=current["setup"].get(k)]
    targets_equal=stock["setup"]["targets"]["sha256"]==current["setup"]["targets"]["sha256"]
    launch_differences=[k for k in stock["launch"] if stock["launch"][k]!=current["launch"].get(k)]
    first={name:first_different(stock["rows"],current["rows"],fields) for name,fields in GROUPS.items()}
    same=not setup_differences and targets_equal and not launch_differences and all(v is None for v in first.values())
    original_gates=all(r["checks"]==4 and r["failures"]==0 and r["frames"]==1020 for r in (stock,current))
    result={"diagnostic_only":True,"fixture_sha256":fixture_sha,"baseline_raw_sha256":stock_sha,"current_raw_sha256":current_sha,
        "baseline_setup_differences":setup_differences,"target_registry_equal":targets_equal,"launch_differences":launch_differences,
        "first_divergence":first,"actual_exact_row_parity":same,"both_original_gates_pass":original_gates,
        "baseline":{k:stock[k] for k in ("legacy_physical_sha256","legacy_shadow_sha256","visible","frames","distance","actual_displacement_m","score","hits","checks","failures")},
        "current":{k:current[k] for k in ("legacy_physical_sha256","legacy_shadow_sha256","visible","frames","distance","actual_displacement_m","score","hits","checks","failures")},
        "note":"Actual one-shot paired source diagnosis only; original current stock RED preserved. No threshold change, current visual or production acceptance."}
    a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(result,indent=2))
    print(json.dumps({k:v for k,v in result.items() if k!="first_divergence"},indent=2))
    print("first divergence", {k:(None if v is None else v["index"]) for k,v in first.items()})
    raise SystemExit(0 if same and original_gates else 1)

if __name__=="__main__":
    main()
