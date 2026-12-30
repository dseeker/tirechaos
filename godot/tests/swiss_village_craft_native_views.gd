extends SceneTree
# Actual native Forward+ diagnostic. Each arm uses real public Free Exploration
# and four genuine READY placements. Released camera is captured separately
# from fixed, same-world-pose terrain inspection cameras; no launch/score.
const DRAW_FRAMES:=24
const SCENE:="res://scenes/swiss_nextgen_stage.tscn"
const PHOTO_PATH:="res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg"
const PHOTO_SHA:="3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67"
# Source points and absolute matched eye/look chosen before native capture
# from the exact prior 10m and actual registered 2m source witness. The eye
# is 14m above max old/new source support at its own horizontal location.
const SOUTH_POINT:=Vector2(680.,4820.)
const SOUTH_TARGET:=Vector3(522.812866,580.915430,5976.666992)
const CANDIDATE_HOUSE:="TalwieseChalet2"
const VILLAGE_CANDIDATES:=[Vector2(24,24),Vector2(-24,24),Vector2(24,-24),Vector2(-24,-24),Vector2(36,0),Vector2(-36,0)]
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
		if a.begins_with("--swiss-village-craft-native-out="):out=a.trim_prefix("--swiss-village-craft-native-out=")
		elif a.begins_with("--selected-cpu-index="):requested_cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
	for f in ["--v04-world-preview","--true-scale-swiss","--swiss-survey-detail","--swiss-survey-complete-detail-review","--swiss-exterior-dtm","--swiss-surveyed-skyline","--swiss-village-realist","--no-swiss-terrain3d","--no-swiss-survey-crags","--no-swiss-photo-macro","--no-swiss-surface-detail","--no-surveyed-cinema-lighting"]:
		check(f in args,"explicit matched diagnostic source flag "+f)
	check(not WorldPreviewProfile.enabled("--swiss-survey-crags") and not WorldPreviewProfile.enabled("--swiss-photo-macro") and not WorldPreviewProfile.enabled("--swiss-surface-detail") and not ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"),"other material/light reviews intentionally off")
	arm="positive" if WorldPreviewProfile.enabled("--swiss-village-craft") else ("negative" if "--no-swiss-village-craft" in args else "stock")
	var positive:=arm=="positive"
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
	check(g.visual and g.career.exploring() and g.career.read_only and g.state=="READY" and g.world.survey_detail.complete_archive_active and is_instance_valid(g.exposure) and not is_instance_valid(g.terrain3d_visual),"actual native stage source and real Explore authority")
	check(target_hash()=={"count":8977,"hash":"a0f459084854d4fce69185e16730854a674ce715c73988557069f4c8dbbdee33"},"same immutable actual target identity/mass/recipe as prior exact physical proof")
	if failed!=0:quit(failed);return
	var en:WorldEnvironment=g.find_children("*","WorldEnvironment",true,false)[0]
	var sun:DirectionalLight3D=g.find_children("*","DirectionalLight3D",true,false)[0]
	var environment:Dictionary={"tonemap":en.environment.tonemap_mode,"exposure":en.environment.tonemap_exposure,"sky_intensity":en.environment.background_intensity,"sky_energy":en.environment.background_energy_multiplier,"fog":en.environment.fog_density,"ambient_energy":en.environment.ambient_light_energy,"sun_lux":sun.light_intensity_lux,"sun_pose":pose(sun.global_transform),"real_stage_exposure":[g.exposure.exposure_aperture,g.exposure.exposure_shutter_speed,g.exposure.exposure_sensitivity]}
	var buildings:Array=g.landmarks.buildings
	var chosen:StaticBody3D=null
	var physical_rows:Array=[]
	for body:StaticBody3D in buildings:
		var shapes:Array=[]
		for child in body.get_children():
			if child is CollisionShape3D:
				var desc:Variant=child.shape.size if child.shape is BoxShape3D else (child.shape.points if child.shape is ConvexPolygonShape3D else child.shape.get_class())
				shapes.append([child.name,pose(child.transform),desc])
		physical_rows.append([str(body.name),pose(body.global_transform),shapes,g.landmarks.foundation_records.get(str(body.name),{})])
		if str(body.name)==CANDIDATE_HOUSE:chosen=body
	check(is_instance_valid(chosen) and g.landmarks.architecture.craft==positive and g.landmarks.architecture.realist,"actual deterministic fictional chalet and existing craft flag")
	var skyline:SwissSurveyedSkyline=g.world.surveyed_skyline
	check(is_instance_valid(skyline) and skyline.exact_national_seating and skyline.source_count==621 and skyline.seated_count>0,"actual existing separately surveyed exterior skyline geometry")
	if failed!=0:quit(failed);return
	var actual_skyline:Dictionary=skyline.snapshot()
	# Wall/roof/floor exact arrays, SI source coords, no invented building claim.
	var skyline_geometry_hash:=digest(skyline.geometry_records)
	var center:=Vector2(chosen.position.x,chosen.position.z)
	var attempts:Array=[];var placement:Dictionary={}
	for delta in VILLAGE_CANDIDATES:
		var p:Vector2=center+delta
		var attempt:Dictionary=await g.explore_place(p,"child_bike")
		attempts.append({"requested":[p.x,p.y],"result":attempt})
		if attempt.get("ok",false):placement=attempt;break
	check(placement.get("ok",false),"actual legal parked Explore placement near named chalet")
	if failed!=0:quit(failed);return
	if is_instance_valid(g.exploration_panel) and g.exploration_panel.visible:g.exploration_panel.close()
	await frames(3)
	var before_tire:=vec(g.tire.global_position)
	var craft_mesh_rows:Array=[]
	for child in chosen.get_children():
		if child is MeshInstance3D and child.mesh!=null:
			var surface_rows:Array=[]
			for i in child.mesh.get_surface_count():
				var arrays:Array=child.mesh.surface_get_arrays(i)
				var mat:Material=child.get_active_material(i)
				surface_rows.append({"arrays":digest(arrays),"vertices":arrays[Mesh.ARRAY_VERTEX].size(),"material":mat.get_class() if mat!=null else ""})
			craft_mesh_rows.append({"name":str(child.name),"surfaces":surface_rows})
	var result:Array=[]
	for view in [["01-close-chalet",Vector3(17,9,20)],["02-middle-chalet",Vector3(57,24,55)]]:
		var label:String=view[0];var offset:Vector3=view[1]
		var eye:=chosen.global_position+chosen.global_basis*offset
		var look:=chosen.global_position+Vector3(0,4,0)
		check(eye.y>g.world.height(eye.x,eye.z)+1.0,"actual source ground clearance at predeclared chalet camera "+label)
		var qa:=Camera3D.new();g.add_child(qa);var attrs2:CameraAttributesPhysical=g.exposure.duplicate() as CameraAttributesPhysical
		attrs2.frustum_focal_length=35.0;attrs2.frustum_focus_distance=eye.distance_to(look);attrs2.frustum_near=.08;attrs2.frustum_far=g.director.far
		qa.attributes=attrs2;qa.near=.08;qa.far=g.director.far;qa.global_position=eye;qa.look_at(look,Vector3.UP);qa.make_current()
		var canvases:Array=[];canvas_states(g,canvases)
		var row:=await capture(label,qa,"QA matched actual named chalet inspection",center)
		check(not qa.is_position_behind(look) and vec(g.tire.global_position)==before_tire,"actual fixed chalet camera and unchanged parked tire "+label)
		result.append(row)
		for c in canvases:
			if is_instance_valid(c[0]):c[0].visible=c[1]
		g.director.make_current();qa.queue_free();await process_frame
	var south_placement:Dictionary=await g.explore_place(SOUTH_POINT,"child_bike")
	check(south_placement.get("ok",false),"actual legal surveyed southern viewpoint placement")
	if failed!=0:quit(failed);return
	if is_instance_valid(g.exploration_panel) and g.exploration_panel.visible:g.exploration_panel.close()
	await frames(3)
	var eye:=Vector3(SOUTH_POINT.x,g.world.height(SOUTH_POINT.x,SOUTH_POINT.y)+7.0,SOUTH_POINT.y)
	var qa:=Camera3D.new();g.add_child(qa);var attrs2:CameraAttributesPhysical=g.exposure.duplicate() as CameraAttributesPhysical
	attrs2.frustum_focal_length=50.0;attrs2.frustum_focus_distance=eye.distance_to(SOUTH_TARGET);attrs2.frustum_near=.08;attrs2.frustum_far=g.director.far
	qa.attributes=attrs2;qa.near=.08;qa.far=g.director.far;qa.global_position=eye;qa.look_at(SOUTH_TARGET,Vector3.UP);qa.make_current()
	var canvases:Array=[];canvas_states(g,canvases)
	var south:=await capture("03-south-surveyed-vista",qa,"QA fixed actual surveyed exterior vista; visibility requires editorial review",SOUTH_POINT)
	var min_gap:=INF
	for i in range(1,120):
		var probe:=eye.lerp(SOUTH_TARGET,float(i)/120.)
		var q:=Vector2(probe.x,probe.z)
		var terrain_y:float=g.world.height(q.x,q.y) if q.y<=4960. else g.world.scenic_ring.exterior_rendered_ground(q)
		min_gap=minf(min_gap,probe.y-terrain_y)
	check(not qa.is_position_behind(SOUTH_TARGET) and min_gap>0.0,"actual southern source target projected in front, source terrain line of sight")
	south["actual_sampled_terrain_los_min_gap_m"]=min_gap
	check(write_json(out.path_join("03-south-surveyed-vista.json"),south),"actual source terrain LOS frame metadata")
	result.append(south)
	for c in canvases:
		if is_instance_valid(c[0]):c[0].visible=c[1]
	g.director.make_current();qa.queue_free();await process_frame
	check(result.size()==3 and g.state=="READY" and g.tire.freeze and g.stage_score==0 and g.hit_ids.is_empty() and saved_before==save_hash(),"all actual parked matched frames no score/save change")
	var report={"arm":arm,"actual_adapter":adapter,"requested_cpu_index":requested_cpu_index,"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_display":DisplayServer.get_name(),"environment":environment,"actual_settings":actual_settings,"source_manifest_sha256":SwissSurveyDetail.COMPLETE_MANIFEST_SHA,"source_reference_sha256":PHOTO_SHA,"rows":result,"actual_craft":positive,"actual_chalet":CANDIDATE_HOUSE,"actual_chalet_physical":physical_rows,"actual_chalet_visual":craft_mesh_rows,"actual_skyline":actual_skyline,"actual_skyline_geometry_sha256":skyline_geometry_hash,"actual_village_placement_attempts":attempts,"actual_south_placement":south_placement,"failure_count":failed,"saved_before":saved_before,"saved_after":save_hash(),"native_art_accepted":false,"no_launch_claim":true}
	check(write_json(out.path_join("report.json"),report),"native report saved")
	print("SWISS_VILLAGE_CRAFT_NATIVE "+JSON.stringify({"arm":arm,"actual_regions":result.size(),"failures":failed,"actual_adapter":adapter}))
	g.trace.close()
	quit(failed)
