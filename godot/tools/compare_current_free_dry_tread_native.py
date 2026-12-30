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
def verify(folder,arm,native=False):
    obs=read(folder/"observations.jsonl");trace=read(folder/"runtime.jsonl")
    def grp(k):return [r["data"] for r in obs if r["kind"]==k]
    setup,=grp("setup"); result,=grp("result")
    assert setup["runtime_revision"]==REV and setup["engine"]==ENGINE and setup["headless"]==(not native) and setup["arm"]==arm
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
        assert m["visual_only"] and m["physical_colliders"]==0 and not m["terrain_displaced"] and m["native_visual_resources"]==native and m["native_batch_count"]==(math.ceil(stamps/48) if native else 0) and m["native_stamp_cap"]==1536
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
def projection_width(row):
    a,b=row[0],row[-1]
    if not all(x["actual_within_png"] for x in row):return None
    return math.dist(a["actual_projected_px"],b["actual_projected_px"])
def native_visual(folder,arm,physical):
    from PIL import Image,ImageStat
    obs=read(folder/"observations.jsonl")
    frames=[r["data"] for r in obs if r["kind"]=="native_draw"]
    launch_q,=[r["data"] for r in obs if r["kind"]=="native_quality_after_launch"]
    assert launch_q["root_window_size"]==[960,540] and launch_q["logical_size"]==launch_q["content_scale_size"]==[1600,900] and launch_q["root_texture_metadata_size"]==[576,324] and launch_q["root_taa"] and launch_q["root_msaa"]==1 and launch_q["root_scale"]==1
    assert tuple(x["tick"] for x in frames)==DRY_VIEWS
    assert len({x["actual_engine_drawn_frame"] for x in frames})==7 and all(b["actual_engine_drawn_frame"]>a["actual_engine_drawn_frame"] for a,b in zip(frames,frames[1:]))
    texture_expect={
       "actual_tread_atlas":("res://assets/career_tires/career_tread.png","0fbbc07c578598aa4858b20d2bcf7d78523b2830090589ec96fa8ebf620cf48b"),
       "actual_soil_color":("res://assets/terrain/grass_path_2_albedo.jpg","e6b353085d0fc0062832e70cfdf1b77f8b886a1fbb303541479e4f99a3b3ee79"),
       "actual_soil_normal":("res://assets/terrain/grass_path_2_normal.jpg","e25c3e4574021fafb3737c56a2b7373c84f1f0b9bce99b94c2b565b8cd7fd55e"),
       "actual_soil_roughness":("res://assets/terrain/grass_path_2_roughness.jpg","96bc66d10e0f29ca5d1a9efda7734fd0522b5e0c01ba4a828415176d754667b5")}
    widths=[];dust_frames=0;geometry_frames=0;projected_frames=0;receipt=[];geometry=[]
    for f in frames:
        tick=f["tick"];q=f["quality"]
        assert q["renderer"]=="forward_plus" and q["driver"]=="vulkan" and q["display"]!="headless" and q["adapter"]
        assert q["root_taa"] and q["root_msaa"]==1 and q["root_scale"]==1 and q["physical_light_units"] and q["root_texture_metadata_size"]==[576,324]
        assert q["root_window_size"]==[960,540] and q["logical_size"]==q["content_scale_size"]==[1600,900] and q["content_scale_mode"]==1 and q["content_scale_factor"]==1 and f["actual_draw_calls"]>0 and f["actual_primitives"]>0
        assert f["actual_size"]==[960,540] and f["raw_png"]==f"native-{tick:03d}.png"
        assert f["actual_rs_texture_valid"] and f["actual_rs_readback_equals_root"] and f["actual_rs_image_size"]==f["actual_size"] and f["actual_rs_image_format"]==f["actual_image_format"]
        path=folder/f["raw_png"];assert sha(path)==f["actual_png_sha256"]
        with Image.open(path) as im:
            assert im.format=="PNG" and im.size==(960,540)
            im.load()
            assert max(ImageStat.Stat(im.convert("RGB")).stddev)>5
        row=f["physical"]; assert row["tick"]==tick
        assert canonical(row)==canonical(physical["rows"][tick-1]),(arm,tick,"actual frame solver/body differs from observed tick")
        cam=f["camera"];assert cam["camera_current"] and cam["manual"]==0 and cam["shot"]==8 and cam["tire_whole"] and cam["tire_line_clear"]
        dust=f["actual_fine_dust"]
        assert dust["actual_amount"]==42 and close(dust["lifetime"],.82) and all(close(v,.44) for v in dust["actual_quad_m"]) and dust["actual_shader"]=="res://shaders/impact_dust.gdshader" and dust["actual_material_bound"] and dust["actual_shadow_off"]
        dust_frames+=int(dust["actual_emitting"])
        legacy=f["actual_legacy_strip"]
        assert legacy["actual_material"]=="res://shaders/tire_track.gdshader" and legacy["actual_legacy_run_count"]>=0
        old=legacy["actual_latest_strip"]
        if old:
            assert old["actual_shadow_off"] and len(old["actual_tail"])==10
            assert old["actual_vertex_count"]==old["actual_normal_count"]==old["actual_uv_count"]==old["actual_color_count"]
            assert all((v["actual_color"][3]==0 if arm=="pressure" else v["actual_color"][3]>0) for v in old["actual_tail"]),(arm,tick,"old DIRT visual ownership")
        # Exact old source geometry/camera across arms, only DIRT old alpha
        # deliberately zero in positive so actual new track owns appearance.
        def strip_without_alpha(v):
            if isinstance(v,dict):return {k:(x[:3] if k=="actual_color" else strip_without_alpha(x)) for k,x in v.items()}
            if isinstance(v,list):return [strip_without_alpha(x) for x in v]
            return v
        receipt.append({"tick":tick,"camera":cam,"physical":canonical(row),"fine":dust,"quality":q,"legacy":strip_without_alpha(legacy)})
        tread=f["native_tread"]
        if arm!="pressure":assert tread=={};continue
        assert tread["actual_shader"]=="res://shaders/dry_tread_impression.gdshader" and tread["actual_material_bound"]
        for k,(path,digest) in texture_expect.items():
            ref=tread[k];assert ref["path"]==path and ref["source_sha256"]==digest and all(n>=256 for n in ref["size"])
        assert tread["actual_tread_atlas"]["size"]==[1536,3840]
        metrics=tread["actual_source"]
        assert metrics["native_visual_resources"] and metrics["native_batch_count"]==tread["actual_batch_count"]==math.ceil(metrics["actual_total_stamps"]/48)
        strip=tread["actual_latest_strip"]
        if not metrics["actual_run_stamps"]:assert strip=={};continue
        geometry_frames+=1
        assert strip["actual_shadow_off"] and len(strip["actual_tail"])==14
        assert strip["actual_vertex_count"]==14*metrics["actual_run_stamps"] and strip["actual_index_count"]==36*metrics["actual_run_stamps"]
        assert strip["actual_normal_count"]==strip["actual_color_count"]==strip["actual_uv_count"]==strip["actual_uv2_count"]==strip["actual_vertex_count"] and strip["actual_tangent_float_count"]==strip["actual_vertex_count"]*4
        latest=metrics["actual_last_stamp"]
        for vertices,source in ((strip["actual_tail"][:7],latest["begin"]),(strip["actual_tail"][7:],latest["end"])):
            assert all(abs(v["actual_uv"][0]-i/6)<.001 and abs(v["actual_uv"][1]-source["phase"])<.001 for i,v in enumerate(vertices))
            assert all(abs(v["actual_uv2"][1]-.055)<.001 and mag(v["actual_normal"])>.9 and len(v["actual_tangent"])==4 for v in vertices)
            assert all(abs(v["actual_color"][0])<.006 and abs(v["actual_color"][1]-source["pressure"])<.006 and abs(v["actual_color"][2]-source["visual_width_m"]/.055)<.006 and abs(v["actual_color"][3]-source["alpha"])<.006 for v in vertices)
            actual_width=math.dist([vertices[0]["actual_world_vertex"][i] for i in (0,2)],[vertices[-1]["actual_world_vertex"][i] for i in (0,2)])
            assert 0<actual_width<=.0551 and abs(actual_width-source["visual_width_m"])<.0002
            assert math.dist([vertices[3]["actual_world_vertex"][i] for i in (0,2)],[source["point"][i] for i in (0,2)])<.0001
            assert abs(vertices[3]["actual_world_vertex"][1]-source["point"][1]-.003)<.0002
        proj=[projection_width(strip["actual_tail"][:7]),projection_width(strip["actual_tail"][7:])]
        for x in proj:
            if x is not None:assert 0<x<=15,(tick,"oversized projected child tread",x)
        visible=any(x is not None and x>=1 for x in proj)
        projected_frames+=int(visible)
        geometry.append({"tick":tick,"actual_stamp_count":metrics["actual_run_stamps"],"actual_latest_pressure":latest["end"]["pressure"],"actual_projected_row_width_px":proj,"actual_source_world_width_m":latest["end"]["visual_width_m"]})
    assert dust_frames>=2
    if arm=="pressure":assert geometry_frames>=4 and projected_frames>=3,(arm,"insufficient actual geometric projection (not a pixel visibility claim)",geometry)
    return {"actual_decoded_pngs":7,"actual_original_fine_dust_emitting_frames":dust_frames,"actual_geometry_frames":geometry_frames,"actual_projected_track_frames":projected_frames,"actual_projected_source_geometry":geometry,"actual_renderer":frames[0]["quality"]["adapter"],"manual_native_art_review_pending":True},receipt

def no_native_batch(v):
    if isinstance(v,dict):return {k:no_native_batch(x) for k,x in v.items() if k!="actual_legacy_batch_count"}
    if isinstance(v,list):return [no_native_batch(x) for x in v]
    if isinstance(v,tuple):return tuple(no_native_batch(x) for x in v)
    return v
def main():
    p=argparse.ArgumentParser();p.add_argument("--root",type=Path,required=True);p.add_argument("--headless-reference",type=Path,required=True);a=p.parse_args()
    try:
        ref={arm:verify(a.headless_reference/arm,arm) for arm in ARMS}
        native={arm:verify(a.root/arm,arm,True) for arm in ARMS}
        visuals={arm:native_visual(a.root/arm,arm,native[arm][1]) for arm in ARMS}
        for arm,q in native.items():
            assert q[1:]==native["stock"][1:],(arm,"native exact actual UI/physics/source legacy/camera parity")
            assert ref[arm][1:]==ref["stock"][1:],(arm,"exact independent actual headless reference parity")
            assert canonical(q[1])==canonical(ref[arm][1]),(arm,"native actual source historical physical parity")
            assert no_native_batch(q[2:])==no_native_batch(ref[arm][2:]),(arm,"native versus headless actual geometry or legacy event parity")
            assert visuals[arm][1]==visuals["stock"][1],(arm,"native matched draw camera/physical/fine dust or legacy geometry changed")
        digest=hashlib.sha256(json.dumps(canonical(ref["stock"][1]),sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()).hexdigest()
        assert digest=="3df2c3fe55f75e01883e3b2aa53a7459d2478789e5dd6db9facec523d4efc712",digest
        print(json.dumps({"actual_native_free_dry_tread_visual_qualified":True,"actual_three_arm_native_physical_parity":True,"actual_independent_headless_route_parity":True,"actual_historical_physical_source_sha256":digest,"actual_raw_pngs":21,"native_art_review_pending":True,"release":False,"arms":{arm:{**native[arm][0],**visuals[arm][0]} for arm in ARMS}},indent=2))
    except (AssertionError,KeyError,ValueError,OSError,StopIteration,TypeError) as e:
        print(json.dumps({"actual_native_free_dry_tread_visual_qualified":False,"reason":str(e) or type(e).__name__}));return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
