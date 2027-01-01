extends SceneTree
const FullSourcePolicy=preload("res://tests/irish_root118_camera_full_source_policy.gd")
# Small native editorial smoke, not whole-map or physical GPU acceptance.
# Separate READY, natural first-contact and geographic inspection shards.
# Rendering is disabled before actual scene construction and between images.
# Only the separately labelled inspection arm writes camera pose; gameplay
# arms use the real active render owner and never write any body or score.
const VIEWS:=[
	["ground-grass",58.,-20.,.55,63.,-18.],
	["near-pond-dry-bank",125.,-45.,1.4,130.,-50.],
	["early-west-crest",45.,-65.,7.5,104.,-108.],
	["early-east-hollow",55.,145.,7.5,126.,225.],
	["east-far-flank",620.,350.,8.,660.,420.],
	["lower-west-horizon",940.,-350.,8.,1130.,0.],
]
var source:String
var arm:String
var raw:String
var game:Node3D
var world:MountainWorld
var cam:Camera3D
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
var source_receipt:Dictionary={}
var fx_arm: String
var sphere:=SphereShape3D.new()
var full_policy:Dictionary={}
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func v(p:Vector3)->Array:return vec(p)
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func actual_source_receipt()->Dictionary:
	var profile:=world.regional_profile as IrishRegionalTerrain
	var early:Array=[]
	if profile.early_district_active:
		for sector:Dictionary in IrishRegionalTerrain.EARLY_DISTRICT.SECTORS:
			var q:Vector2=sector.world
			var authored:=IrishRegionalTerrain.MEADOWS.rolling(q.x,q.y,profile.lower_brook_active)
			early.append({"id":sector.id,"p":[q.x,q.y],"delta_m":IrishRegionalTerrain.EARLY_DISTRICT.correction(q.x,q.y,profile.opw_field_relief,profile.lower_brook_active,authored),"ground_m":world.height(q.x,q.y)})
	var carton_panels:=0;var carton_bad:=0
	for child in world.find_children("*","MeshInstance3D",true,false):
		var node:=child as MeshInstance3D
		if node==null or node.mesh==null:continue
		for i in node.mesh.get_surface_count():
			var m:=node.get_active_material(i) as ShaderMaterial
			if m==null or m.shader==null or m.shader.resource_path!="res://shaders/carton_source_surface.gdshader":continue
			carton_panels+=1
			var a:Texture2D=m.get_shader_parameter("paper_color") as Texture2D;var b:Texture2D=m.get_shader_parameter("paper_normal") as Texture2D;var c:Texture2D=m.get_shader_parameter("paper_roughness") as Texture2D
			if a==null or a.resource_path!="res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg" or b==null or b.resource_path!="res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg" or c==null or c.resource_path!="res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg":carton_bad+=1
	var fauna:Dictionary={}
	var living:=world.regional_upland_landscape.living_meadow
	if is_instance_valid(living.opening_fauna):fauna=living.opening_fauna.snapshot()
	var art:=world.regional_landcover_art
	var mat:=world.ground_material
	var skyline:Array=[]
	for i in 4:
		var mesh:=world.regional_stream.get_node_or_null("ScenicApron_%d"%i) as MeshInstance3D
		if is_instance_valid(mesh) and is_instance_valid(mesh.mesh):skyline.append(mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size())
	return {"early_energy":profile.early_energy_active,"layered_skyline":profile.dingle_layered_apron_active,"layered_posts":profile.dingle_layered_apron_field.values.size(),"layered_sha":profile.dingle_layered_apron_field.source_sha,"skyline_mesh_vertices":skyline,"exterior_habitat":is_instance_valid(world.regional_stream.dingle_exterior_habitat),"macro":art.dingle_macro_active,"neutral_film":world.irish_neutral_film_active,"natural_film":world.irish_natural_film_active,"agx_white":world.env.tonemap_agx_white,"agx_contrast":world.env.tonemap_agx_contrast,"turf_shader":bool(mat.get_shader_parameter("irish_natural_turf_color_review")),"relief":art.turf_relief_active,"bank_bound":is_instance_valid(art.bank_eligibility) and art.wetbank_surface_active,"bank_stats":art.bank_eligibility.stats if is_instance_valid(art.bank_eligibility) else {},"height_probe_stats":art.field_height_probe_stats,"early_district":profile.early_district_active,"early_centers":early,"broad_saddles":profile.broad_saddles_active,"broad_source":profile.broad_landforms_active,"broad_posts":profile.broad_landforms_field.field.size(),"near_source":profile.near_landforms_active,"carton_adapter":CartonSurfaceArt.enabled(),"carton_actual_pbr_panels":carton_panels,"carton_bad_source_material":carton_bad,"authentic_farm_props_art":IrishAuthenticFarmProps.art_enabled(),"actual_apple_source_nodes":world.find_children("AuthenticRedAppleSource","Node3D",true,false).size(),"opening_fauna":fauna}
func terrain_receipt(p:Vector3)->Dictionary:
	var profile:=world.regional_profile as IrishRegionalTerrain
	var h:=world.height(p.x,p.z)
	var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,h+80.,p.z),Vector3(p.x,h-50.,p.z))
	query.collide_with_areas=false
	var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
	var node:Node=hit.get("collider") as Node
	var grass:Dictionary={}
	var living:=world.regional_upland_landscape.living_meadow if is_instance_valid(world.regional_upland_landscape) else null
	if is_instance_valid(living) and is_instance_valid(living.grass_renderer):grass=living.grass_renderer.snapshot()
	var material:ShaderMaterial=world.ground_material as ShaderMaterial
	return {"p":vec(p),"ground_m":h,"normal":vec(world.normal_at(p.x,p.z)),"actual_surface":world.surface_kind(p.x,p.z),"actual_water_site":profile.meadow_water_site_at(p.x,p.z),"ray_point":vec(hit.position) if not hit.is_empty() else [],"ray_collider":String(node.name) if is_instance_valid(node) else "","grass":grass,"shader":material.shader.resource_path if is_instance_valid(material) and material.shader!=null else "","broad_source_active":profile.broad_landforms_active,"broad_source_posts":profile.broad_landforms_field.field.size(),"near_source_active":profile.near_landforms_active,"opw_active":profile.opw_field_relief_active}
func actual_fx_receipt()->Dictionary:
	var impact:Array=[]
	for n in get_nodes_in_group(ImpactSpectacle.GROUP):
		var s:=n as ImpactSpectacle
		if not is_instance_valid(s):continue
		var seeds:Array=[]
		for c in s.get_children():
			var emitter:=c as CPUParticles3D
			if is_instance_valid(emitter):seeds.append({"fixed":emitter.use_fixed_seed,"seed":emitter.seed,"amount":emitter.amount})
		impact.append({"legacy_air":s.legacy_air,"chip":s.actual_chip_sprite,"air_shader":s.ring_material.shader.resource_path,"age":s.age,"emitter_seeds":seeds})
	var medium:Array=[]
	for n in get_nodes_in_group(MaterialShardFX.GROUP):
		var s:=n as MaterialShardFX
		if is_instance_valid(s) and not s.rolling:medium.append(s.snapshot())
	return {"atlas":ImpactContactAtlas.enabled(),"shard_tier":MaterialShardFX.enabled(),"impact":impact,"medium":medium}
func surface(p:Vector3)->float:return CameraSubjectVisibility.surface(game.world,p)
func current_proxy_count()->int:return game.find_children("ActualFixedCameraRenderView","Camera3D",true,false).size()
func is_actual_handheld()->bool:
	var rig:SkateCameraRig=game.camera.skate
	return rig.active and (game.camera.shot==DescentCamera.Shot.SKATE or (game.state=="READY" and rig.ready_primed))
func viewport_rect(panel:Control)->Rect2:
	var m:=panel.get_global_transform_with_canvas()
	var a:=m*Vector2.ZERO;var b:=m*Vector2(panel.size.x,0)
	var c:=m*Vector2(0,panel.size.y);var d:=m*panel.size
	var lo:=a.min(b).min(c).min(d);var hi:=a.max(b).max(c).max(d)
	return Rect2(lo,hi-lo)
func actual_geometry(cam:Camera3D)->Dictionary:
	# Same actual source collision sphere and 64 collision-cylinder boundary
	# points as independent Skate READY fixture. Never infer from rig labels.
	var p:Vector3=game.tire.global_position
	var eye:=cam.global_position
	var size:=cam.get_viewport().get_visible_rect().size
	var radius:float=game.camera.subject_radius
	var row:Dictionary={"actual_view_size":[size.x,size.y],"actual_eye_m":eye.y-surface(eye),"actual_fov":cam.fov,"actual_handheld":is_actual_handheld()}
	if not row.actual_handheld and not game.impact_cinematic.active:return row
	var space:=cam.get_world_3d().direct_space_state
	sphere.radius=.22
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,eye);q.collision_mask=7;q.collide_with_bodies=true;q.collide_with_areas=false
	var near_clearance:=INF
	for x:float in [.0,.5,1.0]:
		for y:float in [.0,.5,1.0]:
			var near_point:=cam.project_position(Vector2(size.x*x,size.y*y),cam.near+.015)
			near_clearance=minf(near_clearance,near_point.y-surface(near_point))
	var ground_hits:=0
	var ground_rays:Array[Dictionary]=[]
	for x:float in [.28,.5,.72]:
		for y:float in [.70,.87]:
			var point:=Vector2(size.x*x,size.y*y)
			var origin:=cam.project_ray_origin(point)
			var ray_dir:=cam.project_ray_normal(point)
			var ray:=PhysicsRayQueryParameters3D.create(origin,origin+ray_dir*80.0,1)
			ray.hit_back_faces=true
			var hit:Dictionary=space.intersect_ray(ray)
			# Original strict ground classification unmodified. Preserve actual
			# ray geometry including rejected blockers and truly absent hits.
			var classified:bool=not hit.is_empty() and (FreeExplorePlacement.is_ground(game.world,hit.get("collider")) or absf(float(hit.position.y)-surface(hit.position))<.38)
			if classified:ground_hits+=1
			var actual:Dictionary={"uv":[x,y],"origin":v(origin),"direction":v(ray_dir),"max_distance_m":80.,"hit":not hit.is_empty(),"classified_ground":classified}
			if not hit.is_empty():
				var collider:Object=hit.get("collider")
				var hp:Vector3=hit.position
				var normal:Vector3=hit.normal
				actual["collider_name"]=str(collider.name) if collider is Node else ""
				actual["collider_class"]=collider.get_class() if is_instance_valid(collider) else ""
				actual["collider_layer"]=collider.collision_layer if collider is CollisionObject3D else -1
				actual["collider_shape_index"]=hit.get("shape",-1)
				actual["actual_hit_position"]=v(hp)
				actual["actual_hit_normal"]=v(normal)
				actual["actual_hit_distance_m"]=origin.distance_to(hp)
				actual["actual_source_ground_y"]=surface(hp)
				actual["actual_source_ground_error_m"]=absf(hp.y-surface(hp))
			ground_rays.append(actual)
	var center:=cam.unproject_position(p)
	var min_uv:=Vector2(INF,INF);var max_uv:=Vector2(-INF,-INF)
	var whole:=true
	for offset:Vector3 in [Vector3.ZERO,Vector3.UP*radius,Vector3.DOWN*radius,Vector3.LEFT*radius,Vector3.RIGHT*radius,Vector3.FORWARD*radius,Vector3.BACK*radius]:
		var probe_point:=p+offset
		var point:=cam.unproject_position(probe_point)
		whole=whole and not cam.is_position_behind(probe_point) and cam.is_position_in_frustum(probe_point)
		min_uv=min_uv.min(point/size);max_uv=max_uv.max(point/size)
	var origin:=p
	origin.y=maxf(origin.y,surface(origin)+.22)
	var los:=PhysicsRayQueryParameters3D.create(origin,eye,1);los.hit_back_faces=true
	var cylinder_shape:CollisionShape3D
	for child in game.tire.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D:cylinder_shape=child;break
	var cylinder_whole:=false
	var cylinder_height:=0.
	if is_instance_valid(cylinder_shape):
		var cylinder:=cylinder_shape.shape as CylinderShape3D
		row["physical_cylinder_radius_m"]=cylinder.radius
		row["physical_cylinder_width_m"]=cylinder.height
		row["physical_cylinder_axis"]=v(cylinder_shape.global_basis.y.normalized())
		var cmin:=Vector2(INF,INF);var cmax:=Vector2(-INF,-INF)
		cylinder_whole=true
		for side:float in [-.5,.5]:
			for i in 32:
				var theta:=TAU*float(i)/32.
				var local:=Vector3(cylinder.radius*cos(theta),cylinder.height*side,cylinder.radius*sin(theta))
				var actual_point:=cylinder_shape.global_transform*local
				var screen_point:=cam.unproject_position(actual_point)
				cmin=cmin.min(screen_point/size);cmax=cmax.max(screen_point/size)
				cylinder_whole=cylinder_whole and cam.is_position_in_frustum(actual_point) and not cam.is_position_behind(actual_point)
		cylinder_height=cmax.y-cmin.y
		row["physical_cylinder_bbox_uv"]=[cmin.x,cmin.y,cmax.x,cmax.y]
		var subject_rect:=Rect2(cmin*size,(cmax-cmin)*size)
		var panel:Control=game.launch_controls
		var visible_panel:=is_instance_valid(panel) and panel.is_visible_in_tree()
		var hud_rect:=viewport_rect(panel) if visible_panel else Rect2()
		row["actual_launch_panel_visible"]=visible_panel
		row["actual_launch_panel_rect"]=[hud_rect.position.x,hud_rect.position.y,hud_rect.size.x,hud_rect.size.y]
		row["actual_launch_panel_in_viewport"]=visible_panel and Rect2(Vector2.ZERO,size).encloses(hud_rect)
		row["actual_launch_panel_overlap_fraction"]=subject_rect.intersection(hud_rect).get_area()/maxf(1e-6,subject_rect.get_area()) if visible_panel else 0.
	row["physical_cylinder_framed"]=cylinder_whole
	row["physical_cylinder_height_fraction"]=cylinder_height
	row["sphere_clear"]=space.intersect_shape(q,1).is_empty()
	row["near_min_clearance_m"]=near_clearance
	row["ground_ray_hits"]=ground_hits
	row["ground_ray_total"]=6
	row["actual_ground_ray_receipts"]=ground_rays
	row["center_uv"]=[center.x/size.x,center.y/size.y]
	row["framed"]=cam.is_position_in_frustum(p) and not cam.is_position_behind(p)
	row["sphere_envelope_framed"]=whole
	row["bbox_uv"]=[min_uv.x,min_uv.y,max_uv.x,max_uv.y]
	row["los_clear"]=space.intersect_ray(los).is_empty()
	row["actual_camera_tire_offset"]=v(eye-p)
	return row

func geom_safe(g:Dictionary,ready:bool)->bool:
	if not bool(g.get("actual_handheld",false)) and not game.impact_cinematic.active:return true
	var ok:bool=bool(g.get("sphere_clear",false)) and bool(g.get("sphere_envelope_framed",false)) and bool(g.get("physical_cylinder_framed",false)) and bool(g.get("los_clear",false)) and float(g.get("near_min_clearance_m",0))>=.05 and int(g.get("ground_ray_hits",0))>=1
	if ready:ok=ok and bool(g.get("actual_launch_panel_visible",false)) and bool(g.get("actual_launch_panel_in_viewport",false)) and float(g.get("actual_launch_panel_overlap_fraction",1.))<.001
	return ok

func take(name:String,inspection:bool,anchor:Vector3,focus:Vector3=Vector3.ZERO)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var actual_cam:=root.get_camera_3d()
	var geometry:=actual_geometry(actual_cam)
	ck(geom_safe(geometry,game.state=="READY"),"actual native current operator or impact geometry "+name)
	var paired:Dictionary={}
	var impact:ImpactCinematic=game.impact_cinematic
	if impact.active and impact.close_pair_review_active:
		var points:=impact.close_pair_target_points
		var target_visible:=not points.is_empty()
		var tmin:=Vector2(INF,INF);var tmax:=Vector2(-INF,-INF);var vs:=actual_cam.get_viewport().get_visible_rect().size
		for point:Vector3 in points:
			target_visible=target_visible and actual_cam.is_position_in_frustum(point) and not actual_cam.is_position_behind(point)
			var uv:=actual_cam.unproject_position(point)/vs;tmin=tmin.min(uv);tmax=tmax.max(uv)
		paired={"actual_target_mesh_points":points.size(),"actual_whole_target":target_visible,"actual_target_bbox_uv":[tmin.x,tmin.y,tmax.x,tmax.y] if not points.is_empty() else [],"required":impact.paired,"release_reason":impact.close_pair_handoff_reason}
		if impact.paired:ck(points.size()>=8 and target_visible and geometry.get("physical_cylinder_framed",false),"actual native whole paired target and tire "+name)
	var img:=root.get_texture().get_image();var t:RigidBody3D=game.tire
	var path:=raw.path_join(name+".png")
	var good:=img!=null and img.get_width()==1280 and img.get_height()==720 and img.save_png(path)==OK
	ck(good and actual_cam==cam,"original actual 1280x720 native "+name)
	if good:
		var row:Dictionary={"name":name,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":img.get_width(),"height":img.get_height(),"inspection_only":inspection,"engine_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"game_time":game.time,"state":game.state,"run_id":game.run_id,"score":game.stage_score,"hits":game.career_hits.hits.duplicate(true),"tire":vec(t.global_position),"velocity":vec(t.linear_velocity),"angular":vec(t.angular_velocity),"path_m":game.total_path,"view_eye":vec(cam.global_position),"view_focus":vec(focus if inspection else cam.global_position-cam.global_basis.z),"view_basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"fov":cam.fov,"current_name":String(cam.name),"fixed_proxy":game._fixed_camera_presentation_enabled() and cam==game.fixed_camera_presentation.proxy,"canonical_current":game.camera.current,"director":game.camera.director_snapshot() if not inspection else {},"lens":game.camera.lens_snapshot() if not inspection else {},"eye_clearance_m":cam.global_position.y-world.height(cam.global_position.x,cam.global_position.z),"terrain":terrain_receipt(anchor),"actual_fx":actual_fx_receipt(),"hud":game.hud_art.get_script().resource_path,"launch_controls_visible":game.launch_controls.visible if not inspection else false}
		row["camera_geometry"]=geometry;row["actual_render_pair"]=paired;row["actual_impact_cue"]=game.impact_cinematic.snapshot(actual_cam,game.tire.position) if game.impact_cinematic.active else {};rows.append(row)
		var f:=FileAccess.open(raw.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(raw.path_join("views.partial.jsonl")) else FileAccess.WRITE)
		if f!=null:f.seek_end();f.store_line(JSON.stringify(row));f.close()
	RenderingServer.render_loop_enabled=false
func finish(initial_save:String)->void:
	var report:Dictionary={"source":source,"full_policy":full_policy,"arm":arm,"fx_arm":fx_arm,"actual_flags":OS.get_cmdline_user_args(),"feature_state":ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values),"source_profile":world.regional_profile.get_script().resource_path,"actual_source_receipt":source_receipt,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"save_unchanged":save_hash()==initial_save,"checks":checks,"failures":failures,"rows":rows,"editorial_accepted":false,"whole_map_accepted":false,"physical_gpu_claim":false}
	game.trace.close()
	var f:=FileAccess.open(raw.path_join("report.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify(report,"  "));f.close();quit(int(failures!=0))
func run()->void:
	source=arg("--source-sha=");arm=arg("--early-arm=");raw=arg("--capture-dir=");fx_arm=arg("--fx-arm=")
	if source.length()!=40 or arm!="natural-first" or raw.is_empty() or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_MEADOW_VIEWS_ISOLATED")!="1" or OS.get_cmdline_user_args().has("--capture-mode"):quit(2);return
	var initial_save:=save_hash()
	DirAccess.make_dir_recursive_absolute(raw)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=root.get_camera_3d()
	if not is_instance_valid(world) or not is_instance_valid(cam):quit(3);return
	ck(game.state=="READY" and game.tire.freeze and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty() and game.career.selected_id=="child_bike" and initial_save=="absent","actual ordinary career READY, no injected progress or capture mode")
	ck(world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain,"actual ordinary Irish regional world")
	if game._fixed_camera_presentation_enabled():ck(cam==game.fixed_camera_presentation.proxy and not game.camera.current and cam.current,"actual independent game render camera")
	source_receipt=actual_source_receipt()
	full_policy=FullSourcePolicy.receipt(game,"positive")
	ck(bool(full_policy.valid) and bool(full_policy.actual_source_receipt.skyline_native_render_mesh_witness),"actual native full source contract and four genuine apron meshes")
	ck(ExperimentalFeatures.cli_decision(&"skate_minimum_oversize_fit_review")==true and ExperimentalFeatures.runtime_requested(&"skate_minimum_oversize_fit_review") and ExperimentalFeatures.cli_decision(&"skate_short_hero_return_review")==true and ExperimentalFeatures.runtime_requested(&"skate_short_hero_return_review"),"actual root118 selected camera options")
	if failures>0:finish(initial_save);return
	var p:Vector3=game.tire.global_position
	if arm=="natural-first":
		await take("00-actual-ready",false,p)
		ck(game.aim_slider.value==0. and game.power_slider.value==12. and game.launch_button.is_visible_in_tree(),"actual ordinary default aim/power and launch input")
		game.launch_button.pressed.emit()
		await physics_frame
		ck(game.state=="RUNNING" and not game.tire.freeze,"one actual authoritative default launch")
		var launch_tick:=Engine.get_physics_frames()
		while Engine.get_physics_frames()-launch_tick<24 and game.state=="RUNNING":await physics_frame
		await take("01-natural-rolling",false,game.tire.global_position)
		while game.career_hits.hits.is_empty() and Engine.get_physics_frames()-launch_tick<300 and game.state=="RUNNING":await physics_frame
		ck(not game.career_hits.hits.is_empty() and game.state=="RUNNING","actual first solver-credited impact within 2.5 seconds")
		if not game.career_hits.hits.is_empty():
			var credit_tick:=Engine.get_physics_frames()
			await take("02-actual-first-impact",false,game.tire.global_position)
			while Engine.get_physics_frames()-credit_tick<60 and game.state=="RUNNING":await physics_frame
			ck(game.impact_cinematic.active and game.first_career_contact_used,"actual active paired first impact cinematic")
			await take("03-actual-impact-orbit",false,game.tire.global_position)
			while game.impact_cinematic.active and Engine.get_physics_frames()-credit_tick<300 and game.state=="RUNNING":await physics_frame
			ck(game.state=="RUNNING" and game.first_career_contact_used and not game.impact_cinematic.active and game.camera.shot==DescentCamera.Shot.SKATE,"actual natural return to same Skate operator")
			await take("04-actual-skate-return",false,game.tire.global_position)
		ck(game.total_path>1. and game.stage_score>0 and game.career_hits.hits.size()>0,"real natural motion and credited score, no fabricated event")
	finish(initial_save)
