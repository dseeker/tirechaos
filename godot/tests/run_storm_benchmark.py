#!/usr/bin/env python3
"""Sequential real Godot headless storm benchmarks, isolated per case.
No FPS claims. Each case must achieve its actual game terminal or reports
an incomplete/failed benchmark with remaining diagnostic traces.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import subprocess
import time

ROOT=Path(__file__).resolve().parents[1]
CASES={
    "factory100": ["--storm-count=100"],
    "factory300": ["--storm-count=300"],
    "factory500": ["--storm-count=500"],
    "summit_stock100": ["--storm-map=2","--storm-count=100","--avalanche-summit-run","--storm-benchmark-horizon=360"],
    "summit_stock100_legacy_height": ["--storm-map=2","--storm-count=100","--avalanche-summit-run","--storm-benchmark-legacy-height","--storm-benchmark-horizon=360"],
    "summit_child100": ["--storm-map=2","--storm-count=100","--avalanche-summit-run","--storm-tire=child_bike","--storm-benchmark-horizon=360"],
    "summit_ultra100": ["--storm-map=2","--storm-count=100","--avalanche-summit-run","--dev-all-tires","--storm-tire=ultra_mining_truck","--storm-benchmark-horizon=360"],
    "factory_ultra100": ["--storm-count=100","--dev-all-tires","--storm-tire=ultra_mining_truck"],
}

def quantiles(xs):
    if not xs: return {"samples":0}
    import math
    xs=sorted(xs); n=len(xs)
    return {"samples":n,"min":xs[0],"median":xs[max(0,math.ceil(n*.5)-1)],"p95":xs[max(0,math.ceil(n*.95)-1)],"max":xs[-1]}

def trace_summary(path):
    hits=[]; times=[]; barrels=[]; sample_count=0; invalid=[]; malformed=0; rest=None
    if not path.is_file():return {"missing_trace":True}
    with path.open() as f:
        for line in f:
            try: row=json.loads(line)
            except json.JSONDecodeError:malformed+=1; continue
            event=row.get("event"); data=row.get("data",{})
            if event=="target_hit":
                hits.append(data);times.append(row.get("physics_tick",0))
            elif event=="barrel_impact_verified":barrels.append(data)
            elif event=="storm_sample":sample_count+=1
            elif event=="storm_supported_rest":rest=data
            elif event in ["invalid_body","invalid_prop_body"]:invalid.append(row)
    return {"target_hit_events":len(hits),"unique_target_ids":len({x.get("target") for x in hits}),
            "direct_hits":sum(bool(x.get("direct")) for x in hits),
            "chain_hits":sum(not bool(x.get("direct")) for x in hits),
            "hit_speed_mps":quantiles([float(x["speed"]) for x in hits if "speed" in x]),
            "barrel_approach_speed_mps":quantiles([float(x["approach_speed"]) for x in barrels if "approach_speed" in x]),
            "target_points_total":sum(int(x.get("points",0)) for x in hits),
            "storm_samples":sample_count,"invalid_bodies":len(invalid),"malformed_trace_lines":malformed,"supported_rest_terminal_witness":rest}

def run_case(name,args,out):
    d=out/name; d.mkdir(parents=True,exist_ok=False)
    local=d/"data";local.mkdir()
    trace=d/"storm.jsonl";log=d/"run.log"
    env=os.environ.copy();env["XDG_DATA_HOME"]=str(local)
    env["XDG_CONFIG_HOME"]=str(d/"config");env["XDG_CACHE_HOME"]=str(d/"cache")
    Path(env["XDG_CONFIG_HOME"]).mkdir();Path(env["XDG_CACHE_HOME"]).mkdir()
    cmd=[args.godot,"--headless","--path",str(ROOT),"--fixed-fps","120","--disable-render-loop","--script","tests/avalanche_benchmark_qa.gd","--",f"--trace={trace}",*CASES[name]]
    if args.supported_rest:cmd.append("--storm-supported-rest")
    if args.legacy_rest:cmd.append("--storm-legacy-rest")
    start=time.monotonic();timed_out=False
    with log.open("w") as f:
        try: rc=subprocess.run(cmd,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,timeout=args.timeout).returncode
        except subprocess.TimeoutExpired: rc=124;timed_out=True
    actual=None;last=None
    for line in log.read_text(errors="replace").splitlines():
        if line.startswith("STORM BENCHMARK "):
            try:actual=json.loads(line.removeprefix("STORM BENCHMARK "))
            except json.JSONDecodeError:pass
        elif line.startswith("BENCH LIVE "):
            try:last=json.loads(line.removeprefix("BENCH LIVE "))
            except json.JSONDecodeError:pass
    evidence=trace_summary(trace)
    trace_valid=False
    if actual and actual.get("natural_terminal"):
        reported=actual.get("result",{})
        trace_valid=(evidence.get("target_hit_events")==reported.get("hits")
                     and evidence.get("unique_target_ids")==reported.get("hits")
                     and evidence.get("target_points_total")==reported.get("base")
                     and evidence.get("invalid_bodies")==0 and evidence.get("malformed_trace_lines")==0
                     and (evidence.get("supported_rest_terminal_witness") is None if args.legacy_rest else evidence.get("supported_rest_terminal_witness") is not None))
    output={"case":name,"argv":cmd,"exit_code":rc,"timeout":timed_out,"process_wall_seconds":time.monotonic()-start,
            "actual":actual,"last_live_sample":last,"trace":evidence,"trace_matches_terminal":trace_valid}
    (d/"summary.json").write_text(json.dumps(output,indent=2)+"\n")
    print(json.dumps(output),flush=True)
    return output

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot",default="godot")
    p.add_argument("--out",required=True,type=Path)
    p.add_argument("--case",nargs="+",choices=CASES,default=["factory100","factory300","factory500","summit_ultra100","summit_child100"])
    p.add_argument("--timeout",type=int,default=360,help="wall seconds per isolated game run")
    rest=p.add_mutually_exclusive_group()
    rest.add_argument("--supported-rest",action="store_true",help="explicit supported physical pose witness (normal default)")
    rest.add_argument("--legacy-rest",action="store_true",help="previous threshold-only rest for matched A/B comparisons")
    args=p.parse_args();out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    summaries=[]
    for name in args.case:summaries.append(run_case(name,args,out))
    (out/"matrix-summary.json").write_text(json.dumps(summaries,indent=2)+"\n")
    return 0 if all(x["exit_code"]==0 and x["actual"] and x["actual"]["natural_terminal"] and x["trace_matches_terminal"] for x in summaries) else 2
if __name__=="__main__":raise SystemExit(main())
