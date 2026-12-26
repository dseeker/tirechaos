#!/usr/bin/env python3
"""Fail closed unless every exact native suite ran and passed exactly once."""
from pathlib import Path
import argparse
import json
import math
import re
from run_campaign_qa import SUMMARY_SCHEMA, SUITES, registry_digest, select_suites

def require(condition, message):
    # Explicit checks remain enforced with Python -O.
    if not condition:
        raise ValueError(message)

def valid_count(value, minimum=0):
    return type(value) is int and value>=minimum

def valid_seconds(value):
    return type(value) in (float,int) and math.isfinite(value) and value>=0

def validate(summaries, source_commit, shard_count):
    require(bool(re.fullmatch(r"[a-f0-9]{40}",source_commit)), "Invalid expected source SHA")
    require(1<=shard_count<=len(SUITES), "Invalid shard count")
    require(len(summaries)==shard_count, "Missing or unexpected shard summary")
    registry=registry_digest()
    seen_shards=set()
    results_by_name={}
    for summary in summaries:
        require(isinstance(summary,dict),"Malformed shard summary")
        index=summary.get("shard_index")
        require(valid_count(index,1) and index<=shard_count and index not in seen_shards,
                "Invalid or duplicate shard index")
        seen_shards.add(index)
        require(summary.get("schema")==SUMMARY_SCHEMA and summary.get("selection")=="shard",
                f"Shard {index} is not a complete registry shard")
        require(summary.get("shard_count")==shard_count,"Mismatched shard count")
        require(summary.get("source_commit")==source_commit,"Stale or wrong source commit")
        require(summary.get("registry_sha256")==registry,"Mismatched registry or suite arguments")
        expected=[s[0] for s in select_suites(shard=(index,shard_count))]
        results=summary.get("results")
        require(isinstance(results,list) and all(isinstance(r,dict) for r in results),"Malformed suite results")
        require([r.get("suite") for r in results]==expected,f"Missing, duplicate, reordered, or unexpected suite in shard {index}")
        require(summary.get("suites")==summary.get("passed")==len(expected),f"Failed or incomplete shard {index}")
        for result in results:
            name=result["suite"]
            require(name not in results_by_name and result.get("status")=="pass",f"Duplicate or failed suite {name}")
            require(valid_count(result.get("assertions"),1),f"No real assertions for {name}")
            require(valid_count(result.get("trace_validations")),f"Invalid validation count for {name}")
            require(valid_seconds(result.get("seconds")),f"Invalid runtime for {name}")
            results_by_name[name]=result
        require(summary.get("assertions")==sum(r["assertions"] for r in results),"Shard assertion total mismatch")
        require(summary.get("trace_validations")==sum(r["trace_validations"] for r in results),"Shard validation total mismatch")
    expected_names=[s[0] for s in SUITES]
    require(set(results_by_name)==set(expected_names) and len(results_by_name)==len(expected_names),
            "Manifest does not cover every native suite")
    results=[results_by_name[name] for name in expected_names]
    return {"schema":SUMMARY_SCHEMA,"source_commit":source_commit,"registry_sha256":registry,
            "selection":"complete_sharded_registry","shard_count":shard_count,"suites":len(results),
            "passed":len(results),"assertions":sum(r["assertions"] for r in results),
            "trace_validations":sum(r["trace_validations"] for r in results),"results":results}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dir",required=True,type=Path,help="Directory containing downloaded per-shard summaries")
    parser.add_argument("--commit",required=True)
    parser.add_argument("--shards",required=True,type=int)
    parser.add_argument("--out",required=True,type=Path)
    args=parser.parse_args()
    summaries=[json.loads(path.read_text()) for path in sorted(args.dir.rglob("summary.json"))]
    merged=validate(summaries,args.commit,args.shards)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(merged,indent=2)+"\n")
    print(f"PASS exact native registry {merged['passed']}/{merged['suites']} suites, {merged['assertions']} assertions, {merged['trace_validations']} validations, {args.shards} shards, commit {args.commit}")

if __name__=="__main__":
    main()
