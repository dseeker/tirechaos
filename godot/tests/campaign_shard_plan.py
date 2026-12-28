"""Strict, explicit optional current-native-registry partition; defaults unchanged."""
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path

MAX_PLAN_BYTES=64*1024
PLAN_SCHEMA=1

def _require(ok,message):
    if not ok:
        raise ValueError(message)

def _unique_pairs(pairs):
    row={}
    for key,value in pairs:
        _require(key not in row,"Duplicate JSON key in shard plan")
        row[key]=value
    return row

def _reject_constant(_value):
    raise ValueError("Nonfinite JSON value in shard plan")

@dataclass(frozen=True)
class ShardPlan:
    registry_sha256:str
    shard_count:int
    workers_per_shard:int
    assignments:tuple
    sha256:str

def validate_plan(data,registry,names):
    _require(type(data) is dict and set(data)=={"schema","registry_sha256","shard_count","workers_per_shard","assignments"},"Invalid shard plan schema/fields")
    _require(type(data["schema"]) is int and data["schema"]==PLAN_SCHEMA,"Invalid shard plan schema version")
    _require(type(data["registry_sha256"]) is str and data["registry_sha256"]==registry,"Stale shard plan: exact registry digest mismatch")
    _require(type(data["shard_count"]) is int and data["shard_count"]==4,"Shard plan requires exactly four shards")
    _require(type(data["workers_per_shard"]) is int and data["workers_per_shard"]==3,"Shard plan requires exactly three workers per shard")
    _require(names and len(set(names))==len(names),"Empty or duplicate suite registry")
    assignments=data["assignments"]
    _require(type(assignments) is list and len(assignments)==4,"Invalid shard plan assignments")
    seen=set()
    expected=set(names)
    for shard in assignments:
        _require(type(shard) is list and shard,"Empty or malformed shard plan assignment")
        for name in shard:
            _require(type(name) is str and name in expected and name not in seen,"Unknown or repeated suite in shard plan")
            seen.add(name)
    _require(seen==expected,"Incomplete shard plan: every registry suite must be assigned exactly once")
    canonical=json.dumps(data,sort_keys=True,separators=(",",":"),ensure_ascii=False).encode("utf-8")
    return ShardPlan(registry,4,3,tuple(tuple(shard) for shard in assignments),hashlib.sha256(canonical).hexdigest())

def load_shard_plan(path:Path,registry,names):
    try:
        with path.open("rb") as f:
            raw=f.read(MAX_PLAN_BYTES+1)
        _require(len(raw)<=MAX_PLAN_BYTES,"Shard plan exceeds 64 KiB")
        data=json.loads(raw.decode("utf-8"),object_pairs_hook=_unique_pairs,parse_constant=_reject_constant)
        return validate_plan(data,registry,names)
    except (OSError,UnicodeError,json.JSONDecodeError,RecursionError) as error:
        raise ValueError(f"Cannot read valid shard plan: {error}") from error

def validate_loaded_plan(plan,registry,names):
    # Also validate an explicitly supplied plan in Python callers; a public
    # dataclass constructor is not itself proof of a complete valid plan.
    _require(type(plan) is ShardPlan,"Expected a validated ShardPlan")
    _require(type(plan.assignments) is tuple and all(type(s) is tuple for s in plan.assignments),"Malformed validated plan assignments")
    verified=validate_plan({"schema":PLAN_SCHEMA,"registry_sha256":plan.registry_sha256,"shard_count":plan.shard_count,
                            "workers_per_shard":plan.workers_per_shard,"assignments":[list(s) for s in plan.assignments]},registry,names)
    _require(verified==plan,"Inconsistent shard plan digest or assignments")
    return verified
