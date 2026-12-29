extends "res://tests/swiss_complete_source_light_matched_views.gd"
## Source-only matched physical metering diagnostic. No added gameplay light,
## material or physics state. Actual QA cards are removed before real views.
const HDR_PATH:="res://assets/skies/kloofendal_43d_clear_puresky.hdr"
const HDR_SHA:="462a3cc63bfcd9fe0299137a0f33f4ade84e237f4cb6115fe46f5ab400693fe6"
const ARMS:=["stock","exposure","sky","ambient","direct","all","negative"]
var meter_arm:=""
var meter_cards:Array[Dictionary]=[]
var meter_result:Dictionary={}
func effective()->bool:return meter_arm not in ["stock","negative"]
func meter_env()->Dictionary:
 var en:WorldEnvironment=game.find_children("*","WorldEnvironment",true,false)[0]
 var e:=en.environment;var sun:DirectionalLight3D=game.find_children("*","DirectionalLight3D",true,false)[0]
 var q:=environment_witness()
 q["ambient_sky_contribution"]=e.ambient_light_sky_contribution
 q["ambient_color"]=str(e.ambient_light_color)
 q["sky_shader"]=String(e.sky.sky_material.shader.resource_path) if e.sky.sky_material is ShaderMaterial else ""
 q["sky_source_sha"]=HDR_SHA
 var actual_sky:=e.sky.sky_material as ShaderMaterial
 if actual_sky==null or actual_sky.shader==null or FileAccess.get_sha256(actual_sky.shader.resource_path)!="0a8d482fdbe31b2f47c529e4b0489221a3cf2d2075846223231932736ceb0586":
  push_error("QA native meter exact source sky shader unavailable");quit(4);return {}
 var declared:Variant=RenderingServer.shader_get_parameter_default(actual_sky.shader.get_rid(),&"diffuse_ceiling")
 var material_override:Variant=actual_sky.get_shader_parameter(&"diffuse_ceiling")
 # Material getter reports an explicit value only; actual source shader
 # declaration is read through the rendering API, never a hard-coded fallback.
 var active:Variant=material_override if material_override!=null else declared
 if typeof(declared)!=TYPE_FLOAT or typeof(active)!=TYPE_FLOAT or absf(declared-2.8)>=1e-6:
  push_error("QA native meter actual typed sky shader default unavailable");quit(4);return {}
 q["sky_diffuse_ceiling"]=active
 q["sky_diffuse_ceiling_declared_api"]=declared
 q["sky_diffuse_ceiling_value_source"]="material_override" if material_override!=null else "native_shader_default_api"
 q["camera_aperture"]=game.exposure.exposure_aperture
 q["camera_shutter_inverse_s"]=game.exposure.exposure_shutter_speed
 q["camera_iso"]=game.exposure.exposure_sensitivity
 q["camera_ev100"]=log(game.exposure.exposure_aperture*game.exposure.exposure_aperture*game.exposure.exposure_shutter_speed*100.0/game.exposure.exposure_sensitivity)/log(2.0)
 q["auto_exposure"]=game.exposure.auto_exposure_enabled
 q["adjustments_enabled"]=e.adjustment_enabled
 q["sun_energy"]=sun.light_energy
 return q
func apply_meter_arm()->void:
 # Exact existing native all arm before isolated adjustments; no RGB grade,
 # no shader/material substitution or geometric change.
 var en:WorldEnvironment=game.find_children("*","WorldEnvironment",true,false)[0]
 var e:=en.environment;var sun:DirectionalLight3D=game.find_children("*","DirectionalLight3D",true,false)[0]
 assert(is_equal_approx(game.exposure.exposure_shutter_speed,640.0) and is_equal_approx(e.background_intensity,13000.0) and is_equal_approx(e.ambient_light_sky_contribution,1.0))
 assert(is_equal_approx(sun.light_intensity_lux,82500.0) and e.sky.sky_material is ShaderMaterial and e.sky.sky_material.shader.resource_path=="res://shaders/outdoor_sky.gdshader")
 assert(not e.adjustment_enabled and not game.exposure.auto_exposure_enabled)
 if not effective():return
 if meter_arm in ["exposure","all"]:game.exposure.exposure_shutter_speed=320.0 # one real exposure stop; f8 ISO100 fixed
 if meter_arm in ["sky","all"]:e.background_intensity=19000.0 # source integral proxy 20.16klux; actual meter decides
 if meter_arm in ["ambient","all"]:
  # Source HDR clipped irradiance chromaticity normalized to B=1:
  # actual linear (0.50681648,0.68532692,1), encoded sRGB below.
  # This is an independent authored fill experiment, not measured lux.
  e.ambient_light_sky_contribution=.85
  e.ambient_light_color=Color(.7398288,.84631487,1.0)
  e.ambient_light_energy=.58615494
 if meter_arm in ["direct","all"]:sun.light_intensity_lux=100000.0 # preserve exact photographed direction/temperature
func meter_material(reflectance:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=Color(reflectance,reflectance,reflectance).linear_to_srgb()
 m.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT;m.roughness=1.0;m.metallic=0.0;m.metallic_specular=0.0;m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m
func make_meter(parent:Node3D,center:Vector3,sun_direction:Vector3)->void:
 # Known diffuse gray/white, same horizontal normal in each sun/shade pair.
 # Only temporary rendered fixtures: no bodies, no shapes, no game score.
 for shade in [false,true]:
  for reflectance:float in [.18,.80]:
   var label:=("shade" if shade else "sun")+("_gray" if reflectance<.5 else "_white")
   var pos:=center+Vector3(-1.65 if reflectance<.5 else 1.65,0,1.65 if shade else -1.65)
   var card:=MeshInstance3D.new();card.name=label
   var plane:=PlaneMesh.new();plane.size=Vector2(1.40,1.40);plane.material=meter_material(reflectance)
   card.mesh=plane;card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(card);card.global_position=pos
   var blocker_center:=pos+sun_direction*2.7
   if shade:
    var blocker:=MeshInstance3D.new();blocker.name=label+"_real_sun_occluder"
    var cube:=BoxMesh.new();cube.size=Vector3(1.9,.18,1.9);blocker.mesh=cube
    blocker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
    parent.add_child(blocker);blocker.global_position=blocker_center
   meter_cards.append({"label":label,"reflectance_linear":reflectance,"position":LabTrace.vec(pos),"normal":[0.0,1.0,0.0],"shade_caster":shade,"blocker_center":LabTrace.vec(blocker_center) if shade else null,"blocker_dimensions_m":[1.9,.18,1.9] if shade else null,"material_srgb":str(plane.material.albedo_color),"projected_position":pos})
func shot_meter()->void:
 var en:WorldEnvironment=game.find_children("*","WorldEnvironment",true,false)[0]
 var sun:DirectionalLight3D=game.find_children("*","DirectionalLight3D",true,false)[0]
 var source:=SwissTerrain.SOUTHWEST_RIDGE_M
 var center:=Vector3(source.x,world.height(source.x,source.y)+40.0,source.y)
 var parent:=Node3D.new();parent.name="QA_ONLY_PHYSICAL_METER_NO_COLLISION";root.add_child(parent)
 make_meter(parent,center,sun.global_basis.z)
 var cam:EverestScaleDirector=game.director;cam.make_current()
 cam.global_position=center+Vector3.UP*9.0;cam.look_at(center,Vector3.FORWARD)
 var physical:CameraAttributesPhysical=game.exposure.duplicate()
 physical.frustum_near=.12;physical.frustum_far=12000.0;physical.frustum_focal_length=12.0/tan(deg_to_rad(50.0*.5));physical.frustum_focus_distance=9.0;cam.attributes=physical
 # Full incremental sky/TAA settle, identical every arm.
 for i in DRAW_FRAMES:await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image();assert(image!=null and not image.is_empty() and image.get_size()==Vector2i(960,540))
 var dest:=out.path_join("00-physical-meter.png");assert(image.save_png(dest)==OK)
 for q in meter_cards:
  var pixel:Vector2=cam.unproject_position(q.projected_position)
  var p:=Vector2i(roundi(pixel.x),roundi(pixel.y));assert(p.x>=20 and p.x<940 and p.y>=20 and p.y<520)
  q.erase("projected_position");q["pixel_center"]=[p.x,p.y]
  q["rgb8_center_actual"]=Array([roundi(image.get_pixelv(p).r*255.0),roundi(image.get_pixelv(p).g*255.0),roundi(image.get_pixelv(p).b*255.0)])
 meter_result={"meter_scope":"actual source native nonphysical known diffuse card rendering; real source sun casts temporary invisible mesh blocker; not gameplay capture","sha256":FileAccess.get_sha256(dest),"camera_position":LabTrace.vec(cam.global_position),"camera_forward":LabTrace.vec(-cam.global_basis.z),"camera_target":LabTrace.vec(center),"photo_sun_direction":LabTrace.vec(sun.global_basis.z),"direct_normal_cosine":sun.global_basis.z.y,"cards":meter_cards,"environment":meter_env()}
 parent.queue_free();await process_frame
 assert(root.get_node_or_null("QA_ONLY_PHYSICAL_METER_NO_COLLISION")==null)
func landmark_source_seat_witness()->Dictionary:
 var l:SwissLandmarks=game.landmarks
 assert(l.mature_visual and bool(l.foliage_lod_stats.get("mature_source",false)) and l.near_fir_faces==14282 and l.mid_fir_faces==2520)
 assert(not l.architecture.craft and l.architecture.realist) # actual v04 default realist, craft remains off
 assert(l.buildings.size()==l.foundation_records.size() and l.buildings.size()>20)
 var body_rows:Array= [];var footprints:Array=[];var sampled:=0;var worst_gap:=-INF;var worst_intrusion:=-INF
 for b:StaticBody3D in l.buildings:
  var id:=String(b.name);var f:Dictionary=l.foundation_records[id]
  var c:CollisionShape3D=b.get_node_or_null("FoundationCollider")
  var box:BoxShape3D=c.shape as BoxShape3D if is_instance_valid(c) else null
  assert(box!=null and Vector2(box.size.x,box.size.z).is_equal_approx(f.size))
  assert(absf(b.position.y+c.position.y-box.size.y*.5-f.bottom)<.001 and absf(b.position.y+c.position.y+box.size.y*.5-f.top)<.001)
  var shape_rows:Array=[]
  for k in b.get_children():
   if k is CollisionShape3D:
    if k.shape is BoxShape3D:shape_rows.append([String(k.name),k.transform,k.disabled,"box",k.shape.size])
    elif k.shape is ConvexPolygonShape3D:shape_rows.append([String(k.name),k.transform,k.disabled,"convex",k.shape.points])
    else:assert(false)
  shape_rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
  body_rows.append([id,b.global_transform,shape_rows])
  footprints.append([id,f.center,f.size,f.yaw,f.bottom,f.top,f.terrain_min,f.terrain_max,f.kind,f.survey])
  # Independent actual lower-village source height sample (not a visual guess).
  # Prior complete foundation QA used 0.18m denser grid; use 0.5m here
  # to limit repeated identical inspection and retain same selected buildings.
  if id.begins_with("Bergwinkel"):
   var n:=maxi(3,ceili(maxf(f.size.x,f.size.y)/.5));var low:=INF;var high:=-INF
   for ix in n+1:
    for iz in n+1:
     var v:Vector3=b.global_transform*Vector3((float(ix)/n-.5)*f.size.x,0,(float(iz)/n-.5)*f.size.y)
     var h:=world.height(v.x,v.z);var fine:=world.survey_height_at(v.x,v.z);var coarse:=world._base_height(v.x,v.z)
     low=minf(low,minf(coarse,minf(h,fine)));high=maxf(high,maxf(coarse,maxf(h,fine)));sampled+=1
   worst_gap=maxf(worst_gap,float(f.bottom)-low);worst_intrusion=maxf(worst_intrusion,high-float(f.top))
 assert(sampled>300 and worst_gap<=.001 and worst_intrusion<=.001)
 body_rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
 footprints.sort_custom(func(a,b):return String(a[0])<String(b[0]))
 var ids:Array[String]=[]
 for k in l.tree_sites:
  for t in l.tree_sites[k]:ids.append(String(t.id))
 for k in l.forest_fill_sites:
  for t in l.forest_fill_sites[k]:ids.append(String(t.id))
 ids.sort();assert(ids.size()==l.tree_count+l.forest_fill_count)
 return {"actual_structure_count":l.buildings.size(),"physical_structures_sha256":sha(body_rows),"actual_foundation_records_sha256":sha(footprints),"bergwinkel_exact_source_independent_samples":sampled,"maximum_footing_gap_m":worst_gap,"maximum_floor_intrusion_m":worst_intrusion,"actual_mature_spruce":true,"actual_near_source_triangles":l.near_fir_faces,"actual_mid_source_triangles":l.mid_fir_faces,"tree_original_count":l.tree_count,"tree_forest_fill_count":l.forest_fill_count,"all_tree_id_sha256":sha(ids),"actual_village_craft":l.architecture.craft,"actual_village_realist":l.architecture.realist}
func actual_view_landmark_witness(label:String)->Dictionary:
 var l:SwissLandmarks=game.landmarks
 var layers:Array=[]
 for b:StaticBody3D in l.buildings:layers.append([String(b.name),b.collision_layer])
 layers.sort_custom(func(a,b):return String(a[0])<String(b[0]))
 var trunks:Array=[];var near_matches:=0;var prior_near:=0;var worst_root_gap:=0.
 for id in l.active_trunks:
  var b:StaticBody3D=l.active_trunks[id];var c:CollisionShape3D=b.get_child(0)
  assert(c.shape is CylinderShape3D and b.collision_layer==1)
  var gap:=absf(b.position.y-world.height(b.position.x,b.position.z));worst_root_gap=maxf(worst_root_gap,gap)
  assert(gap<.002)
  trunks.append([String(id),b.transform,c.transform,c.shape.radius,c.shape.height,b.collision_layer])
  if l.near_lookup.has(id):
   prior_near+=1
   var index:int=l.near_lookup[id];var native:=l.near_forest.multimesh.get_instance_transform(index);var expected:Transform3D=l.near_transform_records[index]
   assert(native.is_equal_approx(expected) and (native*l.fir_root).distance_to(b.position)<.02)
   near_matches+=1
 trunks.sort_custom(func(a,b):return String(a[0])<String(b[0]))
 return {"label":label,"actual_building_layer_state_sha256":sha(layers),"actual_enabled_buildings":layers.filter(func(a):return a[1]==1).size(),"actual_active_trunk_shape_sha256":sha(trunks),"actual_active_trunks":trunks.size(),"near_source_matched_actual_gpu_instances":near_matches,"near_source_expected_active":prior_near,"max_active_trunk_root_height_error_m":worst_root_gap}
func run()->void:
 arm="all" # inherited material/geometry witnesses for exact previous all arm
 var args:=OS.get_cmdline_user_args()
 for a in args:
  if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
  elif a.begins_with("--meter-arm="):meter_arm=a.trim_prefix("--meter-arm=")
  elif a.begins_with("--selected-cpu-index="):requested_cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
 if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)) or OS.has_feature("web") or WebProfile.compatibility():quit(2);return
 assert(meter_arm in ARMS and requested_cpu_index>=0)
 assert(("--source-meter-review" in args)==(meter_arm!="stock") and ("--no-source-meter-review" in args)==(meter_arm=="negative"))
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
 apply_meter_arm();var active_env:=meter_env()
 await shot_meter()
 assert(physical_hash()==initial_shapes and fine_keys()==initial_keys)
 # Exact two scenes previously captured in 52560063111, no new location.
 var east:=world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95);var church:=Vector3(east.x,world.height(east.x,east.y)+22,east.y)
 await shot("03-bergwinkel-valley",east,Vector3(-70,40,80),church-Vector3.UP*13,57.0,world._chunk_key(Vector3(east.x,0,east.y)),false)
 var view_landmarks:=[actual_view_landmark_witness("03-bergwinkel-valley")]
 var near:=SwissTerrain.SOUTHWEST_RIDGE_M;var target:=Vector3(near.x+20,world.height(near.x+20,near.y)+1.2,near.y)
 await shot("05-near-ground-contact",near,Vector3(-6,4,0),target,65.0,world._chunk_key(Vector3(near.x,0,near.y)),false)
 view_landmarks.append(actual_view_landmark_witness("05-near-ground-contact"))
 assert(rows.size()==2 and meter_env()==active_env)
 var landmarks_after:=landmark_source_seat_witness();assert(landmarks_after==landmarks_before)
 var report:Dictionary={"suite":"swiss-source-physical-photometric-meter","meter_arm":meter_arm,"actual_native_inspection_only":true,"renderer":RenderingServer.get_current_rendering_method(),"render_driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_cpu_index,"draw_frames_each":DRAW_FRAMES,"source_hashes":SOURCE_SHA,"coarse_all_tiles":coarse,"initial_collision":initial_shapes,"initial_fine_keys":initial_keys,"material":materials,"original_environment":original_env,"active_environment":active_env,"actual_meter":meter_result,"rows":rows,"no_launch_no_score":true,"no_test_geometry_remaining":true,"landmark_source_seat_witness":landmarks_before,"landmark_actual_view_witnesses":view_landmarks}
 var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(report,"\t")+"\n");f.close()
 game.queue_free();await process_frame;await RenderingServer.frame_post_draw;quit(0)

