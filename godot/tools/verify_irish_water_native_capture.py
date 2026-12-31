import json, math, pathlib, sys, hashlib
from PIL import Image, ImageStat, ImageChops
from verify_irish_water_free_exploration import verify, check
def review(root,source):
    base=verify(root,source,tuple(range(4)))
    reports=[]
    for site in range(4):
        d=root/f"site{site}"
        r=json.loads((d/"water.json").read_text())
        rows=[json.loads(line) for line in (d/"trace.jsonl").read_text().splitlines() if line.strip()]
        check(r["native_capture"] and r["renderer"]=="forward_plus" and r["display_driver"].lower()=="x11","native renderer and display")
        check(r["art_requested"] and r["lod_requested"] and r["textured_requested"] and r["natural_requested"] and r["natural_profile_active"] and r["pool_requested"] and r["pool_profile_active"],"actual positive settings, canonical banks and pool-riffle source")
        check(len(r["water_materials"])==4 and all(x["meadow_water_art"] for x in r["water_materials"]),"four actual water material parameters")
        check(all(x["canonical_mask"] and x["depth_mask"]["wet_pixels"]>0 and x["depth_mask"]["dry_pixels"]>0 for x in r["water_materials"][:3]),"actual native three canonical pond masks bound to real depth textures")
        bk=r["brook_geometry"]
        check(bk["cross_sections"]>300 and bk["actual_vertices"]==bk["cross_sections"]*9 and bk["max_vertex_error_m"]<.0002 and bk["max_depth_color_error_m"]<.005,"all actual brook mesh vertices and sampled physical depth")
        check(bk["min_width_m"]<5. and bk["max_width_m"]>10. and bk["max_asymmetric_halfwidth_m"]>2.,"actual variable asymmetric pools and riffles")
        shore=r["shoreline_inspection"]
        overview=Image.open(d/shore["original_png"]).convert("RGB")
        check(shore["kind"]=="fixed_environment_inspection_not_gameplay" and shore["after_actual_crossing"] and not shore["tire_pose_edited"] and overview.size==(1280,720) and max(overview.getextrema()[0])-min(overview.getextrema()[0])>25,"separate original fixed diagnostic shoreline raster")
        check(sum(r["lod_counts"].values())==54 and r["lod_counts"]["2"]>0 and r["actual_lod"]["actual_uploaded_tiles"]==54,"actual native render LOD uploaded")
        launch=next(x for x in rows if x["event"]=="launch")
        entry=next(x for x in rows if x["event"]=="water_entry" and x["data"]["pond"]==site)
        spray=next(x for x in rows if x["event"]=="water_spray" and x["data"]["pond"]==site)
        check(entry["physics_tick"]==spray["physics_tick"],"first actual water spray tied to genuine contact")
        frames=r["native_frames"]
        check(len(frames)>=4 and frames[0]["name"]=="ready_bank" and frames[-1]["name"]=="far_dry_exit","actual ready to dry exit sequence")
        check(frames[0]["state"]=="READY" and frames[0]["tire_frozen"] and frames[0]["water_query"]==-1 and frames[0]["rendered_engine_tick"]<=launch["physics_tick"],"actual ready dry bank before legal launch")
        check(frames[-1]["state"]=="RUNNING" and frames[-1]["water_query"]==-1 and not frames[-1]["tire_frozen"] and frames[-1]["camera_shot"]==8,"actual continuing dry bank in Skate")
        valid=0;textured_valid=0;decoded=[]
        for f in frames:
            name=f["name"]
            im=Image.open(d/(name+".png")).convert("RGB")
            check(im.size==(1280,720) and f["width"]==1280 and f["height"]==720,"decoded original full resolution")
            check(max(im.getextrema()[0])-min(im.getextrema()[0])>25,"nonblank actual native frame")
            check(f["camera_manual"]==8 and f["camera_current"],"actual ordinary user-selected Skate camera current")
            check(0<=f["rendered_engine_tick"]-f["observed_engine_tick"]<=8,"frame bound to actual solver observation")
            if name.startswith("spray_"):
                check(0<=f["rendered_engine_tick"]-entry["physics_tick"]<=90,"first genuine spray time window")
                fx=f["actual_splash"]
                if f["camera_shot"]==8 and f["tire_in_frustum"] and fx["sources"]>0 and fx["drops_in_view"]+fx["mist_in_view"]+fx["sheets_in_view"]>0:
                    valid+=1
                    drops=any(b["role"]=="drops" and b["mesh"]=="QuadMesh" and b["atlas"]=="res://assets/surface_fx/contact_atlas.png" and b["atlas_row"]==6 and b["shader"]=="res://shaders/surface_contact_particle.gdshader" and b["actual_visible_instances"]>0 for b in fx["bindings"])
                    mist=any(b["role"]=="mist" and b["mesh"]=="QuadMesh" and b["atlas"]=="res://assets/surface_fx/contact_atlas.png" and b["atlas_row"]==7 and b["shader"]=="res://shaders/surface_contact_cloud.gdshader" and b["actual_visible_instances"]>0 for b in fx["bindings"])
                    source_fx=any(s["enabled"] and s["actual_water_entry_record"] and s["native_soft_depth"] and s["physical_colliders"]==0 for s in fx["source_snapshots"])
                    if fx["textured"] and drops and mist and source_fx and fx["drops_in_view"]>0 and fx["mist_in_view"]>0:textured_valid+=1
                decoded.append({"name":name,"source_water_entry_tick":entry["physics_tick"],"observed_engine_tick":f["observed_engine_tick"],"rendered_engine_tick":f["rendered_engine_tick"],"camera":f["camera_label"],"tire_framed":f["tire_in_frustum"],"splash":fx,"frame_mean_rgb":ImageStat.Stat(im).mean})
        check(valid>=2 and textured_valid>=2,"at least two actual Skate pixels framed bound native soft-depth atlas water source, real spray and tire")
        reports.append({"site":site,"actual_entry_tick":entry["physics_tick"],"frame_count":len(frames),"actual_framed_splash_samples":valid,"actual_textured_samples":textured_valid,"water_materials":r["water_materials"],"actual_lod":r["actual_lod"],"brook_geometry":bk,"shoreline_inspection":shore,"shoreline_mean_rgb":ImageStat.Stat(overview).mean,"decoded_splash_samples":decoded})
    return {"source":source,"actual_native_cpu_vulkan":True,"positive_textured_water_art_trial":True,"positive_canonical_natural_bank_trial":True,"positive_pool_riffle_trial":True,"actual_user_camera":"manual Skate (ordinary C control), READY launch view","qualifying_physical_water_crossings":base,"native_samples":reports,"editorial_accepted":False,"physical_user_gpu_verified":False}
def review_reaches(root,source):
    names=("north_pool","narrow_riffle","central_bend","broad_reach","south_riffle","lower_pool")
    arms=[]
    for arm in ("negative","positive"):
        d=root/f"views-{arm}";r=json.loads((d/"pool-views.json").read_text())
        check(r["source_sha"]==source and r["arm"]==arm and r["pool_active"] is (arm=="positive") and r["natural_banks_active"],"actual matched native source/pool activation")
        check(r["renderer"]=="forward_plus" and r["display_driver"].lower()=="x11" and r["actual_lod"]["actual_uploaded_tiles"]==54,"actual native matched wetland LOD")
        check(len(r["rows"])==7 and r["rows"][0]["name"]=="00-actual-ready" and not r["rows"][0]["inspection_only"],"one actual READY and six matched reach diagnostics")
        for i,row in enumerate(r["rows"]):
            if i:
                check(row["inspection_only"] and row["name"]==f"{i:02d}-{names[i-1]}" and row["camera_clearance_m"]>10.,"actual labeled reach diagnostic and camera clearance")
                check(min(row["reach"]["actual_collision_wet_halfwidths"])>.5 and .10<row["reach"]["actual_center_depth"]<.30,"actual wet shallow reach geometry")
            p=d/row["path"];im=Image.open(p).convert("RGB")
            check(im.size==(1280,720) and hashlib.sha256(p.read_bytes()).hexdigest()==row["sha256"] and max(im.getextrema()[0])-min(im.getextrema()[0])>25,"original decoded native reach PNG")
            check(row["score"]==0 and row["hits"]==0 and row["tire_position"]==r["rows"][0]["tire_position"],"no actual tire or score alteration")
        arms.append((d,r))
    (d0,a),(d1,b)=arms
    reports=[];widths=[[],[]]
    for i,(r0,r1) in enumerate(zip(a["rows"],b["rows"])):
        check(r0["name"]==r1["name"],"matched actual native view name")
        if i:
            for field in ("camera_eye","camera_focus","camera_rotation"):
                check(math.dist(r0[field],r1[field])<.0002,"strict same absolute actual inspection camera")
            check(abs(r0["fov"]-r1["fov"])<.0001 and r0["reach"]["center"]==r1["reach"]["center"] and r0["reach"]["level"]==r1["reach"]["level"],"matched actual source centerline and water level")
            widths[0].append(sum(r0["reach"]["actual_collision_wet_halfwidths"]));widths[1].append(sum(r1["reach"]["actual_collision_wet_halfwidths"]))
        im0=Image.open(d0/r0["path"]).convert("RGB");im1=Image.open(d1/r1["path"]).convert("RGB")
        dif=ImageChops.difference(im0,im1)
        reports.append({"name":r0["name"],"inspection_only":bool(i),"mean_absolute_rgb_diff":ImageStat.Stat(dif).mean,"baseline_reach":r0["reach"],"candidate_reach":r1["reach"],"actual_matched_eye":r0["camera_eye"],"original_baseline_sha256":r0["sha256"],"original_candidate_sha256":r1["sha256"]})
    check(max(widths[1])-min(widths[1])>max(widths[0])-min(widths[0]) and sum(abs(a-b)>=1. for a,b in zip(*widths))>=3,"actual sampled pool/riffle wet breadth exceeds baseline variation at distinct matched reaches")
    return {"actual_matched_native_views":reports,"actual_baseline_reach_widths_m":widths[0],"actual_candidate_reach_widths_m":widths[1],"editorial_accepted":False}
if __name__=="__main__":
    root=pathlib.Path(sys.argv[1]);out=review(root,sys.argv[2]);out["matched_reaches"]=review_reaches(root,sys.argv[2])
    (root/"water-native-independent.json").write_text(json.dumps(out,indent=2)+"\n")
    print(json.dumps(out))
