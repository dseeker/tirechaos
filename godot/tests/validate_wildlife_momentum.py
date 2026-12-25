#!/usr/bin/env python3
"""Verify momentum + orbit events emitted by actual staged collisions."""
import argparse
import json
import math
from collections import Counter

def sub(a,b): return [x-y for x,y in zip(a,b)]
def add(a,b): return [x+y for x,y in zip(a,b)]
def mul(a,v): return [x*v for x in a]
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def norm(a): return math.sqrt(dot(a,a))

def run(path, minimum):
    events = [json.loads(l) for l in open(path,encoding="utf-8") if l.strip()]
    assert events[0]["event"]=="session_start" and events[-1]["event"]=="session_end"
    counts=Counter(e["event"] for e in events)
    solved=[e["data"] for e in events if e["event"]=="wildlife_momentum"]
    assert len(solved)>=minimum
    for d in solved:
        mt,ma=d["tire_mass"],d["animal_mass"]
        vi,ui,vf,uf=d["tire_before"],d["animal_before"],d["tire_after"],d["animal_after"]
        n,j=d["normal"],d["impulse"]
        assert mt>0 and ma>0 and abs(norm(n)-1)<1e-5
        assert norm(add(mul(sub(vf,vi),mt),j))<0.005
        assert norm(sub(mul(sub(uf,ui),ma),j))<0.005
        assert norm(sub(add(mul(vi,mt),mul(ui,ma)),add(mul(vf,mt),mul(uf,ma))))<0.005
        assert abs(dot(sub(vi,ui),n)-d["closing_speed"])<1e-4
        assert abs(dot(sub(uf,vf),n)-d["restitution"]*d["closing_speed"])<1e-4
        assert d["energy_after_j"]<=d["energy_before_j"]+0.01
        assert 0<=d["ragdoll_momentum_error"]<0.03
    enter=[e["data"] for e in events if e["event"]=="wildlife_orbit_enter"]
    exit_=[e["data"] for e in events if e["event"]=="wildlife_orbit_exit"]
    assert len(enter)>=minimum and len(enter)==len(exit_)
    assert all(abs(e["duration_real_s"]-4.0)<0.001 and e["factor"]==0.3 for e in enter)
    assert all(abs(e["duration_real_s"]-4.0)<0.001 for e in exit_)
    print(json.dumps({"events":counts,"verified_coupled_hits":len(solved),"verified_orbits":len(exit_),"momentum_errors_ns":[e["momentum_error"] for e in solved],"bone_aggregate_errors_ns":[e["ragdoll_momentum_error"] for e in solved]},indent=2))
    print("All coupled momentum, restitution, energy, bone aggregate and 4s orbit invariants passed.")
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("path")
    p.add_argument("--minimum",type=int,default=3)
    a=p.parse_args()
    run(a.path,a.minimum)
