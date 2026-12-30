#!/usr/bin/env python3
"""Independent real UI Free Exploration dry rolling route; no fake pose or art."""
import argparse,hashlib,json,math
from pathlib import Path
REV="dd07b04f681842775796edee46d57fba90e19275"
ENGINE={"major":4,"minor":8,"patch":0,"hex":264192,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34","timestamp":0,"string":"4.8-stable (official)"}
ARMS=("stock","grit","negative")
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
    assert setup["dry_grit"]==(arm=="grit") and not any(setup[k] for k in ("scope","dust","shared_surface","shared_shards","shared_atlas"))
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
    positive=unsupported=births=pulses=soil=mineral=0;samples=[]
    highs=0;last_positive={}
    for i,((c,m),support) in enumerate(zip(phase_contacts,phase_sums)):
        src=c["actual_source"]
        actual_dry=c["actual_terrain_positive"] and src["terrain_kind"]=="DIRT" and not c["actual_ground_in_lake"] and not c["actual_outside"] and src["actual_solver_dt"]>0 and src["actual_speed_mps"]>=.8 and mag(src["normal"])**2>=.9
        if actual_dry:
            assert support["actual_support_valid"] and src["actual_impulse_ns"]>0 and src["actual_wetness"]==0
            samples.append(src);highs+=support["actual_support_load_ratio"]>=1.8
        if arm!="grit":
            assert m=={} and raw_before[i]["ground"]["stats"]=={};continue
        prior=raw_before[i]["ground"]["stats"]
        assert prior["positive_solver_ticks"]==positive and prior["unsupported_ticks"]==unsupported and prior["births"]==births and prior["pressure_pulses"]==pulses
        assert m["visual_only"] and m["physical_colliders"]==0 and m["dry_only"] and not m["original_fine_dust_replaced"] and m["kind"]=="DIRT"
        assert m["actual_visual_resources"]==native and m["native_pool_count"]==(6 if native else 0) and m["native_pool_cap"]==32
        assert m["wetness_from_real_water"]==0 and m["wet_blocked_ticks"]==0
        assert m["positive_solver_ticks"]-positive==int(actual_dry) and m["unsupported_ticks"]-unsupported==int(not actual_dry)
        b=m["births"]-births
        assert 0<=b<=5 and (actual_dry or b==0)
        if actual_dry:
            expected={**src,**support};actual=m["actual_latest_positive"]
            assert expected.keys()==actual.keys()
            for k,value in expected.items():
                if isinstance(value,float):assert close(value,actual[k]),(i+1,k,value,actual[k])
                else:assert value==actual[k],(i+1,k,value,actual[k])
            last_positive=actual
        else:assert m["actual_latest_positive"]==last_positive
        assert m["soil_births"]-soil>=0 and m["mineral_births"]-mineral>=0 and m["soil_births"]+m["mineral_births"]==m["births"]
        pd=m["pressure_pulses"]-pulses
        assert pd in (0,1) and (not pd or (actual_dry and src["actual_speed_mps"]>=5 and support["actual_support_load_ratio"]>=1.8))
        assert 0<=m["actual_live"]<=m["peak_live"]<=32
        if m["births"]>0:assert 0<m["min_extent_m"]<=m["max_extent_m"]<=.031
        positive=m["positive_solver_ticks"];unsupported=m["unsupported_ticks"];births=m["births"];pulses=m["pressure_pulses"];soil=m["soil_births"];mineral=m["mineral_births"]
    assert len(samples)>=20 and highs>=1
    if arm=="grit":
        assert positive==len(samples) and positive+unsupported==N and soil>=3 and mineral>=1 and pulses>=1 and 4<=births<=40
        final=result["final_dry_grit"];post=raw_after[-1]["ground"]["stats"]
        # Actual idle process can age already-born purely visual particles
        # after the final solver bracket. All source birth/load counters and
        # source witness unchanged, no final additional births.
        volatile={"actual_live","actual_tumbled","actual_visible"}
        assert {k:v for k,v in final.items() if k not in volatile}=={k:v for k,v in post.items() if k not in volatile}
        assert 0<=final["actual_live"]<=post["actual_live"]<=32
    else:assert result["final_dry_grit"]=={}
    dry_fine=[{k:x[k] for k in ("event","physics_tick","trial","data")} for x in trace if x["event"]=="terrain_spray" and x["data"].get("active") and x["data"].get("surface")=="DIRT"]
    assert len(dry_fine)>=2 and all(x["data"]["backend"]=="dust_billboard_only" and x["data"]["dust"]==42 and x["data"]["grounded"] and x["data"]["solver_patch_ns"]>0 for x in dry_fine)
    good=[x for x in views if x["camera"]["camera_current"] and x["camera"]["manual"]==0 and x["camera"]["shot"]==8 and x["camera"]["tire_whole"] and x["camera"]["tire_line_clear"]]
    assert len(good)>=4,(arm,"actual source Skate close-ground geometry")
    source_events=[{k:x[k] for k in ("event","physics_tick","trial","data")} for x in trace if x["event"] in EVENTS|{"exploration_placement"}]
    physical={"ui":ui,"placement":place,"launch_ready":launch_ready,"launch":launch,"rows":rows,"views":without_stats(views),"source_events":source_events,"fine":dry_fine,"phase_before":phase_before,"phase_after":phase_after}
    report={"genuine_public_free_map_ui":True,"recordless_free_exploration":True,"actual_placement_m":[6,0],"actual_early_solver_rows":N,"actual_dry_solver_samples":len(samples),"actual_high_support_frames":highs,"actual_peak_dry_support_ratio":max(x["actual_support_load_ratio"] for x in phase_sums),"actual_fine_dust_events":len(dry_fine),"actual_soil_births":soil,"actual_mineral_births":mineral,"actual_pressure_pulses":pulses,"actual_peak_live":result["final_dry_grit"].get("peak_live",0),"source_skate_whole_clear_frames":len(good),"actual_trace_sha256":sha(folder/"runtime.jsonl"),"actual_observations_sha256":sha(folder/"observations.jsonl"),"native_art_review_pending":True}
    return report,physical
def canonical_cross_backend(v):
    # Startup serials and UI device rect can differ; retain all source
    # semantic controls, ticks, transforms, velocities, relative frames,
    # clocks, score, solver data and actual source camera.
    if isinstance(v,dict):
        omit={"actual_engine_physics_frame","actual_physics_frame","actual_process_frame","confirm_rect","confirm_center"}
        return {k:canonical_cross_backend(x) for k,x in v.items() if k not in omit}
    if isinstance(v,list):return [canonical_cross_backend(x) for x in v]
    return v
def native_visual(folder,arm,physical):
    from PIL import Image,ImageStat
    obs=read(folder/"observations.jsonl")
    frames=[r["data"] for r in obs if r["kind"]=="native_draw"]
    launch_quality,=[r["data"] for r in obs if r["kind"]=="native_quality_after_launch"]
    assert launch_quality["root_window_size"]==[960,540] and launch_quality["logical_size"]==launch_quality["content_scale_size"]==[1600,900] and launch_quality["root_texture_metadata_size"]==[576,324] and launch_quality["root_taa"] and launch_quality["root_msaa"]==1 and launch_quality["root_scale"]==1
    assert tuple(x["tick"] for x in frames)==DRY_VIEWS
    assert len({x["actual_engine_drawn_frame"] for x in frames})==7 and all(b["actual_engine_drawn_frame"]>a["actual_engine_drawn_frame"] for a,b in zip(frames,frames[1:]))
    actual_visible_frames=0;rendered_dust_frames=0;projected_draws=[];receipt=[]
    expected_kind=[4,4,4,2,2,2];expected_caps=[6,6,6,4,4,6]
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
        assert canonical_cross_backend(row)==canonical_cross_backend(physical["rows"][tick-1]),(arm,tick,"actual frame solver/body differs from observed tick")
        cam=f["camera"];assert cam["camera_current"] and cam["manual"]==0 and cam["shot"]==8 and cam["tire_whole"] and cam["tire_line_clear"]
        dust=f["actual_fine_dust"]
        assert dust["actual_amount"]==42 and close(dust["lifetime"],.82) and all(close(v,.44) for v in dust["actual_quad_m"]) and dust["actual_shader"]=="res://shaders/impact_dust.gdshader" and dust["actual_material_bound"] and dust["actual_shadow_off"]
        rendered_dust_frames+=int(dust["actual_emitting"])
        pools=f["native_grit"];visible=[]
        if arm!="grit":assert pools==[]
        else:
            assert len(pools)==6 and sum(p["actual_visible"] for p in pools)<=32
            assert [p["slot"] for p in pools]==list(range(6))
            for p,k,cap in zip(pools,expected_kind,expected_caps):
                assert p["kind"]==k and p["actual_capacity"]==cap and p["actual_shadow_off"]
                assert p["actual_mesh_triangle_count"]==32 and p["actual_vertex_count"]==p["actual_normal_count"]==p["actual_uv_count"]==96
                assert p["actual_texture"]==("res://assets/terrain/grass_path_2_albedo.jpg" if k==4 else "res://assets/terrain/rock_ground_02_albedo.jpg")
                assert p["actual_texture_source_sha256"]==("e6b353085d0fc0062832e70cfdf1b77f8b886a1fbb303541479e4f99a3b3ee79" if k==4 else "c8d35e03a2d2b2dfb39d686e44e45b9ceff3bdc5e9ed9e82393997b1d2a48880") and all(n>=256 for n in p["actual_texture_size"])
                assert p["actual_opaque"] and not p["actual_emission"] and p["metallic"]==0 and close(p["roughness"],.95 if k==4 else .92)
                assert p["actual_visible"]==len(p["pieces"]) and 0<=p["actual_visible"]<=cap
                for piece in p["pieces"]:
                    assert 0<piece["actual_max_extent_m"]<=.03101
                    assert piece["center_distance_from_tire_m"]<8
                    if piece["projected_whole"]:
                        size=max(piece["projected_px"])
                        assert 0<size<=12,(arm,tick,"unexpected child tire grit projected extent",size)
                        if size>=1:visible.append((k,size))
            if visible:actual_visible_frames+=1
        projected_draws.append({"tick":tick,"actual_whole_projected_grit_ge1px":visible,"actual_fine_dust_emitting":dust["actual_emitting"]})
        receipt.append({"tick":tick,"camera":cam,"physical":canonical_cross_backend(row),"fine":dust,"quality":q})
    assert rendered_dust_frames>=2
    if arm=="grit":assert actual_visible_frames>=3,(arm,"insufficient actual geometric projection (not a pixel visibility claim)",projected_draws)
    return {"actual_decoded_pngs":7,"actual_original_fine_dust_emitting_frames":rendered_dust_frames,"actual_projected_grit_frames":actual_visible_frames,"geometry_projection_witness":projected_draws,"actual_renderer":frames[0]["quality"]["adapter"],"manual_native_art_review_pending":True},receipt

def main():
    p=argparse.ArgumentParser();p.add_argument("--root",type=Path,required=True);p.add_argument("--headless-reference",type=Path,required=True);a=p.parse_args()
    try:
        # Exact same strict physical verifier for native and reference,
        # only observed rendered-resource availability differs by backend.
        ref={arm:verify(a.headless_reference/arm,arm) for arm in ARMS}
        allq={arm:verify(a.root/arm,arm,True) for arm in ARMS}
        visuals={arm:native_visual(a.root/arm,arm,allq[arm][1]) for arm in ARMS}
        for arm,q in allq.items():
            assert q[1]==allq["stock"][1],(arm,"native exact actual UI/physics/source camera parity failed")
            assert ref[arm][1]==ref["stock"][1],(arm,"exact independent actual headless reference parity failed")
            assert canonical_cross_backend(q[1])==canonical_cross_backend(ref[arm][1]),(arm,"actual native versus independently executed headless source UI/physical/camera route changed")
            assert visuals[arm][1]==visuals["stock"][1],(arm,"actual native draw camera/physics/quality/original fine dust changed")
        print(json.dumps({"actual_native_free_dry_visual_qualified":True,"actual_three_arm_native_physical_parity":True,"actual_independent_headless_route_parity":True,"actual_raw_pngs":21,"native_art_review_pending":True,"release":False,"arms":{arm:{**allq[arm][0],**visuals[arm][0]} for arm in ARMS}},indent=2))
    except (AssertionError,KeyError,ValueError,OSError,StopIteration,TypeError) as e:
        print(json.dumps({"actual_native_free_dry_visual_qualified":False,"reason":str(e) or type(e).__name__}));return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
