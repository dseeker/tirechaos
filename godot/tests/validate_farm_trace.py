#!/usr/bin/env python3
"""Verify the causal measured contact and bounded farm debris momentum."""
import json
import math
import sys
from pathlib import Path

def norm(v): return math.sqrt(sum(x*x for x in v))

def validate(path):
    records=[json.loads(line) for line in Path(path).read_text().splitlines() if line.strip()]
    assert records[0]["event"]=="session_start" and records[-1]["event"]=="session_end"
    contacts=set()
    released=set()
    seen_pieces=set()
    results=[]
    seq=0
    for row in records:
        assert row["seq"]==seq+1
        seq=row["seq"]
        e,d=row["event"],row["data"]
        if e=="stage_loaded":
            contacts.clear()
            released.clear()
            seen_pieces.clear()
        if e=="contact":
            contacts.add(d["body"])
        elif e=="farm_debris_release":
            assert d["body"] in contacts and d["section"] not in released, d
            assert d["material"] in ("dry_stone","timber")
            released.add(d["section"])
            assert 0<d["piece_count"]==len(d["pieces"])<=3
            total_mass=0
            momentum=[0.,0.,0.]
            ke=0.
            for part in d["pieces"]:
                assert part["name"] not in seen_pieces
                seen_pieces.add(part["name"])
                m=part["mass"]
                assert m>0 and all(math.isfinite(x) for x in part["position"]+part["velocity"])
                total_mass+=m
                ke+=0.5*m*sum(v*v for v in part["velocity"])
                for j,v in enumerate(part["velocity"]):momentum[j]+=m*v
            assert math.isclose(total_mass,d["total_mass"],rel_tol=1e-5)
            assert all(math.isclose(x,y,abs_tol=1e-3) for x,y in zip(momentum,d["transferred_impulse"]))
            assert norm(momentum)<=norm(d["measured_impulse"])*0.721
            assert math.isclose(ke,d["bounded_energy"],rel_tol=1e-4)
            assert ke<=d["tire_energy"]*0.401
            results.append({"section":d["section"],"material":d["material"],"pieces":d["piece_count"],"mass_kg":total_mass,"momentum":norm(momentum),"measured_impulse":norm(d["measured_impulse"]),"kinetic_energy":ke})
    assert {d["material"] for d in results}=={"dry_stone","timber"}, "both real staged contacts required"
    return results

if __name__=="__main__":
    print(json.dumps(validate(sys.argv[1]),indent=2))
    print("Both actual farm contact, unique release, finite massed fragments and bounded momentum/energy invariants passed.")
