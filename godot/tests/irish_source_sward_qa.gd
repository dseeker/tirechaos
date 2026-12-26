extends SceneTree
const Sward=preload("res://scripts/irish_source_sward.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1;print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("_run")
func _run()->void:
	check(Sward.allowed(false,PackedStringArray([Sward.FLAG])) and not Sward.allowed(false,PackedStringArray([])) and not Sward.allowed(true,PackedStringArray([Sward.FLAG])) and not Sward.allowed(false,PackedStringArray([Sward.FLAG,"--no-irish-source-sward"])),"native explicit-only sward; default/Web unchanged")
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	var world:MountainWorld=g.world
	var geo:RegionalUplandLandscape=world.regional_upland_landscape
	if geo==null or geo.ground_ecology==null:
		check(false,"actual regional ecology missing");quit(1);return
	var ground:RegionalGroundEcology=geo.ground_ecology
	var field:Node3D=ground.source_sward
	if not is_instance_valid(field):
		check(false,"actual source sward missing");quit(1);return
	g.set_process(false);g.set_physics_process(false)
	var p:RegionalTerrainScale=geo.profile
	var q:Vector2=p.minimum+p.dimensions()*Vector2(.23,.31)
	var eye:=Vector3(q.x,world.surface_fx_height(q.x,q.y)+.65,q.y)
	world.sync_region(eye);geo.sync(eye,Vector3.ZERO,true);ground.sync(eye,true)
	await physics_frame
	var stats:Dictionary=field.snapshot()
	print("IRISH SWARD STATS ",JSON.stringify(stats))
	check(stats.active and stats.core_instances>5000 and stats.supplement_instances>2000,"actual dense core plus close supplemental regional geometry")
	check(stats.triangles<=Sward.TRI_CAP and stats.batches<=Sward.BATCH_CAP and stats.core_instances<=Sward.CORE_CAP and stats.supplement_instances<=Sward.EXTRA_CAP,"actual bounded native source mesh budget")
	var source:=true
	for i in 3:
		source=source and field.palette[i].mesh==ground.models[7+i].near and int(field.palette[i].tris)==[79,62,60][i]
		for m in field.palette[i].mats:
			var t:=m.get_shader_parameter("plant_color") as Texture2D
			var n:=m.get_shader_parameter("plant_normal") as Texture2D
			var orm:=m.get_shader_parameter("plant_orm") as Texture2D
			source=source and t!=null and n!=null and orm!=null and t.resource_path.ends_with("grass_medium_01_padded_color.png") and n.resource_path.ends_with("grass_medium_01_normal.jpg") and orm.resource_path.ends_with("grass_medium_01_orm.jpg")
	check(source,"actual three source tuft variants and photographic alpha/normal/ORM assets")
	var key:=Vector2i(floori(q.x/Sward.CELL),floori(q.y/Sward.CELL))
	var a:Array=field.records(key,0);var b:Array=field.records(key,1);var replay:Array=field.records(key,0)
	var positions:Dictionary={};var same:=a.size()==replay.size();var seated:=true;var disjoint:=true;var height_ok:=true
	for i in a.size():
		var d:Dictionary=a[i];positions[d.p]=true
		same=same and d.pose.is_equal_approx(replay[i].pose) and d.role==replay[i].role
	for list in [a,b]:
		for d in list:
			seated=seated and absf(float(d.pose.origin.y)+Sward.SEAT-world.surface_fx_height(d.p.x,d.p.y))<.003 and ground._is_clear(d.p) and not world.in_lake(d.p.x,d.p.y)
			height_ok=height_ok and d.height>=.059 and d.height<=.178
	for d in b:disjoint=disjoint and not positions.has(d.p)
	check(not a.is_empty() and not b.is_empty() and same and disjoint,"stable world-seeded core and disjoint supplement records")
	check(seated and height_ok,"plausible short actual source roots seated at terrain, no obstacle overlap")
	var stable:=true;var actual_count:=0;var actual_tris:=0
	for table in [field.core,field.extra]:
		for entry in table.values():
			for node:MultiMeshInstance3D in entry.nodes:
				stable=stable and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				actual_count+=node.multimesh.instance_count
				actual_tris+=int(node.multimesh.mesh.get_faces().size()/3)*node.multimesh.instance_count
	check(stable and actual_count==stats.instances and actual_tris==stats.triangles,"actual MultiMesh source instance/triangle count and no-caster/no-dither")
	check(field.find_children("*","CollisionObject3D",true,false).is_empty(),"optical grass adds no collider")
	ground.step(.01,eye,.75)
	var contact:=true
	for m in field.mats:
		var tire_position:Vector3=m.get_shader_parameter("tire_position")
		contact=contact and is_equal_approx(float(m.get_shader_parameter("tire_motion")),.75) and tire_position.is_equal_approx(eye)
	check(contact,"production ecology step forwards actual tire contact and wind uniforms")
	var site:Dictionary=a[0] if not a.is_empty() else b[0]
	var h:=world.height(site.p.x,site.p.y)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(site.p.x,h+2.,site.p.y),Vector3(site.p.x,h-2.,site.p.y),1)
	var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(float(hit.position.y)-h)<.4 and world.target_count==105 and world.hazard_count==3,"actual regional Jolt terrain and target/hazard identity retained")
	print("IRISH SOURCE SWARD QA ",passed,"/",passed+failed)
	quit(failed)
