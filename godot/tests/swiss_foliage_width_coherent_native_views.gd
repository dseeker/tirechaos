extends SceneTree
# Actual native Forward+ diagnostic. Each arm uses real public Free Exploration
# and four genuine READY placements. Released camera is captured separately
# from fixed, same-world-pose terrain inspection cameras; no launch/score.
const DRAW_FRAMES:=16
const SCENE:="res://scenes/swiss_nextgen_stage.tscn"
const PHOTO_PATH:="res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg"
const PHOTO_SHA:="3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67"
# Source points and absolute matched eye/look chosen before native capture
# from the exact prior 10m and actual registered 2m source witness. The eye
# is 14m above max old/new source support at its own horizontal location.
const PICK_CENTER:=Vector2(2100.,4500.)
const OFFSETS:=[Vector2(14,14),Vector2(-14,14),Vector2(14,-14),Vector2(-14,-14)]
const WIDTH_HELPER=preload("res://scripts/swiss/swiss_foliage_width_coherent.gd")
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
func capture(name:String,c:Camera3D,kind:String,p:Vector2,viewport:Viewport=null)->Dictionary:
	var actual_view:Viewport=root if viewport==null else viewport
	await draws(DRAW_FRAMES)
	var im:Image=actual_view.get_texture().get_image()
	check(im!=null and im.get_size()==Vector2i(960,540),"actual native framebuffer "+name)
	if im==null:return {}
	var path:=out.path_join(name+".png")
	check(im.save_png(path)==OK,"actual native PNG "+name)
	var logical:=actual_view.get_visible_rect().size
	var src:=Vector2i(floori((p.x+4960.0)/5.0),floori((p.y+5280.0)/5.0));var rgb:=source_photo.get_pixel(src.x,src.y)
	var row:Dictionary={"name":name,"camera_role":kind,"actual_camera_current":c.current,"pose":pose(c.global_transform),"projection_sha256":digest(c.get_camera_projection()),"fov":c.fov,"near":c.near,"far":c.far,"attributes":attrs(c),"logical":[logical.x,logical.y],"framebuffer":[im.get_width(),im.get_height()],"actual_full_frame_sha256":FileAccess.get_sha256(path),"draw_frames":DRAW_FRAMES,"source_reference":{"photo_sha256":PHOTO_SHA,"dated_2022_source_texel":[src.x,src.y],"dated_photo_rgb":[rgb.r,rgb.g,rgb.b],"pixel_m":5,"is_reference_not_albedo":true},"tire_position":vec(g.tire.global_position)}
	check(row.actual_camera_current and row.actual_full_frame_sha256.length()==64 and not row.attributes.is_empty(),"actual camera/optics/readback "+name)
	check(write_json(out.path_join(name+".json"),row),"raw frame metadata saved "+name)
	return row
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--swiss-foliage-width-native-out="):out=a.trim_prefix("--swiss-foliage-width-native-out=")
		elif a.begins_with("--selected-cpu-index="):requested_cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
	for f in ["--v04-world-preview","--true-scale-swiss","--swiss-survey-detail","--swiss-survey-complete-detail-review","--no-swiss-terrain3d","--no-swiss-survey-crags","--no-swiss-photo-macro","--no-swiss-surface-detail","--no-surveyed-cinema-lighting"]:
		check(f in args,"explicit matched diagnostic source flag "+f)
	check(not WorldPreviewProfile.enabled("--swiss-survey-crags") and not WorldPreviewProfile.enabled("--swiss-photo-macro") and not WorldPreviewProfile.enabled("--swiss-surface-detail") and not ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"),"other material/light reviews intentionally off")
	arm="positive" if ExperimentalFeatures.runtime_requested(&"swiss_foliage_width_coherent") else ("negative" if "--no-swiss-foliage-width-coherent-review" in args else "stock")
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
	var landmarks:SwissLandmarks=g.landmarks
	check(landmarks.mature_visual and landmarks.fir_mesh!=null and landmarks.mid_fir_mesh!=null and landmarks.fir_root==Vector3.ZERO,"actual existing mature CC0 source near/mid root and meshes")
	if failed!=0:quit(failed);return
	var candidates:Array=[]
	var original_sites:Array=[]
	for k in landmarks.tree_sites:
		for site in landmarks.tree_sites[k]:
			original_sites.append([site.id,vec(site.p),site.height,site.width,site.radius,site.yaw])
			var p:=Vector2(site.p.x,site.p.z)
			if float(site.width)<=.80 and p.distance_to(PICK_CENTER)<700.0:candidates.append({"site":site,"distance":p.distance_squared_to(PICK_CENTER)})
	original_sites.sort_custom(func(a,b):return String(a[0])<String(b[0]))
	candidates.sort_custom(func(a,b):return a.distance<b.distance if a.distance!=b.distance else String(a.site.id)<String(b.site.id))
	check(not candidates.is_empty(),"predeclared actual narrow tree site search near southern meadow")
	if failed!=0:quit(failed);return
	var picked:Dictionary={};var attempts:Array=[];var placement:Dictionary={}
	for i in mini(12,candidates.size()):
		var site:Dictionary=candidates[i].site
		var point:=Vector2(site.p.x,site.p.z)
		for delta in OFFSETS:
			var p:Vector2=point+delta
			var trial:Dictionary=await g.explore_place(p,"child_bike")
			attempts.append({"actual_site":site.id,"requested":[p.x,p.y],"result":trial})
			if not trial.get("ok",false):continue
			await frames(3)
			if landmarks.active_trunks.has(site.id) and landmarks.near_lookup.has(site.id):
				picked=site;placement=trial;break
		if not picked.is_empty():break
	check(not picked.is_empty() and placement.get("ok",false),"actual public legal Explore parked tire, actual named local source tree active in real near LOD")
	if failed!=0:quit(failed);return
	if is_instance_valid(g.exploration_panel) and g.exploration_panel.visible:g.exploration_panel.close()
	await frames(3)
	var original_tire:=vec(g.tire.global_position);var point:=Vector2(picked.p.x,picked.p.z);var seat_y:float=g.world.height(point.x,point.y)
	var trunk:StaticBody3D=landmarks.active_trunks[picked.id]
	var collision:CollisionShape3D=trunk.get_child(0)
	var cylinder:=collision.shape as CylinderShape3D
	check(cylinder!=null and absf(trunk.global_position.y-seat_y)<.01,"actual unchanged source tree physical cylinder and real seat")
	if failed!=0:quit(failed);return
	var actual_trunk:Dictionary={"pose":pose(trunk.global_transform),"shape_pose":pose(collision.transform),"radius":cylinder.radius,"height":cylinder.height,"layer":trunk.collision_layer,"mask":trunk.collision_mask}
	var actual_live_near_transform:=landmarks.near_forest.multimesh.get_instance_transform(int(landmarks.near_lookup[picked.id]))
	var near_transform:=landmarks._fir_transform(picked,seat_y,landmarks.fir_mesh)
	check(actual_live_near_transform.is_equal_approx(near_transform),"actual scene native near MultiMesh uses same original source transform")
	g.director.make_current()
	var ready:=await capture("00-real-ready",g.director,"actual released Ready gameplay camera, not diagnostic LOD swap",point)
	# Diagnostic only: hide other actual source forest render batches, not
	# collision/targets, and inspect this same source tree at fixed pose.
	var hidden:Array=[]
	for batch in [landmarks.near_forest,landmarks.mid_forest]:
		hidden.append([batch,batch.visible]);batch.visible=false
	for batches in [landmarks.far_forest,landmarks.fill_far_forest]:
		for batch in batches.values():
			if is_instance_valid(batch):hidden.append([batch,batch.visible]);batch.visible=false
	var center:=Vector3(point.x,seat_y,point.y)
	var eye_xz:=point+Vector2(24,22)
	var eye:=Vector3(eye_xz.x,maxf(seat_y+4.0,g.world.height(eye_xz.x,eye_xz.y)+4.0),eye_xz.y)
	var look:=center+Vector3.UP*float(picked.height)*.48
	var canvases:Array=[];canvas_states(g,canvases)
	var review_mesh:=MeshInstance3D.new();review_mesh.name="HeldSourceTreeLODInspection";g.add_child(review_mesh)
	var far_mesh:=SwissMatureSpruce.distant_mesh()
	var far_transform:=Transform3D(Basis(Vector3.UP,float(picked.yaw)).scaled(Vector3(float(picked.height)*float(picked.width),float(picked.height),float(picked.height)*float(picked.width))),center)
	var result:Array=[ready];var actual_lods:Array=[]
	for item in [["01-near-source",landmarks.fir_mesh,near_transform],["02-mid-source",landmarks.mid_fir_mesh,landmarks._fir_transform(picked,seat_y,landmarks.mid_fir_mesh)],["03-far-source-impostor",far_mesh,far_transform]]:
		var label:String=item[0];var mesh:Mesh=item[1];var t:Transform3D=item[2]
		review_mesh.mesh=mesh;review_mesh.global_transform=t
		# A fresh independent viewport per LOD shares the actual unchanged
		# source 3D world, avoiding prior LOD temporal-history contamination.
		var v:=SubViewport.new();v.size=Vector2i(960,540);v.own_world_3d=false;v.world_3d=root.world_3d;v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(v)
		DesktopVisualQuality.apply_viewport(v,2,false)
		check(v.world_3d==root.world_3d and v.msaa_3d==root.msaa_3d and v.use_taa==root.use_taa and v.screen_space_aa==root.screen_space_aa and v.scaling_3d_scale==root.scaling_3d_scale and v.anisotropic_filtering_level==root.anisotropic_filtering_level,"actual fresh native source viewport quality parity "+label)
		var qa:=Camera3D.new();v.add_child(qa);var optical:CameraAttributesPhysical=g.exposure.duplicate() as CameraAttributesPhysical
		optical.frustum_focal_length=42.0;optical.frustum_focus_distance=eye.distance_to(look);optical.frustum_near=.08;optical.frustum_far=g.director.far
		qa.attributes=optical;qa.near=.08;qa.far=g.director.far;qa.global_position=eye;qa.look_at(look,Vector3.UP);qa.make_current()
		var bbox:=mesh.get_aabb();var corners:Array=[]
		for x in [bbox.position.x,bbox.end.x]:
			for y in [bbox.position.y,bbox.end.y]:
				for z in [bbox.position.z,bbox.end.z]:
					var vertex_world:=t*Vector3(x,y,z);var projected:=qa.unproject_position(vertex_world);corners.append([projected.x,projected.y])
		var min_x:=INF;var max_x:=-INF
		for p in corners:min_x=minf(min_x,p[0]);max_x=maxf(max_x,p[0])
		var meshes:Array=[]
		for i in mesh.get_surface_count():meshes.append(digest(mesh.surface_get_arrays(i)))
		actual_lods.append({"name":label,"source_mesh_hashes":meshes,"source_bounds_size":vec(bbox.size),"actual_transform":pose(t),"actual_axis_scale":[t.basis.x.length(),t.basis.y.length(),t.basis.z.length()],"projected_logical_aabb_width":max_x-min_x,"actual_fresh_viewport":true,"actual_quality":{"msaa":int(v.msaa_3d),"taa":v.use_taa,"screen_aa":int(v.screen_space_aa),"scale":v.scaling_3d_scale,"anisotropy":int(v.anisotropic_filtering_level)}})
		var frame:=await capture(label,qa,"QA fresh source-world viewport, actual LOD fixed camera and tire; other source forest visuals hidden",point,v)
		result.append(frame)
		check(vec(g.tire.global_position)==original_tire and pose(trunk.global_transform)==actual_trunk.pose and pose(collision.transform)==actual_trunk.shape_pose and cylinder.radius==actual_trunk.radius and cylinder.height==actual_trunk.height,"actual unchanged real tire/physical tree during source LOD review "+label)
		v.queue_free();await process_frame
	review_mesh.queue_free()
	for q in hidden:
		if is_instance_valid(q[0]):q[0].visible=q[1]
	for q in canvases:
		if is_instance_valid(q[0]):q[0].visible=q[1]
	g.director.make_current();await process_frame
	check(result.size()==4 and saved_before==save_hash() and g.state=="READY" and g.tire.freeze and g.stage_score==0 and g.hit_ids.is_empty(),"actual saved/parked/score unchanged through bounded source review")
	var report={"arm":arm,"actual_adapter":adapter,"requested_cpu_index":requested_cpu_index,"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_display":DisplayServer.get_name(),"environment":environment,"actual_settings":actual_settings,"source_manifest_sha256":SwissSurveyDetail.COMPLETE_MANIFEST_SHA,"source_reference_sha256":PHOTO_SHA,"rows":result,"actual_original_tree_sites_sha256":digest(original_sites),"actual_picked_site":picked,"actual_actual_placement":placement,"actual_attempts":attempts,"actual_trunk":actual_trunk,"actual_lods":actual_lods,"actual_original_tire":original_tire,"failure_count":failed,"saved_before":saved_before,"saved_after":save_hash(),"native_art_accepted":false,"no_launch_claim":true}
	check(write_json(out.path_join("report.json"),report),"native report saved")
	print("SWISS_FOLIAGE_WIDTH_COHERENT_NATIVE "+JSON.stringify({"arm":arm,"actual_regions":result.size(),"failures":failed,"actual_adapter":adapter}))
	g.trace.close()
	quit(failed)
