extends "res://tests/swiss_source_photometric_meter.gd"
## New scenic hypothesis based on actual prior seven-image RED raw card
## evidence: exposure/ambient independently, a conservative combined stop.
## Original official RED gates remain untouched. No runtime source edits.
const Pixel=preload("res://tests/helpers/framebuffer_projection.gd")
const SCENIC_ARMS:=["stock","exposure","ambient","balanced","negative"]
const PRIOR_ACTUAL_VIEW_SOURCE:="res://docs/qa/swiss-complete-native-prior-all-actual.json"
const PRIOR_ACTUAL_VIEW_SHA:="6e0a3e86c5ff9e4d5425283229645071f6065fc308468db9a820a81052a20483"
func apply_scene_arm()->void:
 var en:WorldEnvironment=game.find_children("*","WorldEnvironment",true,false)[0]
 var e:=en.environment;var sun:DirectionalLight3D=game.find_children("*","DirectionalLight3D",true,false)[0]
 assert(is_equal_approx(game.exposure.exposure_shutter_speed,640.0) and is_equal_approx(e.background_intensity,13000.0) and is_equal_approx(e.ambient_light_sky_contribution,1.0))
 assert(is_equal_approx(sun.light_intensity_lux,82500.0) and not e.adjustment_enabled and not game.exposure.auto_exposure_enabled)
 if meter_arm=="exposure":game.exposure.exposure_shutter_speed=320.0 # previously actually measured 1 stop
 if meter_arm=="balanced":game.exposure.exposure_shutter_speed=450.0 # .508 stop, source direct/sky unchanged
 if meter_arm in ["ambient","balanced"]:
  # Prior actual ambient-only raw card response, same authored source-derived
  # chromaticity and energy; no post brightness/contrast filter.
  e.ambient_light_sky_contribution=.85
  e.ambient_light_color=Color(.7398288,.84631487,1.0)
  e.ambient_light_energy=.58615494
func shot_scene_meter()->void:
 var sun:DirectionalLight3D=game.find_children("*","DirectionalLight3D",true,false)[0]
 var p:=SwissTerrain.SOUTHWEST_RIDGE_M
 var center:=Vector3(p.x,world.height(p.x,p.y)+40.0,p.y)
 var parent:=Node3D.new();parent.name="QA_ONLY_PHYSICAL_METER_NO_COLLISION";root.add_child(parent)
 make_meter(parent,center,sun.global_basis.z)
 var cam:EverestScaleDirector=game.director;cam.make_current();cam.global_position=center+Vector3.UP*9.0;cam.look_at(center,Vector3.FORWARD)
 var physical:CameraAttributesPhysical=game.exposure.duplicate();physical.frustum_near=.12;physical.frustum_far=12000.0;physical.frustum_focal_length=12.0/tan(deg_to_rad(50.0*.5));physical.frustum_focus_distance=9.0;cam.attributes=physical
 for i in DRAW_FRAMES:await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image();assert(image!=null and not image.is_empty() and image.get_size()==Vector2i(960,540))
 var dest:=out.path_join("00-physical-meter.png");assert(image.save_png(dest)==OK)
 for q in meter_cards:
  var mapping:Variant=Pixel.camera_pixel(cam,q.projected_position,image)
  assert(mapping is Dictionary and mapping.logical_viewport_extent==[1600.0,900.0] and mapping.actual_framebuffer_extent==[960,540])
  var pixel:=Vector2i(mapping.pixel_xy[0],mapping.pixel_xy[1]);assert(pixel.x>=20 and pixel.x<940 and pixel.y>=20 and pixel.y<520)
  q.erase("projected_position");q["source_projection"]=mapping;q["pixel_center"]=mapping.pixel_xy
  q["rgb8_center_actual"]=[roundi(image.get_pixelv(pixel).r*255.0),roundi(image.get_pixelv(pixel).g*255.0),roundi(image.get_pixelv(pixel).b*255.0)]
 meter_result={"meter_scope":"new scenic hypothesis calibration only; actual source native temporary known Lambert gray/white cards","sha256":FileAccess.get_sha256(dest),"camera_position":LabTrace.vec(cam.global_position),"camera_forward":LabTrace.vec(-cam.global_basis.z),"camera_target":LabTrace.vec(center),"photo_sun_direction":LabTrace.vec(sun.global_basis.z),"direct_normal_cosine":sun.global_basis.z.y,"cards":meter_cards,"environment":meter_env()}
 parent.queue_free();await process_frame;assert(root.get_node_or_null("QA_ONLY_PHYSICAL_METER_NO_COLLISION")==null)
func actual_tire_projection()->Dictionary:
 var cam:EverestScaleDirector=game.director;var image:=root.get_texture().get_image();assert(game.tire.freeze and game.state=="READY")
 var center:Variant=Pixel.camera_pixel(cam,game.tire.global_position,image)
 assert(center is Dictionary)
 var mesh:MeshInstance3D=game.tire.find_children("*","MeshInstance3D",true,false)[0];var aabb:=mesh.get_aabb();var pmin:=Vector2i(960,540);var pmax:=Vector2i.ZERO
 for z in [0,1]:
  for y in [0,1]:
   for x in [0,1]:
    var p:=mesh.to_global(aabb.position+Vector3(x,y,z)*aabb.size);var q:Variant=Pixel.camera_pixel(cam,p,image)
    assert(q is Dictionary)
    var pixel:=Vector2i(q.pixel_xy[0],q.pixel_xy[1]);pmin=Vector2i(mini(pmin.x,pixel.x),mini(pmin.y,pixel.y));pmax=Vector2i(maxi(pmax.x,pixel.x),maxi(pmax.y,pixel.y))
 assert(pmax.x-pmin.x>=8 and pmax.y-pmin.y>=8)
 return {"scope":"actual parked gameplay tire projected mesh AABB; ROI includes possible background, not segmentation","center":center,"pixel_bounds":[pmin.x,pmin.y,pmax.x,pmax.y],"world_position":LabTrace.vec(game.tire.global_position),"radius":game.radius,"mass":game.tire.mass,"actual_mesh_aabb":str(aabb)}
func run()->void:
 arm="all"
 var args:=OS.get_cmdline_user_args()
 for a in args:
  if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
  elif a.begins_with("--scene-arm="):meter_arm=a.trim_prefix("--scene-arm=")
  elif a.begins_with("--selected-cpu-index="):requested_cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
 if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)) or OS.has_feature("web") or WebProfile.compatibility():quit(2);return
 assert(meter_arm in SCENIC_ARMS and requested_cpu_index>=0)
 assert(("--scene-calibration-review" in args)==(meter_arm!="stock") and ("--no-scene-calibration-review" in args)==(meter_arm=="negative"))
 for f in ["--v04-world-preview","--true-scale-swiss","--swiss-survey-detail","--no-swiss-terrain3d","--swiss-survey-crags","--swiss-photo-macro","--swiss-surface-detail","--surveyed-cinema-lighting"]:assert(f in args)
 assert(WorldPreviewProfile.enabled("--swiss-survey-crags") and WorldPreviewProfile.enabled("--swiss-photo-macro") and WorldPreviewProfile.enabled("--swiss-surface-detail") and ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"))
 for p in SOURCE_SHA:assert(FileAccess.get_sha256(p)==SOURCE_SHA[p])
 assert(FileAccess.get_sha256(HDR_PATH)==HDR_SHA)
 photo_reference=Image.new();assert(photo_reference.load(ProjectSettings.globalize_path(Photo.DESKTOP))==OK and photo_reference.get_size()==Vector2i(2048,2048))
 DirAccess.make_dir_recursive_absolute(out);seed(9127)
 var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
 var runtime:=CareerRuntime.new();runtime.read_only=true
 for i in 4:runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
 runtime.progress.selected_tire="suv";runtime.selected_id="suv";set_meta("swiss_stage_runtime",runtime)
 game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
 assert(game.select_release(3));for i in 4:await physics_frame
 world=game.world;assert(world is SwissTerrain and world.survey_detail!=null and not is_instance_valid(game.terrain3d_visual) and world.crag_lod_enabled and game.tire.freeze and game.state=="READY")
 game.set_process(false);game.set_physics_process(false);game.director.set_process(false);game.director.set_physics_process(false);hide_canvas(root)
 var materials:=material_witness();var coarse:=coarse_hash();var initial_shapes:=physical_hash();var initial_keys:=fine_keys();var original_env:=meter_env();var landmarks_before:=landmark_source_seat_witness()
 assert(coarse.triangles==455680 and original_env.surveyed_meta and original_env.ssao and original_env.ssil and original_env.volume)
 apply_scene_arm();var active_env:=meter_env();await shot_scene_meter()
 assert(physical_hash()==initial_shapes and fine_keys()==initial_keys)
 var east:=world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95);var church:=Vector3(east.x,world.height(east.x,east.y)+22,east.y)
 await shot("03-bergwinkel-valley",east,Vector3(-70,40,80),church-Vector3.UP*13,57.0,world._chunk_key(Vector3(east.x,0,east.y)),false)
 var view_landmarks:=[actual_view_landmark_witness("03-bergwinkel-valley")]
 # Same actual prior source/pose; genuine ordinary earned selected release
 # adds parked tire readability at the existing near shoulder. No injection.
 assert(game.select_release(4));for i in 4:await physics_frame
 assert(world.release_m==SwissTerrain.SOUTHWEST_RIDGE_M and game.tire.freeze)
 # Prior exact camera was computed from unloaded coarse ground; actual
 # ordinary parked release activates the finer physical source first.
 # Preserve actual historic camera pose, never claim old coarse ground
 # equals the newly active authoritative 2m ground height.
 assert(FileAccess.get_sha256(PRIOR_ACTUAL_VIEW_SOURCE)==PRIOR_ACTUAL_VIEW_SHA)
 var prior:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(PRIOR_ACTUAL_VIEW_SOURCE))
 var prior_view:Dictionary={}
 for q in prior.rows:
  if q.name=="05-near-ground-contact":prior_view=q
 assert(not prior_view.is_empty() and prior_view.eye_world==[-406.0,1574.92407226562,460.0] and prior_view.target_world==[-380.0,1570.94799804688,460.0])
 var near:=SwissTerrain.SOUTHWEST_RIDGE_M;var actual_ground:=Vector3(near.x,world.height(near.x,near.y),near.y)
 var eye:=Vector3(prior_view.eye_world[0],prior_view.eye_world[1],prior_view.eye_world[2]);var target:=Vector3(prior_view.target_world[0],prior_view.target_world[1],prior_view.target_world[2])
 await shot("05-near-ground-contact",near,eye-actual_ground,target,65.0,world._chunk_key(Vector3(near.x,0,near.y)),false)
 assert(game.director.global_position==eye and rows[-1].ground_world==LabTrace.vec(actual_ground))
 var near_ground_source:={"prior_exact_report_sha":PRIOR_ACTUAL_VIEW_SHA,"old_unloaded_coarse_ground":prior_view.ground_world,"active_current_survey_ground":LabTrace.vec(actual_ground),"current_survey_query":world.survey_height_at(near.x,near.y),"source_same_eye_target":true}
 var tire:=actual_tire_projection();view_landmarks.append(actual_view_landmark_witness("05-near-ground-contact"))
 assert(rows.size()==2 and meter_env()==active_env and landmark_source_seat_witness()==landmarks_before)
 var report:Dictionary={"suite":"swiss-calibrated-source-scene-exposure-ambient","scene_arm":meter_arm,"actual_native_inspection_only":true,"renderer":RenderingServer.get_current_rendering_method(),"render_driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_cpu_index,"draw_frames_each":DRAW_FRAMES,"source_hashes":SOURCE_SHA,"coarse_all_tiles":coarse,"initial_collision":initial_shapes,"initial_fine_keys":initial_keys,"material":materials,"original_environment":original_env,"active_environment":active_env,"actual_meter":meter_result,"rows":rows,"no_launch_no_score":true,"no_test_geometry_remaining":true,"landmark_source_seat_witness":landmarks_before,"landmark_actual_view_witnesses":view_landmarks,"actual_parked_tire_projection":tire,"actual_near_ground_source":near_ground_source}
 var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(report,"\t")+"\n");f.close()
 game.queue_free();await process_frame;await RenderingServer.frame_post_draw;quit(0)
