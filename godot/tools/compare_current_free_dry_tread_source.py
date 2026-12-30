#!/usr/bin/env python3
"""Independent real UI Free Exploration dry rolling route; no fake pose or art."""
import argparse,hashlib,json,math
from pathlib import Path
REV="6daff8fad36a0f9eb25fb3c45cb706017b93d27c"
ENGINE={"major":4,"minor":8,"patch":0,"hex":264192,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34","timestamp":0,"string":"4.8-stable (official)"}
ARMS=("stock","pressure","negative")
N=64
EVENTS={"launch","career_launch_energy","career_hit","score","career_light_carton_impact","audio_cue","impact_metrics","impact_cinematic_enter","impact_cinematic_exit"}
DRY_VIEWS=(16,24,32,40,48,56,64)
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
    assert [x["game_tick"] for x in before]==list(range(N))
    assert [x["game_tick"] for x in after]==list(range(1,N+1))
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
    assert setup["dry_pressure"]==(arm=="pressure") and not any(setup[k] for k in ("dry_grit","scope","dust","shared_surface","shared_shards","shared_atlas"))
    assert setup["save_before"]==result["save_after"] and result["failures"]==0 and not result["art_accepted"]
    ui,=grp("map_ui_before"); place,=grp("placement"); launch_ready,=grp("launch_ready"); launch,=grp("launch")
    assert ui["panel_visible"] and not ui["busy"] and ui["marker"]==ui["spin"]==[6,0] and ui["selected_tire"]=="child_bike" and ui["source_selected_surface"]=="DIRT"
    assert ui["actual_confirm_visible"] and not ui["actual_confirm_disabled"] and ui["confirm_center_in_root"]
    assert place["public_ui_confirm_count"]==1 and place["actual_source_recordless"] and place["actual_source_same_terrain"]
    assert place["actual_pose"]["origin"][0]==6 and place["actual_pose"]["origin"][2]==0 and place["actual_ground"][0]==6 and place["actual_ground"][2]==0
    assert place["actual_ground_normal"][1]>=.7431448
    assert launch_ready["actual_origin"]==[6,0] and launch_ready["aim"]==0 and launch_ready["power"]==13 and launch_ready["recordless"] and launch_ready["actual_pose"]["origin"][0]==6 and launch_ready["actual_pose"]["origin"][2]==0
    assert launch["tire"]==launch_ready["actual_pose"] and launch["tick"]==0 and close(mag(launch["velocity"]),13,.001) and launch["state"]=="RUNNING" and launch["score"]==0
    pe=[e for e in trace if e["event"]=="exploration_placement"];assert len(pe)==1
    e=pe[0]["data"];assert e["career_recorded"] is False and e["tire_id"]=="child_bike" and e["stage"]==0 and e["position"]==place["actual_pose"]["origin"] and close(e["ground_y"],place["actual_ground"][1]) and close(e["normal_y"],place["actual_ground_normal"][1])
    le=[e for e in trace if e["event"]=="launch"];assert len(le)==1 and le[0]["seq"]>pe[0]["seq"] and le[0]["monotonic_usec"]>pe[0]["monotonic_usec"] and le[0]["physics_tick"]>=pe[0]["physics_tick"] and le[0]["trial"]>pe[0]["trial"] and close(le[0]["data"]["speed"],13,.001)
    rows=grp("tick"); views=grp("dry_view")
    assert [r["tick"] for r in rows]==list(range(1,N+1)) and tuple(v["tick"] for v in views)==DRY_VIEWS and result["last"]==rows[-1]
    assert all(r["state"]=="RUNNING" and not r["hits"] and r["score"]==0 and r["time_scale"]==1 for r in rows)
    assert rows[-1]["path"]>2
    raw_phase_before=grp("dry_phase_before")
    identity=raw_phase_before[0]["support"]["actual_world_surface_id"]
    assert identity.isdigit() and int(identity)>0
    phase_contacts,phase_sums,phase_before,phase_after,raw_before,raw_after=verify_phase_records(obs,identity)
    def norm(v):
        m=mag(v);assert m>0
        return [x/m for x in v]
    def dot(a,b):return sum(x*y for x,y in zip(a,b))
    def distance(a,b):return math.sqrt(sum((x-y)**2 for x,y in zip(a,b)))
    def near_vec(a,b,t=.00003):return len(a)==len(b) and all(close(x,y,t) for x,y in zip(a,b))
    def deep_near(a,b,t=.00004):
        if isinstance(a,dict):return isinstance(b,dict) and set(a)==set(b) and all(deep_near(a[k],b[k],t) for k in a)
        if isinstance(a,list):return isinstance(b,list) and len(a)==len(b) and all(deep_near(x,y,t) for x,y in zip(a,b))
        if isinstance(a,float):return isinstance(b,(float,int)) and not isinstance(b,bool) and close(a,b,t)
        return a==b
    actual_high=actual_dry=unsupported=episodes=stamps=0
    peak_load=0.;peak_pressure=0.;max_width=0.;min_width=float("inf")
    prior_source={};anchor={};last_source={};last_stamp={}
    pressures=[];geom_records=[];legacy_records=[]
    for i,((ground,m),support) in enumerate(zip(phase_contacts,phase_sums)):
        pre=raw_before[i];post=raw_after[i]
        geom=pre["actual_tread_source_geometry"]
        assert geom==post["actual_tread_source_geometry"],(i+1,"same source geometry changed inside original game physics step")
        assert geom["actual_selected_tire"]=="child_bike" and geom["actual_look_index"]==0 and close(geom["actual_width_m"],.055) and close(geom["actual_radius_m"],.2075)
        geom_records.append(geom);legacy_records.append([pre["actual_legacy_track"],post["actual_legacy_track"]])
        row=pre["support"]
        es=[x for x in row["actual_finite_samples"] if x["eligible"]]
        expected={}
        if es:
            J=sum(x["actual_impulse_ns"] for x in es)
            centroid=[sum(x["point"][k]*x["actual_impulse_ns"] for x in es)/J for k in range(3)]
            source_tf=geom["actual_body_transform"]
            delta=[a-b for a,b in zip(centroid,source_tf["origin"])]
            local=[dot(axis,delta) for axis in source_tf["basis"]]
            axis=norm(source_tf["basis"][2])
            middle=[centroid[k]-axis[k]*local[2] for k in range(3)]
            assert near_vec(centroid,geom["actual_contact_centroid"]) and near_vec(local,geom["actual_local_contact"]) and near_vec(axis,geom["actual_tire_axis"])
            assert near_vec([middle[0],middle[2]],[geom["actual_centerline"][0],geom["actual_centerline"][2]])
            n=geom["actual_contact_normal"]; strongest=max(es,key=lambda x:x["actual_impulse_ns"])
            speed=mag([x-dot(strongest["velocity"],n)*y for x,y in zip(strongest["velocity"],n)])
            assert geom["actual_centerline_surface"]=="DIRT" and not geom["actual_centerline_in_lake"]
            assert .2075*.70<=math.hypot(*local[:2])<=.2075*1.50 and abs(local[2])<=.055*.65 and speed>=.6
            load=support["actual_support_load_ratio"]
            pressure=max(.12,min(1.,.12+.88*(1-math.exp(-max(0.,load-.5)*.32))))
            wrapped=(math.atan2(local[1],local[0])/(2*math.pi))%1.
            expected={"generation":pre["actual_manifold_generation"],"terrain_id":identity,"tire_id":pre["actual_tire_instance_id"],"look_index":0,"source_tire_id":"child_bike","source_contact":centroid,"local_contact":local,"point":geom["actual_centerline"],"axis":axis,"speed":speed,"actual_dt":es[0]["actual_dt"],"actual_impulse_ns":J,"actual_contact_count":len(es),"actual_load_ratio":load,"pressure":pressure,"actual_tire_width_m":.055,"visual_width_m":.055*(.66+.34*pressure),"alpha":.16+.55*pressure,"phase_wrapped":wrapped,"phase":wrapped}
            actual_dry+=1;actual_high+=load>=1.8
            peak_load=max(peak_load,load);peak_pressure=max(peak_pressure,pressure)
            pressures.append((load,pressure,expected["visual_width_m"]))
            if not prior_source or expected["generation"]!=prior_source["generation"]+1:
                episodes+=1;anchor=expected.copy()
            else:
                expected["phase"]=prior_source["phase"]+((wrapped-prior_source["phase_wrapped"]+.5)%1.-.5)
                span=distance([anchor["point"][0],anchor["point"][2]],[expected["point"][0],expected["point"][2]])
                min_span=max(.010,min(.12,.055*.25));max_span=max(.17,min(2.,speed*es[0]["actual_dt"]*4+.055*.5))
                assert span<=max_span,(i+1,"actual route contact discontinuity")
                if span>=min_span:
                    stamps+=1
                    last_stamp={"begin":anchor.copy(),"end":expected.copy(),"span_m":span}
                    min_width=min(min_width,anchor["visual_width_m"],expected["visual_width_m"])
                    max_width=max(max_width,anchor["visual_width_m"],expected["visual_width_m"])
                    anchor=expected.copy()
            prior_source=expected.copy();last_source=expected.copy()
        else:
            assert not geom["actual_contact_centroid"]
            unsupported+=1;prior_source={};anchor={}
        if arm!="pressure":
            assert m=={} and pre["ground"]["stats"]=={};continue
        assert m["visual_only"] and m["physical_colliders"]==0 and not m["terrain_displaced"] and not m["native_visual_resources"] and m["native_batch_count"]==0 and m["native_stamp_cap"]==1536
        assert m["actual_source_ticks"]==actual_dry and m["actual_high_ticks"]==actual_high and m["actual_unsupported_ticks"]==unsupported and m["actual_episodes"]==episodes and m["actual_run_stamps"]==m["actual_total_stamps"]==stamps
        assert close(m["actual_peak_load_ratio"],peak_load) and close(m["actual_peak_pressure_fraction"],peak_pressure)
        assert close(m["actual_max_width_m"],max_width) and close(m["actual_min_width_m"],min_width if stamps else 0)
        assert m["actual_tread_path"]=="res://assets/career_tires/career_tread.png"
        assert m["actual_terrain_color_path"]=="res://assets/terrain/grass_path_2_albedo.jpg" and m["actual_normal_path"]=="res://assets/terrain/grass_path_2_normal.jpg" and m["actual_roughness_path"]=="res://assets/terrain/grass_path_2_roughness.jpg"
        assert deep_near(m["actual_last_source"],last_source),(i+1,"actual source angular phase/geometry/impulse mismatch",m["actual_last_source"],last_source)
        assert deep_near(m["actual_last_stamp"],last_stamp),(i+1,"actual same episode mesh source/phase/footprint mismatch",m["actual_last_stamp"],last_stamp)
    assert (actual_dry,actual_high,unsupported,episodes,stamps)==(28,9,36,2,26)
    assert peak_pressure>.95 and max_width<=.05501 and min_width>0
    ordinary=[p for load,p,w in pressures if .9<=load<=1.4]
    hard=[p for load,p,w in pressures if load>=10]
    assert ordinary and hard and min(hard)-max(ordinary)>.5
    final=result["final_dry_pressure"]
    if arm=="pressure":assert final==raw_after[-1]["ground"]["stats"]
    else:assert final=={}
    dry_fine=[{k:x[k] for k in ("event","physics_tick","trial","data")} for x in trace if x["event"]=="terrain_spray" and x["data"].get("active") and x["data"].get("surface")=="DIRT"]
    assert len(dry_fine)==2 and all(x["data"]["backend"]=="dust_billboard_only" and x["data"]["dust"]==42 and x["data"]["grounded"] and x["data"]["solver_patch_ns"]>0 for x in dry_fine)
    good=[x for x in views if x["camera"]["camera_current"] and x["camera"]["manual"]==0 and x["camera"]["shot"]==8 and x["camera"]["tire_whole"] and x["camera"]["tire_line_clear"]]
    assert len(good)==7
    source_events=[{k:x[k] for k in ("event","physics_tick","trial","data")} for x in trace if x["event"] in EVENTS|{"exploration_placement"}]
    legacy_events=[{k:x[k] for k in ("event","physics_tick","trial","data")} for x in trace if x["event"] in {"tire_track","tire_surface_transfer"}]
    first=[x for x in legacy_events if x["event"]=="tire_track"][0]
    assert first["physics_tick"]==32 and first["data"]["count"]==1 and first["data"]["impact_impulse"]==0 and close(first["data"]["width"],.0396) and close(first["data"]["strength"],.298410673618317)
    # Keep historical physical/reference schema exact, independently keep
    # newly observed actual source pressure and legacy track state per tick.
    def old_phase(rows):
        return [{k:v for k,v in x.items() if k not in ("actual_tread_source_geometry","actual_legacy_track")} for x in rows]
    physical={"ui":ui,"placement":place,"launch_ready":launch_ready,"launch":launch,"rows":rows,"views":without_stats(views),"source_events":source_events,"fine":dry_fine,"phase_before":old_phase(phase_before),"phase_after":old_phase(phase_after)}
    report={"actual_free_tread_source_qualified":True,"actual_dry_solver_samples":actual_dry,"actual_high_support_frames":actual_high,"actual_unsupported":unsupported,"actual_source_episodes":episodes,"actual_source_expected_stamps":stamps,"actual_runtime_active_stamps":stamps if arm=="pressure" else 0,"actual_max_width_m":max_width,"actual_min_width_m":min_width,"actual_peak_pressure_fraction":peak_pressure,"actual_original_track_events":len(legacy_events),"actual_original_fine_dust_events":len(dry_fine),"actual_early_solver_rows":N,"actual_trace_sha256":sha(folder/"runtime.jsonl"),"actual_observations_sha256":sha(folder/"observations.jsonl"),"native_art_review_pending":True}
    return report,physical,geom_records,legacy_records,legacy_events
def canonical(v):
    if isinstance(v,dict):
        omit={"actual_engine_physics_frame","actual_physics_frame","actual_process_frame","confirm_rect","confirm_center"}
        return {k:canonical(x) for k,x in v.items() if k not in omit}
    if isinstance(v,list):return [canonical(x) for x in v]
    return v
def main():
    p=argparse.ArgumentParser();p.add_argument("--root",type=Path,required=True);p.add_argument("--single",choices=ARMS);a=p.parse_args()
    try:
        if a.single:print(json.dumps(verify(a.root,a.single)[0],indent=2));return 0
        q={arm:verify(a.root/arm,arm) for arm in ARMS}
        for arm,x in q.items():assert x[1:]==q["stock"][1:],(arm,"actual source UI/pressure geometry/physics/legacy track or camera changed")
        digest=hashlib.sha256(json.dumps(canonical(q["stock"][1]),sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()).hexdigest()
        assert digest=="3df2c3fe55f75e01883e3b2aa53a7459d2478789e5dd6db9facec523d4efc712",digest
        print(json.dumps({"actual_free_dry_tread_source_qualified":True,"historical_physical_canonical_sha256":digest,"actual_legacy_track_parity":True,"native_art_review_pending":True,"release":False,"arms":{arm:x[0] for arm,x in q.items()}},indent=2))
    except (AssertionError,KeyError,ValueError,OSError,StopIteration,TypeError) as e:
        print(json.dumps({"actual_free_dry_tread_source_qualified":False,"reason":str(e) or type(e).__name__}));return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
