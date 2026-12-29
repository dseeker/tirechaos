"""Held source-only comparator for genuine Web hard-impact scope contact.
No native claim; no terminal/repeat substitution for this capture gate.
Independent served PCK/export provenance and real input/terminal checks remain mandatory.
"""
import argparse,base64,hashlib,io,json,math
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
ARMS=("stock","solid","scope","negative")
OFFSETS=[0,1,3,6,9,12]
TARGET="B0-SITE-07"
SOURCE_CENTER=(28.719635,139.30476,-.268119)
SOURCE_ATLAS="res://assets/impact_fx/contact_chips.png"
SOURCE_SHADER="res://shaders/impact_contact_sprite_web.gdshader"
PHYSICAL_EVENTS={"launch","career_launch_loadout","career_launch_energy","career_hit","score","career_light_carton_impact","audio_cue","impact_cinematic_enter","slow_motion_enter"}
def load_png(row):
    raw=base64.b64decode(row["png"],validate=True)
    assert 0<len(raw)<=2_000_000
    with Image.open(io.BytesIO(raw)) as im:
        assert im.format=="PNG";im.verify()
    with Image.open(io.BytesIO(raw)) as im:
        im.load();assert im.size==(960,540)==tuple(row["actual_image_size"])
        rgb=im.convert("RGB")
    assert max(ImageStat.Stat(rgb).stddev)>.1
    return rgb,hashlib.sha256(raw).hexdigest()
def load(path,arm):
    q=json.loads(path.read_text())
    assert q["state"]=="captured" and not q["error"] and q["target"]==TARGET and q["capture_only_not_terminal"]
    assert q["actual_target_draws"]<=180 and len(q["rows"])==len(OFFSETS)
    assert [r["offset_from_first_observed_hit"] for r in q["rows"]]==OFFSETS and q["pre"]["offset_from_first_observed_hit"]==-1
    launch=[e for e in q["events"] if e["event"]=="launch"]
    loadout=[e for e in q["events"] if e["event"]=="career_launch_loadout"]
    assert len(launch)==len(loadout)==1
    l=launch[0];assert l["data"]["aim"]==0 and l["data"]["speed"]==13 and l["data"]["stage"]==0 and l["data"]["career_tire_id"]=="child_bike" and l["data"]["shots_left"]==4
    assert math.isclose(loadout[0]["data"]["tire_mass_kg"],.36,abs_tol=1e-6) and loadout[0]["data"]["stage_hit_count"]==0
    hits=[e for e in q["events"] if e["event"]=="career_hit"]
    assert len(hits)==1 and hits[0]==q["actual_first_hit"]
    h=hits[0];hd=h["data"]
    assert hd["target"]==TARGET and hd["evidence_type"]=="solver_manifold" and hd["evidence_ns"]>0 and hd["category"]=="BROKEN TARGET"
    assert h["tick"]>0 and h["run_id"]==l["run_id"]
    carton=[e["data"] for e in q["events"] if e["event"]=="career_light_carton_impact"]
    assert len(carton)==1 and carton[0].get("direct") and carton[0].get("evidence_type")=="solver_manifold" and carton[0]["target"]==TARGET and carton[0]["impact_impulse_ns"]>0 and carton[0]["body_mass_kg"]>0 and math.isclose(carton[0]["fragment_mass_kg"],carton[0]["body_mass_kg"],abs_tol=1e-6) and carton[0]["fragment_momentum_error_ns"]<1e-4
    score=[e["data"] for e in q["events"] if e["event"]=="score" and e["data"].get("target")==TARGET]
    assert len(score)==1 and score[0]["points"]>0
    spectacle=[e["data"] for e in q["events"] if e["event"]=="impact_spectacle"]
    assert len(spectacle)==1 and spectacle[0]["impulse_ns"]>0 and spectacle[0]["material_kind"]==0 and math.dist(spectacle[0]["position"],SOURCE_CENTER)<1
    assert any(e["event"]=="audio_cue" and e["data"].get("cue")=="wood" for e in q["events"])
    expect_global=arm=="solid";expect_scope=arm=="scope";expect_hard=arm in ("solid","scope")
    rows=[q["pre"],*q["rows"]];images=[];hashes=[];bursts=[];wood=[]
    for r in rows:
        w=r["witness"];assert w["actual_read_only"] and not w["truncated"] and w["run_id"]==l["run_id"] and w["game_tick"]==r["tick"]
        assert w["actual_adapters"]=={"surface_fx_textured":expect_global,"impact_chip_atlas":expect_global,"material_shard_tier":expect_global,"impact_material_only":expect_scope,"hard_impact_atlas":expect_hard,"hard_impact_shards":expect_hard}
        ins=w["actual_inspection"]
        assert ins["shared_world"] and ins["separate_from_gameplay_camera"] and ins["game_camera_still_actual"] and ins["inspection_current"] and ins["pose"]==r["actual_projection_camera"]
        assert r["actual_source_center_framed"] and ins["size"]==[960,540]
        rgb,digest=load_png(r);images.append(rgb);hashes.append(digest)
        if r is rows[0]:
            assert TARGET not in w["hit_ids"] and not w["bursts"]
        else:
            assert TARGET in w["hit_ids"]
            bursts.extend(b for b in w["bursts"] if b.get("reported"))
            wood.extend(m for m in w["material_shards"] if m["kind"]==0 and not m["rolling_contact"])
    assert any(r["actual_tire_framed"] for r in q["rows"])
    assert bursts and all(b["valid"] and b["actual_candidate_count"]==1 for b in bursts)
    assert len({b["actual_age"] for b in bursts})>1 and any(b["actual_emitting"] for b in bursts)
    assert all(math.dist(b["position"],SOURCE_CENTER)<1 for b in bursts)
    if expect_hard:
        assert all(b["actual_mesh"]=="QuadMesh" and b["actual_source_atlas"]==SOURCE_ATLAS and b["actual_shader"]==SOURCE_SHADER and b["actual_shadow"]==0 and b["reported"]["texture_only"] for b in bursts)
        assert wood and max(m["actual_visible"] for m in wood)>=1 and max(m["actual_tumbled"] for m in wood)>=1
        bindings=[b for m in wood for b in m["actual_mesh_bindings"]]
        assert len({b["geometry_sha256"] for b in bindings})>=2
        assert all(b["mesh_type"]=="ArrayMesh" and b["vertices"]>=60 and b["vertices"]==b["normals"]==b["uv"] and b["actual_texture"]=="res://assets/terrain/farm_wood_albedo.jpg" and not b["emission"] and b["shadow"]==0 for b in bindings)
        assert any(e.get("actual_framed") for b in bindings for e in b["actual_transforms"])
    else:
        assert all(b["actual_mesh"]=="BoxMesh" and not b["actual_source_atlas"] and not b["reported"]["texture_only"] for b in bursts)
        assert not wood
    physical=lambda r: {k:r["witness"][k] for k in ("body","velocity","angular_velocity","game_time","distance","score","hit_ids","hit_ledger","state")}
    events=[{"event":e["event"],"tick":e["tick"],"physics_from_launch":e["physics_frame"]-l["physics_frame"],"data":e["data"]} for e in q["events"] if e["event"] in PHYSICAL_EVENTS]
    return {"arm":arm,"q":q,"images":images,"hashes":hashes,"physical":[physical(r) for r in rows],"events":events,"inspection":[r["actual_projection_camera"] for r in rows],"relative_draw_ids":[[r["process_frame"]-l["process_frame"],r["physics_frame"]-l["physics_frame"],r["tick"]] for r in rows],"game_cameras":[r["witness"]["actual_game_camera"] for r in rows],"burst_meshes":sorted({b["actual_mesh"] for b in bursts}),"actual_medium_wood_visible_peak":max([m["actual_visible"] for m in wood]+[0])}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    for a in ARMS:p.add_argument("--"+a,required=True,type=Path)
    p.add_argument("--output",required=True,type=Path);args=p.parse_args()
    res={a:load(getattr(args,a),a) for a in ARMS};base=res["stock"]
    for a,r in res.items():
        for k in ("physical","events","inspection","relative_draw_ids"):assert r[k]==base[k],(a,k,"actual legal source/camera parity mismatch")
    def delta(a,b):
        d=ImageChops.difference(a,b)
        return sum(max(px)>8 for px in d.getdata())
    comparison={a:[delta(x,y) for x,y in zip(base["images"],r["images"])] for a,r in res.items() if a!="stock"}
    assert any(x>y for x,y in zip(comparison["scope"][1:],comparison["negative"][1:])),"actual scoped effect pixel delta must exceed negative control drift"
    report={"actual_first_hit":base["q"]["actual_first_hit"],"actual_web_capture_only_not_terminal":True,"actual_fully_decoded_png_count":sum(len(r["hashes"]) for r in res.values()),"actual_same_physics_event_and_inspection_camera":True,"actual_gameplay_camera_exact":{a:r["game_cameras"]==base["game_cameras"] for a,r in res.items()},"actual_capture_png_sha256":{a:r["hashes"] for a,r in res.items()},"actual_burst_meshes":{a:r["burst_meshes"] for a,r in res.items()},"actual_medium_wood_visible_peak":{a:r["actual_medium_wood_visible_peak"] for a,r in res.items()},"actual_gt8_pixel_delta":comparison,"visual_acceptance":False,"production_promotion":False}
    args.output.write_text(json.dumps(report,indent=2)+"\n")
if __name__=="__main__":main()
