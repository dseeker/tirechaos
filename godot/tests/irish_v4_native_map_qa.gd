extends SceneTree
## Actual scene fixed-camera inspection. No tire teleport, score mutation or
## synthetic gameplay. The first image is real READY with the game's camera;
## the remainder are labeled inspection views with ordinary terrain streaming.
const REFERENCE_SOURCE:="ec654aaa6ca037b5bd54cef90fb0330c619c4961"
const DEFAULT_VIEWS := [
	["opening-wide",-7.0,12.0,16.0,115.0,0.0],
	["early-left",75.0,-52.0,2.4,110.0,-88.0],
	["near-pond",109.0,-29.0,8.0,130.0,-50.0],
	["brook",275.0,102.0,6.0,330.0,65.0],
	["middle-pond",233.0,-47.0,8.5,260.0,-70.0],
	["early-right",125.0,65.0,2.4,175.0,110.0],
	["middle-valley",300.0,-110.0,16.0,430.0,-160.0],
	["middle-meadow",440.0,102.0,2.4,520.0,78.0],
	["upland-pond",619.0,143.0,9.0,642.0,165.0],
	["far-hills",680.0,175.0,22.0,830.0,90.0],
	["lower-pasture",940.0,-118.0,3.8,1070.0,-130.0],
	["far-valley",1130.0,35.0,18.0,1230.0,15.0],
]
var game: Node3D
var world: MountainWorld
var output: String
var cam: Camera3D
var rows: Array[Dictionary] = []
var views: Array = []
var arm: String = ""
var reference_file: String = ""
var source_sha: String = ""
var reference: Dictionary = {}
var pose_reference: Array = []
func _initialize() -> void: call_deferred("run")
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func habitat_witness()->Dictionary:
	var landscape:=world.regional_upland_landscape
	if not is_instance_valid(landscape) or not is_instance_valid(landscape.living_meadow):return {}
	var living:=landscape.living_meadow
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
		for key:Vector2i in broad.far_tiles:
			var visible:bool=broad.far_tiles[key].node.visible
			if visible==mosaic.live.has(key):broad_actual_bad_swap+=1
	for child in living.find_children("*","MultiMeshInstance3D",true,false):
		var node:=child as MultiMeshInstance3D
		if node==null or node.multimesh==null or node.multimesh.mesh==null:continue
		# OpenGrass uses shader heightmap placement; raw blade instance Y is not
		# physical root altitude. Audit its actual adapter/shader separately.
		if is_instance_valid(living.grass_renderer) and living.grass_renderer.is_ancestor_of(node):continue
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
				var key:=Vector3i(roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000))
				if not far_roots.has(key):
					var nearby:=false
					for ix in range(-1,2):
						for iy in range(-1,2):
							for iz in range(-1,2):
								if far_roots.has(key+Vector3i(ix,iy,iz)):nearby=true
					if not nearby:broad_actual_far_root_mismatch+=1
	var bodies:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):
		bodies.append(str(world.get_path_to(child)))
	bodies.sort()
	return {"actual_multimesh_roots":roots,"actual_multimesh_triangles":triangles,"visible_multimesh_roots":visible_roots,"visible_multimesh_triangles":visible_triangles,"broad_actual_bad_swap":broad_actual_bad_swap,"broad_actual_far_root_mismatch":broad_actual_far_root_mismatch,"high_detail_actual_nodes":high_actual_nodes,"actual_wet_roots":wet,"actual_bad_seating":bad_seating,"max_root_seating_m":max_seating,"habitat_collision_descendants":living.find_children("*","CollisionObject3D",true,false).size(),"world_physical_body_count":bodies.size(),"world_body_names_sha256":JSON.stringify(Array(bodies)).sha256_text()}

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

func vec3_from_json(value:Variant)->Vector3:
	var a:Array=value
	return Vector3(float(a[0]),float(a[1]),float(a[2]))

func physical_witness()->Dictionary:
	var bodies:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):
		bodies.append(str(world.get_path_to(child)))
	bodies.sort()
	return {"body_count":bodies.size(),"body_names_sha256":JSON.stringify(Array(bodies)).sha256_text()}

func component_witness(inspection:bool)->Dictionary:
	var profile:=world.regional_profile as IrishRegionalTerrain
	var h:IrishLivingMeadow=world.regional_upland_landscape.living_meadow
	var grass:IrishOpenGrassAdapter=h.grass_renderer if is_instance_valid(h) else null
	var grass_receipt:Dictionary=grass.snapshot() if is_instance_valid(grass) else {}
	var wetbed:bool=world.regional_landcover_art!=null and world.regional_landcover_art.wetbed_active
	var wood:=world.get_node_or_null("IrishPhysicalWoodlandCorridors") as IrishPhysicalWoodlandCorridors
	var wood_receipt:Dictionary=wood.snapshot() if is_instance_valid(wood) else {}
	var shape_count:=0;var actual_registered_bodies:=0
	if is_instance_valid(wood):
		for child in wood.get_children():
			if child is StaticBody3D:
				actual_registered_bodies+=1
				for c in child.find_children("*","CollisionShape3D",true,false):
					if c is CollisionShape3D and not c.disabled and c.shape!=null:shape_count+=1
	var wild:Array=[];var wet_animals:=0
	for animal in world.wildlife:
		if String(animal.target_id).begins_with("B0-HABITAT-WILD-"):
			var p:Vector3=animal.global_position
			var wet:bool=profile.meadow_water_site_at(p.x,p.z)>=0
			if wet:wet_animals+=1
			wild.append({"id":String(animal.target_id),"position":LabTrace.vec(p),"wet":wet})
	var opw:Dictionary=profile.opw_field_relief.diagnostics() if profile.opw_field_relief!=null else {}
	return {"opw_active":profile.opw_field_relief_active,"opw":opw,"rolling":profile.rolling_meadows_active,"natural_banks":profile.natural_banks_active,"pool_riffle":profile.pool_riffle_active,"pond_sites":profile.meadow_pond_sites.size(),"wetbed":wetbed,"ground_shader":world.ground_material.shader.resource_path if world.ground_material is ShaderMaterial else "","grass":grass_receipt,"woodland":wood_receipt,"woodland_actual_bodies":actual_registered_bodies,"woodland_active_shapes":shape_count,"wildlife":wild,"wet_animals":wet_animals,"afternoon":world.irish_meadow_afternoon_active,"impact_clock":ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review"),"skate_handheld":SkateCameraRig.handheld_enabled(),"skate_standoff":ExperimentalFeatures.runtime_requested(&"skate_standoff_review"),"ordinary_skate_mount_m":game.camera.skate.handheld_ordinary_range_m,"camera_ready_director":game.camera.director_snapshot() if not inspection else {}}

func region_ray(x:float,z:float)->Dictionary:
	# Observes actual active physical colliders. The topmost collider can
	# be scenery, not necessarily terrain; report identity rather than infer.
	var h:float=world.height(x,z)
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,h+80.0,z),Vector3(x,h-50.0,z))
	q.collide_with_areas=false
	q.collide_with_bodies=true
	var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():return {"hit":false}
	var node:Node=hit.get("collider") as Node
	return {"hit":true,"point":LabTrace.vec(hit.position),"normal":LabTrace.vec(hit.normal),"collider":str(world.get_path_to(node)) if is_instance_valid(node) and world.is_ancestor_of(node) else (str(node.name) if is_instance_valid(node) else "")}

func take(name:String, inspection:bool, anchor:Vector3, focus:Vector3, spec:Array, policy:String, eye_delta:float=0.0, focus_delta:float=0.0)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.get_width()!=1280 or image.get_height()!=720:return false
	var habitat:Dictionary={}
	if is_instance_valid(world.regional_upland_landscape) and is_instance_valid(world.regional_upland_landscape.living_meadow):habitat=world.regional_upland_landscape.living_meadow.snapshot()
	var path:=output.path_join(name+".png")
	if image.save_png(path)!=OK:return false
	var eye:=cam.global_position
	var actual_ground:float=world.height(eye.x,eye.z)
	var focus_ground:float=world.height(focus.x,focus.z)
	rows.append({"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":image.get_width(),"height":image.get_height(),"view_spec":spec,"anchor":LabTrace.vec(anchor),"eye":LabTrace.vec(eye),"focus":LabTrace.vec(focus),"basis":[LabTrace.vec(cam.global_transform.basis.x),LabTrace.vec(cam.global_transform.basis.y),LabTrace.vec(cam.global_transform.basis.z)],"rotation":LabTrace.vec(cam.global_rotation_degrees),"fov":cam.fov,"ground_height_m":actual_ground,"ground_surface_fx_height_m":world.surface_fx_height(eye.x,eye.z),"eye_clearance_m":eye.y-actual_ground,"focus_clearance_m":focus.y-focus_ground,"pose_policy":policy,"reference_eye_delta_m":eye_delta,"reference_focus_delta_m":focus_delta,"normal":LabTrace.vec(world.normal_at(anchor.x,anchor.z)),"actual_collider_ray":region_ray(eye.x,eye.z),"tire_position":LabTrace.vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"habitat":habitat,"habitat_actual":habitat_witness(),"physical":physical_witness(),"components":component_witness(inspection),"anchor_in_water":world.in_lake(anchor.x,anchor.z),"anchor_surface":world.surface_kind(anchor.x,anchor.z)})
	RenderingServer.render_loop_enabled=false
	return true
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--meadow-view-dir="):output=arg.trim_prefix("--meadow-view-dir=")
		if arg.begins_with("--meadow-view-arm="):arm=arg.trim_prefix("--meadow-view-arm=")
		if arg.begins_with("--meadow-view-reference="):reference_file=arg.trim_prefix("--meadow-view-reference=")
		if arg.begins_with("--source-sha="):source_sha=arg.trim_prefix("--source-sha=")
		if arg.begins_with("--meadow-view="):
			var parts:=arg.trim_prefix("--meadow-view=").split(",",false)
			if parts.size()!=6:quit(2);return
			views.append([parts[0],parts[1].to_float(),parts[2].to_float(),parts[3].to_float(),parts[4].to_float(),parts[5].to_float()])
	if output.is_empty() or source_sha.is_empty() or arm!="v4" or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_MEADOW_VIEWS_ISOLATED")!="1":quit(2);return
	if not views.is_empty():quit(2);return # identical predeclared sequence only
	if reference_file.is_empty() or not FileAccess.file_exists(reference_file):quit(2);return
	var loaded:Variant=JSON.parse_string(FileAccess.get_file_as_string(reference_file))
	if not loaded is Dictionary or loaded.get("source_sha")!=REFERENCE_SOURCE or loaded.get("arm")!="positive" or loaded.get("rows",[]).size()!=16:quit(2);return
	reference=loaded
	for row:Dictionary in reference.rows:
		if not bool(row.inspection_only):continue
		views.append(row.view_spec)
		pose_reference.append(row)
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;cam=game.camera
	if not is_instance_valid(world) or not world.regional_profile is IrishRegionalTerrain or world.regional_profile is IrishMappedTerrain or game.biome!=0 or game.state!="READY" or not game.tire.freeze or game.stage_score!=0:quit(3);return
	if views.size()!=15 or pose_reference.size()!=15:quit(4);return
	var before:Vector3=game.tire.global_position
	var ready_focus:=cam.global_position-cam.global_transform.basis.z
	if not await take("00-actual-ready",false,before,ready_focus,[],"actual-game-ready"):quit(4);return
	game.set_process(false);game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	for i in views.size():
		var v:Array=views[i]
		var anchor:=Vector3(float(v[1]),world.height(float(v[1]),float(v[2])),float(v[2]))
		var eye:=anchor+Vector3.UP*float(v[3]);var focus:=Vector3(float(v[4]),world.height(float(v[4]),float(v[5]))+.7,float(v[5]))
		var policy:="prior-source-absolute"
		var ref:Dictionary=pose_reference[i]
		var ref_eye:=vec3_from_json(ref.eye);var ref_focus:=vec3_from_json(ref.focus)
		# Historical exact rendered geometry can differ from current source.
		# Match absolute eye/focus when safe; retain same geographic x/z if
		# actual new hills require a labeled terrain-relative safety move.
		eye=ref_eye;focus=ref_focus
		if eye.y-world.height(eye.x,eye.z)<.35:
			eye.y=world.height(eye.x,eye.z)+maxf(.35,float(v[3]))
			policy="new-source-relative-clearance"
		if focus.y-world.height(focus.x,focus.z)<.2:
			focus.y=world.height(focus.x,focus.z)+.7
			policy="new-source-relative-clearance"
		var eye_delta:=eye.distance_to(ref_eye);var focus_delta:=focus.distance_to(ref_focus)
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
		if not await take("%02d-%s"%[i+1,str(v[0])],true,anchor,focus,v,policy,eye_delta,focus_delta):quit(6);return
	if not before.is_equal_approx(game.tire.global_position) or game.stage_score!=0 or not game.career_hits.hits.is_empty():quit(7);return
	var water_art:Array=[]
	for mat in world.lake_materials:water_art.append(mat.get_shader_parameter("meadow_water_art"))
	var lod:Dictionary=world.regional_stream.snapshot().get("irish_visual_lod",{}) if is_instance_valid(world.regional_stream) else {}
	var feature_state:=ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values)
	var out:={"source_sha":source_sha,"reference_source_sha":REFERENCE_SOURCE,"arm":arm,"cli_user_args":OS.get_cmdline_user_args(),"feature_state":feature_state,"source_reference_sha256":FileAccess.get_sha256(reference_file) if not reference_file.is_empty() else "","water_art":water_art,"irish_visual_lod":lod,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"profile":world.regional_profile.get_script().resource_path,"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"source_label":"Actual native inspection; only 00 is ordinary game view, other views reposition camera only","actual_meadow_water":world.has_irish_meadow_water(),"rows":rows}
	var file:=FileAccess.open(output.path_join("views.json"),FileAccess.WRITE);file.store_string(JSON.stringify(out,"  "));file.close();quit(0)

