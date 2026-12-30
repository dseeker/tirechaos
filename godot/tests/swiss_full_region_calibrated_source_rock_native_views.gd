extends SceneTree
# Actual native Forward+ diagnostic. Each arm uses real public Free Exploration
# and four genuine READY placements. Released camera is captured separately
# from fixed, same-world-pose terrain inspection cameras; no launch/score.
const DRAW_FRAMES:=16
const ROCK=preload("res://scripts/swiss/swiss_source_rock_reflectance.gd")
const SCENE:="res://scenes/swiss_nextgen_stage.tscn"
const PHOTO_PATH:="res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg"
const PHOTO_SHA:="3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67"
# Source points and absolute matched eye/look chosen before native capture
# from the exact prior 10m and actual registered 2m source witness. The eye
# is 14m above max old/new source support at its own horizontal location.
const SITES:=[
	["WN",Vector2(-4455.3,-1465.4),Vector3(-4452.495,1357.608,-1484.897),Vector3(-4459.557,1346.379,-1458.627),1347.11743178864,1351.79199186713,"ICE"],
	["EN",Vector2(3114.7,-3949.4),Vector3(3133.649,254.903,-3954.781),Vector3(3106.78,242.545,-3950.529),245.067119528771,249.950693540275,"GRASS"],
	["WS",Vector2(-3925.3,754.6),Vector3(-3908.007,1301.088,764.031),Vector3(-3930.162,1272.426,748.247),1272.52004419205,1278.06611327082,"POWDER"],
	["ES",Vector2(544.7,3632.6),Vector3(535.264,1028.805,3615.309),Vector3(545.35,981.731,3640.574),987.40265507996,982.665053455159,"GRASS"]]
var failed:=0
var out:=""
var arm:=""
var requested_cpu_index:=-1
var g:Variant
var source_photo:Image
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func draws(n:int)->void:
	for i in n:await RenderingServer.frame_post_draw
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(t:Transform3D)->Array:return [vec(t.origin),vec(t.basis.x),vec(t.basis.y),vec(t.basis.z)]
func digest(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func write_json(path:String,data:Dictionary)->bool:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(data,"  ")+"\n");f.close();return true
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func target_hash()->Dictionary:
	var rows:Array=[]
	for specs in g.targets.placements.values():
		for q in specs:
			rows.append([q.id,q.position.x,q.position.y,q.radius,q.category,q.mass,str(q.get("recipe","")),bool(q.get("whimsical",false))])
	rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
	return {"count":rows.size(),"hash":JSON.stringify(rows).sha256_text()}
func ground_ray(p:Vector2)->Dictionary:
	var h:float=g.world.height(p.x,p.y);var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,h+80.0,p.y),Vector3(p.x,h-80.0,p.y),1)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider.is_in_group(SwissTerrain.COLLISION_GROUP):return {}
	return {"height":hit.position.y,"normal":vec(hit.normal)}
func actual_geometry(p:Vector2)->Dictionary:
	var w:SwissTerrain=g.world;var d:SwissSurveyDetail=w.survey_detail
	var micro:=d.micro_at(p);var patch:Node3D=w.detail_patch_nodes.get(micro)
	var mesh_rows:Array=[]
	if patch!=null:
		for m in patch.get_children():
			if m is MeshInstance3D:
				var a:Array=m.mesh.surface_get_arrays(0);mesh_rows.append({"vertices":a[Mesh.ARRAY_VERTEX].size(),"indices":a[Mesh.ARRAY_INDEX].size(),"hash":digest(a)})
	return {"height":w.height(p.x,p.y),"base":w._base_height(p.x,p.y),"normal":vec(w.normal_at(p.x,p.y)),"ray":ground_ray(p),"source_active":d.active.has(micro),"active":d.active.size(),"cache":d.cache.size(),"mesh_rows":mesh_rows,"surface_kind":w.surface_kind(p.x,p.y),"material":w.visual_material.shader.resource_path}
func attrs(c:Camera3D)->Dictionary:
	if c.attributes is CameraAttributesPhysical:
		var a:CameraAttributesPhysical=c.attributes
		return {"aperture":a.exposure_aperture,"inverse_shutter":a.exposure_shutter_speed,"sensitivity":a.exposure_sensitivity,"focal_mm":a.frustum_focal_length,"focus_m":a.frustum_focus_distance,"near":a.frustum_near,"far":a.frustum_far,"auto_exposure":a.auto_exposure_enabled}
	return {}
func canvas_states(n:Node,out_rows:Array)->void:
	if n is CanvasLayer:out_rows.append([n,n.visible]);n.visible=false
	for c in n.get_children():canvas_states(c,out_rows)
func capture(name:String,c:Camera3D,kind:String,p:Vector2)->Dictionary:
	await draws(DRAW_FRAMES)
	var im:Image=root.get_texture().get_image()
	check(im!=null and im.get_size()==Vector2i(960,540),"actual native framebuffer "+name)
	if im==null:return {}
	var path:=out.path_join(name+".png")
	check(im.save_png(path)==OK,"actual native PNG "+name)
	var logical:=root.get_visible_rect().size
	var src:=Vector2i(floori((p.x+4960.0)/5.0),floori((p.y+5280.0)/5.0));var rgb:=source_photo.get_pixel(src.x,src.y)
	var row:Dictionary={"name":name,"camera_role":kind,"actual_camera_current":c.current,"pose":pose(c.global_transform),"projection_sha256":digest(c.get_camera_projection()),"fov":c.fov,"near":c.near,"far":c.far,"attributes":attrs(c),"logical":[logical.x,logical.y],"framebuffer":[im.get_width(),im.get_height()],"actual_full_frame_sha256":FileAccess.get_sha256(path),"draw_frames":DRAW_FRAMES,"source_reference":{"photo_sha256":PHOTO_SHA,"dated_2022_source_texel":[src.x,src.y],"dated_photo_rgb":[rgb.r,rgb.g,rgb.b],"pixel_m":5,"is_reference_not_albedo":true},"tire_position":vec(g.tire.global_position)}
	check(row.actual_camera_current and row.actual_full_frame_sha256.length()==64 and not row.attributes.is_empty(),"actual camera/optics/readback "+name)
	check(write_json(out.path_join(name+".json"),row),"raw frame metadata saved "+name)
	return row
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--swiss-calibrated-source-native-out="):out=a.trim_prefix("--swiss-calibrated-source-native-out=")
		elif a.begins_with("--selected-cpu-index="):requested_cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
	for f in ["--v04-world-preview","--true-scale-swiss","--swiss-survey-detail","--swiss-survey-complete-detail-review","--no-swiss-terrain3d","--no-swiss-survey-crags","--no-swiss-photo-macro","--no-swiss-surface-detail","--no-surveyed-cinema-lighting"]:
		check(f in args,"explicit matched diagnostic source flag "+f)
	check(not WorldPreviewProfile.enabled("--swiss-survey-crags") and not WorldPreviewProfile.enabled("--swiss-photo-macro") and not WorldPreviewProfile.enabled("--swiss-surface-detail") and not ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"),"other material/light reviews intentionally off")
	var exposure_requested:=ExperimentalFeatures.runtime_requested(&"swiss_one_stop_exposure")
	var rock_requested:=ExperimentalFeatures.runtime_requested(&"swiss_source_rock_reflectance")
	arm="both" if exposure_requested and rock_requested else ("exposure" if exposure_requested else ("rock" if rock_requested else ("negative" if "--no-swiss-one-stop-exposure" in args and "--no-swiss-source-rock-reflectance" in args else "stock")))
	var positive:=true
	check(ExperimentalFeatures.defaults().get("swiss_one_stop_exposure")==false and ExperimentalFeatures.defaults().get("swiss_source_rock_reflectance")==false,"both independent flags default OFF")
	check(not out.is_empty() and DirAccess.dir_exists_absolute(out),"isolated native evidence directory")
	var rd:=RenderingServer.get_rendering_device()
	check(DisplayServer.get_name()=="X11" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan" and rd!=null and requested_cpu_index>=0 and not OS.has_feature("web") and not WebProfile.compatibility() and bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),"actual desktop Vulkan Forward+ renderer, physical light and explicit adapter index")
	if failed!=0:quit(failed);return
	var adapter:=RenderingServer.get_video_adapter_name()
	check(not adapter.is_empty(),"actual native adapter readback")
	source_photo=Image.new();var loaded:=source_photo.load(ProjectSettings.globalize_path(PHOTO_PATH))
	check(loaded==OK and source_photo.get_size()==Vector2i(2048,2048) and FileAccess.get_sha256(PHOTO_PATH)==PHOTO_SHA,"actual dated real geographic photo reference, not bound as albedo")
	if failed!=0:quit(failed);return
	seed(9127)
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
	var actual_settings:Dictionary={"quality":settings.values.get("quality"),"contact_shadows":settings.values.get("contact_shadows"),"outdoor_atmosphere":settings.values.get("outdoor_atmosphere")}
	check(actual_settings=={"quality":2,"contact_shadows":false,"outdoor_atmosphere":0},"same controlled High native actual baseline settings")
	if failed!=0:quit(failed);return
	var saved_before:=save_hash()
	set_meta(FreeExplorePlacement.STAGE_META,4)
	check(change_scene_to_file(FreeExplorePlacement.SCENE)==OK,"actual public Free Exploration entry")
	for i in 180:
		await physics_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path==SCENE:
			g=current_scene;break
	check(is_instance_valid(g),"actual Swiss geographic stage handoff")
	if failed!=0:quit(failed);return
	await frames(4)
	check(g.visual and g.career.exploring() and g.career.read_only and g.state=="READY" and g.world.survey_detail.complete_archive_active==positive and is_instance_valid(g.exposure) and not is_instance_valid(g.terrain3d_visual),"actual native stage source and real Explore authority")
	check(target_hash()=={"count":8977,"hash":"a0f459084854d4fce69185e16730854a674ce715c73988557069f4c8dbbdee33"},"same immutable actual target identity/mass/recipe as prior exact physical proof")
	if failed!=0:quit(failed);return
	var en:WorldEnvironment=g.find_children("*","WorldEnvironment",true,false)[0]
	var sun:DirectionalLight3D=g.find_children("*","DirectionalLight3D",true,false)[0]
	check(g.exposure.exposure_aperture==8.0 and g.exposure.exposure_sensitivity==100.0 and not g.exposure.auto_exposure_enabled and g.exposure.exposure_shutter_speed==(320.0 if exposure_requested else 640.0),"actual calibrated source-camera baseline exactly one stop, no QA setter")
	var material:ShaderMaterial=g.world.visual_material
	check(material.shader.resource_path==(ROCK.REVIEW if rock_requested else ROCK.STOCK),"actual native selected source rock shader")
	var source_bindings:Dictionary={}
	for k in ["albedo","normal","roughness"]:
		var t:=material.get_shader_parameter("rock_"+k) as Texture2D
		check(t!=null and ROCK.SCAN.has(t.resource_path) and FileAccess.get_sha256(t.resource_path)==ROCK.SCAN[t.resource_path] and t.get_size()==Vector2(2048,2048),"real same original scan bound "+k)
		if t!=null:source_bindings[k]={"path":t.resource_path,"source_sha256":FileAccess.get_sha256(t.resource_path),"dimensions":[t.get_width(),t.get_height()]}
	var environment:Dictionary={"tonemap":en.environment.tonemap_mode,"exposure":en.environment.tonemap_exposure,"sky_intensity":en.environment.background_intensity,"sky_energy":en.environment.background_energy_multiplier,"fog":en.environment.fog_density,"ambient_energy":en.environment.ambient_light_energy,"sun_lux":sun.light_intensity_lux,"sun_pose":pose(sun.global_transform),"real_stage_exposure":[g.exposure.exposure_aperture,g.exposure.exposure_shutter_speed,g.exposure.exposure_sensitivity]}
	var result:Array=[]
	for site in SITES:
		var label:String=site[0];var p:Vector2=site[1];var expected:float=site[5] if positive else site[4]
		var placement:Dictionary=await g.explore_place(p,"child_bike")
		check(placement.get("ok",false),"actual legal parked Explore placement "+label)
		if not placement.get("ok",false):break
		if is_instance_valid(g.exploration_panel) and g.exploration_panel.visible:g.exploration_panel.close()
		await frames(3)
		var geometry:=actual_geometry(p)
		check(absf(float(geometry.height)-expected)<.025 and absf(float(geometry.ray.get("height",1e20))-float(geometry.height))<.035 and geometry.source_active==positive and geometry.surface_kind==site[6],"actual prior source height/surface/native mesh and Jolt "+label)
		check(geometry.active<=10 and geometry.cache<=6 and geometry.mesh_rows.size()==1 and int(geometry.mesh_rows[0].vertices)==(6561 if positive else 289) and int(geometry.mesh_rows[0].indices)==(38400 if positive else 1536),"same bounded original source residency and actual positive mesh "+label)
		g.director.make_current()
		var ready:=await capture(label+"-01-real-ready",g.director,"released Ready gameplay camera with HUD",p)
		check(absf(float(ready.attributes.inverse_shutter)-(252.8395080566405 if exposure_requested else 505.679016113281))<.002,"actual released Ready camera inherited qualified one-stop with original optics compensation "+label)
		var qa:=Camera3D.new();qa.name="HeldSourceInspectionCamera";g.add_child(qa)
		var optical:CameraAttributesPhysical=g.exposure.duplicate() as CameraAttributesPhysical
		optical.frustum_focal_length=24.0;optical.frustum_focus_distance=25.0;optical.frustum_near=.08;optical.frustum_far=g.director.far
		qa.attributes=optical;qa.near=.08;qa.far=g.director.far
		qa.global_position=site[2];qa.look_at(site[3],Vector3.UP);qa.make_current()
		var canvases:Array=[];canvas_states(g,canvases)
		var inspect:=await capture(label+"-02-fixed-source-inspection",qa,"QA matched fixed source inspection, no gameplay camera claim",p)
		for q in canvases:
			if is_instance_valid(q[0]):q[0].visible=q[1]
		g.director.make_current();qa.queue_free();await process_frame
		result.append({"site":label,"source_point":[p.x,p.y],"placement":placement,"geometry":geometry,"real_ready":ready,"fixed_inspection":inspect})
		check(geometry.material==(ROCK.REVIEW if rock_requested else ROCK.STOCK),"actual source rock material persists on all region meshes "+label)
		check(inspect.attributes.inverse_shutter==(320.0 if exposure_requested else 640.0),"actual native fixed camera exposure "+label)
		check(g.state=="READY" and g.tire.freeze and g.stage_score==0 and g.hit_ids.is_empty() and target_hash().hash=="a0f459084854d4fce69185e16730854a674ce715c73988557069f4c8dbbdee33","no launch or score, actual source target identity "+label)
	check(result.size()==4 and saved_before==save_hash(),"all four distinct real regions and career file unchanged")
	var report={"arm":arm,"actual_adapter":adapter,"requested_cpu_index":requested_cpu_index,"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_display":DisplayServer.get_name(),"environment":environment,"actual_settings":actual_settings,"actual_scan_bindings":source_bindings,"source_manifest_sha256":SwissSurveyDetail.COMPLETE_MANIFEST_SHA,"source_reference_sha256":PHOTO_SHA,"rows":result,"failure_count":failed,"saved_before":saved_before,"saved_after":save_hash(),"native_art_accepted":false,"no_launch_claim":true}
	check(write_json(out.path_join("report.json"),report),"native report saved")
	print("SWISS_FULL_REGION_CALIBRATED_ROCK_NATIVE "+JSON.stringify({"arm":arm,"actual_regions":result.size(),"failures":failed,"actual_adapter":adapter}))
	g.trace.close()
	quit(failed)
