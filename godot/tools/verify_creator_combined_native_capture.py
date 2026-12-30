#!/usr/bin/env python3
"""Native candidate capture technical gate; never self-accepts editorial."""
import argparse,hashlib,json,math,pathlib,sys
from PIL import Image,ImageDraw
p=argparse.ArgumentParser();p.add_argument("raw",type=pathlib.Path);p.add_argument("--expected-art",choices=("on","off"),required=True);a=p.parse_args()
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
    d=load((a.raw/"candidate-capture.json").read_text())
    t=[load(s) for s in (a.raw/"runtime.jsonl").read_text().splitlines() if s.strip()]
    fs=d["frames"];contacts=d["direct_contacts"];view=d["camera_choice"]
    need(d["base_public_source"]=="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" and d["base_public_tag"]=="v0.4.6-preview" and d["candidate_source"]=="50dc3025d47a2ec14112c2470e0a4a39b2d2073e" and d["route_source"]=="50dc3025d47a2ec14112c2470e0a4a39b2d2073e" and d["reference_v5_route"]=="16735370cc15cec47d15545f07cbb0832679459e" and d["availability"]=="unpublished_candidate" and not d["public_media_eligible"] and not d["editorial_accepted"] and not d["physical_gpu_qualified"],"actual exact held candidate source, no released media")
    need(d["recipe"]=="steep-landing-v5" and view in (0,1,2) and d["camera_type"]==("skate","formation-drone","close-follow")[view] and d["expected_camera_review"] and not d["errors"] and d["native_raw_complete"],"actual selected original public camera route")
    need(d["actual_renderer"]=="forward_plus" and d["actual_driver"]=="vulkan" and d["actual_physics_hz"]==120 and abs(d["actual_render_scale"]-1)<1e-6 and d["settings"]["quality"]==2 and d["settings"]["film_look"] and d["settings"]["contact_shadows"] and d["settings"]["lens_strength"]==1 and not d["settings"]["reduce_motion"],"actual full native High / Film / optics settings")
    need(d["trace_sha256"]==sha(a.raw/"runtime.jsonl"),"actual source trace SHA")
    c=d["capture_clock"];prefix=(7 if view==1 else 11);total=120+prefix
    need(d["actual_route_prefix"]==prefix,"exact source-qualified per-camera live capture start")
    need(c["fps"]==30 and c["physics_hz"]==120 and c["expected_ticks"]==4 and c["warmup_consecutive"]>=3 and len(c["frame_rows"])==total and c["actual_physics_ticks"]==4*total and abs(c["actual_unscaled_total"]-total/30)<.002,"actual fixed offline draw clock")
    need(len(fs)==120 and all(f["index"]==i and f["route_frame_index"]==i+prefix and f["running"] and f["camera_choice"]==view and abs(f["time_scale"]-1)<1e-6 for i,f in enumerate(fs)),"actual uninterrupted 120 native frames")
    need(all(fs[i]["tick"]-fs[i-1]["tick"]==4 and fs[i]["process_frame"]-fs[i-1]["process_frame"]==1 for i in range(1,len(fs))),"actual source four physical ticks/process")
    seen=set()
    for i,f in enumerate(fs):
        r=c["frame_rows"][i+prefix]
        need(r["accepted"] and r["physics_tick"]==f["tick"]==r["post_physics_tick"] and r["process_frame"]==f["process_frame"]==r["post_process_frame"],"actual same source/render frame "+str(i))
        need(f["path"]==f"frame_{i:04d}.png" and f["actual_framebuffer"]==[1280,720] and f["draw_calls"]>0 and f["primitives"]>0,"actual framebuffer/draw witness "+str(i))
        file=a.raw/f["path"]
        need(f["sha256"]==sha(file),"actual PNG hash "+str(i));seen.add(f["sha256"])
        with Image.open(file) as im:im.load();need(im.size==(1280,720),"actual PNG decode dimensions "+str(i))
    need(len(seen)==120,"actual moving native frames not repeats")
    art=d["actual_art"];expected_art=a.expected_art=="on"
    need(d["art_expected"] is expected_art and art["actual_enabled"] is expected_art,"actual matched native art feature expectation")
    need(len(art["original_geometry_sha"])==64 and len(art["original_collider_sha"])==64 and art["original_ground_face_count"]>0 and art["original_collider_face_count"]>0 and len(art["ramp_collider_size"])==3 and all(abs(x-y)<1e-5 for x,y in zip(art["ramp_collider_size"],[3,.23,1.8])),"actual original source hull/mesh identity")
    if expected_art:
        need(len(art["actual_ground_textures"])==9 and art["scenic_faces"]>1000 and art["scenic_count"]>=60 and art["boundary_vertices"]>100 and art["scenic_collision_objects"]==0 and art["tree_mesh_batches"]>0 and art["ramp_visual_count"]>=20,"actual native source terrain/forest and bounded ramp art")
    else:
        need(art["scenic_count"]==0 and art["scenic_faces"]==0 and art["ramp_visual_count"]==0,"actual stock original art no optional nodes")
    l=d["launch"];life=d["camera_lifecycle"]["at_launch"];expected_mount=view!=0
    need(l["recordless"] and l["no_body_or_camera_write"] and l["actual_launches"]==1 and l["heading"]==0 and l["power"]==14 and l["tire"]=="suv" and l["drop"]==22,"actual original legal editor/Launch")
    expected_layout=[(0,9.6,.3),(0,14.9,-.10),(1,16.9,.05),(3,18,-.3),(0,23,.4),(1,26,.6),(0,31,-.47)]
    actual_layout=[(int(o["kind"]),float(o["x"]),float(o["z"])) for o in l["layout"]]
    need(len(actual_layout)==len(expected_layout) and all(a[0]==b[0] and abs(a[1]-b[1])<.001 and abs(a[2]-b[2])<.001 for a,b in zip(actual_layout,expected_layout)) and abs(l["roughness"]-.4)<.001,"actual exact imported V5 legal corridor")
    need(life["seeded"]==expected_mount and life["mount_count"]==int(expected_mount),"actual source single camera launch handoff or original Skate")
    launches=[r for r in t if r["event"]=="sandbox_launch"]
    need(len(launches)==1 and abs(launches[0]["data"]["power"]-l["power"])<1e-5,"actual one source launch trace")
    tr={}
    for c_ in contacts:
        matches=[r for r in t if r["event"]=="sandbox_contact" and r["data"]["prop"]==c_["prop"] and abs(r["physics_tick"]-c_["tick"])<=1]
        if len(matches)==1 and not d["initial_props"][c_["prop"]]["frozen"]:tr[c_["prop"]]=(c_,matches[0])
    need(len(tr)>=2,"two distinct actual dynamic direct contacts")
    first=min((v[0]["tick"] for v in tr.values()),default=-1)
    peak=max((v[0]["actual_speed_mps"] for v in tr.values()),default=0.)
    speeds=sorted((float(v[0]["actual_speed_mps"]) for v in tr.values()),reverse=True)
    need(peak>=10.70 and len(speeds)>=2 and speeds[1]>=8.0,"actual V5 strong primary and second distinct dynamic contact")
    records=d["actual_contact_fx_records"];fx_events=[r for r in t if r["event"]=="creator_contact_fx"]
    need(d["actual_contact_fx_enabled"] is expected_art and not d["actual_contact_fx_unresolved"] and not any(r["event"]=="creator_contact_fx_unresolved" for r in t),"actual independent FX source no unresolved witness")
    live=sum(f["actual_contact_fx"]["actual_live_spectacle_nodes"]>0 and f["actual_contact_fx"]["actual_active_emitters"]>0 for f in fs)
    medium_live=sum(any(b.get("actual_visible",0)>0 for b in f["actual_contact_fx"]["actual_material_batches"]) for f in fs)
    if expected_art:
        need(len(records)==len(fx_events)==3 and {r["prop"] for r in records}=={"Prop_000","Prop_001","Prop_002"},"actual three distinct accepted source contact FX records")
        need([r["data"] for r in fx_events]==records,"actual original source native trace matches all emitted FX records")
        for r in records:
            name=r["prop"];m=r["actual_bound_chip_mesh"];medium=m.get("medium_shards",{})
            normal=r["actual_solver_normal"];impulse=r["actual_solver_impulse"];j=r["impulse_ns"];speed=r["actual_source_speed_mps"]
            need(name in tr and abs(r["accepted_frame"]-tr[name][0]["tick"])<=1 and abs(r["witness_frame"]-r["accepted_frame"])<=2 and r["source_manifold"]=="PhysicsDirectBodyState3D.get_contact_impulse" and r["actual_native_spawn"] and j>0 and speed>0,"actual matched accepted original dynamic source "+name)
            need(abs(abs(sum(x*y for x,y in zip(normal,impulse)))-j)<.01 and abs(math.sqrt(sum(x*x for x in r["actual_incoming"]))-speed)<.01 and abs(.5*j*speed-r["energy_j"])<.01 and r["energy_is_visual_proxy_not_transfer"],"actual read-only solver impulse/speed and visual energy proxy "+name)
            need(m["texture_only"] and m["source_atlas"]=="res://assets/impact_fx/contact_chips.png" and m["actual_particle_count"]>0 and medium.get("count",0)>0 and m["visual_only"],"actual native source fine textured and medium visual chips "+name)
        need(live>=4 and medium_live>=3,"actual live native emitters and medium material batches")
    else:
        need(not records and not fx_events and live==medium_live==0,"actual stock no new source contact FX")
    windows=[]
    for i in range(max(0,len(fs)-119)):
        seg=fs[i:i+120];lo,hi=seg[0]["tick"],seg[-1]["tick"]
        if not lo+24<=first<=hi-60:continue
        both=pre=whole=post=0;visible=set();moving_frames=[]
        for f in seg:
            tire=f["body_full"] and f["body_clear"] and f["clearance"]>.3 and .09<=f["body_height_ratio"]<=.80
            whole+=int(tire)
            live=[b for b in f["props"] if not b["actual"]["frozen"] and b["projection"]["whole"] and b["projection"]["terrain_clear"] and b["projection"]["height_ratio"]>=.025]
            moving=[b for b in live if b["id"] in tr and f["tick"]>=tr[b["id"]][0]["tick"] and b["speed"]>.5 and b["displacement"]>.10]
            if f["tick"]<first and tire and len(live)>=2:pre+=1
            if f["tick"]>=first and tire and len(moving)>=2:
                both+=1;visible.update(b["id"] for b in moving);moving_frames.append(f["index"])
            if f["tick"]>first and tire and f["body_speed"]>2:post+=1
        windows.append({"start_index":i,"end_index":i+119,"pre_pair_frames":pre,"dual_moving_frames":both,"whole_close_frames":whole,"post_motion_frames":post,"visible_dynamic_ids":sorted(visible),"dual_frame_indexes":moving_frames})
    windows.sort(key=lambda w:(w["dual_moving_frames"],w["whole_close_frames"],w["pre_pair_frames"]),reverse=True)
    best=windows[0] if windows else {}
    need(bool(best) and best["pre_pair_frames"]>=6 and best["dual_moving_frames"]>=8 and best["whole_close_frames"]>=91 and best["post_motion_frames"]>=15 and len(best["visible_dynamic_ids"])>=2,"actual strong contact-pair and continued-motion camera window")
    report.update({"expected_art":expected_art,"actual_contact_fx_records":records,"actual_live_fx_frames":live,"actual_live_medium_frames":medium_live,"actual_art":art,"camera_choice":view,"camera_type":d["camera_type"],"actual_adapter":d["actual_adapter"],"actual_direct_dynamic_contacts":sorted(tr),"peak_actual_contact_speed_mps":peak,"actual_dynamic_contact_speeds_mps":{k:v[0]["actual_speed_mps"] for k,v in tr.items()},"actual_route_prefix":prefix,"best_candidate_window":best,"actual_lens_effects":d["lens_effects"],"actual_unique_pngs":len(seen)})
    if best:
        contact_idx=min(range(len(fs)),key=lambda i:abs(fs[i]["tick"]-first))
        moves=best["dual_frame_indexes"]
        picks=[best["start_index"],max(best["start_index"],contact_idx-4),contact_idx,(moves[len(moves)//2] if moves else min(contact_idx+15,best["end_index"])),min(contact_idx+36,best["end_index"]),best["end_index"]]
        board=Image.new("RGB",(960,3*292),"#111923");draw=ImageDraw.Draw(board)
        for k,i in enumerate(picks):
            x=(k%2)*480;y=(k//2)*292
            with Image.open(a.raw/fs[i]["path"]) as im:
                im=im.convert("RGB");im.thumbnail((480,270));board.paste(im,(x,y+22))
            draw.text((x+4,y+4),f"{d['camera_type']} | actual frame {i} | {fs[i]['body_speed']*3.6:.0f} km/h",fill="white")
        board.save(a.raw/"technical-contact-board.jpg",quality=90)
except Exception as e:errors.append(str(e))
report["errors"]=errors;report["technical_gate_passed"]=not errors
(a.raw/"candidate-native-verification.json").write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
print(json.dumps(report,indent=2));sys.exit(bool(errors))
