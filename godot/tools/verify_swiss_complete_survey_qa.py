#!/usr/bin/env python3
"""Independent actual source/solver QA comparator; no images or FPS claims."""
import json, math, pathlib, sys
root=pathlib.Path(sys.argv[1])
arms=("stock","positive","negative")
site_names=("WN","EN","WS","ES")
def rows(path,marker):
    text=path.read_text()
    assert "SCRIPT ERROR:" not in text and "\nFAIL " not in text, path
    return [json.loads(line[len(marker)+1:]) for line in text.splitlines() if line.startswith(marker+" ")]
def without_arm(r):
    return {k:v for k,v in r.items() if k!="arm"}
def one(path,marker):
    values=rows(path,marker)
    assert len(values)==1,(path,marker,len(values))
    return values[0]
def eq(a,b):return without_arm(a)==without_arm(b)
source={};initial={}
for arm in arms:
    p=root/"source"/(arm+".log");r=one(p,"SWISS_COMPLETE_SUMMARY")
    assert r["arm"]==arm and r["failures"]==0 and r["source_rows"]==(256 if arm=="positive" else 42) and r["pilot_rows"]==42
    assert r["peak_active"]<=10 and r["peak_cache"]<=6
    initial[arm]=one(p,"SWISS_COMPLETE_INITIAL")
    source[arm]={q["label"]:q for q in rows(p,"SWISS_COMPLETE_SITE")}
    assert len(source[arm])==8
    for q in source[arm].values():
        assert q["arm"]==arm and q["active_at_site"]==(arm=="positive")
        assert q["mesh_count"]==q["active"] and q["peak_active"]<=10 and q["peak_cache"]<=6
        expected=q["source_expected_m"] if arm=="positive" else 0
        assert abs(q["actual_height"]-q["base_height"]-expected)<.025
        assert abs(q["actual_height"]-q["stable_height"])<.002
        assert abs(q["jolt"]["height"]-q["actual_height"])<.035 and q["max_seam_m"]<.002
assert eq(initial["stock"],initial["positive"]) and eq(initial["stock"],initial["negative"])
assert source["stock"].keys()==source["positive"].keys()==source["negative"].keys()
for name,a in source["stock"].items():
    b=source["positive"][name];c=source["negative"][name]
    assert eq(a,c),(name,"stock/negative geometry drift")
    assert a["point"]==b["point"] and a["chunk"]==b["chunk"] and a["base_height"]==b["base_height"]
    assert abs(a["actual_height"]-b["actual_height"])>1.0,(name,"missing actual source geometry")
report={"source_initial_exact_all":True,"sites":{name:{"point":source["stock"][name]["point"],"actual_source_height_delta_m":source["positive"][name]["actual_height"]-source["stock"][name]["actual_height"]} for name in source["stock"]},"routes":{}}
for name in site_names:
    record={}
    for arm in arms:
        p=root/"route"/arm/(name+".log")
        place=one(p,"SWISS_COMPLETE_PLACEMENT"); targets=one(p,"SWISS_COMPLETE_TARGETS"); end=one(p,"SWISS_COMPLETE_ROUTE_RESULT");samples=rows(p,"SWISS_COMPLETE_ROUTE")
        assert all(q["arm"]==arm and q["site"]==name for q in [place,targets,end,*samples])
        assert place["actual_result"]["ok"] and end["failures"]==0 and end["path"]>3 and end["recordless"]
        assert end["saved_before"]==end["saved_after"] and not end["terminal_claim"]
        assert 1<=len(samples)<=600 and [s["tick"] for s in samples]==list(range(len(samples)))
        assert all(all(math.isfinite(x) for x in s["position"]+s["velocity"]+s["spin"]) and s["active"]<=10 and s["cache"]<=6 and s["target_count"]<=128 for s in samples)
        assert end["global"]==place["initial_targets"]==targets["global"]
        assert end["global"]["unique"]==end["global"]["count"]==end["global"]["source_count"]
        assert len({q["id"] for q in targets["targets"]})==len(targets["targets"])
        record[arm]=(place,targets,end,samples)
    a,b,c=(record[i] for i in arms)
    assert all(eq(x,y) for x,y in zip(a[:2],c[:2])) and eq({k:v for k,v in a[2].items() if k!="tests"},{k:v for k,v in c[2].items() if k!="tests"})
    assert len(a[3])==len(c[3]) and all(eq(x,y) for x,y in zip(a[3],c[3])),(name,"stock/negative physical solver mismatch")
    assert a[0]["point"]==b[0]["point"] and a[0]["heading"]==b[0]["heading"]
    assert a[2]["global"]==b[2]["global"],(name,"unexpected authored target identity/mass/recipe change; fairness review")
    def targets_identity(r):return sorted((q["id"],q["category"],q["mass"]) for q in r[1]["targets"])
    assert targets_identity(a)==targets_identity(b),(name,"positive live target identity/mass changed; fairness review")
    report["routes"][name]={arm:{"actual_solver_rows":len(record[arm][3]),"actual_path":record[arm][2]["path"],"actual_score":record[arm][2]["score"],"actual_hits":record[arm][2]["hits"],"actual_state_only":record[arm][2]["state"],"local_target_count":len(record[arm][1]["targets"])} for arm in arms}
print(json.dumps(report,indent=2,sort_keys=True))
print("SWISS_COMPLETE_SOURCE_AND_LEGAL_SOLVER_GATE GREEN (bounded source/physics only)")
