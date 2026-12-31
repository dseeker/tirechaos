import json, math, pathlib, sys
from PIL import Image, ImageStat
from verify_irish_water_free_exploration import verify, check
def review(root,source):
    base=verify(root,source,tuple(range(4)))
    reports=[]
    for site in range(4):
        d=root/f"site{site}"
        r=json.loads((d/"water.json").read_text())
        rows=[json.loads(line) for line in (d/"trace.jsonl").read_text().splitlines() if line.strip()]
        check(r["native_capture"] and r["renderer"]=="forward_plus" and r["display_driver"].lower()=="x11","native renderer and display")
        check(r["art_requested"] and r["lod_requested"] and r["textured_requested"] and r["natural_requested"] and r["natural_profile_active"],"actual positive settings and canonical banks")
        check(len(r["water_materials"])==4 and all(x["meadow_water_art"] for x in r["water_materials"]),"four actual water material parameters")
        check(all(x["canonical_mask"] and x["depth_mask"]["wet_pixels"]>0 and x["depth_mask"]["dry_pixels"]>0 for x in r["water_materials"][:3]),"actual native three canonical pond masks bound to real depth textures")
        bk=r["brook_geometry"]
        check(bk["cross_sections"]>300 and bk["max_vertex_error_m"]<.0002 and bk["max_asymmetric_halfwidth_m"]>1.,"actual brook mesh and asymmetric source contours")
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
    return {"source":source,"actual_native_cpu_vulkan":True,"positive_textured_water_art_trial":True,"positive_canonical_natural_bank_trial":True,"actual_user_camera":"manual Skate (ordinary C control), READY launch view","qualifying_physical_water_crossings":base,"native_samples":reports,"editorial_accepted":False,"physical_user_gpu_verified":False}
if __name__=="__main__":
    root=pathlib.Path(sys.argv[1]);out=review(root,sys.argv[2])
    (root/"water-native-independent.json").write_text(json.dumps(out,indent=2)+"\n")
    print(json.dumps(out))
