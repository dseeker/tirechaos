#!/usr/bin/env python3
"""Read-only all true DIRT support diagnostic. No physical change / no art."""
import argparse,hashlib,json,math
from pathlib import Path
CANONICAL="2285961227c61c491f13d6e0e186660da6b3a6d3f358d2670cc8d1b764879d60"
EVENTS={"launch","career_launch_energy","career_hit","score","career_light_carton_impact","audio_cue","impact_metrics","impact_cinematic_enter","impact_cinematic_exit"}
def clean(v):
    if isinstance(v,dict):return {k:clean(x) for k,x in v.items() if k!="actual_instance_id"}
    if isinstance(v,list):return [clean(x) for x in v]
    return v
def mag(v):return math.sqrt(sum(x*x for x in v))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def close(a,b,t=.00001):return abs(a-b)<=t
def main():
    p=argparse.ArgumentParser();p.add_argument("--root",type=Path,required=True);a=p.parse_args()
    try:
        o=(a.root/"observations.jsonl").read_bytes();t=(a.root/"runtime.jsonl").read_bytes()
        obs=[json.loads(l) for l in o.splitlines()];trace=[json.loads(l) for l in t.splitlines()]
        setup,=[r["data"] for r in obs if r["kind"]=="setup"];result,=[r["data"] for r in obs if r["kind"]=="result"]
        assert setup["arm"]=="stock" and setup["headless"] and not setup["dry_grit"] and result["checks"]==14 and result["failures"]==0 and not result["art_accepted"]
        selected=clean([x for x in obs if x["kind"] in ("tick","before","launch","first_hit","source_view")])
        events=[{k:x[k] for k in ("event","physics_tick","trial","data")} for x in trace if x["event"] in EVENTS]
        digest=hashlib.sha256(json.dumps((selected,events),sort_keys=True,separators=(",",":")).encode()).hexdigest()
        assert digest==CANONICAL
        source=[r["data"] for r in obs if r["kind"]=="all_manifold_support"]
        old=[r["data"] for r in obs if r["kind"]=="dry_contact"]
        assert [x["tick"] for x in source]==[x["tick"] for x in old]==list(range(1,1101))
        ids={x["actual_world_surface_id"] for x in source};assert len(ids)==1
        identity=next(iter(ids));assert identity.isdigit() and int(identity)>0
        high=[];supported=0;peak_sum=0.;peak_single=0.;disagreement=0
        for row,prior in zip(source,old):
            samples=row["actual_finite_samples"]
            assert len(samples)==row["actual_surface_manifold_count"]
            assert [x["source_index"] for x in samples]==list(range(len(samples)))
            valid=[]
            for x in samples:
                assert x["actual_same_terrain"]==(x["collider_id"]==identity)
                offset=[a-b for a,b in zip(x["point"],row["actual_tire_center"])]
                assert close(dot(offset,x["normal"]),x["point_below_center_m"])
                match=x["actual_same_terrain"] and x["actual_impulse_ns"]>0 and x["actual_dt"]>0 and x["actual_kind"]=="DIRT" and not x["actual_in_lake"] and not x["actual_outside"] and mag(x["normal"])**2>=.9 and x["point_below_center_m"]<0
                assert match==x["eligible"]
                if match:valid.append(x)
            assert row["eligible_source_indices"]==[x["source_index"] for x in valid]
            j=sum(x["actual_impulse_ns"] for x in valid);single=max([x["actual_impulse_ns"] for x in valid],default=0.)
            assert close(j,row["actual_dirt_support_sum_ns"],.0000001) and close(single,row["actual_dirt_strongest_ns"],.0000001)
            if not valid:
                assert row["actual_dirt_support_ratio"]==0;continue
            supported+=1
            dt=valid[0]["actual_dt"];assert all(close(x["actual_dt"],dt,.0000001) for x in valid) and close(dt,row["actual_dt"])
            ratio=j/(row["actual_mass_kg"]*9.82*dt);single_ratio=single/(row["actual_mass_kg"]*9.82*dt)
            assert close(ratio,row["actual_dirt_support_ratio"])
            peak_sum=max(peak_sum,ratio);peak_single=max(peak_single,single_ratio)
            if prior["actual_terrain_positive"] and prior["actual_source"]["terrain_kind"]=="DIRT" and not close(prior["actual_source"]["actual_impulse_ns"],single):disagreement+=1
            if ratio>=1.8:high.append({"tick":row["tick"],"actual_support_ratio":ratio,"single_ratio":single_ratio,"actual_contact_count":len(valid),"actual_support_j":j,"actual_strongest_j":single})
        assert supported>=80
        print(json.dumps({"actual_prior_canonical_unchanged":True,"actual_supported_dirt_ticks":supported,"actual_peak_sum_ratio":peak_sum,"actual_peak_individual_ratio":peak_single,"actual_at_least_1p8_support_ticks":len(high),"actual_high_support_frames":high,"actual_prior_independent_single_mismatch_ticks":disagreement,"actual_observations_sha256":hashlib.sha256(o).hexdigest(),"actual_trace_sha256":hashlib.sha256(t).hexdigest(),"actual_support_1p8_proven":bool(high),"runtime_changed":False,"art_review_pending":True},indent=2))
        return 0 if high else 1
    except (AssertionError,KeyError,ValueError,OSError,TypeError) as e:
        print(json.dumps({"actual_support_1p8_proven":False,"reason":str(e) or type(e).__name__}));return 1
if __name__=="__main__":raise SystemExit(main())
