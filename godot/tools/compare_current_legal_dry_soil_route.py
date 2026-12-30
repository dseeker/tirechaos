#!/usr/bin/env python3
"""Independent real dry DIRT source route; no native pixels or art assertion."""
import argparse,hashlib,json,math
from pathlib import Path
REV="dd07b04f681842775796edee46d57fba90e19275"
ENGINE={"major":4,"minor":8,"patch":0,"hex":264192,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34","timestamp":0,"string":"4.8-stable (official)"}
ARMS=("stock","grit","negative")
CANONICAL="2285961227c61c491f13d6e0e186660da6b3a6d3f358d2670cc8d1b764879d60"
EVENTS={"launch","career_launch_energy","career_hit","score","career_light_carton_impact","audio_cue","impact_metrics","impact_cinematic_enter","impact_cinematic_exit"}
DRY_VIEWS=(120,136,144,156,172,188,204,220,236,252,268,284,300,316,332,348,364,380,396,406,420)
def read(p):return [json.loads(l) for l in p.read_text().splitlines() if l.strip()]
def clean(v):
    if isinstance(v,dict):return {k:clean(x) for k,x in v.items() if k!="actual_instance_id"}
    if isinstance(v,list):return [clean(x) for x in v]
    return v
def without_stats(v):
    if isinstance(v,dict):return {k:without_stats(x) for k,x in v.items() if k!="stats"}
    if isinstance(v,list):return [without_stats(x) for x in v]
    return v
def sha(x):return hashlib.sha256(x.read_bytes()).hexdigest()
def mag(v):return math.sqrt(sum(x*x for x in v))
def close(a,b,t=.00001):return abs(a-b)<=t
def actual_support(row,identity):
    samples=row["actual_finite_samples"]
    assert row["actual_world_surface_id"]==identity and len(samples)==row["actual_surface_manifold_count"]
    assert [x["source_index"] for x in samples]==list(range(len(samples)))
    eligible=[]
    for x in samples:
        assert x["actual_same_terrain"]==(x["collider_id"]==identity)
        offset=[a-b for a,b in zip(x["point"],row["actual_tire_center"])]
        assert close(sum(a*b for a,b in zip(offset,x["normal"])),x["point_below_center_m"])
        match=x["actual_same_terrain"] and x["actual_impulse_ns"]>0 and x["actual_dt"]>0 and x["actual_kind"]=="DIRT" and not x["actual_in_lake"] and not x["actual_outside"] and mag(x["normal"])**2>=.9 and x["point_below_center_m"]<0
        assert match==x["eligible"]
        if match:eligible.append(x)
    assert row["eligible_source_indices"]==[x["source_index"] for x in eligible]
    impulse=sum(x["actual_impulse_ns"] for x in eligible)
    single=max([x["actual_impulse_ns"] for x in eligible],default=0.)
    assert close(impulse,row["actual_dirt_support_sum_ns"],.0000001) and close(single,row["actual_dirt_strongest_ns"],.0000001)
    if eligible:
        dt=eligible[0]["actual_dt"]
        assert all(close(x["actual_dt"],dt,.0000001) for x in eligible) and close(dt,row["actual_dt"])
        ratio=impulse/(row["actual_mass_kg"]*9.82*dt)
        assert close(ratio,row["actual_dirt_support_ratio"])
    else:
        ratio=0.
        assert row["actual_dirt_support_ratio"]==0
    return {"actual_support_valid":bool(eligible),"actual_support_contact_count":len(eligible),"actual_support_impulse_ns":impulse,"actual_support_load_ratio":ratio}
def normalized_support(rows):
    # Source instance IDs proved locally per actual run. Normalize only
    # process-specific body IDs, retain source identity relation and every
    # actual individual point/impulse/time/classification/geometry.
    return [{**{k:v for k,v in x.items() if k not in ("actual_world_surface_id","actual_finite_samples")},"actual_finite_samples":[{k:v for k,v in m.items() if k!="collider_id"} for m in x["actual_finite_samples"]]} for x in rows]
def without_tick_stats(v):
    return {k:x for k,x in v.items() if k not in ("tick","stats")}
def normalized_phase(p):
    q={k:v for k,v in p.items() if k not in ("actual_tire_instance_id","ground","support")}
    q["ground"]=without_stats(p["ground"])
    q["support"]=normalized_support([p["support"]])[0]
    return q
def verify_phase_records(obs,identity):
    before=[r["data"] for r in obs if r["kind"]=="dry_phase_before"]
    after=[r["data"] for r in obs if r["kind"]=="dry_phase_after"]
    assert [x["game_tick"] for x in before]==list(range(1100))
    assert [x["game_tick"] for x in after]==list(range(1,1101))
    ids={x["actual_tire_instance_id"] for x in before+after}
    assert len(ids)==1 and next(iter(ids)).isdigit() and int(next(iter(ids)))>0
    phase_contacts=[];phase_sums=[]
    for a,b in zip(before,after):
        assert a["actual_source_physics_priority"]==b["actual_source_physics_priority"] and a["observer_physics_priority"]<a["actual_source_physics_priority"]<b["observer_physics_priority"]
        assert a["actual_engine_physics_frame"]==b["actual_engine_physics_frame"] and a["actual_manifold_generation"]==b["actual_manifold_generation"] and a["actual_manifold_generation"]>=0
        assert b["game_tick"]==a["game_tick"]+1
        if a["actual_manifold_generation"]==0:assert a["game_tick"]==0 and a["support"]["actual_surface_manifold_count"]==0
        assert without_tick_stats(a["ground"])==without_tick_stats(b["ground"]),(b["game_tick"],"actual same solver generation ground sample changed")
        assert without_tick_stats(a["support"])==without_tick_stats(b["support"]),(b["game_tick"],"actual same solver generation all contact support changed")
        support=actual_support(a["support"],identity)
        assert support==actual_support(b["support"],identity)
        phase_sums.append(support)
        # Exact same actual solver generation, source stats before/after
        # original game update. Never shift a recorded row by guessed time.
        phase_contacts.append((a["ground"],b["ground"]["stats"]))
    assert all(b["actual_engine_physics_frame"]==a["actual_engine_physics_frame"]+1 and b["actual_manifold_generation"]==a["actual_manifold_generation"]+1 for a,b in zip(before,before[1:]))
    return phase_contacts,phase_sums,[normalized_phase(x) for x in before],[normalized_phase(x) for x in after],before,after
def verify(folder,arm):
    obs=read(folder/"observations.jsonl");trace=read(folder/"runtime.jsonl")
    def grp(k):return [r["data"] for r in obs if r["kind"]==k]
    setup,=grp("setup"); result,=grp("result")
    assert setup["runtime_revision"]==REV and setup["engine"]==ENGINE and setup["headless"] and setup["arm"]==arm
    assert setup["dry_grit"]==(arm=="grit") and not any(setup[k] for k in ("scope","dust","shared_surface","shared_shards","shared_atlas"))
    assert setup["save_before"]==result["save_after"] and result["checks"]==14 and result["failures"]==0 and not result["art_accepted"]
    # Recompute exact historical canonical source observations + real
    # physical trace events independently; no per-run instance ID claim.
    selected=clean([x for x in obs if x["kind"] in ("tick","before","launch","first_hit","source_view")])
    source_events=[{k:x[k] for k in ("event","physics_tick","trial","data")} for x in trace if x["event"] in EVENTS]
    digest=hashlib.sha256(json.dumps((selected,source_events),sort_keys=True,separators=(",",":")).encode()).hexdigest()
    assert digest==CANONICAL,(arm,"previous actual canonical source physical/camera changed",digest)
    rows=grp("tick");contacts=grp("dry_contact");views=grp("dry_view");supports=grp("all_manifold_support")
    assert [x["tick"] for x in supports]==list(range(1,1101))
    ids={x["actual_world_surface_id"] for x in supports};assert len(ids)==1
    identity=next(iter(ids));assert identity.isdigit() and int(identity)>0
    sums=[actual_support(x,identity) for x in supports]
    high=sum(x["actual_support_load_ratio"]>=1.8 for x in sums)
    assert high==186 and sum(x["actual_support_valid"] for x in sums)==269 and close(max(x["actual_support_load_ratio"] for x in sums),3.58536575447143)
    phase_contacts,phase_sums,phase_before,phase_after,raw_before,raw_after=verify_phase_records(obs,identity)
    assert sum(x["actual_support_load_ratio"]>=1.8 for x in phase_sums)==186 and sum(x["actual_support_valid"] for x in phase_sums)==269 and close(max(x["actual_support_load_ratio"] for x in phase_sums),3.58536575447143)
    assert [r["tick"] for r in rows]==[x["tick"] for x in contacts]==list(range(1,1101))
    assert tuple(x["tick"] for x in views)==DRY_VIEWS
    assert all(x["physical"]==rows[x["tick"]-1] and x["actual_ground"]==contacts[x["tick"]-1] and x["camera"]["manual"]==0 for x in views)
    # Original fine-dust source trace must stay byte semantically identical
    # across arms, including the actual prior nine positive dry rows.
    dust_events=[{k:e[k] for k in ("event","physics_tick","trial","data")} for e in trace if e["event"] in ("terrain_spray","surface_changed")]
    dry_dust=[x for x in dust_events if x["event"]=="terrain_spray" and x["data"].get("active") and x["data"].get("surface")=="DIRT"]
    assert [x["physics_tick"] for x in dry_dust]==[138,169,200,231,262,293,324,355,386]
    assert all(x["data"]["backend"]=="dust_billboard_only" and x["data"]["dust"]==42 and x["data"]["grounded"] and x["data"]["solver_patch_ns"]>0 for x in dry_dust)
    positive=unsupported=births=pulses=soil=mineral=0
    samples=[]
    for index,((c,m),support) in enumerate(zip(phase_contacts,phase_sums)):
        src=c["actual_source"]
        prior_phase_stats=raw_before[index]["ground"]["stats"]
        if arm=="grit":
            assert prior_phase_stats["positive_solver_ticks"]==positive and prior_phase_stats["unsupported_ticks"]==unsupported and prior_phase_stats["births"]==births and prior_phase_stats["pressure_pulses"]==pulses,(index+1,"actual source pre-step counters do not match previous actual post-step")
        actual_dry=c["actual_terrain_positive"] and src["terrain_kind"]=="DIRT" and not c["actual_ground_in_lake"] and not c["actual_outside"] and src["actual_solver_dt"]>0 and src["actual_speed_mps"]>=.8 and mag(src["normal"])**2>=.9
        if actual_dry:
            assert src["actual_impulse_ns"]>0 and src["actual_wetness"]==0
            samples.append(src)
        if arm!="grit":
            assert m=={};continue
        assert m["visual_only"] and m["physical_colliders"]==0 and m["dry_only"] and not m["original_fine_dust_replaced"] and m["kind"]=="DIRT"
        assert not m["actual_visual_resources"] and m["native_pool_count"]==0 and m["native_pool_cap"]==32
        assert m["wetness_from_real_water"]==0 and m["wet_blocked_ticks"]==0
        assert m["positive_solver_ticks"]-positive==int(actual_dry),(c["tick"],actual_dry,m["positive_solver_ticks"],positive)
        assert m["unsupported_ticks"]-unsupported==int(not actual_dry),(c["tick"],"actual unsupported source count")
        b=m["births"]-births
        assert 0<=b<=5 and (actual_dry or b==0),(c["tick"],"birth without genuine positive dry terrain")
        if actual_dry:
            assert support["actual_support_valid"] and support["actual_support_contact_count"]>0
            expected={**src,**support}
            assert m["actual_latest_positive"].keys()==expected.keys()
            for k,value in expected.items():
                got=m["actual_latest_positive"][k]
                if isinstance(value,float):assert close(value,got,.00001),(c["tick"],k,value,got)
                else:assert value==got,(c["tick"],k,value,got)
        else:assert m["actual_latest_positive"]==last_positive if positive else m["actual_latest_positive"]=={}
        if actual_dry:last_positive=m["actual_latest_positive"]
        assert m["soil_births"]-soil>=0 and m["mineral_births"]-mineral>=0 and m["soil_births"]+m["mineral_births"]==m["births"]
        pd=m["pressure_pulses"]-pulses
        assert pd in (0,1) and (not pd or (actual_dry and src["actual_speed_mps"]>=5 and support["actual_support_load_ratio"]>=1.8))
        assert 0<=m["actual_live"]<=m["peak_live"]<=32
        if m["births"]>0:assert 0<m["min_extent_m"]<=m["max_extent_m"]<=.031
        positive=m["positive_solver_ticks"];unsupported=m["unsupported_ticks"];births=m["births"];pulses=m["pressure_pulses"];soil=m["soil_births"];mineral=m["mineral_births"]
    assert len(samples)>=80 and all(x["actual_load_ratio"]>0 for x in samples)
    assert close(max(x["actual_load_ratio"] for x in samples),1.3679284951354)
    if arm=="grit":
        assert positive==len(samples) and positive+unsupported==1100 and soil>=8 and mineral>=2 and pulses>0 and 20<=births<=150
        assert result["final_dry_grit"]["actual_support_ticks"]==269 and close(result["final_dry_grit"]["peak_support_load_ratio"],3.58536575447143)
        assert result["final_dry_grit"]==raw_after[-1]["ground"]["stats"]==contacts[-1]["stats"]
    else:assert result["final_dry_grit"]=={}
    report={"actual_natural_physical_and_source_camera_rows":1100,"actual_solver_generation_pairs":len(phase_sums),"canonical_prior_actual_sha256":digest,"actual_dry_solver_samples":len(samples),"actual_peak_individual_dry_load_ratio":max(x["actual_load_ratio"] for x in samples),"actual_peak_dry_support_ratio":max(x["actual_support_load_ratio"] for x in sums),"actual_high_support_frames":high,"actual_peak_dry_impulse_ns":max(x["actual_impulse_ns"] for x in samples),"original_fine_dust_events":len(dry_dust),"actual_source_dry_births":births,"actual_source_soil_births":soil,"actual_source_mineral_births":mineral,"actual_pressure_pulses":pulses,"actual_peak_live":result["final_dry_grit"].get("peak_live",0),"raw_trace_sha256":sha(folder/"runtime.jsonl"),"raw_observations_sha256":sha(folder/"observations.jsonl"),"native_art_review_pending":True}
    return report,without_stats(contacts),without_stats(views),dust_events,normalized_support(supports),phase_before,phase_after
def main():
    p=argparse.ArgumentParser()
    p.add_argument("--root",type=Path,required=True)
    p.add_argument("--single",choices=ARMS)
    a=p.parse_args()
    try:
        if a.single:print(json.dumps(verify(a.root,a.single)[0],indent=2));return 0
        allq={arm:verify(a.root/arm,arm) for arm in ARMS}
        stock=allq["stock"]
        for arm,x in allq.items():assert x[1:]==stock[1:],(arm,"independent actual terrain manifolds / dry camera / original fine dust changed")
        print(json.dumps({"actual_route_pass":True,"actual_prior_physics_exact":True,"actual_dry_only":True,"actual_native_art_acceptance_pending":True,"release":False,"arms":{a:x[0] for a,x in allq.items()}},indent=2))
    except (AssertionError,KeyError,ValueError,OSError,StopIteration,TypeError) as e:
        print(json.dumps({"actual_route_pass":False,"reason":str(e) or type(e).__name__}));return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
