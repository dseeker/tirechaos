#!/usr/bin/env python3
"""Independent source-only geometry audit. No simulated trajectory claims."""
import json, pathlib, sys
base=pathlib.Path(sys.argv[1])
rows={arm:json.loads((base/arm/"geometry.json").read_text()) for arm in ("stock","positive","negative")}
for arm,r in rows.items():
    assert r["failures"]==0 and r["checks"]>=5,arm
    assert r["requested"]==(arm=="positive"),arm
    assert r["peak_guard_misses"]==0 and r["peak_active"]<=32 and r["peak_triangles"]<=95000,arm
for arm in ("positive","negative"):
    for key in ("old_plans","base_macro","base_digest","bird_ids","animal_ids"):
        assert rows[arm][key]==rows["stock"][key],(arm,key)
p=rows["positive"]
assert not rows["stock"]["trees"] and not rows["negative"]["trees"]
assert 8<=len(p["trees"])<=18 and len(p["physical"])==len(p["trees"])
assert len({d["id"] for d in p["trees"]})==len(p["trees"])
assert len({d["group"] for d in p["trees"]})>=4
assert sum(d["p"][1]<0 for d in p["trees"])>=2 and sum(d["p"][1]>0 for d in p["trees"])>=2
for t,b in zip(p["trees"],p["physical"]):
    assert abs(t["p"][1])-t["crown"]>=52 and t["closest_launch"]>=58 and t["p"][0]-t["crown"]>=42,t["id"]
    assert t["id"]==b["id"] and b["active"] and b["shape"] and b["source_match"] and b["verified_ray"] and b["faces"]>=3,t["id"]
    assert b["layer"]==1 and abs(b["distance_from_ground"])<.65,t["id"]
    assert b["plan_root"]==b["body_root"],t["id"]
print(json.dumps({"actual_geometry_pass":True,"tree_count":len(p["trees"]),"groups":len({d["group"] for d in p["trees"]}),"original_plans_unchanged":len(p["old_plans"]),"actual_source_rays":len(p["physical"]),"max_active":p["peak_active"],"max_physical_triangles":p["peak_triangles"],"natural_run_qualified":False,"visual_accepted":False}))
