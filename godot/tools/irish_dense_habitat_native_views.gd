extends SceneTree
## Actual scene fixed-camera inspection. No tire teleport, score mutation or
## synthetic gameplay. The first image is real READY with the game's camera;
## the remainder are labeled inspection views with ordinary terrain streaming.
const DEFAULT_VIEWS := [
	["opening-wide",-7.0,12.0,16.0,115.0,0.0],
	["early-left",75.0,-52.0,2.4,110.0,-88.0],
	["middle-valley",300.0,-110.0,16.0,430.0,-160.0],
	["middle-meadow",440.0,102.0,2.4,520.0,78.0],
	["far-valley",1130.0,35.0,18.0,1230.0,15.0],
]
var game: Node3D
var world: MountainWorld
var output: String
var cam: Camera3D
var rows: Array[Dictionary] = []
var views: Array = []
func _initialize() -> void: call_deferred("run")
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func habitat_witness()->Dictionary:
	var landscape:=world.regional_upland_landscape
	if not is_instance_valid(landscape) or not is_instance_valid(landscape.living_meadow):return {}
	var living:=landscape.living_meadow
	var dense_plans:Dictionary={};var actual_corridor:Array[Vector2]=[];var actual_hazel:Array[Vector2]=[];var actual_bank:=0
	var roots:=0;var triangles:=0;var visible_roots:=0;var visible_triangles:=0;var wet:=0;var bad_seating:=0;var max_seating:=0.0
	var broad_actual_bad_swap:=0;var broad_actual_far_root_mismatch:=0;var high_actual_nodes:=0
	var broad:Node3D
	var mosaic:Node3D=living.get("mosaic") as Node3D
	if is_instance_valid(mosaic):broad=mosaic.get("broad") as Node3D
	var far_roots:Dictionary={}
	if is_instance_valid(broad):
		for key:Vector2i in broad.plans:
			for row in broad.plans[key]:
				var p:Vector3=row.pose.origin
				far_roots[Vector3i(roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000))]=true
				dense_plans[Vector2i(roundi(p.x*100),roundi(p.z*100))]=[bool(row.get("corridor",false)),bool(row.bank),int(row.id)==int(mosaic.roles[0][0])]
		for key:Vector2i in broad.far_tiles:
			var visible:bool=broad.far_tiles[key].node.visible
			if visible==mosaic.live.has(key):broad_actual_bad_swap+=1
	for child in living.find_children("*","MultiMeshInstance3D",true,false):
		var node:=child as MultiMeshInstance3D
		if node==null or node.multimesh==null or node.multimesh.mesh==null:continue
		var mm:=node.multimesh
		roots+=mm.instance_count
		var actual_tri:=mm.instance_count*floori(float(mm.mesh.get_faces().size())/3.0)
		triangles+=actual_tri
		if node.is_visible_in_tree():visible_roots+=mm.instance_count;visible_triangles+=actual_tri
		if str(node.name).begins_with("short_turf_") and floori(float(mm.mesh.get_faces().size())/3.0)==4096:high_actual_nodes+=1
		var is_far:=str(node.name).begins_with("SourceTopologyFar_")
		for j in mm.instance_count:
			var p:Vector3=(node.global_transform*mm.get_instance_transform(j)).origin
			if world.in_lake(p.x,p.z):wet+=1
			var seat:=absf(p.y-world.surface_fx_height(p.x,p.z))
			max_seating=maxf(max_seating,seat)
			if not p.is_finite() or seat>.055:bad_seating+=1
			if is_far:
				if not dense_plans.is_empty():
					var k:=Vector2i(roundi(p.x*100),roundi(p.z*100))
					var record:Array=dense_plans.get(k,[])
					if record.is_empty():
						for ix in range(-1,2):
							for iz in range(-1,2):
								if dense_plans.has(k+Vector2i(ix,iz)):record=dense_plans[k+Vector2i(ix,iz)]
					if not record.is_empty():
						if record[0]:actual_corridor.append(Vector2(p.x,p.z))
						if record[1]:actual_bank+=1
						if record[2]:actual_hazel.append(Vector2(p.x,p.z))
				var key:=Vector3i(roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000))
				if not far_roots.has(key):
					var nearby:=false
					for ix in range(-1,2):
						for iy in range(-1,2):
							for iz in range(-1,2):
								if far_roots.has(key+Vector3i(ix,iy,iz)):nearby=true
					if not nearby:broad_actual_far_root_mismatch+=1
	var actual_connected:=_connected(actual_corridor)
	var actual_hazel_connected:=_connected(actual_hazel)
	var bodies:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):
		bodies.append(str(world.get_path_to(child)))
	bodies.sort()
	return {"actual_dense_corridor_roots":actual_corridor.size(),"actual_dense_connected_roots":actual_connected,"actual_dense_bank_roots":actual_bank,"actual_hazel_roots":actual_hazel.size(),"actual_hazel_connected_roots":actual_hazel_connected,"actual_multimesh_roots":roots,"actual_multimesh_triangles":triangles,"visible_multimesh_roots":visible_roots,"visible_multimesh_triangles":visible_triangles,"broad_actual_bad_swap":broad_actual_bad_swap,"broad_actual_far_root_mismatch":broad_actual_far_root_mismatch,"high_detail_actual_nodes":high_actual_nodes,"actual_wet_roots":wet,"actual_bad_seating":bad_seating,"max_root_seating_m":max_seating,"habitat_collision_descendants":living.find_children("*","CollisionObject3D",true,false).size(),"world_physical_body_count":bodies.size(),"world_body_names_sha256":JSON.stringify(Array(bodies)).sha256_text()}

func _connected(points:Array[Vector2])->int:
	var spatial:Dictionary={};var actual_connected:=0
	for p in points:
		var key:=Vector2i(floori(p.x/2.0),floori(p.y/2.0))
		if not spatial.has(key):spatial[key]=[]
		spatial[key].append(p)
	for key:Vector2i in spatial:
		for p:Vector2 in spatial[key]:
			var connected:=false
			for i in range(-1,2):
				for j in range(-1,2):
					for q:Vector2 in spatial.get(key+Vector2i(i,j),[]):
						var d:=p.distance_squared_to(q)
						if d>.01 and d<3.24:connected=true
			if connected:actual_connected+=1
	return actual_connected

func append_actual_closeups()->void:
	# Dynamic actual water sites, no stale static geometry assumptions.
	var profile:=world.regional_profile as IrishRegionalTerrain
	if profile==null or not world.has_irish_meadow_water():return
	# Low grass inspection: select a genuinely dry regional grass position.
	var field_p:=Vector2(58,-20)
	for q:Vector2 in [Vector2(58,-20),Vector2(60,-32),Vector2(48,22),Vector2(65,40),Vector2(78,-31)]:
		if world.surface_kind(q.x,q.y)=="GRASS" and world.normal_at(q.x,q.y).y>.86 and not world.in_lake(q.x,q.y):
			field_p=q;break
	views.append(["close-natural-turf",field_p.x,field_p.y,.82,field_p.x+17.0,field_p.y+3.0])
	if not profile.meadow_pond_sites.is_empty():
		var site:Dictionary=profile.meadow_pond_sites[0]
		var center:Vector2=site.center;var radii:Vector2=site.radii
		var p:=center+Vector2(-1.25*radii.x,-.14*radii.y)
		# Move to a dry true shoreline vantage, not inside water.
		for i in 12:
			if not world.in_lake(p.x,p.y):break
			p.x-=.4
		views.append(["close-actual-pond-bank",p.x,p.y,1.30,center.x,center.y])
	var x:=275.0
	var z:=IrishRegionalTerrain.MEADOWS.river_center(x)
	var width:=IrishRegionalTerrain.MEADOWS.river_water_width(x)
	var p:=Vector2(x,z+width*1.65)
	for i in 12:
		if not world.in_lake(p.x,p.y):break
		p.y+=.4
	views.append(["close-actual-brook-bank",p.x,p.y,1.25,x+9.0,IrishRegionalTerrain.MEADOWS.river_center(x+9.0)])

func take(name:String, inspection:bool, anchor:Vector3)->bool:
	var started:=Time.get_ticks_msec()
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.get_width()<1000 or image.get_height()<600:return false
	var habitat:Dictionary={}
	if is_instance_valid(world.regional_upland_landscape) and is_instance_valid(world.regional_upland_landscape.living_meadow):habitat=world.regional_upland_landscape.living_meadow.snapshot()
	var path:=output.path_join(name+".png")
	if image.save_png(path)!=OK:return false
	rows.append({"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":image.get_width(),"height":image.get_height(),"anchor":LabTrace.vec(anchor),"eye":LabTrace.vec(cam.global_position),"rotation":LabTrace.vec(cam.rotation_degrees),"fov":cam.fov,"ground_height_m":world.height(cam.global_position.x,cam.global_position.z),"normal":LabTrace.vec(world.normal_at(anchor.x,anchor.z)),"tire_position":LabTrace.vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"habitat":habitat,"habitat_actual":habitat_witness(),"native_capture_wall_ms":Time.get_ticks_msec()-started,"render_objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),"render_primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"render_draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"anchor_in_water":world.in_lake(anchor.x,anchor.z),"anchor_surface":world.surface_kind(anchor.x,anchor.z)})
	RenderingServer.render_loop_enabled=false
	return true
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--meadow-view-dir="):output=arg.trim_prefix("--meadow-view-dir=")
		if arg.begins_with("--meadow-view="):
			var parts:=arg.trim_prefix("--meadow-view=").split(",",false)
			if parts.size()!=6:quit(2);return
			views.append([parts[0],parts[1].to_float(),parts[2].to_float(),parts[3].to_float(),parts[4].to_float(),parts[5].to_float()])
	if output.is_empty() or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_MEADOW_VIEWS_ISOLATED")!="1":quit(2);return
	if views.is_empty():views=DEFAULT_VIEWS.duplicate(true)
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=game.camera
	if not is_instance_valid(world) or not world.regional_profile is IrishRegionalTerrain or world.regional_profile is IrishMappedTerrain or game.biome!=0 or game.state!="READY" or not game.tire.freeze or game.stage_score!=0:quit(3);return
	append_actual_closeups()
	var before:Vector3=game.tire.global_position
	if not await take("00-actual-ready",false,before):quit(4);return
	game.set_process(false);game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	for i in views.size():
		var v:Array=views[i]
		var anchor:=Vector3(float(v[1]),world.height(float(v[1]),float(v[2])),float(v[2]))
		var eye:=anchor+Vector3.UP*float(v[3]);var focus:=Vector3(float(v[4]),world.height(float(v[4]),float(v[5]))+.7,float(v[5]))
		if world.outside_map(anchor) or world.outside_map(focus) or not eye.is_finite() or not focus.is_finite():quit(5);return
		cam.global_position=eye;cam.look_at(focus);cam.fov=65.0
		world.sync_region(anchor)
		if is_instance_valid(world.regional_upland_landscape):
			world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
			# Fixed inspection pauses gameplay/ordinary camera, so prime the
			# exact existing camera-relative micro-habitat for this view.
			if is_instance_valid(world.regional_upland_landscape.living_meadow):world.regional_upland_landscape.living_meadow._sync(Vector2(eye.x,eye.z),true)
		await frames(8)
		if not await take("%02d-%s"%[i+1,str(v[0])],true,anchor):quit(6);return
	if not before.is_equal_approx(game.tire.global_position) or game.stage_score!=0 or not game.career_hits.hits.is_empty():quit(7);return
	var water_art:Array=[]
	for mat in world.lake_materials:water_art.append(mat.get_shader_parameter("meadow_water_art"))
	var lod:Dictionary=world.regional_stream.snapshot().get("irish_visual_lod",{}) if is_instance_valid(world.regional_stream) else {}
	var feature_state:=ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values)
	var out:={"habitat_flags":{"pasture":feature_state["irish_lush_pasture"],"mosaic":feature_state["irish_habitat_mosaic"],"broad":feature_state["irish_broad_field_habitat"],"detail":feature_state["irish_pasture_render_detail"],"dense":feature_state["irish_dense_habitat_corridors"]},"water_art":water_art,"irish_visual_lod":lod,"renderer":RenderingServer.get_current_rendering_method(),"engine":Engine.get_version_info(),"profile":world.regional_profile.get_script().resource_path,"source_label":"Actual native inspection; only 00 is ordinary game view, other views reposition camera only","rows":rows}
	var file:=FileAccess.open(output.path_join("views.json"),FileAccess.WRITE);file.store_string(JSON.stringify(out,"  "));file.close();quit(0)

