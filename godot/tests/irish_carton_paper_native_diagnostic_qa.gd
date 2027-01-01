extends SceneTree
const PAPER=preload("res://scripts/carton_paper_impact_fx.gd")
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
var seed_rows:Array[Dictionary]=[]
var seed_owner_counts:Dictionary={}
var seed_violations:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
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
# QA-only seed treatment, narrowly scoped to known non-colliding visual
# particle owners BEFORE their actual emitting=true; no global RNG writes,
# no production files/RNG/physical input modified. Preserve every original
# observed seed, and fail if any unclassified/already-emitting owner appears.
func seed_visual_node(node:Node)->void:
	if not node is CPUParticles3D and not node is GPUParticles3D:return
	var parent:=node.get_parent()
	var script:Script=parent.get_script() as Script if is_instance_valid(parent) else null
	var owner_path:String=script.resource_path if is_instance_valid(script) else ""
	var approved:=node is CPUParticles3D and owner_path in ["res://scripts/tire_terrain_fx.gd","res://scripts/impact_spectacle.gd"]
	var original_seed:int=int(node.get("seed"))
	var original_fixed:bool=bool(node.get("use_fixed_seed"))
	var was_emitting:bool=bool(node.get("emitting"))
	var ordinal:=int(seed_owner_counts.get(owner_path,0))
	seed_owner_counts[owner_path]=ordinal+1
	var assigned:int=0
	if approved and not was_emitting:
		assigned=0x5A4B21+ordinal*7919+(100003 if owner_path.ends_with("impact_spectacle.gd") else 0)
		node.set("use_fixed_seed",true);node.set("seed",assigned)
	else:seed_violations+=1
	seed_rows.append({"owner":owner_path,"ordinal":ordinal,"original_seed":original_seed,"original_fixed":original_fixed,"was_emitting":was_emitting,"treated":approved and not was_emitting,"assigned_seed":assigned,"actual_seed":int(node.get("seed")),"actual_fixed":bool(node.get("use_fixed_seed")),"amount":int(node.get("amount")),"tick":Engine.get_physics_frames()})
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
	var paper:Array=[]
	for n in get_nodes_in_group(PAPER.GROUP):
		if is_instance_valid(n):paper.append(n.call("snapshot"))
	return {"atlas":ImpactContactAtlas.enabled(),"shard_tier":MaterialShardFX.enabled(),"paper_enabled":PAPER.enabled(),"impact":impact,"medium":medium,"paper":paper}
func take(name:String,inspection:bool,anchor:Vector3,focus:Vector3=Vector3.ZERO)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var actual_cam:=root.get_camera_3d()
	var img:=root.get_texture().get_image();var t:RigidBody3D=game.tire
	var path:=raw.path_join(name+".png")
	var good:=img!=null and img.get_width()==1280 and img.get_height()==720 and img.save_png(path)==OK
	ck(good and actual_cam==cam,"original actual 1280x720 native "+name)
	if good:
		var row:Dictionary={"name":name,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":img.get_width(),"height":img.get_height(),"inspection_only":inspection,"engine_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"game_time":game.time,"state":game.state,"run_id":game.run_id,"score":game.stage_score,"hits":game.career_hits.hits.duplicate(true),"tire":vec(t.global_position),"velocity":vec(t.linear_velocity),"angular":vec(t.angular_velocity),"path_m":game.total_path,"view_eye":vec(cam.global_position),"view_focus":vec(focus if inspection else cam.global_position-cam.global_basis.z),"view_basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"fov":cam.fov,"current_name":String(cam.name),"fixed_proxy":game._fixed_camera_presentation_enabled() and cam==game.fixed_camera_presentation.proxy,"canonical_current":game.camera.current,"director":game.camera.director_snapshot() if not inspection else {},"lens":game.camera.lens_snapshot() if not inspection else {},"eye_clearance_m":cam.global_position.y-world.height(cam.global_position.x,cam.global_position.z),"terrain":terrain_receipt(anchor),"actual_fx":actual_fx_receipt(),"seed_record_count":seed_rows.size(),"hud":game.hud_art.get_script().resource_path,"launch_controls_visible":game.launch_controls.visible if not inspection else false}
		rows.append(row)
		var f:=FileAccess.open(raw.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(raw.path_join("views.partial.jsonl")) else FileAccess.WRITE)
		if f!=null:f.seek_end();f.store_line(JSON.stringify(row));f.close()
	RenderingServer.render_loop_enabled=false
func finish(initial_save:String)->void:
	var report:Dictionary={"source":source,"arm":arm,"fx_arm":fx_arm,"qa_visual_seed_treatment":true,"seed_records":seed_rows,"seed_violations":seed_violations,"actual_flags":OS.get_cmdline_user_args(),"feature_state":ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values),"source_profile":world.regional_profile.get_script().resource_path,"actual_source_receipt":source_receipt,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"save_unchanged":save_hash()==initial_save,"checks":checks,"failures":failures,"rows":rows,"editorial_accepted":false,"whole_map_accepted":false,"physical_gpu_claim":false}
	game.trace.close()
	var f:=FileAccess.open(raw.path_join("report.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify(report,"  "));f.close();quit(int(failures!=0))
func run()->void:
	source=arg("--source-sha=");arm=arg("--early-arm=");raw=arg("--capture-dir=");fx_arm=arg("--fx-arm=")
	if source.length()!=40 or arm!="natural-first" or fx_arm not in ["legacy-stock","legacy-negative","paper-stock","paper-positive","paper-negative"] or not OS.get_cmdline_user_args().has("--qa-seed-visual-only") or raw.is_empty() or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_MEADOW_VIEWS_ISOLATED")!="1" or OS.get_cmdline_user_args().has("--capture-mode"):quit(2);return
	var initial_save:=save_hash()
	DirAccess.make_dir_recursive_absolute(raw)
	RenderingServer.render_loop_enabled=false
	node_added.connect(seed_visual_node)
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=root.get_camera_3d()
	if not is_instance_valid(world) or not is_instance_valid(cam):quit(3);return
	ck(game.state=="READY" and game.tire.freeze and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty() and game.career.selected_id=="child_bike" and initial_save=="absent","actual ordinary career READY, no injected progress or capture mode")
	ck(world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain,"actual ordinary Irish regional world")
	if game._fixed_camera_presentation_enabled():ck(cam==game.fixed_camera_presentation.proxy and not game.camera.current and cam.current,"actual independent game render camera")
	source_receipt=actual_source_receipt()
	var p:Vector3=game.tire.global_position
	if arm=="ready":
		await take("00-actual-ready",false,p)
	elif arm=="natural-first":
		if not fx_arm.is_empty():await take("00-fx-actual-ready",false,p)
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
			while Engine.get_physics_frames()-credit_tick<30 and game.state=="RUNNING":await physics_frame
			await take("03-actual-mid-impact",false,game.tire.global_position)
			while Engine.get_physics_frames()-credit_tick<60 and game.state=="RUNNING":await physics_frame
			await take("04-actual-post-impact",false,game.tire.global_position)
		ck(game.total_path>1. and game.stage_score>0 and game.career_hits.hits.size()>0,"real natural motion and credited score, no fabricated event")
	else:
		game.set_process(false);game.set_physics_process(false)
		game.camera.set_process(false);game.camera.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		var nav:=root.get_node_or_null("ModeNavigation") as CanvasLayer
		if is_instance_valid(nav):nav.visible=false
		for i:int in ([0,1] if arm=="ground-pond" else ([2,3] if arm=="early-fields" else [4,5])):
			var v:Array=VIEWS[i];var anchor:=Vector3(float(v[1]),world.height(float(v[1]),float(v[2])),float(v[2]))
			var eye:=anchor+Vector3.UP*float(v[3]);var focus:=Vector3(float(v[4]),world.height(float(v[4]),float(v[5]))+.7,float(v[5]))
			ck(not world.in_lake(anchor.x,anchor.z) and not world.outside_map(anchor),"actual predeclared dry inspection "+String(v[0]))
			cam.global_position=eye;cam.look_at(focus)
			if cam.attributes is CameraAttributesPhysical:
				var attr:=cam.attributes as CameraAttributesPhysical;attr.frustum_focal_length=12./tan(deg_to_rad(65.)*.5)
			cam.fov=65.
			world.sync_region(anchor)
			if is_instance_valid(world.regional_upland_landscape):
				world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
				if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
				if is_instance_valid(world.regional_upland_landscape.living_meadow):world.regional_upland_landscape.living_meadow._sync(Vector2(eye.x,eye.z),true)
			await frames(4)
			await take("%02d-%s"%[i+4,String(v[0])],true,anchor,focus)
		ck(game.tire.global_position.is_equal_approx(p) and game.stage_score==0 and game.career_hits.hits.is_empty(),"inspection never changed actual tire or score")
	ck(save_hash()==initial_save,"actual ordinary career save unchanged")
	ck(seed_violations==0 and int(seed_owner_counts.get("res://scripts/impact_spectacle.gd",0))>=3 and int(seed_owner_counts.get("res://scripts/tire_terrain_fx.gd",0))>=1,"QA-only actual visual seeds assigned before emission, no unsupported emitter")
	finish(initial_save)
