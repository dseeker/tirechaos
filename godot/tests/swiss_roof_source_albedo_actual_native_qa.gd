extends "res://tests/swiss_source_photometric_meter.gd"
## Actual released Swiss authored architecture, existing licensed roof source
## materials, no QA light setter, geometry or gameplay mutation. Real native
## stock/positive/negative same camera and source scene; readback not art claim.
const Roof=preload("res://scripts/swiss/swiss_roof_source_albedo.gd")
const Pixel=preload("res://tests/helpers/framebuffer_projection.gd")
const ROLES:=["slate","terracotta"]
const STOCK_SLATE:=["#aeb6bf","#727779","#8a8480","#a6aaa2"]
const STOCK_TILE:=["#a89077","#a0694e","#82736a","#c09972"] # exact original profile source
func roof_non_color(m:StandardMaterial3D)->Array:
 return [m.albedo_texture.resource_path if m.albedo_texture!=null else "",m.normal_texture.resource_path if m.normal_texture!=null else "",m.roughness_texture.resource_path if m.roughness_texture!=null else "",m.normal_enabled,m.normal_scale,m.roughness,m.metallic,m.emission_enabled,m.emission,m.emission_energy_multiplier,m.cull_mode,m.texture_filter,m.uv1_scale,m.uv1_triplanar,m.uv1_triplanar_sharpness]
func profiles_native()->Dictionary:
 var a:SwissArchitecture=game.landmarks.architecture;assert(a.realist and not a.craft and a.facade_profiles.size()==4)
 var profile_rows:Array=[];var others:Array=[]
 for i in 4:
  var p:Dictionary=a.facade_profiles[i]
  for role:String in ROLES:
   var m:StandardMaterial3D=p[role];assert(Roof.exact_source(m,role));var expected:Color=Roof.neutral_tint(i) if meter_arm=="positive" else Color(STOCK_SLATE[i] if role=="slate" else STOCK_TILE[i]);assert(m.albedo_color.is_equal_approx(expected));var lin:=m.albedo_color.srgb_to_linear()
   var textures:Dictionary={}
   for tx:Texture2D in [m.albedo_texture,m.normal_texture,m.roughness_texture]:textures[tx.resource_path]={"bytes_sha":FileAccess.get_sha256(tx.resource_path),"size":[tx.get_width(),tx.get_height()]}
   profile_rows.append({"profile":i,"role":role,"source_srgb":[m.albedo_color.r,m.albedo_color.g,m.albedo_color.b,m.albedo_color.a],"source_linear":[lin.r,lin.g,lin.b],"non_color_hash":sha(roof_non_color(m)),"textures":textures})
  var ks:=p.keys();ks.sort()
  for k in ks:
   if k in ROLES:continue
   var m:StandardMaterial3D=p[k];others.append([i,k,m.albedo_color,roof_non_color(m)])
 return {"profiles":profile_rows,"nonroof_hash":sha(others)}
func exact_stage_geometry()->Dictionary:
 var all:Array=[];var targets:Array=[];var total:=0
 for b:StaticBody3D in game.landmarks.buildings:
  for child in b.get_children():
   if not child is MeshInstance3D:continue
   for i in child.mesh.get_surface_count():
    var a:Array=child.mesh.surface_get_arrays(i);var m:=child.mesh.surface_get_material(i) as StandardMaterial3D;assert(m!=null)
    all.append([String(b.name),String(child.name),i,child.transform,sha(a),sha(roof_non_color(m)),m.albedo_color if m.albedo_texture==null or m.albedo_texture.resource_path not in [Roof.BASE+"slate_albedo.jpg",Roof.BASE+"terracotta_albedo.jpg"] else Color.WHITE]);total+=int((a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3)
 for k in game.targets.placements:
  for site in game.targets.placements[k]:targets.append([k,site])
 # Placement dictionary insertion and source construction deterministic; full
 # source records, not only count, and actual physical foundations separately.
 assert(not all.is_empty() and targets.size()==game.targets.source_count and total>0)
 return {"actual_architecture_vertex_uv_material_nonroof_hash":sha(all),"actual_architecture_triangles":total,"actual_target_count":targets.size(),"actual_all_target_source_hash":sha(targets)}
func select_real_roof(role:String,east:Vector2,sun_dir:Vector3)->Dictionary:
 var bs:Array=game.landmarks.buildings.duplicate();bs.sort_custom(func(a,b):return String(a.name)<String(b.name))
 for b:StaticBody3D in bs:
  if not String(b.name).begins_with("BergwinkelChalet") or Vector2(b.position.x,b.position.z).distance_to(east)>500.:continue
  var best:Dictionary={};var best_area:=0.
  for child in b.get_children():
   if not child is MeshInstance3D:continue
   var m:MeshInstance3D=child
   for surface in m.mesh.get_surface_count():
    var mat:=m.mesh.surface_get_material(surface) as StandardMaterial3D
    if mat==null or mat.albedo_texture==null or mat.albedo_texture.resource_path!=Roof.BASE+role+"_albedo.jpg":continue
    var arrays:Array=m.mesh.surface_get_arrays(surface);var vv:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array();var count:=indices.size() if not indices.is_empty() else vv.size();assert(count%3==0 and nn.size()==vv.size())
    for i in range(0,count,3):
     var ia:int=indices[i] if not indices.is_empty() else i;var ib:int=indices[i+1] if not indices.is_empty() else i+1;var ic:int=indices[i+2] if not indices.is_empty() else i+2
     var u:=m.to_global(vv[ia]);var v:=m.to_global(vv[ib]);var w:=m.to_global(vv[ic]);var area:float=(v-u).cross(w-u).length()*.5
     var norm:Vector3=(m.global_basis*(nn[ia]+nn[ib]+nn[ic])).normalized();var dot:=norm.dot(sun_dir)
     if area<=maxf(2.0,best_area) or norm.y<.2 or dot<=.1:continue
     best_area=area;var centre:=(u+v+w)/3.
     best={"body":String(b.name),"mesh":String(m.name),"surface":surface,"triangle":i/3,"role":role,"source_surface_sha":sha(arrays),"area_m2":area,"centre":centre,"normal":norm,"sun_dot":dot,"vertices":[u,v,w]}
  if not best.is_empty():return best
 assert(false,"no predeclared deterministic real lit roof triangle of role "+role);return {}
func roof_close(role:String,east:Vector2,sun_dir:Vector3)->Dictionary:
 var selected:=select_real_roof(role,east,sun_dir);assert(not selected.is_empty())
 var ctr:Vector3=selected.centre;var n:Vector3=selected.normal;var p:=Vector2(ctr.x,ctr.z);var ground:=Vector3(p.x,world.height(p.x,p.y),p.y);var eye:=ctr+n*15.+Vector3.UP*2.
 await shot("02-slate-close" if role=="slate" else "03-terracotta-close",p,eye-ground,ctr,55.,world._chunk_key(Vector3(p.x,0,p.y)),false)
 assert(game.director.global_position.distance_to(eye)<.001)
 var im:=root.get_texture().get_image();var mappings:Array=[]
 # Inner, source triangle barycentric region; avoid edge/background by using
 # a central triangle, not a manually chosen image ROI. Actual roof may still
 # be occluded; technical ROI is conditional, art inspected independently.
 for v:Vector3 in selected.vertices:
  var q:Variant=Pixel.camera_pixel(game.director,ctr+(v-ctr)*.35,im);assert(q is Dictionary and q.logical_viewport_extent==[1600.0,900.0] and q.actual_framebuffer_extent==[960,540]);mappings.append(q)
 var center:Variant=Pixel.camera_pixel(game.director,ctr,im);assert(center is Dictionary)
 return {"actual_source_selection_rule":"first sorted actual named BergwinkelChalet within500m, largest area>2m2 upward source lit roof triangle dot>0.1; no image selection","body":selected.body,"mesh":selected.mesh,"surface":selected.surface,"triangle":selected.triangle,"role":role,"actual_source_surface_sha":selected.source_surface_sha,"area_m2":selected.area_m2,"source_sun_dot":selected.sun_dot,"world_centre":LabTrace.vec(ctr),"normal":LabTrace.vec(n),"actual_world_triangle":selected.vertices.map(func(v):return LabTrace.vec(v)),"projected_inner_triangle":mappings,"projected_centre":center,"scope":"actual source roof inner triangle ROI; not segmentation or art acceptance"}
func run()->void:
 arm="all";var args:=OS.get_cmdline_user_args()
 for a in args:
  if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
  elif a.begins_with("--roof-arm="):meter_arm=a.trim_prefix("--roof-arm=")
  elif a.begins_with("--selected-cpu-index="):requested_cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
 if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)) or OS.has_feature("web") or WebProfile.compatibility():quit(2);return
 assert(meter_arm in ["stock","positive","negative"] and requested_cpu_index>=0)
 assert(("--swiss-roof-source-albedo-review" in args)==(meter_arm!="stock") and ("--no-swiss-roof-source-albedo-review" in args)==(meter_arm=="negative") and ExperimentalFeatures.runtime_requested(&"swiss_roof_source_albedo")== (meter_arm=="positive"))
 for f in ["--v04-world-preview","--true-scale-swiss","--swiss-survey-detail","--no-swiss-terrain3d","--swiss-survey-crags","--swiss-photo-macro","--swiss-surface-detail","--surveyed-cinema-lighting"]:assert(f in args)
 assert(WorldPreviewProfile.enabled("--swiss-survey-crags") and WorldPreviewProfile.enabled("--swiss-photo-macro") and WorldPreviewProfile.enabled("--swiss-surface-detail") and ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"))
 for p in SOURCE_SHA:assert(FileAccess.get_sha256(p)==SOURCE_SHA[p])
 assert(FileAccess.get_sha256(HDR_PATH)==HDR_SHA)
 photo_reference=Image.new();assert(photo_reference.load(ProjectSettings.globalize_path(Photo.DESKTOP))==OK and photo_reference.get_size()==Vector2i(2048,2048));DirAccess.make_dir_recursive_absolute(out);seed(9127)
 var settings:=root.get_node("PlayerSettings");assert(not settings.experimental_values["swiss_roof_source_albedo"]);var saved_sha:=FileAccess.get_sha256(settings.SAVE_PATH);assert(not saved_sha.is_empty());settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
 var runtime:=CareerRuntime.new();runtime.read_only=true
 for i in 4:runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
 runtime.progress.selected_tire="suv";runtime.selected_id="suv";set_meta("swiss_stage_runtime",runtime)
 game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 assert(game.select_release(3));for i in 4:await physics_frame
 world=game.world;assert(world is SwissTerrain and world.survey_detail!=null and not is_instance_valid(game.terrain3d_visual) and world.crag_lod_enabled and game.tire.freeze and game.state=="READY")
 game.set_process(false);game.set_physics_process(false);game.director.set_process(false);game.director.set_physics_process(false);hide_canvas(root)
 var mats:=material_witness();var coarse:=coarse_hash();var initial_shapes:=physical_hash();var initial_keys:=fine_keys();var original_env:=meter_env();var landmarks_before:=landmark_source_seat_witness();var exact_before:=exact_stage_geometry();var profiles_before:=profiles_native();assert(coarse.triangles==455680 and original_env.surveyed_meta and original_env.ssao and original_env.ssil and original_env.volume)
 assert(is_equal_approx(game.exposure.exposure_shutter_speed,640.) and is_equal_approx(game.exposure.exposure_aperture,8.) and is_equal_approx(game.exposure.exposure_sensitivity,100.) and not game.exposure.auto_exposure_enabled)
 var sun:DirectionalLight3D=game.find_children("*","DirectionalLight3D",true,false)[0];var sd:=sun.global_basis.z
 var east:=world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95);assert(east==Vector2(3920,1080));var church:=Vector3(east.x,world.height(east.x,east.y)+22,east.y)
 await shot("01-bergwinkel-valley",east,Vector3(-70,40,80),church-Vector3.UP*13,57.0,world._chunk_key(Vector3(east.x,0,east.y)),false)
 assert(game.director.global_position.distance_to(Vector3(3850,713.1643066,1160))<.001)
 var views:=[actual_view_landmark_witness("01-bergwinkel-valley")];var slate:=await roof_close("slate",east,sd);views.append(actual_view_landmark_witness("02-slate-close"));var tile:=await roof_close("terracotta",east,sd);views.append(actual_view_landmark_witness("03-terracotta-close"))
 assert(rows.size()==3 and meter_env()==original_env and landmark_source_seat_witness()==landmarks_before and exact_stage_geometry()==exact_before and profiles_native()==profiles_before and saved_sha==FileAccess.get_sha256(settings.SAVE_PATH))
 var report:Dictionary={"suite":"swiss-roof-source-albedo-actual-native","roof_arm":meter_arm,"actual_native_inspection_only":true,"renderer":RenderingServer.get_current_rendering_method(),"render_driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_cpu_index,"draw_frames_each":DRAW_FRAMES,"source_hashes":SOURCE_SHA,"coarse_all_tiles":coarse,"initial_collision":initial_shapes,"initial_fine_keys":initial_keys,"material":mats,"original_environment":original_env,"active_environment":meter_env(),"actual_roof_profiles":profiles_before,"actual_geometry_source":exact_before,"rows":rows,"roof_close_source_witnesses":[slate,tile],"no_launch_no_score":true,"no_QA_light_or_material_setter":true,"landmark_source_seat_witness":landmarks_before,"landmark_actual_view_witnesses":views,"actual_saved_OFF_profile_sha":saved_sha,"art_acceptance":false}
 var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(report,"\t")+"\n");f.close();game.queue_free();await process_frame;await RenderingServer.frame_post_draw;quit(0)
