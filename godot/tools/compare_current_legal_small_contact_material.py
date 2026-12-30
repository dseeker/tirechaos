#!/usr/bin/env python3
"""Independent genuine small-tire actual source/raster comparator. No art claim."""
import argparse, json, hashlib, math
from pathlib import Path
from PIL import Image
REV="18837fd173b2529ee29340345fc80202096f698d"
ENGINE={"major":4,"minor":8,"patch":0,"hex":264192,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34","timestamp":0,"string":"4.8-stable (official)"}
ARMS=("stock","scope","textured","scope-negative","dust-negative")
TARGET="B0-SITE-07"
DRAW=(526,534,542,546,550,558,566,574,590,606,622,650,690,730,770,810,850,890,930,970,1010,1050,1090)
WARM=tuple(range(510,623))+tuple(t for shot in DRAW if shot>622 for t in range(shot-8,shot+1))
PHYSICAL_EVENTS={"launch","career_launch_energy","career_hit","score","career_light_carton_impact","audio_cue","impact_metrics","impact_cinematic_enter","impact_cinematic_exit"}
PRIOR_IMPULSE=.942404806613922
PRIOR_SPEED=7.65817308425903
PRIOR_POSITION=[28.7196350097656,139.304763793945,-.26811882853508]
def read(path):
    assert path.is_file() and path.stat().st_size>0
    return [json.loads(l) for l in path.read_text().splitlines() if l.strip()]
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def mag(v):assert len(v)==3 and all(math.isfinite(x) for x in v);return math.sqrt(sum(x*x for x in v))
def diff(a,b):return mag([x-y for x,y in zip(a,b)])
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def one(seq,pred,label):
    v=[x for x in seq if pred(x)];assert len(v)==1,(label,len(v));return v[0]
def close(a,b,t=.00001):return abs(a-b)<=t
def verify(folder,arm,native,sampled=False):
    allrows=read(folder/"observations.jsonl");trace=read(folder/"runtime.jsonl")
    def group(kind):return [r["data"] for r in allrows if r["kind"]==kind]
    setup=one(allrows,lambda r:r["kind"]=="setup","actual setup")["data"]
    result=one(allrows,lambda r:r["kind"]=="result","actual completed bounded result")["data"]
    assert setup["runtime_revision"]==REV and setup["engine"]==ENGINE and setup["arm"]==arm and setup["headless"]==(not native)
    assert result["checks"]>0 and result["failures"]==0 and result["native_draw_error"]=="" and not result["art_accepted"]
    assert setup["sampled_native"]==sampled==result["sampled_native"] and (not sampled or native)
    assert setup["save_before"]==result["save_after"]
    scope=arm in ("scope","textured","dust-negative");dust=arm=="textured"
    assert setup["scope"]==scope and setup["dust"]==dust and not any(setup[k] for k in ("shared_surface","shared_shards","shared_atlas"))
    before=one(group("before"),lambda x:True,"actual legal original READY")
    launch=one(group("launch"),lambda x:True,"actual legal origin launch")
    first=one(group("first_hit"),lambda x:True,"actual first accepted collision")
    rows=group("tick"); views=group("source_view")
    assert len(rows)==1100 and [r["tick"] for r in rows]==list(range(1,1101))
    assert [r["tick"] for r in views]==list(DRAW)
    assert before["aim"]==0 and before["power"]==13 and before["slow_enabled"] and before["physics_hz"]==120 and len(before["world_flags"])==19
    assert launch["tick"]==0 and launch["run_id"]==1 and launch["shots"]==4 and launch["score"]==0 and not launch["hits"] and close(mag(launch["velocity"]),13,.001)
    assert launch["tire"]["origin"]==before["spawn"] and diff(before["spawn"],[-12,144.323715209961,0])<.001
    assert len(before["targets"])==105
    target=one(before["targets"],lambda t:t["id"]==TARGET,"actual authored target")
    assert target["kind"]==0 and close(target["light_mass"],.18) and close(target["light_body"]["mass"],.18) and target["light_body"]["parked"] and not target["broken"]
    assert first["target"]==TARGET and first["row"]["tick"]==546 and first["row"]==rows[545]
    assert all(not x["hits"] for x in rows[:545])
    entry=first["row"]["hits"][TARGET];assert entry["category"]=="BROKEN TARGET" and close(entry["evidence_ns"],PRIOR_IMPULSE) and close(entry["speed_mps"],PRIOR_SPEED)
    assert first["row"]["score"]==320 and first["row"]["audio_events"]==2
    assert all(r["state"]=="RUNNING" and r["run_id"]==1 and r["shots"]==4 for r in rows)
    assert all(r["time_scale"]==1 and not r["paused"] for r in rows[:528])
    assert result["last"]==rows[-1]
    # Source trace is read independently; use event and real solver tick,
    # never a QA-generated impulse or an event reconstructed from visuals.
    assert trace[0]["event"]=="session_start" and trace[-1]["event"]=="session_end"
    assert [r["seq"] for r in trace]==list(range(trace[0]["seq"],trace[0]["seq"]+len(trace)))
    event=lambda name,pred:one(trace,lambda e:e.get("event")==name and pred(e.get("data",{})),name)
    ground_hit=event("career_hit",lambda d:d.get("target")==TARGET)
    panel=event("career_light_carton_impact",lambda d:d.get("target")==TARGET)
    hit=panel["data"];tick=panel["physics_tick"]
    assert ground_hit["physics_tick"]==tick==551 and hit["direct"] and hit["evidence_type"]=="solver_manifold"
    assert close(hit["impact_impulse_ns"],PRIOR_IMPULSE) and close(hit["relative_speed_mps"],PRIOR_SPEED) and close(hit["relative_energy_j"],3.51885718023209) and diff(hit["position"],PRIOR_POSITION)<.0001
    assert close(hit["source_mass_kg"],.36) and close(hit["body_mass_kg"],.18) and close(hit["fragment_mass_kg"],.18) and hit["fragment_momentum_error_ns"]<.00001
    assert abs(hit["fragment_release_energy_j"]-hit["body_post_energy_j"])<.0001
    assert dot(hit["carton_after"],hit["tire_before"])>0
    cue=one(trace,lambda e:e.get("event")=="audio_cue" and e["physics_tick"]==tick and e["data"].get("cue")=="wood","actual same solver tick wood audio")
    burst=one(trace,lambda e:e.get("event")=="impact_spectacle" and e["physics_tick"]==tick and e["data"].get("position")==hit["position"],"actual same solver tick effect")
    b=burst["data"];assert b["visual_only"] and b["material_kind"]==0 and close(b["impulse_ns"],PRIOR_IMPULSE) and close(b["energy_j"],3.51885718023209) and b["dust"]==30 and b["chips"]==32
    def by_id(pieces):
        assert len({p["actual_instance_id"] for p in pieces})==len(pieces)
        assert len({p["actual_name"] for p in pieces})==len(pieces)
        assert all(p["actual_parent_is_world_debris"] and isinstance(p["actual_instance_id"],str) and p["actual_instance_id"].isdigit() and int(p["actual_instance_id"])>0 for p in pieces)
        return {p["actual_instance_id"]:p for p in pieces}
    prior=one(views,lambda v:v["tick"]==542,"actual last precontact source snapshot")["fragments"]
    assert prior==first["preexisting_fragments"]
    before_ids=by_id(prior);after_ids=by_id(first["fragments"])
    assert len(before_ids)==4 and len(after_ids)==10
    assert all(k in after_ids and after_ids[k]==p and close(p["mass"],3.,.00001) for k,p in before_ids.items())
    new_ids=set(after_ids)-set(before_ids)
    panels=first["released_panels"]
    assert len(new_ids)==6 and by_id(panels)=={k:after_ids[k] for k in new_ids}
    assert sorted(p["mass"] for p in panels)==sorted(p["mass"] for p in first["fragments"] if p["actual_instance_id"] in new_ids)
    assert len(panels)==6 and close(sum(p["mass"] for p in panels),.18)
    expected_mass=[.0208005849272013,.0208005849272013,.056421585381031,.056421585381031,.0127778295427561,.0127778295427561]
    assert all(close(a,b,.000001) for a,b in zip(sorted(p["mass"] for p in panels),sorted(expected_mass)))
    assert all(p["actual_name"].startswith("Fragment_") and p["actual_source_carton_board_bound"] and p["actual_collision_layer"]==8 and p["actual_collision_mask"]==15 and len(p["actual_shapes"])==1 and p["actual_shapes"][0]["class"]=="BoxShape3D" for p in panels)
    assert all(by_id(v["fragments"]).keys()==after_ids.keys() for v in views if v["tick"]>=546),"same actual body identities throughout postcontact capture"
    com=[sum(p["mass"]*p["velocity"][j] for p in panels)/.18 for j in range(3)]
    assert dot(com,hit["tire_before"])>0, "actual released panels must progress forward"
    assert any(v["fragments"] for v in views if v["tick"]>546)
    for v in views:assert v["physical"]==rows[v["tick"]-1] and v["camera"]["manual"]==0
    physical_events=[{k:e[k] for k in ("event","physics_tick","trial","data")} for e in trace if e["event"] in PHYSICAL_EVENTS]
    report={"small_tire_proof_only":True,"actual_first_solver_tick":tick,"actual_impulse_ns":hit["impact_impulse_ns"],"actual_relative_mps":hit["relative_speed_mps"],"actual_relative_energy_j":hit["relative_energy_j"],"actual_score":first["row"]["score"],"actual_forward_panel_com_mps":dot(com,hit["tire_before"])/mag(hit["tire_before"]),"actual_source_trace_sha256":sha(folder/"runtime.jsonl"),"actual_observations_sha256":sha(folder/"observations.jsonl"),"native_art_review_pending":True}
    draws=group("native_draw");warm=group("native_warm_draw")
    if sampled:
        assert len(warm)==len(WARM)==result["native_warm_draw_count"] and tuple(x["tick"] for x in warm)==WARM
        assert all(w["actual_draw_calls"]>0 and w["actual_primitives"]>0 and w["actual_root_texture_size"]==[960,540] and w["actual_root_taa"] is True and w["actual_root_scale"]==1 and w["actual_root_msaa"]==1 and w["actual_source_camera_current"] is True for w in warm)
        wm={w["tick"]:w for w in warm}
        for t in DRAW:
            assert all(v in wm for v in range(t-8,t+1)),(t,"missing actual warm draw")
            same=[wm[x] for x in range(t-8,t+1)]
            assert all(b["actual_process_frame"]==a["actual_process_frame"]+1 and b["actual_physics_frame"]==a["actual_physics_frame"]+1 for a,b in zip(same,same[1:]))
    else:assert not warm and result["native_warm_draw_count"]==0
    if native:
        assert setup["actual_renderer"]=="forward_plus" and setup["actual_driver"]=="vulkan"
        assert any(k in setup["actual_gpu"].lower() for k in ("llvmpipe","lavapipe","nvidia","amd","intel","apple"))
        assert [x["tick"] for x in draws]==list(DRAW) and result["native_draw_count"]==len(DRAW)
        assert len(list(folder.glob("tick_*.png")))==len(DRAW)
        for x in draws:
            p=folder/x["name"];assert p.name==f'tick_{x["tick"]:04d}.png' and x["size"]==[960,540] and sha(p)==x["sha256"]
            assert x["actual_draw_calls"]>0 and x["actual_primitives"]>0
            with Image.open(p) as im:assert im.format=="PNG";im.verify()
            with Image.open(p) as im:im.load();assert im.size==(960,540)
            assert x["actual_body"]["tick"]==x["tick"] and x["actual_camera"]["manual"]==0
            if sampled:assert wm[x["tick"]]["actual_process_frame"]==x["actual_body"]["actual_process_frame"] and wm[x["tick"]]["actual_physics_frame"]==x["actual_body"]["actual_physics_frame"]
        # The source actual auto camera controls geometry; no substitute
        # inspection camera or modified pose. Close/truthful framing gate.
        pre=[x for x in draws if x["tick"]<546 and x["actual_camera"]["tire_whole"] and x["actual_camera"]["tire_line_clear"] and x["actual_camera"]["target_line_clear"] and x["actual_camera"]["target_projection"].get("whole",False)]
        assert len(pre)>=2, "actual stock automatic camera does not pair target and tire before impact"
        after=[x for x in draws if 546<=x["tick"]<=850 and x["actual_camera"]["tire_whole"] and x["actual_camera"]["tire_line_clear"] and x["actual_camera"]["tire_bounds"][3]-x["actual_camera"]["tire_bounds"][1]>=.06]
        assert len(after)>=6, "actual small tire insufficiently visible during physical impact"
        bursts=[(x["tick"],z) for x in draws if x["tick"]>=546 for z in x["actual_effects"]["actual_bursts"] if diff(z["position"],hit["position"])<.15]
        assert len(bursts)>=8
        visible=0
        for _,z in bursts:
            assert len(z["semantic_chips"])==len(z["dust"])==1
            ch=z["semantic_chips"][0];du=z["dust"][0]
            assert bool(z["reported"]["texture_only"])==scope and ch["actual_mesh"]==("QuadMesh" if scope else "BoxMesh")
            assert du["actual_shader"]==("res://shaders/impact_textured_dust.gdshader" if dust else "res://shaders/impact_dust.gdshader")
            assert du["actual_source_atlas"]==("res://assets/surface_fx/contact_atlas.png" if dust else "") and z["actual_ground_gust"]==dust
            visible+=bool(du["actual_aabb_size"] and mag(du["actual_aabb_size"])>0 and du["actual_projection"].get("height",0)>.015)
        assert visible>=6,"actual source dust geometry not readable"
        mediums=[p for x in draws for p in x["actual_effects"]["actual_medium_shards"] if not p.get("rolling_contact",False) and p.get("kind")==0]
        if scope:
            assert mediums and all(p["source_impulse_ns"]>0 and p["physical_colliders"]==0 and p["visual_only"] for p in mediums)
            live=[p for p in mediums if p["actual_visible"]>0 and p["actual_tumbled"]>0];assert live
            for p in live:assert all(m["mesh_type"]=="ArrayMesh" and m["vertices"]>0 and m["normals"]>0 and m["uv"]>0 and m["actual_texture"]=="res://assets/terrain/farm_wood_albedo.jpg" and not m["emission"] for m in p["bindings"])
        else:assert not mediums
        report.update({"actual_native_pngs":len(draws),"sampled_native_stills":sampled,"actual_warm_draw_count":len(warm),"actual_paired_preframes":len(pre),"actual_visible_tire_frames":len(after),"actual_projected_dust_frames":visible,"actual_medium_shard_rows":len(mediums),"natural_emitter_seeds":[(t,z["dust"][0]["seed"],z["dust"][0]["fixed_seed"]) for t,z in bursts]})
    else:assert not draws and result["native_draw_count"]==0
    return {"setup":setup,"before":before,"launch":launch,"first":first,"rows":rows,"views":views,"physical_events":physical_events,"draws":draws,"warm":warm,"report":report}
def cross_arm(value):
    # Instance IDs are authentic within each process, never stable across processes.
    # Verify each actual set independently before normalizing this single field.
    if isinstance(value,dict):return {k:cross_arm(v) for k,v in value.items() if k!="actual_instance_id"}
    if isinstance(value,(list,tuple)):return [cross_arm(v) for v in value]
    return value
def compare(root,native,reference,sampled=False):
    verified={a:verify(root/a,a,native,sampled) for a in ARMS}
    base=verified["stock"]
    for a,q in verified.items():
        for k in ("before","launch","first","rows","physical_events","views"):
            assert cross_arm(q[k])==cross_arm(base[k]),(a,k,"exact actual physical route / source camera differs")
        if native:
            if sampled:
                # Adapter draw workload may differ with actual material. Identity,
                # timing, actual source camera and unaltered AA/scale may not.
                keys=("tick","actual_process_frame","actual_physics_frame","actual_root_texture_size","actual_root_taa","actual_root_scale","actual_root_msaa","actual_source_camera_current")
                assert [{k:w[k] for k in keys} for w in q["warm"]]==[{k:w[k] for k in keys} for w in base["warm"]]
            assert reference is not None
            ref=verify(reference/a,a,False)
            for k in ("before","launch","first","rows","physical_events"):
                assert cross_arm(q[k])==cross_arm(ref[k]),(a,k,"actual native physical route differs from qualified headless")
            assert cross_arm([(r["tick"],r["actual_body"],r["actual_camera"],r["actual_fragments"]) for r in q["draws"]])==cross_arm([(r["tick"],r["actual_body"],r["actual_camera"],r["actual_fragments"]) for r in base["draws"]]),(a,"actual native camera/physics differs")
    if native:
        def bindings(q):
            return [(r["tick"],z["position"],z["ring_shader"],z["dust"][0]["actual_shader"],z["dust"][0]["amount"],z["dust"][0]["base_size"]) for r in q["draws"] for z in r["actual_effects"]["actual_bursts"] if z["dust"]]
        assert bindings(verified["stock"])==bindings(verified["scope-negative"])
        assert bindings(verified["scope"])==bindings(verified["dust-negative"])
        def solid(q):
            return [(r["tick"],p["source_impulse_ns"],[(m["geometry_sha256"],m["actual_texture"],m["aabb_size"],m["actual_allocated"]) for m in p["bindings"]]) for r in q["draws"] for p in r["actual_effects"]["actual_medium_shards"] if not p.get("rolling_contact",False)]
        assert solid(verified["scope"])==solid(verified["textured"])==solid(verified["dust-negative"])
    return {"actual_source":REV,"actual_headless_qualified":True,"actual_native_qualified":native,"sampled_native_stills":sampled,"continuous_trailer_claim":False,"small_tire_proof_only":True,"actual_art_acceptance_pending":True,"release":False,"arms":{a:x["report"] for a,x in verified.items()}}
def main():
    p=argparse.ArgumentParser()
    p.add_argument("--root",type=Path,required=True)
    p.add_argument("--native",action="store_true")
    p.add_argument("--native-sampled",action="store_true")
    p.add_argument("--headless-reference",type=Path)
    p.add_argument("--single",choices=ARMS)
    a=p.parse_args()
    try:print(json.dumps(verify(a.root,a.single,a.native,a.native_sampled)["report"] if a.single else compare(a.root,a.native,a.headless_reference,a.native_sampled),indent=2))
    except (AssertionError,KeyError,ValueError,OSError,StopIteration,TypeError) as e:
        print(json.dumps({"actual_route_qualified":False,"actual_art_acceptance_pending":True,"reason":str(e) or type(e).__name__}));return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
