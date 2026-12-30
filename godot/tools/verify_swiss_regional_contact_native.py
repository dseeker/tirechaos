#!/usr/bin/env python3
"""Independent candidate Swiss real source contact native technical gate; never editorial approval."""
import argparse,hashlib,json,pathlib,math,sys
from PIL import Image,ImageDraw
p=argparse.ArgumentParser();p.add_argument("raw",type=pathlib.Path);a=p.parse_args()
def unique(rows):
    out={}
    for k,v in rows:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def load(s):return json.loads(s,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
errors=[];report={"technical_gate_passed":False,"public_media_eligible":False,"editorial_accepted":False,"physical_gpu_qualified":False}
def need(ok,label):
    if not ok:errors.append(label)
try:
    d=load((a.raw/"candidate-capture.json").read_text());fs=d["frames"];c=d["capture_clock"]
    t=[load(s) for s in (a.raw/"runtime.jsonl").read_text().splitlines() if s.strip()]
    camera=d["camera_type"];manual=1 if camera=="formation-drone" else 0
    need(d["source_commit"]=="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" and d["base_public_tag"]=="v0.4.6-preview" and d["candidate_commit"]=="4b38bf62f9981965e11aa05260e7f427b8b7a026" and d["availability"]=="unpublished_candidate" and not d["public_media_eligible"] and not d["editorial_accepted"] and not d["physical_gpu_qualified"],"actual exact held source only")
    need(d["renderer"]=="forward_plus" and d["driver"]=="vulkan" and d["physics_hz"]==120 and abs(d["render_scale"]-1)<1e-6 and d["settings"]["quality"]==2 and d["settings"]["film_look"] and d["settings"]["contact_shadows"] and d["settings"]["lens_strength"]==1 and not d["settings"]["reduce_motion"],"actual full native High/Film/render scale")
    need(camera in ("skate","formation-drone") and not d["errors"] and d["actual_native_raw_complete"],"actual complete real manual source camera")
    need(d["trace_sha256"]==sha(a.raw/"runtime.jsonl"),"actual source trace SHA")
    l=d["actual_source_launch"]
    need(l["actual_legal_atlas"] and l["no_direct_body_or_camera_mutation"] and l["tire"]=="heavy_truck" and abs(l["heading"]-90)<.01 and abs(l["power"]-10)<=.25 and l["source_target"]=="SWISS-TARGET-7615" and l["source_target_count"]==8977,"actual original legal known Atlas route")
    exposure_expected=320 if d["exposure_on"] else 640
    need(abs(l["actual_stage_exposure_before"]["stage_shutter"]-exposure_expected)<.1,"actual source stage exposure before legal launch")
    need(c["fps"]==30 and c["physics_hz"]==120 and c["expected_ticks"]==4 and c["warmup_consecutive"]>=3 and len(c["frame_rows"])==90 and c["actual_physics_ticks"]==360 and abs(c["actual_unscaled_total"]-3)<.002,"actual fixed offline draw clock")
    need(len(fs)==90 and all(f["index"]==i and f["state"]=="RUNNING" and f["manual_view"]==manual and f["actual_source_camera"]==("FORMATION DRONE" if manual else "SKATE CAM") and abs(f["time_scale"]-1)<1e-6 for i,f in enumerate(fs)),"actual uninterrupted 90 source camera draws")
    need(all(fs[i]["physics_tick"]-fs[i-1]["physics_tick"]==4 and fs[i]["process_frame"]-fs[i-1]["process_frame"]==1 for i in range(1,len(fs))),"actual source 4 solver ticks/process")
    seen=set()
    for i,f in enumerate(fs):
        r=c["frame_rows"][i]
        need(r["accepted"] and r["physics_tick"]==f["physics_tick"]==r["post_physics_tick"] and r["process_frame"]==f["process_frame"]==r["post_process_frame"],"actual native same source/draw "+str(i))
        need(f["path"]==f"frame_{i:04d}.png" and f["actual_framebuffer"]==[1280,720] and f["draw_calls"]>0 and f["primitives"]>0,"actual decoded framebuffer witness "+str(i))
        file=a.raw/f["path"];need(f["sha256"]==sha(file),"actual frame SHA "+str(i));seen.add(f["sha256"])
        with Image.open(file) as im:im.load();need(im.size==(1280,720),"actual PNG dimensions "+str(i))
    need(len(seen)==90,"actual 90 unique native frames")
    h=d["actual_source_hit"]["data"];fx=d["actual_source_contact_fx"]["data"];ledger=d["actual_contact_ledger"]
    hits=[r for r in t if r["event"]=="physical_target_hit" and r["data"].get("id")=="SWISS-TARGET-7615"];effects=[r for r in t if r["event"]=="swiss_contact_fx" and r["data"].get("id")=="SWISS-TARGET-7615"]
    need(len(hits)==len(effects)==1 and hits[0]["physics_tick"]==effects[0]["physics_tick"] and hits[0]["data"]==h and effects[0]["data"]==fx,"actual one same source accepted physical manifold and source presentation")
    need(h["id"]=="SWISS-TARGET-7615" and h["category"]=="chalet_crate" and h["base_points"]==440 and h["score"]==494 and h["normal_impulse_ns"]>=50 and h["speed_mps"]>=9.5 and abs(h["normal_impulse_ns"]-ledger["evidence_ns"])<.001,"actual same strong accepted real contact")
    need(fx["id"]==h["id"] and fx["source_category"]==h["category"] and fx["position"]==h["point"] and int(fx["material_kind"])==0 and abs(fx["impulse_ns"]-h["normal_impulse_ns"])<.001 and fx["energy_is_visual_proxy_not_transfer"] and fx["actual_native_spawn"],"actual native material event from same accepted source")
    mesh=fx["actual_bound_chip_mesh"];medium=mesh.get("medium_shards",{})
    need(mesh["texture_only"] and mesh["source_atlas"]=="res://assets/impact_fx/contact_chips.png" and mesh["actual_particle_count"]>0 and medium.get("count",0)>0,"actual textured fine and real medium shard source positive")
    hit_tick=hits[0]["physics_tick"];pair_pre=pair_after=whole=fx_readable=medium_active=0
    for f in fs:
        tire=f["body_full"] and f["body_clear"] and f["camera_ground_clearance_m"]>.3 and .09<=f["body_height_ratio"]<=.85
        whole+=int(tire);target=f["target_projection"];pair=tire and target["whole"] and target["terrain_clear"] and target["height_ratio"]>=.03
        if pair and f["physics_tick"]<hit_tick:pair_pre+=1
        if pair and f["physics_tick"]>=hit_tick and f["target_displacement"]>.10 and f["target_speed"]>.5:pair_after+=1
        if pair and f["fx"]["actual_live_spectacle_nodes"]>0 and f["fx"]["actual_active_emitters"]>0:fx_readable+=1
        if pair and any(b.get("actual_visible",0)>0 for b in f["fx"]["actual_material_batches"]):medium_active+=1
    need(fs[0]["physics_tick"]<hit_tick<=fs[15]["physics_tick"],"actual source contact inside early readable action")
    need(whole>=65 and pair_pre>=3 and pair_after>=8 and fx_readable>=4 and medium_active>=3,"actual projected tire/target and real effect-active frame gate, separate raster art review")
    max_disp=max(f["target_displacement"] for f in fs);peak=max(f["target_speed"] for f in fs)
    need(max_disp>=4. and peak>=8.,"actual target physically displaced strongly, not fake particles")
    need(all(abs(f["exposure"]["stage_shutter"]-exposure_expected)<.1 for f in fs),"actual source stage exposure remains selected")
    report.update({"camera_type":camera,"exposure_on":d["exposure_on"],"actual_adapter":d["adapter"],"actual_source_hit":h,"actual_native_fx":mesh,"actual_target_displacement_m":max_disp,"actual_target_peak_mps":peak,"whole_tire_frames":whole,"pair_pre_frames":pair_pre,"pair_after_frames":pair_after,"actual_emitter_pair_frames":fx_readable,"actual_medium_pair_frames":medium_active,"actual_unique_pngs":len(seen),"actual_lens_effects":d["actual_lens_effects"]})
    hit_frame=min(range(len(fs)),key=lambda i:abs(fs[i]["physics_tick"]-hit_tick))
    picks=[0,max(0,hit_frame-2),hit_frame,min(89,hit_frame+5),min(89,hit_frame+20),89]
    board=Image.new("RGB",(960,876),"#111923");draw=ImageDraw.Draw(board)
    for k,i in enumerate(picks):
        x=(k%2)*480;y=(k//2)*292
        with Image.open(a.raw/fs[i]["path"]) as im:
            im=im.convert("RGB");im.thumbnail((480,270));board.paste(im,(x,y+22))
        draw.text((x+4,y+4),f"{camera} | {i} | {fs[i]['body_speed']*3.6:.0f} km/h",fill="white")
    board.save(a.raw/"technical-contact-board.jpg",quality=90)
except Exception as e:errors.append(str(e))
report["errors"]=errors;report["technical_gate_passed"]=not errors
(a.raw/"candidate-native-verification.json").write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
print(json.dumps(report,indent=2));sys.exit(bool(errors))
