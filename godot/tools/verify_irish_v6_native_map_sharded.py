#!/usr/bin/env python3
"""Independent old-vs-new native map, not an editorial or physical GPU gate."""
import hashlib,json,math,pathlib,re,sys
from PIL import Image,ImageChops,ImageStat
R=pathlib.Path(sys.argv[1]); S=sys.argv[2]; REF="ee978ee600d97f8a1b1b3482320bda0009437f78"
expected=set(sys.argv[3].split(",")); expected_count=int(sys.argv[4])
errors=[]; reports=[]; bank_nonzero=0
def ck(ok,m):
    if not ok: errors.append(m)
def dig(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def finite(a):return isinstance(a,list) and len(a)==3 and all(isinstance(x,(int,float)) and math.isfinite(x) for x in a)
def image(p,r):
    q=p/r["path"]; ck(q.parent==p and q.is_file(),"original path "+str(q))
    ck(dig(q)==r["sha256"],"original image SHA "+str(q))
    im=Image.open(q);im.load();im=im.convert("RGB")
    ck(im.size==(1280,720) and (r["width"],r["height"])==(1280,720),"full pixel "+str(q))
    ck(any(hi-lo>25 for lo,hi in im.getextrema()),"not blank "+str(q))
    return im
try:
    p=R/"v6"; q=R/"v5"; v=json.loads((p/"views.json").read_text()); old=json.loads((q/"views.json").read_text())
    ck((p/"native.exit").read_text().strip()=="0","native actual exit")
    ck(not re.search(r"SCRIPT ERROR:|Shader compilation failed|shader error|Parse Error:|Compile Error:|^FAIL ",(p/"native.log").read_text(errors="replace"),re.M|re.I),"runtime clean")
    ck(v["source_sha"]==S and v["reference_source_sha"]==REF and v["arm"]=="v6" and v["shard"]=="aggregate","current assembled exact source identity")
    assembly=json.loads((R/"assembly.json").read_text())
    ck(assembly["errors"]==[] and set(assembly["shards"])=={"opening","middle","far","new"},"all four independently exact native shards complete; no pooled waiver")
    ck(old["source_sha"]==REF and old["arm"]=="v5","historical exact source")
    ck(v["source_reference_sha256"]==dig(q/"views.json"),"immutable prior raw views")
    ck(v["renderer"]=="forward_plus" and v["driver"]=="vulkan" and re.search("llvmpipe|lavapipe",v["adapter"],re.I),"actual CPU Vulkan")
    en=v["engine"];ck(en["major"]==4 and en["minor"]==8 and en["status"]=="stable","actual Godot4.8 stable")
    ck(v["taa"] is True and v["msaa"]==1 and abs(v["scale"]-1)<1e-6,"native full quality TAA/MSAA2x")
    ck(v["profile"]=="res://scripts/irish_regional_terrain.gd" and v["actual_meadow_water"] and v["water_art"] and all(v["water_art"]),"actual Irish profile and water art")
    fs=v["feature_state"];ck(len(fs)==expected_count,f"all {expected_count} registry definitions")
    for k in expected:ck(fs.get(k,{}).get("runtime_effective") is True and fs.get(k,{}).get("saved") is False and fs.get(k,{}).get("cli_locked") is True,"actual fresh positive feature "+k)
    for k in ("irish_meadow_afternoon_review","impact_physics_clock_review"):
        ck(fs.get(k,{}).get("runtime_effective") is False and fs.get(k,{}).get("saved") is False and fs.get(k,{}).get("cli_locked") is True,"actual explicit negative "+k)
    rows=v["rows"]; prior=old["rows"]
    ck(len(rows)==40 and len(prior)==24 and len({r["name"] for r in rows})==40,"24 matched plus sixteen distinct V6-only actual close/ground geographic views")
    initial=v["ready_tire_position"]
    prior_names={r["name"]:r for r in prior}
    ck({int(r["name"].split("-",1)[0]) for r in rows}==set(range(40)),"complete disjoint geographic index coverage")
    for r in rows:
        n=r["name"];i=int(n.split("-",1)[0]);o=prior_names.get(n)
        a=image(p,r);diff=[]
        if o is not None:
            ck(n==o["name"],"same reference name "+n)
            b=image(q,o);diff=ImageStat.Stat(ImageChops.difference(a,b)).mean
        else:ck(n.split("-",1)[1].startswith("v6-only-") and r["pose_policy"]=="v6-only-current-source","explicit current-only inspection "+n)
        ck(r["inspection_only"]==(i!=0) and r["score"]==0 and r["hits"]==0 and r["tire_position"]==initial,"unchanged ready state "+n)
        ck(all(finite(r[k]) for k in ("anchor","eye","focus","normal","tire_position")) and all(finite(x) for x in r["basis"]),"finite pose "+n)
        ck(r["eye_clearance_m"]>.15 and r["physical"]["body_count"]>0,"camera physically above ground + body inventory "+n)
        if i and o is not None:
            ck(r["view_spec"]==o["view_spec"] and abs(r["fov"]-65)<1e-5,"fixed geographic site/FOV "+n)
            ck(all(abs(r[k][j]-o[k][j])<1e-4 for k in ("eye","focus","anchor") for j in (0,2)),"horizontal pose preserved "+n)
            de=math.dist(r["eye"],o["eye"]);df=math.dist(r["focus"],o["focus"])
            ck(abs(de-r["reference_eye_delta_m"])<1e-4 and abs(df-r["reference_focus_delta_m"])<1e-4,"physical delta matches "+n)
            ck(r["pose_policy"]==("prior-source-absolute" if max(de,df)<1e-4 else "new-source-relative-clearance"),"pose policy honest "+n)
        elif not i:ck(n=="00-actual-ready" and r["pose_policy"]=="actual-game-ready","actual ordinary unmodified READY")
        else:
            ck(r["inspection_navigation_hidden"],"current-only natural inspection overlay hidden, actual READY untouched "+n)
            desired_fov=52 if "living-butterfly" in n else 64 if "living-corvid" in n else 65
            ck(abs(r["fov"]-desired_fov)<1e-5 and finite(r["anchor"]),"actual new current-only geometry and physical lens "+n)
            if "living-butterfly" in n or "living-corvid" in n:
                actor=r["actual_fauna_view"];kind="butterfly" if "living-butterfly" in n else "corvid";uv=actor.get("uv",[])
                ck(actor.get("kind")==kind and actor.get("visible") and actor.get("framed") and actor.get("no_actor_pose_writes") and finite(actor.get("position")) and len(uv)==2 and all(0<=x<=1 for x in uv),"actual source fauna in frame; camera-only "+n)
        c=r["components"];g=c["grass"];w=c["woodland"];opw=c["opw"]
        ck(c["opw_active"] and opw["count"]==5 and opw["posts"]==134000,"actual OPW 5 resources 134k posts "+n)
        ck(c["rolling"] and c["natural_banks"] and c["pool_riffle"] and c["pond_sites"]>0,"actual physical rolling/natural pools "+n)
        ck(c["far_geomorph_active"] and c["far_geomorph_posts"]==21901,"actual loaded far source cache runtime; not registry-only "+n)
        if "irish_dingle_skyline" in expected:
            ck(c["dingle_apron_active"] and c["dingle_posts"]==23707 and c["dingle_source_sha"]=="fa4d80fd0acdd8b0db75038909ac3d88e01b69aa3133bf3cbdaf1489aeee3ffa","actual loaded Dingle skyline source field "+n)
            ck(len(c["dingle_meshes"])==4 and c["dingle_vertices"]>=25704 and c["dingle_triangles"]>=50000 and c["dingle_colliders"]==0 and all(x["visible"] for x in c["dingle_meshes"]),"actual four visible source scenic apron meshes only, no colliders "+n)
        if "v5-only-far-" in n or "v5-only-lower-west-flank" in n:
            ck(c["far_geomorph_weight"]>.05 and abs(c["far_geomorph_sample"])>.0001 and abs(c["far_geomorph_delta_m"])>1.0,"actual weighted far source terrain contribution at new geographic site "+n)
            ray=r["actual_collider_ray"]
            ck(ray.get("hit") and abs(ray["point"][1]-r["ground_height_m"])<.1,"actual streamed physical terrain ray aligns with source ground at far site "+n)
        ck(c["lower_brook"] and c["lower_recipe_size"]==9 and c["lower_reach_a_count"]==9 and c["lower_reach_b_count"]==9 and c["lower_wetbed_shader_active"] and c["lower_wetbed_shader_exact"],"actual canonical lower meander/wetbed source bound "+n)
        water_count=5 if "irish_meadow_tributary" in expected else 4
        ck(c["water_optics_active"] and len(c["water_optical_paths"])==water_count and all("optical" in x for x in c["water_optical_paths"]),"actual bound optical water materials "+n)
        if "irish_meadow_tributary" in expected:
            ck(c["tributary_active"] and c["tributary_vertices"]==891 and c["tributary_indices"]==4704 and c["tributary_recipe_size"]==5 and c["tributary_reach_count"]==8 and c["tributary_level_count"]==8 and c["tributary_bank_count"]==9 and c["tributary_wetbed_uniform"] and c["tributary_uniform_exact"],"actual physical source tributary site4 mesh and canonical wetbed binding "+n)
            if "tributary-ford-tight" in n:ck(r["focus_water_site"]==4 and not r["anchor_in_water"],"actual dry-bank tributary site4 tight view")
            if "tributary-confluence-tight" in n:ck(r["focus_water_site"] in (3,4) and not r["anchor_in_water"],"actual dry-bank confluence view")
        if "irish_meadow_bank_landforms" in expected:
            bank=c["bank_landform_actual"];ck(bank["active"] and abs(bank["actual_delta_m"]-bank["expected_delta_m"])<1e-5,"actual physical bank-landform source hook contribution "+n)
            if abs(bank["actual_delta_m"])>1e-4:bank_nonzero+=1
        if "irish_meadow_bank_surface_review" in expected:
            ck(c["wetbank_surface_active"] and c["wetbank_surface_uniform"],"actual bound natural damp bank material "+n)
        if "rounded-terminal-bank" in n:ck(r["focus_water_site"]==3 and not r["anchor_in_water"],"actual current rounded terminal main site3 dry-bank view")
        if "irish_meadow_water_turbidity_review" in expected:
            ck(c["water_turbidity_active"] and len(c["water_turbidity_params"])==len(c["water_optical_paths"]) and all(c["water_turbidity_params"]),"actual bound optical turbidity uniforms "+n)
        if "irish_near_meadow_landforms" in expected:
            centers={x["id"]:x for x in c["near_landform_centers"]}
            target={"west_grassy_shoulder":2.66665649,"east_meadow_fold":-.19010925,"central_rolling_saddle":2.36828613}
            ck(c["near_landforms_active"] and set(centers)==set(target) and all(abs(centers[k]["source_delta"]-target[k])<.002 for k in target),"actual exact three near shoulder-source contour contributions "+n)
            if "near-" in n and "v6-only" in n:
                ray=r["actual_collider_ray"];ck(ray.get("hit") and abs(ray["point"][1]-r["ground_height_m"])<.1,"actual ground-level physical near shoulder ray "+n)
        if "irish_glacial_meadow_relief" in expected:
            centers={x["id"]:x for x in c["glacial_centers"]}
            target={"west_pasture":4.61124420,"east_meadow":-2.06879425,"lower_west_saddle":.62440872}
            ck(c["glacial_active"] and set(centers)==set(target) and all(abs(centers[k]["source_delta"]-target[k])<.002 for k in target),"actual exact three glacial source contour contributions "+n)
            if any(k in n for k in ("knoll-ground","saddle-ground")):
                ray=r["actual_collider_ray"];ck(abs(c["glacial_anchor_delta_m"])>.05 and ray.get("hit") and abs(ray["point"][1]-r["ground_height_m"])<.1,"actual ground-level physical knoll source/ray "+n)
        if "irish_clear_distance_fog_review" in expected:
            ck(c["clear_fog_requested"] and c["actual_fog_enabled"] and abs(c["actual_fog_density"]-.00020)<1e-8 and c["actual_fog_color"].lower()=="a8b8c2" and abs(c["actual_fog_light_energy"]-.74)<1e-5,"actual Forward+ lighter distance fog with retained source tone "+n)
        ck(c["ramp_has_shoulders"] and c["ramp_receipt"].get("visual_only") and c["ramp_receipt"].get("hidden_painted_bars")==6,"actual earth appearance and six hidden bars on retained ramp "+n)
        ck(c["wetbed"] and "wetbed" in c["ground_shader"],"actual bound wetbed shader "+n)
        ck(g["source_ok"] and g["actual_height_sample_error_m"]<=.002 and g["submitted_blades"]>=0 and g["mask_excluded_wet"]>0 and g["physics_or_score_writes"]==0,"actual OpenGrass engine/height/mask "+n)
        if i==0:ck(g["submitted_blades"]>0,"actual READY source grass visible submission")
        if "irish_opengrass_photoleaf_review" in expected:
            leaf=c["photoleaf"];ck(g["photoleaf_review"] and g["photoleaf_source"]=="res://assets/irish_surface/grass_medium_01_color.png" and leaf["actual_material"] and leaf["actual_uniform"] and leaf["actual_texture"]==g["photoleaf_source"],"actual bound phototextured leaf shader/atlas "+n)
        if "irish_opengrass_rich_near_canopy_review" in expected:
            leaf=c["photoleaf"];ck(g["rich_near_canopy"] and leaf["actual_rich_near_uniform"] and g["extra_source_density_near"]==400 and abs(g["extra_source_fade_end_m"]-8.5)<1e-4,"actual source rich near canopy material and density "+n)
            if i==0 or "ground-leaf-field" in n:ck(g["extra_submitted_blades"]>0 and g["base_submitted_blades"]>0,"actual additional near source blades submitted "+n)
        ck(g["calibrated_art"] and g["calibrated_contact"] and abs(g["actual_source_blade_height_m"]-.09)<.0001 and abs(g["actual_source_blade_width_m"]-.0135)<.0001,"actual calibrated blade uniforms/contact flags "+n)
        ck(w["source_ok"] and w["registered"]==48 and w["groves"]==8 and w["physics_or_score_writes"]==0 and c["woodland_actual_bodies"]==48 and c["woodland_active_shapes"]>=48 and all(x["actual_registered"] for x in w["roots"]),"actual physical wood 48 registered and shapes "+n)
        ck(len(c["wildlife"])==32 and len({x["id"] for x in c["wildlife"]})==32,"actual physical 32 distinct grazing targets "+n)
        if i==0:ck(c["wet_animals"]==0,"all actual habitat wildlife dry at READY")
        ck(not c["afternoon"] and not c["impact_clock"] and c["skate_handheld"] and c["skate_standoff"] and abs(c["ordinary_skate_mount_m"]-2.35)<1e-4,"actual selected camera/sky and stock clock "+n)
        if "irish_fixed_camera_presentation_review" in expected:
            ck(c["fixed_space_requested"] and c["fixed_camera_requested"] and c["fixed_camera_enabled"] and c["actual_current_matches_capture"] and c["actual_proxy_current"] and not c["canonical_current"] and c["actual_current_camera"]=="ActualFixedCameraRenderView","actual current render-only proxy owns every original image "+n)
            if i==0:ck(abs(c["actual_render_lens_mm"]-18)<.01,"actual proxy physical READY lens18mm, not canonical-only")
            else:
                desired_fov=52 if "living-butterfly" in n else 64 if "living-corvid" in n else 65
                ck(abs(c["actual_render_fov"]-desired_fov)<1e-5 and abs(c["actual_render_lens_mm"]-(12/math.tan(math.radians(desired_fov)/2)))<.01,"actual proxy physical inspection lens matches selected framing "+n)
        if i==0 and "skate_ready_hud_clearance_review" in expected:
            hud=c["ready_hud"];ck(hud and hud["resolved"] and hud["actual_button_visible"] and not hud["actual_tire_overlap"],"actual READY projected tire clear of real navigation button")
        if i==0 and "skate_ready_operator_review" in expected:
            rig=c["camera_ready_director"].get("skate",{}); lens=c["camera_ready_lens"]
            uv=rig.get("subject_uv",[])
            ck(c["ready_operator_flag"] and rig.get("ready_primed") and rig.get("active") and rig.get("handheld") and abs(rig.get("ready_ordinary_nominal_standoff_m",0)-2.35)<1e-4,"actual primed READY handheld same 2.35m rig")
            ck(rig.get("camera_sphere_clear") and rig.get("ground_envelope_clear") and rig.get("subject_los") and rig.get("framed") and len(uv)==2 and all(isinstance(x,(int,float)) and math.isfinite(x) and 0<=x<=1 for x in uv),"actual READY lens subject/terrain/contact safety")
            ck(lens.get("profile")=="SKATE_READY" and abs(lens.get("focal_mm",0)-18)<.01,"actual native READY action-camera lens, not wide launch eye")
        h=r["habitat"];ah=r["habitat_actual"]
        if "irish_actual_riparian_margin_review" in expected:
            rip=h["mosaic"]["actual_riparian_margin"];roles=rip["actual_selected_roles"]
            ck(rip["source_ok"] and rip["new_solid_bodies"]==0 and rip["actual_selected_roots"]>=150 and len(rip["actual_selected_water_sites"])>=2 and roles.get("1",0)+roles.get("3",0)>4*roles.get("2",0) and rip["physics_or_score_writes"]==0,"actual rich dry riparian source and varied roles "+n)
            ck(ah["actual_riparian_roots"]>=150 and ah["actual_visible_riparian_roots"]>0 and ah["actual_riparian_invalid"]==0,"actual real source dry riparian MultiMesh root positions "+n)
        if "irish_meadow_living_fauna_review" in expected:
            ck(c["living_fauna"] and h["living_fauna_review"],"actual living fauna runtime source "+n)
            if i==0:ck(h["butterflies"]>0 and h["scenic_birds"]>0 and c["actual_scenic_flock_count"]>0,"actual living butterflies and corvids at ordinary READY")
        ck(h["source_ok"] and h["lush_pasture"],"actual source habitat "+n)
        broad=h["mosaic"]["broad_field"]
        ck(broad["dense_corridors"],"actual dense habitat source tier active "+n)
        if "irish_mapped_field_pattern_review" not in expected:
            ck(broad["allocated_dense_connected_roots"]>0 and broad["allocated_dense_bank_roots"]>0,"actual procedural dense corridor and bank roots "+n)
        # Mapped source physically takes precedence; preserve old procedural metric in the raw habitat report, but grade actual mapped source below.
        if "irish_mapped_field_pattern_review" in expected:
            patch=broad["field_patchwork"]
            ck(patch["source_ok"] and patch["source_cells"]==345600 and patch["source_hedge_pixels"]==14880 and patch["source_hedge_centers"]==6951 and patch["source_hedge_components"]==74 and patch["class_raw_sha256"]=="75982de1d07662b43898741adf34f34e400dde45f135969ea7ac619cfd9d73bc" and patch["root_raw_sha256"]=="9c86d2e08124859a768fedb16c0522ca0f6bd5dda88abb818121f769c789a48c","actual exact real mapped class and hedge source "+n)
            ck(patch["actual_dry_eligible_roots"]>=patch["actual_selected_roots"]>=3000 and patch["retained_eligible_root_fraction"]>.60 and patch["actual_source_neighbor_roots"]>0 and patch["retained_eligible_geometric_crown_fraction"]>0 and patch["physics_or_score_writes"]==0 and not patch["terrain_source_switch"],"actual selected mapped root coverage and no terrain switch "+n)
            if "irish_mapped_hedge_canopy_review" in expected:
                ck(patch["source_canopy_review"] and patch["actual_selected_source_support_roots"]>=1000 and patch["actual_class5_footprint_eligible_pixels"]>0 and patch["actual_class5_footprint_covered_pixels"]>0 and patch["actual_class5_geometric_footprint_coverage"]>0,"actual mapped source hedge canopy coverage "+n)
                ck(ah["actual_mapped_support_roots"]>=1000 and ah["actual_visible_support_roots"]>0 and ah["actual_support_wrong_class"]==0,"actual real source supplemental class5 hedge roots "+n)
            ck(ah["actual_mapped_source_roots"]>=3000 and ah["actual_visible_mapped_source_roots"]>0 and ah["actual_mapped_wrong_class"]==0,"actual real MultiMesh root positions on source class5 "+n)
        elif "irish_field_patchwork_review" in expected:
            patch=broad["field_patchwork"]
            ck(patch["source_ok"] and patch["actual_field_polygons"]>0 and patch["shared_interior_edges"]>0 and patch["actual_selected_edge_roots"]>0 and patch["actual_selected_edges"]>0 and patch["actual_selected_junctions"]>0 and patch["actual_interior_patches"]>0 and patch["physics_or_score_writes"]==0,"actual connected field patchwork source polygons/roots/junctions "+n)
        if "irish_field_material_review" in expected:
            fm=c["field_material"]; expected_source="mapped_wicklow_actual" if "irish_mapped_field_pattern_review" in expected else "authored_shared_patchwork"
            if "irish_satellite_field_macro_review" in expected:
                sat=fm["satellite"];st=sat["source_stats"]
                ck(sat["active"] and sat["actual_uniform"] and sat["actual_origin_exact"] and sat["actual_source_exact"] and sat["actual_mask_digest"]==st["actual_mask_sha"] and sat["actual_mask_size"]==[288,192] and sat["actual_mask_step"]==5 and sat["actual_safe_count"]==st["safe_count"] and sat["actual_safe_count"]>=1000,"actual GPU-bound real satellite macro exact source mask "+n)
                ck(sat["exact_source_errors"]==0 and sat["actual_wet_errors"]==0 and sat["actual_dirt_errors"]==0,"all actual satellite source footprints physical dry grass protected "+n)
            if "irish_field_material_distance_review" in expected:
                ck(fm["field_distance_active"] and fm["field_distance_uniform"],"actual bound stable field-distance shader "+n)
            ck(fm["active"] and fm["source"]==expected_source and "irish_field_wetbed.gdshader" in fm["shader"] and fm["actual_bound_atlas_exact_bytes"] and fm["actual_bound_origins_exact"],"actual visible native field material source and exact bound atlas "+n)
            ck(len(fm["protected"])==2 and all(x["actual_wet_posts"]>0 and x["actual_dirt_posts"]>0 and x["nonzero_protected_pixels"]==0 and x["max_protected_component"]==0 for x in fm["protected"]),"actual all wet/dirt source atlas protected zero "+n)
            ck(fm["field_comparisons"]>0 and fm["nonzero_field_samples"]>0 and fm["max_plan_difference"]<1e-6,"actual geometry and visible material field source agree "+n)
            for x in fm["protected"]:
                tier=fm["stats"].get(str(tuple(x["size"])),{})
                ck(tier.get("grass",0)>0 and tier.get("wet_protected")==x["actual_wet_posts"] and tier.get("dirt_protected")==x["actual_dirt_posts"],"actual material atlas source counts agree "+n)
        ck(ah.get("actual_wet_roots")==0 and ah.get("actual_bad_seating")==0,"actual checked legacy habitat roots dry/seated "+n)
        ck(ah.get("broad_actual_bad_swap")==0 and ah.get("broad_actual_far_root_mismatch")==0 and ah.get("habitat_collision_descendants")==0,"actual far-to-near root/visibility integrity; separate physical woodland "+n)
        reports.append({"name":n,"old_eye":o["eye"] if o else None,"new_eye":r["eye"],"terrain_eye_delta_m":r["ground_height_m"]-o["ground_height_m"] if o else None,"pose_policy":r["pose_policy"],"rgb_mean_abs_diff":diff,"old_bodies":o["physical"]["body_count"] if o else None,"new_bodies":r["physical"]["body_count"],"open_grass_blades":g["submitted_blades"],"wet_animals":c["wet_animals"],"habitat":h,"actual_habitat":ah,"new_components":c})
    if "irish_meadow_bank_landforms" in expected:ck(bank_nonzero>0,"actual bank source changed at least one sampled current shoreline")
except Exception as exc:
    errors.append(type(exc).__name__+": "+str(exc))
out={"source":S,"prior_source":REF,"actual_comparison":reports,"errors":errors,"editorial_status":"NOT RATED; independent visual review required; no physical GPU claim"}
(R/"verification.json").write_text(json.dumps(out,indent=2,sort_keys=True))
print(json.dumps({"views":len(reports),"errors":errors,"editorial_status":out["editorial_status"]},indent=2))
sys.exit(bool(errors))
