extends SceneTree
const Sward=preload("res://scripts/irish_source_sward.gd")
const Cards=preload("res://scripts/irish_sward_card_source.gd")
const Unified=preload("res://scripts/irish_sward_unified.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1;print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("_run")
func _run()->void:
	check(Sward.allowed(false,PackedStringArray([Sward.FLAG])) and not Sward.allowed(false,PackedStringArray([])) and not Sward.allowed(true,PackedStringArray([Sward.FLAG])) and not Sward.allowed(false,PackedStringArray([Sward.FLAG,"--no-irish-source-sward"])),"native explicit-only sward; default/Web unchanged")
	check(Cards.allowed(false,PackedStringArray([Cards.FLAG])) and not Cards.allowed(false,PackedStringArray([])) and not Cards.allowed(true,PackedStringArray([Cards.FLAG])) and not Cards.allowed(false,PackedStringArray([Cards.FLAG,"--no-irish-source-sward-cards"])),"explicit native card flag only")
	var flags:=PackedStringArray(["--irish-source-relief","--irish-source-sward","--irish-source-sward-cards",Unified.FLAG])
	check(Unified.allowed(false,flags) and not Unified.allowed(true,flags) and not Unified.allowed(false,PackedStringArray([Unified.FLAG])),"all explicit native flags required; Web/default unaffected")
	check(absf(Unified.leaf_gain(Color(1,0,0,0),0)-2.3249)<.01 and is_equal_approx(Unified.leaf_gain(Color(0,0,1,0),0),Unified.MIN_GAIN) and is_equal_approx(Unified.leaf_gain(Color(0,1,0,0),0),Unified.MAX_GAIN),"texture-measured grass and sparse source luminance calibration bounded")
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	var world:MountainWorld=g.world
	var geo:RegionalUplandLandscape=world.regional_upland_landscape
	if geo==null or geo.ground_ecology==null:
		check(false,"actual regional ecology missing");quit(1);return
	var ground:RegionalGroundEcology=geo.ground_ecology
	var field:Node3D=ground.source_sward
	if not is_instance_valid(field) or not field.card_active or not field.unified_active:
		check(false,"actual source sward missing");quit(1);return
	g.set_process(false);g.set_physics_process(false)
	var p:RegionalTerrainScale=geo.profile
	var q:Vector2=p.minimum+p.dimensions()*Vector2(.23,.31)
	var eye:=Vector3(q.x,world.surface_fx_height(q.x,q.y)+.65,q.y)
	world.sync_region(eye);geo.sync(eye,Vector3.ZERO,true);ground.sync(eye,true)
	await physics_frame
	var stats:Dictionary=field.snapshot()
	print("IRISH UNIFIED STATS ",JSON.stringify(stats))
	check(stats.active and stats.core_instances>5000 and stats.supplement_instances>2000,"actual dense core plus close supplemental regional geometry")
	check(stats.triangles<=Sward.CARD_TRI_CAP and stats.triangles==stats.core_instances*6+stats.supplement_instances*16 and stats.batches<=Sward.BATCH_CAP and stats.core_instances<=Sward.CORE_CAP and stats.supplement_instances<=Sward.EXTRA_CAP,"actual bounded native source mesh budget")
	check(world.ground_material.shader.resource_path.ends_with("_source_sward_unified.gdshader"),"actual regional ground matches unified source canopy path")
	var grass:=world.ground_material.get_shader_parameter("color_0") as Texture2D
	var macro:=world.ground_material.get_shader_parameter("macro_15") as Texture2D
	check(grass!=null and macro!=null and grass.resource_path.ends_with("short_grass_albedo.jpg") and macro.resource_path.ends_with("regional_aerial_15m_albedo.jpg"),"existing real source ground and macro photo maps retained")
	var source:=true
	for i in 3:
		source=source and int(field.palette[i].meshes[0].get_faces().size()/3)==6 and int(field.palette[i].meshes[1].get_faces().size()/3)==16 and field.palette[i].tier_tris==[6,16]
		for m in field.palette[i].mats:
			var t:=m.get_shader_parameter("plant_color") as Texture2D
			var n:=m.get_shader_parameter("plant_normal") as Texture2D
			var orm:=m.get_shader_parameter("plant_orm") as Texture2D
			source=source and m.shader.resource_path.ends_with("irish_source_sward_unified.gdshader") and t!=null and n!=null and orm!=null and t.resource_path.ends_with("grass_clump_color.png") and n.resource_path.ends_with("grass_clump_normal.png") and orm.resource_path.ends_with("grass_clump_orm.png")
	check(source,"three actual source photographic crossed-card variants, near16/core6 triangles and matching PBR")
	var expected:Dictionary={"color":"ef903988bcea10ac98830289a75db9c60240996f32282b754b6e3f01dafd5a2e","normal":"ce4305fadccc2ce38cae5c3ddcce53bb5b38271e6b85273f7eec13e692760451","orm":"f19d45ef78fb01f52cb43c95dbd6e78c4006d5956fe6ed79a0d2bc1a2f6c8439"}
	for role in expected:
		var path:String=Cards.ROOT+"grass_clump_"+role+".png"
		var tex:=load(path) as Texture2D;var im:=tex.get_image()
		check(im.get_size()==Vector2i(512,512) and im.has_mipmaps() and FileAccess.get_sha256(path)==expected[role],role+" verified actual source crop atlas bytes and mipmaps")
	var alpha:= (load(Cards.ROOT+"grass_clump_color.png") as Texture2D).get_image()
	var valid_alpha:=true
	for rr in Cards.RECTS:
		var rect:=Rect2i(rr);var occupied:=0;var total:=0
		for y in range(rect.position.y,rect.end.y,3):
			for x in range(rect.position.x,rect.end.x,3):
				total+=1
				if alpha.get_pixel(x,y).a>.34:occupied+=1
		valid_alpha=valid_alpha and float(occupied)/float(total)>.25 and float(occupied)/float(total)<.55
	check(valid_alpha,"dense actual green cutout alpha, not opaque or blank cards")
	var key:=Vector2i(floori(q.x/Sward.CELL),floori(q.y/Sward.CELL))
	var a:Array=field.records(key,0);var b:Array=field.records(key,1);var replay:Array=field.records(key,0)
	var positions:Dictionary={};var same:=a.size()==replay.size();var seated:=true;var disjoint:=true;var height_ok:=true
	var gain_min:=INF;var gain_max:=0.0
	for i in a.size():
		var d:Dictionary=a[i];positions[d.p]=true
		same=same and d.pose.is_equal_approx(replay[i].pose) and d.role==replay[i].role
	for list in [a,b]:
		for d in list:
			seated=seated and absf(float(d.pose.origin.y)+Sward.SEAT-world.surface_fx_height(d.p.x,d.p.y))<.003 and ground._is_clear(d.p) and not world.in_lake(d.p.x,d.p.y)
			height_ok=height_ok and d.height>=.059 and d.height<=.178
			var gain:float=d.color.a*Unified.MAX_GAIN
			gain_min=minf(gain_min,gain);gain_max=maxf(gain_max,gain)
	for d in b:disjoint=disjoint and not positions.has(d.p)
	check(not a.is_empty() and not b.is_empty() and same and disjoint,"stable world-seeded core and disjoint supplement records")
	check(seated and height_ok,"plausible short actual source roots seated at terrain, no obstacle overlap")
	check(gain_min>=Unified.MIN_GAIN-.001 and gain_max<=Unified.MAX_GAIN+.001 and gain_max>gain_min+.01,"actual per-root local source reflectance varies within measured bounds")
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
	print("IRISH SOURCE UNIFIED QA ",passed,"/",passed+failed)
	quit(failed)
